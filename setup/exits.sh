#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Exit values of the common-bash setup helpers (install.sh and deploy.sh),
# which run from setup/ in the repository (or in the copy that deploy.sh
# brings to a target) and are not installed.  A function
# returns the value; its caller exits with it.
#
# The helpers also exit with the values of the libraries they load:
# 100 and 101 from privilege.sh, 109 and 110 from installation.sh (install.sh),
# 111 and 112 from deployment.sh (deploy.sh).

E_ARGUMENT=10   # A bad option or argument, or no target; check the syntax (-h)
E_FILE=11       # A file can't be loaded from the repository; written as a
                # literal in each loader, since it is needed before this
                # file is loaded
