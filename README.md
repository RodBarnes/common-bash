# common-bash

Bash libraries of functions used by other programs.  Each library is installed once, into `/usr/local/lib/common-bash/`.

The constants defined here are values these libraries' functions return (100-119), so that a caller can tell what failed.  All callers should refrain from using constants in that range to avoid conflicts.

## Layout

The repo's root holds only the libraries, the files that get installed.  Helpers (not installed) are in `setup/` and intended to be run from a clone of the repo: `install.sh`, `deploy.sh`, `manifest.sh` (what is installed and deployed) and `exits.sh` (their exit values).

## Installation

From the root of a clone of this repo:

```bash
bash setup/install.sh
```

This installs each library listed in `LIB_FILES` (in `setup/manifest.sh`) into `/usr/local/lib/common-bash/` (created, mode 755, if needed), owned by root, mode 644, with its name unchanged (the libraries are named without the repository prefix, e.g. `display.sh`).  Use the install again to deploy after changes.  A new library is added to `LIB_FILES`; both `setup/install.sh` and `setup/deploy.sh` follow it.

Earlier versions installed the libraries flat into `/usr/local/lib` as `common-*.sh`.  Those copies are not removed by the install; remove them once every program that loads them has moved to `/usr/local/lib/common-bash/`.

To install on other hosts, from the root of a clone of this repo:

```bash
bash setup/deploy.sh <target> [<target>...]
```

This copies the files to each target and runs `setup/install.sh` there (see setup/deploy.sh below).

## Using the libraries

It is recommended that any repo that uses these libraries list `common-bash` as a requirement in its README, and that the repo's installer checks that the libraries it loads are installed and stops with its own dependency exit value if they are not.

To load a library by name, with the directory as a parameter:

```bash
COMMON_LIB="${COMMON_LIB:-/usr/local/lib/common-bash}"
for lib in display privilege; do
  # shellcheck source=/dev/null
  if ! source "$COMMON_LIB/$lib.sh"; then
    echo "Unable to load $lib.sh from $COMMON_LIB." >&2
    exit 12  # the program's own value for a missing dependency
  fi
done
```

A library loads the other libraries it needs from its own directory, and fails to load if one of them is missing.

A function that fails prints a message to stderr and returns one of the values below:

```bash
require_nonroot || exit $?
mount_device_at_path "$device" "$mount" || exit $?
```

Each library holds its version as a timestamp in its own variable (`COMMON_DEPLOYMENT_VERSION`, `COMMON_DEVICE_VERSION`, `COMMON_DISPLAY_VERSION`, `COMMON_INSTALLATION_VERSION`, `COMMON_LOG_VERSION`, `COMMON_PRIVILEGE_VERSION`) which is updated via a pre-commit git hook.

## Return values

| Value | Name | Library | Meaning |
|---|---|---|---|
| 100 | `E_COMMON_PRIVILEGE` | privilege.sh | Run as root; run it as the user, without sudo |
| 101 | `E_COMMON_DEPENDENCY` | privilege.sh | A required command is missing; install it |
| 102 | `E_COMMON_DIRECTORY` | device.sh | A mount point or directory can't be created or removed |
| 103 | `E_COMMON_MOUNT` | device.sh | The device can't be mounted |
| 104 | `E_COMMON_UNMOUNT` | device.sh | The path can't be unmounted; something is using it |
| 105 | `E_COMMON_ROOT` | privilege.sh | Not run as root; run it with sudo |
| 106 | `E_COMMON_DEVICE` | device.sh | No block device matches the designator |
| 107 | `E_COMMON_LOG` | log.sh | The log file can't be created |
| 108 | `E_COMMON_PACKAGE` | installation.sh | A required package is not installed; install it |
| 109 | `E_COMMON_SOURCE` | installation.sh | A file to install is missing from the source directory |
| 110 | `E_COMMON_INSTALL` | installation.sh | A directory or file can't be installed, or systemd can't be reloaded |
| 111 | `E_COMMON_STAGE` | deployment.sh | The files to deploy can't be staged on this host |
| 112 | `E_COMMON_DEPLOY` | deployment.sh | The deployment failed on one or more targets |
| 113 | `E_COMMON_ARGUMENT` | installation.sh | A function was given a bad argument (e.g. not `keep` or `strip`); correct the caller |

114-119 are unassigned.  Modules in consumer repos may use 10-59 for their own values but should avoid 100+.

## display.sh

Terminal color names (`NOCOLOR`, `GREEN`, `LTGREEN`, `BLUE`, `LTBLUE`, `BLACK`, `DKGRAY`, `RED`, `LTRED`, `ORANGE`, `YELLOW`, `PURPLE`, `LTPURPLE`, `CYAN`, `LTCYAN`, `LTGRAY`, `WHITE`) and these functions:

- `printx <text>`: print in color to stdout.
- `readx <prompt> <variable>`: show the prompt in color on stderr and read the answer into the variable.
- `show <text>...`, `showx <text>...`: print (plain or in color) to stderr, so the text is not part of a function's output.
- `confirm <prompt>`: ask until the answer is `yes` or `no`; succeeds on yes, returns 1 on no.
- `choose_item <prompt> <line>...`: show the lines numbered from 1, then `0) Cancel`, and ask until the answer is a listed number; prints the number chosen, or 0 for Cancel or when no answer can be read.

Loads nothing.  Returns no values in 100-119.

## privilege.sh

- `require_nonroot`: returns `E_COMMON_PRIVILEGE` if running as root.
- `require_root`: returns `E_COMMON_ROOT` if not running as root.
- `require_commands <command>...`: returns `E_COMMON_DEPENDENCY` if any named command is missing, naming each one.

Loads `display.sh`.

## device.sh

- `mount_device_at_path <device> <mount> [<dir>]`: creates `<mount>` if needed, mounts `<device>` there and creates `<mount>/<dir>` if given and missing.  Returns `E_COMMON_DIRECTORY` or `E_COMMON_MOUNT`.  If `<dir>` can't be created, the device is left mounted for the caller's cleanup to unmount.
- `unmount_device_at_path <path>`: unmounts `<path>` if it is mounted.  Returns `E_COMMON_UNMOUNT`.
- `create_mount_point <prefix>`: creates a uniquely named directory `<prefix>.XXXXXX` and prints its path.  Returns `E_COMMON_DIRECTORY`.
- `remove_mount_point <path>`: removes a mount point made by `create_mount_point` (it must be empty).  Returns `E_COMMON_DIRECTORY`.
- `get_device <designator>`: prints the block device for a device path (`/dev/sdb6`), a device name (`sdb6`), a UUID, a PARTUUID or a LABEL, matched exactly.  Returns `E_COMMON_DEVICE`.
- `mount_new_point <device> <prefix> [<dir>]`: creates a mount point `<prefix>.XXXXXX`, mounts `<device>` there (creating `<dir>` under it if given) and prints the mount point.  On failure nothing is left mounted or created.  Returns the value of `create_mount_point` or `mount_device_at_path`.
- `release_mount_point <path>`: unmounts `<path>` if it is mounted and removes it; nothing is done for an empty path.  Returns the value of `unmount_device_at_path` or `remove_mount_point`.

Loads `display.sh`.

## log.sh

- `create_log <program> <name>`: creates (or empties) `/tmp/<program>_<name>.log` and prints its path.  Returns `E_COMMON_LOG`.
- `follow_log <file>`: shows the file on the terminal as it grows (`tail -f`).  Call it directly, not in `$(...)`, so that `unfollow_log` can stop it.
- `unfollow_log`: stops following the file, if it is followed.

```bash
g_logfile=$(create_log "$(basename "$0")" "$name") || exit $?
follow_log "$g_logfile"
...
unfollow_log
```

Loads `display.sh`.

## Setup manifest

A repository that uses `installation.sh` and `deployment.sh` keeps its data in `setup/manifest.sh` and its steps in `setup/install.sh` and `setup/deploy.sh`.  The manifest holds only values: `NAME`, `STAGING`, `DIR_MODE`, `PACKAGES`, and for each category of file (e.g. `LIB`, `PROG`, `CONF`, `UNIT`) its `<CAT>_DEST`, `<CAT>_MODE`, `<CAT>_NAMING` (`keep` or `strip`), `<CAT>_EXISTING` (`replace` or `preserve`) and `<CAT>_FILES`; then `SETUP_FILES` and `STAGE_FILES` (every category's files and the setup files).  `setup/install.sh` passes each category to `install_files`; `setup/deploy.sh` stages `STAGE_FILES`.  The libraries know nothing of any repository: everything comes in as arguments.  common-bash's own `setup/` follows the same form.

## installation.sh

Functions for a repository's installer (`setup/install.sh`).  The caller passes every directory; the library reads none of the caller's variables.

- `check_packages <package>...`: returns `E_COMMON_PACKAGE` if any package is not installed, naming every missing one.  A package removed with its configuration files left behind (dpkg status `config-files`) counts as missing.  It only checks; it never installs.
- `make_dirs <mode> <dir>...`: creates each directory, owned by root, with the mode (or sets the mode on one that exists).  Returns `E_COMMON_INSTALL`.
- `install_files <source dir> <dest dir> <mode> <keep|strip> <replace|preserve> <file>...`: installs each file from the source directory into the destination directory, owned by root, with the mode, creating missing leading directories.  `strip` removes `.sh` from the installed name; `keep` leaves it.  For a file already installed, `replace` skips a copy with the same content, mode and owner (`Unchanged <path>`) and installs over any other (`Installed <path>`); `preserve` never changes it, printing `Unchanged <path>` if its content is the same as the source's and `Kept modified <path>` if not (e.g. a configuration edited on the host).  A file not yet installed is installed (`Installed <path>`).  Returns `E_COMMON_ARGUMENT`, `E_COMMON_SOURCE` or `E_COMMON_INSTALL`.
- `reload_systemd`: runs `systemctl daemon-reload`.  Returns `E_COMMON_INSTALL`.

Needs `sudo`, `install`, `cmp`, `stat`, `dpkg-query`, and `systemctl` for `reload_systemd`; the caller checks for them with `require_commands`.

```bash
require_nonroot || exit $?
require_commands install sudo cmp stat dpkg-query || exit $?
check_packages rsync jq || exit $?
install_files "$g_repo_dir" "$LIB_DEST" "$LIB_MODE" "$LIB_NAMING" "$LIB_EXISTING" "${LIB_FILES[@]}" || exit $?
install_files "$g_repo_dir" "$PROG_DEST" "$PROG_MODE" "$PROG_NAMING" "$PROG_EXISTING" "${PROG_FILES[@]}" || exit $?
```

Loads `display.sh`.

## deployment.sh

Functions for a repository's deploy script (`setup/deploy.sh`).  The caller passes every directory; the library reads none of the caller's variables.

- `make_staging`: creates a temporary directory and prints its path.  Returns `E_COMMON_STAGE`.
- `stage_files <repo dir> <staging dir> <path>...`: copies each path, relative to the repository directory, into the staging directory at the same relative path.  A path may be a file or a directory (copied whole).  Returns `E_COMMON_STAGE` if a path is missing from the repository directory or can't be copied.
- `open_connection <target> <control> <command>`: logs in to the target, runs the command there, and keeps the connection open at the socket `<control>` for the `ssh` and `scp` that follow (OpenSSH `ControlMaster`).  Key login is tried first without any prompt; if it fails, a message says why ssh may ask for a password, and ssh is run again so that it can ask.  The connection closes itself 60 seconds after its last use if it is not closed.  Returns `E_COMMON_DEPLOY`.
- `close_connection <target> <control>`: closes the shared connection.
- `deploy_target <name> <staging dir> <target>`: copies the staging directory into the user's home on the target, runs `setup/install.sh` in it there, and removes it.  The target is logged in to once, with `open_connection`; `scp` and the `ssh` that runs the install use that connection.  Returns `E_COMMON_DEPLOY`.
- `deploy_targets <name> <staging dir> <target>...`: runs `deploy_target` for each target; a failure is reported and the next target goes on.  Returns `E_COMMON_DEPLOY`, after naming the failed targets, if any failed.
- `remove_staging <dir>`: removes the temporary directory; nothing is done for an empty path.  For the caller's EXIT trap.

The staging directory's name is the directory name used on each target (e.g. `~/example-deploy`); `<name>` is the repository's name, used in messages.  The staged directory must hold the repository's installer as `setup/install.sh`: that is what is run on each target.  Needs `mktemp`, `cp`, `ssh` and `scp` on the host where it runs; the caller checks for `ssh` and `scp` with `require_commands`.

```bash
g_tmp=$(make_staging) || exit $?
trap cleanup EXIT    # cleanup() calls remove_staging "$g_tmp"
stage_files "$g_repo_dir" "$g_tmp/example-deploy" "${STAGE_FILES[@]}" || exit $?
deploy_targets example "$g_tmp/example-deploy" "$@" || exit $?
```

Loads `display.sh`.

## setup/install.sh

Usage: `bash setup/install.sh [-h|--help] [-V|--version]`

Installs the libraries as described above under Installation, using `installation.sh`.  A library already installed unchanged is skipped.  When run, it loads `setup/exits.sh` and `setup/manifest.sh`, and `display.sh`, `privilege.sh` and `installation.sh` from the repository root, since the installed copies may not exist yet.

Exit values: its own `10` bad argument and `11` a library can't be loaded from the repository, defined in `setup/exits.sh` (shared with `setup/deploy.sh`).  Values from 100 come from the libraries it loads (`privilege.sh`, `installation.sh`); see Return values above.

## setup/deploy.sh

Usage: `bash setup/deploy.sh [-h|--help] [-V|--version] <target> [<target>...]`

Deploys common-bash to one or more targets, using `deployment.sh`.  This copies the files in `STAGE_FILES` in `setup/manifest.sh` (the libraries in `LIB_FILES`, and `setup/install.sh`, `setup/exits.sh` and `setup/manifest.sh` in `SETUP_FILES`) to `~/common-bash-deploy` on each target, in the same layout, runs `setup/install.sh` there, and removes the directory.  The ssh user is the one ssh's own configuration gives.  Each target is logged in to once per deployment: if the target accepts a key from this host, nothing is asked; if not, a message says so and ssh asks for the user's password on the target once.  On the target, sudo asks for the password.  A failure on one target is reported and deployment goes on to the next.

Requires `ssh` and `scp` on the host where it is run, and `sudo` on each target.  Only a clone of this repo is needed: like `setup/install.sh`, it loads `setup/exits.sh` and `setup/manifest.sh`, and `display.sh`, `privilege.sh` and `deployment.sh` from the repository root, the same copies it deploys.

Exit values: `10` bad option or no target, `11` a library can't be loaded from the repository.  Values from 100 come from the libraries it loads (`privilege.sh`, `deployment.sh`); see Return values above.
