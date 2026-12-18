# Mythling asset registry

Last checked in Mythic Legends Studio on 2026-12-17. Place ID `140508739035476`, saved
version **3650**. Active means enabled in the development Arena. Publication is tracked separately.

Use the [production pipeline](MYTHLING_PIPELINE.md) for new work. The source of truth for
IDs and progression is [MythlingForms.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingForms.lua).
[Mythlings.lua](../src/ReplicatedStorage/Shared/Configurations/Mythlings.lua) binds presentation
and [MythlingSpawns.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingSpawns.lua)
selects active forms. This document records verified assets and gaps.

## Launch roster

Stage is internal. Catalogue only means no verified Studio binding is recorded here.
An em dash means unconfirmed or unassigned.

| Form ID | Element | Stage | Rarity | Name | Status |
| --- | --- | --- | --- | --- | --- |
| mythling_0001 | Fire | 1 | Common | [Sparcub](#sparcub) | Active in development. [Salennu](#salennu) archived. |
| mythling_0002 | Fire | 2 | Rare | — | Catalogue only |
| mythling_0003 | Fire | 3 | Epic | — | Catalogue only |
| mythling_0004 | Water | 1 | Common | [Plipole](#plipole) | Active, playtested |
| mythling_0005 | Water | 2 | Rare | — | Catalogue only |
| mythling_0006 | Water | 3 | Epic | — | Catalogue only |
| mythling_0007 | Earth | 1 | Common | [Spriglet](#spriglet) | Active, playtested |
| mythling_0008 | Earth | 2 | Rare | — | Catalogue only |
| mythling_0009 | Earth | 3 | Epic | — | Catalogue only |
| mythling_0010 | Air | 1 | Common | — | Catalogue only |
| mythling_0011 | Air | 2 | Rare | — | Catalogue only |
| mythling_0012 | Air | 3 | Epic | — | Catalogue only |
| mythling_0013 | Light | 1 | Common | — | Catalogue only |
| mythling_0014 | Light | 2 | Rare | — | Catalogue only |
| mythling_0015 | Light | 3 | Epic | — | Catalogue only |
| mythling_0016 | Dark | 1 | Common | — | Catalogue only |
| mythling_0017 | Dark | 2 | Rare | — | Catalogue only |
| mythling_0018 | Dark | 3 | Epic | — | Catalogue only |

Sparcub, Plipole and Spriglet are active. Sparcub replaces Salennu under the same Fire ID.
Salennu, Stream Axolotl and Shadow Satyr were archived
as Salennu.rbxm, Axolotl.rbxm and Satyr.rbxm under the local Blender project directory
`archive/studio-3632/`. Their Inventory definitions and ownership records remain, but
Axolotl and Satyr lack stand models. The Salennu bindings below are historical.
In version 3633, all 12 initial spawns and a replacement after capture were Plipole.

## Blender work in progress

### Spriglet

**Game integration, 2026-12-17.** Saved unpublished version 3650. Bound Earth
Common `mythling_0007` to Spriglet in Inventory and the active Arena pool.
Each initial or replacement spawn independently draws from all three Commons
with equal probability. A fresh Studio server filled 12 contests with three
Spriglets, two Sparcubs and seven Plipoles. Verified nonblocking models,
Spriglet Idle, capture, Happy, walking escort and cleanup. The server restored
12 contests in under 0.001 seconds in this run with no deadline misses.
Inventory displayed Spriglet, Earth Material at 0.2/min and capacity 300.
Verified placement on stand 1, the regular surface and Idle playback.
The 420² model thumbnail shows the rear of the model. A front-facing render
is available locally at `exports/Spriglet-Thumbnail-512.png`.

**Studio import, 2026-12-17.** Saved the unlinked template
`ServerStorage.ServerAssets.Mythlings.Spriglet` in unpublished version 3649.
The source model is `86023085079510`. Retained InitialPoses and the 35 bones.
The anchored, noncolliding PrimaryPart `Spriglet_Skin` uses mesh `74492141673691`,
faces −Z and pivots at Root. Size is 3.336 × 3.570 × 2.318 studs at scale 1 / 0.28.
`Variants.regular` holds color map `93759725890624` and roughness map
`100965268084838`. Re-inserting the source model requires repeating local setup.

| Animation | Asset ID | Priority | Seconds | Loop | Attribute |
| --- | --- | --- | --- | --- | --- |
| Idle | 114352461446696 | Idle | 6 | Yes | — |
| Walking (Travel) | 123996658410857 | Movement | 2.4 | Yes | StudsPerSecond = 0.75 / 0.28 |
| Happy | 94982580733283 | Action | 1.5 | No | DurationSeconds = 1.5 |

Converted the three clips against the imported rest hierarchy. The Earth
exports folder contains `Spriglet-Idle.rbxmx`, `Spriglet-Travel.rbxmx` and
`Spriglet-Happy.rbxmx` with explicit markers. Verified the textured clone
in Studio and played all three approved assets through Animator on the server.
All 24 marker callbacks fired. Sampled planted-paw slip was below 0.00011 studs
at the configured speed. Removed the temporary clones.

**Current rig, 2026-12-17.** `Spriglet_Rig` drives one `Spriglet_Skin` mesh in
`01 - Spriglet`. Of 35 bones, 34 deform the mesh. Keep the unweighted ground
`Root` stationary. Positive X is Spriglet's left. Use the Core, Face, Legs and
Ears, leaves and tail bone collections. Each ear and each sprout has two joints.
The short tail uses TailBase and TailTip. The legs follow Sparcub's three-bone
front and four-bone hind chains. Feet have no automatic ground constraint.

Pose the bones directly. Full blink uses local X +47° on both upper lids and
−36° on both lower lids. For smile amount a from 0 to 1, use local X +29° × a
on Jaw and (18° + 13.751° × (1 − a)) × a on Tongue. Keep gaze small. Tested
local Z at 0°, ±2° and ±4° with local X at 0° and ±3° across 21 blink positions
without lid-to-eye or lid-to-lid collisions. The former slider controls and seven
meshes are preserved in `archive/backups/Spriglet-before-rig.blend` and
`archive/backups/Spriglet-before-rig-session.blend`.

Reopened and verified identity object transforms, mirrored normalized weights
with one to four influences, ten planted toes at rest, both packed maps and all
96 non-overlapping UV islands on 9,964 triangles. Facial positions matched the
pre-rig mesh within 0.001 mm at all 21 samples. No body self-intersections in
96 pose tests. Two paws stayed planted in each diagonal lift.

**Idle, 2026-12-17.** The action `Spriglet_Idle` runs six seconds at
30 fps. Play frames 0–179 and retain the matching closing key at 180 for export.
Both `Blink` action markers are at full closure, on frames 52 and 148. The eyes
lead two head turns over three breaths. Each ear flicks in turn, the leaves
follow the head and the short tail sways. The leg rotations keep the paws planted.

Reopened and evaluated all 181 positions. Root stayed stationary, the first
and last mesh positions matched exactly and the 120 ground-contact vertices
moved less than 0.001 mm. No body self-intersections or lid collisions were
detected. Verified 180 frames at 30 fps in `archive/previews/Spriglet-Idle.mp4`.
The previous file and session are in `archive/backups/` as
`Spriglet-before-idle.blend` and `Spriglet-before-idle-session.blend`.

**Travel, 2026-12-17.** The action `Spriglet_Travel` is a stationary-root
trot at 30 fps. Play frames 0–71 and retain frame 72 as the closing key. Four
0.45 m strides cover 1.8 m in 2.4 seconds at 1×. The left forepaw and right
hindpaw land first. Diagonal pairs alternate every nine frames. Action markers
are `Land` at 2, 11, 20, 29, 38, 47, 56 and 65, `Takeoff` at 7, 16, 25, 34, 43,
52, 61 and 70, and `Blink` at 40. Bind to `Walking` at Movement priority during
integration. Multiply 0.75 m/s by the verified imported studs per Blender metre
for `Walking.StudsPerSecond`. Recheck after scaling or retiming.

Reopened and checked 289 quarter-frame positions. Root stayed fixed, the loop
poses matched exactly and no body self-intersections or lid collisions were
detected. At 0.75 m/s along local −Y, sampled planted-paw drift was below
0.001 mm. Neutral shoulder and hip translations and hind paw rotations on Idle
prevent Travel offsets carrying over. All 181 Idle poses matched after switching.
The 72-frame tracking preview is `archive/previews/Spriglet-Travel.mp4`.
The moving floor is preview-only. Backups are in `archive/backups/` as
`Spriglet-before-travel.blend` and `Spriglet-before-travel-session.blend`.

**Happy, 2026-12-17.** The active action `Spriglet_Happy` plays once over
frames 0–45 at 30 fps. A small hop leads into a higher jump with raised
forepaws, lifted ears, closed eyes and an open smile. Action markers are
`Takeoff` at 6 and 19, `Land` at 14 and 30, and `Celebrate` at 24. Use Action
priority and `Happy.DurationSeconds` of 1.5 at this timing during integration.

Reopened and checked 181 quarter-frame positions. Root stayed stationary,
grounded paw drift stayed below 0.001 mm and no body self-intersections or
lid collisions were detected. Both endpoints matched Idle frame 0 exactly.
Idle and Travel key values and markers were unchanged. Verified 45 frames
at 30 fps in `archive/previews/Spriglet-Happy.mp4`. The prior file and open
session are in `archive/backups/Spriglet-before-happy.blend` and
`archive/backups/Spriglet-before-happy-session.blend`.

**Local exports, 2026-12-17.** The Earth project's `exports/` folder contains
`Spriglet-Rig.fbx` in the rest pose without animation, plus `Spriglet-Idle.fbx`,
`Spriglet-Travel.fbx` and `Spriglet-Happy.fbx` with one baked 30 fps track each.
`Spriglet-Timing.json` records loop flags, durations, 24 marker events and
0.75 m/s Travel speed. Both embedded textures matched the separate PNGs byte
for byte in all four files. Rest dimensions in Blender XYZ are
0.934 × 0.649 × 1.000 m.

Verified matching Sparcub axes and units, one 9,964-triangle mesh, one
material, 35 bones, identical bind transforms and normalized weights with
no Root influence. Reimported each FBX in isolation and transferred the clips
to the separate rest rig using the corresponding Blender action slots.
Across 300 frame positions including the closing keys, Root stayed fixed and
maximum vertex deviation from the source was below 0.001 mm.

#### Preparation history

On 2026-12-17, saved and reopened `earth-evolution-line/earth-evolution-line.blend`.
Collection `01 - Spriglet` contains the hidden Tripo source mesh `tripo_mesh_8fe3c802`
and the editable negative X half of `Spriglet_Skin`. The untouched file is in
`archive/backups/Spriglet-Tripo-original.blend` beside the project.
Verified exact vertex symmetry with the live X Mirror, Merge and Clipping enabled.

Repaired the splits, facial geometry and open internal shell on the editable half.
After reopening, verified 10,940 evaluated triangles, 148 joined center seam edges,
exact symmetry and four closed shells with consistent winding. No duplicate vertices,
zero-area faces or intersections within individual shells were found. Both eyes
still intersect the head at the sockets. The live Mirror retains Merge and Clipping.
The prior file and session are in `archive/backups/` as
`Spriglet-before-geometry-repair.blend` and `Spriglet-before-geometry-repair-session.blend`.

Leveled the front soles and lowered and rotated the rear paws, blending the change
into the lower legs. Reopened and verified all ten toes at Z = 0 (two per front paw,
three per rear paw), no vertices below ground, 148 joined center seam edges and
10,940 evaluated triangles with the X Mirror, Merge and Clipping still live.
The previous file and session are in `archive/backups/` as
`Spriglet-before-stance.blend` and `Spriglet-before-stance-session.blend`.

Reduced the mirrored mesh from 6,152 to 5,460 faces (10,940 to 9,352 triangles)
and transferred the previous surface normals. Orthographic silhouette overlap
at 1,400 × 1,400 averaged 99.98% across 54 views, with a 99.94% minimum.
Another 26 views averaged 99.96% with a 99.90% minimum. After reopening,
verified all ten toe contacts, exact symmetry, 148 joined seam edges, live Mirror
and four closed shells without internal self-intersections. Backups are in
`archive/backups/` as `Spriglet-before-optimization.blend` and
`Spriglet-before-optimization-session.blend`.

On 2026-12-17, retained the eye shells and added mirrored upper and lower lids,
a recessed mouth lining, a tongue and a jaw Hook on the editable skin. In Object
Properties on `Spriglet_Skin`, preview `Blink` and `Smile` independently from 0 to 1.
Both default to 0. From neutral to full blink the lids rotate +47° and −36° about
local X. Full smile rotates the jaw +29° and the tongue +18° with a separate
tongue curve. Transfer the drivers and Hook weights to bones during rigging.
Materials are viewport previews. The five visible meshes total 9,964 triangles.

Reopened and checked 21 positions. No lid-to-eye or lid-to-lid intersections
or skin self-intersections were detected. The closed lids covered all 18,954
sampled points on one eye from the front. Verified the live Mirror, 148 joined
skin seam edges and all ten toe contacts. The earlier file and session are in
`archive/backups/` as `Spriglet-before-face.blend` and
`Spriglet-before-face-session.blend`.

**UV preparation.** Applied the skin, mouth and tongue mirrors and separated the
left and right lids with independent pivots. All seven meshes share one 0–1
`UVMap` layout with distinct space for both sides. The eye shells have 1.45×
linear texel density relative to the initial uniform layout. The 1024² guide is
`exports/Spriglet-UV-1024.png`. The checker was temporary.

After reopening, measured 96 islands with zero overlapping or flipped triangles
and a minimum gap of 9.09 pixels at 1024². Verified 9,964 triangles, ten toe
contacts and all six drivers. Compared 21 Blink and Smile positions against
the mirrored version with maximum vertex displacement below 0.001 mm.
The live mirrors remain in `archive/backups/Spriglet-before-UV.blend` and
`archive/backups/Spriglet-before-UV-session.blend`.

**Texture pass.** All seven meshes use `Spriglet • Honey Fern`. The available
views were clay renders, so the fawn coat, cream markings, green leaves and
tail, gold forehead diamond and amber eyes are a proposed palette. Face
attributes prefixed `Region_` retain the eye, mouth, lash and tongue selections.
The shared material uses `//exports/Spriglet-BaseColor-1024.png` (sRGB)
and `//exports/Spriglet-Roughness-512.png` (Non-Color). Roughness is 0.56 for
the coat and lids, 0.58 for toes, 0.48 for leaves, 0.33 for the nose and
0.18–0.22 for the eyes.

Checked the lit material, expressions and four 158² views in Blender. Reopened
and verified that both packed maps matched their PNGs byte for byte. Rechecked
the 96 UV islands, 9,964 triangles and 21 expression positions. The unpainted
file and session are in `archive/backups/` as `Spriglet-before-texture.blend`
and `Spriglet-before-texture-session.blend`.

### Sparcub

Fire Common, `mythling_0001`. On 2026-12-15, saved the working collection `01 - Sparcub` in
iCloud Drive under `mythic-legends-assets/fire-evolution-line/fire-evolution-line.blend`.
The original Tripo mesh `tripo_mesh_033849b1` remains hidden in the collection. The untouched
file is in `archive/backups/Sparcub-Tripo-original.blend` beside the project.

**Studio import, 2026-12-16.** Saved `ServerStorage.ServerAssets.Mythlings.Sparcub`
in unpublished version 3643. Unlinked the template in unpublished version 3644.
Model `125702061327887` identifies the original import. Retained InitialPoses. The anchored,
noncolliding PrimaryPart faces −Z with its pivot at Root and scale 1 / 0.28.
Both maps in `Variants.regular` and the 420 × 420 model thumbnail passed preloading.

The sibling `exports/` folder includes the three uploaded Sparcub RBXMX clips.
On a temporary Workspace copy, Studio Animator playback verified Idle (6 s, Idle)
and Walking (2.4 s, Movement) looped and Happy (1.5 s, Action) stopped.
Root stayed fixed and all 24 marker callbacks fired. Walking.StudsPerSecond is
0.75 / 0.28 and Happy.DurationSeconds is 1.5. Removed the preview before saving.
Inspected the textured Idle, Travel stance and Happy jump in Studio. At the configured
speed, sampled planted paw bones drifted less than 0.0002 studs over each contact.
After unlinking, verified all 29 bones and repeated playback and marker checks on
a fresh clone.

**Arena integration, 2026-12-16.** Saved unpublished version 3645. Each initial and
replacement roll gives Sparcub and Plipole equal chances. Studio opened with five
Sparcubs and seven Plipoles. All 12 were nonblocking with regular surfaces, correct
Idle tracks and 240-second lifetimes. A Sparcub capture released the ring and
refilled it in 0.0021 seconds with no deadline misses. Verified Happy, Walking,
escort cleanup, Inventory name and thumbnail loading, and textured Idle on a stand.
The mock profile received `mythling_0001` at level 1 with 0 XP and `legacyPrototype`
set. The prototype retains Crystal output. This check did not exercise canonical
Shrine assignment or durable saves.

**Current working model, 2026-12-16.** One mesh, `Sparcub_Skin`, is parented to
`Sparcub_Rig` with a single Armature modifier. It has 4,402 vertices, 8,488
triangles and one material. Both objects have identity transforms. All 28
non-Root bones have weights. Each vertex has one to four normalized influences.
The active action is `Sparcub_Happy`. The seven separate meshes, Mirror modifiers and
original expression sliders remain in `archive/backups/Sparcub-before-skinning.blend`.

Pose the bones directly as on Plipole. For a full blink, rotate both upper lids
+59° and lower lids −35° around local X. Jaw +55° opens the beak and moves
the tongue and weighted lining. Eye gaze uses local Z and X. With the head
neutral, bending all three tail bones forward equally on local X cleared the
head at +13° each and contacted it at +14°. Allow clearance when turning the
head. The feet have no automatic ground constraint. Check paw height in motion.

Reopened and verified 1,261 mirrored vertex pairs, all 12 toe contacts at rest,
67 UV islands without overlap or flips and both packed PNGs. The facial motion
matched the previous mesh positions at 21 expression settings. Checked 270
gaze and blink combinations through ±15° horizontal and ±10° vertical rotation
without eye or lid collisions. The body passed 88 pose samples without
self-intersection. The two planted paws stayed fixed in each of two diagonal
lift tests.

**Idle, 2026-12-16.** The six-second `Sparcub_Idle` action runs at 30 fps.
Its Blender action range is 0–180. Frame 180 repeats frame 0, so the viewport
plays 0–179. Keep the closing key when exporting. The two `Blink` action
markers are at frames 52 and 148, matching Plipole. The eyes lead the head
turn, the crown tips follow it and the tail sways through three breaths.
Leg rotations compensate for body movement. The pre-animation file is
`archive/backups/Sparcub-before-idle.blend`.

Reopened the file and evaluated all 181 frame positions. Root stayed stationary
and the first and last mesh positions matched exactly. The 166 ground-contact
vertices moved less than 0.001 mm. No body self-intersections or lid collisions
were detected. Both eyes closed fully at the markers. Verified 180 frames at
30 fps in `archive/previews/Sparcub-Idle.mp4`.

**Travel, 2026-12-16.** `Sparcub_Travel` is a stationary-root trot at 30 fps.
Four 0.45 m strides cover 1.8 m in 2.4 seconds at 1×. Play frames 0–71 and
retain frame 72 as the matching closing key. The first diagonal pair is the
left forepaw and right hindpaw. The pairs alternate every nine frames.
Blender action markers are `Land` at 2, 11, 20, 29, 38, 47, 56 and 65,
`Takeoff` at 7, 16, 25, 34, 43, 52, 61 and 70, and `Blink` at 40.
Bind to `Walking` at Movement priority during integration. Set
`Walking.StudsPerSecond` to 0.75 times the verified imported studs per
Blender metre. Recalculate if retimed or rescaled.

Reopened and checked all 73 frame positions. At 0.75 m/s along local −Y,
maximum planted-paw slip was under 0.001 mm at frame samples. Root stayed
fixed, the closing pose matched exactly and the body and lids passed collision
checks. Neutral shoulder and hip location keys prevent Travel offsets from
carrying into Idle. All 181 Idle mesh positions matched the previous action
after switching back. Verified the 72-frame tracking preview at
`archive/previews/Sparcub-Travel.mp4`. Forward motion and floor markings
exist only in the preview. The backups are `archive/backups/Sparcub-before-travel.blend`
and `archive/backups/Sparcub-before-travel-session.blend`.

**Happy, 2026-12-16.** `Sparcub_Happy` is a 1.5-second one-shot at 30 fps,
frames 0–45. A small hop leads into a higher jump with raised forepaws, closed
eyes and an open beak. Use Action priority and `Happy.DurationSeconds` of 1.5
at the current timing. Blender markers match Plipole, with `Takeoff` at 6 and
19, `Land` at 14 and 30, and `Celebrate` at 24.

After reopening, checked all 46 frame positions. Root stayed fixed, no body
self-intersections or eyelid collisions appeared, and the 166 paw contact
vertices moved less than 0.001 mm on grounded frames. The first and last
mesh positions matched Idle frame 0 exactly. Idle and Travel curves and
markers are unchanged. Verified the 45-frame, 30 fps video at
`archive/previews/Sparcub-Happy.mp4`. Backups are `archive/backups/Sparcub-before-happy.blend`
and `archive/backups/Sparcub-before-happy-session.blend`.

**Local exports, 2026-12-16.** The fire project's `exports/` folder contains
`Sparcub-Rig.fbx` in the rest pose without animation and `Sparcub-Idle.fbx`,
`Sparcub-Travel.fbx` and `Sparcub-Happy.fbx` with one 30 fps track each.
`Sparcub-Timing.json` records clip durations, loop flags, all 24 marker events
and the 0.75 m/s Travel speed. The two PNGs above are embedded byte for byte
in all four FBXs and also saved separately. Rest dimensions in Blender XYZ
are 0.563 × 0.940 × 1.003 m.

Verified matching Plipole axes and unit scale, a single 8,488-triangle mesh,
one material, the same 29-bone hierarchy and bind transforms, and normalized
weights with no Root influence. Reimported each FBX in isolation. Across all
300 animation frame positions including the closing keys, Root stayed fixed
and maximum vertex deviation from the Blender source was below 0.001 mm.

When transferring clips onto the separately reimported rest rig in Blender
5.2.2, both importers inferred a connected Body bone and blocked its vertical
motion. Keep Body parented to Root and clear **Connected** on Body in Edit Mode
to match the source. Both importers then reproduced all three clips within the
same tolerance.

**Body preparation.** Applied the body mirror, removed the crown
preview modifier and welded 54 crown and 12 tail flame pairs into `Sparcub_Skin`.
The joined body had 3,365 vertices and 6,726 triangles. The six separate facial
objects brought the evaluated total to **8,488 triangles**. Use the `HeadFlame` and
`TailFlame` face attributes on the skin for texturing. The original editable halves
and separate pieces are in `archive/backups/Sparcub-before-final-join.blend`.

Reopened the saved file and verified one closed body with no self-intersections,
degenerate faces or inconsistent winding. Checked both joins, all 12 toe contacts
and 21 positions of the Blink and Smile controls.

All seven meshes shared one 0–1 texture layout named `UVMap`. Applying the eye
and lid Mirror modifiers preserved separate UV space for each side. The head
and tail flames have seams at their bases.
After reopening, all 67 islands fit within the tile with no overlapping or flipped
triangles and a minimum gap of 7.76 pixels at 1024 × 1024. The checker was for
inspection only. The pre-unwrap file is in `archive/backups/Sparcub-before-UV.blend`.

The combined mesh uses `Sparcub • Sun Gold`. The packed 1024 × 1024 sRGB
map matches `//exports/Sparcub-BaseColor-1024.png` byte for byte after reopening.
The Fire Field Guide informed the gold coat, cream markings, navy cheek stripes
and chest feathers, amber eyes and red flames. Both sides of the tail flame carry
the yellow center. Checked the colors from multiple angles and at 158 × 158 in
Blender. Rechecked the UVs, unchanged geometry and 21 Blink and Smile positions.
The clay version is in `archive/backups/Sparcub-before-texture.blend`.

The shared material uses the packed 512 × 512 Non-Color map
`//exports/Sparcub-Roughness-512.png`. Roughness follows Plipole for the body
and lids (0.56), toes (0.58), pupils (0.18), irises (0.22) and eye whites (0.24).
Sparcub uses 0.34–0.38 on the beak and 0.44–0.48 on the flames. Checked the
finish in Blender with open and closed eyes and at 158 × 158. After reopening,
both packed images matched their PNGs. The UVs, geometry and all 21 expression
positions passed the same checks. The previous material is in
`archive/backups/Sparcub-before-roughness.blend`.

**Skeleton, 2026-12-16.** Saved `Sparcub_Rig` with 29 bones in `01 - Sparcub`.
The armature has identity transforms and a ground-level `Root` at the origin.
Keep Root stationary and unweighted. Each foreleg has three bones and each
hind leg has four, including the hock. Two bones follow the crown curl and
three follow the tail through its flame. The head parents the eyes, upper and
lower lids, jaw and crown. Positive X is the creature's left.

Reopened and checked mirrored joints, bone placement inside the body, both
packed maps, UVs and the unchanged 8,488 triangles. Across 21 positions, local
X rotations of the lid and jaw bones reproduced the existing Blink and Smile
transforms before binding. The pre-rig file is in
`archive/backups/Sparcub-before-rig.blend`.

#### Preparation history

The editable version used the negative X half of `Sparcub_Skin` with the X Mirror
modifier, Merge and Clipping enabled. Verified all 102 center seam edges. Kept
`Sparcub_Crown` and `Sparcub_Flame` separate to preserve their asymmetric shapes.

Welded six split vertex pairs on the editable half around the cheek feathers and hind
legs. Reopened the saved file and tested a temporary join of the crown and flame. The
body had no open edges or self-intersections. The pre-repair file is in
`archive/backups/Sparcub-before-geometry-repair.blend`.

Leveled all four paws and softened the wrist and hock transitions. Reopened the file
and verified ground contact at Z = 0 under all three toes of each paw in the neutral
stance, with no vertices below ground. The live mirror and 102 center seam edges
remain intact. The previous stance is in `archive/backups/Sparcub-before-stance.blend`.

Replaced the original eye shells with mirrored eye surfaces and upper and lower lids
sharing each eye pivot. Recessed the mouth under the upper beak and added a hinged
lower beak, lining and tongue. In Object Properties on `Sparcub_Skin`, set the custom
properties `Blink` and `Smile` from 0 to 1 to preview the expressions. Both default to
0. Local X rotation at full closure is +59° on the upper lids and −35° on the lower
lids. Full smile opens the lower beak 55°. Transfer the preview drivers and mouth
Hook deformation to bones and weights during rigging. Colors are viewport previews.

Reopened the saved file and checked 21 positions across both controls. No eyelid
collisions with the eyes or each other. Verified full blink coverage from the front,
the closed beak concealing the tongue, all 12 toe contacts and the live center seam.
The nine visible pieces total 12,282 evaluated triangles before optimization. The
pre-edit backups are `archive/backups/Sparcub-before-face.blend` and
`archive/backups/Sparcub-before-face-session.blend`.

Reduced the working model to 9,930 evaluated triangles across nine pieces. The
mirrored skin uses 6,286, the crown 1,214, the tail flame 668 and the unchanged
facial pieces 1,762. Compared front, rear and three-quarter views. Reopened the
file and verified all 12 toe contacts, 21 expression positions, 102 center seam
edges and 66 matching rim pairs. A temporary join produced a closed body without
self-intersections. The Mirror modifier was still live at this point. Backups are in
`archive/backups/Sparcub-before-optimization.blend` and
`archive/backups/Sparcub-before-optimization-session.blend`.

The current model has **8,488 evaluated triangles** after a second reduction.
The mirrored skin uses 5,122, the crown 1,030, the flame 574 and the facial pieces
1,762. Transferred the previous surface normals. Compared neutral silhouettes at
1,280 × 1,280 across eight azimuths at 0° and 26° elevation. Intersection over union
averaged 99.92% with a minimum of 99.82% against the 9,930-triangle version.
Reopened and verified the 21 expression positions, toe contact, live mirror seam
and temporary rim weld. Kept the prior file and session in
`archive/backups/Sparcub-9930.blend` and `archive/backups/Sparcub-9930-session.blend`.

Subsequently reshaped the head flame into a swept central curl and two shorter
points. The silhouette measurements above predate this change. The crown and
overall triangle counts stayed the same. The `HeadFlame` boolean face attribute
on `Sparcub_Crown` marks the flame for texturing. The red-orange render is a
color study. After reopening, verified the temporary rim weld, body geometry,
expression controls and toe contacts. The earlier curl is in
`archive/backups/Sparcub-before-head-flame.blend`.

Swept the head flame toward the tail in two passes, moving the highest tip back
0.09 m and then another 0.074 m. The base, height and front outline stayed fixed.
Reopened and verified the 8,488 triangles, temporary weld, mirror seam, expressions
and toe contacts. The upright and first swept versions are in
`archive/backups/Sparcub-before-sweep.blend` and `archive/backups/Sparcub-first-sweep.blend`.

On 2026-12-16, rounded the swept central flame and staggered the two shorter tips
front to back so they separate in profile. The crown still uses 1,030 triangles,
with 478 faces marked `HeadFlame`. Reopened the saved model and verified 8,488
triangles, the temporary weld, mirror seam, expression controls and toe contact.
The previous file and open session are backed up in `archive/backups/` as
`Sparcub-before-profile.blend` and `Sparcub-before-profile-session.blend`.

Smoothed the hand-sculpted crown around the flame base and forehead, preserving
the three flame tips and matching all 54 crown rim vertices to the skin again.
Verified the smooth transition in Object Mode and with a temporary weld after reopening.
The pre-smoothing sculpt is in `archive/backups/Sparcub-before-crown-smoothing.blend`.

The temporary `Crown shading preview` modifier removed the visible forehead seam
in Sculpt Mode while the crown was separate. The prior file is in
`archive/backups/Sparcub-before-shading-preview.blend`.

## Studio bindings

Current templates live under `ServerStorage.ServerAssets.Mythlings`. Dimensions are PrimaryPart X × Y × Z
in studs, rounded to three decimals. Model and mesh IDs serve different purposes.

| Asset or property | Salennu | Plipole | Sparcub |
| --- | --- | --- | --- |
| Model asset | — | 82412616144668 | 125702061327887 |
| PrimaryPart | Salennu | Plipole_Skin | Sparcub_Skin |
| Mesh | 71749755955847 | 101488596915007 | 95618830786657 |
| Color map | 85925298077007 | 125375810803950 | 84823387080865 |
| Roughness map | 93154169276908 | 71839992948014 | 125211552475926 |
| Thumbnail | Image 111265214611913 | Model thumbnail 82412616144668, 420 × 420 | Model thumbnail 125702061327887, 420 × 420 |
| Idle | 132979692396272 | 81542128163786 | 88414098505391 |
| Travel (Walking) | 128497795139195 | 95635899115807 | 137003539492005 |
| Happy | — | 139385000867883 | 79556686274187 |
| Size | 3.155 × 4.000 × 6.292 | 2.193 × 3.115 × 4.057 | 2.011 × 3.582 × 3.357 |
| Bones | 31 | 13 | 29 |
| Triangles | — | 6,696 | 8,488 |

### Salennu

Fire Common, `mythling_0001`. Before archival, verified the Studio template, both animations, textures, size
and Arena presence. The template has no Happy clip or authored Walking speed attribute.
Confirm the original Blender source and model asset ID before replacing anything. Preserve
the existing identity migration from `dragon`.

### Plipole

Water Common, `mythling_0004`. Source under iCloud Drive at
`mythic-legends-assets/water-evolution-line/water-evolution-line.blend`. Its sibling
`exports/` directory holds the rig, animations, 1024² color map, 512² roughness map and
`Plipole-Timing.json`. See the [template setup](../README.md#plipole-studio-template)
for scale, pivot, material placement and playback attributes.

| Clip | Seconds | Loops | Events at 30 fps, frame numbers |
| --- | --- | --- | --- |
| Idle | 6 | Yes | Blink 52, 148 |
| Travel | 2.4 | Yes | Takeoff 6, 30, 54 and Land 18, 42, 66 |
| Happy | 1.5 | No | Takeoff 6, 19 and Land 14, 30 and Celebrate 24 |

Verified all three uploaded clips and their markers on the imported rig. Studio playtests
covered Arena spawn, nonblocking collision settings, capture, refill, celebration, escort
movement, Inventory thumbnail loading and stand Idle. The place was saved without publishing.

### Studio cleanup in version 3632

Plipole is an unlinked Studio template. The model asset ID above identifies the source import.
The template retains all 13 bones, the controller, variants and three animation references.
Removed InitialPoses after archiving it with the Salennu and shield editor sequences in
`archive/studio-3630/` under the local Blender project root. The archive README lists the
original parents. Verified animation markers, capture, celebration, escort movement and
Arena refill after cleanup. The game was saved without publishing.

## Updating this registry

For each new binding, update the roster row and add a per-form record using the fields above.
Include the source and export locations, model and mesh IDs, texture and thumbnail references,
animation IDs, timing, attributes, dimensions, bone and triangle counts, Studio checks, date,
place version and outstanding work. Confirm values against the actual template and configuration.
Keep temporary preview IDs out of this registry and production configuration.
