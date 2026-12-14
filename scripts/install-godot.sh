#!/usr/bin/env bash
set -euo pipefail

version="${GODOT_VERSION:-4.5.1}"
target="${1:-editor}"
tag="$version-stable"
base="https://github.com/godotengine/godot-builds/releases/download/$tag"
prefix="Godot_v$tag"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
curl --fail --location --retry 3 "$base/SHA512-SUMS.txt" -o SHA512-SUMS.txt
download() {
  local asset="$1"
  curl --fail --location --retry 3 "$base/$asset" -o "$asset"
  grep -F "  $asset" SHA512-SUMS.txt | sha512sum -c -
}
download "${prefix}_linux.x86_64.zip"
unzip -q "${prefix}_linux.x86_64.zip"
mkdir -p "$HOME/.local/bin"
install -m 755 "${prefix}_linux.x86_64" "$HOME/.local/bin/godot"
echo "$HOME/.local/bin" >> "$GITHUB_PATH"
"$HOME/.local/bin/godot" --version

if [[ "$target" == editor ]]; then exit 0; fi
download "${prefix}_export_templates.tpz"
dest="$HOME/.local/share/godot/export_templates/$version.stable"
mkdir -p "$dest"
case "$target" in
  web) unzip -j -o "${prefix}_export_templates.tpz" 'templates/web_*' 'templates/version.txt' -d "$dest" ;;
  android) unzip -j -o "${prefix}_export_templates.tpz" 'templates/android_debug.apk' 'templates/android_release.apk' 'templates/version.txt' -d "$dest" ;;
  *) echo "Unsupported template target: $target" >&2; exit 1 ;;
esac
