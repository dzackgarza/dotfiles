export PNPM_HOME="$HOME/.local/share/pnpm"
export CARGO_HOME="$HOME/.cargo"
export PAPERSPACE_INSTALL="$HOME/.paperspace"

source ~/.atuin/bin/env
path=(
    ~/.npm-global/bin ~/.claude/bin ~/.opencode/bin
    ~/.sage/local/bin "$PAPERSPACE_INSTALL/bin" "$PNPM_HOME" "$CARGO_HOME/bin"
    ~/.cabal/bin ~/.jenv/bin ~/anaconda3/bin ~/anaconda/bin
    "${DOTFILES_ROOT:-$HOME/gitclones/dotfiles}/bin" ~/gitclones/dotfiles/bin/llm-scripts
    $path ~/.lmstudio/bin
)

if (( $+commands[jenv] )); then
    eval "$(jenv init -)"
fi
if (( $+commands[rbenv] )); then
    eval "$(rbenv init - zsh)"
fi
[[ -o login ]] || source ~/gitclones/dotfiles/zsh/nvm-env.zsh
source ~/.pathrc
path=(~/.local/bin ~/.kimi-code/bin ~/.grok/bin ~/.pandoc/bin $path)
