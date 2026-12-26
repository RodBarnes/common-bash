#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

# Deploys common-bash to targets and installs it there.

VERSION="20261212144233"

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

# The directory the libraries are loaded from
g_source_dir="$g_repo_dir/$SOURCE"
for lib in display privilege deployment; do
  # shellcheck source=/dev/null
  if ! source "$g_source_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $g_source_dir." >&2
    exit "$E_FILE"
  fi
done

g_tmp=""

show_syntax() {
  echo "Deploy $NAME to one or more targets"
  echo "Syntax: bash setup/$(basename "$0") [-h|--help] [-V|--version] <target> [<target>...]"
  echo "Where:  <target> is the host name or address of a target."
  echo "        [-h|--help] shows this help."
  echo "        [-V|--version] shows the version."
}

# Removes the temporary directory; the EXIT trap.
# shellcheck disable=SC2317,SC2329  # invoked by the trap, not directly
cleanup() {
  remove_staging "$g_tmp"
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
if (( $# < 1 )); then
  show_syntax >&2
  exit "$E_ARGUMENT"
fi

require_nonroot || exit $?
require_commands ssh scp || exit $?

g_tmp=$(make_staging) || exit $?
trap cleanup EXIT
stage_files "$g_repo_dir" "$g_tmp/$STAGING" "${STAGE_FILES[@]}" || exit $?
deploy_targets "$NAME" "$g_tmp/$STAGING" "$@" || exit $?
exit 0
