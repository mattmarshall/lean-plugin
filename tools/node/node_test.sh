#!/usr/bin/env bash
# Run `node --test` on TypeScript test files with the hermetic Node toolchain.
# usage: node_test.sh <node binary> <test file>...
set -euo pipefail
node="$1"
shift
exec "$node" --test "$@"
