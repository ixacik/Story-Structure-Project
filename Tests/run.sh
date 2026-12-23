#!/bin/sh
# Compile each check separately so it can have its own Swift entry point.
set -eu
cd "$(dirname "$0")/.."
temp=$(mktemp -d "${TMPDIR:-/tmp}/story-checks.XXXXXX")
trap 'rm -rf "$temp"' EXIT
export SDKROOT="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"

check() {
    name=$1
    shift
    swiftc -parse-as-library Native/Generation.swift Native/Outline.swift \
        "$@" "Tests/$name.swift" -o "$temp/$name"
    "$temp/$name"
}

check VerifyOutline
for name in VerifyThreeOutlineCompare VerifyFah; do
    check "$name" Native/SourceEditor.swift Native/FactIdentity.swift Native/Workspace.swift
done

# The placement check supplies a stand-in for WorkspaceSurface. Only the
# layout types are needed, so avoid linking the app's second @main entry.
{
    echo 'import SwiftUI'
    sed -n '/^struct BeatPlacement: /,$p' Native/DraftComponents.swift
} > "$temp/Placement.swift"
check VerifyBeatPlacement "$temp/Placement.swift"
