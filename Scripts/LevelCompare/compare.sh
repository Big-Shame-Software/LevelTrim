#!/usr/bin/env bash
# Usage: compare.sh <source audio> <reference output> [work dir]
#
# Builds LevelRunner (release), compiles compare.swift, runs LevelRunner on the
# source audio into <work dir>/out, then compares source, reference and the new
# output. Results are printed and saved to <work dir>/results.txt.
# The source and reference files are only read, never written.
set -euo pipefail

usage() {
    echo "usage: compare.sh <source audio> <reference output> [work dir]" >&2
}

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    usage
    exit 2
fi

SRC="$1"
REF="$2"

if [ ! -f "$SRC" ]; then
    echo "source audio not found: $SRC" >&2
    exit 1
fi
if [ ! -f "$REF" ]; then
    echo "reference output not found: $REF" >&2
    exit 1
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
RUNNER_DIR="$HERE/LevelRunner"

if [ "$#" -eq 3 ]; then
    WORK="$3"
    mkdir -p "$WORK"
else
    WORK="$(mktemp -d)"
fi

# 1. Build LevelRunner in release and locate its binary.
swift build -c release --package-path "$RUNNER_DIR"
RUNNER_BIN="$(swift build -c release --package-path "$RUNNER_DIR" --show-bin-path)/LevelRunner"

# 2. Compile the comparison tool.
swiftc -O "$HERE/compare.swift" -o "$WORK/compare"

# 3. Clear the previous output (only <work dir>/out) and run LevelRunner on the source.
if [ -e "$WORK/out" ]; then
    rm -rf "$WORK/out"
fi
mkdir -p "$WORK/out"

RUN_LOG="$("$RUNNER_BIN" "$SRC" "$WORK/out")"
echo "$RUN_LOG"
OUTFILE="$(printf '%s\n' "$RUN_LOG" | sed -n 's/^output: \(.*\) seconds: .*/\1/p')"
if [ -z "$OUTFILE" ] || [ ! -f "$OUTFILE" ]; then
    echo "LevelRunner did not report an output file" >&2
    exit 1
fi

# 4. Compare source, reference and the new output; save results.
"$WORK/compare" "$SRC" "$REF" "$OUTFILE" | tee "$WORK/results.txt"

echo "work dir: $WORK"
