#!/bin/bash
# Build and run the LottoCore tests on Linux (WSL Ubuntu). The SwiftUI target is left out.
# Usage, from Ubuntu:  scripts/test-core.sh
export PATH="$HOME/.local/bin:$HOME/.local/share/swiftly/bin:$PATH"
cd "$(dirname "$0")/.." || exit 1
LOTTOCORE_ONLY=1 swift test --scratch-path .build/linux 2>&1 | grep -vE '^\[[0-9]+/[0-9]+\]' | tail -40
exit "${PIPESTATUS[0]}"
