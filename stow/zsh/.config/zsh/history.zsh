export HISTFILE="$HOME/.zsh_history" HISTSIZE=1000000 SAVEHIST=1000000
[[ -e $HISTFILE ]] || (umask 077 && touch "$HISTFILE")

setopt extended_history share_history hist_fcntl_lock
setopt hist_ignore_all_dups hist_find_no_dups hist_save_no_dups hist_expire_dups_first
setopt hist_ignore_space hist_reduce_blanks
