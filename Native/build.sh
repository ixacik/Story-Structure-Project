#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
app="${1:-$source_dir/../Story Structure Playground.app}"
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
parent=$(dirname -- "$app")
mkdir -p "$parent"
stage=$(mktemp -d "$parent/.playground-build.XXXXXX")
trap 'rm -rf "$stage"' EXIT

# Sign before giving the bundle an .app suffix so Finder cannot add metadata mid-build.
bundle="$stage/Payload"
contents="$bundle/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"

swiftc -sdk "$sdk" -target arm64-apple-macos26.0 -O -parse-as-library \
    "$source_dir/Generation.swift" "$source_dir/Outline.swift" \
    "$source_dir/Workspace.swift" "$source_dir/SourceEditor.swift" \
    "$source_dir/GenerationSkeleton.swift" "$source_dir/DraftComponents.swift" \
    "$source_dir/FactIdentity.swift" "$source_dir/Playground.swift" \
    -o "$contents/MacOS/Playground"

cp -X "$source_dir/Info.plist" "$contents/"
cp -X "$source_dir/AppIcon.icns" "$source_dir/Grain.png" "$source_dir/Fah.png" "$contents/Resources/"
attempt=1
while :; do
    xattr -cr "$bundle"
    if codesign --force --sign - "$bundle"; then break; fi
    if [ "$attempt" -eq 4 ]; then exit 1; fi
    attempt=$((attempt + 1))
    sleep 1
done
codesign --verify --deep --strict "$bundle"

if [ -e "$app" ]; then
    mv "$app" "$stage/Previous.app"
fi
if ! mv "$bundle" "$app"; then
    if [ -e "$stage/Previous.app" ]; then mv "$stage/Previous.app" "$app"; fi
    exit 1
fi
