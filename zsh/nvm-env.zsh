export NVM_SYMLINK_CURRENT=true
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    source "$NVM_DIR/nvm.sh" --no-use
    if [[ -o login || ! -x "$NVM_DIR/current/bin/node" ]]; then
        nvm use --silent default >/dev/null
    else
        export NVM_BIN="${NVM_DIR}/current/bin"
        export NVM_INC="${NVM_DIR}/current/include/node"
        path=("$NVM_BIN" $path)
    fi
fi
