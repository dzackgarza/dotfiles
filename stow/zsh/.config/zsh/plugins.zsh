source ~/.zinit/bin/zinit.zsh
zinit light zsh-users/zsh-autosuggestions
zinit light zsh-users/zsh-history-substring-search
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-syntax-highlighting

zinit light junegunn/fzf
export FZF_CTRL_T_COMMAND="find . -regextype posix-extended \
  -regex '.*/([.]git|node_modules|__pycache__|[.]pytest_cache|[.]?venv|[.]?env|dist|build|[.]mypy_cache|[.]tox|[.]local|[.]cache|[.]cargo|[.]npm|[.]yarn|[.]composer|[.]gradle|[.]m2|[.]nuget|target|vendor|[.]bundle)' \
  -prune -o -type f -print -o -type d -print"
if [[ -t 0 ]]; then
    eval "$(fzf --zsh)"
fi
zinit ice modifiers silent
zinit light agkozak/zsh-z
