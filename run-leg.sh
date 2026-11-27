#!/usr/bin/env bash
# Usage: run-leg.sh <off|on> <expected-file> <results-dir>
# Builds Repro.cs with runtime async off or on and requires the nullable warnings to equal the expected file exactly.
set -u
# The expected files hold English compiler messages, so a localized MSBuild/csc would fail every leg.
export DOTNET_CLI_UI_LANGUAGE=en
mode=$1; expected=$2; out=$3
cd "$(dirname "$0")"; mkdir -p "$out"
dotnet build -c Release --no-restore -p:RuntimeAsync="$mode" --no-incremental -nologo -clp:NoSummary > "$out/build-$mode.log" 2>&1
rc=$?
if [ $rc -ne 0 ] || ! grep -q "Build succeeded" "$out/build-$mode.log"; then
  echo "FAIL: build did not succeed (exit $rc), so the leg proves nothing"; tail -20 "$out/build-$mode.log"; exit 2
fi
grep -oE 'Repro\.cs\([0-9]+,[0-9]+\): warning CS[0-9]+: [^[]*' "$out/build-$mode.log" | sed 's/ *$//' | sort -u > "$out/observed-$mode.txt"
echo "--- observed (runtime-async=$mode)"; cat "$out/observed-$mode.txt"
if diff -u "$expected" "$out/observed-$mode.txt"; then echo "LEG-MATCH: $mode matches $expected"; exit 0; fi
echo "LEG-MISMATCH: $mode differs from $expected"; exit 1
