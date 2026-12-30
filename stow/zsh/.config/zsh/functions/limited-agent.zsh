# A scope inherits the terminal, pipes and project environment. Bubblewrap
# replaces just the scratch mounts and exposes existing desktop sockets.
_limited_agent() {
    emulate -L zsh
    local agent=$1
    shift
    local bridge="/tmp/claude-mcp-browser-bridge-$USER"
    XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$UID} \
        systemd-run --user --scope --quiet --collect --expand-environment=no \
        --description="$agent" \
        -p MemoryMax=4G -p MemorySwapMax=0 -p CPUQuota=200% -p TasksMax=512 \
        -- bwrap --dev-bind / / --chdir "$PWD" \
        --perms 01777 --size $((256 * 1024 * 1024)) --tmpfs /tmp \
        --perms 01777 --size $((64 * 1024 * 1024)) --tmpfs /var/tmp \
        --ro-bind-try /tmp/.X11-unix /tmp/.X11-unix \
        --ro-bind-try "/tmp/tmux-$UID" "/tmp/tmux-$UID" \
        --ro-bind-try "$bridge" "$bridge" \
        --ro-bind /etc/ssh/ssh_config.d /tmp/.host-ssh_config.d \
        --tmpfs /etc/ssh/ssh_config.d \
        --perms 0700 --dir /tmp/agent-scratch \
        --setenv TMPDIR /tmp/agent-scratch --setenv TMP /tmp/agent-scratch \
        --setenv TEMP /tmp/agent-scratch --setenv CLAUDE_CODE_TMPDIR /tmp \
        -- /bin/sh -ec '
            # Codex forwards TMPDIR but filters custom environment variables.
            identity=$(stat -c "%d-%i" /tmp/agent-scratch)
            mkdir -m 700 "/tmp/.agent-scratch-$identity"
            # Root-owned files belong to nobody here, and ssh refuses an included
            # file that neither root nor the user owns. Give it copies the user owns.
            for include in /tmp/.host-ssh_config.d/*; do
                if [ -e "$include" ]; then cp -L "$include" /etc/ssh/ssh_config.d/; fi
            done
            exec "$@"
        ' limited-agent "$agent" "$@"
}

codex() {
    # Keep local work inside the scope even when a shared server is running.
    (( ${@[(I)--no-daemon]} )) || set -- --no-daemon "$@"
    _limited_agent codex "$@"
}

claude() {
    _limited_agent claude "$@"
}

# Explicit shortcuts for unattended sessions. Bare commands keep their prompts.
alias cx='codex --yolo --search'
alias cl='claude --dangerously-skip-permissions'
