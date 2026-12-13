# WOOWZCORE JAVA MESH INVENTORY

Source: `https://github.com/Woowz11/Woowzcore-very-very-very-old`
Path: `src/main/resources/assets/meshes/`
Probe date: 2026-12-12. Every number below is measured, not estimated.

## SOURCE MESHES

| Source | Verts | Faces | Size (source units) | Role in Java | GMod status |
| --- | --- | --- | --- | --- | --- |
| `cube.mesh` | 24 | 6 quads (12 tris) | 2 x 2 x 2 | default cube, 1000x in `FirstScene` | new OBJ `woowzcore_cube.obj` (64^3) |
| `cube_invert.mesh` | 24 | 6 quads | 2 x 2 x 2 | inverted cube, unused by the scenes | not needed |
| `square.mesh` | 4 | 1 quad | 2 x 2 | gallery + decals | new OBJ `woowzcore_square.obj` (64^2) |
| `square_hard.mesh` | 4 | 2 tris | 2 x 2 | gallery | not needed separately |
| `sprite.mesh` | 4 | 1 quad | 2 x 2 | 2D sprites | not needed |
| `polygon.mesh` | 3 | 1 tri | - | gallery | not needed |
| `line.mesh` | 2 | 1 line | - | debug line | not needed |
| `sphere.obj` | 602 unique SMD verts | - | 2 diameter | material/light spheres | `models/woowz11/other/sphere.mdl` (QC `$scale 4`, 64-unit SMD bbox) |
| `sphere_flat.obj` | - | - | 2 | flat-shaded sphere | not converted |
| `sphere_wireframe.obj` | - | - | 2 | wireframe sphere | not converted |
| `test.obj` | 53012 | 97214 | 76.10 x 164.16 x 64.83 | **Alfa Romeo 147 car**, 20 material groups, Z-up (`min Z = 0.11`, wheels on the ground), length along Y | no MDL yet |
| `test2.obj` | 930 | 1024 | 578.02 x 568.45 x 552.16 | lumpy rock sphere | no MDL yet |
| `test3.obj` | 928 | 1528 | 195.57 x 271.61 x 205.37 | **pear** (stem on top), not a statue | no MDL yet |
| `test4.obj` | 64 | 48 | 2.87 x 7.91 x 14.35 | blocky unidentified prop, Java scales 100/500/1000 | no MDL yet, optional |
| `test5.fbx` | 178060 | 178176 tris | 1.98 x 1.96 x 2.00 | high-poly spherical lattice/orb, `AddModelReflect`, scale 100 | no MDL yet, optional |
| `131.obj` | 530 | 1024 | 182.72 x 89.54 x 113.70 | **Utah teapot**, `FirstScene` centerpiece at `(0,300,0)`, `LightTestScene` at `(-50,0,-100)` scale 0.3 | no MDL yet |
| `neyznaha.obj` | 273 | 292 | 0.98 x 1.81 x 0.32 | humanoid mannequin, ~1.81 m tall | no MDL yet |
| `arrow.obj` | 15 | 12 | 2.24 x 0.33 x 2.24 | HUD compass arrow | already `models/woowz11/other/woowzcore_compass.mdl` |
| `point.fbx` | 42 | 80 tris | 1.90 x 2.00 x 2.00 | icosphere point marker, debug only | not needed |
| `skysphere.fbx` | 218 | 216 tris | 2.59 x 2.59 x 2.59 | skybox sphere | already `models/woowz11/other/skysphere.mdl` (SMD: 218 verts, 129.7 units, same mesh) |

`test.obj` groups: `Alfa_147.*Mtl`, `Alfa-alu`, `Alfa-logo`, `Alfa-wheel-inside`,
`Felge*.Mtl`, `FIAT_INTERIOR`, `Reifen*.Mtl` (20 groups total). The external
`Alfa147_bymaterial.mtl` and its textures are **not** in the repository.

## EXISTING GARRYSMOD MODELS

| MDL | Source | SMD verts | SMD bbox (units) |
| --- | --- | --- | --- |
| `models/woowz11/other/sphere.mdl` | `sphere.obj` (QC `$scale 4`) | 602 | 64 x 64 x 64 |
| `models/woowz11/other/skysphere.mdl` | `skysphere.fbx` | 218 | 129.7 x 129.7 x 129.7 |
| `models/woowz11/other/woowzcore_statue.mdl` | unknown crystal statue, **not** `test3.obj` | 271 | 38.8 x 12.7 x 71.7 |
| `models/woowz11/other/broken_statue.mdl` | unknown broken statue | 180 | 64.2 x 8.8 x 29.1 |
| `models/woowz11/other/woowzcore_compass.mdl` | `arrow.obj` line | 15 | 11.18 x 11.18 x 1.64 (QC `$scale 4`) |

The statue MDLs contain their own crystal geometry; they are not conversions of
the Java mesh list. `test3.obj` is a pear and needs a new model.

## NEW OBJ FILES (READY)

| OBJ | Size | UV | Normals | Purpose |
| --- | --- | --- | --- | --- |
| `models/woowz11/scene/source/woowzcore_cube.obj` | 64^3 | 0..1 per face | 6 face normals | scene cubes |
| `models/woowz11/scene/source/woowzcore_square.obj` | 64 x 64, XY plane, +Z | 0..1 | +Z | wall panel / decal |
| `models/woowz11/scene/source/woowzcore_floor.obj` | 8192 x 8192, XZ at Y=0 | 0..16 (512-unit tile) | +Y | ground |

All three are Y-up with the origin at the center (floor: top surface at Y=0)
and were verified: bounds `64x64x64`, `64x64x0`, `8192x0x8192`; winding matches
every stored normal (`minNormalDot = 1`).

## CONVERSION CHECKLIST (FOR THE USER)

Target folder: `models/woowz11/scene/` (MDL + VVD + VTX), sources in
`models/woowz11/scene/source/`, QCs next to the SMDs.

| Target MDL | From | Scale | Origin | Physics | Material |
| --- | --- | --- | --- | --- | --- |
| `woowzcore_cube.mdl` | `woowzcore_cube.obj` (ready) | 1 (already 64 units) | center | box 64^3, mass 20 | `woowzcore/java/windowgui_prop` |
| `woowzcore_floor.mdl` | `woowzcore_floor.obj` (ready) | 1 (already 8192) | top-center at Z=0 | box 8192 x 8192 x 16, static | `woowzcore/concrete` or a beige tiled `floor` |
| `woowzcore_square.mdl` | `woowzcore_square.obj` (ready) | 1 | center | none | `woowzcore/java/windowgui_prop` |
| `woowzcore_teapot.mdl` | `131.obj` | 0.5 -> 91 x 45 x 57 | bottom-center | convex, mass 50 | `woowzcore/crystal` |
| `woowzcore_pear.mdl` | `test3.obj` | 0.3 -> 59 x 81 x 62 | bottom-center | convex, mass 5 | `woowzcore/crystal2` |
| `woowzcore_rock.mdl` | `test2.obj` | 0.1 -> 58 x 57 x 55 | bottom-center | convex, mass 20 | `woowzcore/concrete` |
| `woowzcore_mannequin.mdl` | `neyznaha.obj` | 40 -> 39 x 72 x 13 | bottom-center | convex, mass 70 | `woowzcore/gray` |
| `woowzcore_car.mdl` | `test.obj` | 1 -> 76 x 164 x 65 | wheels at Z=0, center X | `$concave`, mass 1200 | `woowzcore/black` + `concrete` wheels (textures missing) |
| `woowzcore_blocky.mdl` | `test4.obj` | 10 -> 29 x 79 x 143 | bottom-center | convex, mass 20 | `woowzcore/concrete` (optional) |
| `woowzcore_orb.mdl` | `test5.fbx` | 32 -> 63 diameter | center | convex, mass 50 | `woowzcore/chromotest` or `crystal` (optional, 178k tris) |

Axis notes:

- Every Java OBJ except `test.obj` is Y-up (the mannequin is 1.81 tall along Y).
  Blender's default OBJ import (`Y forward, Z up`) handles them without rotation.
- `test.obj` is authored Z-up: wheels at `z = 0.11`, length along Y. Import it with
  `Z up` / `Y forward`, or rotate `-90` on X after import.
- `.mesh` sources are custom text/Java meshes; the ready OBJs replace them.
- The car has no textures in the repository; `test.obj` carries 20 material groups
  but the MTL/VTF set is absent. It will be untextured unless a texture is supplied.

## VERIFIED DECISIONS

- `test5.fbx` is the reflective spherical lattice from `FirstScene` (`AddModelReflect`),
  not the car.
- `test.obj` is the Alfa Romeo 147; its 164-unit length at scale 1 is a real 4.17 m car.
- `131.obj` is the Utah teapot (top view: body + spout + handle).
- `woowzcore_statue.mdl` is not `test3.obj`; the Java pear still has no MDL.
