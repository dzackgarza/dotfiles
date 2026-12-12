path=(
    $HOME/.local/bin
    $HOME/.cabal/bin
    $HOME/bin
    $HOME/.jenv/bin
    $HOME/anaconda3/bin
    $HOME/anaconda/bin
    ${DOTFILES_ROOT:-$HOME/dotfiles}/bin
    $path
)

export PATH

if command -v jenv >/dev/null; then
    eval "$(jenv init -)"
fi

if command -v rbenv >/dev/null; then
    eval "$(rbenv init - zsh)"
fi

setopt extended_history
setopt hist_ignore_dups
setopt hist_ignore_all_dups
setopt hist_find_no_dups
setopt hist_save_no_dups
setopt share_history
setopt hist_reduce_blanks

setopt auto_cd
setopt auto_pushd
setopt pushd_ignore_dups

zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%B%d%b'
zstyle ':completion:*:warnings' format 'No matches for: %d'

zstyle ':completion:*:cd:*' ignore-parents parent pwd
zstyle ':completion:*:cd:*' special-dirs true
zstyle ':completion:*' squeeze-slashes true

zstyle ':completion:*' completer _complete _match _approximate
zstyle ':completion:*:match:*' original only
zstyle ':completion:*:approximate:*' max-errors 1 numeric

setopt pushd_minus
setopt complete_in_word
setopt always_to_end
setopt menu_complete

setopt aliases
setopt completealiases
setopt nobanghist
setopt interactive_comments
setopt extended_glob
setopt no_beep
setopt no_flow_control

autoload -U up-line-or-beginning-search
autoload -U down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' forward-word

bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[3~' delete-char

if (( $+functions[fzf-history-widget] )); then
    bindkey '^R' fzf-history-widget
    bindkey -M viins '^R' fzf-history-widget
else
    bindkey '^R' history-incremental-search-backward
    bindkey -M viins '^R' history-incremental-search-backward
fi

if ! functions -S bashcompinit >/dev/null 2>&1; then
    autoload -U +X bashcompinit && bashcompinit
fi

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%B%d%b'

zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path ${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completion-cache

if [[ -r '/usr/share/doc/pkgfile/command-not-found.zsh' ]]; then
    source '/usr/share/doc/pkgfile/command-not-found.zsh'
fi
    bindkey '^[[A' history-substring-search-up
    bindkey '^[OA' history-substring-search-up
    bindkey '^[[B' history-substring-search-down
    bindkey '^[OB' history-substring-search-down
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
[[ -f ~/.config/zsh/local.zsh ]] && source ~/.config/zsh/local.zsh
