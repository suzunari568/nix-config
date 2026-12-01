# 外出先から ssh shuya@base（または lab）で入って作業するための道具。base・lab 共通（common.nix から読む）。
# tmux：SSH が切れても中の作業は残り、入り直して `tmux new -A -s main` で続きから再開できる。
# エディタは vim（common.nix で入っている）。EDITOR も vim にする。
{ ... }:
{
  programs.tmux = {
    enable = true;
    clock24 = true;
    historyLimit = 10000;
    # Esc の待ちをなくす（vim で Esc が遅れないように）
    escapeTime = 10;
    # 色が正しく出るように（初期値は screen）
    terminal = "tmux-256color";
    extraConfig = ''
      # マウスでペインの選択・スクロール
      set -g mouse on
    '';
  };

  programs.vim = {
    enable = true;
    defaultEditor = true;
  };
}
