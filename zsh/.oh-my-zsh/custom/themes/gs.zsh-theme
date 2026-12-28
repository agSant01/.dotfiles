# Two-line prompt: user, ssh host (remote only), cwd, git branch + state, runtime versions for the project in cwd, exit code;
# line 2 adds background jobs.
# Git counts come from ~/.bash_scripts/git.pl (needs perl); node needs the nvm plugin, go the golang plugin.

# Git segment in the style of the old ~/.bash_scripts/git-prompt.sh, counts from its git.pl parser:
#   git:(branch↓behind↑ahead|●staged ✖conflicts ✚changed …untracked ⚑stashes) or ✔ when clean.
# Runs in the background, so the extra git/shasum calls here never delay the prompt.
_gs_git_status() {
  local st; st=$(git status --porcelain --branch 2>/dev/null) || return  # not a repo
  local -a n; n=(${=$(print -r -- "$st" | perl ~/.bash_scripts/git.pl)})  # changed conflicts staged untracked ahead behind
  local branch=$(git_current_branch)
  if [[ -z $branch ]]; then branch=$(git rev-parse --short HEAD 2>/dev/null)  # detached HEAD
  elif (( $+functions[_shorten_branch_name] )); then branch=$(_shorten_branch_name "$branch" 20)  # from ~/.bash_scripts/git-prompt.sh
  fi
  local -i stash=$(git rev-list --walk-reflogs --count refs/stash 2>/dev/null)
  local out="git:(%B%F{yellow}${branch//\%/%%}%b%f"
  (( n[6] )) && out+="↓$n[6]"
  (( n[5] )) && out+="↑$n[5]"
  out+="|"
  (( n[3] )) && out+="%F{red}●$n[3]%f"
  (( n[2] )) && out+="%F{red}✖$n[2]%f"
  (( n[1] )) && out+="%F{blue}✚$n[1]%f"
  (( n[4] )) && out+="…$n[4]"
  (( stash )) && out+="%B%F{blue}⚑$stash%b%f"
  (( n[1] + n[2] + n[3] + n[4] )) || out+="%B%F{green}✔%b%f"
  print -rn -- "$out) "
}
# Run it in the background like Oh My Zsh's own git_prompt_info; the prompt redraws when it lands.
(( $+functions[_omz_register_handler] )) && _omz_register_handler _gs_git_status

ZSH_THEME_GO_PROMPT_PREFIX="%F{cyan}go:("
ZSH_THEME_GO_PROMPT_SUFFIX=")%f "

# Bun cream (#fbf0df, the bun in its logo). A bun lockfile means bun runs the project, so show bun instead of node.
_gs_js() {
  if [[ -f bun.lock || -f bun.lockb ]] && (( $+commands[bun] )); then
    print -n "%F{#fbf0df}bun:($(bun --version))%f "
  elif [[ -f package.json ]] && (( $+functions[nvm_prompt_info] )); then
    print -n "%F{green}node:($(nvm_prompt_info))%f "
  fi
}

_gs_go() {
  [[ -f go.mod ]] && (( $+functions[go_prompt_info] )) && go_prompt_info
}

# Command duration: shown as "took 12 s" when the last command ran 3 s or longer.
zmodload zsh/datetime
autoload -Uz add-zsh-hook
_gs_preexec() { _gs_start=$EPOCHREALTIME }
_gs_precmd() {
  _gs_took=
  (( ${+_gs_start} )) || return  # empty Enter: preexec didn't run, so nothing to show
  local -i s=$(( EPOCHREALTIME - _gs_start ))
  unset _gs_start
  (( s >= 3 )) || return
  if (( s >= 3600 )); then _gs_took="$(( s / 3600 )) h $(( s % 3600 / 60 )) min"
  elif (( s >= 60 )); then _gs_took="$(( s / 60 )) min $(( s % 60 )) s"
  else _gs_took="$s s"
  fi
}
add-zsh-hook preexec _gs_preexec
add-zsh-hook precmd _gs_precmd

# Line 1 is "where" + "info"; if it would overflow the terminal, info moves to its own line.
_gs_line() {
  local rc=$?  # status of the user's last command; captured before anything here resets it
  local where='%F{red}@%n%f '
  [[ -n $SSH_CONNECTION ]] && where+='%F{magenta}ssh:(%m)%f '
  where+='%F{blue}pwd:(%~)%f '
  local info="${_OMZ_ASYNC_OUTPUT[_gs_git_status]-$(_gs_git_status)}$(_gs_js)$(_gs_go)"  # sync fallback until the first async result
  [[ -n $_gs_took ]] && info+="%F{245}took $_gs_took%f "
  (( rc )) && info+="%F{red}($rc)%f"
  # Visible width: expand prompt escapes, then strip zero-width colour/style sequences.
  local zero='%([BSUbfksu]|([FK]|){*})'
  if [[ -n $info ]] && (( ${#${(S%%)${:-$where$info}//$~zero/}} > COLUMNS )); then
    print -rn -- "$where"$'\n'"$info"
  else
    print -rn -- "$where$info"
  fi
}

# Single quotes: $(...) runs at each prompt, not once at load.
PROMPT='$(_gs_line)
%(1j.%F{yellow}✦%j%f .)%(?.%F{green}.%F{red})$%f '
