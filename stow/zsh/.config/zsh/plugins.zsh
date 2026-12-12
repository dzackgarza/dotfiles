source ~/.zinit/bin/zinit.zsh
zinit light zsh-users/zsh-autosuggestions
zinit light zsh-users/zsh-history-substring-search
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-syntax-highlighting

zinit light junegunn/fzf
if [[ -t 0 ]]; then
    eval "$(fzf --zsh)"
fi
zinit ice modifiers silent
zinit light agkozak/zsh-z
