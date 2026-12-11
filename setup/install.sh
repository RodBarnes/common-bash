#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

# Install the common-bash libraries.
# Each library in COMMON_LIBS is installed from the repository root (the
# parent of this script's directory) into /usr/local/lib/common-bash, owned by root, readable (644), named without
# the repository prefix; the programs that use it load it by that name from
# that directory, which is created (755) if needed.
#
# Run with bash (bash setup/install.sh), as the user; sudo is used only for
# the install.
#
# Exit values (defined in exits.sh, and E_COMMON_PRIVILEGE and
# E_COMMON_DEPENDENCY in privilege.sh):
#   10   E_ARGUMENT           A bad argument; check the syntax (-h)
#   11   E_FILE               A file can't be found or loaded in the repository
#   12   E_COMMAND            install failed for the directory or a library
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (install, sudo) is missing

VERSION="20261211142702"

# The libraries to install; a new library is added here
readonly -a COMMON_LIBS=(
  display.sh
  device.sh
  log.sh
  privilege.sh
)
readonly DEST=/usr/local/lib/common-bash

# Everything is loaded from the repository (exits.sh from this script's own
# directory, the libraries from the root), since the copies in
# /usr/local/lib/common-bash may not be installed yet.
g_setup_dir=$(dirname "$(readlink -f "$0")")
g_repo_dir=$(dirname "$g_setup_dir")
# shellcheck source=exits.sh
if ! source "$g_setup_dir/exits.sh"; then
  echo "Unable to load exits.sh from $g_setup_dir." >&2
  exit 11  # E_FILE; exits.sh is not loaded
fi
for lib in display privilege; do
  # shellcheck source=/dev/null
  if ! source "$g_repo_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $g_repo_dir." >&2
    exit "$E_FILE"
  fi
done

show_syntax() {
  echo "Syntax: bash setup/$(basename "$0")"
  echo "Where:  Installs ${COMMON_LIBS[*]}"
  echo "        from $g_repo_dir into $DEST, mode 644, owned by root."
  echo "        [-h|--help] shows this help."
  echo "        [-V|--version] shows the version."
}

# --------------------
# ------- MAIN -------
# --------------------

if ! opts=$(getopt --options hV --longoptions help,version --name "$(basename "$0")" -- "$@"); then
  show_syntax >&2
  exit "$E_ARGUMENT"
fi
eval set -- "$opts"
while true; do
  case "$1" in
    -h|--help)    show_syntax; exit 0 ;;
    -V|--version) echo "$(basename "$0") v$VERSION"; exit 0 ;;
    --)           shift; break ;;
    *)            show_syntax >&2; exit "$E_ARGUMENT" ;;
  esac
done

if (( $# > 0 )); then
  showx "Unexpected argument: $1"
  show_syntax >&2
  exit "$E_ARGUMENT"
fi

require_nonroot || exit $?
require_commands install sudo || exit $?

if ! sudo install -d -m 755 "$DEST"; then
  showx "Unable to create $DEST."
  exit "$E_COMMAND"
fi

for name in "${COMMON_LIBS[@]}"; do
  if [[ ! -f "$g_repo_dir/$name" ]]; then
    showx "Unable to find $name in $g_repo_dir."
    exit "$E_FILE"
  fi
  if ! sudo install -m 644 -o root -g root "$g_repo_dir/$name" "$DEST/$name"; then
    showx "Unable to install $name as $DEST/$name."
    exit "$E_COMMAND"
  fi
  echo "Installed $DEST/$name"
done
