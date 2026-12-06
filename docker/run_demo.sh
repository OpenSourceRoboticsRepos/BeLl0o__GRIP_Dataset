#!/usr/bin/env bash
# Headless GRIP dataset demo. Expects the demo dataset mounted at /data (/data/dataset/data/*.h5,
# see docker/fetch_demo_data.sh); writes outputs to /out. Prints "[demo] RESULT: PASS|FAIL".
set -uo pipefail
REPO=/opt/grip; DATA=${DATA:-/data}; OUT=${OUT:-/out}
POSE=${DEMO_POSE_ID:-0}; W=${DEMO_WIDTH:-960}; H=${DEMO_HEIGHT:-540}; export DEMO_FRAMES=${DEMO_FRAMES:-100}
mkdir -p "$OUT"; ok=1
export XDG_RUNTIME_DIR=/tmp/xdg; mkdir -p -m 700 $XDG_RUNTIME_DIR
shopt -s nullglob; H5=("$DATA"/dataset/data/*.h5)
if [ ${#H5[@]} -eq 0 ]; then
  echo "[demo] no .h5 files under $DATA/dataset/data (run docker/fetch_demo_data.sh on the host and mount it)"
  echo "[demo] RESULT: FAIL"; exit 1
fi

# Work dir mirroring the layout the upstream scripts expect (./models, ../dataset from scripts/).
WORK=/tmp/grip; mkdir -p $WORK/scripts
ln -sfn $REPO/models $WORK/models; ln -sfn "$DATA/dataset" $WORK/dataset
cp $REPO/scripts/view_h5.ipynb $WORK/scripts/
python $REPO/docker/patch_visualizer.py $REPO/scripts/finray_h5_visualizer.py $WORK/scripts/finray_h5_visualizer.py || ok=0

echo "[demo] 1/3 nbconvert --execute scripts/view_h5.ipynb"
(cd $WORK/scripts && jupyter nbconvert --to notebook --execute view_h5.ipynb --output-dir "$OUT" --output view_h5.executed.ipynb) || ok=0
python - "$OUT/view_h5.executed.ipynb" <<'PY' || ok=0
import json, sys
nb = json.load(open(sys.argv[1]))
txt = "".join("".join(o.get("text", "")) for c in nb["cells"] for o in c.get("outputs", []))
print("\n".join("    " + l for l in txt.splitlines()))
sys.exit(0 if "[Dataset] trajectories/finray_tf_states" in txt else 1)
PY

echo "[demo] 2/3 dataset checks"
python $REPO/docker/check_dataset.py "${H5[@]}" || ok=0

echo "[demo] 3/3 render trajectory $POSE of each file with scripts/finray_h5_visualizer.py (Xvfb + Mesa llvmpipe, ${W}x${H}, $DEMO_FRAMES frames)"
for h in "${H5[@]}"; do
  name=$(basename "$h" .h5)
  t0=$(date +%s)
  (cd $WORK && xvfb-run -a -s "-screen 0 ${W}x${H}x24" python scripts/finray_h5_visualizer.py \
      --h5_path "dataset/data/$name.h5" --pose_id $POSE --video_folder "$OUT" --fps 0 \
      --width $W --height $H 2>&1 | grep -v -E '^\s*$|it/s\]$' | tail -5) || ok=0
  mp4="$OUT/${name}_${POSE}.mp4"
  python - "$mp4" <<'PY' || ok=0
import sys, imageio.v2 as iio, numpy as np
p = sys.argv[1]; r = iio.get_reader(p); frames = [f for f in r]; r.close()
n = len(frames); sel = sorted({0, min(40, n - 1), n - 1})
for i in sel: iio.imwrite(p.replace(".mp4", f"_frame{i:03d}.png"), frames[i])
nonbg = [float((np.abs(f.astype(int) - f[0, 0].astype(int)).sum(-1) > 30).mean()) for f in frames]
print(f"    {p.split('/')[-1]}: {n} frames {frames[0].shape}, non-background pixels min={min(nonbg):.3f} max={max(nonbg):.3f}")
sys.exit(0 if n > 0 and min(nonbg) > 0.005 else 1)
PY
  echo "    render time $(( $(date +%s) - t0 )) s"
done
chown -R "$(stat -c %u:%g "$OUT")" "$OUT" 2>/dev/null || true   # hand outputs to the owner of the mount
ls -la "$OUT"
if [ $ok = 1 ]; then echo "[demo] RESULT: PASS"; else echo "[demo] RESULT: FAIL"; exit 1; fi
