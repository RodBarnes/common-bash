# common-bash
## General
Libraries of functions used by other bash programs.  Each library is installed once, into `/usr/local/lib/common-bash/`.

The constants defined here are values these libraries' functions return (100-119), so that a caller can tell what failed.  All callers should refrain from using constants in that range to avoid conflicts.

How the parts fit together, and the decisions behind them, are in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### Version
Each script has a variable (VERSION or similar) that serves to record the version of the script and is set by the pre-commit hook from the [git-hooks](https://www.github.com/RodBarnes/git-hooks) repository.  Programs display the value with the `-V|--version` option.

### Installation

From the root of a clone of this repo:

```bash
sudo bash setup/install.sh
```

This installs each library listed in `LIB_FILES` (in `setup/manifest.sh`) into `/usr/local/lib/common-bash/` (created, mode 755, if needed), owned by root, mode 644, with its name unchanged.  Use the install/deploy again to distribute after changes.  Additional libraries need to be added to `LIB_FILES` for it to be included in the install/deploy.

To install on other hosts, from the root of a clone of this repo:

```bash
bash setup/deploy.sh <target> [<target>...]
```

This copies the files to each target (using the ssh connection of the user) and runs `setup/install.sh` there with `sudo` (see setup/deploy.sh below).

### Using the libraries

To build an install/deploy for another repository with these libraries, see [docs/install-deploy.md](docs/install-deploy.md).

Any repo that uses these libraries should list `common-bash` as a requirement in its README, and that repo's installer should check that the libraries it loads are installed, stopping with its own dependency exit value if they are not present.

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

A library loads the other libraries it needs itself, and fails to load if one of them is missing.

### Return values
A function that fails prints a message to stderr and returns one of the values below:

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
| 108 | `E_COMMON_PACKAGE` | installation.sh | A required package is not installed, or is too old; install or upgrade it |
| 109 | `E_COMMON_SOURCE` | installation.sh | A file to install is missing from the source directory, is a Python program without exactly one `import sys` line, or is a template with a placeholder that has no value |
| 110 | `E_COMMON_INSTALL` | installation.sh | A directory or file can't be installed, a program's copy or a settings file can't be written, or systemd can't be reloaded |
| 111 | `E_COMMON_STAGE` | deployment.sh | The files to deploy can't be staged on this host |
| 112 | `E_COMMON_DEPLOY` | deployment.sh | The deployment failed on one or more targets |
| 113 | `E_COMMON_ARGUMENT` | installation.sh | A function was given a bad argument (e.g. not `keep`, `strip` or `hyphen`); correct the caller |
| 114 | `E_COMMON_SETTINGS` | installation.sh | A settings file can't be read, has a line that is not `KEY=value`, or has no value for a required setting; correct the file |

115-119 are unassigned.  Modules in consumer repos may use 10-59 for their own values but should avoid 100+.

## display.sh

Loads nothing.

Color constants for use in text: `NOCOLOR`, `GREEN`, `LTGREEN`, `BLUE`, `LTBLUE`, `BLACK`, `DKGRAY`, `RED`, `LTRED`, `ORANGE`, `YELLOW`, `PURPLE`, `LTPURPLE`, `CYAN`, `LTCYAN`, `LTGRAY`, `WHITE`.

None of these functions returns a value in 100-119.

- `printx <text>`: prints the text in color to stdout.
  - `<text>`: the text to print.
- `show <text>...`: prints the text to stderr, so it is not part of a function's output.
  - `<text>...`: the words to print, joined by spaces.
- `showx <text>...`: as `show`, in color.
  - `<text>...`: the words to print, joined by spaces.
- `readx <prompt> <variable>`: shows the prompt in color on stderr and reads the answer.
  - `<prompt>`: the text to show.
  - `<variable>`: the name (not the value) of the variable to receive the answer.
  - Returns non-zero if no answer can be read (e.g. end of input).
- `confirm <prompt>`: asks until the answer is `yes` or `no`.
  - `<prompt>`: the question; ` (yes/no) ` is added to it.
  - Returns 0 on yes, 1 on no.
- `choose_item <prompt> <line>...`: shows the lines numbered from 1, then `0) Cancel`, and asks until the answer is a listed number; prints that number, or 0 for Cancel or when no answer can be read.
  - `<prompt>`: the text to show when asking.
  - `<line>...`: the choices, one argument each.

## privilege.sh

Loads `display.sh`.

- `require_nonroot`: checks that the program is not running as root.
  - Returns `E_COMMON_PRIVILEGE`.
- `require_root`: checks that the program is running as root.
  - Returns `E_COMMON_ROOT`.
- `require_commands <command>...`: checks that each command can be found, naming each one that can't.
  - `<command>...`: the command names.
  - Returns `E_COMMON_DEPENDENCY`.

## device.sh

Loads `display.sh`.

- `get_device <designator>`: prints the block device that matches the designator exactly.
  - `<designator>`: a device path (`/dev/sdb6`), a device name (`sdb6`), a UUID, a PARTUUID or a LABEL.
  - Returns `E_COMMON_DEVICE`.
- `mount_new_point <device> <prefix> [<dir>]`: creates a uniquely named mount point, mounts the device there and prints the mount point's path.  On failure nothing is left mounted or created.
  - `<device>`: the block device (e.g. from `get_device`).
  - `<prefix>`: the path the mount point's name begins with (e.g. `/tmp/example`).
  - `<dir>`: optional; a directory to create under the mount point if missing.
  - Returns `E_COMMON_DIRECTORY` or `E_COMMON_MOUNT`.
- `release_mount_point <path>`: unmounts the path if it is mounted and removes it; does nothing for an empty path.
  - `<path>`: a mount point from `mount_new_point` or `create_mount_point`.
  - Returns `E_COMMON_UNMOUNT` or `E_COMMON_DIRECTORY`.
- `mount_device_at_path <device> <mount> [<dir>]`: mounts the device at the given path, creating it if needed.  If `<dir>` can't be created, the device is left mounted for the caller to unmount.
  - `<device>`: the block device.
  - `<mount>`: the mount point.
  - `<dir>`: optional; a directory to create under the mount point if missing.
  - Returns `E_COMMON_DIRECTORY` or `E_COMMON_MOUNT`.
- `unmount_device_at_path <path>`: unmounts the path if it is mounted.
  - `<path>`: the mount point.
  - Returns `E_COMMON_UNMOUNT`.
- `create_mount_point <prefix>`: creates a uniquely named, empty directory and prints its path.
  - `<prefix>`: the path the directory's name begins with.
  - Returns `E_COMMON_DIRECTORY`.
- `remove_mount_point <path>`: removes a mount point made by `create_mount_point`.
  - `<path>`: the mount point; it must be unmounted and empty.
  - Returns `E_COMMON_DIRECTORY`.

## log.sh

Loads `display.sh`.

- `create_log <program> <name>`: creates (or empties) `/tmp/<program>_<name>.log` and prints its path.
  - `<program>`: the program's name.
  - `<name>`: a name for this run (e.g. a timestamp).
  - Returns `E_COMMON_LOG`.
- `follow_log <file>`: shows the file on the terminal as it grows, until `unfollow_log` is called.  Call it directly, not in `$(...)`.
  - `<file>`: the log file.
- `unfollow_log`: stops following the log file, if it is followed.

## installation.sh

Functions for a repository's installer (`setup/install.sh`).  Loads `display.sh`.

`make_dirs`, `install_files` and `reload_systemd` must be run as root; the caller checks that once, with `require_root`.

Requires `install`, `mv`, `rm`, `cmp` and `stat`; `dpkg-query` for `check_packages`; `grep` and `sed` for `prepare_python_programs`; `cp`, `mv` and `rm` for `write_setting`; `hostname` for `ask_settings`; and `systemctl` for `reload_systemd`.  The caller checks for the ones it needs with `require_commands`.

- `check_packages <package>...`: checks that each package is installed, naming every missing one.  A package removed with its configuration files left behind (dpkg status `config-files`) counts as missing.  It never installs.
  - `<package>...`: the package names.
  - Returns `E_COMMON_PACKAGE`.
- `check_python <python> <oldest version>`: checks that the Python can be run and is not older than the version.
  - `<python>`: the interpreter's path (e.g. `/usr/bin/python3`).
  - `<oldest version>`: the oldest version accepted, as numbers separated by periods (e.g. `3.12` or `3.12.1`).
  - Returns `E_COMMON_PACKAGE`.
- `prepare_python_programs <source dir> <work dir> <library dir> <file>...`: writes a copy of each Python program into the work directory, under the same name, that loads its libraries from the library directory.
  - `<source dir>`: the directory the programs are read from (e.g. the repository's `src/`).
  - `<work dir>`: an existing directory, not `<source dir>`, that the caller creates and removes (e.g. with `mktemp -d`); pass it to `install_files` as its `<source dir>`.
  - `<library dir>`: the directory the repository's Python libraries are installed in (e.g. `/usr/local/lib/example`).
  - `<file>...`: the programs, as file names in `<source dir>`.  Each must have exactly one line that is `import sys` and nothing else, before the imports of the repository's own libraries.
  - Returns `E_COMMON_SOURCE` or `E_COMMON_INSTALL`.
- `make_dirs <mode> <dir>...`: creates each directory, owned by root, with the mode, or sets the mode on one that exists.
  - `<mode>`: an octal mode (e.g. `755`).
  - `<dir>...`: the directories.
  - Returns `E_COMMON_INSTALL`.
- `install_files <source dir> <dest dir> <mode> <naming> <existing> <file>...`: installs each file into the destination directory, owned by root, with the mode, and prints a line for each: `Installed <path>`, `Unchanged <path>` or `Kept modified <path>`.
  - `<source dir>`: the directory the files are read from (e.g. the repository's `src/`).
  - `<dest dir>`: the directory to install into; it need not exist.
  - `<mode>`: an octal mode for the installed files (e.g. `644`).
  - `<naming>`: `keep` to install under the same name, `strip` to remove `.sh` or `.py` from the installed name, `hyphen` to do the same and change each `_` in the file's name to `-` (`example_backup.py` is installed as `example-backup`).
  - `<existing>`: what to do with a file already installed.  `replace`: install over it unless it is the same in content, mode and owner (`Unchanged`).  `preserve`: never change it; `Unchanged` if its content is the same as the source's, `Kept modified` if not (e.g. a configuration edited on the host).
  - `<file>...`: the files, as paths relative to `<source dir>`.
  - Returns `E_COMMON_ARGUMENT`, `E_COMMON_SOURCE` or `E_COMMON_INSTALL`.
- `read_config <file> <config>`: reads a settings file into an array.  Each line is `KEY=value`, with double quotes around a value that has spaces; blank lines and lines starting with `#` are skipped.
  - `<file>`: the settings file.
  - `<config>`: the name of an associative array declared by the caller (`declare -A`); each setting read is put in it, under its key.
  - Returns `E_COMMON_SETTINGS`.
- `write_setting <file> <key> <value>`: sets one setting in a settings file, adding it if it is not there.  The other lines, the owner and the mode are kept.
  - `<file>`: an existing settings file.
  - `<key>`: the setting's name: capital letters, digits and `_`.
  - `<value>`: the value, without quotes around it; it must not contain a double quote.
  - Returns `E_COMMON_SETTINGS` or `E_COMMON_INSTALL`.
- `ask_settings <file> <config> <descriptions> <check> <key>...`: asks for each setting that is empty, saves the answer in the file and puts it in the array.
  - `<file>`: the settings file, already read with `read_config`.
  - `<config>`: the name of the array filled by `read_config`.
  - `<descriptions>`: the name of an associative array with, under each key, what the setting is, for the prompt.
  - `<check>`: the name of a function of the caller.  It is called with a key and an answer, and must print the reason and return non-zero if the answer is not valid; the setting is then asked for again.  It must refuse a value with a double quote.
  - `<key>...`: the required settings.
  - Returns `E_COMMON_SETTINGS` (also for an empty answer) or `E_COMMON_INSTALL`.
- `fill_template <template> <values>`: prints the template with each `@KEY@` replaced by its value.
  - `<template>`: the file; a placeholder is a key between two `@`, in capital letters and `_` only.
  - `<values>`: the name of an associative array with the value for each key.
  - Returns `E_COMMON_SOURCE`.
- `reload_systemd`: reloads systemd's unit files (`systemctl daemon-reload`).
  - Returns `E_COMMON_INSTALL`.

## deployment.sh

Functions for a repository's deploy script (`setup/deploy.sh`).  Loads `display.sh`.

Requires `mktemp`, `cp`, `ssh` and `scp` on the host where it runs; the caller checks for `ssh` and `scp` with `require_commands`.

- `make_staging`: creates a temporary directory and prints its path.
  - Returns `E_COMMON_STAGE`.
- `stage_files <repo dir> <staging dir> <path>...`: copies each path from the repository directory into the staging directory, at the same relative path.
  - `<repo dir>`: the repository's root.
  - `<staging dir>`: a directory under the one from `make_staging`, named for the directory to use in the user's home on each target (e.g. `$tmp/example-deploy`); it need not exist.  It must end up holding `setup/install.sh`.
  - `<path>...`: files or directories (copied whole), relative to `<repo dir>`.
  - Returns `E_COMMON_STAGE`.
- `deploy_targets <name> <staging dir> <target>...`: runs `deploy_target` for each target, going on to the next after a failure, then names the targets that failed.
  - `<name>`: the repository's name.
  - `<staging dir>`: the directory filled by `stage_files`.
  - `<target>...`: ssh destinations (`host`, `user@host`, or an ssh config alias).
  - Returns `E_COMMON_DEPLOY` if any target failed.
- `deploy_target <name> <staging dir> <target>`: copies the staging directory into the user's home on the target under the same name, runs `setup/install.sh` in it there with `sudo`, and removes it.
  - `<name>`: the repository's name.
  - `<staging dir>`: the directory filled by `stage_files`.
  - `<target>`: an ssh destination (`host`, `user@host`, or an ssh config alias).
  - Returns `E_COMMON_DEPLOY`.
- `open_connection <target> <control> <command>`: logs in to the target, runs the command there, and leaves the connection open for later `ssh` and `scp` commands that pass `-o ControlPath=<control>`.  If the target doesn't accept a key from this host, ssh asks for the password.
  - `<target>`: an ssh destination.
  - `<control>`: the socket path for the connection (an ssh `ControlPath`, e.g. `$tmp/ssh-%C`).
  - `<command>`: the command to run on the target.
  - Returns `E_COMMON_DEPLOY`.
- `close_connection <target> <control>`: closes a connection made by `open_connection`, if it is open.
  - `<target>`, `<control>`: as given to `open_connection`.
- `remove_staging <dir>`: removes the temporary directory; does nothing for an empty path.  For the caller's EXIT trap.
  - `<dir>`: the directory from `make_staging`.

## setup/install.sh

Usage: `sudo bash setup/install.sh [-h|--help] [-V|--version]`

Installs the libraries as described above under Installation.  A library already installed unchanged is skipped.  Runs from a clone; no installed copy of common-bash is needed.

Exit values: its own `10` bad argument and `11` a library can't be loaded from the repository, defined in `setup/exits.sh` (shared with `setup/deploy.sh`).  Values from 100 come from the libraries it loads (`privilege.sh`, `installation.sh`); see Return values above.

## setup/deploy.sh

Usage: `bash setup/deploy.sh [-h|--help] [-V|--version] <target> [<target>...]`

Deploys common-bash to one or more targets.  This copies the files the install needs to `~/common-bash-deploy` on each target, runs `setup/install.sh` there with `sudo`, and removes the directory.  The ssh user is the one ssh's own configuration gives.  If a target doesn't accept a key from this host, ssh asks once for the user's password on the target; sudo on the target asks for its password.  A failure on one target is reported and deployment goes on to the next.  Runs from a clone; no installed copy of common-bash is needed.

Requires `ssh` and `scp` on the host where it is run, and `sudo` on each target.

Exit values: `10` bad option or no target, `11` a library can't be loaded from the repository.  Values from 100 come from the libraries it loads (`privilege.sh`, `deployment.sh`); see Return values above.
