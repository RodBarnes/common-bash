#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Library for a repository's installer (setup/install.sh): checks the
# packages it needs and installs its files on this host.  The caller passes
# every directory; nothing is read from the caller's variables.
#
# Loads: display.sh (showx), from this library's own directory.
#
# Needs: sudo, install, cmp, stat, dpkg-query, systemctl (reload_systemd only).
# The caller checks for them with require_commands.
#
# Functions:
#   check_packages <package>...   fail if any package is not installed; names
#                                 every missing one
#   make_dirs <mode> <dir>...     create each directory (owned by root) with
#                                 <mode>, or set <mode> on it if it exists
#   install_files <source dir> <dest dir> <mode> <keep|strip> <replace|preserve> <file>...
#                                 install each <file> from <source dir> into
#                                 <dest dir>, owned by root, with <mode>;
#                                 strip removes .sh from the installed name;
#                                 replace installs over a file that differs,
#                                 preserve never changes a file that exists;
#                                 a file already installed unchanged is skipped
#   reload_systemd                systemctl daemon-reload
#
# Return values:
#   108  E_COMMON_PACKAGE   A required package is not installed; install it
#   109  E_COMMON_SOURCE    A file to install is missing from the source
#                           directory; check the repository
#   110  E_COMMON_INSTALL   A directory or file can't be installed, or systemd
#                           can't be reloaded; see the message before it
#   113  E_COMMON_ARGUMENT  A function was given a bad argument (e.g. not keep
#                           or strip); correct the caller

COMMON_INSTALLATION_VERSION="20261212160000"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_PACKAGE=108
E_COMMON_SOURCE=109
E_COMMON_INSTALL=110
E_COMMON_ARGUMENT=113

# Return E_COMMON_PACKAGE if any of the named packages is not installed;
# names every missing one.  A package removed with its configuration files
# left behind (dpkg status config-files) counts as missing.
check_packages() {
  local pkg
  local status
  local missing

  missing=()
  for pkg in "$@"; do
    if ! status=$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2> /dev/null) || [[ "$status" != installed ]]; then
      missing+=("$pkg")
    fi
  done
  if (( ${#missing[@]} > 0 )); then
    showx "Missing packages: ${missing[*]}; install them first."
    return "$E_COMMON_PACKAGE"
  fi
}

# Create each directory, owned by root, with mode $1 (or set the mode on one
# that exists).
# Returns E_COMMON_INSTALL if one can't be created.
make_dirs() {
  local mode
  local dir

  mode="$1"
  shift
  for dir in "$@"; do
    if ! sudo install -d -m "$mode" -o root -g root "$dir"; then
      showx "Unable to create $dir."
      return "$E_COMMON_INSTALL"
    fi
  done
}

# Install each file named after $5 from directory $1 into directory $2, owned
# by root, with mode $3.  With $4 = strip, .sh is removed from the installed
# name; with keep, the name is unchanged.  $5 says what to do with a file that
# is already installed:
#   replace   a copy with the same content, mode and owner is skipped
#             ("Unchanged"); any other is installed over ("Installed")
#   preserve  it is never changed: "Unchanged" if its content is the same as
#             the source's, "Kept modified" if not
# A file not yet installed is installed ("Installed"), creating missing
# leading directories of $2 (install -D).
# Returns E_COMMON_ARGUMENT if $4 or $5 is not one of its values,
# E_COMMON_SOURCE if a file is missing from $1, or E_COMMON_INSTALL if one
# can't be installed.
install_files() {
  local source_dir
  local dest_dir
  local mode
  local naming
  local existing
  local file
  local target

  source_dir="$1"
  dest_dir="$2"
  mode="$3"
  naming="$4"
  existing="$5"
  shift 5
  if [[ "$naming" != keep && "$naming" != strip ]]; then
    showx "install_files: the naming '$naming' is not keep or strip."
    return "$E_COMMON_ARGUMENT"
  fi
  if [[ "$existing" != replace && "$existing" != preserve ]]; then
    showx "install_files: '$existing' is not replace or preserve."
    return "$E_COMMON_ARGUMENT"
  fi
  for file in "$@"; do
    if [[ ! -f "$source_dir/$file" ]]; then
      showx "Unable to find $file in $source_dir."
      return "$E_COMMON_SOURCE"
    fi
    target="$dest_dir/$file"
    if [[ "$naming" == strip ]]; then
      target="$dest_dir/${file%.sh}"
    fi
    if [[ "$existing" == preserve && -e "$target" ]]; then
      if cmp -s "$source_dir/$file" "$target"; then
        echo "Unchanged $target"
      else
        echo "Kept modified $target"
      fi
      continue
    fi
    if cmp -s "$source_dir/$file" "$target" \
        && [[ "$(stat -c '%a %U %G' "$target")" == "$mode root root" ]]; then
      echo "Unchanged $target"
      continue
    fi
    if ! sudo install -D -m "$mode" -o root -g root "$source_dir/$file" "$target"; then
      showx "Unable to install $file as $target."
      return "$E_COMMON_INSTALL"
    fi
    echo "Installed $target"
  done
}

# Reload systemd's unit files.
# Returns E_COMMON_INSTALL if systemctl daemon-reload fails.
reload_systemd() {
  if ! sudo systemctl daemon-reload; then
    showx "Unable to reload systemd (systemctl daemon-reload)."
    return "$E_COMMON_INSTALL"
  fi
  echo "Reloaded systemd."
}
