#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Manifest of common-bash: what is installed and deployed.  Loaded by
# setup/install.sh (what to install, and where) and setup/deploy.sh (what to
# stage: every file installed, plus SETUP_FILES).  A file to install is added
# here only; both scripts follow.

readonly NAME=common-bash
readonly STAGING=common-bash-deploy   # directory in the user's home on each target

# The libraries, from the repository root, installed 644 under their own names
readonly LIB_DEST=/usr/local/lib/common-bash
readonly -a LIB_FILES=(
  deployment.sh
  device.sh
  display.sh
  installation.sh
  log.sh
  privilege.sh
)

# The setup files the install needs on the target, relative to the repository
readonly -a SETUP_FILES=(
  setup/install.sh
  setup/exits.sh
  setup/manifest.sh
)
