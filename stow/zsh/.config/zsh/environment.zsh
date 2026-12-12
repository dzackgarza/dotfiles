export PERL5LIB="$HOME/perl5/lib/perl5${PERL5LIB:+:$PERL5LIB}"
export PERL_LOCAL_LIB_ROOT="$HOME/perl5${PERL_LOCAL_LIB_ROOT:+:$PERL_LOCAL_LIB_ROOT}"
export PERL_MB_OPT="--install_base $HOME/perl5"
export PERL_MM_OPT="INSTALL_BASE=$HOME/perl5"

export GIT_EDITOR=echo GIT_MERGE_AUTOEDIT=no
export EDITOR=nvim VISUAL=nvim
export XDG_DATA_DIRS="$HOME/.local/share/:$XDG_DATA_DIRS"
export XDG_PICTURES_DIR="$HOME/Screenshots/"
export GP_DATA_DIR=/usr/share/pari
export QWEN_SYSTEM_MD="$HOME/ai/opencode/agents/interactive.md"
export DIRENV_LOG_FORMAT=

export OLLAMA_NUM_GPU=999
export ZES_ENABLE_SYSMAN=1
export SYCL_CACHE_PERSISTENT=1
export OLLAMA_KEEP_ALIVE=30m
export OLLAMA_MAX_LOADED_MODELS=1

[[ ! -f ~/.config/zsh/base16-theme.zsh ]] || source ~/.config/zsh/base16-theme.zsh
[[ ! -f ~/.config/dircolors ]] || eval "$(dircolors -b ~/.config/dircolors)"
[[ ! -s ~/.config/base16-shell/profile_helper.sh ]] || source ~/.config/base16-shell/profile_helper.sh
