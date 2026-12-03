#!/usr/bin/env bash
# Fails if any of the named environment variables is empty, reporting every
# missing one at once so a misconfigured environment can be fixed in one pass.
# Map secrets and variables into the step's env under the same names.
set -uo pipefail

missing=0
for name in "$@"; do
  if [ -z "${!name:-}" ]; then
    echo "::error::${name} is not set. Add it to this job's environment under Settings > Environments."
    missing=1
  fi
done

exit "$missing"
