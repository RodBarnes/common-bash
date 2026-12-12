#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Manifest of common-bash: what is installed and deployed, where and how.
# Loaded by setup/install.sh, which passes each category's values to the
# installation.sh functions, and setup/deploy.sh, which stages STAGE_FILES.
# A file is added to its category's list here; a new category also needs its
# list added to STAGE_FILES and a line in setup/install.sh.
# For each category: <CAT>_NAMING keep or strip (.sh removed); <CAT>_EXISTING
# replace (an installed copy that differs is installed over) or preserve (an
# installed copy is never changed, e.g. a configuration edited on the host).

readonly NAME=common-bash
readonly STAGING=common-bash-deploy   # directory in the user's home on each target
readonly DIR_MODE=755                 # mode of the directories install.sh creates

# The libraries, from the repository root, installed under their own names
readonly LIB_DEST=/usr/local/lib/common-bash
readonly LIB_MODE=644
readonly LIB_NAMING=keep
readonly LIB_EXISTING=replace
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

# Everything deploy.sh stages: every file installed, and the setup files
readonly -a STAGE_FILES=(
  "${LIB_FILES[@]}"
  "${SETUP_FILES[@]}"
)
