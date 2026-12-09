#!/usr/bin/env bash

# Deploy common-bash to one or more targets from this host.
# Copies this repository's common-*.sh files to ~/common-bash-deploy on each
# target, then runs common-install.sh there.  The directory is removed when
# done.  The ssh user is the one ssh's own configuration gives.  A failure on
# one target is reported and deployment goes on with the next.
#
# Run with bash, as the user.  On the target, sudo asks for the password.
# Only a clone of this repository is needed on this host: the libraries are
# loaded from this script's own directory, the same copies it deploys.
#
# Exit values (defined in common-install-exits.sh, and E_COMMON_PRIVILEGE and
# E_COMMON_DEPENDENCY in common-privilege.sh):
#   10   E_ARGUMENT           A bad option, or no target; check the syntax (-h)
#   11   E_FILE               A file can't be found, loaded or staged
#   12   E_COMMAND            The deployment failed on one or more targets
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (ssh, scp) is missing

VERSION="20261209141419"

readonly STAGING=common-bash-deploy

g_source_dir=$(dirname "$(readlink -f "$0")")
# shellcheck source=common-install-exits.sh
if ! source "$g_source_dir/common-install-exits.sh"; then
  echo "Unable to load common-install-exits.sh from $g_source_dir." >&2
  exit 11  # E_FILE; common-install-exits.sh is not loaded
fi
for lib in common-display common-privilege; do
  # shellcheck source=/dev/null
  if ! source "$g_source_dir/$lib.sh"; then
    echo "Unable to load $lib.sh from $g_source_dir." >&2
    exit "$E_FILE"
  fi
done

g_tmp=""

show_syntax() {
  echo "Deploy common-bash to one or more targets"
  echo "Syntax: bash $(basename "$0") [-h|--help] [-V|--version] <target> [<target>...]"
  echo "Where:  <target> is the host name or address of a target."
}

# Copies the files to deploy (every common-*.sh in this directory) into $1.
# Returns E_FILE if none is found or one can't be copied.
stage() {
  local dest
  local files

  dest="$1"
  shopt -s nullglob
  files=("$g_source_dir"/common-*.sh)
  shopt -u nullglob
  if (( ${#files[@]} == 0 )); then
    showx "No common-*.sh files were found in $g_source_dir."
    return "$E_FILE"
  fi
  if ! mkdir -p "$dest"; then
    showx "Unable to create $dest."
    return "$E_FILE"
  fi
  if ! cp "${files[@]}" "$dest/"; then
    showx "Unable to stage the files from $g_source_dir."
    return "$E_FILE"
  fi
}

# Deploys the staged directory $2 to target $1.
# Returns E_COMMAND if the target can't be reached, the copy fails or the
# installation fails.
deploy_target() {
  local target
  local staged
  local command
  local rc

  target="$1"
  staged="$2"
  echo "Deploying common-bash to $target..."
  # shellcheck disable=SC2029  # STAGING is expanded here on purpose
  if ! ssh "$target" "rm -rf $STAGING"; then
    showx "Unable to reach $target."
    return "$E_COMMAND"
  fi
  if ! scp -q -r "$staged" "$target:"; then
    showx "Unable to copy the files to $target."
    return "$E_COMMAND"
  fi
  command="cd $STAGING && bash common-install.sh"
  command+="; rc=\$?; cd && rm -rf $STAGING; exit \$rc"
  ssh -t "$target" "$command"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    showx "Installation failed on $target (exit $rc)."
    showx "Fix the problem above, then run again: bash $(basename "$0") $target"
    return "$E_COMMAND"
  fi
  echo "Deployment to $target complete."
}

# Removes the temporary directory; the EXIT trap.
# shellcheck disable=SC2317  # invoked by the trap, not directly
cleanup() {
  if [[ -n "$g_tmp" ]]; then
    rm -rf "$g_tmp"
  fi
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

if ! g_tmp=$(mktemp -d); then
  showx "Unable to create a temporary directory."
  exit "$E_FILE"
fi
trap cleanup EXIT
stage "$g_tmp/$STAGING" || exit $?

failed=()
for target in "$@"; do
  if ! deploy_target "$target" "$g_tmp/$STAGING"; then
    failed+=("$target")
  fi
  echo ""
done

if (( ${#failed[@]} > 0 )); then
  showx "Deployment failed on: ${failed[*]}"
  exit "$E_COMMAND"
fi
exit 0
