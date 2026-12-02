# ホームラボ（NixOS）

ノート PC 2 台を NixOS のサーバーにして、この flake で管理します。
外には公開せず、Tailscale の中だけで使います。
設計図（全体・各マシンの中・デプロイ／監視／バックアップの流れ・役割分担）は [homelab-design.md](homelab-design.md) にあります。
どの機械で何をするかは [役割分担](homelab-design.md#8-役割分担) にあります（Mac＝メインPC、base＝ホームサーバー、lab＝ラボサーバー、スマホ・iPad＝手元の端末）。

| 名前 | 役割 | 機種 | CPU | RAM | ディスク |
| --- | --- | --- | --- | --- | --- |
| `base`（node1） | ホームサーバー（司令塔）。壊さない土台 | dynabook GX83/MLE | i7-10510U | 8GB | NVMe 512GB |
| `lab`（node2） | ラボサーバー（実験用）。壊していい実験機 | Dell Inspiron 7300 | i7-1165G7 | 8GB | NVMe 512GB |

## ファイル

| ファイル | 内容 |
| --- | --- |
| `flake.nix` | `nixosConfigurations.base` / `.lab`。入力は `nixpkgs-nixos`（`nixos-26.05`）と `disko` |
| `modules/nixos/common.nix` | 2 台共通：ユーザー、SSH（鍵だけ）、Tailscale、蓋を閉じても止まらない設定、firewall、node exporter、Nix の gc など |
| `hosts/<host>/configuration.nix` | ホスト名など、ホストごとの設定 |
| `modules/nixos/cockpit.nix` | Cockpit（管理画面）。`common.nix` から読む（2 台共通） |
| `modules/nixos/networkmanager.nix` | NetworkManager（有線と Wi-Fi）。`common.nix` から読む（2 台共通） |
| `modules/nixos/tmux.nix` | 外から作業するための tmux と vim（`EDITOR`）。`common.nix` から読む（2 台共通） |
| `modules/nixos/orca.nix` | 常駐 Orca（画面なしの `orca serve`）と専用ユーザー `orca`。`hosts/base/configuration.nix` から読む（base だけ） |
| `hosts/<host>/disko.nix` | ディスク構成。`/dev/nvme0n1` に GPT、ESP（1GiB）＋ btrfs |
| `hosts/<host>/hardware-configuration.nix` | **今はプレースホルダー**。インストール時に実機から生成したものに置き換える |

入っているのは土台と、2 台共通の Cockpit（下の「Cockpit」）、Wi-Fi（下の「Wi-Fi」）、tmux（下の「外から作業する」）と、base の常駐 Orca（下の「常駐 Orca（base）」）だけです。Caddy、DNS、Prometheus＋Grafana、incus、k3s などは後の PR で足します。

### 共通設定のポイント

- ユーザーは `shuya`（Mac と同じ）。`wheel` に入っていて、sudo はパスワードなし（ユーザーにパスワードを付けずに `--target-host` でデプロイするため）。
- SSH は公開鍵だけ。パスワードログインと root ログインはできません。登録している鍵は Mac の `~/.ssh/id_ed25519.pub` です。
- 有線 LAN を DHCP で使います。lab は USB-LAN アダプタ（`enp0s13f0u1u3c2`）、base は内蔵の LAN ポート（`eno1`）です。
- **2 台とも Wi-Fi も使えます**（base は `wlp2s0`、lab は `wlp0s20f3`）。有線も Wi-Fi も NetworkManager に任せています。Wi-Fi の SSID とパスワードはリポジトリに書かず、それぞれのマシンの中に保存します（下の「Wi-Fi」）。
- firewall は有効です。外から（有線からも Wi-Fi からも）開いているのは SSH（22/tcp）と Tailscale（41641/udp）だけで、`tailscale0` からは全部通します。node exporter（9100/tcp）にも Tailscale 経由でしか届きません。
- 蓋を閉じても、AC につないでいても止まりません。サスペンドとハイバネートは無効です。画面は 60 秒で消えます。
- ディスクを消す設定なので、**`disko.nix` の `device` が実機のディスクと合っているか、入れる前に必ず確認してください。**

## インストールの前に用意するもの

- [ ] 8GB 以上の USB メモリ（中身は消えます）
- [ ] USB-LAN アダプタ 2 個と LAN ケーブル（DHCP が使えるルーターにつなぐ）
- [ ] 2 台とも、消してよいことの確認（NVMe は全部消えます）
- [ ] Tailscale のアカウント（Mac がすでに tailnet に入っていること）
- [ ] Mac の `~/.ssh/id_ed25519.pub` が `modules/nixos/common.nix` の鍵と同じであること

## 1. USB インストーラーを作る（Mac）

1. NixOS 26.05 の **Minimal ISO（x86_64）** を <https://nixos.org/download/#nixos-iso> からダウンロードする。
2. USB メモリを挿して、デバイス名を確かめる。

   ```sh
   diskutil list   # 例：/dev/disk4 （external, physical）
   ```

3. 書き込む（`disk4` は自分の環境に合わせる。間違えると Mac のディスクが消えます）。

   ```sh
   diskutil unmountDisk /dev/disk4
   sudo dd if=nixos-minimal-26.05-x86_64-linux.iso of=/dev/rdisk4 bs=4m status=progress
   diskutil eject /dev/disk4
   ```

## 2. BIOS の設定

どちらの機種も、電源を入れた直後に **F2** で BIOS 設定、**F12** で起動メニューです。
項目名は BIOS のバージョンで違うことがあります。「あれば」と書いた項目は、無ければ飛ばしてかまいません。

| 項目 | 設定 | 理由 |
| --- | --- | --- |
| Secure Boot | **無効** | NixOS の systemd-boot は署名していないため |
| ストレージのモード（Dell：SATA/NVMe Operation） | **RAID On / Intel RST（VMD）なら AHCI/NVMe に変える** | RST/VMD のままだと Linux から NVMe が見えないことがある。Windows はもう使わないので変えてよい |
| 充電上限（Dell：Battery Charge Configuration、dynabook：「eco 充電」など） | あれば **Primarily AC Use** か上限 80% 前後 | ずっと AC につないだままなので、電池を長持ちさせる |
| AC 接続で自動起動（Dell：Power On with AC / Wake on AC など） | あれば **有効** | 停電から戻ったときに自動で起動させる |
| 起動順 | USB を先に（または毎回 F12 で選ぶ） | インストーラーを起動するため |
| Fast Boot | あれば無効 | USB から起動しやすくするため |

## 3. インストーラーで起動して SSH できるようにする（ノート PC）

1. USB-LAN アダプタと USB メモリを挿して、F12 から USB で起動する。
2. 起動したら（ユーザー `nixos` で自動ログインしている）、IP アドレスを確かめて、一時的なパスワードを付ける。

   ```sh
   ip -4 addr        # enx... というインターフェースに 192.168.x.x が付いていれば OK
   passwd            # インストーラーの nixos ユーザーのパスワード（インストール後は消える）
   ```

3. Mac から鍵を入れて、パスワードなしで入れることを確かめる。

   ```sh
   ssh-copy-id nixos@192.168.x.x
   ssh nixos@192.168.x.x 'lsblk'    # nvme0n1 が見えること
   ```

   `nvme0n1` 以外の名前になっていたら、`hosts/<host>/disko.nix` の `device` を直してから進めてください。

## 4. nixos-anywhere で入れる（Mac）

このリポジトリのルートで実行します。**ディスクは全部消えます。**

```sh
# base（dynabook）の例。lab のときは base を lab に置き換える
nix run github:nix-community/nixos-anywhere -- \
  --flake .#base \
  --target-host nixos@192.168.x.x \
  --build-on remote \
  --generate-hardware-config nixos-generate-config ./hosts/base/hardware-configuration.nix
```

- `--generate-hardware-config nixos-generate-config <パス>`：実機で `nixos-generate-config` を実行して、プレースホルダーの `hardware-configuration.nix` を置き換えます（ファイルシステムは disko が持つので、`--no-filesystems` 付きで生成されます）。
- `--build-on remote`：Mac（aarch64-darwin）では x86_64-linux をビルドできないので、インストーラーの上でビルドします。ほとんどは cache.nixos.org から落ちてきます。
- 終わると自動で再起動します。USB メモリを抜いておいてください。

生成された `hardware-configuration.nix` は、確認してコミットします。

```sh
git diff hosts/base/hardware-configuration.nix
git add hosts/base/hardware-configuration.nix
git commit -m "base: Use the generated hardware-configuration.nix"
```

## 5. 再起動後の確認と Tailscale

```sh
ssh shuya@192.168.x.x          # 鍵で入れること
ssh shuya@192.168.x.x 'sudo tailscale up'   # 表示された URL を Mac のブラウザで開いて承認
```

- Tailscale の管理画面で、そのマシンの **Key expiry を無効** にしておくと、鍵の期限切れで切れなくなります。
- 以後は MagicDNS の名前（`base` / `lab`）で入れます：`ssh shuya@base`
- 手元でコンソールから入る必要があるときのために、パスワードを付けておいてもかまいません（SSH はパスワードでは入れないまま）：`sudo passwd shuya`

## 6. その後のデプロイ（Mac）

設定を変えたら、Mac から次のように反映します。ビルドは相手のマシンでします。

```sh
nix run nixpkgs#nixos-rebuild -- switch \
  --flake .#base \
  --target-host shuya@base \
  --build-host shuya@base \
  --sudo
```

- `--sudo`：相手のマシンで sudo を使って切り替えます（wheel はパスワードなし）。
- 切り替える前に試したいときは `switch` の代わりに `test`（再起動すると元に戻る）や `build`。
- 失敗したら、相手のマシンで `sudo nixos-rebuild switch --rollback`、または起動メニューで前の世代を選びます。
- `lab` は壊してよいので先に試し、問題がなければ `base` に入れる、という順番にします。

評価だけなら Mac でもできます。

```sh
nix eval .#nixosConfigurations.base.config.system.build.toplevel.drvPath
nix eval .#nixosConfigurations.lab.config.system.build.toplevel.drvPath
```

## Cockpit（管理画面）

base と lab には Cockpit が入っていて、ブラウザでサーバーの中（CPU・メモリ・ディスク、サービスの状態、ログ）を見られます。

- 開く URL：`https://base.‹tailnet›.ts.net:9190/`（`https://base:9190/` でも可）。lab は `https://lab.‹tailnet›.ts.net:9190/`（`https://lab:9190/`）。tailnet の中からだけ開けます。許可する名前（Origins）は `networking.hostName` から作るので、ホストを足してもそのまま開けます。家の LAN から IP で（`https://<LAN の IP>:9190/`）開こうとしても、firewall で止まって届きません。
- ポートは初期値の 9090 ではなく **9190** です（9090 は Prometheus に使うため。[homelab-design.md](homelab-design.md) の Q21）。
- 証明書は Cockpit が作った**自己署名**なので、最初にブラウザが「この接続ではプライバシーが保護されません」などと警告します。tailnet の中だけなので、そのまま進んでかまいません。
- ログインは Linux ユーザー（`shuya`）の**パスワード**です。`shuya` には最初パスワードが無いので、一度だけ Mac から付けます。

  ```sh
  ssh -t shuya@base sudo passwd shuya
  ssh -t shuya@lab sudo passwd shuya
  ```

  パスワードはマシンごとです。設定ファイルや git には書きません（`users.mutableUsers = true` なので、デプロイしても消えません）。SSH は今までどおり鍵だけで、このパスワードでは SSH に入れません。
- 右上の「管理者アクセス」を有効にすると、サービスの再起動などもできます（wheel の sudo はパスワードなし）。ただし設定は Nix が正なので、画面で変えた設定は次のデプロイで元に戻ることがあります。**見るのが主、変えるのは Nix で**、と覚えておきます。

## Wi-Fi

base も lab も、有線と Wi-Fi の両方でつながります。

| ホスト | 有線 | Wi-Fi |
| --- | --- | --- |
| base | `eno1`（内蔵） | `wlp2s0`（Intel Wi-Fi 6 AX200、`iwlwifi`） |
| lab | `enp0s13f0u1u3c2`（USB-LAN） | `wlp0s20f3`（Intel、`iwlwifi`） |

どちらも NetworkManager が DHCP でつなぎ、両方つながっているときは有線が優先されます（NetworkManager は有線のほうに小さいメトリックを付ける）。

- 設定は `modules/nixos/networkmanager.nix`。Wi-Fi のファームウェアは `common.nix` の `hardware.enableRedistributableFirmware` で入っています。
- 常時つないでおくサーバーなので、Wi-Fi の省電力は切っています（`networking.networkmanager.wifi.powersave = false`）。
- firewall は有線と同じです（22/tcp と 41641/udp だけ。`tailscale0` からは全部）。
- **SSID とパスワードは git に書きません。** マシンごとに一度だけ Mac から次を打ちます（lab なら `base` を `lab` に）。パスワードは聞かれたときに自分で入れます（コマンドの引数やチャットには書かない）。

  ```sh
  ssh -t shuya@base sudo nmcli --ask device wifi connect "<SSID>"
  ```

  `--ask` を付けると、パスワードを画面で聞いてきます。つないだ情報はそのマシンの `/etc/NetworkManager/system-connections/` に保存され（root だけが読める）、再起動しても自動でつながります。デプロイしても消えません。
- 様子を見る・やめる：

  ```sh
  ssh shuya@base nmcli device                 # eno1 と wlp2s0 が connected か
  ssh shuya@base nmcli connection show        # 保存されている接続
  ssh shuya@base ip -4 route                  # default が eno1 と wlp2s0 にある（メトリックが小さいほうが使われる）
  ssh -t shuya@base sudo nmcli connection delete "<SSID>"   # 保存した Wi-Fi を消す
  ```

- 有線を抜いて Wi-Fi だけで動くか確かめるとき（lab ならインターフェース名を上の表のものに）：先に `nmcli device` で `wlp2s0` が `connected` なのを見てからケーブルを抜き、少し待ってから Mac で `ssh shuya@base nmcli device` が通ること（`eno1` が `unavailable`、`wlp2s0` が `connected`）と、`tailscale ping base` が返ることを見ます。Tailscale は切り替わるまで数十秒かかることがあります。通らなければケーブルを挿し直します。
- Cockpit の「ネットワーク」の画面からも、NetworkManager の様子が見られます（変えるのは nmcli か Nix で）。
- NetworkManager に替えたとき、有線の IP が変わりました（base は 10.18.96.144 → .146、lab は .153 → .145。DHCP で名乗る ID が dhcpcd と違うため）。`ssh shuya@base` / `ssh shuya@lab` は Tailscale の名前で入るので困りません。ルーターで DHCP 予約をするなら今の IP で。

## 外から作業する

外出先からは Tailscale 越しに `ssh shuya@base`（または `ssh shuya@lab`）で入り、**tmux の中で**作業します。SSH が切れても tmux の中の作業（シェル、vim、動かしているコマンド）はそのマシンに残り、入り直すと続きから再開できます。エディタは vim です（`EDITOR=vim`）。

```sh
ssh shuya@base
tmux new -A -s main     # 「main」という名前のセッションに入る（無ければ作る）
vim ~/notes.md          # 編集して :w で保存。コマンドも tmux の中で動かす
# Ctrl-b d で tmux から抜ける（作業は残る）。ネットが切れても同じ
exit
```

入り直したら、同じ `tmux new -A -s main` で続きに戻ります。

- よく使うキー（`Ctrl-b` を押してから）：`d` 抜ける、`c` 新しいウィンドウ、`n` / `p` 次・前のウィンドウ、`%` / `"` 左右・上下に分ける、`[` さかのぼって見る（`q` で戻る）。マウスでもスクロールやペインの選択ができます。
- セッションの一覧は `tmux ls`、要らなくなったら `tmux kill-session -t main`。
- 設定は `modules/nixos/tmux.nix`（最小限：マウス、履歴 1 万行、24 時間表示、Esc の待ちを短く）。2 台とも同じです。再起動すると tmux の中身は消えます。

## 常駐 Orca（base）

base で Orca を画面なしで動かし続け（`orca serve`）、Mac とスマホの Orca から Tailscale 越しにつなぎます。Mac を閉じても、base に頼んだ作業は base で続きます。設定は `modules/nixos/orca.nix` です。

- 本体は公式リリースの `orca-server-linux-x64.tar.gz`（画面なしのサーバーと CLI、Node 同梱）。nixpkgs には無いので、`fetchurl` でバージョンとハッシュを固定して Nix で入れます。中のバイナリは書き換えず、nix-ld で動かします。
- 動かすのは専用ユーザー `orca`（`/home/orca`）。`wheel` に入れないので sudo できません。パスワードも SSH 鍵も無く、入るときは shuya から `sudo -iu orca` です。
- systemd の `orca.service` が `orca serve --supervise --port 6768 --bind <base の Tailscale IPv4> --pairing-address <base の MagicDNS 名> --refuse-public --no-pairing` を起動します。IP と名前は起動時に `tailscale` から取ります（リポジトリには書かない）。LAN 側では待たず、firewall も開けません。
- `--no-pairing` なので、起動のたびにペアリング用のリンクを journal に出しません（journal には `Pairing unavailable: disabled_by_operator` と出ますが、それで正常です）。ペアリングは下の `orca pair` で、必要なときに作ります。`--no-pairing` で起動していても `orca pair` は使えます。
- journal に出る `refused stop request ... EROFS: read-only file system` は気にしなくて大丈夫です。Orca が起動時に、自分のインストール先（読み取り専用の Nix ストア）にある停止用のファイルを片付けようとして出るだけで、動作には影響しません。
- `orca` ユーザーで使える道具：`orca`、`claude`（nixpkgs の claude-code）、`git`、`ssh`、`jq`。
- メモリ：RAM 8GB なので、Orca と agent 全部で 5GB まで（`MemoryMax`）。超えると一番大きいプロセス（ふつうは agent）が落ち、Orca 本体は動き続けます。
- **worker は 1 つずつ**：Orca 1.4.286 にはサーバー全体で worker の数を絞る設定がありません。base に頼むときは、同時に動かす worker を 1 つにしてください（コーディネーターへの指示に「worker は 1 つまで」と書く）。

### 状態を見る

```sh
ssh shuya@base
systemctl status orca
journalctl -u orca -b          # 今回の起動からのログ
ss -ltnp | grep 6768           # 100.x.y.z:6768 だけで待っていること（0.0.0.0 や LAN の IP ではない）
```

### Mac をつなぐ（初回だけ）

ペアリングのコードは秘密です。チャットや issue に貼らず、コミットもしないでください。

1. base で Mac 用のコードを出す。

   ```sh
   ssh shuya@base
   sudo -iu orca
   orca pair --rotate --address "$(tailscale status --json | jq -r .Self.DNSName | sed 's/\.$//')"
   ```

   `orca://pair?...` のコードが出ます。`--rotate` で、それまでに作った使っていないコード（導入時の動作確認で作ったものなど）を無効にします。
2. Mac の Orca で **Settings → Remote Orca Servers → Add Server** を開き、コードを貼る。名前は `base`。
   ターミナルでするなら `orca environment add --name base --pairing-code '<コード>'`（シェルの履歴にコードが残るので、使い終わったら履歴から消す）。
3. Mac で `orca environment list` に `base` が出ればつながっています。

### スマホをつなぐ（初回だけ）

スマホの Tailscale をオンにしておきます（Orca Mobile は tailnet の中から base につなぐ）。

```sh
ssh shuya@base
sudo -iu orca
orca pair --mobile --rotate --address "$(tailscale status --json | jq -r .Self.DNSName | sed 's/\.$//')"
```

ターミナルに QR コードが出るので、スマホの Orca Mobile で読みます。QR を撮って人に送らないでください。

### Claude Code にログインする（初回だけ）

agent（Claude Code）は `orca` ユーザーとしてログインします。認証の情報は `/home/orca/.claude` に保存され、Nix やリポジトリには入りません。

```sh
ssh shuya@base
sudo -iu orca
claude          # 起動したら /login。出た URL を Mac のブラウザで開いてログインし、表示されたコードを貼る
```

ログインできたら `/exit` で抜けます。表示された URL やコードは人に送らないでください。

### Orca を更新する

Mac の Orca と大きく離れないように、`modules/nixos/orca.nix` の `version` と `hash` を書き換えます。

```sh
nix store prefetch-file --json https://github.com/stablyai/orca/releases/download/v<バージョン>/orca-server-linux-x64.tar.gz
# 出た "hash" を orca.nix の hash に入れて、いつもどおりデプロイ
```

`orca environment update`（SSH で管理する Orca の更新）は使いません。base の Orca は Nix のストアに入っていて書き換えられないためです。

## nixpkgs の更新

NixOS 用の nixpkgs は Mac 用とは別の入力（`nixpkgs-nixos`）です。サーバーだけ更新するときは次のようにします。

```sh
nix flake update nixpkgs-nixos disko
```
