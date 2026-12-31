# Architecture

How the parts of common-bash fit together. Purpose, use and the function reference are in the [README](../README.md); building another repository's install and deploy on these libraries is in [install-deploy.md](install-deploy.md).

## Repository

- `src/`: the libraries, flat. Everything in it is installed.
- `setup/`: `install.sh`, `deploy.sh`, and what they load: `exits.sh` (their exit values) and `manifest.sh`. None of it is installed.
- `setup/manifest.sh` is the single source for what is installed: it lists every file by category, with the category's destination, mode, naming and existing-copy policy. Nothing is inferred from the tree or from file names. There is one category, `LIB_`.

## The libraries

| Library in `src/` | Holds | Loads |
|---|---|---|
| `display.sh` | color names, messages, questions and the selection menu | nothing |
| `privilege.sh` | the checks for root, for not root, and for required commands | `display.sh` |
| `device.sh` | finding a block device, mounting and unmounting it | `display.sh` |
| `log.sh` | creating a log file and following it on the terminal | `display.sh` |
| `installation.sh` | the work of a repository's `setup/install.sh` | `display.sh` |
| `deployment.sh` | the work of a repository's `setup/deploy.sh` | `display.sh` |

They are installed in `/usr/local/lib/common-bash/`, mode 644, and are loaded, never run.

### How a library finds the others

A library loads `display.sh` from the directory it is in itself, taken from `BASH_SOURCE`. The libraries in use therefore always come from one directory, whether that is the installed one, a clone or a staged copy, and the program that loads them names the directory once. If `display.sh` can't be loaded, loading the library fails.

A program that loads several libraries loads `display.sh` several times. This is harmless: loading a library only defines names, and none of them is read-only.

### Names

A library shares one set of names with the program that loads it. Its constants for return values begin with `E_COMMON_` and its version is in `COMMON_<LIBRARY>_VERSION`, so that they don't replace the program's own `E_` constants or `VERSION`. The color names and the functions have no prefix.

The functions get what they need as arguments and don't read the program's variables. One value is kept between calls: `log.sh` holds the process ID of the `tail` started by `follow_log`, for `unfollow_log` to stop. That is why `follow_log` can't be called in `$(...)`, where the value would be lost with the subshell.

### Privileges

The functions run with the privileges of the caller. `device.sh` uses `sudo` for single commands: `mount`, `umount` and creating a directory. `make_dirs`, `install_files` and `reload_systemd` in `installation.sh` don't use it and must be run as root; the installer checks that once, at its start. `deploy_target` in `deployment.sh` runs the installer on the target with `sudo`. `create_mount_point` and `remove_mount_point` don't use it, so the caller must be able to write where the mount point is made.

## Standard output and standard error

Standard output is for a function's result, so that a caller can take it with `$(...)`. Failure messages and questions go to standard error, so that they can't become part of a result.

| To standard output | To standard error |
|---|---|
| a result: a device, a mount point, a log file or temporary directory path, the number chosen in a menu | every failure message (`showx`) |
| text the caller prints with `printx` | text the caller prints with `show` or `showx` |
| the progress of an install or a deploy (`Installed`, `Unchanged`, `Deploying`) | prompts (`readx`) and the lines of a menu |
| the log, while `follow_log` shows it | the notice that a target may ask for a password |

A function that prints progress has no result to return this way.

## Return values

A function never ends the program. On failure it prints a message and returns a value that tells what kind of failure it was; the caller decides what to do, usually `|| exit $?`.

The values are 100-119, a range reserved for these libraries. Each is defined once, as a constant in the library that returns it; the README has the table. When a function fails because of another function in the libraries, it passes that value on. There is one exception: `deploy_target` does not pass on the exit value of the target's `setup/install.sh`. It shows the value in a message and returns `E_COMMON_DEPLOY`.

Two functions answer instead of failing: `confirm` returns 1 for "no", and `choose_item` prints 0 for Cancel.

The setup scripts are a context of their own, with their values in `setup/exits.sh`. Values from 100 are passed on unchanged. `E_FILE` is also written as a literal where `exits.sh` is loaded, since it is needed when that file can't be.

## Install

`setup/install.sh` runs as root on the host. It makes these calls, and stops at the first that fails:

1. `require_root` checks that it runs as root.
2. `require_commands` checks for the commands the install uses.
3. `make_dirs` creates `/usr/local/lib/common-bash`, or sets its owner and mode if it exists.
4. `install_files` installs the files of the category from `src/`.

`install_files` looks at each file on its own. With `replace`, a file whose installed copy has the same content, mode and owner is left alone, and any other is installed over. With `preserve`, a file that is already installed is never changed; the function only reports whether it differs. A file is installed as `<name>.new` beside its place and then renamed over it; if either step fails, the `.new` file is removed. The naming and policy arguments are checked before any file is touched, since a misspelled `preserve` would otherwise overwrite a file it was meant to keep. common-bash itself uses only `replace`.

`installation.sh` has more functions, for repositories that need them. `check_packages` names every missing package and never installs one; a package that was removed but left its configuration files counts as missing. `reload_systemd` has systemd read its unit files again.

Two are for repositories with Python programs. `check_python` checks that the interpreter runs and is not too old. `prepare_python_programs` makes the copies that are installed: a program in the clone finds its libraries beside it, but an installed one doesn't, so its copy gets a line that adds the library directory to `sys.path`. The copies are written to a temporary directory of the caller, and `install_files` installs them from there. It compares the copy, not the source, with the installed program, so an unchanged program is still left alone.

Two are for repositories whose installed files depend on the host. `read_config` reads a settings file, and is the only code that knows its format. `fill_template` puts the values into a template, and fails if a placeholder is left, so that a half-filled file is not installed. Both take the name of the caller's array, since bash can't pass an array as a value. Where the settings come from, and what a valid value is, differ in each repository and are left to its installer.

Nothing is removed: a library that is no longer in the manifest stays on the host.

## Deploy

`setup/deploy.sh` runs as the user, from a clone, and installs on one or more targets over ssh.

1. **Staging.** `make_staging` creates a temporary directory, and `stage_files` copies the paths in `STAGE_FILES` into a directory in it, at the same relative paths: `src/` whole, and the setup files the install needs. The staged copy is a small clone, so `setup/install.sh` runs in it as it would in the repository.
2. **Each target.** `deploy_targets` calls `deploy_target` for one target after another. A failure on one is reported, and the next is tried; the failed ones are named at the end.
3. **Cleanup.** The script's EXIT trap calls `remove_staging`. The trap is in the script and not in the library, since only a program decides how it ends.

For each target, `deploy_target`:

1. logs in with `open_connection`, and in the same step removes a staged copy left by an interrupted deploy;
2. copies the staged directory into the user's home with `scp`;
3. runs `setup/install.sh` in it with `sudo`, on a terminal so that `sudo` can ask for its password, then removes the directory and keeps the install's exit value;
4. closes the connection.

If the copy fails, what was copied stays on the target until the next deploy removes it.

`setup/install.sh` is fixed, not an argument: a repository that deploys with this library must have its installer there.

### One login per target

The three steps above use one ssh connection. `open_connection` makes it an OpenSSH control master, with its socket in the temporary directory, and `scp` and the second `ssh` go through that socket.

The first attempt is made with `BatchMode`, so ssh asks nothing. If it fails, a message says that a password may be asked for, and ssh is run again and asks for it itself. The error of the first attempt is not shown: a refused key is expected there, and any other cause, such as an unreachable target, is reported by the second attempt. If the script is interrupted, the connection closes by itself 60 seconds after its last use.

## Why the setup scripts load from the clone

A program loads the libraries from `/usr/local/lib/common-bash`. This repository's own `setup/install.sh` and `setup/deploy.sh` load them from `src/` beside them. This repository is the source of the libraries: on a new host there is no installed copy to load, and an installed copy can be older than the one about to be installed. A deploy therefore needs only a clone on the host it runs on, and on the target the install uses the staged `src/`.

## Decisions

### 2026-12-09: Keep the libraries in a repository of their own, installed once per host

**Context:** The same functions are needed by programs in more than one repository. The alternatives were a copy in each repository, symlinks to one shared file, and a git submodule. A symlink that is not committed is missing from a fresh clone, and one that is committed depends on where the clones are; a submodule adds steps to every clone and update.

**Decision:** Keep the functions in one repository with its own installer. Install them once on each host, into `/usr/local/lib/common-bash/`. Programs load libraries by path, so the directory keeps the file names apart from those of other repositories, and the names need no prefix.

**Consequences:** There is one copy to maintain and one on each host. A repository that uses the libraries requires them and does not install them. Given up: independence of the repositories; a change here reaches every program that loads the libraries, so the behavior of an existing function changes only as a planned migration.

### 2026-12-09: Reserve return values 100-119 for the libraries

**Context:** A caller needs to know which kind of failure a function had, and usually exits with the value it got. Each repository defines its own exit values, and a value from the libraries that is also one of the program's own would have two meanings.

**Decision:** The libraries' functions return values in 100-119, each defined in the library that returns it. The range was chosen as a safe one, to avoid conflicts now and in the future: programs use lower values for their own, and bash uses 126 and above.

**Consequences:** A program can pass a value on unchanged, and it still says what failed. Given up: numbers a program can choose freely, and more than 20 kinds of failure in the libraries.

### 2026-12-11: Check for packages, never install them

**Context:** Some repositories need packages from the distribution (apt) on the host. An installer can install the missing ones, or stop and name them.

**Decision:** An installer checks whether the required packages are installed, and does not install them. `check_packages` names every missing one and returns a failure. Installing them is left to the user who ran the install.

**Consequences:** An install adds only its own files to a host. Given up: installing on a new host in one step; missing packages have to be installed first.

### 2026-12-12: Share the install and deploy functions, with a manifest in each repository

**Context:** Each repository had its own copy of the install and deploy code, nearly the same in all. Some staged files by pattern and installed them from a list, so a file could be staged and not installed. One generic installer, driven by a JSON file in each repository, was the alternative. JSON would make `jq` a requirement on every host, and a sourced program that reads options and exits would break the rule that functions return.

**Decision:** Put the work in functions, in `installation.sh` and `deployment.sh`. Each repository keeps short `setup/install.sh` and `setup/deploy.sh` scripts that call them, and a `setup/manifest.sh`, in bash, that holds the data for both.

**Consequences:** A file is listed once, and is then both deployed and installed. A fix to the shared work is made in one place. Given up: a single installer; every repository still has its own option handling, help text and sequence of calls.

### 2026-12-12: Make replace or preserve a required argument of install_files

**Context:** An installed file may be one that is edited on the host, such as a configuration, which an install must not overwrite. A second function for such files would have repeated nearly all of the first.

**Decision:** `install_files` takes `replace` or `preserve` as an argument, and accepts nothing else. It has no default, since bash can't have one for an argument that is followed by a list of any length.

**Consequences:** Every call says what happens to an existing file, and a misspelled policy stops the install. Given up: a shorter call for the usual case. Callers written for the earlier arguments had to change.

### 2026-12-12: Log in to each target once, and leave the password to ssh

**Context:** A deploy made three ssh connections to each target. A target that did not accept a key asked for the password three times, without saying why. Giving the password to ssh with `sshpass` or `SSH_ASKPASS` would mean holding it in a variable, the environment or a file.

**Decision:** Make one connection for each target and share it. Try a key first; if that fails, say so and let ssh ask. The scripts never handle the password.

**Consequences:** ssh asks for the login password once, and only when the key is refused; `sudo` on the target still asks for its own. Given up: a single attempt for each target; one that can't be reached is tried twice.

### 2026-12-26: Keep everything installed in a flat src/, listed in the manifest

**Context:** The libraries were in the root, beside the documentation. A tree that mirrors the install paths was the alternative.

**Decision:** Put every installed file in `src/`, with no subdirectories, and let `setup/manifest.sh` alone say where each goes.

**Consequences:** A destination is recorded in one place, together with the mode, naming and existing-copy policy that a tree can't express. A deploy copies `src/` whole, so a new category needs no change to the staging list. Given up: seeing a file's destination from its location.

### 2026-12-26: Rename an installed file into place

**Context:** `install` removes the existing file and then writes the new one. A program started by a timer at that moment could find its file, or a library it loads, missing or partly written.

**Decision:** `install_files` installs each file under a temporary name beside its place, `<name>.new`, and renames it over the target. A rename within a directory replaces the file in one step.

**Consequences:** A program finds the old file or the new one. This holds for each file, not for the set: a program started during an install can still load a new library beside an old one. An interrupted install can leave a `.new` file, which the next install of that file replaces. Given up: installing a file with a single command.

### 2026-12-26: Keep the steps for Python programs in installation.sh

**Context:** Repositories with Python programs use the same bash install and deploy as the others, and need two more steps: checking the version of Python, and preparing the installed copy of each program. More than one repository needs them. A library of their own was the alternative.

**Decision:** Put both functions in `installation.sh`. They are installation steps, and they fail in kinds that library already has values for.

**Consequences:** An installer loads the same libraries whatever language its programs are in, and no return values are added. Given up: a library free of any one language; every installer loads the two functions, used or not.

### 2026-12-26: Require root for an install

**Context:** The installers ran as the user, and `install_files` used `sudo` for each write but not for the checks before it. Where the user could not search the destination directory, an existing file looked missing, and `preserve` installed over a file edited on the host. Using `sudo` for the checks as well was the alternative; nearly every step of an install would then be elevated one by one.

**Decision:** An installer requires root from its start. The functions that install don't use `sudo` and don't check for root; the caller does, once, as it does for the commands it needs. `deploy_target` runs the installer with `sudo`. `setup/deploy.sh` still runs as the user, whose ssh keys and configuration it needs.

**Consequences:** The checks and the writes are made by the same user, so a file that exists is seen. An installer that runs as the user has to be converted before it is used with these functions. Files that belong to a user need an installer of their own, run as that user. Given up: elevating only the steps that need it.

### 2026-12-28: Share the functions for host settings and templates

**Superseded in part** by 2026-12-30, Take host settings from a file, not from questions: `write_setting` and `ask_settings` are removed.

**Context:** An installer that asks for a host's settings, keeps them in a file in `/etc` and fills templates from them was written for one repository. A second repository needs the same work. The alternative was a copy of the functions there.

**Decision:** Put `read_config`, `write_setting`, `ask_settings` and `fill_template` in `installation.sh`. The caller passes its arrays by name and its own function for checking a value. One value, `E_COMMON_SETTINGS`, covers every problem that is fixed by correcting the settings file.

**Consequences:** The format of a settings file is the same in every repository that uses them, and is known in one place. Given up: a value that contains a double quote, which the format can't hold, and separate return values for a file that can't be read and one with a bad line.

### 2026-12-30: Take host settings from a file, not from questions

**Context:** `ask_settings` asked for each missing setting during an install, and `write_setting` saved the answers. The values had to be known at that moment and typed one by one, on every new host. The repositories that install from settings now take them from a file the user has filled in, and nothing used the two functions any more.

**Decision:** An installer never asks for settings. When the install itself needs values, the user gives a file with `--config`, which is checked and then installed over the host's settings. Remove `ask_settings` and `write_setting`; keep `read_config` and `fill_template`. The option is handled in each repository's own scripts, as the other options are.

**Consequences:** The settings of a host can be prepared, reviewed and kept outside it, and an install or a deploy runs the same way every time. Given up: a first install without a prepared file, and changing a single setting from a script.
