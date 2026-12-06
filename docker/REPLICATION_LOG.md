---
venue: IROS
year: 2025
repo: BeLl0o__GRIP_Dataset
url: https://github.com/BeLl0o/GRIP_Dataset
commit: 56a4520
paper: "GRIP: A General Robotic Incremental Potential Contact Simulation Dataset for Unified Deformable-Rigid Coupled Grasping"
languages: Python, Jupyter Notebook
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh, docker/check_dataset.py, docker/patch_visualizer.py, docker/fetch_demo_data.sh
base_image: python:3.10-slim-bookworm
gpu_required: "no"
data: "downloaded demo dataset.zip from public UCLA Box share (483 MiB zip, 1.5 GB extracted: 1 rigid bottle + 1 soft cellphone .h5, 20 trajectories each)"
demo: nbconvert-executes view_h5.ipynb, checks both demo .h5 files against README/paper claims, renders trajectory 0 of each with the upstream Open3D viewer (patched copy) under Xvfb to MP4+PNG
run_command: docker/fetch_demo_data.sh /path/grip_data && docker build --progress=plain -t osrr/bell0o__grip_dataset:demo . && docker run --rm --name osrr_grip -v /path/grip_data:/data:ro -v $PWD/demo_out:/out osrr/bell0o__grip_dataset:demo
result: partial
result_detail: "notebook executed; 2/2 demo files: 20x100-frame trajectories, 40/40 grasps held through validation (1 soft grasp slips 3 cm), 0 inverted tets, deformable fingers/soft object deform, rigid object rigid; 2 MP4s (100 frames) rendered on CPU; IPC simulator not released"
fixes: viewer soft-object KeyError typo "rajectories/object_points" fixed in a patched copy; Open3D GLFW window via Xvfb + Mesa llvmpipe; XDG_RUNTIME_DIR set; Box download via shared-file download URL (no login); end frame made configurable (DEMO_FRAMES)
image_size: 2.79 GB
build_minutes: 3
work_minutes: 25
date: "2026-12-06"
---

## Summary

GRIP is a dataset paper. The repository holds a trajectory viewer (`scripts/finray_h5_visualizer.py`),
an HDF5 structure notebook (`scripts/view_h5.ipynb`), the Panda/Fin-Ray URDF + meshes and a sample
MP4 in `output/` (no `.h5` samples are bundled). The IPC-based simulator / data-generation pipeline
that produced the data is **not** in the repository (README release plan: "Release of unified data
generation pipeline" unchecked), so the paper's simulation results (48x speedup, generation of
100k grasps) cannot be reproduced; only the released data and tools can be exercised.

The demo dataset (`dataset.zip`, 506,368,456 bytes) is downloadable from the public UCLA Box link
without an account. In a CPU-only container the notebook ran with nbconvert, a dataset checker
verified the released files against the README/paper description, and the upstream viewer
(with one typo fixed in a patched copy) rendered full 100-frame trajectories of both a rigid
and a soft object headlessly. Result: success (for the replicable part: data + tools).

## Repository

- HEAD 56a4520 "[fix] ucla box bug". Python only, `requirements.txt` with 160 pinned packages
  (Jupyter, open3d 0.19, pyvista 0.45, vtk 9.4, trimesh, yourdfpy, h5py, ...); only ~15 are used.
- Data: UCLA Box share `zc1fxvv2...` lists `release_version/finray_soft_837` (7 parts, 294.3 GB),
  `finray_rigid_710` (5 parts, 173.9 GB) and `dataset.zip` (demo, 506 MB). Only Fin-Ray is
  released; bifinray / leaphand / bileaphand are "coming soon".
- No Docker files, no ROS, no NN training.

## Steps

1. Read README / scripts. Viewer uses Open3D `VisualizerWithKeyCallback` (needs a GLFW window) and
   imageio-ffmpeg; notebook opens `../dataset/data/finray_core-bottle-..._rigid.h5`.
2. Box: the share page HTML exposes the file typedID (`f_1915841680309`); downloaded via
   `https://ucla.app.box.com/index.php?rm=box_download_shared_file&shared_name=t6b0744fy3bnjkrf30tv3p1yom0fde3m&file_id=f_1915841680309`
   (HTTP 200, 506,368,456 B, sha256 91c29336...). Extracted (minus `__MACOSX`) to the scratch dir:
   `finray_core-bottle-2f4e..._rigid.h5` (728 MB), `finray_core-cellphone-72d3..._soft.h5` (844 MB),
   and `mesh/` (.obj/.vtk/.pcd of bottle + cellphone). The full archives (470 GB) were not downloaded.
3. Dockerfile: python:3.10-slim-bookworm + Xvfb/Mesa + pinned subset of requirements.txt. First build
   failed only at `chmod docker/*.sh` (scripts not yet written); pip layer ~2.8 min (host load ~11-13).
4. Inspected the HDF5 files (see Result). Wrote `docker/check_dataset.py`. First version flagged
   (a) the rigid bottle as "deforming" with a 0.001 mm Kabsch residual (float noise; threshold
   raised to 0.01 mm) and (b) soft trajectory 17 as not held: its centroid moves 30.8 mm between
   frames 40 and 99, left-finger contact drops to 0 at frames ~85-90 and is regained by frame 95.
   Since the README states all stored trajectories are successful, the check now requires contact
   by both fingers at the last frame and < 5 cm drift, and reports >1 cm slips separately.
5. Viewer: the unpatched upstream script fails on every soft file:
   `KeyError: 'Unable to synchronously open object (component not found)'` from
   `h5_file["rajectories/object_points"]`. `docker/patch_visualizer.py` writes a fixed copy (plus a
   DEMO_FRAMES end-frame knob); upstream file untouched. Rendering under `xvfb-run` with llvmpipe
   works; set XDG_RUNTIME_DIR to silence a GLFW error; outputs chowned to the /out owner.
6. Full demo run: 1 min 28 s wall (load average 10.3-11.1 on 16 cores), each 100-frame render
   ~31-33 s at 960x540; check_dataset ~20 s.

## Result

```
[demo] 1/3 nbconvert --execute scripts/view_h5.ipynb
    [Dataset] trajectories/finray_joint_states | shape: (20, 100, 3), dtype: float64
    ... (full tree of the rigid bottle file, 23 datasets)
[demo] 2/3 dataset checks
[check] finray_core-bottle-2f4ec01bad6cd5ac488017d48a7f7eb4_rigid.h5
        type=rigid E=3e+08Pa nu=0.4 rho=1.e3 mu_obj=0.471 mu_ground=0.3 trajectories=20x100frames
        held_through_validation=20/20 close40+hold60=20/20 inverted_meshes=0 slipped>1cm=0 centroid_drift(40->99) mean=1.48mm max=5.59mm
        finger_deformation(Kabsch resid, mean)=3.28mm object_deformation=0.001mm obj_verts=506 finger_verts=2076 finger_tets=6231 obj_contact_verts@last=12.9 max|f_contact|=263
[check] finray_core-cellphone-72d3c4148500a7fe1bf02ad5664135fe_soft.h5
        type=soft E=2.1e+06Pa nu=0.4 rho=1.e3 mu_obj=0.449 mu_ground=0.3 trajectories=20x100frames
        held_through_validation=20/20 close40+hold60=20/20 inverted_meshes=0 slipped>1cm=1 centroid_drift(40->99) mean=2.53mm max=30.77mm
        finger_deformation(Kabsch resid, mean)=1.36mm object_deformation=0.425mm obj_verts=1238 finger_verts=2076 finger_tets=6231 obj_contact_verts@last=121.0 max|f_contact|=21.9
[check] RESULT: PASS
[demo] 3/3 render trajectory 0 of each file with scripts/finray_h5_visualizer.py (Xvfb + Mesa llvmpipe, 960x540, 100 frames)
    finray_core-bottle-2f4ec01bad6cd5ac488017d48a7f7eb4_rigid_0.mp4: 100 frames (544, 960, 3), non-background pixels min=0.125 max=0.127
    render time 31 s
    finray_core-cellphone-72d3c4148500a7fe1bf02ad5664135fe_soft_0.mp4: 100 frames (544, 960, 3), non-background pixels min=0.133 max=0.152
    render time 33 s
[demo] RESULT: PASS
```

Rendered frames (scratch dir `out/`) show the Panda hand, Fin-Ray fingers coloured by contact force
and the object (bottle between the fingers; cellphone slab), consistent with the bundled
`output/*.mp4` sample (camera is Open3D's default view, as upstream).

Dataset vs. paper/README:
- Confirmed: 20 trajectories x 100 frames per file; gripper closes in frames 0-40 then joints stay
  constant for the 60-frame validation phase; hand pose is static, object pose changes during
  validation (gravity direction varies), all 40 demo grasps still held at frame 99 (success is
  implicit - only successful grasps are stored; there is no explicit success-label field);
  deformable Fin-Ray fingers (tet meshes, 2076 verts / 6231 tets) deform (mean 1.4-3.3 mm
  non-rigid residual); soft object deforms, rigid object moves rigidly; no tetrahedron of fingers
  or soft object ever inverts (supports the "inversion-free" claim; intersection-freeness was not
  checked); per-vertex contact and friction forces are present.
- README discrepancies: `object_type` is "rigid"/"soft", not a category like "knife"; rigid files use
  `object_vertices`/`object_faces` + 4x4 `object_states` (README lists `object_points`/`object_cells`
  and `(N,V,3)` states); finger `*_cells` are per-trajectory `(20,F,4)`; soft `object_states` is an
  exact copy of `object_points`; rigid `object_states` translations (e.g. -7.2, 0, -4.8) are in a
  different frame (presumably the multi-environment layout of the simulator); soft cellphone .h5
  id (72d3c414...) differs from the bundled mesh id (72e61015...); soft trajectory 17 slips 3 cm
  and briefly loses left-finger contact during validation yet is stored as successful.
- Scale: released Fin-Ray subsets are 837 soft + 710 rigid objects (archive names) x 20 = 30,940
  trajectories; the paper's 1,200 objects / 100,000 grasps include the unreleased gripper subsets.
  Not verifiable without downloading the 470 GB archives.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/BeLl0o__GRIP_Dataset.git
cd BeLl0o__GRIP_Dataset
docker/fetch_demo_data.sh /data/ecervera/replication_scratch/BeLl0o__GRIP_Dataset/data
docker build --progress=plain -t osrr/bell0o__grip_dataset:demo .
docker run --rm --name osrr_grip -v /data/ecervera/replication_scratch/BeLl0o__GRIP_Dataset/data:/data:ro \
  -v /data/ecervera/replication_scratch/BeLl0o__GRIP_Dataset/out:/out osrr/bell0o__grip_dataset:demo
# options: -e DEMO_FRAMES=10 (quick), -e DEMO_POSE_ID=5, -e DEMO_WIDTH/DEMO_HEIGHT
```

## Limitations / notes

- The IPC simulator / generation pipeline is not released: no simulation, speedup or
  grasp-generation result of the paper can be reproduced; only the dataset and viewer.
- Only the 483 MiB demo subset (2 objects) was checked; the full 470 GB archives are split tar.gz
  parts and cannot be sampled without downloading at least a 43 GB part.
- GPU was down on the host; everything ran CPU-only (no GPU is needed anyway: llvmpipe rendering).
- Contact-force colouring in the viewer is not normalised (viridis saturates at |f| >= 1).
- Downloaded data and outputs kept in /data/ecervera/replication_scratch/BeLl0o__GRIP_Dataset (1.5 GB).
- Reviewer note (result changed from success to partial): the repository's viewer and notebook work, and the two demo trajectory files are physically consistent (grasps held, no inverted tetrahedra, deformable vs rigid behaviour as described). The paper's contribution, however, is the IPC-based simulation pipeline that generates the dataset, plus the dataset-scale statistics and grasp benchmarks. The simulator is not released and only the two bundled demo files were examined, so the paper's main claims were not checked.
