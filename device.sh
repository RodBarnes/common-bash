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
#   get_device <designator>       print the block device for a device path or
#                                 name, UUID, PARTUUID or LABEL
#   mount_new_point <device> <prefix> [<dir>]
#                                 create a mount point <prefix>.XXXXXX, mount
#                                 <device> there (creating <dir> if given);
#                                 print the mount point
#   release_mount_point <path>    unmount <path> and remove it
#
# Return values:
#   102  E_COMMON_DIRECTORY  A mount point or directory can't be created or removed;
#                            check the path and its permissions
#   103  E_COMMON_MOUNT      The device can't be mounted; check the device and its
#                            file system
#   104  E_COMMON_UNMOUNT    The path can't be unmounted; close whatever is using it
#   106  E_COMMON_DEVICE     No block device matches the designator; check it

COMMON_DEVICE_VERSION="20261211141330"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_DIRECTORY=102
E_COMMON_MOUNT=103
E_COMMON_UNMOUNT=104
E_COMMON_DEVICE=106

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

# Print the block device for $1: a device path (/dev/sdb6), a device name
# (sdb6), a UUID, a PARTUUID or a LABEL, matched exactly.
# Returns E_COMMON_DEVICE if no block device matches.
get_device() {
  local spec
  local device

  spec="$1"
  device=""
  if [[ -b "$spec" ]]; then
    device="$spec"
  elif [[ -b "/dev/$spec" ]]; then
    device="/dev/$spec"
  elif ! device=$(findfs "UUID=$spec" 2> /dev/null) \
    && ! device=$(findfs "PARTUUID=$spec" 2> /dev/null) \
    && ! device=$(findfs "LABEL=$spec" 2> /dev/null); then
    device=""
  fi

  if [[ -z "$device" || ! -b "$device" ]]; then
    showx "No valid device was found for '$spec'."
    return "$E_COMMON_DEVICE"
  fi
  echo "$device"
}

# Create a mount point $2.XXXXXX and mount device $1 there, creating directory
# $3 under it if given; print the mount point.  On failure nothing is left
# mounted or created.
# Returns the value of create_mount_point or mount_device_at_path.
mount_new_point() {
  local device
  local prefix
  local dir
  local path
  local rc

  device="$1"
  prefix="$2"
  dir="$3"
  path=$(create_mount_point "$prefix") || return $?
  mount_device_at_path "$device" "$path" "$dir"
  rc=$?
  if (( rc != 0 )); then
    # The device stays mounted when only the directory could not be created
    release_mount_point "$path"
    return "$rc"
  fi
  echo "$path"
}

# Unmount $1 if it is mounted, then remove it; nothing is done for an empty path.
# Returns the value of unmount_device_at_path or remove_mount_point.
release_mount_point() {
  local path

  path="$1"
  if [[ -z "$path" ]]; then
    return 0
  fi
  unmount_device_at_path "$path" || return $?
  remove_mount_point "$path" || return $?
}
