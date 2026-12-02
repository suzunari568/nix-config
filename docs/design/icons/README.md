# 図のアイコン

`docs/design/*.d2` から相対パス（`icons/<名前>.svg`）で使っているアイコンです。
描き出すたびにネットから取らないように、ここに置いています。d2 は SVG を描き出すときにアイコンを埋め込みます。

元の SVG から変えたのは、色と大きさ（`fill` / `stroke` と `width` / `height`）だけです。

## ブランドのロゴ：Simple Icons 16.37.0

<https://simpleicons.org/>（npm の `simple-icons@16.37.0`、`icons/<slug>.svg`）。
Simple Icons のアイコンは **CC0 1.0** です。ただし NixOS のロゴは **CC BY 4.0** です（下の表）。
色は、Simple Icons にある各ブランドの色を付けました。
ロゴの商標はそれぞれの持ち主のものです。この図では、そのソフトを指す目印として使っています。

| ファイル | 何を指すか | slug | ライセンス |
| --- | --- | --- | --- |
| `nixos.svg` | NixOS（base・lab） | `nixos` | CC BY 4.0（NixOS のロゴ、作者 Tim Cuthbertson。<https://github.com/NixOS/nixos-artwork>、ブランドガイド <https://brand.nixos.org/>） |
| `tailscale.svg` | Tailscale・tailscaled・tailscale0 | `tailscale` | CC0 1.0 |
| `caddy.svg` | Caddy | `caddy` | CC0 1.0 |
| `adguard.svg` | AdGuard Home（DNS） | `adguard` | CC0 1.0 |
| `prometheus.svg` | Prometheus・node exporter | `prometheus` | CC0 1.0 |
| `cockpit.svg` | Cockpit（base の管理画面） | `cockpit` | CC0 1.0 |
| `grafana.svg` | Grafana | `grafana` | CC0 1.0 |
| `postgresql.svg` | Postgres | `postgresql` | CC0 1.0 |
| `k3s.svg` | k3s | `k3s` | CC0 1.0 |
| `ubuntu.svg` | Ubuntu の VM | `ubuntu` | CC0 1.0 |
| `incus.svg` | incus（Linux Containers のロゴ） | `linuxcontainers` | CC0 1.0 |
| `apple.svg` | Mac | `apple` | CC0 1.0 |
| `github.svg` | GitHub | `github` | CC0 1.0 |
| `ntfy.svg` | ntfy（あとで） | `ntfy` | CC0 1.0 |

## 汎用のアイコン：Lucide 1.80.0

<https://lucide.dev/>（npm の `lucide-static@1.80.0`、`icons/<名前>.svg`）。**ISC License** です。
全文は [LICENSE-lucide.txt](LICENSE-lucide.txt) にあります（一部のアイコンは Feather 由来で MIT）。線の色は `#37474F` にしました。

| ファイル | 何を指すか | Lucide の名前 |
| --- | --- | --- |
| `laptop.svg` | ノート PC（base・lab） | `laptop` |
| `smartphone.svg` | iPhone（スマホ） | `smartphone` |
| `router.svg` | 家のルーター・USB-LAN・ブリッジ | `router` |
| `cloud.svg` | インターネット・cache.nixos.org・家の外のコピー | `cloud` |
| `key.svg` | sshd（鍵だけ） | `key-round` |
| `disk.svg` | ディスク・`/srv`・スナップショット | `hard-drive` |
| `backup.svg` | バックアップ | `database-backup` |
| `bell.svg` | アラート | `bell` |
| `user.svg` | オーナー | `user` |
| `globe.svg` | 上流 DNS | `globe` |
| `heartbeat.svg` | healthchecks.io・死活監視の知らせ | `heart-pulse` |
| `bot.svg` | bot（domm・dango・chappy） | `bot` |
| `devices.svg` | 手元の端末（スマホ・iPad） | `tablet-smartphone` |
| `flask.svg` | ラボサーバー（実験用） | `flask-conical` |

## アイコンを足すとき

1. Simple Icons にあれば、それを使います（`https://cdn.jsdelivr.net/npm/simple-icons@16.37.0/icons/<slug>.svg`）。`<svg` に `width="64" height="64" fill="#<ブランドの色>"` を足します。
2. 無ければ、Lucide の汎用アイコンを使います（`https://cdn.jsdelivr.net/npm/lucide-static@1.80.0/icons/<名前>.svg`）。`stroke="currentColor"` を `#37474F` に、大きさを 64 にします。
3. この README の表に 1 行足します。
