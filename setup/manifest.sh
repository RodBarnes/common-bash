#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# What common-bash installs and deploys, where and how.

# The names of these values are the ones setup/install.sh and setup/deploy.sh
# use; see docs/install-deploy.md.

readonly NAME=common-bash             # the repository's name, shown in messages
readonly STAGING=common-bash-deploy   # directory deploy.sh creates in the user's
                                      # home on each target
readonly SOURCE=src                   # directory in the repository of every
                                      # installed file
readonly DIR_MODE=755                 # mode of the directories install.sh creates

# One category of installed files: the libraries, listed relative to SOURCE and
# installed under their own names.  Each category has these five values under
# its own prefix (e.g. BIN_ for programs) and an install_files line in
# setup/install.sh.
readonly LIB_DEST=/usr/local/lib/common-bash
readonly LIB_MODE=644
readonly LIB_NAMING=keep        # keep, strip (.sh or .py removed from the name)
                                # or hyphen (as strip, and each _ becomes -)
readonly LIB_EXISTING=replace   # replace (an installed copy that differs is
                                # installed over) or preserve (an installed copy
                                # is never changed, e.g. a configuration edited
                                # on the host)
readonly -a LIB_FILES=(
  deployment.sh
  device.sh
  display.sh
  installation.sh
  log.sh
  privilege.sh
)

# The setup files the install needs on the target, relative to the repository:
# setup/install.sh, this file, and every file under setup/ that install.sh loads
readonly -a SETUP_FILES=(
  setup/install.sh
  setup/exits.sh
  setup/manifest.sh
)

# Everything deploy.sh stages: the directory of installed files, whole, and
# the setup files.  A new category needs a line in setup/install.sh.
# deploy.sh copies only these to the target.
readonly -a STAGE_FILES=(
  "$SOURCE"
  "${SETUP_FILES[@]}"
)
