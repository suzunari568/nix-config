# ホームラボの設計図

ホームラボ（`base` / `lab`）の設計図です。下書きで挙げた Q1〜Q20 はオーナーが決めました（2026-11-29、「[決めたこと](#決めたこと)」）。
方針は「**最初はシンプルに動かして、練習したいところだけ凝る**」です。
インストール手順は [homelab.md](homelab.md) にあります。
どの機械で何をするか（メインPC・ホームサーバー・ラボサーバー・手元の端末）は「[8. 役割分担](#8-役割分担)」にあります（2026-12-02）。

図は C4 モデルの考え方で、**全体 → 1 台ずつ → 流れ** の順に細かくしています。

| 段 | 図 | ソース |
| --- | --- | --- |
| 全体 | [1. ホームラボ全体](#1-全体) | [`design/01-overview.d2`](design/01-overview.d2) |
| 1 台 | [2. base の中](#2-base-の中) | [`design/02-base.d2`](design/02-base.d2) |
| 1 台 | [3. lab の中](#3-lab-の中) | [`design/03-lab.d2`](design/03-lab.d2) |
| 流れ | [4. デプロイ](#4-デプロイの流れ) | [`design/04-deploy.d2`](design/04-deploy.d2) |
| 流れ | [5. 監視](#5-監視の流れ) | [`design/05-monitoring.d2`](design/05-monitoring.d2) |
| 流れ | [6. バックアップ](#6-バックアップの流れ) | [`design/06-backup.d2`](design/06-backup.d2) |
| 1 台 | [7. ディスクの中](#7-ディスクの中) | [`design/07-disk.d2`](design/07-disk.d2) |
| 全体 | [8. 役割分担](#8-役割分担) | [`design/08-roles.d2`](design/08-roles.d2) |

## 図の読み方

| 見た目 | 意味 |
| --- | --- |
| 緑・実線 | 今あるもの（PR #3 で入るもの） |
| 青・破線 | これから（後の PR で足す）。中身は決まっている |
| 灰・点線 | あとでやること（「[あとでやること](#あとでやること)」） |
| 枠なしのアイコン | 家の外のもの・手元の端末・人 |
| 線のラベル | `ポート/プロトコル` と、何のための通信か |
| アイコン | ソフトや機器の目印（出どころは [`design/icons/README.md`](design/icons/README.md)） |

図の文字は短くしてあります。ポートの細かいところやデータのパスは、下の「[ポートの表](#ポートの表)」と各図の説明を見てください。

## 1. 全体

![ホームラボ全体](design/01-overview.svg)

- 2 台とも有線で家のルーターにつなぎ（lab は USB-LAN、base は内蔵の LAN ポート）、IP は DHCP でもらいます。**2 台とも Wi-Fi でもつなげます**（Q22、Q23）。有線と Wi-Fi は NetworkManager に任せ、Wi-Fi のパスワードは git に入れずにそれぞれのマシンの中に保存します。
- メインPC（Mac）・スマホ・iPad・base・lab はどれも Tailscale の tailnet に入ります。サービスを使うのは tailnet の中からだけです。名前は MagicDNS（`base` / `lab`）で引きます。
- tailnet の端末の DNS は base の AdGuard Home にします（Tailscale の管理画面で設定）。ルーターは触らないので、base が止まっても家のネットはそのまま使えます。
- base は外の死活監視サービス（healthchecks.io）に定期的に知らせます。知らせが止まるとメールが来ます。
- ルーターで DHCP の予約ができるなら、2 台の IP を固定します（できなくても困りません）。
- **インターネットには公開しません。** ルーターでポートを開けず、Tailscale Funnel も使いません。外へ向かう通信（Tailscale の管理サーバー、cache.nixos.org、apt など）だけです。
- LAN 側（有線・Wi-Fi とも）の firewall で開いているのは SSH（22/tcp）と Tailscale（41641/udp）だけで、`tailscale0` からは全部通します（PR #3 の `modules/nixos/common.nix`）。

## 2. base の中

![base の中](design/02-base.svg)

- **今あるもの**：sshd、tailscaled、node exporter（9100/tcp）、**Cockpit**（9190/tcp、サーバーの中を見る管理画面。ログ・サービス・CPU やメモリ・ディスクをブラウザで見る）。
- **これから**：
  - **AdGuard Home**（DNS、53/udp・53/tcp）。設定は Nix に書いて固定し、画面からは変えません。上流は DoH の Quad9（`https://dns.quad9.net/dns-query`）。画面は中では `127.0.0.1:3001`（Grafana の 3000 とずらす）。
  - **Caddy**：HTTPS の入口。**ポートで振り分けます**：`https://base.‹tailnet›.ts.net/` → Grafana、`:8443` → AdGuard Home の画面、`:9443` → Prometheus。証明書は Caddy の Tailscale 連携で取ります（NixOS では `services.tailscale.permitCertUid` を Caddy にする設定 1 行。Tailscale の管理画面で HTTPS 証明書を有効にする）。
  - **Prometheus**（`127.0.0.1:9090`）と **Grafana**（`127.0.0.1:3000`）：監視（図 5）。
  - **restic の置き場**：lab のバックアップを `/srv/restic` に預かります（図 6）。
  - **死活監視の知らせ**：systemd timer で healthchecks.io に定期的に知らせます。
- 中のサービスは `127.0.0.1` だけで待ち、tailnet から届くのは Caddy（443・8443・9443）と DNS（53）だけにします。例外は Cockpit（9190）と node exporter（9100）で、全部のインターフェースで待ちますが、LAN 側は firewall で止まるので届くのは tailnet からだけです。Cockpit は自分で HTTPS をします（証明書は自己署名）。
- データは NixOS の初期値の `/var/lib/…` のままです（Grafana は `/var/lib/grafana`、Prometheus は `/var/lib/prometheus2`）。ディスクは図 7。

## 3. lab の中

![lab の中](design/03-lab.svg)

- **今あるもの**：sshd、tailscaled、node exporter、**Cockpit**（9190/tcp）、NetworkManager（USB-LAN と Wi-Fi `wlp0s20f3`）、tmux。base と同じ共通設定です（Q23）。
- **これから**：
  - **Postgres**：lab の NixOS に直接入れます（`127.0.0.1:5432`）。k3s の中で動かすのは、あとで練習として。毎日 `pg_dump` して restic で base に送ります。
  - **incus**：Ubuntu の VM を作っては消す。apt と systemd の練習用。ストレージは `/srv` の下に btrfs、VM のネットワークは `incusbr0` の NAT。Web UI とリモート API は使わず、lab に ssh して `incus` コマンドで操作します。
  - **k3s**：1 ノード。同梱の Traefik と ServiceLB は**そのまま使います**（よくある構成を練習するため）。API は 6443/tcp、Traefik は 80・443/tcp。
  - **restic の置き場**：base のバックアップを `/srv/restic` に預かります。
- nftables を有効にして、incus と k3s の firewall がぶつからないかを確かめます。
- **RAM 8GB**：全部を同時には動かしません。k3s は約 1.5GB、Postgres は 1GB、VM は 1 台 2GB まで。使うときだけ起動します。zram スワップは PR #3 で入っています。
- データは `/var/lib/…` のまま（k3s は `/var/lib/rancher/k3s`）。incus のストレージと restic の置き場だけ `/srv` です。

## 4. デプロイの流れ

![デプロイの流れ](design/04-deploy.svg)

- **初回**：USB のインストーラーで起動 → Mac から LAN 越しに SSH → `nixos-anywhere`（`--build-on remote`）が kexec して disko でディスクを作り、NixOS を入れる。`hardware-configuration.nix` は実機で作って Mac に持ってきて、コミットする。
- **tailnet に入れる**：`sudo tailscale up` → Mac のブラウザで承認 → Key expiry を無効にする。
- **2 回目から**：Mac で `*.nix` を直して `nix eval` で評価を確かめ、`nixos-rebuild switch --target-host … --build-host … --sudo` で反映する（SSH 22/tcp、tailnet 越し）。Mac（aarch64-darwin）では x86_64-linux をビルドできないので、ビルドは相手の機械でする。
- 入れる順番は **lab → base**。だめなら `nixos-rebuild switch --rollback` か起動メニューで前の世代に戻す。
- コマンドの詳細は [homelab.md](homelab.md) の 4〜6 にあります。

## 5. 監視の流れ

![監視の流れ](design/05-monitoring.svg)

- base の Prometheus が、base の node exporter（localhost:9100）と lab の node exporter（`lab:9100`、tailnet 越し）を **30 秒ごと**に読みにいき、**30 日**残します。最初に読むのは node exporter だけです。
- Grafana には、ダッシュボード「Node Exporter Full」を Nix で入れておきます。Mac・iPhone から `https://base.‹tailnet›.ts.net/` で見ます。Prometheus の画面は `:9443`。
- **base が止まったことに気づく仕組み**：base が healthchecks.io（無料枠）に定期的に知らせ、知らせが止まるとメールが来ます。Alertmanager と ntfy（iPhone への通知）は**あとで**。

## 6. バックアップの流れ

![バックアップの流れ](design/06-backup.svg)

- 機械の設定は全部この flake（GitHub の `suzunari568/nix-config`）にあるので、作り直せます。守るのは **データ** だけです。
- 道具は **restic**（暗号化される。あとで家の外にも送れる）。base と lab が、お互いの `/srv/restic` に SFTP（SSH 22/tcp、tailnet 越し）で預け合います。
- 守るもの：lab の **Postgres**（毎日 `pg_dump` したもの）、base の **Grafana**（`/var/lib/grafana`）。
- 残す数：**毎日 7 個＋毎週 4 個**。
- 守らないもの：Prometheus のデータ、`/home`、AdGuard Home の設定（Nix に書くので）、k3s（マニフェストは git に置く）、incus の Ubuntu VM（使い捨て）。
- 家の外へのコピー（Cloudflare R2 など）は**あとで**。それまでは、家の中の 2 台にだけあります。

## 7. ディスクの中

![ディスクの中](design/07-disk.svg)

- base と lab で同じです（PR #3 の `hosts/<host>/disko.nix`）。`/dev/nvme0n1` を全部消して GPT にします。
- ESP（1GiB、vfat、`/boot`）と、残り全部の btrfs（`compress=zstd,noatime`）。
- サブボリューム：`@root`（`/`）、`@home`（`/home`）、`@nix`（`/nix`）、`@log`（`/var/log`）、`@data`（`/srv`）。
- `/srv` は、base では restic の置き場（lab の預かり分）、lab では restic の置き場（base の預かり分）と incus のストレージに使います。
- サービスのデータは NixOS の初期値の `/var/lib/…`（`@root`）のままにします。バックアップするパスは、上の図 6 のとおりはっきり書いておきます。
- btrfs のスナップショットは**あとで**。設定は NixOS の世代で戻せます。

## 8. 役割分担

![役割分担](design/08-roles.svg)

2026-12-02 にオーナーが決めました（Q24）。4 つの役割に名前を付け、図や話ではこの名前で呼びます。機械の名前（`base`・`lab`）は今までどおりです。

| 役割 | 機械 | すること | bot |
| --- | --- | --- | --- |
| **メインPC** | MacBook | 重い作業。iPhone アプリの開発（Xcode は Mac にしかない）。Mac 固有の作業。ブラウザのログインが要る作業 | 「dango」：Mac の環境と重い開発の担当。Mac に残る |
| **ホームサーバー（司令塔）** | `base` | 常駐の Orca（`modules/nixos/orca.nix`、PR #13）。会話・タスク・自動実行（daily など）・軽い開発。GitHub はコネクタで設定済み。**worker は同時に 1 つ**（RAM 8GB） | 「domm」：日常の窓口 |
| **ラボサーバー（実験用）** | `lab` | 壊していい実験。今の計画（Postgres・incus・k3s）に加えて、今後 GitLab Runner など | なし |
| **手元の端末** | スマホ・iPad | Orca Mobile で司令塔に頼む・結果を見る。Cockpit で様子を見る | なし |

- **判断のコツ**：Mac でしかできない → **メインPC**。重い（メモリをたくさん使う・長時間かかる）→ **ラボサーバー**。それ以外 → **ホームサーバー**。
- 司令塔は base なので、**Mac を閉じても頼んだ作業は続きます**。Mac とスマホは、どちらも base の Orca に Tailscale 越しにつなぎます。
- 全部 **Tailscale の中だけ**です。インターネットには公開しません（「[1. 全体](#1-全体)」と同じ）。
- 旧 bot「chappy」は domm に引き継ぎ中です。切り替えはオーナーが確かめてからします。
- GitLab 本体のセルフホストは、Mac mini などの機械を足してからにします（RAM 8GB の lab には載せない）。
- デプロイ（`nixos-rebuild --target-host`）は今までどおり Mac の nix-config からします（「[4. デプロイの流れ](#4-デプロイの流れ)」）。

## ポートの表

「誰から」は firewall の上で届く範囲です。`tailscale0` は全部許可なので、tailnet に出したくないサービスは `127.0.0.1` だけで待たせます。

| ホスト | サービス | 待つところ | 誰から | 状態 |
| --- | --- | --- | --- | --- |
| base・lab | sshd | 22/tcp | LAN（有線・Wi-Fi）・tailnet（restic の SFTP もここ） | 今ある |
| base・lab | tailscaled（WireGuard） | 41641/udp | LAN（ほかの Tailscale の機械） | 今ある |
| base・lab | node exporter | 9100/tcp | tailnet だけ（base の Prometheus） | 今ある |
| base | AdGuard Home（DNS） | 53/udp・53/tcp | tailnet の端末（Tailscale の DNS 設定で base を指す） | これから |
| base | AdGuard Home の画面 | `127.0.0.1:3001` | Caddy の `:8443` 経由 | これから |
| base | Caddy | 443/tcp・8443/tcp・9443/tcp | tailnet | これから |
| base | Grafana | `127.0.0.1:3000` | Caddy の `:443` 経由 | これから |
| base | Prometheus | `127.0.0.1:9090` | Grafana・Caddy の `:9443` 経由 | これから |
| base・lab | Cockpit（管理画面） | 9190/tcp（HTTPS、自己署名） | tailnet だけ | 今ある |
| lab | Postgres | `127.0.0.1:5432` | lab の中だけ | これから |
| lab | k3s API | 6443/tcp | tailnet（Mac の kubectl） | これから |
| lab | Traefik（k3s の ServiceLB） | 80/tcp・443/tcp | tailnet | これから |
| lab | kubelet | 10250/tcp | lab の中 | これから |
| lab | incus | unix ソケットだけ（リモート API なし） | lab に ssh して | これから |
| （Tailscale） | MagicDNS | 100.100.100.100:53 | 各機械の中 | 今ある |
| （外向き） | Tailscale の制御・DERP | 443/tcp、3478/udp（STUN） | 外へ出るだけ | 今ある |
| （外向き） | 上流 DNS（DoH、Quad9：`dns.quad9.net`） | 443/tcp | base から外へ | これから |
| （外向き） | healthchecks.io への知らせ | 443/tcp | base から外へ | これから |
| （外向き） | cache.nixos.org・apt・イメージ | 443/tcp（apt は 80/tcp も） | 外へ出るだけ | 今ある／これから |

## 名前の表

| 名前 | 何か | 状態 |
| --- | --- | --- |
| `base` | node1、dynabook GX83/MLE。`nixosConfigurations.base` | 今ある |
| `lab` | node2、Dell Inspiron 7300。`nixosConfigurations.lab` | 今ある |
| `base.‹tailnet›.ts.net` / `lab.‹tailnet›.ts.net` | MagicDNS の長い名前。Caddy の証明書もこの名前で取る | 今ある（証明書はこれから） |
| `shuya` | 2 台共通のユーザー（wheel、sudo はパスワードなし） | 今ある |
| `tailscale0` | Tailscale のインターフェース（firewall で全部許可） | 今ある |
| `enp0s13f0u1u3c2` | lab の USB-LAN のインターフェース（NetworkManager が DHCP） | 今ある |
| `wlp0s20f3` | lab の Wi-Fi（Intel、`iwlwifi`。SSID とパスワードは lab の中にだけある） | 今ある |
| `eno1` | base の内蔵の有線 LAN（NetworkManager が DHCP） | 今ある |
| `wlp2s0` | base の Wi-Fi（Intel Wi-Fi 6 AX200、`iwlwifi`。SSID とパスワードは base の中にだけある） | 今ある |
| `@root` `@home` `@nix` `@log` `@data` | btrfs のサブボリューム（`/`、`/home`、`/nix`、`/var/log`、`/srv`） | 今ある |
| `incusbr0` | incus の NAT ブリッジ（初期値の名前） | これから |
| `https://base.‹tailnet›.ts.net/` | Grafana | これから |
| `https://base.‹tailnet›.ts.net:8443/` | AdGuard Home の画面 | これから |
| `https://base.‹tailnet›.ts.net:9443/` | Prometheus | これから |
| `https://base.‹tailnet›.ts.net:9190/` / `https://lab.‹tailnet›.ts.net:9190/` | Cockpit（`https://base:9190/`・`https://lab:9190/` でも開ける） | 今ある |
| `/srv/restic` | restic の置き場（base は lab の分、lab は base の分） | これから |

## 決めたこと

2026-11-29 にオーナーが決めました。

| # | 決めたこと | 理由 |
| --- | --- | --- |
| Q1 | DNS は **AdGuard Home**。設定は Nix に書いて固定し、画面からは変えない | 画面で様子を見られる。設定は Nix にあるので作り直せる |
| Q2 | **Tailscale の管理画面で base を DNS にする**（tailnet の端末だけ）。ルーターは触らない。上流は DoH の Quad9（`https://dns.quad9.net/dns-query`） | base が止まっても家のネットは無事 |
| Q3 | URL は**ポートで分ける**：Grafana は `https://base…ts.net/`、AdGuard Home は `:8443`、Prometheus は `:9443`。中のサービスは `127.0.0.1` だけで待つ | ts.net の証明書はサブドメインが使えない。ポートなら各サービスのパスの設定がいらない |
| Q4 | AdGuard Home の画面は中では **3001 番**。外からは `:8443` | Grafana の 3000 とずらす |
| Q5 | 証明書は **Caddy の Tailscale 連携**（NixOS で `permitCertUid` の 1 行）。管理画面で HTTPS 証明書を有効にする | 更新を自分で回さなくてよい |
| Q6 | バックアップは **restic** | 暗号化される。あとで家の外にも送れる |
| Q7 | 守るのは Postgres（毎日 `pg_dump`）と Grafana。**毎日 7 個＋毎週 4 個**残す。k3s（マニフェストは git）、Prometheus のデータ、`/home` は対象外 | 作り直せないデータだけに絞る |
| Q9 | base 自身のデータは **lab の `/srv` にもコピー**（2 台で預け合う） | 同じディスクに置いても故障には効かない |
| Q10 | Prometheus は **30 秒ごと、30 日残す**。最初は node exporter だけ。Grafana のダッシュボード「Node Exporter Full」を Nix で入れる | 小さく始める |
| Q11 | まずは **base が healthchecks.io（無料枠）に定期的に知らせる**だけ。止まったらメールが来る | 監視している base 自身が止まっても気づける |
| Q12 | Postgres は最初は **lab の NixOS に直接** | まず動かす。k3s の中で動かすのはあとで練習として |
| Q13 | k3s の Traefik と ServiceLB は**そのまま使う** | よくある構成を練習できる |
| Q14 | incus のストレージは `/srv` の下に btrfs、VM のネットワークは **`incusbr0` の NAT**、Web UI はなし（コマンドで練習）。nftables を有効にして k3s とぶつからないか確かめる | USB-LAN でブリッジを作るのは面倒 |
| Q15 | 全部を同時には動かさない。k3s は約 1.5GB、Postgres は 1GB、VM は 1 台 2GB まで。使うときだけ起動 | RAM が 8GB しかない |
| Q16 | データは **`/var/lib` のまま**（NixOS の初期値） | バックアップするパスをはっきり書いておけば十分 |
| Q18 | IP は**ルーターで DHCP 予約できるならする** | できなくても tailnet の名前で困らない |
| Q19 | Tailscale の ACL は最初は初期値（自分しかいない）。**Tailscale SSH は使わない** | sshd を触るのも練習 |
| Q20 | シークレットは **sops-nix**。Grafana のパスワードを入れるときに導入 | 必要になったときに入れる |
| Q21 | base に **Cockpit** を入れる（2026-11-30）。ポートは初期値の 9090 を **9190** にずらし、9090 は Prometheus のままにする | サーバーの中を画面で見られる。Prometheus の 9090 は Grafana の設定や資料が前提にしている決まりの番号なので、人がブラウザで開くだけの Cockpit をずらすほうが手間が少ない。9091〜9094 は Pushgateway・Alertmanager がよく使うので避けた |
| Q22 | base は**有線に加えて Wi-Fi でもつなぐ**（2026-11-30）。NetworkManager に有線と Wi-Fi を任せ、Wi-Fi の SSID とパスワードはリポジトリに書かずに一度だけ `nmcli` でつないで base の中に保存する。Wi-Fi の省電力は切る。firewall は有線と同じ | 手軽に置き場所を選べるようにしたい。sops-nix はまだ入れていないのでパスワードを git に入れない形にした。Cockpit のネットワークの画面も使える |
| Q23 | **NetworkManager・tmux・Cockpit を lab にも入れ、2 台を同じにする**（2026-12-01）。3 つのモジュールは `common.nix` から読む。Cockpit の Origins は `networking.hostName` から作る。ポートは同じ 9190 で、LAN には開けない | 「lab も無線でつなぎたい。なぜ同じ設定じゃないのか」。lab は base に入れる前に試す機械なので、同じでないと試しにならない |
| Q24 | **役割分担**（2026-12-02）：MacBook＝メインPC、base＝ホームサーバー（司令塔）、lab＝ラボサーバー（実験用）、スマホ・iPad＝手元の端末。司令塔は常駐の Orca と bot「domm」、Mac には bot「dango」が残る。判断のコツは「Mac でしかできない → メインPC、重い → ラボサーバー、それ以外 → ホームサーバー」（「[8. 役割分担](#8-役割分担)」） | Mac を閉じても司令塔が動き続ける。RAM 8GB の base には重いものを載せない |

## あとでやること

| # | やること | 今の状態 |
| --- | --- | --- |
| Q8 | 家の外へのコピー（restic で Cloudflare R2 など） | 最初はやらない。慣れたら。それまでは家の中の 2 台にだけある |
| Q11 | Alertmanager＋ntfy（iPhone への通知） | まずは healthchecks.io のメールだけ |
| Q17 | btrfs のスナップショット | やらない。設定は NixOS の世代で戻せる |

## これからの PR の順番（案）

1. **base の DNS＋Caddy**：AdGuard Home、Caddy（Tailscale の証明書、ポートで振り分け）。Tailscale の管理画面で HTTPS 証明書と DNS（base）を設定する。
2. **監視**：Prometheus＋Grafana（Node Exporter Full）＋healthchecks.io への知らせ。
3. **lab の Postgres**：NixOS に直接、毎日の `pg_dump`。
4. **restic**：base と lab で預け合う（Postgres・Grafana）。
5. **incus**：`/srv` の下の btrfs、`incusbr0` の NAT、nftables。
6. **k3s**：Traefik・ServiceLB はそのまま。incus とぶつからないか確かめる。
7. **sops-nix**：Grafana のパスワードを入れるとき。

順番について気をつけること：Grafana（2）と restic（4）も秘密（管理者のパスワード、restic のパスワード）を使いますが、sops-nix は 7 で入れます。それまでは秘密を git に入れず、各機械に手で置いたファイルから読むようにします。

## 図の直し方

D2（<https://d2lang.com>）で書いています。`docs/design/*.d2` を直したら、SVG を書き出し直してコミットします。

```sh
docs/design/render.sh                  # docs/design/*.svg を書き出す
docs/design/render.sh png /tmp/design  # 見た目の確認用に PNG を書き出す（コミットしない）
```

- レイアウトは `elk` です（`tala` はライセンスが要るので使いません）。
- 色と線の種類は [`design/_style.d2`](design/_style.d2) にまとめていて、各図の先頭で読み込んでいます。
- アイコンは [`design/icons/`](design/icons/) の SVG を相対パスで使っています（描き出すたびにネットから取りません）。d2 が SVG に埋め込むので、書き出した SVG はそれだけで表示できます。出どころとライセンスは [`design/icons/README.md`](design/icons/README.md)。
