# 常駐 Orca：画面なしの `orca serve` を base で動かす（hosts/base/configuration.nix から読む。base だけ）。
# Mac・スマホの Orca から Tailscale 経由でつなぎ、Mac を閉じていても agent が base で動き続けるようにする。
#
# - 本体は公式リリースのサーバー用 tar（orca-server-linux-x64.tar.gz、Node 同梱、画面なし）。nixpkgs には無い。
#   中の Node などは一般的な Linux 向けのバイナリなので、書き換えずに nix-ld で動かす（Orca は同梱 Node を
#   ハッシュで確かめるので、patchelf で書き換えない）。
# - sudo できない専用ユーザー orca で動かす（wheel に入れない）。agent の認証や作業ファイルは /home/orca に置く。
# - 待ち受けは base の Tailscale の IPv4 だけ。IP と tailnet 名はリポジトリに書かず、起動時に tailscale から取る。
#   firewall は開けない（tailscale0 は common.nix で全部許可している）。
# - 手順（ペアリング、Claude Code のログイン、更新）は docs/homelab.md の「常駐 Orca」。
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  port = 6768;
  chromium = inputs.nixpkgs-orca-browser.legacyPackages.${pkgs.stdenv.hostPlatform.system}.chromium;

  # unfree を許すパッケージ。安定版と unstable の両方の pkgs に同じものを渡す
  # （片方だけだと、もう片方の評価が unfree で落ちる）。
  allowedUnfree = [ "claude-code" ];
  allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) allowedUnfree;

  # Claude Code だけ nixpkgs-unstable から取る（flake.nix の nixpkgs-unstable）。
  # 安定版チャンネルの claude-code は数週間遅れて、新しいモデル（Opus 5.5 など）が使えないため。
  # システム全体の nixpkgs は安定版のまま。
  pkgsUnstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfreePredicate = allowUnfreePredicate;
  };

  # 公式リリースのサーバー用 tar。更新は version と hash を書き換える（docs/homelab.md）。
  orcaServer = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "orca-server";
    version = "1.4.286";
    src = pkgs.fetchurl {
      url = "https://github.com/stablyai/orca/releases/download/v${version}/orca-server-linux-x64.tar.gz";
      hash = "sha256-nc1+ITuRbXNSxl+AYQVAI3zB/ZH47DgQmNs6coySSXU=";
    };
    # サーバー用 tar に含まれない Chromium ドライバー。Orca の pnpm-lock.yaml に合わせる。
    agentBrowserDriver = pkgs.fetchurl {
      url = "https://registry.npmjs.org/@agent-browser/cli-linux-x64-gnu/-/cli-linux-x64-gnu-0.43.0.tgz";
      hash = "sha256-qgCxTugpTt/rG8AbxkGM9LflDXWwRqmrSXwQOEIHOD8=";
    };
    dontConfigure = true;
    dontBuild = true;
    # 中のバイナリはそのまま使う（nix-ld で動かす）。
    dontFixup = true;
    installPhase = ''
      mkdir -p $out/libexec $out/bin
      cp -a . $out/libexec/orca-server
      tar -xOf "$agentBrowserDriver" package/bin/agent-browser > "$out/libexec/orca-server/orcad/agent-browser-linux-x64"
      chmod +x "$out/libexec/orca-server/orcad/agent-browser-linux-x64"
      ln -s $out/libexec/orca-server/bin/orca-ide $out/bin/orca
    '';
    meta = {
      description = "Orca の画面なしサーバー（orca serve）と CLI";
      homepage = "https://github.com/stablyai/orca";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
      mainProgram = "orca";
    };
  };

  # orca ユーザーの端末と agent で使うもの
  agentPackages = [
    orcaServer
    # Claude Code は unstable から（上の pkgsUnstable）
    pkgsUnstable.claude-code
  ]
  ++ (with pkgs; [
    git
    openssh
    jq
  ]);

  startScript = pkgs.writeShellScript "orca-serve" ''
    set -eu
    # tailscaled が起きても IP が付くまで少しかかるので待つ（最大 2 分）。
    ip=""
    for _ in $(seq 1 60); do
      ip=$(tailscale ip -4 2>/dev/null | head -n1 || true)
      [ -n "$ip" ] && break
      sleep 2
    done
    if [ -z "$ip" ]; then
      echo "Tailscale の IPv4 が取れないので起動しない" >&2
      exit 1
    fi
    # クライアントに知らせる名前は MagicDNS の名前（base.<tailnet>.ts.net）。取れなければホスト名。
    name=$(tailscale status --json 2>/dev/null | jq -r '.Self.DNSName // empty' | sed 's/\.$//' || true)
    exec orca serve --supervise --port ${toString port} \
      --bind "$ip" --pairing-address "''${name:-${config.networking.hostName}}" \
      --refuse-public --no-pairing
  '';
in
{
  # Orca の同梱 Node などを NixOS で動かす
  programs.nix-ld.enable = true;

  # Claude Code は unfree（unstable 側の pkgs にも上の let で同じ許可を渡している）
  nixpkgs.config.allowUnfreePredicate = allowUnfreePredicate;

  # sudo できない専用ユーザー。パスワードも SSH 鍵も持たせない（入るときは shuya から `sudo -iu orca`）。
  users.users.orca = {
    isNormalUser = true;
    description = "Orca (always-on runtime)";
    home = "/home/orca";
    createHome = true;
    extraGroups = [ ];
    packages = agentPackages;
  };

  systemd.services.orca = {
    description = "Orca runtime server (headless, Tailscale only)";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network-online.target"
      "tailscaled.service"
    ];
    wants = [
      "network-online.target"
      "tailscaled.service"
    ];
    path = agentPackages ++ [
      # Codex がコマンドをサンドボックスで動かすのに使う（bwrap）。無いと Codex が警告を出す。
      pkgs.bubblewrap
      pkgs.bash
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
      pkgs.procps
      config.services.tailscale.package
    ];
    environment = {
      HOME = "/home/orca";
      ORCA_BROWSER_EXECUTABLE = lib.getExe chromium;
      # nix-ld の場所。systemd のサービスにはログインシェルの環境変数が入らないので、ここで渡す。
      NIX_LD = "/run/current-system/sw/share/nix-ld/lib/ld.so";
      NIX_LD_LIBRARY_PATH = "/run/current-system/sw/share/nix-ld/lib";
    };
    serviceConfig = {
      User = "orca";
      Group = "users";
      WorkingDirectory = "/home/orca";
      ExecStart = startScript;
      # --supervise が自分で再起動する。何度も落ちたときは exit 0 で止まるので、そのときは systemd も再起動しない。
      Restart = "on-failure";
      RestartSec = 10;
      NoNewPrivileges = true;
      # RAM 8GB なので、Orca と agent 全部で 5GB まで（残りを OS と他のサービスに残す）。
      # agent が 1 つ OOM で落ちても、Orca 本体は止めない。
      MemoryHigh = "4G";
      MemoryMax = "5G";
      OOMPolicy = "continue";
    };
  };
}
