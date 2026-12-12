#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

[ -f ~/.fzf.bash ] && source ~/.fzf.bash

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"




export GIT_EDITOR="echo"
export GIT_MERGE_AUTOEDIT=no
export EDITOR="echo"
export VISUAL="echo"
alias git-pull-fast="git pull --no-edit --strategy-option=theirs"
alias git-merge-fast="git merge --no-edit --strategy-option=theirs"
export PATH="$HOME/dotfiles/bin/llm-scripts:$PATH"
export PATH="$HOME/dotfiles/bin/llm-scripts:$PATH"

[ ! -f "$HOME/.x-cmd.root/X" ] || . "$HOME/.x-cmd.root/X" # boot up x-cmd.

. "$HOME/.atuin/bin/env"

[[ -f ~/.bash-preexec.sh ]] && source ~/.bash-preexec.sh
eval "$(atuin init bash)"
. "$HOME/.cargo/env"

# Added by LM Studio CLI (lms)
export PATH="$PATH:/home/dzack/.lmstudio/bin"
# End of LM Studio CLI section
# System prompt override for Qwen CLI
export QWEN_SYSTEM_MD=/home/dzack/ai/opencode/agents/interactive.md


# Added by Antigravity CLI installer
export PATH="/home/dzack/.local/bin:$PATH"

. "$HOME/.local/share/../bin/env"
# Tmux agent session resurrection aliases
alias tmux-resurrect='tmr'
