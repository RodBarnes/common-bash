# common-bash

Bash libraries of functions used by other programs.  Each library is installed once, into `/usr/local/lib/common-bash/`.

The constants defined here are values these libraries' functions return (100-119), so that a caller can tell what failed.  All callers should refrain from using constants in that range to avoid conflicts.

## Layout

The repo's root holds only the libraries, the files that get installed.  Helpers (not deployed) are in `setup/` and intended to be run from a clone of the repo: `install.sh`, `deploy.sh` and `exits.sh` (their exit values).

## Installation

From the root of a clone of this repo:

```bash
bash setup/install.sh
```

This installs each library listed in `COMMON_LIBS` (in `setup/install.sh`) into `/usr/local/lib/common-bash/` (created, mode 755, if needed), owned by root, mode 644, with its name unchanged (the libraries are named without the repository prefix, e.g. `display.sh`).  Use the install again to deploy after changes.  A new library is added to `COMMON_LIBS`.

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

Each library holds its version as a timestamp in its own variable (`COMMON_DISPLAY_VERSION`, `COMMON_DEVICE_VERSION`, `COMMON_LOG_VERSION`, `COMMON_PRIVILEGE_VERSION`) which is updated via a pre-commit git hook.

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

108-119 are unassigned.  Modules in consumer repos may use 10-59 for their own values but should avoid 100+.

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

## setup/install.sh

Usage: `bash setup/install.sh [-h|--help] [-V|--version]`

Installs the libraries as described above under Installation.  When run, it loads `display.sh` and `privilege.sh` from the repository root, since the installed copies may not exist yet.

Exit values: As a consumer (rather than a common module) reports `10` bad argument, `11` a library can't be found or loaded in the repository, `12` `install` failed.  In addition, it may report `100` run as root, `101` a required command (e.g., `install`, `sudo`) is missing to match the common constants.  Its own values (10-12) are defined in `setup/exits.sh`, shared with `setup/deploy.sh`.

## setup/deploy.sh

Usage: `bash setup/deploy.sh [-h|--help] [-V|--version] <target> [<target>...]`

Deploys common-bash to one or more targets.  This copies the libraries (the `*.sh` files in the repo root) and `setup/install.sh` and `setup/exits.sh` to `~/common-bash-deploy` on each target, in the same layout, runs `setup/install.sh` there, and removes the directory.  The ssh user is the one ssh's own configuration gives; on the target, sudo asks for the password.  A failure on one target is reported and deployment goes on to the next.

Requires `ssh` and `scp` on the host where it is run, and `sudo` on each target.  Only a clone of this repo is needed: like `setup/install.sh`, it loads `display.sh` and `privilege.sh` from the repository root, the same copies it deploys.

Exit values are like that of `setup/install.sh`.
