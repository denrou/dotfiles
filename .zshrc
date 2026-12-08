zmodload zsh/datetime
typeset -g _zsh_t1=$EPOCHREALTIME

# Source a tool's init script from a cache instead of running the tool on every
# new shell. Keyed on the resolved binary path, not its date: Homebrew keeps the
# bottle's mtimes, so an upgrade shows up as a new Cellar path.
_cached_eval() {  # name, binary, init command...
  local cache=~/.cache/zsh/$1.zsh bin=${commands[$2]:A} line; shift 2
  [[ -r $cache ]] && read -r line < $cache
  if [[ $line != "# $bin" ]]; then
    mkdir -p ${cache:h}
    { print -r -- "# $bin"; "$@" } >| $cache
  fi
  source $cache
}
_cached_eval starship starship starship init zsh --print-full-init
_cached_eval direnv direnv direnv hook zsh
_cached_eval zoxide zoxide zoxide init zsh

# Deliberate: shims only, no `rbenv init`, which runs `rbenv rehash` on every new
# shell. Run `rbenv rehash` after a `gem install` that adds a command.
export PATH="$HOME/.rbenv/shims:$PATH"

export PATH="$HOME/.local/bin:/opt/homebrew/opt/rustup/bin:$HOME/.cargo/bin:$PATH"

# Deliberate: -C trusts the dump as is; bin/brew-upgrade rebuilds it every 4 hours.
autoload -Uz compinit && compinit -C
autoload -Uz bashcompinit && bashcompinit

complete -C '/usr/local/bin/aws_completer' aws

# --- AWS profile helpers ---
_prod() {
  export AWS_PROFILE="dsir-saas-prod"
  aws sso login --profile "$AWS_PROFILE"
}

_qual() {
  export AWS_PROFILE="rd-saas-test"
  aws sso login --profile "$AWS_PROFILE"
}

# Deliberate: not `_docker`, which is the name of zsh's docker completion function.
docker-login-centreon() {
  docker login -u droussel --password-stdin docker.centreon.com < "$HOME/.config/docker_centreon_secret.txt"
}

# Bare `task`, or one of its flags (`task --blocked`, `task -a`), runs denrou/work-tooling's
# task-board, the queue laid out to fit the screen. Deliberate: its flags are listed, not every
# `-`/`--` argument, as Taskwarrior has `--version` and filters like `-hold`; a new flag of
# task-board goes in the list too.
# `task work <id>` works the task of that id in a background Claude session: `jira work` for a task
# with a Jira key, a session in ~/code/tasks for one without, whose CLAUDE.md (denrou/work-tooling)
# says how. Deliberate: a function, as a Taskwarrior alias can only name a Taskwarrior command;
# `task work` alone stays the report.
task() {
  if (( $# == 0 )) || [[ $1 == (-b|--blocked|-l|--later|-a|--all|-h|--help) ]]; then
    task-board "$@"
  elif [[ $1 == work && $# -eq 2 && $2 == <-> ]]; then
    local uuid key desc name running
    uuid=$(command task _get $2.uuid) || return
    if [[ -z $uuid ]]; then
      print -u2 "task: no task $2"
      return 1
    fi
    key=$(command task _get $uuid.jira) || return
    desc=$(command task _get $uuid.description) || return
    # Ids renumber when a sync closes a task: name the work before a session starts on it.
    if [[ -n $key ]]; then
      print -u2 "task: working $key ($desc)"
      jira work $key
      return
    fi
    if [[ ! -d ~/code/tasks ]]; then
      print -u2 "task: ~/code/tasks is missing, run denrou/work-tooling's install.sh"
      return 1
    fi
    # Deliberate: a running session is found by its name, as `claude agents` keeps no prompt, and
    # in ~/code/tasks, as the repository sessions a task session starts take the same name.
    name=${desc[1,50]}
    name=${name% }
    running=$(claude agents --json --cwd ~/code/tasks |
      jq -r --arg n "$name" '[.[] | select(.name == $n) | .id][0] // empty')
    if [[ -n $running ]]; then
      print -u2 "task: \"$name\" already runs, claude attach $running"
      return 1
    fi
    print -u2 "task: working \"$desc\" in ~/code/tasks"
    (cd ~/code/tasks && claude --bg -n "$name" "Work on the Taskwarrior task $uuid: $desc")
  else
    command task "$@"
  fi
}

# Word navigation with Option + arrows
bindkey "^[f" forward-word
bindkey "^[b" backward-word

# Beginning / end of line (optional overrides)
bindkey "^[[H" beginning-of-line
bindkey "^[[F" end-of-line

# Key bindings that differ from tmux's defaults.
tmux-keybindings() {
  comm -23 <(tmux list-keys | sort) <(tmux -L defaults -f /dev/null list-keys | sort)
}

# Startup-time log: one line per new interactive shell in ~/.cache/zsh-startup.log,
# from the first line of ~/.zshenv to the first prompt ready for input. A slow tab
# with a fast line here means the time goes before zsh starts, not in zsh.
typeset -g _zsh_t2=$EPOCHREALTIME
_log_startup() {
  add-zle-hook-widget -d line-init _log_startup
  (( ${+_zsh_t0} )) || return  # ~/.zshenv not sourced, e.g. another ZDOTDIR
  local now=$EPOCHREALTIME stamp
  strftime -s stamp '%F %T' $EPOCHSECONDS
  printf '%s  total %5.0fms  env+profile %4.0f  zshrc %4.0f  prompt %4.0f  %s\n' $stamp \
    $(( (now - _zsh_t0) * 1000 )) $(( (_zsh_t1 - _zsh_t0) * 1000 )) \
    $(( (_zsh_t2 - _zsh_t1) * 1000 )) $(( (now - _zsh_t2) * 1000 )) ${PWD/#$HOME/\~} \
    >> ~/.cache/zsh-startup.log
}
autoload -Uz add-zle-hook-widget && add-zle-hook-widget line-init _log_startup
