#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Exit values of the common-bash installer helpers (common-install.sh and
# common-deploy.sh), which run from the repository (or the copy that
# common-deploy.sh brings to a target) and are not installed.  A function
# returns the value; its caller exits with it.
#
# 100 and 101 come from common-privilege.sh, which both helpers load.

E_ARGUMENT=10   # A bad option or argument, or no target; check the syntax (-h)
E_FILE=11       # A file can't be found, loaded or staged in the repository;
                # written as a literal in each loader, since it is needed
                # before this file is loaded
E_COMMAND=12    # install, ssh or scp failed, or the deployment failed on
                # one or more targets
