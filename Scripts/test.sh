#!/usr/bin/env bash

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEMP_BASE="${TMPDIR:-/private/tmp}"
TEST_ROOT="$(mktemp -d "$TEMP_BASE/avocado-focus-test.XXXXXX")"
MODULE_CACHE="$TEMP_BASE/avocado-focus-module-cache"

cleanup() {
    if [[ -n "${TEST_ROOT:-}" && "$TEST_ROOT" == "$TEMP_BASE"/avocado-focus-test.* ]]; then
        rm -rf "$TEST_ROOT"
    fi
}
trap cleanup EXIT

mkdir -p "$MODULE_CACHE"
export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFT_MODULECACHE_PATH="$MODULE_CACHE"

swiftc -swift-version 5 \
    -parse-as-library \
    -D TEST_HARNESS \
    "$REPO_ROOT/Sources/AvocadoPomodoro.swift" \
    "$REPO_ROOT/Tests/logic_test.swift" \
    -o "$TEST_ROOT/logic_test" \
    -framework SwiftUI \
    -framework AppKit \
    -framework UserNotifications

"$TEST_ROOT/logic_test"
