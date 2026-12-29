alias vim=nvim
alias r=yazi
alias cp='cp -i'
alias empty-trash=trash-empty

alias ls='ls --color=always -l'
alias l='exa --long --header --icons --sort=type --color=always -al'
alias ll='exa -lgh --icons --color=always --sort=type'
alias la='exa -lgha --icons --color=always --sort=type'
alias tr='exa --tree --level 3 --icons'
alias agti='ag --noaffinity'
alias re='rg --smart-case --no-heading --color=auto -C 2'
alias diff='diff --color=auto'

alias yay='yay --noconfirm'
alias ping='grc ping'
alias qutebrowser='qutebrowser --restore mysession'
alias latexmk='latexmk -gg -pdf'
alias tmux-resurrect=tmr
alias commits="git log --oneline | rofi -dmenu -l 20 | cut -d' ' -f1 | xargs -r git checkout"

if [[ $OSTYPE == linux* ]]; then
    source ~/.config/zsh/functions/limited-agent.zsh
fi
