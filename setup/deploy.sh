#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR

# Deploy common-bash to one or more targets from this host.
# Copies the libraries (every *.sh in the repository root) and setup/install.sh
# and setup/exits.sh to ~/common-bash-deploy on each target, in the same
# layout, then runs setup/install.sh there.  The directory is removed when
# done.  The ssh user is the one ssh's own configuration gives.  A failure on
# one target is reported and deployment goes on with the next.
#
# Run with bash (bash setup/deploy.sh), as the user.  On the target, sudo asks
# for the password.  Only a clone of this repository is needed on this host:
# the libraries are loaded from the repository root, the same copies it
# deploys.
#
# Exit values (defined in exits.sh, and E_COMMON_PRIVILEGE and
# E_COMMON_DEPENDENCY in privilege.sh):
#   10   E_ARGUMENT           A bad option, or no target; check the syntax (-h)
#   11   E_FILE               A file can't be found, loaded or staged
#   12   E_COMMAND            The deployment failed on one or more targets
#   100  E_COMMON_PRIVILEGE   Run as root; run it as the user
#   101  E_COMMON_DEPENDENCY  A required command (ssh, scp) is missing

VERSION="20261209185727"

readonly STAGING=common-bash-deploy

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

g_tmp=""

show_syntax() {
  echo "Deploy common-bash to one or more targets"
  echo "Syntax: bash setup/$(basename "$0") [-h|--help] [-V|--version] <target> [<target>...]"
  echo "Where:  <target> is the host name or address of a target."
}

# Copies the files to deploy into $1, in the repository's layout: the
# libraries (every *.sh in the repository root) into $1, and install.sh and
# exits.sh into $1/setup.
# Returns E_FILE if no library is found or a file can't be copied.
stage() {
  local dest
  local files

  dest="$1"
  shopt -s nullglob
  files=("$g_repo_dir"/*.sh)
  shopt -u nullglob
  if (( ${#files[@]} == 0 )); then
    showx "No *.sh files were found in $g_repo_dir."
    return "$E_FILE"
  fi
  if ! mkdir -p "$dest/setup"; then
    showx "Unable to create $dest/setup."
    return "$E_FILE"
  fi
  if ! cp "${files[@]}" "$dest/"; then
    showx "Unable to stage the libraries from $g_repo_dir."
    return "$E_FILE"
  fi
  if ! cp "$g_setup_dir/install.sh" "$g_setup_dir/exits.sh" "$dest/setup/"; then
    showx "Unable to stage install.sh and exits.sh from $g_setup_dir."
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
  command="cd $STAGING && bash setup/install.sh"
  command+="; rc=\$?; cd && rm -rf $STAGING; exit \$rc"
  ssh -t "$target" "$command"
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    showx "Installation failed on $target (exit $rc)."
    showx "Fix the problem above, then run again: bash setup/$(basename "$0") $target"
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
