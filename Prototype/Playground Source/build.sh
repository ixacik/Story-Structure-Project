#!/bin/sh
set -eu

source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
app="${1:-$source_dir/../Story Structure Playground Demo.app}"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"

swiftc -parse-as-library "$source_dir/Playground.swift" -o "$contents/MacOS/Playground"
cp "$source_dir/Playground.html" "$contents/Resources/"
cp "$source_dir/Info.plist" "$contents/"
codesign --force --sign - "$app"
