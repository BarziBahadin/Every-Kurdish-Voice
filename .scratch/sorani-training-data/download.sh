#!/bin/bash
# Download the Sorani training data into local/ (git-ignored) and verify it.
# Run only after the owner approves the file list in README.md:
#   bash download.sh --approved
# Common Voice can't be scripted: Mozilla Data Collective needs the owner's own
# account and acceptance of its terms. Put the archive in local/ first (see README).
set -euo pipefail
cd "$(dirname "$0")"
[ "${1:-}" = "--approved" ] || { echo "Not approved. Read README.md, then run: bash download.sh --approved"; exit 1; }
mkdir -p local/fleurs local/cv

# FLEURS ckb_iq, pinned revision, CC BY 4.0. Train only: dev is in our eval set, test stays unseen.
REV=70bb2e84b976b7e960aa89f1c648e09c59f894dd
BASE=https://huggingface.co/datasets/google/fleurs/resolve/$REV/data/ckb_iq
curl -fL -C - -o local/fleurs/train.tar.gz "$BASE/audio/train.tar.gz"
curl -fL -o local/fleurs/train.tsv "$BASE/train.tsv"
echo "60a8dc4e6988684cf7e34b9b8fc4f708601fea8ca031308d91699b47f9950a03  local/fleurs/train.tar.gz" | shasum -a 256 -c -
[ "$(stat -f%z local/fleurs/train.tsv)" = 2526910 ] || { echo "train.tsv size mismatch"; exit 1; }

# Common Voice ckb v28.0 (CC0-1.0 plus Mozilla Data Collective terms), downloaded by the owner.
CV=local/cv/cv-corpus-28.0-2026-12-04-ckb.tar.gz
[ -f "$CV" ] || { echo "Missing $CV: download it from mozilladatacollective.com (see README)"; exit 1; }
echo "4a195c421b9b014aa57b34c24dd10ac011f6e1d813f8962c62fd96609a23e5d0  $CV" | shasum -a 256 -c -

tar -xzf local/fleurs/train.tar.gz -C local/fleurs
tar -xzf "$CV" -C local/cv
CORPUS=$(dirname "$(find local/cv -name validated.tsv | head -1)")
python3 -I make_cv_splits.py "$CORPUS" local/splits
python3 -I check_splits.py --speaker client_id --text sentence \
  train=local/splits/train.tsv dev=local/splits/dev.tsv test=local/splits/test.tsv
