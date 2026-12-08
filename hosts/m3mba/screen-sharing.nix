# macOS 標準の画面共有（VNC）をオンにする。
# 外出中に、家に置いた Mac を iPad mini の Jump Desktop から Tailscale 越しに VNC で操作するため。
# つなぐときは Mac のユーザー名とパスワードを使う。
#
# nix-darwin には画面共有の option が無いので、services.openssh と同じように launchctl で
# システムの LaunchDaemon を有効にして読み込む。リモートマネジメント（ARD）は有効にしない。
# ファイアウォールやほかの共有設定も変えない。
#
# 何度実行しても同じ状態になる：enable は何度やっても同じで、bootstrap はまだ読み込まれて
# いないときだけ実行する。失敗しても警告を出すだけで、activation 全体は止めない。
# うまくオンにならないときは、システム設定 → 一般 → 共有 → 画面共有 を手でオンにする。
{ ... }:
{
  system.activationScripts.postActivation.text = ''
    echo "enabling macOS Screen Sharing..." >&2
    /bin/launchctl enable system/com.apple.screensharing \
      || echo "warning: launchctl enable system/com.apple.screensharing failed" >&2
    if ! /bin/launchctl print system/com.apple.screensharing >/dev/null 2>&1; then
      /bin/launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist \
        || echo "warning: launchctl bootstrap of com.apple.screensharing failed; turn on Screen Sharing in System Settings > General > Sharing" >&2
    fi
  '';
}
