# common-bash

Bash libraries of functions used by other programs .  Each library is installed once, into `/usr/local/lib`, and loaded from there by the programs that use it.

The constants defined here are values these libraries' functions return (100-119), so that a caller can tell what failed.  All callers should refrain from using constants in that range to avoid conflicts.

## Installation

From a clone of this repo:

```bash
bash common-install.sh
```

This installs each library listed in `COMMON_LIBS` (in `common-install.sh`) into `/usr/local/lib`, owned by root, mode 644, with its name unchanged.  Use the install again to deploy after changes.  A new library is added to `COMMON_LIBS`.

To install on other hosts, from a clone of this repo:

```bash
bash common-deploy.sh <target> [<target>...]
```

This copies the files to each target and runs `common-install.sh` there (see common-deploy.sh below).

## Using the libraries

It is recommened that any repo that uses these libraries list `common-bash` as a requirement in its README, and that the repo's installer checks that the libraries it loads are installed and stops with its own dependency exit value if they are not.

To load a library by name, with the directory as a parameter:

```bash
COMMON_LIB="${COMMON_LIB:-/usr/local/lib}"
for lib in common-display common-privilege; do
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

Each library holds its version as a timestamp in its own variable (`COMMON_DISPLAY_VERSION`, `COMMON_DEVICE_VERSION`, `COMMON_PRIVILEGE_VERSION`) to avoid conflicts with the standard `VERSION` used in consumer repos.

## Return values

| Value | Name | Library | Meaning |
|---|---|---|---|
| 100 | `E_COMMON_PRIVILEGE` | common-privilege.sh | Run as root; run it as the user, without sudo |
| 101 | `E_COMMON_DEPENDENCY` | common-privilege.sh | A required command is missing; install it |
| 102 | `E_COMMON_DIRECTORY` | common-device.sh | A mount point or directory can't be created or removed |
| 103 | `E_COMMON_MOUNT` | common-device.sh | The device can't be mounted |
| 104 | `E_COMMON_UNMOUNT` | common-device.sh | The path can't be unmounted; something is using it |

105-119 are unassigned.  Modules in consumer repos may use 10-59 for their own values but should avoid 100+.

## common-display.sh

Terminal color names (`NOCOLOR`, `GREEN`, `LTGREEN`, `BLUE`, `LTBLUE`, `BLACK`, `DKGRAY`, `RED`, `LTRED`, `ORANGE`, `YELLOW`, `PURPLE`, `LTPURPLE`, `CYAN`, `LTCYAN`, `LTGRAY`, `WHITE`) and these functions:

- `printx <text>`: print in color to stdout.
- `readx <prompt> <variable>`: show the prompt in color on stderr and read the answer into the variable.
- `show <text>...`, `showx <text>...`: print (plain or in color) to stderr, so the text is not part of a function's output.
- `confirm <prompt>`: ask until the answer is `yes` or `no`; succeeds on yes, returns 1 on no.
- `choose_item <prompt> <line>...`: show the lines numbered from 1, then `0) Cancel`, and ask until the answer is a listed number; prints the number chosen, or 0 for Cancel or when no answer can be read.

Loads nothing.  Returns no values in 100-119.

## common-privilege.sh

- `require_nonroot`: returns `E_COMMON_PRIVILEGE` if running as root.
- `require_commands <command>...`: returns `E_COMMON_DEPENDENCY` if any named command is missing, naming each one.

Loads `common-display.sh`.

## common-device.sh

- `mount_device_at_path <device> <mount> [<dir>]`: creates `<mount>` if needed, mounts `<device>` there and creates `<mount>/<dir>` if given and missing.  Returns `E_COMMON_DIRECTORY` or `E_COMMON_MOUNT`.  If `<dir>` can't be created, the device is left mounted for the caller's cleanup to unmount.
- `unmount_device_at_path <path>`: unmounts `<path>` if it is mounted.  Returns `E_COMMON_UNMOUNT`.
- `create_mount_point <prefix>`: creates a uniquely named directory `<prefix>.XXXXXX` and prints its path.  Returns `E_COMMON_DIRECTORY`.
- `remove_mount_point <path>`: removes a mount point made by `create_mount_point` (it must be empty).  Returns `E_COMMON_DIRECTORY`.

Loads `common-display.sh`.

## common-install.sh

Usage: `bash common-install.sh [-h|--help] [-V|--version]`

Installs the libraries as described above under Installation.  When run, it loads `common-display.sh` and `common-privilege.sh` from its own directory, since the installed copies may not exist yet.

Exit values: As a consumer (rather than a common module) reports `10` bad argument, `11` a library can't be found or loaded in the repository, `12` `install` failed.  In addition, it may report `100` run as root, `101` a required command (`install`, `sudo`) is missing to match the common constants.  Its own values (10-12) are defined in `common-install-exits.sh`, shared with `common-deploy.sh`.

## common-deploy.sh

Usage: `bash common-deploy.sh [-h|--help] [-V|--version] <target> [<target>...]`

Deploys common-bash to one or more targets.  It copies the repo's `common-*.sh` files to `~/common-bash-deploy` on each target, runs `common-install.sh` there, and removes the directory.  The ssh user is the one ssh's own configuration gives; on the target, sudo asks for the password.  A failure on one target is reported and deployment goes on with the next.

Requires `ssh` and `scp` on this host, and `sudo` on each target.  Only a clone of this repo is needed on this host: like `common-install.sh`, it loads `common-display.sh` and `common-privilege.sh` from its own directory, the same copies it deploys.

Exit values: `10` bad option or no target, `11` a file can't be found, loaded or staged, `12` deployment failed on one or more targets, `100` run as root, `101` a required command (`ssh`, `scp`) is missing.
