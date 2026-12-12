if [[ $- == *i* ]]; then
    source "$HOME/.bashrc"
else
    source "$HOME/.shinit"
    source "$HOME/.profile"
fi
