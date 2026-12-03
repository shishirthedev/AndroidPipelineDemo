#!/usr/bin/env bash
# ↑ "Shebang": run this file with bash, wherever bash is installed.
#
# Runs ./gradlew with the given arguments. A brief repository outage can leave
# "not found" entries in the restored Gradle cache, so on a dependency
# resolution failure retry once with --refresh-dependencies. Any other failure
# fails immediately.
#
# Usage (from the workflows):  .github/scripts/gradlew-retry.sh <gradle tasks...>
#   e.g. .github/scripts/gradlew-retry.sh testDevDebugUnitTest assembleDevDebug

# Bash safety options:
#   -u          : using an undefined variable is an error (catches typos)
#   -o pipefail : a pipeline (a | b) fails if ANY command in it fails, so the
#                 `./gradlew | tee` below reports Gradle's failure, not tee's success
# (No -e on purpose: we inspect Gradle's failure ourselves instead of exiting.)
set -uo pipefail

# Where to save a copy of Gradle's output. $RUNNER_TEMP is the CI temp folder;
# `:-/tmp` falls back to /tmp when run locally. `$$` is this process's ID,
# which keeps the file name unique.
log="${RUNNER_TEMP:-/tmp}/gradle-$$.log"

# Run Gradle. "$@" passes along all arguments given to this script, unchanged.
# `2>&1` merges errors into normal output; `tee` shows it live in the CI log
# AND writes it to $log. If Gradle succeeded, we're done.
if ./gradlew "$@" 2>&1 | tee "$log"; then
  exit 0
fi

# Gradle failed. Was it a dependency download problem? Gradle prints
# "Could not find ..." or "Could not resolve ..." in that case.
# `grep -q` = quiet (just an exit code); `-E` = extended regex for (a|b).
if grep -qE "Could not (find|resolve)" "$log"; then
  # `::warning::` shows a yellow annotation on the GitHub run page.
  echo "::warning::Dependency resolution failed; retrying with --refresh-dependencies."
  # Retry once, ignoring cached "not found" results. `exec` replaces this
  # script with Gradle, so Gradle's exit code becomes the script's exit code.
  exec ./gradlew "$@" --refresh-dependencies
fi

# Any other failure (compile error, failing test, lint error): no retry.
exit 1
