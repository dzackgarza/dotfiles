setopt complete_in_word always_to_end menu_complete complete_aliases
fpath+=(~/.zfunc)
zmodload zsh/complist
autoload -Uz compinit bashcompinit
() {
    local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
    [[ -d $cache ]] || mkdir -p "$cache"
    compinit -d "$cache/zcompdump-$ZSH_VERSION"
    zstyle ':completion:*' cache-path "$cache/completion-cache"
}
bashcompinit

zstyle ':completion:*:warnings' format 'No matches for: %d'
zstyle ':completion:*:cd:*' ignore-parents parent pwd
zstyle ':completion:*:cd:*' special-dirs true
zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*' completer _complete _match _approximate
zstyle ':completion:*:match:*' original only
zstyle ':completion:*:approximate:*' max-errors 1 numeric
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%B%d%b'
zstyle ':completion:*' use-cache on
[[ ! -s ~/.bun/_bun ]] || source ~/.bun/_bun
