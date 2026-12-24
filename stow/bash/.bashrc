[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

case ":$PATH:" in
    *":$HOME/.fzf/bin:"*) ;;
    *) PATH="$PATH:$HOME/.fzf/bin" ;;
esac
eval "$(fzf --bash)"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

export GIT_EDITOR="echo"
export GIT_MERGE_AUTOEDIT=no
export EDITOR="echo"
export VISUAL="echo"
alias git-pull-fast="git pull --no-edit --strategy-option=theirs"
alias git-merge-fast="git merge --no-edit --strategy-option=theirs"
export PATH="$HOME/gitclones/dotfiles/bin/llm-scripts:$PATH"

source "$HOME/.shinit"

source "$HOME/.profile"
[[ -f ~/.bash-preexec.sh ]] && source ~/.bash-preexec.sh
eval "$(atuin init bash)"
export QWEN_SYSTEM_MD=/home/dzack/ai/opencode/agents/interactive.md

alias tmux-resurrect='tmr'
# Tmux agent session resurrection aliases
alias tmux-resurrect='tmr'
