# NetworkManager：有線と Wi-Fi の両方を任せる。base・lab 共通（common.nix から読む）。
# Wi-Fi の SSID とパスワードはリポジトリに書かない。オーナーが一度だけ nmcli でつなぎ、
# /etc/NetworkManager/system-connections/ に保存させる（docs/homelab.md の「Wi-Fi」）。SSID はホストごとに別々に保存される。
{ username, ... }:
{
  networking.networkmanager = {
    enable = true;
    # 常時つないでおくサーバーなので、Wi-Fi の省電力は切る（切れやすさ・遅れを避ける）。
    wifi.powersave = false;
  };
  # NetworkManager を入れると networking.useDHCP は false になり（common.nix の mkDefault より強い）、
  # dhcpcd の代わりに NetworkManager が有線（初期の「Wired connection」）も DHCP でつなぐ。

  # 携帯回線のモデムは使わない（NetworkManager のモジュールの初期値は有効）。
  networking.modemmanager.enable = false;

  # sudo なしで nmcli を使えるように。
  users.users.${username}.extraGroups = [ "networkmanager" ];

  # firewall は common.nix のまま：interfaces を指定していないので wlan にも同じ（22/tcp と 41641/udp だけ）。
}
