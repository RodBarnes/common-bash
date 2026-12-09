#!/usr/bin/env bash

# Install the common-bash libraries.
# Each library in COMMON_LIBS is installed from this script's own directory
# into /usr/local/lib, owned by root, readable (644), with its name unchanged,
# since the programs that use it load it by that name.
#
# Run with bash, as the user; sudo is used only for the install.
#
# Exit values (defined in common-install-exits.sh, and E_COMMON_PRIVILEGE and
# E_COMMON_DEPENDENCY in common-privilege.sh):
#   10   E_ARGUMENT           A bad argument; check the syntax (-h)
#   11   E_FILE               A file can't be found or loaded in this directory
#   12   E_COMMAND            install failed for a library
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (install, sudo) is missing

VERSION="20261209141419"

# The libraries to install; a new library is added here
readonly -a COMMON_LIBS=(
  common-display.sh
  common-device.sh
  common-privilege.sh
)
readonly DEST=/usr/local/lib

# Everything is loaded from this script's own directory (the repository), since
# the copies in /usr/local/lib may not be installed yet.
script_dir=$(dirname "$(readlink -f "$0")")
# shellcheck source=common-install-exits.sh
if ! source "$script_dir/common-install-exits.sh"; then
  echo "Unable to load common-install-exits.sh from $script_dir." >&2
  exit 11  # E_FILE; common-install-exits.sh is not loaded
fi
for lib in common-display common-privilege; do
  # shellcheck source=/dev/null
  if ! source "$script_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $script_dir." >&2
    exit "$E_FILE"
  fi
done

show_syntax() {
  echo "Syntax: bash $(basename "$0")"
  echo "Where:  Installs ${COMMON_LIBS[*]}"
  echo "        from $script_dir into $DEST, mode 644, owned by root."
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

for name in "${COMMON_LIBS[@]}"; do
  if [[ ! -f "$script_dir/$name" ]]; then
    showx "Unable to find $name in $script_dir."
    exit "$E_FILE"
  fi
  if ! sudo install -m 644 -o root -g root "$script_dir/$name" "$DEST/$name"; then
    showx "Unable to install $name as $DEST/$name."
    exit "$E_COMMAND"
  fi
  show "Installed $DEST/$name"
done
