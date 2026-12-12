#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc



[ ! -f "$HOME/.x-cmd.root/X" ] || . "$HOME/.x-cmd.root/X" # boot up x-cmd.

. "$HOME/.atuin/bin/env"
. "$HOME/.cargo/env"

# Added by LM Studio CLI (lms)
export PATH="$PATH:/home/dzack/.lmstudio/bin"
# End of LM Studio CLI section



# Added by Antigravity CLI installer
export PATH="/home/dzack/.local/bin:$PATH"

. "$HOME/.local/share/../bin/env"
