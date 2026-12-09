# common-bash

Bash libraries of functions used by programs in more than one repository.  Each library is installed once, into `/usr/local/lib`, and loaded from there by the programs that use it.

Constants are not shared: a repository that uses these libraries defines its own exit values.  The only constants defined here are the values these libraries' functions return (100-119), so that a caller can tell what failed.

## Requirements

- bash
- sudo (the installer, and the functions in `common-device.sh`, elevate only the steps that need it)

## Installation

From a clone of this repository, as the user (not with sudo):

```bash
bash common-install.sh
```

It installs each `common-*.sh` library into `/usr/local/lib`, owned by root, mode 644, with its name unchanged.  Run it again after pulling changes.

## Using the libraries

A repository that uses these libraries lists `common-bash` as a requirement in its README.  Its installer checks that the libraries it loads are installed and stops with its own dependency exit value if they are not; it never copies or installs them itself.

Load a library by name, with the directory as a parameter:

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

A library loads the other libraries it needs from its own directory, and fails to load if one of them is missing.  Loading a library more than once is harmless.

A function that fails prints a message to stderr and returns one of the values below; the caller decides what to do:

```bash
require_nonroot || exit $?
mount_device_at_path "$device" "$mount" || exit $?
```

Each library holds its version as a timestamp in its own variable (`COMMON_DISPLAY_VERSION`, `COMMON_DEVICE_VERSION`, `COMMON_PRIVILEGE_VERSION`), so it does not overwrite the loading program's `VERSION`.

## Return values

| Value | Name | Library | Meaning |
|---|---|---|---|
| 100 | `E_COMMON_PRIVILEGE` | common-privilege.sh | Run as root; run it as the user, without sudo |
| 101 | `E_COMMON_DEPENDENCY` | common-privilege.sh | A required command is missing; install it |
| 102 | `E_COMMON_DIRECTORY` | common-device.sh | A mount point or directory can't be created or removed |
| 103 | `E_COMMON_MOUNT` | common-device.sh | The device can't be mounted |
| 104 | `E_COMMON_UNMOUNT` | common-device.sh | The path can't be unmounted; something is using it |

105-119 are unassigned.  Repositories use 10-59 for their own values and never 100-119.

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

Installs the libraries as described under Installation.  Run as the user; `sudo` is used only for the install.  It loads `common-display.sh` and `common-privilege.sh` from its own directory, since the installed copies may not exist yet.

Exit values: `10` bad argument, `11` a library can't be found or loaded in the repository, `12` `install` failed, `100` run as root, `101` a required command (`install`, `sudo`) is missing.

## Changes

An existing function's behavior changes only as a planned migration across the repositories that use it; new behavior gets a new function.
