# Install and deploy with common-bash

How to include a `setup/install.sh` and `setup/deploy.sh` for another repository based upon the `installation.sh` and `deployment.sh` libraries.  The functions themselves are described in the [README](../README.md).  This repository's own `setup/install.sh`, `setup/deploy.sh` and `setup/manifest.sh` follow this model and can be copied as a starting point.

## The model

A repository keeps three files in `setup/`:

- `manifest.sh`: the data; what the repository installs, where, and how.
- `install.sh`: the steps to install the files on the host it runs on.  It requires root (`require_root`) and is run with `sudo`; the steps in it don't use `sudo`.
- `deploy.sh`: the steps to copy the files to other hosts (targets) and run `install.sh` on each with `sudo`.  It is run as the user.

Every file the repository installs is in `src/`, with no subdirectories.  A file added there is installed and deployed by adding it to the manifest which is sourced by the install and deploy scripts.

The common-bash repo must be installed on the host where `deploy.sh` is run and on each target, since both scripts load it from `/usr/local/lib/common-bash`.  Each script checks that the libraries it loads are installed and stops with the repository's own dependency exit value if they are not.

## Copy and change

Copy `setup/install.sh`, `setup/deploy.sh`, `setup/exits.sh` and `setup/manifest.sh` from this repository into the new repository's `setup/`, then change them as follows.

1. `manifest.sh`: replace the values with the repository's own (see manifest.sh below).
2. `install.sh` and `deploy.sh`, the library loading: While this repository loads its libraries from its own clone (`$g_source_dir`) -- since it is the source repo for these scripts -- a repository that consumes the functions must load them from the installed copy of common-bash.  In each script, replace the `for lib in ...` loop that follows the loading of `manifest.sh` with the block below.  In `install.sh`, keep the `g_source_dir` line above the loop, since the files are installed from there, but correct its comment, and remove the comment that says everything is loaded from the repository.  In `deploy.sh`, remove the `g_source_dir` line and its comment, since only the loop uses it; the list is `display privilege deployment`.

   ```bash
   COMMON_LIB="${COMMON_LIB:-/usr/local/lib/common-bash}"
   for lib in display privilege installation; do
     # shellcheck source=/dev/null
     if ! source "$COMMON_LIB/$lib.sh"; then
       echo "Unable to load $lib.sh from $COMMON_LIB; install common-bash first." >&2
       exit "$E_DEPENDENCY"
     fi
   done
   ```

3. `exits.sh`: define the repository's own exit values, including `E_DEPENDENCY` used above.  The `E_FILE` literal written in each script's loader must match the value of `E_FILE` in `exits.sh`.  The copied file does not have `E_DEPENDENCY`; add it, with a number the repository does not already use:

   ```bash
   E_DEPENDENCY=12 # The common-bash libraries can't be loaded; install common-bash
   ```

4. `install.sh`:
   - `make_dirs` takes every category's `_DEST`, and each category gets its own `install_files` line;
   - add `check_packages` if the repository needs packages;
   - add `reload_systemd`, and `systemctl` to `require_commands`, if it installs systemd units;
   - add the steps under Python programs below if it installs any;
   - add the steps under Settings and templates below if what it installs depends on the host;
   - change the `show_syntax` text to describe what it installs.
5. `deploy.sh`: nothing beyond item 2, unless the install needs settings (see Settings and templates below); everything else comes from the manifest.

## manifest.sh

The manifest is never installed.  `install.sh` and `deploy.sh` source it and pass its values to the library functions.  The names below are the ones this repository's `setup/install.sh` and `setup/deploy.sh` use, so a repository that copies those scripts keeps them.

Values for the repository:

- `NAME`: the repository's name, shown in messages.
- `STAGING`: the name of the directory `deploy.sh` creates in the user's home on each target (e.g. `example-deploy`).
- `SOURCE`: the directory in the repository that holds every installed file (`src`).
- `DIR_MODE`: the octal mode `make_dirs` gives the directories `install.sh` creates (e.g. `755`).

Values for each category of installed files.  A category is a set of files installed the same way; files that differ in any of the first four values below belong in separate categories (e.g. `LIB_` for libraries, `BIN_` for programs, `CONF_` for configuration kept with `preserve`).  Each value is named with the category's prefix:

- `<PREFIX>_DEST`: the directory the files are installed into.
- `<PREFIX>_MODE`: the octal mode of the installed files (e.g. `644` for libraries, `755` for programs).
- `<PREFIX>_NAMING`: `keep` to install under the same name, `strip` to remove `.sh` or `.py` from the installed name, or `hyphen` to do the same and change each `_` in the file's name to `-`.
- `<PREFIX>_EXISTING`: `replace` or `preserve` (see `install_files` in the README).
- `<PREFIX>_FILES`: an array of the files, as paths relative to `src/` (`SOURCE`).

Each category needs its directory in the `make_dirs` call and its own line in `setup/install.sh`:

```bash
install_files "$g_source_dir" "$BIN_DEST" "$BIN_MODE" "$BIN_NAMING" "$BIN_EXISTING" "${BIN_FILES[@]}" || exit $?
```

Values for deployment:

- `SETUP_FILES`: an array of the setup files the install needs on the target: `setup/install.sh` (which `deploy_target` runs), `setup/manifest.sh`, and every other file under `setup/` that `install.sh` loads (e.g. `setup/exits.sh`).
- `STAGE_FILES`: an array of `"$SOURCE"`, which is copied whole, and `SETUP_FILES`.  `deploy.sh` copies only these to the target; without `"$SOURCE"` the installed files are missing there and `install.sh` fails with `E_COMMON_SOURCE`.

An example for a repository that installs a library and two programs:

```bash
readonly NAME=example
readonly STAGING=example-deploy
readonly SOURCE=src
readonly DIR_MODE=755

readonly LIB_DEST=/usr/local/lib/example
readonly LIB_MODE=644
readonly LIB_NAMING=keep
readonly LIB_EXISTING=replace
readonly -a LIB_FILES=(
  shared.sh
)

readonly BIN_DEST=/usr/local/bin
readonly BIN_MODE=755
readonly BIN_NAMING=strip
readonly BIN_EXISTING=replace
readonly -a BIN_FILES=(
  example-backup.sh
  example-restore.sh
)

readonly -a SETUP_FILES=(
  setup/install.sh
  setup/exits.sh
  setup/manifest.sh
)

readonly -a STAGE_FILES=(
  "$SOURCE"
  "${SETUP_FILES[@]}"
)
```

## Settings and templates

An installer never asks for settings.  How a repository gets the values that differ between hosts depends on what uses them:

- Only the installed programs use them: put a file with default values in `src/`, in a category with `preserve`.  The first install puts it in place, no later install changes it, and the user edits it there.  Nothing below is needed.
- The install itself uses them (e.g. a user name or a directory in a systemd unit): the user fills in a copy of the settings file in `src/`, kept outside the clone, and gives it to `setup/install.sh` or `setup/deploy.sh` with `--config <file>`.  The install checks every value before it changes anything, then installs the file over the host's settings.  Without `--config` it uses the settings already on the host.

The rest of this section is for the second case.  The files that use the values are templates in `src/`, with `@KEY@` where a value goes.  The repository's README explains what to fill in.

In `manifest.sh`, add the name the settings file has in the staged copy, a category for the settings file with `replace`, and a category for the templates:

```bash
readonly STAGED_CONFIG=host.conf  # name in STAGING of the file given to deploy.sh

readonly CONF_DEST=/etc
readonly CONF_MODE=644
readonly CONF_NAMING=keep
readonly CONF_EXISTING=replace
readonly -a CONF_FILES=(
  example.conf
)

readonly UNIT_DEST=/etc/systemd/system
readonly UNIT_MODE=644
readonly UNIT_NAMING=keep
readonly UNIT_EXISTING=replace
readonly -a UNIT_FILES=(
  example.service
)
```

In `install.sh`:

1. Add `cp` and `mktemp` to `require_commands`, and after it a working directory with its EXIT trap, as under Python programs below.
2. Accept the option: add `config:` to getopt's `--longoptions`, describe `--config <file>` in `show_syntax`, and add this line to the `case`:

   ```bash
       --config)     g_given="$2"; shift 2 ;;
   ```

3. Before the main part, declare the settings and the functions that check and read them.  `check_setting` here is an example; each repository has its own rules:

   ```bash
   readonly CONFIG="$CONF_DEST/${CONF_FILES[0]}"
   readonly -a REQUIRED_SETTINGS=(EXAMPLE_USER)
   declare -A g_config
   g_given=""  # the settings file given to this install; empty to use CONFIG

   # Check value $2 for setting $1.  Returns E_ARGUMENT if it is not valid.
   check_setting() {
     if [[ "$1" == EXAMPLE_USER ]] && ! id -u "$2" > /dev/null 2>&1; then
       showx "$1: there is no user '$2'."
       return "$E_ARGUMENT"
     fi
   }

   # Read the settings into g_config from g_given, or from CONFIG if none was
   # given, and check them, naming every one that is not valid.
   # Returns E_ARGUMENT if there are no settings or one is not valid, or the
   # value read_config returns.
   read_settings() {
     local key
     local valid

     if [[ -z "$g_given" && ! -e "$CONFIG" ]]; then
       showx "There are no settings yet ($CONFIG).  Fill in a copy of $SOURCE/${CONF_FILES[0]} and give it with --config <file>."
       return "$E_ARGUMENT"
     fi
     read_config "${g_given:-$CONFIG}" g_config || return $?
     valid=true
     for key in "${REQUIRED_SETTINGS[@]}"; do
       check_setting "$key" "${g_config[$key]:-}" || valid=false
     done
     if [[ "$valid" == false ]]; then
       return "$E_ARGUMENT"
     fi
   }
   ```

4. After the working directory is created, and before anything is installed, read the settings and fill in each template.  `deploy.sh` puts the file given to it in the staged copy, where the install finds it:

   ```bash
   if [[ -z "$g_given" && -f "$g_repo_dir/$STAGED_CONFIG" ]]; then
     g_given="$g_repo_dir/$STAGED_CONFIG"
   fi
   read_settings || exit $?
   for name in "${UNIT_FILES[@]}"; do
     fill_template "$g_source_dir/$name" g_config > "$g_work_dir/$name" || exit $?
   done
   ```

5. Install the settings file only if one was given, and the filled templates from the working directory.  The settings file is copied there first, since `install_files` installs a file under the name it has:

   ```bash
   if [[ -n "$g_given" ]]; then
     if ! cp "$g_given" "$g_work_dir/${CONF_FILES[0]}"; then
       showx "Unable to copy $g_given."
       exit "$E_FILE"
     fi
     install_files "$g_work_dir" "$CONF_DEST" "$CONF_MODE" "$CONF_NAMING" "$CONF_EXISTING" "${CONF_FILES[@]}" || exit $?
   fi
   install_files "$g_work_dir" "$UNIT_DEST" "$UNIT_MODE" "$UNIT_NAMING" "$UNIT_EXISTING" "${UNIT_FILES[@]}" || exit $?
   ```

In `deploy.sh`:

1. Accept the option as in `install.sh`, with `g_config=""` declared beside `g_tmp` and this line in the `case`:

   ```bash
       --config)     g_config="$2"; shift 2 ;;
   ```

2. After the check that a target was given, accept the option for one target only:

   ```bash
   if [[ -n "$g_config" ]] && (( $# > 1 )); then
     showx "--config is for one target, since the settings differ between hosts."
     exit "$E_ARGUMENT"
   fi
   ```

3. Between `stage_files` and `deploy_targets`, add the file to the staged copy:

   ```bash
   if [[ -n "$g_config" ]] && ! cp "$g_config" "$g_tmp/$STAGING/$STAGED_CONFIG"; then
     showx "Unable to read $g_config."
     exit "$E_FILE"
   fi
   ```

## Python programs

A repository with Python programs uses the same three files in `setup/`, with the additions below.  Its libraries are an ordinary category, installed with `keep`.  Its programs are installed from prepared copies, which load the libraries from `LIB_DEST`; `prepare_python_programs` in the README says what a program must contain.

In `manifest.sh`, add the package, the interpreter and the oldest version that runs the programs, and list the programs with their `.py` names:

```bash
readonly -a PACKAGES=(
  python3
)
readonly PYTHON=/usr/bin/python3
readonly PYTHON_VERSION=3.12

readonly BIN_DEST=/usr/local/bin
readonly BIN_MODE=755
readonly BIN_NAMING=hyphen     # example_backup.py is installed as example-backup
readonly BIN_EXISTING=replace
readonly -a BIN_FILES=(
  example_backup.py
)
```

In `exits.sh`, define a value for a working directory that can't be created (`E_PREPARE` below).

In `install.sh`:

1. Add `dpkg-query`, `grep`, `mktemp` and `sed` to `require_commands`.
2. Before the main part, add the function that removes the working directory:

   ```bash
   g_work_dir=""  # holds the prepared programs; removed by clean_up

   # Remove the working directory when the script ends
   clean_up() {
     if [[ -n "$g_work_dir" ]]; then
       rm -rf "$g_work_dir"
     fi
   }
   ```

3. After `require_commands`, make the checks and prepare the programs, before anything is installed:

   ```bash
   check_packages "${PACKAGES[@]}" || exit $?
   check_python "$PYTHON" "$PYTHON_VERSION" || exit $?

   trap clean_up EXIT
   if ! g_work_dir=$(mktemp -d); then
     showx "Unable to create a working directory."
     exit "$E_PREPARE"
   fi
   prepare_python_programs "$g_source_dir" "$g_work_dir" "$LIB_DEST" "${BIN_FILES[@]}" || exit $?
   ```

4. Install the programs from the working directory, after the libraries:

   ```bash
   install_files "$g_work_dir" "$BIN_DEST" "$BIN_MODE" "$BIN_NAMING" "$BIN_EXISTING" "${BIN_FILES[@]}" || exit $?
   ```

`deploy.sh` needs no change: the programs are prepared on each target, by its own `install.sh`.
