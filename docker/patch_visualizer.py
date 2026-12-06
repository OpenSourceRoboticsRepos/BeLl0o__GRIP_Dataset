"""Write a patched copy of scripts/finray_h5_visualizer.py (upstream file is left untouched).

Fixes:
  * soft-object branch reads h5_file["rajectories/object_points"] (typo -> KeyError for every
    *_soft.h5 file); corrected to "trajectories/object_points".
  * the last rendered frame index is hard-coded to 100 in __main__; make it configurable through
    the DEMO_FRAMES environment variable (default: all frames) so a quick run is possible.
Usage: python patch_visualizer.py <src> <dst>
"""
import sys

src, dst = sys.argv[1], sys.argv[2]
code = open(src).read()
fixes = [
    ('h5_file["rajectories/object_points"]', 'h5_file["trajectories/object_points"]'),
    ("    end_index = 100\n", "    end_index = int(os.environ.get('DEMO_FRAMES', '100'))\n"),
]
for old, new in fixes:
    assert code.count(old) == 1, f"patch target not found exactly once: {old!r}"
    code = code.replace(old, new)
open(dst, "w").write(code)
print(f"[patch] wrote {dst} ({len(fixes)} fixes)")
