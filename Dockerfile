#### Headless CPU-only image for the GRIP dataset tools (IROS 2025).
####
#### The repository ships only the dataset viewer (scripts/finray_h5_visualizer.py), an HDF5
#### structure notebook (scripts/view_h5.ipynb) and the Franka/Fin-Ray URDF + meshes (models/).
#### The IPC simulator that generated the data is NOT released. This image installs the Python
#### stack needed by those tools (pinned to requirements.txt versions), Xvfb + Mesa llvmpipe
#### for the Open3D legacy visualizer, and a demo that:
####   1. executes view_h5.ipynb with nbconvert (on the demo .h5 files),
####   2. checks every demo .h5 against the README / paper schema (docker/check_dataset.py),
####   3. renders a trajectory of each demo file with the upstream visualizer (patched copy, see
####      docker/patch_visualizer.py) to MP4 + PNG frames under Xvfb.
####
#### Data: the demo dataset `dataset.zip` (483 MiB, 2 objects: rigid bottle, soft cellphone) from
#### the public UCLA Box link in the README; fetch it on the host (no login needed) with
####   docker/fetch_demo_data.sh /path/to/grip_data      # -> /path/to/grip_data/dataset/{data,mesh}
####
#### Build (from the repository root):
####   docker build --progress=plain -t osrr/bell0o__grip_dataset:demo .
#### Run the demo (prints "[demo] RESULT: PASS|FAIL"; outputs written to /out):
####   docker run --rm --name osrr_grip -v /path/to/grip_data:/data:ro -v $PWD/demo_out:/out \
####     osrr/bell0o__grip_dataset:demo
#### Options: -e DEMO_FRAMES=100 (frames rendered per trajectory, default 100 = all)
####          -e DEMO_POSE_ID=0  -e DEMO_WIDTH=960 -e DEMO_HEIGHT=540
FROM python:3.10-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1 \
    OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 LP_NUM_THREADS=1
RUN apt-get update && apt-get install -y --no-install-recommends \
        xvfb xauth libgl1 libgl1-mesa-dri libegl1 libglu1-mesa libgomp1 libx11-6 libxrender1 \
        libxext6 libxi6 libxrandr2 libxinerama1 libxcursor1 libxxf86vm1 libusb-1.0-0 libudev1 \
        unzip curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Subset of requirements.txt actually imported by scripts/ (same pinned versions).
RUN pip install numpy==2.2.6 h5py==3.14.0 open3d==0.19.0 pyvista==0.45.2 vtk==9.4.2 \
        trimesh==4.5.2 yourdfpy==0.0.56 imageio==2.37.0 imageio-ffmpeg==0.6.0 icecream==2.1.5 \
        matplotlib==3.10.3 tqdm==4.67.1 pillow==11.3.0 scipy==1.15.3 \
        nbconvert==7.16.6 nbclient==0.10.2 nbformat==5.10.4 ipykernel==6.29.5

WORKDIR /opt/grip
COPY . /opt/grip
RUN chmod +x docker/*.sh
CMD ["/opt/grip/docker/run_demo.sh"]
