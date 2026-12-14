#!/usr/bin/env bash
# Prepares the eval HOME so Bazel can run inside the eval's OS sandbox. The
# working folder stays empty. Runs only with `claude plugin eval --scaffold`,
# as you and outside the sandbox, with HOME set to the eval HOME.
set -euo pipefail

# The Bazel version the lean-project template pins.
BAZEL_VERSION="$(cat "$(dirname "${BASH_SOURCE[0]}")/../../skills/lean-project/assets/bazel/bazelversion")"

# Download Bazel now. Inside the macOS sandbox bazelisk cannot verify TLS
# certificates (the system trust service is out of reach).
USE_BAZEL_VERSION="$BAZEL_VERSION" bazel --version

# Every bazel call in the run uses that download, never a lookup of "latest".
printf 'USE_BAZEL_VERSION=%s\n' "$BAZEL_VERSION" > "$HOME/.bazeliskrc"

# The sandbox lets no process bind a localhost port, which the Bazel server
# needs for its gRPC channel, and refuses IPv6 sockets, which Java opens by
# default. Batch mode runs Bazel without a server.
cat > "$HOME/.bazelrc" <<'RC'
startup --batch
startup --host_jvm_args=-Djava.net.preferIPv4Stack=true
RC
