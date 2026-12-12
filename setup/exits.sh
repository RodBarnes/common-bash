#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Exit values of the common-bash setup helpers (install.sh and deploy.sh),
# which run from setup/ in the repository (or in the copy that deploy.sh
# brings to a target) and are not installed.  A function
# returns the value; its caller exits with it.
#
# The helpers also exit with the values of this repository's libraries they
# load (from 100); see those libraries' headers.

E_ARGUMENT=10   # A bad option or argument, or no target; check the syntax (-h)
E_FILE=11       # A file can't be loaded from the repository; written as a
                # literal in each loader, since it is needed before this
                # file is loaded
