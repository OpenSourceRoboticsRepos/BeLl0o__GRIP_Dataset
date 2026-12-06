# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Companion repository of the IROS 2025 dataset paper "GRIP: A General Robotic Incremental Potential
Contact Simulation Dataset for Unified Deformable-Rigid Coupled Grasping". It contains **no
simulator and no learning code**: the IPC-based data-generation pipeline is listed as "not yet
released" in the README. What is here:

- `scripts/finray_h5_visualizer.py` - renders one grasp trajectory of a Fin-Ray `.h5` file with the
  Open3D legacy visualizer (needs an X/GLFW window) and records it to MP4 (imageio-ffmpeg). Hand +
  mounts come from the URDF via yourdfpy; the deformable fingers / soft object tet meshes are
  surfaced with pyvista and coloured by contact force magnitude (viridis, unnormalised).
- `scripts/view_h5.ipynb` - prints the HDF5 group/dataset tree of the demo bottle file
  (path `../dataset/data/...`, i.e. run from `scripts/`).
- `models/franka_description/` - Panda hand + Fin-Ray finger URDFs and meshes used by the viewer.
- `output/` - one sample MP4 produced by the viewer; `img/teaser.png`.

Data lives on a public UCLA Box share: demo `dataset.zip` (483 MiB, 2 objects) and the full
`finray_soft_837` (294 GB) / `finray_rigid_710` (174 GB) split tar.gz archives.

## H5 layout (as observed in the demo files; README differs in places)

`object_config/`: `object_type` (b"rigid"/b"soft", not a category), `object_density` (bytes),
`object_youngs`, `object_poisson`, `object_fric`, `ground_fric`.
`trajectories/` (20 trajectories x 100 frames; frames 0-40 close the gripper, 40-99 hold under
varying gravity): `finray_joint_states (20,100,3)`, `finray_tf_states (20,100,4,4)` (static hand
pose), `hand_translation/rotation`, `{left,right}finger_points (20,100,2076,3)`,
`{left,right}finger_cells (20,6231,4)` (per trajectory), `{left,right,object}_f_{collisions,frictions}`.
Rigid: `object_vertices/object_faces` (surface triangles), `object_states (20,100,4,4)`.
Soft: `object_points (20,100,V,3)`, `object_cells (F,4)` (shared), `object_states` == `object_points`.

## Run

```bash
pip install -r requirements.txt        # python 3.10
python scripts/finray_h5_visualizer.py --h5_path dataset/data/<file>.h5 --pose_id 0 --video_folder output
```
Run from the repo root (relative `./models/...` URDF path). Upstream bug: soft files fail with
`KeyError: "rajectories/object_points"`.

## Docker (replication)

- `Dockerfile` (python:3.10-slim-bookworm, pinned subset of requirements.txt, Xvfb + Mesa llvmpipe;
  CPU only). Default command `docker/run_demo.sh`.
- `docker/fetch_demo_data.sh <dir>` - downloads + verifies + extracts the public demo dataset.
- `docker/run_demo.sh` - executes the notebook with nbconvert, runs `docker/check_dataset.py`
  (schema, 40+60 frame protocol, grasp held, inversion-free tets, rigid vs deformable motion), and
  renders trajectory 0 of every file with a patched copy of the viewer (`docker/patch_visualizer.py`)
  to MP4 + PNG frames; prints `[demo] RESULT: PASS|FAIL`.

```bash
docker/fetch_demo_data.sh /path/grip_data
docker build --progress=plain -t osrr/bell0o__grip_dataset:demo .
docker run --rm --name osrr_grip -v /path/grip_data:/data:ro -v $PWD/demo_out:/out osrr/bell0o__grip_dataset:demo
```
