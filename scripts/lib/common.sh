#!/usr/bin/env bash

log() {
  printf '==> %s\n' "$*"
}

warn() {
  printf 'Warning: %s\n' "$*" >&2
}

fail() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "$1 not found"
}

require_file() {
  [[ -f "$1" ]] || fail "File $1 not found"
}

ensure_brew_in_path() {
  export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
  if ! command -v brew >/dev/null; then
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
  require_cmd brew
}

# Follow the global selection across upgrades, even with newer project versions.
ensure_devpod_fish() {
  local install shell
  mise -C / install --yes github:fish-shell/fish-shell
  install="$(mise -C / where github:fish-shell/fish-shell)"
  shell="${install%/*}/global/fish"
  # Older mise releases only have latest. Never register a different version.
  [[ -x "$shell" ]] || shell="${install%/*}/latest/fish"
  [[ -x "$shell" && "$shell" -ef "$install/fish" ]] || fail "Update mise to link the selected Fish at $install/fish"
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$shell" "$HOME/.local/bin/fish"
}

# Register fish in /etc/shells and make it the login shell.
# Devpods register before the full install and again on restart.
configure_fish_login_shell() {
  local fish_path="" p user
  user="$(whoami)"

  for p in "${1:-}" /opt/homebrew/bin/fish /usr/local/bin/fish \
           "$HOME/.local/bin/fish" /usr/bin/fish; do
    if [[ -x "$p" ]]; then
      fish_path="$p"
      break
    fi
  done
  if [[ -z "$fish_path" ]]; then
    fish_path="$(command -v fish 2>/dev/null || true)"
  fi
  if [[ -z "$fish_path" || ! -x "$fish_path" ]]; then
    warn "fish not found — skipping shell setup"
    return 0
  fi

  local current_shell
  if [[ "${OSTYPE:-}" == darwin* ]]; then
    current_shell="$(dscl . -read "/Users/$user" UserShell | awk '{print $2}')"
  else
    current_shell="$(getent passwd "$user" | cut -d: -f7)"
  fi

  local in_shells=0
  grep -qxF "$fish_path" /etc/shells 2>/dev/null && in_shells=1
  if [[ $in_shells -eq 1 && "$current_shell" == "$fish_path" ]]; then
    return 0
  fi

  if [[ $in_shells -eq 0 ]]; then
    if sudo -n true 2>/dev/null; then
      log "Adding $fish_path to /etc/shells"
      echo "$fish_path" | sudo tee -a /etc/shells >/dev/null
    else
      warn "$fish_path is not in /etc/shells — run manually:"
      warn "  echo '$fish_path' | sudo tee -a /etc/shells"
      return 0
    fi
  fi

  if [[ "$current_shell" != "$fish_path" ]]; then
    local -a chsh_cmd
    if [[ "${OSTYPE:-}" == darwin* ]]; then
      chsh_cmd=(chsh -s "$fish_path" "$user")
    else
      chsh_cmd=(usermod -s "$fish_path" "$user")
    fi
    if sudo -n true 2>/dev/null; then
      log "Setting login shell to $fish_path"
      sudo "${chsh_cmd[@]}"
    else
      warn "Login shell is not $fish_path — run manually:"
      warn "  sudo ${chsh_cmd[*]}"
      return 0
    fi
  fi
}
