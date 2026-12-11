#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Library for checking privileges and required commands.
#
# Loads: display.sh (showx), from this library's own directory.
#
# Functions:
#   require_nonroot               fail if running as root
#   require_root                  fail if not running as root
#   require_commands <command>... fail if any named command is missing; names each one
#
# Return values:
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user, without sudo
#   101  E_COMMON_DEPENDENCY  A required command is missing; install it
#   105  E_COMMON_ROOT        Not run as root; run it with sudo

COMMON_PRIVILEGE_VERSION="20261211115431"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_PRIVILEGE=100
E_COMMON_DEPENDENCY=101
E_COMMON_ROOT=105

# Return E_COMMON_PRIVILEGE if running as root
require_nonroot() {
  if [[ "$EUID" -eq 0 ]]; then
    showx "Run this as the user, without sudo; it elevates only the steps that need it."
    return "$E_COMMON_PRIVILEGE"
  fi
}

# Return E_COMMON_ROOT if not running as root
require_root() {
  if [[ "$EUID" -ne 0 ]]; then
    showx "Run this as root, with sudo."
    return "$E_COMMON_ROOT"
  fi
}

# Return E_COMMON_DEPENDENCY if any of the named commands is missing; names each missing one
require_commands() {
  local cmd
  local missing

  missing=false
  for cmd in "$@"; do
    if ! command -v "$cmd" > /dev/null 2>&1; then
      showx "Required command '$cmd' was not found."
      missing=true
    fi
  done

  if [[ "$missing" == true ]]; then
    return "$E_COMMON_DEPENDENCY"
  fi
}
