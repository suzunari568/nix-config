# 電源につないでいるとき（AC）だけ、Mac 本体の自動スリープを止める。
# 外出中に家に置いた Mac を iPad mini の Jump Desktop から操作できるようにするため。
# バッテリーのとき（pmset -b）と画面のスリープ（displaysleep）、womp は変えない。
#
# nix-darwin の power.sleep.computer は使わない。中身が
# `systemsetup -setComputerSleep` で、AC とバッテリーの両方を変えてしまうため。
# 蓋を閉じてもスリープさせない disablesleep も使わない。
#
# `pmset -c sleep 0` は何度実行しても同じ状態になる。
# nix-darwin は決まった名前の activation script しか実行しないので postActivation に書く。
{ ... }:
{
  system.activationScripts.postActivation.text = ''
    echo "setting computer sleep to never on AC power..." >&2
    /usr/bin/pmset -c sleep 0
  '';
}
