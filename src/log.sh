#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Functions used by programs to keep a log file and show it on the terminal.

COMMON_LOG_VERSION="20261212144233"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_LOG=107  # The log file can't be created; check /tmp

g_common_log_tail_pid=""    # Set by follow_log; the tail process following the log

# Create (or empty) the log file /tmp/<program>_<name>.log and print its path.
# $1: the program's name, $2: a name for this run (e.g. a timestamp).
# Returns E_COMMON_LOG if the file can't be created.
create_log() {
  local program
  local name
  local file

  program="$1"
  name="$2"
  file="/tmp/${program}_$name.log"
  if ! : > "$file"; then
    showx "Unable to create the log file '$file'."
    return "$E_COMMON_LOG"
  fi
  echo "$file"
}

# Follow $1 on the terminal (tail -f) until unfollow_log is called.  It must be
# called directly, not in $(...): the process ID is kept in this shell.
follow_log() {
  local file

  file="$1"
  tail -f "$file" &
  g_common_log_tail_pid=$!
}

# Stop following the log file, if it is followed
unfollow_log() {
  if [[ -n "$g_common_log_tail_pid" ]]; then
    kill "$g_common_log_tail_pid" 2> /dev/null
    g_common_log_tail_pid=""
  fi
}
