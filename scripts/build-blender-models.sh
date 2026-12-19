#!/usr/bin/env bash
set -euo pipefail
# Ubuntu 24.04 runner; record the exact package version used in each build.
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends blender python3-numpy
blender --version | head -n 1
mkdir -p art/generated
blender --version > art/generated/blender-version.txt
blender --background --factory-startup --python-exit-code 1 --python art/scripts/build_models.py
