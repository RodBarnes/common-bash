#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

# Deploy common-bash to one or more targets from this host.
# Stages the files named in setup/manifest.sh (the libraries in LIB_FILES and
# the setup files in SETUP_FILES) as STAGING (common-bash-deploy), copies that
# to the user's home on each target, in the same layout, and runs
# setup/install.sh there.  The directory is removed when done.  The ssh user
# is the one ssh's own configuration gives.  A failure on one target is
# reported and deployment goes on with the next.
#
# Run with bash (bash setup/deploy.sh), as the user.  On the target, sudo asks
# for the password.  Only a clone of this repository is needed on this host:
# the libraries are loaded from the repository root, the same copies it
# deploys.
#
# Exit values (defined in exits.sh, privilege.sh and deployment.sh):
#   10   E_ARGUMENT           A bad option, or no target; check the syntax (-h)
#   11   E_FILE               A file can't be loaded from the repository
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (ssh, scp) is missing
#   111  E_COMMON_STAGE       The files can't be staged on this host
#   112  E_COMMON_DEPLOY      The deployment failed on one or more targets

VERSION="20261212120000"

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
for lib in display privilege deployment; do
  # shellcheck source=/dev/null
  if ! source "$g_repo_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $g_repo_dir." >&2
    exit "$E_FILE"
  fi
done

g_tmp=""

show_syntax() {
  echo "Deploy common-bash to one or more targets"
  echo "Syntax: bash setup/$(basename "$0") [-h|--help] [-V|--version] <target> [<target>...]"
  echo "Where:  <target> is the host name or address of a target."
  echo "        [-h|--help] shows this help."
  echo "        [-V|--version] shows the version."
}

# Removes the temporary directory; the EXIT trap.
# shellcheck disable=SC2317  # invoked by the trap, not directly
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
stage_files "$g_repo_dir" "$g_tmp/$STAGING" "${LIB_FILES[@]}" "${SETUP_FILES[@]}" || exit $?
deploy_targets "$NAME" "$g_tmp/$STAGING" "$@" || exit $?
exit 0
