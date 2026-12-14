#!/bin/bash
set -eu
cd "$(dirname "$0")"
if [[ $(uname -s) != Darwin ]]; then
    echo "Build Amp97.app on macOS."
    exit 1
fi
bash Amp97.command --build-mac
