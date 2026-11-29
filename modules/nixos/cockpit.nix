# Cockpit：ブラウザでサーバーの中（CPU・メモリ・ログ・サービス・ディスク）を見る管理画面。base だけで使う。
# 開くのは tailnet の中から：https://base.‹tailnet›.ts.net:9190/ か https://base:9190/
# ログインは Linux ユーザーのパスワード（docs/homelab.md の「Cockpit」）。
{ config, ... }:
let
  port = toString config.services.cockpit.port;
in
{
  services.cockpit = {
    enable = true;
    # 初期値の 9090 は Prometheus（127.0.0.1:9090）に譲る。docs/homelab-design.md のポートの表。
    port = 9190;
    # LAN 側には開けない。tailscale0 は common.nix で全部許可しているので、tailnet からは届く。
    openFirewall = false;
    # ブラウザで開く名前を許可する（WebService.Origins）。書かないと画面のあとの WebSocket が拒まれる。
    # Origins は fnmatch で比べるので、tailnet 名はリポジトリに書かずに * にする。
    allowed-origins = [
      "https://base:${port}"
      "https://base.*.ts.net:${port}"
    ];
    # ログイン画面から別のホストへ SSH で入る機能は使わない（モジュールの初期値どおり）。
    settings.WebService.LoginTo = false;
  };
}
