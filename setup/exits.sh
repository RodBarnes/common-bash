#!/usr/bin/env bash
# The values are set for the programs that load this file.
# shellcheck disable=SC2034

# Exit values of the common-bash setup helpers.

E_ARGUMENT=10   # A bad option or argument, or no target; check the syntax (-h)
E_FILE=11       # A file can't be loaded from the repository; written as a
                # literal in each loader, since it is needed before this
                # file is loaded
