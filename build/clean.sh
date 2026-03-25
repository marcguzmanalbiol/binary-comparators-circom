#!/bin/bash
set -e

BUILD_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "=========================================="
echo " CLEAN EVERYTHING (except build.sh & input.json)"
echo " Build dir: $BUILD_DIR"
echo "=========================================="
echo

cd "$BUILD_DIR"

for f in *; do
  # skip these files
  if [[ "$f" == "build.sh" ]] || [[ "$f" == "input.json" ]] || [[ "$f" == "clean.sh" ]]; then
    echo "Keeping: $f"
    continue
  fi

  echo "Deleting: $f"
  rm -rf "$f"
done

echo
echo "DONE. build/ now contains only:"
ls -la
echo "=========================================="
