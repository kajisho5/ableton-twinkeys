#!/usr/bin/env bash
# Leaves out the release notes of versions that are not published yet, so the download button and
# the notes match the newest GitHub release. Run in CI only: it deletes files from the checkout.
# Usage: published-notes.sh <newest published version, for example 2.4.0; empty keeps every note>
set -euo pipefail
latest="${1#v}"
cd "$(dirname "$0")/../.."
if [ -z "$latest" ]; then echo "No published release found; keeping every note"; exit 0; fi
echo "Latest published release: $latest"
for f in release-notes/*/*.md; do
  v="$(basename "$f" .md)"
  if [ "$v" != "$latest" ] && [ "$(printf '%s\n%s\n' "$latest" "$v" | sort -V | tail -n 1)" = "$v" ]; then
    echo "Not published yet, left out: $f"; rm "$f"
  fi
done
