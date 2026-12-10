#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Library for mounting and unmounting devices.
#
# Loads: display.sh (showx), from this library's own directory.
#
# Functions:
#   mount_device_at_path <device> <mount> [<dir>]
#                                 mount <device> at <mount>, creating <mount> if needed,
#                                 and create <mount>/<dir> if given and missing
#   unmount_device_at_path <path> unmount <path> if it is mounted
#   create_mount_point <prefix>   create a uniquely named directory <prefix>.XXXXXX;
#                                 print its path
#   remove_mount_point <path>     remove a mount point made by create_mount_point
#                                 (must be empty)
#
# Return values:
#   102  E_COMMON_DIRECTORY  A mount point or directory can't be created or removed;
#                            check the path and its permissions
#   103  E_COMMON_MOUNT      The device can't be mounted; check the device and its
#                            file system
#   104  E_COMMON_UNMOUNT    The path can't be unmounted; close whatever is using it

COMMON_DEVICE_VERSION="20261209190125"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_DIRECTORY=102
E_COMMON_MOUNT=103
E_COMMON_UNMOUNT=104

mount_device_at_path() {
  local device
  local mount
  local dir

  device=$1
  mount=$2
  dir=$3

  # Ensure mount point exists
  if [ ! -d "$mount" ]; then
    if ! sudo mkdir -p "$mount" > /dev/null; then
      showx "Unable to locate or create '$mount'."
      return "$E_COMMON_DIRECTORY"
    fi
  fi

  # Attempt to mount the device
  if ! sudo mount "$device" "$mount" > /dev/null; then
    showx "Unable to mount the device '$device'."
    return "$E_COMMON_MOUNT"
  fi

  if [ -n "$dir" ] && [ ! -d "$mount/$dir" ]; then
    # Ensure the directory structure exists
    if ! sudo mkdir "$mount/$dir" > /dev/null; then
      showx "Unable to locate or create '$mount/$dir'."
      return "$E_COMMON_DIRECTORY"
    fi
  fi
}

unmount_device_at_path() {
  local path

  path=$1

  # Unmount if mounted
  if mountpoint -q "$path"; then
    if ! sudo umount "$path" > /dev/null; then
      showx "Unable to locate or unmount '$path'."
      return "$E_COMMON_UNMOUNT"
    fi
  fi
}

# Create a uniquely named mount point; echoes its path
create_mount_point() {
  local prefix
  local path

  prefix=$1

  if ! path=$(mktemp -d "$prefix.XXXXXX"); then
    showx "Unable to create a mount point at '$prefix.XXXXXX'."
    return "$E_COMMON_DIRECTORY"
  fi
  echo "$path"
}

# Remove a mount point created by create_mount_point (must be empty)
remove_mount_point() {
  local path

  path=$1

  if [ -n "$path" ] && [ -d "$path" ]; then
    if ! rmdir "$path"; then
      showx "Unable to remove '$path'."
      return "$E_COMMON_DIRECTORY"
    fi
  fi
}
