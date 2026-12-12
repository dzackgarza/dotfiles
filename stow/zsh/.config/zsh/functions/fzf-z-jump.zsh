_fzf_z_widget() {
  local dir
  dir=$(z -l | fzf +s --tac | awk '{print $2}') && cd "$dir"
  zle reset-prompt
}

_fzf_enhanced_nav() {
  local query="$*" exact_match part

  if [[ -n $query && -d "$HOME/$query" ]]; then
    print -r -- "$HOME/$query"
    return
  fi

  if [[ -n $query && $query != */* ]]; then
    exact_match=$(command find "$HOME" -name '.*' -prune -o -type d -name "$query" -print -quit)
    if [[ -n $exact_match ]]; then
      print -r -- "$exact_match"
      return
    fi
  fi

  if [[ $query == */* ]]; then
    local -a parts=(${(s:/:)query})
    local current_path="$HOME"

    for part in "${parts[@]}"; do
      local found=""

      if [[ -d "$current_path/$part" ]]; then
        found="$part"
      else
        found=$(command find "$current_path" -maxdepth 1 -type d -iname "${part}*" -not -path '*/.*' -print -quit 2>/dev/null)
        found="${found##*/}"
      fi

      if [[ -n "$found" && -d "$current_path/$found" ]]; then
        current_path+="/$found"
      else
        current_path+="/$part"
        break
      fi
    done

    if [[ -d "$current_path" ]]; then
      echo "$current_path"
      return 0
    fi
  fi

  local selected

  selected=$(command find "$HOME" -name '.*' -prune -o -type d -print | \
    while read -r dir; do
      local score=0
      local dirname="${dir##*/}"
      local lc_dirname="${(L)dirname}"
      local lc_query="${(L)query}"

      if [[ "$lc_dirname" == "$lc_query" ]]; then
        score=$((score + 1000))
      elif [[ "$lc_dirname" == "$lc_query"* ]]; then
        local remaining=${lc_dirname:${#lc_query}}
        score=$((score + 800 + (${#lc_query} * 10) - ${#remaining}))
      elif [[ "$lc_query" == "$lc_dirname"* ]]; then
        score=$((score + 600 + ${#lc_dirname}))
      elif [[ "$dir" == *"/$lc_query"* ]]; then
        score=$((score + 400))
      else
        local i=0
        local j=0
        local matched_chars=0
        local path_lc="${(L)dir}"

        while [[ $i -lt ${#lc_query} && $j -lt ${#path_lc} ]]; do
          if [[ "${lc_query[$i+1]}" == "${path_lc[$j+1]}" ]]; then
            ((i++))
            ((matched_chars++))
          fi
          ((j++))
        done

        if [[ $i -eq ${#lc_query} ]]; then
          score=$((score + 200 + (matched_chars * 10)))
        else
          score=$((score + 100))
        fi
      fi

      local slashes=${dir//[^\/]}
      local depth=${#slashes}
      score=$((score - (depth * 2)))

      if [[ "$lc_query" == *" "* ]]; then
        local -a query_parts=(${=lc_query})
        local -a dir_parts=(${(s:/:)dir})
        local part_matches=0

        for q in "${query_parts[@]}"; do
          for d in "${dir_parts[@]}"; do
            if [[ "${(L)d}" == "$q"* ]]; then
              ((part_matches++))
              break
            fi
          done
        done

        score=$((score + (part_matches * 50)))
      fi

      printf "%d %s\n" "$score" "$dir"
    done | sort -nr | cut -d' ' -f2- | \
    fzf --height 40% --layout=reverse --border --query="$query" --preview='ls -F {}')

  if [[ -n "$selected" ]]; then
    echo "$selected"
    return 0
  fi

  return 1
}

_fzf_cd_subdir() {
  local dir
  dir=$(_fzf_enhanced_nav "$BUFFER")

  if [[ -n "$dir" ]]; then
    cd "$dir"
    zle reset-prompt
  fi
}

_fzf_insert_subdir() {
  local dir
  dir=$(_fzf_enhanced_nav "$BUFFER")

  if [[ -n "$dir" ]]; then
    if [[ "$dir" == "$HOME"/* ]]; then
      dir="~${dir#$HOME}"
    fi
    LBUFFER+="${(q)dir}"
  fi

  zle reset-prompt
}

if [[ -o interactive && -z $ZSH_FZF_JUMP_NO_WIDGET ]]; then
  zle -N _fzf_z_widget
  zle -N _fzf_cd_subdir
  zle -N _fzf_insert_subdir
  bindkey '^G' _fzf_z_widget
  bindkey '^[t' _fzf_cd_subdir
  bindkey '^[T' _fzf_insert_subdir
  bindkey '^[^T' _fzf_insert_subdir
fi
