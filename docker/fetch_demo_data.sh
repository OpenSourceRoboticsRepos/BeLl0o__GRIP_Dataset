#!/usr/bin/env bash
# Download and extract the GRIP demo dataset (dataset.zip, 506,368,456 bytes, ~1.5 GB extracted)
# from the public UCLA Box share linked in the README (no account needed).
# Usage: docker/fetch_demo_data.sh <target_dir>   -> <target_dir>/dataset/{data,mesh}
set -euo pipefail
DEST=${1:?usage: $0 <target_dir>}
mkdir -p "$DEST"
SHARE=t6b0744fy3bnjkrf30tv3p1yom0fde3m
FILE_ID=f_1915841680309   # typedID of dataset.zip on that share page
URL="https://ucla.app.box.com/index.php?rm=box_download_shared_file&shared_name=${SHARE}&file_id=${FILE_ID}"
SHA=91c293363ea825145646c81fc244d485e6638f13f75ddff2ab06b7e8c52b3176
curl -fL -A "Mozilla/5.0" -o "$DEST/dataset.zip" "$URL"
echo "${SHA}  $DEST/dataset.zip" | sha256sum -c -
unzip -q -o "$DEST/dataset.zip" -d "$DEST" -x '__MACOSX/*' '*.DS_Store'
rm -f "$DEST/dataset.zip"
ls -la "$DEST/dataset/data" "$DEST/dataset/mesh"
