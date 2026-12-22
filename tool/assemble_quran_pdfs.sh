#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QDIR="$ROOT/assets/quran"
mkdir -p "$QDIR"
# The four GitHub-uploaded parts form the bundled default Qur’an PDF.
PARTS=(
  "$QDIR/mentor_quran2.part00"
  "$QDIR/mentor_quran2.part01"
  "$QDIR/mentor_quran2.part02"
  "$QDIR/mentor_quran2.part03"
)
for part in "${PARTS[@]}"; do
  if [[ ! -s "$part" ]]; then
    echo "Missing Qur’an PDF part: $(basename "$part")" >&2
    exit 1
  fi
done
TMP="$QDIR/quran_1.pdf.tmp"
cat "${PARTS[@]}" > "$TMP"
# Validate the reconstructed file before replacing the bundled asset.
if ! head -c 5 "$TMP" | grep -q '%PDF-'; then
  echo "Reconstructed Qur’an file is not a valid PDF." >&2
  rm -f "$TMP"
  exit 1
fi
mv "$TMP" "$QDIR/quran_1.pdf"
echo "Bundled default Qur’an PDF assembled successfully."
ls -lh "$QDIR/quran_1.pdf"
