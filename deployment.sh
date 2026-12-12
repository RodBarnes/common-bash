#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Library for a repository's deploy script (setup/deploy.sh): stages the
# repository's files on this host, copies them to each target and runs the
# repository's setup/install.sh there.  The caller passes every directory;
# nothing is read from the caller's variables.
#
# Loads: display.sh (showx), from this library's own directory.
#
# Needs: mktemp, cp, ssh, scp on this host; bash and the repository's
# installer's own needs on each target.  The caller checks for ssh and scp
# with require_commands.
#
# Functions:
#   make_staging                  create a temporary directory; print its path
#   stage_files <repo dir> <staging dir> <path>...
#                                 copy each <path> (a file or a directory,
#                                 relative to <repo dir>) into <staging dir>,
#                                 keeping its layout
#   open_connection <target> <control> <command>
#                                 log in to <target> once, run <command>, and
#                                 leave a shared connection at socket <control>
#   close_connection <target> <control>
#                                 close the shared connection
#   deploy_target <name> <staging dir> <target>
#                                 copy <staging dir> to <target>, run
#                                 setup/install.sh in it there, remove it
#   deploy_targets <name> <staging dir> <target>...
#                                 deploy_target to each target in turn; a
#                                 failure is reported and the next goes on
#   remove_staging <dir>          remove the temporary directory, if set; for
#                                 the caller's EXIT trap
#
# The staging directory's name is the directory name used in the user's home
# on each target (e.g. ~/common-bash-deploy).  <name> is the repository's
# name, used in messages.  The staged directory must hold the repository's
# installer as setup/install.sh: that is what is run on each target.
#
# Each target is logged in to once: the first ssh connection is kept open
# (OpenSSH ControlMaster), and scp and the second ssh use it.  A target that
# accepts a key from this host asks for nothing; for one that does not, a
# message says why ssh is about to ask, and ssh asks for the password once.
# The socket is kept beside the staging directory, in the temporary directory.
#
# Return values:
#   111  E_COMMON_STAGE    The files can't be staged on this host; see the
#                          message before it
#   112  E_COMMON_DEPLOY   The deployment failed on one or more targets; fix
#                          the problem shown and deploy to those again

COMMON_DEPLOYMENT_VERSION="20261212140000"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_STAGE=111
E_COMMON_DEPLOY=112

# Create a temporary directory and print its path.
# Returns E_COMMON_STAGE if it can't be created.
make_staging() {
  local dir

  if ! dir=$(mktemp -d); then
    showx "Unable to create a temporary directory."
    return "$E_COMMON_STAGE"
  fi
  echo "$dir"
}

# Copy each path after $2 from repository directory $1 into staging directory
# $2 (created if needed), at the same relative path.  A path may be a file or
# a directory (copied whole).
# Returns E_COMMON_STAGE if a path is missing from $1 or can't be copied.
stage_files() {
  local repo_dir
  local dest
  local path

  repo_dir="$1"
  dest="$2"
  shift 2
  for path in "$@"; do
    if [[ ! -e "$repo_dir/$path" ]]; then
      showx "Unable to find $path in $repo_dir."
      return "$E_COMMON_STAGE"
    fi
    if ! mkdir -p "$dest/$(dirname "$path")" || ! cp -r "$repo_dir/$path" "$dest/$path"; then
      showx "Unable to stage $repo_dir/$path."
      return "$E_COMMON_STAGE"
    fi
  done
}

# Log in to target $1, run command $3 there, and keep the connection open at
# socket $2 for the ssh and scp that follow (they pass -o ControlPath=$2).
# Key login is tried first, without any prompt (BatchMode).  If that fails,
# a message says why a password may be asked, and ssh is run again so that it
# can ask.  The connection closes itself 60 seconds after its last use if
# close_connection is not reached (e.g. after Ctrl-C).
# Returns E_COMMON_DEPLOY if the target can't be logged in to or the command
# fails.
open_connection() {
  local target
  local control
  local command
  local options
  local rc

  target="$1"
  control="$2"
  command="$3"
  options=(-o ConnectTimeout=10 -o ControlMaster=yes -o "ControlPath=$control" -o ControlPersist=60)
  # ssh's error from this attempt is not shown: a refused key login is
  # expected here, and any other problem (e.g. the target can't be reached)
  # is reported by the second attempt.
  # shellcheck disable=SC2029  # $command is expanded here on purpose
  ssh -o BatchMode=yes "${options[@]}" "$target" "$command" 2> /dev/null
  rc=$?
  if (( rc == 255 )); then
    show "$target does not accept a key login from $(hostname), or did not respond.  If prompted for a password, it is the password for $target."
    # shellcheck disable=SC2029  # $command is expanded here on purpose
    ssh "${options[@]}" "$target" "$command"
    rc=$?
  fi
  if (( rc != 0 )); then
    showx "Unable to reach $target."
    return "$E_COMMON_DEPLOY"
  fi
}

# Close the shared connection to target $1 at socket $2, if it is open.
close_connection() {
  ssh -o "ControlPath=$2" -O exit "$1" 2> /dev/null
  return 0
}

# Deploy repository $1 to target $3: copy staging directory $2 into the
# user's home on the target, run setup/install.sh in it there, and remove it.
# The target is logged in to once (open_connection); scp and the ssh that
# runs the install use that connection.
# Returns E_COMMON_DEPLOY if the target can't be reached, the copy fails or
# the installation fails.
deploy_target() {
  local name
  local staged
  local target
  local remote
  local control
  local command
  local rc

  name="$1"
  staged="$2"
  target="$3"
  remote=$(printf '%q' "$(basename "$staged")")
  control="$(dirname "$staged")/ssh-%C"
  echo "Deploying $name to $target..."
  open_connection "$target" "$control" "rm -rf $remote" || return $?
  if ! scp -o "ControlPath=$control" -q -r "$staged" "$target:"; then
    close_connection "$target" "$control"
    showx "Unable to copy the files to $target."
    return "$E_COMMON_DEPLOY"
  fi
  command="cd $remote && bash setup/install.sh"
  command+="; rc=\$?; cd && rm -rf $remote; exit \$rc"
  # shellcheck disable=SC2029  # $command is expanded here on purpose
  ssh -o "ControlPath=$control" -t "$target" "$command"
  rc=$?
  close_connection "$target" "$control"
  if (( rc != 0 )); then
    showx "Installation failed on $target (exit $rc)."
    showx "Fix the problem above, then run again: bash setup/$(basename "$0") $target"
    return "$E_COMMON_DEPLOY"
  fi
  echo "Deployment to $target complete."
}

# Deploy repository $1 from staging directory $2 to each target after $2.  A
# failure on one target is reported and deployment goes on with the next.
# Returns E_COMMON_DEPLOY, after naming them, if any target failed.
deploy_targets() {
  local name
  local staged
  local target
  local failed

  name="$1"
  staged="$2"
  shift 2
  failed=()
  for target in "$@"; do
    if ! deploy_target "$name" "$staged" "$target"; then
      failed+=("$target")
    fi
    echo ""
  done
  if (( ${#failed[@]} > 0 )); then
    showx "Deployment failed on: ${failed[*]}"
    return "$E_COMMON_DEPLOY"
  fi
}

# Remove the temporary directory $1 made by make_staging; nothing is done if
# $1 is empty.
remove_staging() {
  if [[ -n "$1" ]]; then
    rm -rf "$1"
  fi
}
