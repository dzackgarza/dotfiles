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
export DIRNAV_ROOT="$HOME" DIRNAV_MAX_DEPTH=6 DIRNAV_DEBUG=0
export DIRENV_LOG_FORMAT=

export OLLAMA_NUM_GPU=999
export ZES_ENABLE_SYSMAN=1
export SYCL_CACHE_PERSISTENT=1
export OLLAMA_KEEP_ALIVE=30m
export OLLAMA_MAX_LOADED_MODELS=1

export FZF_CTRL_T_COMMAND="find . -name .git -prune -o -name node_modules -prune -o -name __pycache__ -prune -o -name .pytest_cache -prune -o -name venv -prune -o -name .venv -prune -o -name env -prune -o -name .env -prune -o -name dist -prune -o -name build -prune -o -name .mypy_cache -prune -o -name .tox -prune -o -name .local -prune -o -name .cache -prune -o -name .cargo -prune -o -name .npm -prune -o -name .yarn -prune -o -name .composer -prune -o -name .gradle -prune -o -name .m2 -prune -o -name .nuget -prune -o -name target -prune -o -name vendor -prune -o -name .bundle -prune -o -type f -print -o -type d -print"

[[ ! -f ~/.config/zsh/base16-theme.zsh ]] || source ~/.config/zsh/base16-theme.zsh
[[ ! -f ~/.config/dircolors ]] || eval "$(dircolors -b ~/.config/dircolors)"
[[ ! -s ~/.config/base16-shell/profile_helper.sh ]] || source ~/.config/base16-shell/profile_helper.sh
