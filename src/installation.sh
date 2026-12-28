#!/usr/bin/env bash
# The version variable is set for the programs that load this library.
# shellcheck disable=SC2034
# shellcheck source-path=SCRIPTDIR

# Functions used by a repository's setup/install.sh to install its files on a host.

COMMON_INSTALLATION_VERSION="20261228141720"

# shellcheck source=display.sh
source "$(dirname "${BASH_SOURCE[0]}")/display.sh" || return $?

E_COMMON_PACKAGE=108   # A required package is not installed, or is too old;
                       # install or upgrade it
E_COMMON_SOURCE=109    # A file to install is missing from the source
                       # directory, is a Python program without exactly one
                       # "import sys" line, or is a template with a placeholder
                       # that has no value; check the repository
E_COMMON_INSTALL=110   # A directory or file can't be installed, a program's
                       # copy or a settings file can't be written, or systemd
                       # can't be reloaded; see the message before it
E_COMMON_ARGUMENT=113  # A function was given a bad argument (e.g. not keep,
                       # strip or hyphen); correct the caller
E_COMMON_SETTINGS=114  # A settings file can't be read, has a line that is not
                       # KEY=value, or has no value for a required setting;
                       # correct the file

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

# Return E_COMMON_PACKAGE if the Python at $1 can't be run or is older than
# version $2 (e.g. 3.12 or 3.12.1).
check_python() {
  local python
  local oldest

  python="$1"
  oldest="$2"
  if ! "$python" -c 'import sys; sys.exit(sys.version_info[:3] < tuple(map(int, sys.argv[1].split("."))))' "$oldest"; then
    showx "$python is older than version $oldest, or can't be run."
    return "$E_COMMON_PACKAGE"
  fi
}

# Write a copy of each Python program named after $3 from directory $1 into
# directory $2, under the same name, with a line after its "import sys" that
# puts directory $3 first in the path it loads its libraries from.  The caller
# creates $2, passes it to install_files as the source directory, and removes
# it.
# Returns E_COMMON_SOURCE if a file is missing from $1 or does not have exactly
# one line "import sys", or E_COMMON_INSTALL if a copy can't be written.
prepare_python_programs() {
  local source_dir
  local work_dir
  local library_dir
  local file

  source_dir="$1"
  work_dir="$2"
  library_dir="$3"
  shift 3
  for file in "$@"; do
    if [[ ! -f "$source_dir/$file" ]]; then
      showx "Unable to find $file in $source_dir."
      return "$E_COMMON_SOURCE"
    fi
    if [[ "$(grep -cx 'import sys' "$source_dir/$file")" != 1 ]]; then
      showx "Expected exactly one line 'import sys' in $source_dir/$file."
      return "$E_COMMON_SOURCE"
    fi
    if ! sed "s|^import sys\$|&\nsys.path.insert(0, \"$library_dir\")|" "$source_dir/$file" > "$work_dir/$file"; then
      showx "Unable to write $work_dir/$file."
      return "$E_COMMON_INSTALL"
    fi
  done
}

# Create each directory, owned by root, with mode $1 (or set the mode on one
# that exists).  Must be run as root; the caller checks that (require_root).
# Returns E_COMMON_INSTALL if one can't be created.
make_dirs() {
  local mode
  local dir

  mode="$1"
  shift
  for dir in "$@"; do
    if ! install -d -m "$mode" -o root -g root "$dir"; then
      showx "Unable to create $dir."
      return "$E_COMMON_INSTALL"
    fi
  done
}

# Install each file named after $5 from directory $1 into directory $2, owned
# by root, with mode $3.  $4 says how the installed file is named:
#   keep      the name is unchanged
#   strip     .sh or .py is removed from the name
#   hyphen    as strip, and each _ in the file's name (not in a directory in
#             its path) becomes -
# $5 says what to do with a file that is already installed:
#   replace   a copy with the same content, mode and owner is skipped
#             ("Unchanged"); any other is installed over ("Installed")
#   preserve  it is never changed: "Unchanged" if its content is the same as
#             the source's, "Kept modified" if not
# A file not yet installed is installed ("Installed"), creating missing
# leading directories of $2 (install -D).
# A file is written beside its place as <name>.new and then renamed, so that a
# program started meanwhile finds the old file or the new one, never a missing
# or partial one.
# Must be run as root; the caller checks that (require_root).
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
  local name
  local target

  source_dir="$1"
  dest_dir="$2"
  mode="$3"
  naming="$4"
  existing="$5"
  shift 5
  if [[ "$naming" != keep && "$naming" != strip && "$naming" != hyphen ]]; then
    showx "install_files: the naming '$naming' is not keep, strip or hyphen."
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
    name="${file##*/}"
    target="$dest_dir/${file%"$name"}"
    if [[ "$naming" != keep && ( "$name" == *.sh || "$name" == *.py ) ]]; then
      name="${name%.*}"
    fi
    if [[ "$naming" == hyphen ]]; then
      name="${name//_/-}"
    fi
    target+="$name"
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
    if ! install -D -T -m "$mode" -o root -g root "$source_dir/$file" "$target.new" \
        || ! mv -fT "$target.new" "$target"; then
      rm -f "$target.new"
      showx "Unable to install $file as $target."
      return "$E_COMMON_INSTALL"
    fi
    echo "Installed $target"
  done
}

# Read the settings file $1 into the associative array named $2, as KEY ->
# value.  A line is KEY=value, with double quotes around a value that has
# spaces; blank lines and lines starting with # are skipped.  With
# write_setting, the only code that knows this format.
# Returns E_COMMON_SETTINGS if the file can't be read or a line is not in the
# format.
read_config() {
  local file
  local -n config_ref="$2"
  local line
  local number
  local key
  local value

  file="$1"
  if [[ ! -r "$file" ]]; then
    showx "Unable to read $file."
    return "$E_COMMON_SETTINGS"
  fi
  number=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    number=$((number + 1))
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    if [[ -z "$line" || "$line" == \#* ]]; then
      continue
    fi
    if [[ ! "$line" =~ ^([A-Z_][A-Z0-9_]*)=(.*)$ ]]; then
      showx "$file line $number is not KEY=value."
      return "$E_COMMON_SETTINGS"
    fi
    key="${BASH_REMATCH[1]}"
    value="${BASH_REMATCH[2]}"
    if [[ "$value" =~ ^\"([^\"]*)\"$ ]]; then
      value="${BASH_REMATCH[1]}"
    elif [[ "$value" =~ [[:space:]\"] ]]; then
      showx "$file line $number has a value with spaces or a quote; put the whole value in double quotes."
      return "$E_COMMON_SETTINGS"
    fi
    config_ref["$key"]="$value"
  done < "$file"
}

# Set every KEY= line for key $2 in the settings file $1 to value $3, or add
# one at the end; the other lines, the owner and the mode are kept.  $3 must
# not contain a double quote, which the format can't hold.  The file is written
# beside its place as <name>.new and then renamed.
# Returns E_COMMON_SETTINGS if the file can't be read, or E_COMMON_INSTALL if
# it can't be written.
write_setting() {
  local file
  local key
  local value
  local line
  local text
  local found

  file="$1"
  key="$2"
  value="$3"
  if [[ "$value" =~ [[:space:]] ]]; then
    value="\"$value\""
  fi
  if [[ ! -r "$file" ]]; then
    showx "Unable to read $file."
    return "$E_COMMON_SETTINGS"
  fi
  text=""
  found=false
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*${key}= ]]; then
      line="$key=$value"
      found=true
    fi
    text+="$line"$'\n'
  done < "$file"
  if [[ "$found" == false ]]; then
    text+="$key=$value"$'\n'
  fi
  # The copy gives the new file the owner and mode of the old one
  if ! cp -p "$file" "$file.new" \
      || ! printf '%s' "$text" > "$file.new" \
      || ! mv -fT "$file.new" "$file"; then
    rm -f "$file.new"
    showx "Unable to write $file."
    return "$E_COMMON_INSTALL"
  fi
}

# Ask for each setting named after $4 that is empty in the associative array
# named $2, save the answer in the settings file $1 and put it in the array.
# The associative array named $3 has KEY -> what the setting is, for the
# prompt.  Function $4 is called with a key and an answer; it prints why and
# fails if the answer is not valid, and the setting is then asked for again.
# Returns E_COMMON_SETTINGS if an answer is empty or can't be read, or the
# value write_setting returns.
ask_settings() {
  local file
  local -n settings_ref="$2"
  local -n descriptions_ref="$3"
  local check
  local key
  local answer

  file="$1"
  check="$4"
  shift 4
  for key in "$@"; do
    if [[ -n "${settings_ref[$key]:-}" ]]; then
      continue
    fi
    while true; do
      answer=""
      if ! readx "On $(hostname), $key (${descriptions_ref[$key]}): " answer || [[ -z "$answer" ]]; then
        showx "$key is not set in $file."
        return "$E_COMMON_SETTINGS"
      fi
      if "$check" "$key" "$answer"; then
        break
      fi
    done
    write_setting "$file" "$key" "$answer" || return $?
    settings_ref["$key"]="$answer"
    echo "Saved $key in $file"
  done
}

# Print the template $1 with each @KEY@ replaced by the value of KEY in the
# associative array named $2.
# Returns E_COMMON_SOURCE if the template can't be read or has a placeholder
# with no value.
fill_template() {
  local template
  local -n values_ref="$2"
  local content
  local key

  template="$1"
  if ! content=$(< "$template"); then
    showx "Unable to read $template."
    return "$E_COMMON_SOURCE"
  fi
  for key in "${!values_ref[@]}"; do
    # Quoted replacement: an & in the value stays an & (bash 5.2)
    content="${content//"@$key@"/"${values_ref[$key]}"}"
  done
  if [[ "$content" =~ @[A-Z_]+@ ]]; then
    showx "$template: no value for ${BASH_REMATCH[0]}."
    return "$E_COMMON_SOURCE"
  fi
  printf '%s\n' "$content"
}

# Reload systemd's unit files.  Must be run as root; the caller checks that
# (require_root).
# Returns E_COMMON_INSTALL if systemctl daemon-reload fails.
reload_systemd() {
  if ! systemctl daemon-reload; then
    showx "Unable to reload systemd (systemctl daemon-reload)."
    return "$E_COMMON_INSTALL"
  fi
  echo "Reloaded systemd."
}
