#!/usr/bin/env bash

# Install the common-bash libraries.
# Each common-*.sh library in this script's own directory is installed into
# /usr/local/lib, owned by root, readable (644), with its name unchanged, since
# the programs that use it load it by that name.
#
# Run with bash, as the user; sudo is used only for the install.
#
# Exit values:
#   10   E_ARGUMENT           A bad argument; check the syntax (-h)
#   11   E_FILE               A library can't be found or loaded in this directory
#   12   E_COMMAND            install failed for a library
#   100  E_COMMON_PRIVILEGE   (common-privilege.sh) Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  (common-privilege.sh) A required command is missing

VERSION="20261209133733"

E_ARGUMENT=10
E_FILE=11
E_COMMAND=12

# The libraries are loaded from this script's own directory (the repository),
# since the copies in /usr/local/lib may not be installed yet.
script_dir=$(dirname "$(readlink -f "$0")")
for lib in common-display common-privilege; do
  # shellcheck source=/dev/null
  if ! source "$script_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $script_dir." >&2
    exit "$E_FILE"
  fi
done

show_syntax() {
  echo "Syntax: bash $(basename "$0")"
  echo "Where:  Installs each common-*.sh library in $script_dir"
  echo "        into /usr/local/lib, mode 644, owned by root."
  echo "        [-h|--help] shows this help."
  echo "        [-V|--version] shows the version."
}

# --------------------
# ------- MAIN -------
# --------------------

if ! opts=$(getopt --options hV --longoptions help,version --name "$(basename "$0")" -- "$@"); then
  show_syntax
  exit "$E_ARGUMENT"
fi
eval set -- "$opts"
while true; do
  case "$1" in
    -h|--help)    show_syntax; exit 0 ;;
    -V|--version) echo "$(basename "$0") v$VERSION"; exit 0 ;;
    --)           shift; break ;;
    *)            show_syntax; exit "$E_ARGUMENT" ;;
  esac
done

if (( $# > 0 )); then
  showx "Unexpected argument: $1"
  show_syntax
  exit "$E_ARGUMENT"
fi

require_nonroot || exit $?
require_commands install sudo || exit $?

dest=/usr/local/lib
shopt -s nullglob
libs=("$script_dir"/common-*.sh)
shopt -u nullglob

installed=0
for path in "${libs[@]}"; do
  name=$(basename "$path")
  # This installer matches the pattern but is not a library
  [[ "$name" == "$(basename "$0")" ]] && continue
  if ! sudo install -m 644 -o root -g root "$path" "$dest/$name"; then
    showx "Unable to install $name as $dest/$name."
    exit "$E_COMMAND"
  fi
  show "Installed $dest/$name"
  installed=$((installed + 1))
done

if (( installed == 0 )); then
  showx "No common-*.sh libraries were found in $script_dir."
  exit "$E_FILE"
fi
