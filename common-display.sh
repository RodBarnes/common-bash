#!/usr/bin/env bash
# The color names and version variables are set for the programs that load this library.
# shellcheck disable=SC2034

# Library of terminal colors and functions for displaying text and asking for input.
#
# Loads: nothing.
#
# Functions:
#   printx <text>                 print <text> in color to stdout
#   readx <prompt> <variable>     show <prompt> in color on stderr and read into <variable>
#   show <text>...                echo to stderr, so it is not part of a function's output
#   showx <text>...               printx to stderr
#   confirm <prompt>              ask until the answer is yes or no
#   choose_item <prompt> <line>...  ask for one of the numbered lines; print its number
#
# Return values: none in 100-119.  confirm returns 1 for the answer "no"; that is
# the answer, used in an if, not a failure.

COMMON_DISPLAY_VERSION="20261209133733"

# Names for terminal color codes for use with printx & readx

NOCOLOR='\033[0m' # No Color
GREEN='\033[0;32m' # Green
LTGREEN='\033[1;32m' # Light Green
BLUE='\033[0;34m' # Blue
LTBLUE='\033[1;34m' # Light Blue
BLACK='\033[0;30m' # Black
DKGRAY='\033[1;30m' # Light Gray
RED='\033[0;31m' # Red
LTRED='\033[1;31m' # Light Red
ORANGE='\033[0;33m' # Orange
YELLOW='\033[1;33m' # Yellow
PURPLE='\033[0;35m' # Purple
LTPURPLE='\033[1;35m' # Light Purple
CYAN='\033[0;36m' # Cyan
LTCYAN='\033[1;36m' # Light Cyan
LTGRAY='\033[0;37m' # Light Gray
WHITE='\033[1;37m' # White

# Display text using color
printx() {
  printf "%b\n" "${YELLOW}$1${NOCOLOR}"
}

# Read using color
readx() {
  printf "%b" "${YELLOW}$1${NOCOLOR}" >&2
  read -r "$2"
}

# Echo within a function to prevent it being part of the output
show() {
  echo "$*" >&2
}

# Printx within a function to prevent it being part of the output
showx() {
  printx "$*" >&2
}

# Ask <prompt> until the answer is yes or no; succeed on yes
confirm() {
  local answer

  while true; do
    readx "$1 (yes/no) " answer
    case "$answer" in
      yes) return 0 ;;
      no)  return 1 ;;
      *)   showx "Please answer yes or no." ;;
    esac
  done
}

# Shows the lines numbered from 1, then 0) Cancel, and asks for one, asking
# again until the answer is a number listed.  Prints the number chosen, or 0
# for Cancel or when no answer can be read; the caller maps the number to its
# own data and decides what Cancel means.
# $1: the prompt; the rest: the lines to show.
choose_item() {
  local prompt
  local lines
  local answer
  local i

  prompt="$1"
  shift
  lines=("$@")
  for i in "${!lines[@]}"; do
    show "    $((i + 1))) ${lines[i]}"
  done
  show "    0) Cancel"
  while true; do
    answer=""
    if ! readx "$prompt" answer; then
      echo 0
      return 0
    fi
    if [[ "$answer" =~ ^[0-9]+$ ]]; then
      answer=$((10#$answer))
      if (( answer <= ${#lines[@]} )); then
        echo "$answer"
        return 0
      fi
    fi
    showx "Enter a number from 0 to ${#lines[@]}."
  done
}
