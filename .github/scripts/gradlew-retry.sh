#!/usr/bin/env bash
# Runs ./gradlew with the given arguments. A brief repository outage can leave
# "not found" entries in the restored Gradle cache, so on a dependency
# resolution failure retry once with --refresh-dependencies. Any other failure
# fails immediately.
set -uo pipefail

log="${RUNNER_TEMP:-/tmp}/gradle-$$.log"

if ./gradlew "$@" 2>&1 | tee "$log"; then
  exit 0
fi

if grep -qE "Could not (find|resolve)" "$log"; then
  echo "::warning::Dependency resolution failed; retrying with --refresh-dependencies."
  exec ./gradlew "$@" --refresh-dependencies
fi

exit 1
