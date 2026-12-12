#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

# Install the common-bash libraries.
# Each library in LIB_FILES is installed from the repository root (the parent
# of this script's directory) into LIB_DEST, owned by root, with LIB_MODE and
# LIB_NAMING; the directory is created with DIR_MODE if needed.  The values
# are in setup/manifest.sh.  The programs that use a library load it by its
# name from that directory.  A library already installed unchanged is
# skipped.
#
# Run with bash (bash setup/install.sh), as the user; sudo is used only for
# the install.
#
# Exit values (defined in exits.sh, privilege.sh and installation.sh):
#   10   E_ARGUMENT           A bad argument; check the syntax (-h)
#   11   E_FILE               A file can't be loaded from the repository
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (install, sudo, cmp, stat) is
#                             missing
#   109  E_COMMON_SOURCE      A library in LIB_FILES is missing from the
#                             repository root
#   110  E_COMMON_INSTALL     install failed for the directory or a library

VERSION="20261212140000"

# Everything is loaded from the repository (exits.sh and manifest.sh from this
# script's own directory, the libraries from the root), since the copies in
# /usr/local/lib/common-bash may not be installed yet.
g_setup_dir=$(dirname "$(readlink -f "$0")")
g_repo_dir=$(dirname "$g_setup_dir")
# shellcheck source=exits.sh
if ! source "$g_setup_dir/exits.sh"; then
  echo "Unable to load exits.sh from $g_setup_dir." >&2
  exit 11  # E_FILE; exits.sh is not loaded
fi
# shellcheck source=manifest.sh
if ! source "$g_setup_dir/manifest.sh"; then
  echo "Unable to load manifest.sh from $g_setup_dir." >&2
  exit "$E_FILE"
fi
for lib in display privilege installation; do
  # shellcheck source=/dev/null
  if ! source "$g_repo_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $g_repo_dir." >&2
    exit "$E_FILE"
  fi
done

show_syntax() {
  echo "Install the common-bash libraries on this host"
  echo "Syntax: bash setup/$(basename "$0") [-h|--help] [-V|--version]"
  echo "Where:  Installs ${LIB_FILES[*]}"
  echo "        from $g_repo_dir into $LIB_DEST, mode $LIB_MODE, owned by root."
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
require_commands install sudo cmp stat || exit $?

make_dirs "$DIR_MODE" "$LIB_DEST" || exit $?
install_files "$g_repo_dir" "$LIB_DEST" "$LIB_MODE" "$LIB_NAMING" "${LIB_FILES[@]}" || exit $?
