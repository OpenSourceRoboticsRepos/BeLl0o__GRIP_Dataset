"""Check GRIP .h5 files against the schema / claims in the README and paper.

For each file and each of its trajectories it checks:
  * schema: object_config keys, trajectory keys, 20 trajectories x 100 frames (README: "Each
    Finray H5 file contains 20 successful grasp trajectories, each with 100 frames"),
    no NaN/Inf, cell indices in range;
  * 40 + 60 frame protocol: gripper joints close during frames 0..40 and stay constant after;
  * grasp success (label is implicit: only successful grasps are stored): object is held during the
    60-frame validation phase -> both fingers still in contact at the last frame and the object
    centroid moves < 5 cm between frame 40 and 99 (not dropped); trajectories that slip by more
    than 1 cm are counted and reported (informational, not a failure);
  * inversion-free claim: every tetrahedron of the deformable Fin-Ray fingers (and of the soft
    object) keeps the sign of its rest volume in every frame;
  * deformation: rigid objects move rigidly (Kabsch residual ~ 0), soft objects / fingers deform;
  * contact data: number of contact vertices and force magnitudes.
Prints one line per file and a summary; exit code 1 if any hard check fails.
Usage: python check_dataset.py <h5> [<h5> ...]
"""
import sys
import h5py
import numpy as np

CFG_KEYS = {"object_type", "object_density", "object_youngs", "object_poisson", "object_fric", "ground_fric"}
COMMON = {"finray_joint_states", "finray_tf_states", "hand_translation", "hand_rotation",
          "leftfinger_points", "leftfinger_cells", "rightfinger_points", "rightfinger_cells",
          "left_f_collisions", "left_f_frictions", "right_f_collisions", "right_f_frictions",
          "object_f_collisions", "object_f_frictions", "object_states"}
RIGID = {"object_vertices", "object_faces"}
SOFT = {"object_points", "object_cells"}


def tet_vol(P, C):
    a, b, c, d = (P[..., C[:, i], :] for i in range(4))
    return np.einsum("...i,...i->...", np.cross(b - a, c - a), d - a) / 6.0


def kabsch_residual(X0, X1):
    A = X0 - X0.mean(0); B = X1 - X1.mean(0)
    U, _, Vt = np.linalg.svd(A.T @ B)
    D = np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))])
    R = U @ D @ Vt
    return np.abs(A @ R - B).max()


def check(path):
    fails, info = [], {}
    with h5py.File(path, "r") as f:
        cfg = f["object_config"]; T = f["trajectories"]
        missing = CFG_KEYS - set(cfg.keys())
        if missing: fails.append(f"object_config missing {missing}")
        otype = cfg["object_type"][()].decode()
        info["type"] = otype
        info["E"] = float(cfg["object_youngs"][()]); info["nu"] = float(cfg["object_poisson"][()])
        info["mu_obj"] = float(cfg["object_fric"][()]); info["mu_ground"] = float(cfg["ground_fric"][()])
        info["rho"] = cfg["object_density"][()].decode() if isinstance(cfg["object_density"][()], bytes) else cfg["object_density"][()]
        want = COMMON | (RIGID if otype == "rigid" else SOFT)
        miss = want - set(T.keys())
        if miss: fails.append(f"trajectories missing {miss}")
        if (otype in path) is False: fails.append("object_type does not match file suffix")
        nT, nF = T["finray_joint_states"].shape[:2]
        info["traj"], info["frames"] = nT, nF
        if (nT, nF) != (20, 100): fails.append(f"expected 20x100 trajectories, got {nT}x{nF}")
        held = 0; slipped = 0; drifts = []; inv = 0; fdef = []; odef = []; ncont = []; fmax = []; closing = 0
        for k in range(nT):
            js = T["finray_joint_states"][k]
            if np.all(np.abs(js[41:] - js[40]) < 1e-6) and js[0, 1] - js[40, 1] > 1e-3: closing += 1
            obj = T["object_vertices"][k] if otype == "rigid" else T["object_points"][k]
            for name in ("leftfinger_points", "rightfinger_points"):
                P = T[name][k]; C = T[name.replace("points", "cells")][k]
                if C.max() >= P.shape[1] or not np.isfinite(P).all(): fails.append(f"traj {k} {name} bad")
                v = tet_vol(P, C)
                if np.any(np.sign(v) != np.sign(v[0])) or np.any(v[0] == 0): inv += 1
                fdef.append(max(kabsch_residual(P[0], P[t]) for t in (40, 99)))
            if otype == "soft":
                C = T["object_cells"][:]
                v = tet_vol(obj, C)
                if np.any(np.sign(v) != np.sign(v[0])): inv += 1
            odef.append(kabsch_residual(obj[0], obj[99]))
            if not np.isfinite(obj).all(): fails.append(f"traj {k} object NaN")
            c = obj.mean(1); d = np.linalg.norm(c[99] - c[40]); drifts.append(d)
            lc = np.linalg.norm(T["left_f_collisions"][k, 99], axis=1) > 0
            rc = np.linalg.norm(T["right_f_collisions"][k, 99], axis=1) > 0
            oc = np.linalg.norm(T["object_f_collisions"][k], axis=2)
            ncont.append((oc[99] > 0).sum()); fmax.append(oc.max())
            if lc.any() and rc.any() and d < 0.05: held += 1
            if d >= 0.01: slipped += 1
        info.update(held=held, slipped=slipped, closing=closing, inv=inv, drift_mm_max=1e3 * max(drifts),
                    drift_mm_mean=1e3 * float(np.mean(drifts)), finger_def_mm=1e3 * float(np.mean(fdef)),
                    obj_def_mm=1e3 * float(np.mean(odef)), obj_contacts_last=float(np.mean(ncont)),
                    fmax=float(np.max(fmax)),
                    n_obj_verts=obj.shape[1], n_finger_verts=T["leftfinger_points"].shape[2],
                    n_finger_tets=T["leftfinger_cells"].shape[1])
        if held != nT: fails.append(f"only {held}/{nT} grasps held through validation")
        if closing != nT: fails.append(f"only {closing}/{nT} follow 40-frame close + 60-frame hold")
        if inv: fails.append(f"{inv} inverted tet meshes")
        if otype == "rigid" and info["obj_def_mm"] > 1e-2: fails.append("rigid object deforms")
        if otype == "soft" and info["obj_def_mm"] < 1e-3: fails.append("soft object does not deform")
        if info["finger_def_mm"] < 1e-3: fails.append("fingers do not deform")
    return info, fails


if __name__ == "__main__":
    allok = True
    for p in sys.argv[1:]:
        info, fails = check(p)
        print(f"[check] {p.split('/')[-1]}")
        print("        type={type} E={E:.3g}Pa nu={nu} rho={rho} mu_obj={mu_obj:.3f} mu_ground={mu_ground} "
              "trajectories={traj}x{frames}frames".format(**info))
        print("        held_through_validation={held}/{traj} close40+hold60={closing}/{traj} inverted_meshes={inv} "
              "slipped>1cm={slipped} centroid_drift(40->99) mean={drift_mm_mean:.2f}mm max={drift_mm_max:.2f}mm".format(**info))
        print("        finger_deformation(Kabsch resid, mean)={finger_def_mm:.2f}mm object_deformation={obj_def_mm:.3f}mm "
              "obj_verts={n_obj_verts} finger_verts={n_finger_verts} finger_tets={n_finger_tets} "
              "obj_contact_verts@last={obj_contacts_last:.1f} max|f_contact|={fmax:.3g}".format(**info))
        for m in fails: print("        FAIL:", m)
        allok &= not fails
    print("[check] RESULT:", "PASS" if allok else "FAIL")
    sys.exit(0 if allok else 1)
