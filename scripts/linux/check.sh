#!/usr/bin/env bash
#
# Runs what Linux can: SwiftLint and SwiftFormat over the repo, then `swift build` and `swift test`
# in ios/Modules for each target that builds on Linux, one target at a time so Apple-only targets
# are never compiled. Hive workers get the tools from .hive/environment.yml.
#
# Usage: bash scripts/linux/check.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1

# Targets that build and test on Linux, as "<target>:<test target>". The Apple-only ones below are
# also left out of ios/Modules/Package.swift on Linux (`swift test` builds every test target).
linux_targets=(
  "Persistence:PersistenceTests"
)
# Targets that need Apple frameworks, as "<target>:<reason>".
apple_only=(
  "AppFeature:imports SwiftUI"
  "Connectivity:imports Network (NWPathMonitor)"
)

failed=()
ran=()
check() {
  local name="$1"
  shift
  echo "→ $name"
  if "$@"; then
    ran+=("$name")
  else
    failed+=("$name")
  fi
}

swiftlint=swiftlint
if command -v swiftlint-static >/dev/null 2>&1; then
  swiftlint="swiftlint-static"
fi

check "SwiftLint" "$swiftlint" lint --strict --quiet
check "SwiftFormat" swiftformat --lint .

for entry in "${linux_targets[@]}"; do
  target="${entry%%:*}"
  tests="${entry#*:}"
  check "swift build --target $target" swift build --package-path ios/Modules --target "$target"
  check "swift test --filter $tests" swift test --package-path ios/Modules --filter "$tests"
done

echo
echo "Ran: ${ran[*]+"${ran[*]}"}"
for entry in "${apple_only[@]}"; do
  echo "Skipped (Apple-only): ${entry%%:*}, ${entry#*:}"
done
if [[ ${#failed[@]} -gt 0 ]]; then
  echo "✗ Failed: ${failed[*]}"
  exit 1
fi
echo "✓ Linux checks passed"
