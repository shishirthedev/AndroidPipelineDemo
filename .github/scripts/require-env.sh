#!/usr/bin/env bash
# ↑ "Shebang": run this file with bash.
#
# Fails if any of the named environment variables is empty, reporting every
# missing one at once so a misconfigured environment can be fixed in one pass.
# Map secrets and variables into the step's env under the same names.
#
# Usage (from the workflows):  .github/scripts/require-env.sh NAME1 NAME2 ...
#   The step's `env:` maps each secret to an environment variable of the same
#   name; a secret that isn't set arrives as an empty string.

# -u : undefined variables are errors; -o pipefail : failed pipelines fail.
set -uo pipefail

# 0 = nothing missing so far; becomes 1 when we find a missing variable.
missing=0
# Loop over every argument ("$@" = all names passed to the script).
for name in "$@"; do
  # "${!name}" is bash "indirect expansion": the value of the variable whose
  # NAME is stored in $name (e.g. name=FIREBASE_APP_ID -> value of
  # $FIREBASE_APP_ID). `:-` gives "" if it's undefined, so -u doesn't abort.
  # `-z` is true when the string is empty.
  if [ -z "${!name:-}" ]; then
    # `::error::` shows a red annotation on the GitHub run page. Only the NAME
    # is printed, never a value.
    echo "::error::${name} is not set. Add it to this job's environment under Settings > Environments."
    missing=1
  fi
done

# Exit code 0 = all set (step passes), 1 = something missing (step fails).
exit "$missing"
