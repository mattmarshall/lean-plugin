#!/usr/bin/env bash
# Run a TypeScript program with the hermetic Node toolchain (type stripping).
# usage: node_run.sh <node binary> <script> [args]...
set -euo pipefail
node="$1"
shift
exec "$node" "$@"
