# Mythling asset registry

Last checked in Mythic Legends Studio on 2026-12-31. Place ID `140508739035476`, saved
version **4115**. Active means playable in development. The Arena uses a separate wild
roster. Publication is tracked separately.

Use the [production pipeline](MYTHLING_PIPELINE.md) for new work. The source of truth for
IDs and progression is [MythlingForms.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingForms.lua).
[Mythlings.lua](../src/ReplicatedStorage/Shared/Configurations/Mythlings.lua) binds presentation
and [MythlingSpawns.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingSpawns.lua)
selects wild forms. This document records verified assets and gaps.

## Launch roster

Stage is internal. Catalogue only means no verified Studio binding is recorded here.
An em dash means unconfirmed or unassigned.

| Form ID | Element | Stage | Rarity | Name | Status |
| --- | --- | --- | --- | --- | --- |
| mythling_0001 | Fire | 1 | Common | [Sparcub](#sparcub) | Active in development. [Salennu](#salennu) archived. |
| mythling_0002 | Fire | 2 | Rare | [Flarecrest](#flarecrest) | Active in development through manual evolution from Sparcub at level 30. No wild spawns. |
| mythling_0003 | Fire | 3 | Epic | [Rahelion](#rahelion) | Catalogue only. Tripo references prepared. |
| mythling_0004 | Water | 1 | Common | [Plipole](#plipole) | Active, playtested |
| mythling_0005 | Water | 2 | Rare | — | Catalogue only |
| mythling_0006 | Water | 3 | Epic | — | Catalogue only |
| mythling_0007 | Earth | 1 | Common | [Spriglet](#spriglet) | Active, playtested |
| mythling_0008 | Earth | 2 | Rare | — | Catalogue only |
| mythling_0009 | Earth | 3 | Epic | — | Catalogue only |
| mythling_0010 | Air | 1 | Common | [Fiffi](#fiffi) | Active, playtested |
| mythling_0011 | Air | 2 | Rare | — | Catalogue only |
| mythling_0012 | Air | 3 | Epic | — | Catalogue only |
| mythling_0013 | Light | 1 | Common | [Glimpup](#glimpup) | Active, playtested |
| mythling_0014 | Light | 2 | Rare | — | Catalogue only |
| mythling_0015 | Light | 3 | Epic | — | Catalogue only |
| mythling_0016 | Dark | 1 | Common | [Mewisp](#mewisp) | Active, playtested |
| mythling_0017 | Dark | 2 | Rare | — | Catalogue only |
| mythling_0018 | Dark | 3 | Epic | — | Catalogue only |

Sparcub, Plipole, Spriglet, Fiffi, Glimpup and Mewisp each have a one-in-six chance per initial or replacement
spawn in development. Sparcub replaces Salennu under the same Fire ID.
Salennu, Stream Axolotl and Shadow Satyr were archived
as Salennu.rbxm, Axolotl.rbxm and Satyr.rbxm under the local Blender project directory
`archive/studio-3632/`. Their Inventory definitions and ownership records remain, but
Axolotl and Satyr lack stand models. The Salennu bindings below are historical.
In version 3633, all 12 initial spawns and a replacement after capture were Plipole.

**Journey home.** The six wild templates share the Arena staircase portal sequence.
Eight simultaneous staged escorts in Studio used all six forms and reached their respective
stairs at ground height. A separate contested Spriglet capture played Happy followed by
Walking. The sequence uses the existing clips, pivots and IDs.

**Elemental auras.** In Studio version 3730, the six active forms use client effects in
the Arena and on Base stands. Sparcub has flames and embers, Plipole rising bubbles,
Spriglet leaves, Fiffi wind ribbons, Glimpup gold stars and Mewisp violet wisps and orbs.
Verified all six together using stand placement and checked distance changes. An Arena
capture of Glimpup cleared the aura before the gold escort. No template or asset IDs changed.

## Production records

### Glimpup

**Current working file, 2026-12-20.** Continue from iCloud Drive at
`mythic-legends-assets/light-evolution-line/light-evolution-line.blend`.
The former iCloud file matched `archive/backups/Glimpup-before-stance.blend`
byte for byte. Preserved that version, saved the finished rig and animations
in iCloud, reopened the file and regenerated the FBXs there. The project
under `~/Developer/blender-projects/` is a fallback copy.

**Game integration, 2026-12-20.** Saved Light Common `mythling_0013` in
unpublished Studio version 3697. Roblox approved Inventory image `122040175497483`.
The transparent 512 × 512 render is in the iCloud project at
`exports/Glimpup-Thumbnail-512.png`. The portrait uses a separate smiling pose.
The source rig and animation clips are unchanged.

Three fresh Studio sessions filled 12 rings each. One included all six forms
with textured, nonblocking models playing Idle and 240-second lifetimes.
All six Inventory portraits loaded in client image labels. Glimpup's capture
took 20.08 seconds. The ring disappeared before Happy, and a new Spriglet
restored the count to 12 by the next frame. Happy played once, then Walking
played for the escort and stopped when the model reached the Base and despawned.

The captured regular copy retained prototype stand eligibility at level 1
with 0 XP. Inventory loaded the portrait in the grid and detail view.
On stand 1 the textured model idled with its pivot on the stand surface.
Inventory showed stand 1, Light Material at 0.2/min and capacity 300.
The server recorded fractional progress for `light_material`.

**Studio import, 2026-12-20.** Saved the unlinked template
`ServerStorage.ServerAssets.Mythlings.Glimpup` in unpublished version 3694.
Roblox approved model `90928460021705` and three animation assets under user
`3078413523`. The anchored, noncolliding PrimaryPart `Glimpup_Skin` uses mesh
`82715772189269`, faces −Z and pivots at ground-level Root. Rest size is
3.570 × 3.503 × 3.388 studs at scale 1 / 0.28. `Variants.regular` holds
color map `119100171817713` and roughness map `73433192116457`. Retained
105 editor values in `ServerStorage.Authoring.Mythlings.Glimpup.InitialPoses`.
Reinserting the original model requires repeating the template setup.

| Animation | Asset ID | Priority | Seconds | Loop | Attribute |
| --- | --- | --- | --- | --- | --- |
| Idle | 80394242768111 | Idle | 6 | Yes | — |
| Walking (Travel) | 104989419938459 | Movement | 2.4 | Yes | StudsPerSecond = 0.75 / 0.28 |
| Happy | 73852776609225 | Action | 1.5 | No | DurationSeconds = 1.5 |

Matched all 33 imported rest transforms to Blender. Converted the three
clips to `Glimpup-Idle.rbxmx`, `Glimpup-Travel.rbxmx` and `Glimpup-Happy.rbxmx`
with explicit markers under `exports/`. The client loaded the mesh and
both maps. Inspected textured poses from all three clips. Server playback
fired all 24 markers in order. Happy ended once and no tracks remained.
Root stayed fixed. Nine bone positions at Idle 52, Walking 5 and Happy 24
matched Blender within 0.00037 studs. Both loops matched their opening
positions within 0.00035 studs at 0.1 ms before the end. Across 3,066
sampled planted-paw points, estimated ground-height error stayed below
0.00015 studs. Removed the test clone before Arena integration.

<details>
<summary>Approved Glimpup upload operations</summary>

| Asset | Operation ID |
| --- | --- |
| Rig | `0810c6f6-b5ae-4020-bc06-22df2683e691` |
| Idle | `f5ba04d1-2c5d-47e5-8578-4d12ac8ec619` |
| Travel | `0d538402-1431-4660-bb1a-ea8a6937a867` |
| Happy | `dfa19082-8ae9-44fa-8136-8589c36b9731` |
| Inventory portrait | `1bb7a7eb-b9d8-488c-9c44-134429561340` |

</details>

**Current rig, 2026-12-20.** In `01 - Glimpup`, `Glimpup_Rig` drives a single
`Glimpup_Skin` through one Armature modifier. Both objects have identity
transforms. The iCloud file was saved in Pose Mode at frame 41 of `Glimpup_Happy`, 30 fps.
Enable Bones under Overlays to see the rig. Keep the unweighted
ground-level `Root` stationary and animate `Body`. Positive X is Glimpup's left.
The 33 bones are grouped into Core, Face, Legs, Ears and Tail. Each foreleg
has three bones, each hind leg four including the hock. Place paws manually.
Each ear uses Ear → EarMid → EarTip. The curl follows TailBase → TailMid →
TailStem → TailTip. The eyes are part of the face and move with Head.

In the Asset Shelf, use the current-file poses `Glimpup • Blink` and
`Glimpup • Smile`. Deselect all bones to apply a whole pose. Key the bones
directly and exclude these static poses from animation exports. Full blink
rotates both LidUpper bones +47° and both LidLower bones −42° on local X.
For smile amount a from 0 to 1, rotate Jaw by 28° × a and Tongue by
a × (0.282 + 0.09 × (1 − a)) radians on local X. Both are children of Head.
The original sliders and separate meshes remain in
`archive/backups/Glimpup-before-rig.blend` and `Glimpup-before-rig-session.blend`.

Reopened and verified 4,967 vertices, 9,910 triangles, unchanged UVs and
seams, both packed maps and the hidden source. All 32 deform bones carry
weights. Each vertex has one to four normalized influences, with 2,397
mirrored pairs. All 146 ground contacts remain. The rig reproduced 69
slider combinations within 0.001 mm. In 41 combined head and facial poses,
the eyelids cleared each other and the eyes, and the tongue stayed clear
of the outer skin. No body self-intersections appeared in 184 samples,
including leg sweeps from −35° to +35° with forearm −15° or shin +17°.
Both diagonal lifts kept the supporting paws planted.

See `archive/previews/Glimpup-Rig.png` and `Glimpup-Rig-Face.png`.

**Idle, 2026-12-20.** `Glimpup_Idle` loops for six seconds at 30 fps. Play
frames 0–179 and keep the matching frame 180 for export. Glimpup takes
three breaths. Each ear perks up before a turn toward that side, with the
curls following a little later. A head tilt, smile and livelier wag accompany
the first turn. Two quick sniffs follow the second. Both `Blink` action
markers fall at full closure on frames 52 and 148.

Reopened and evaluated 361 positions at half-frame intervals. Root stayed
fixed and the opening and closing bone and mesh positions matched exactly.
All 146 paw contacts moved less than 0.0005 mm. No body self-intersections,
lid collisions or tongue penetration through the outer skin were detected.
Front-view rays confirmed full eye coverage at both markers. Verified the
rest joints, mesh, weights, UVs, packed textures and both facial pose assets
were unchanged. The pre-animation file and session are in
`archive/backups/Glimpup-before-idle.blend` and `Glimpup-before-idle-session.blend`.
Verified 180 frames at 30 fps in the two-angle preview
`archive/previews/Glimpup-Idle.mp4`.

**Travel, 2026-12-20.** `Glimpup_Travel` is a stationary-root trot at 30 fps.
Play frames 0–71 and retain the matching key at 72 for export. Four 0.45 m
strides cover 1.8 m in 2.4 seconds at 1×. The left forepaw and right hindpaw
land first, then diagonal pairs alternate every nine frames. The ears lift
with each stride and the curls and tail tip follow with a delay.

The `Land` action markers are at 2, 11, 20, 29, 38, 47, 56 and 65.
`Takeoff` is at 7, 16, 25, 34, 43, 52, 61 and 70. Both eyes close at the
`Blink` marker on frame 40. At integration bind Travel to `Walking` at
Movement priority. For `Walking.StudsPerSecond`, multiply 0.75 m/s by the
verified import scale in studs per Blender metre. Recheck after retiming
or scaling.

Reopened and checked 289 quarter-frame positions. Root stayed fixed, the
first and last bone and mesh positions matched exactly and planted-paw
drift stayed below 0.0003 mm at 0.75 m/s along local −Y. A separate test
using only whole-frame keys with linear interpolation at 30 fps measured
0.33 mm maximum drift between keys. No body or lid collisions were
detected in either test. Across 240 simulated blends with Idle, the
deepest paw dip was 1.55 mm. Recheck transitions in Studio. Switching
actions reproduced all 181 Idle and 73 Travel poses exactly. Idle curves
and markers, rest joints, mesh, weights, UVs, packed maps and both facial
poses were unchanged. Backups are in `archive/backups/Glimpup-before-travel.blend`
and `Glimpup-before-travel-session.blend`.
The two-angle preview `archive/previews/Glimpup-Travel.mp4` contains 72
frames at 30 fps. The moving floor marks appear only in the preview.

**Happy, 2026-12-20.** `Glimpup_Happy` plays once over frames 0–45 at 30 fps.
A small hop leads into a higher jump. Glimpup raises both forepaws, fans
out the ears and smiles with eyes closed. The tail keeps wagging through
the landing. The `Takeoff` markers are at 6 and 19, `Land` at 14 and 30,
and `Celebrate` at the peak on frame 24. At integration use Action priority
and set `Happy.DurationSeconds` to 1.5.

Reopened and checked 181 quarter-frame positions. Root stayed fixed.
Both endpoints matched Idle frame 0 exactly. Grounded paw drift stayed
below 0.0005 mm. Front-view rays confirmed full eye closure on frames
22, 24 and 27. No body or lid collisions were detected in Happy or 160
sampled transition poses. Paw dips reached 1.46 mm from Idle to Happy
and 1.02 mm from Happy to Travel. Recheck both transitions in Studio.
Switching actions reproduced all 181 Idle, 73 Travel and 46 Happy poses
exactly. Idle and Travel curves and markers, rest joints, skin, weights,
UVs, packed textures and both facial poses were unchanged.
The pre-Happy backups are `archive/backups/Glimpup-before-happy.blend`
and `Glimpup-before-happy-session.blend`.
The two-angle preview in `archive/previews/Glimpup-Happy.mp4` contains
45 frames at 30 fps.

**Local FBX exports, 2026-12-20.** Start with `exports/Glimpup-Rig.fbx` for
the unanimated rest rig. Its Blender XYZ dimensions are 1.000 × 0.949 ×
0.981 m. Each of `Glimpup-Idle.fbx`, `Glimpup-Travel.fbx` and
`Glimpup-Happy.fbx` contains one baked 30 fps track. `Glimpup-Timing.json`
records the three durations, loop flags, 24 marker events and 0.75 m/s
Travel speed. Use it to add markers during Studio integration. All four
FBXs embed exact copies of the color and roughness PNGs stored alongside them.

Verified Plipole and Mewisp axes and units, identical bind transforms,
one 9,910-triangle mesh, one material, one UV map and 33 bones. Each vertex
has one to four normalized influences and Root has no weights. Reimported
all four FBXs separately in Blender and tested each animation on the
imported rest rig. Across 300 frame positions including the closing keys,
Root stayed fixed and the maximum vertex deviation was below 0.0013 mm.
See the Studio import above for playback and marker results.

**Sunlit Laurel textures, 2026-12-20.** Before rigging, six meshes shared one material,
`Glimpup • Sunlit Laurel`. The coat, green eyes, ivory chest and painted
laurel sprigs follow pages 1 and 3 of `references/Mythlings-Light-Lore.pdf`.
The Principled BSDF uses `//exports/Glimpup-BaseColor-1024.png` (sRGB) and
`//exports/Glimpup-Roughness-512.png` (Non-Color). Reopened and verified
both packed images against the exported PNGs. The face attribute
`PreviewMaterial` retains each mesh's original material indices.

See `archive/previews/` for `Glimpup-Sunlit-Laurel-Views.png`,
`Glimpup-Sunlit-Laurel-Expressions.png` and `Glimpup-Sunlit-Laurel-158.png`.
The untextured layout is in `archive/backups/Glimpup-before-texture.blend`.

**UV preparation, 2026-12-20.** Applied the skin and tongue mirrors and
separated each lid pair into .R and .L meshes with independent pivots.
The six meshes share one 0–1 `UVMap` with separate space for both sides.
Linear texel density is 1.45× baseline on the eyes, 1.22× on the muzzle
and 1.12× on the face and outer lids. The transparent guide is
`exports/Glimpup-UV-1024.png`. See `archive/previews/Glimpup-UV-Check.png`.

After reopening, all 9,910 triangles across 70 islands had positive UV area
and no overlaps. At 1024² the minimum island gap was 10.98 pixels and the
minimum border was 5.65 pixels. All six drivers worked. Across 69 Blink and
Smile combinations, maximum vertex displacement from the mirrored version
was below 0.001 mm. All 146 ground contacts remain. The live mirrors are in
`archive/backups/Glimpup-before-UV.blend` and `Glimpup-before-UV-session.blend`.

**Pre-rig facial controls, 2026-12-20.** In the pre-rig backup, select
`Glimpup_Skin` and open Object Properties →
Custom Properties. `Blink` and `Smile` each range from 0 to 1 and default to 0.
Set both to 1 for the happy expression. Before UV preparation, the skin, upper
and lower lids and tongue had live X mirrors and totaled 9,910 evaluated
triangles. The eye surfaces and recessed mouth lining belong to the skin.

The right lid pivot is (−0.0833585, −0.226955, 0.689) m with a
−32° Z orientation. From open to closed, turn the upper lid +47° and lower
lid −42° around local X. The jaw and tongue pivot at (0, −0.330, 0.530) m.
`Glimpup_Jaw` drove the Jaw group through a Hook before the Mirror was
applied for UV preparation.

Reopened and checked four drivers across 69 slider combinations. No
self-intersections within individual meshes, lid collisions with each other
or the eyes, or tongue penetration through the outer skin were detected.
The tongue meets the mouth lining. Across nine views full Blink covered all
66,418 visible eye samples and neutral Smile concealed the tongue. Verified
165 joined skin seam edges and all 146 original ground-contact positions.
See `archive/previews/Glimpup-Expressions.png` and the local backup
`archive/backups/Glimpup-before-face.blend`.

**Optimization, 2026-12-20.** Reduced `Glimpup_Skin` from 10,766 to 8,286
evaluated triangles, leaving 1,714 for facial details within the 10,000 target.
Transferred surface normals and retained automatic normals at the center seam.
Across 96 orthographic views at 1440 × 1440, silhouette intersection over union
against the corrected stance averaged 99.91% with a minimum of 99.88%.

Reopened and verified 2,151 editable vertices on the negative X half including
the centerline, 4,145 evaluated vertices and one closed shell with consistent
winding. No duplicate vertices, zero-area triangles or self-intersections.
The live X Mirror retains Merge and Clipping, exact symmetry and 157 joined
center edges. All 146 ground-contact positions are unchanged. All 12 toes and
four heels retain flat contact. See `archive/previews/Glimpup-Optimized.png`.
The local `archive/backups/` folder holds `Glimpup-before-optimization.blend`
and `Glimpup-before-optimization-session.blend`.

**Stance.** Closed the 31.7 mm hind-paw gap, blending the adjustment through
the legs and leveling the contact areas on all four paws. Reopened and verified
flat contact under all 12 toes and four heels, 146 vertices at Z = 0 and none
below ground. The live X Mirror retains Merge, Clipping and 157 joined center
edges. Topology is unchanged at 10,766 evaluated triangles with exact symmetry,
one closed shell and no self-intersections.

**Review and Mirror, 2026-12-20.** Light Common `mythling_0013` is in iCloud Drive
under `mythic-legends-assets/light-evolution-line/light-evolution-line.blend`,
collection `01 - Glimpup`. See pages 1 and 3 of `references/Mythlings-Light-Lore.pdf`
for the design and palette. The clay color is a viewport preview.

The Tripo import was present only in the open session. Saved it in
`archive/backups/Glimpup-Tripo-original.blend` and preserved the earlier empty
project as `archive/backups/Glimpup-before-import.blend`. On reopening, the hidden
`orange dog 3d model` matched the archived `tripo_mesh_d904ebb8` vertex positions
and face indices. The import faces −Y and measures 1.000 × 0.949 × 0.981 m in
Blender XYZ. It has 11,138 triangles across three disconnected pieces in one
mesh, one material slot and no UVs, textures, rig or actions.

Edit the negative X half of `Glimpup_Skin`. Verified the live X Mirror with
Merge and Clipping, exact symmetry, 175 joined center edges and 11,142 evaluated
triangles. No duplicate vertices, zero-area triangles or inconsistent winding.
Compare six views in `archive/previews/Glimpup-Tripo.png` and `Glimpup-Mirror.png`.

**Geometry repair, 2026-12-20.** Welded the splits beside the eyes, removed
overlapping internal faces and rebuilt the neck and tail joins with continuous
edge loops. Improved narrow faces on the front soles, hind legs and tail tip.
The backup is `archive/backups/Glimpup-before-geometry-repair.blend`.

Reopened and verified one closed, outward-facing mesh with 10,766 evaluated
triangles. All 60 open edges are resolved. No duplicate vertices, zero-area
triangles, non-manifold geometry, winding errors or self-intersections were
found. The live X Mirror retains Merge and Clipping, exact symmetry and 157
joined center edges. See `archive/previews/Glimpup-Geometry.png` for six views.
At this point both hind paws sat 31.7 mm above ground. No Studio or spawn changes.

### Mewisp

**Game integration, 2026-12-19.** Saved Dark Common `mythling_0016` in
unpublished version 3666. Roblox approved the transparent Inventory image
`109974789605166`. Both the grid and detail view loaded the portrait.
Two fresh Studio sessions filled all 12 nonblocking contests and played
Idle for all five forms. Both Mewisp captures took about 20 seconds.
The ring disappeared before Happy, then Walking played during escort.
In both runs a replacement became capturable within 0.003 seconds.
The second replacement was another Mewisp. Walking stopped and the escort
model disappeared after travel, leaving 12 active contests.

The captured copy retained its regular variant and prototype stand eligibility
at level 1 with 0 XP. Stand 1 displayed the textured model with Idle playing.
Inventory showed Dark Material at 0.2/min with a capacity of 300.
The separate canonical Dark Shrine worker test passed.

**Studio import, 2026-12-19.** Saved the unlinked template
`ServerStorage.ServerAssets.Mythlings.Mewisp` in unpublished version 3663.
Roblox approved model `78143694072315` and all three animations under user
`3078413523`. The anchored, noncolliding PrimaryPart `Mewisp_Skin` uses mesh
`72441213397013`, faces −Z and pivots at ground-level Root. Rest size is
2.693 × 3.570 × 2.872 studs at scale 1 / 0.28. `Variants.regular` holds the
imported color map `121242175195639` and roughness map `124757202010122`.
Retained 114 editor pose values in `ServerStorage.Authoring.Mythlings.Mewisp.InitialPoses`.
Reinserting the source model requires repeating the local template setup.

| Animation | Asset ID | Priority | Seconds | Loop | Attribute |
| --- | --- | --- | --- | --- | --- |
| Idle | 76655800178649 | Idle | 6 | Yes | — |
| Walking (Travel) | 132934162143233 | Movement | 2.4 | Yes | StudsPerSecond = 0.75 / 0.28 |
| Happy | 93649699648449 | Action | 1.5 | No | DurationSeconds = 1.5 |

Matched all 36 imported rest transforms to Blender. Converted the clips
with explicit markers to `Mewisp-Idle.rbxmx`, `Mewisp-Travel.rbxmx` and
`Mewisp-Happy.rbxmx` in the Dark exports folder. Inspected textured poses
in Studio and verified both maps loaded on the client. Animator playback
on a server clone fired all 24 markers in order. Root stayed fixed. Nine
sampled bone positions at Idle frame 52, Walking frame 5 and Happy frame 24
matched Blender within 0.00022 studs. Bone positions within 0.1 ms of both
loop ends matched their opening poses within 0.00024 studs. Happy ended once
and the loop tests left no tracks playing.

Across 256 transition samples, the deepest estimated dip of the 92 paw
contact points was 0.00294 studs or less, during Walking to Idle. Removed
the preview and test clones.

**Current rig, 2026-12-19.** In `dark-evolution-line.blend`, collection
`01 - Mewisp`, `Mewisp_Rig` drives one `Mewisp_Skin` through a single Armature
modifier. Both objects have identity transforms. The 36 bones are organized
into Core, Face, Legs, Ears and Tail. Keep the unweighted ground-level
`Root` stationary and animate `Body` for whole-body motion. Positive X is
Mewisp's left. The file opens on frame 0 of `Mewisp_Happy` at 30 fps.
The viewport hides the bones for playback. Enable Bones under Overlays
to pose the rig.

Each front leg has three bones. Each hind leg has four, including the hock.
The paws have no automatic ground constraint. Each ear has a base and tip.
The shared chain `TailBase` → `TailMid` → `TailStem` splits into `TailLong`
and `TailShort`, each with its own tip bone. The fork is asymmetric.

Use the current-file pose assets `Mewisp • Blink` and `Mewisp • Smile` in Pose
Mode. Keep these static poses out of animation exports. Key the bones directly.
Full blink rotates both upper lids +39° and lower lids −38° on local X.
For smile amount a from 0 to 1, rotate Jaw by 29° × a and Tongue by
a × (0.199 + 0.105 × (1 − a)) radians on local X. The eye pivots sit 21 mm
forward of the lid pivots. Tested gaze at local X 0° and ±4° with local Z 0°,
±3° and ±6° across 21 blink positions without eye-to-lid or lid-to-lid collisions.

Reopened and verified 5,005 vertices, 9,970 triangles, unchanged UVs and
seams, both packed Violet Eclipse maps and the hidden source mesh.
All 35 deform bones have weights. Each vertex has one to four normalized
influences. Verified 2,300 mirrored pairs outside the fork. All 92 ground
contacts remain in place, 23 per paw. The rig reproduced 61 facial settings
within 0.001 mm. No body self-intersections in 140 motion samples or 60
leg sweeps sampled from −35° to +35° with the forearm at −15° or shin at
+17°. Both diagonal lifts kept the supporting paws planted.

See `archive/previews/Mewisp-Rig.png` and `Mewisp-Rig-Face.png`. The separate
meshes and slider controls remain in `archive/backups/Mewisp-before-rig.blend`
and `Mewisp-before-rig-session.blend`.

**Idle, 2026-12-19.** `Mewisp_Idle` loops for six seconds at 30 fps. Play
frames 0–179 and retain the matching key at 180 for export. The eyes lead
two head turns over three breaths. The ears flick in turn and the tail
branches follow the sway with different delays. A small smile accompanies
the first blink. Both `Blink` action markers fall at full closure on frames
52 and 148. Leg rotations compensate for body movement to keep the paws
planted.

Reopened and evaluated 361 positions at half-frame intervals. Root stayed
fixed. Opening and closing bone and mesh positions matched exactly. All
92 paw contacts moved less than 0.001 mm. No body self-intersections or
lid collisions were detected. Front-view rays confirmed full eye coverage
at both markers. Verified unchanged rest joints, mesh, weights, UVs, packed
maps and both pose assets. The two-angle preview in
`archive/previews/Mewisp-Idle.mp4` contains 180 frames at 30 fps.
The prior file and live session are in
`archive/backups/Mewisp-before-idle.blend` and `Mewisp-before-idle-session.blend`.

**Travel, 2026-12-19.** `Mewisp_Travel` is a stationary-root trot at 30 fps.
Play frames 0–71 and retain frame 72 as the matching closing key. Four
0.45 m strides cover 1.8 m in 2.4 seconds. The left forepaw and right hindpaw
land first. The diagonal pairs alternate every nine frames. The ear tips and
both tail branches follow the body with different delays.

The `Land` markers are at 2, 11, 20, 29, 38, 47, 56 and 65. The `Takeoff`
markers are at 7, 16, 25, 34, 43, 52, 61 and 70. Both eyes close at the
`Blink` marker on frame 40. At integration, bind Travel to `Walking` with
Movement priority. Multiply 0.75 m/s by the verified import scale in studs
per Blender metre for `Walking.StudsPerSecond`. Recheck after scaling or retiming.

Reopened and checked 289 quarter-frame positions. Root stayed fixed and
the opening and closing poses matched exactly. At 0.75 m/s along local −Y,
planted-paw drift stayed below 0.001 mm. No body self-intersections or
lid collisions were detected. All 181 Idle and 73 Travel poses matched after
switching actions. Idle curves and markers, rig, skin, UVs, packed textures
and both facial pose assets were unchanged. Across 240 sampled blends with
Idle, the deepest paw dip was 1.79 mm. Recheck the transition in Studio.
The moving floor appears only in the verified 72-frame preview
`archive/previews/Mewisp-Travel.mp4`. The pre-Travel file and session are
in `archive/backups/Mewisp-before-travel.blend` and
`Mewisp-before-travel-session.blend`.

**Happy, 2026-12-19.** `Mewisp_Happy` plays once over frames 0–45 at 30 fps.
A small hop leads into a higher jump with raised forepaws, a closed-eye
smile and a flick of the two tail tips. The `Takeoff` markers are at 6 and
19, `Land` at 14 and 30, and `Celebrate` at the peak on frame 24. Use Action
priority and set `Happy.DurationSeconds` to 1.5 at integration.

Reopened and checked 181 quarter-frame positions. Root stayed fixed and
both endpoints matched Idle frame 0 exactly. Grounded paw drift stayed
below 0.001 mm. Front-view rays confirmed full eye closure at frames 22,
24 and 27. No body self-intersections or lid collisions appeared in Happy
or 160 sampled transition poses. Paw dips reached 1.35 mm when blending
Idle into Happy and 1.52 mm when blending Happy into Travel. Recheck the
transitions in Studio. Switching actions reproduced all 181 Idle, 73 Travel
and 46 Happy poses exactly. The original animation curves and markers,
rig, skin, UVs, packed textures and facial poses were unchanged.
The two-angle preview in `archive/previews/Mewisp-Happy.mp4` contains
45 frames at 30 fps.
The pre-Happy file and live session are in
`archive/backups/Mewisp-before-happy.blend` and `Mewisp-before-happy-session.blend`.

**Local exports, 2026-12-19.** Start with `Mewisp-Rig.fbx` in the Dark
project's `exports/` folder. It contains the unanimated rest rig. The
Blender XYZ dimensions are 0.754 × 0.804 × 1.000 m. Each of
`Mewisp-Idle.fbx`, `Mewisp-Travel.fbx` and `Mewisp-Happy.fbx` contains one
baked 30 fps track. `Mewisp-Timing.json` records the loop flags, durations,
24 marker events and 0.75 m/s Travel speed. All four FBXs embed exact copies
of `Mewisp-BaseColor-1024.png` and `Mewisp-Roughness-512.png`. The transparent
`Mewisp-Thumbnail-512.png` uses a separate smiling pose with both tail tips
visible. Checked the framing at 158 pixels.

Verified matching Plipole and Spriglet axes and units, identical bind
transforms, one 9,970-triangle mesh, one material and 36 bones. Each vertex
has one to four normalized influences and Root has no weights. Reimported
all four FBXs individually in Blender and tested each clip on the separately
imported rest rig. Across 300 animation frame positions including closing
keys, Root stayed fixed and maximum vertex deviation was below 0.001 mm.

#### Preparation history

**Review and Mirror, 2026-12-18.** Working file in iCloud Drive under
`mythic-legends-assets/dark-evolution-line/dark-evolution-line.blend`, collection
`01 - Mewisp`. The Dark project and four views in `references/Mewisp-Tripo3D/`
identify this as the working model for Dark Common (`mythling_0016`).
No game or spawn changes.

The original `references/dark-evolution-line.blend` matches
`archive/backups/Mewisp-Tripo-original.blend` byte for byte. The hidden
`orange cat 3d model` retains the original `tripo_mesh_11d52dc8` vertex positions
and face indices. The import faces −Y and measures 0.754 × 0.804 × 1.000 m
in Blender XYZ. It has 11,240 triangles, five disconnected pieces in one mesh,
one material and no UVs, textures, rig or actions.

Edit the negative X half of `Mewisp_Skin` with X Mirror, Merge and Clipping
enabled. Separated the pinched vertex beneath the nose and corrected face
winding. The asymmetric fork remains on `Mewisp_Tail`. Preserve the `TailJoin`
vertex groups on both pieces until joining. The clay color is a viewport preview.

Reopened the working file and verified exact skin symmetry, 128 joined center
edges, 11,242 evaluated triangles and no zero-area triangles. All eight rim
pairs matched exactly in a temporary weld. Compared six views in
`archive/previews/Mewisp-Tripo.png` and `archive/previews/Mewisp-Mirror.png`.

**Geometry repair, 2026-12-18.** Removed the folded shell behind the muzzle,
closed the eye sockets, eye backs and inner ear tuft bases, and improved
triangle shapes on the cheeks and paw soles. Matched the shading across all
eight tail rim pairs. The tail geometry and paw positions match the backup
in `archive/backups/Mewisp-before-geometry-repair.blend`.

Reopened and verified 11,262 evaluated triangles, exact skin symmetry and 110
joined center edges with the live X Mirror, Merge and Clipping. The only open
rims are the matching `TailJoin` loops. A temporary weld reduced the previous
164 open edges to zero. All five shells had outward normals, consistent winding
and no duplicate vertices, zero-area triangles or internal self-intersections.
Only the eyes and ear tufts intersect the head at their attachments.
See `archive/previews/Mewisp-Geometry.png` for six views.

**Stance and optimization, 2026-12-18.** Lowered the hind paws by 27.34 mm,
blended the adjustment through the legs and leveled the toe and heel contact
areas on all four paws. Reduced the evaluated mesh from 11,262 to 8,582
triangles including the separate fork. Compared the optimized silhouette
with the corrected stance across 96 orthographic views at 1280 × 1280.
Intersection over union averaged 99.89% with a minimum of 99.85%.

Reopened the saved file and confirmed all 92 ground-contact vertices stayed
in place, including contact under each of the 12 toes and four heels. No
vertices fall below Z = 0. Verified the live X Mirror, 110 joined center
edges, exact symmetry and eight matching tail rim positions and normals.
The temporary tail weld again produced five closed shells with consistent
winding and no self-intersections within any shell. Only the eyes and inner
ear tufts intersect the head. Weld the tail when finalizing the skin.

The backups are `archive/backups/Mewisp-before-stance.blend` and
`archive/backups/Mewisp-before-optimization.blend`. Compare the six views in
`archive/previews/Mewisp-Stance.png` and `archive/previews/Mewisp-Optimized.png`.

**Facial controls, 2026-12-18.** Select `Mewisp_Skin` and open Object Properties →
Custom Properties. Set `Blink` and `Smile` independently from 0 to 1. Both default
to zero. The five visible meshes total 9,970 evaluated triangles. The skin,
upper and lower lids and tongue retain live X mirrors. The eye shells and
recessed mouth lining belong to the skin. Colors are viewport previews.

Preserve the editable lid pivot at (−0.066234, −0.172044, 0.594) m and the
−32° Z orientation. From open to closed, rotate the upper lid +39° and lower
lid −38° around local X. The jaw and tongue pivot at (0, −0.28, 0.48) m.
The `Mewisp_Jaw` Hook acts on the Jaw group before the Mirror. For Smile amount
a, use local X rotation 29° × a on the jaw and a × (0.199 + 0.105 × (1 − a))
radians on the tongue. Transfer these preview controls to bones during rigging.

Reopened and checked 61 slider combinations. No eye-to-lid or lid-to-lid
collisions, tongue penetration through the outer skin or self-intersections
within individual shells were detected. The tongue meets the recessed lining.
Across eight views, full Blink covered all 24,804 sampled visible eye points
and zero Smile concealed the tongue. Verified 116 joined skin seam edges,
the temporary tail weld and all 12 toe contacts. See
`archive/previews/Mewisp-Expressions.png` and the pre-edit backup
`archive/backups/Mewisp-before-face.blend`.

**UV preparation, 2026-12-18.** Applied the skin and tongue mirrors, welded
the eight matching tail pairs into `Mewisp_Skin` and separated the upper and
lower lids into .L and .R meshes with independent pivots. The `TailFork`
face attribute marks the original fork. All six meshes share one 0–1 layout
named `UVMap` with distinct space for both sides. Linear texel density is
1.45× baseline on the eye fronts, 1.22× on the muzzle and 1.12× on the face
and outer lids. The UV pass retained the preview materials.

Reopened and verified all 9,970 triangles across 73 islands with no flips
or overlaps. At 1024², the minimum island gap is 10.86 pixels and the tile
border is at least 5.22 pixels. All six drivers remain active. Across 61
Blink and Smile combinations, maximum vertex displacement from the mirrored
version was below 0.001 mm. The 92 ground-contact vertices remain in place.

The transparent guide is `exports/Mewisp-UV-1024.png`. See
`archive/previews/Mewisp-UV-Check.png` for the temporary checker.
The live mirrors remain in `archive/backups/Mewisp-before-UV.blend` and
`archive/backups/Mewisp-before-UV-session.blend`.

**Violet Eclipse textures, 2026-12-19.** All six working meshes share
`Mewisp • Violet Eclipse`. Use the Common illustration on page 1 of
`references/Mythlings-Dark-Lore.pdf` for color and markings. Mewisp has a
dark plum coat and paws, violet cheek tufts, lavender inner ears, a pale
muzzle, amber eyes and two violet tail tips. The forehead crescent and
pointed gold chest marking are painted into the texture. The back follows
the plain dark coat visible in the illustration.

The Principled BSDF uses `//exports/Mewisp-BaseColor-1024.png` (sRGB) and
`//exports/Mewisp-Roughness-512.png` (Non-Color). Reopened the file and verified
both packed images against the PNGs byte for byte. The `Region_` face attributes
match the prior material assignments. The original and working geometry,
9,970 working triangles, UVs, seams and 92 ground contacts are unchanged.
All six drivers passed checks across 61 Blink and Smile combinations.

See `archive/previews/` for `Mewisp-Violet-Eclipse.png`,
`Mewisp-Violet-Eclipse-Views.png` and `Mewisp-Violet-Eclipse-158.png`.
The earlier Moonlit Indigo proposal and both original PNGs are preserved
in `archive/backups/Mewisp-Moonlit-Indigo/`.
The latest pre-texture file and live session are in `archive/backups/` as
`Mewisp-before-texture-20261219.blend` and `Mewisp-before-texture-session.blend`.

### Fiffi

**Game integration, 2026-12-18.** Saved unpublished version 3658 with
Air Common `mythling_0010` bound to Fiffi.
A fresh server filled 12 nonblocking contests with five Fiffis, three Sparcubs,
one Plipole and three Spriglets. Verified Idle and a 20-second capture. The
ring disappeared before Happy and the Walking escort. The replacement took
under 0.002 seconds in that run. The captured copy entered Inventory at
level 1 with 0 XP. Its regular surface and Idle played on stand 1.
Inventory displayed Air Material at 0.2/min with capacity 300. Prototype
captures retain stand placement. The separate canonical Air Shrine worker
test also passed.

**Studio import, 2026-12-18.** Saved the unlinked template
`ServerStorage.ServerAssets.Mythlings.Fiffi` in unpublished version 3656.
The source model is `85719309337351`. Retained InitialPoses and all 43 bones.
The anchored, noncolliding PrimaryPart `Fiffi_Skin` uses mesh `102385173669720`,
faces −Z and pivots at Root. Rest size is 2.687 × 3.570 × 1.317 studs at scale
1 / 0.28. `Variants.regular` holds color map `130775147567232` and roughness
map `95014339920367`. Re-inserting the source model requires repeating local
setup.

| Animation | Asset ID | Priority | Seconds | Loop | Attribute |
| --- | --- | --- | --- | --- | --- |
| Idle | 138177960497727 | Idle | 6 | Yes | — |
| Walking (Travel) | 121113639365547 | Movement | 2.4 | Yes | StudsPerSecond = 0.75 / 0.28 |
| Happy | 123319733467902 | Action | 1.5 | No | DurationSeconds = 1.5 |

Compared all 43 imported rest transforms with Blender and converted the clips
to `Fiffi-Idle.rbxmx`, `Fiffi-Travel.rbxmx` and `Fiffi-Happy.rbxmx` in the Air
exports folder. Verified the textured poses in Studio and played all three
approved assets through Animator on a server clone. All 11 marker callbacks
fired in order. Root stayed fixed and sampled bone positions at Idle frame 52,
Travel frame 5 and Happy frame 24 matched Blender within 0.001 studs. Removed
temporary clones before saving.

**Current rig, 2026-12-18.** The Air project opens at frame 0 of `Fiffi_Happy`.
Frame 0 of `Fiffi_Idle` recalls the Morning Sky pose. The straight mesh remains
the rest pose. `Fiffi_Rig` drives one
`Fiffi_Skin` mesh with one material, 5,138 vertices and 9,972 triangles.
The Core, Face, Plumes and Tail collections hold 43 bones, 42 weighted.
Keep the unweighted ground Root stationary. Body controls floating motion.
Each of the six plumes has a base and tip. Positive X is Fiffi's left.

The connected chain `Tail01` through `Tail20` shortens toward the tip.
Ten additional 16-vertex rings support the inner coil. The tail uses rotations
alone, with the blue underside following the inside of the curl. Keep the
Head translation as well as the rotations when animating the revised neck.
Use the current-file pose assets `Fiffi • Morning Sky`, `Fiffi • Blink`
and `Fiffi • Smile` in Pose Mode. These are static poses.
Animate the bones directly and keep the poses out of clip exports.
The old sliders and six meshes remain in `archive/backups/Fiffi-before-rig.blend`
and `Fiffi-before-rig-session.blend`.

Reopened and verified the saved pose, identity transforms, mirrored weights
with one to four normalized influences, both packed textures and 39 UV
islands without overlaps or flips. The updated guide is
`exports/Fiffi-Rig-UV-1024.png`. Facial deviation from the pre-rig version
was below 0.001 mm across 45 settings. No body self-intersections or
lid-to-eye, lid-to-lid or plume-to-plume collisions in 65 curl samples
and 18 combined motion tests. See `archive/previews/Fiffi-Rig.png` and
`archive/previews/Fiffi-Curl-Test.mp4` (108 frames at 30 fps).

**Neck revision, 2026-12-18.** Reshaped the transition beneath the jaw,
blended the Head, Body and upper tail weights, and tapered the blue markings.
Updated the Morning Sky pose asset to bring the head forward and lift it into
the curve. The rig retains its straight rest pose. Reopened and verified exact
pose recall, unchanged UVs and topology, mirrored normalized weights and both
packed maps. No self-intersections detected in 65 curl positions or 27 combined
head and facial poses. The current previews are `archive/previews/Fiffi-Serpentine.png`
and `Fiffi-Serpentine-Test.mp4` (108 frames at 30 fps). The earlier rig previews
predate this change. The previous project, open session and color map are in
`archive/backups/` with the prefix `Fiffi-before-neck`.

**Idle, 2026-12-18.** The action `Fiffi_Idle` loops for six seconds at
30 fps. Play frames 0–179 and retain the matching key at 180 for export.
Body rises and settles twice while the neck follows three breaths. The eyes
lead two head turns, the plumes flutter in succession and the tail spiral
tightens and releases. The two `Blink` action markers are at full closure
on frames 52 and 148.

Reopened and checked 361 half-frame positions. Root stayed fixed and the
opening and closing bone and mesh positions matched exactly. No body
self-intersections or lid-to-eye, lid-to-lid or plume-to-plume collisions
were detected. Front-view rays confirmed both eyes were covered at the two
markers. Verified the original mesh, weights, UVs, packed maps and three
pose assets were unchanged. Verified the 180-frame preview at 30 fps in
`archive/previews/Fiffi-Idle.mp4`. Pre-Idle backups are in `archive/backups/`
as `Fiffi-before-idle.blend` and `Fiffi-before-idle-session.blend`.

**Travel, 2026-12-18.** `Fiffi_Travel` loops over 2.4 seconds at 30 fps.
Play frames 0–71 and retain the matching key at 72 for export. Three swimming
strokes run from the neck through the curled tail. The plumes sweep back and
their tips follow. Action markers are `Stroke` at 5, 29 and 53 and `Blink` at 42.
The preview assumes 1.8 m of forward travel along local −Y per loop. Fiffi
stays airborne throughout. At integration, bind to `Walking` at Movement
priority. For `Walking.StudsPerSecond`, multiply 0.75 m/s by the verified
import scale in studs per Blender metre. Recheck after scaling or retiming.

Reopened and checked 289 quarter-frame samples and 240 blends with Idle.
Root stayed fixed, the opening and closing poses matched exactly and no body
self-intersections or collisions between lids, eyes or plumes were detected.
Both eyes were covered at frame 42. All 181 Idle and 73 Travel poses matched
after switching actions. Idle curves and markers, mesh, weights, UVs, packed
maps and the three pose assets were unchanged. The moving floor appears
only in the verified 72-frame preview `archive/previews/Fiffi-Travel.mp4`.
Recovery files are in
`archive/backups/` as `Fiffi-before-travel.blend` and `Fiffi-before-travel-session.blend`.

**Happy, 2026-12-18.** `Fiffi_Happy` plays once over frames 0–45 at 30 fps.
A small lift leads into a higher flourish with fanned plumes, closed eyes,
an open smile and a loosening tail spiral. The `Takeoff` markers at 6 and 19
and `Land` markers at 14 and 30 track the two lifts while Fiffi stays airborne.
`Celebrate` marks the highest point at frame 24. Use Action priority and
`Happy.DurationSeconds` of 1.5 during integration.

Reopened and checked 181 quarter-frame samples and 160 blended poses from
Idle into Happy and Happy into Travel. Root stayed fixed. Both endpoints
matched Idle frame 0 exactly. No body self-intersections or collisions
between lids, eyes or plumes were detected. Front-view rays confirmed full
eye closure at frames 22, 24 and 28. Switching actions reproduced every
sampled frame. Idle and Travel curves and markers, mesh, weights, UVs, packed
maps and pose assets were unchanged. Verified the 45-frame preview at 30 fps
in `archive/previews/Fiffi-Happy.mp4`. The backups are in `archive/backups/`
as `Fiffi-before-happy.blend` and `Fiffi-before-happy-session.blend`.

**Local exports, 2026-12-18.** The Air project's `exports/` folder contains
`Fiffi-Rig.fbx` in the straight rest pose without animation, plus
`Fiffi-Idle.fbx`, `Fiffi-Travel.fbx` and `Fiffi-Happy.fbx` with one baked
30 fps track each. `Fiffi-Timing.json` records loop flags, durations, all
11 marker events and the 0.75 m/s Travel speed. Both embedded textures
matched `Fiffi-BaseColor-1024.png` and `Fiffi-Roughness-512.png` byte for
byte in all four files. Rest dimensions in Blender XYZ are
0.752 × 0.369 × 1.000 m.

Verified Plipole and Spriglet axes and units, one 9,972-triangle mesh,
one material, 43 bones, identical bind transforms and normalized weights
with no Root influence. Reimported each FBX in isolation and tested all
three clips on the separately imported rest rig. Across 300 frame positions
including the closing keys, Root stayed fixed and maximum vertex deviation
from the Blender source was below 0.001 mm.

#### Preparation history

**Review and Mirror, 2026-12-18.** Saved the Air project in iCloud Drive under
`mythic-legends-assets/air-evolution-line/air-evolution-line.blend`. The working
collection is `01 - Fiffi`. The Morning Sky guide identifies Fiffi as Air
Common (`mythling_0010`). No Studio binding or spawn change.

The imported `tripo_mesh_d71ba685` has 10,614 triangles across 11 disconnected
pieces in one mesh, one material slot and no UVs, textures, rig or actions.
It faces −Y and measures 0.752 × 0.369 × 1.000 m in Blender XYZ. The tip rests
at Z = 0. Preserved the unsaved import in `archive/backups/Fiffi-Tripo-original.blend`.
After reopening both files, the hidden source matched the backup vertex positions
and face indices. The earlier file under `references/` is unchanged.

Edit the negative X half of `Fiffi_Skin`. The live X Mirror uses Merge and
Clipping. Used the side without the zero-area cheek face, omitted the two
overlapping patches on one eye and narrowed the hidden eye backs to clear
the center plane. Reopened and verified exact symmetry, 142 joined center
edges, unchanged dimensions and 10,572 evaluated triangles with no duplicate
vertices or zero-area faces. Compare front, side, rear, three-quarter and
underside views in `archive/previews/Fiffi-Tripo.png` and `Fiffi-Mirror.png`.

**Geometry repair, 2026-12-18.** Rebuilt the folded pocket behind the smile as
a shallow crease. Capped both eye backs and all six fin bases, closing 224 open
edges. Adjusted the roots so adjacent fins clear one another at rest. The eyes
and fins remain separate closed shells seated inside the head.

Reopened and verified nine closed shells, exact symmetry and 131 joined center
edges with the X Mirror, Merge and Clipping still active on the negative X half.
The evaluated mesh has 10,386 triangles with consistent winding, no duplicate
vertices, zero-area triangles or self-intersections within any shell. Only the
eye and fin attachments intersect the head. Check fin clearance again in motion.
Allow room for facial geometry during optimization.

The previous file and session are in `archive/backups/` as
`Fiffi-before-geometry-repair.blend` and `Fiffi-before-geometry-repair-session.blend`.
See `archive/previews/Fiffi-Geometry.png`, `Fiffi-Smile-before.png` and
`Fiffi-Smile-repaired.png` for the five views and smile comparison.

**Optimization, 2026-12-18.** Reduced `Fiffi_Skin` from 10,386 to 7,982
evaluated triangles. This leaves 2,018 triangles for eyelids and mouth geometry
within the 10,000-triangle target. Preserved the smile, nostrils, visible eye
surfaces and tapered tail. Transferred surface normals on the reduced regions
and kept automatic normals at the mirror seam. Across 84 orthographic views at
1,440 × 1,440, silhouette overlap averaged 99.93% with a minimum of 99.91%.

Reopened and verified 2,070 editable vertices on the negative X half including
the centerline, 4,009 evaluated vertices, exact symmetry and 131 joined seam
edges. The X Mirror retains Merge and Clipping. All nine shells remain closed
with consistent winding, no duplicate vertices, degenerate triangles or internal
self-intersections. Only the eye and fin attachments intersect the head at rest.
Facial motion and fin clearance during animation remain untested.
See `archive/previews/Fiffi-Optimized.png`. Backups are in `archive/backups/`
as `Fiffi-before-optimization.blend` and `Fiffi-before-optimization-session.blend`.

**Facial controls, 2026-12-18.** Select `Fiffi_Skin` and open Object Properties →
Custom Properties. Set `Blink` and `Smile` independently from 0 to 1. Both
default to 0. Four visible meshes total 9,652 evaluated triangles. The skin,
upper and lower lids and tongue retain live X mirrors. The recessed lining is
part of the skin. Colors are viewport previews.

For the rig, retain the lid pivots and local axes. The editable eye pivot
is (−0.0648, −0.0452, 0.8148) m with −30° Z rotation. From open to closed
the upper lid rotates +58° and the lower lid −44° about local X. The
`Fiffi_Jaw` Hook acts on the Jaw group before the Mirror. For Smile amount
a, use X rotation 27° × a on the jaw and a × (0.265 + 0.20 × (1 − a))
radians on the tongue. Transfer these controls to bones before export.

Reopened and tested 45 slider combinations. Verified 136 joined skin seam
edges, no skin self-intersections within individual shells, no lid collisions
with the eyes or each other and no tongue penetration through the outer skin.
Full blink covered every sampled eye point across eight views. The tongue
remained hidden at neutral in four views. See `archive/previews/Fiffi-Expressions.png`.
The previous file and session are in `archive/backups/` as
`Fiffi-before-face.blend` and `Fiffi-before-face-session.blend`.

**UV preparation, 2026-12-18.** Applied the skin and tongue mirrors and
separated the upper and lower lids into .L and .R meshes with independent
pivots. All six meshes share one 0–1 layout named `UVMap` with distinct
space for both sides. The eye fronts use 1.45× the baseline linear texel
density. The tail seam runs down the back. The transparent 1024² guide is
`exports/Fiffi-UV-1024.png`. See `archive/previews/Fiffi-UV-Check.png` for
the temporary checker. The saved project retains its preview materials.

Reopened and verified all 9,652 triangles across 39 islands with no flips
or overlaps. At 1024² the minimum island gap is 10.26 pixels and the tile
border is at least 5.12 pixels. All six drivers remain active. Across 45
Blink and Smile combinations, maximum vertex displacement from the mirrored
version was below 0.001 mm. The live mirrors remain in `archive/backups/`
in `Fiffi-before-UV.blend` and `Fiffi-before-UV-session.blend`.

**Morning Sky textures, 2026-12-18.** All six working meshes share the
`Fiffi • Morning Sky` material. The supplied `Air-Morning-Sky-Materials.pdf`
pages 1–2 informed the ten swatches and roughness values. The six Breeze
blue plumes each have one Dawn peach band and a blue tip. Current blue
covers the mask, lids, belly and stepped back markings. The pearl eyes have
Deep sky irises and Ink pupils. Catchlights come from the scene lights.
The tail remains straight for rigging. Check the stripe and steps again
when posing the curl shown in the reference.

The Principled BSDF uses `//exports/Fiffi-BaseColor-1024.png` (sRGB) and
`//exports/Fiffi-Roughness-512.png` (Non-Color). The original material
selections are stored as `Region_` face attributes. Reopened and confirmed
that both packed images matched their PNGs byte for byte. Verified all
9,652 triangles, the unchanged UV layout and 45 Blink and Smile combinations.
See `archive/previews/` for `Fiffi-Morning-Sky.png`, `Fiffi-Morning-Sky-Views.png`
and `Fiffi-Morning-Sky-158.png`. The prior file and session are in
`archive/backups/Fiffi-before-texture.blend` and
`archive/backups/Fiffi-before-texture-session.blend`.

### Spriglet

**Game integration, 2026-12-17.** Saved unpublished version 3650. Bound Earth
Common `mythling_0007` to Spriglet in Inventory and the active Arena pool.
At that point each initial or replacement spawn drew from three Commons
with equal probability. A fresh Studio server filled 12 contests with three
Spriglets, two Sparcubs and seven Plipoles. Verified nonblocking models,
Spriglet Idle, capture, Happy, walking escort and cleanup. The server restored
12 contests in under 0.001 seconds in this run with no deadline misses.
Inventory displayed Spriglet, Earth Material at 0.2/min and capacity 300.
Verified placement on stand 1, the regular surface and Idle playback.
The original model thumbnail showed the rear of the model. The front-facing
render is available locally at `exports/Spriglet-Thumbnail-512.png`.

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

### Rahelion

**Tripo references, 2027-01-01.** The four `Rahelion-Neutral-*.png` files in
`fire-evolution-line/references/Rahelion-Neutral-Clay/` show one untextured
terracotta pose based on `Mythlings-Fire-Field-Guide.pdf`. Front and Back are
2304 × 1536. Left and Right are 1920 × 1536 and follow the direction of the beak.
Verified matching scale, paw height and silhouettes across opposing views.
The rear shapes are an interpretation of the guide's single angle.
No Tripo model or Studio binding was created.

### Flarecrest

**Game integration, 2026-12-31.** Saved as unpublished Studio version **4115**.
`ServerStorage.ServerAssets.Mythlings.Flarecrest` is the runtime template for
`mythling_0002`. The linked original and its 108 pose values remain in Authoring.
The runtime copy has 34 bones, the regular material and all three clips. It omits
the package link and `InitialPoses`. The six Common Arena choices are unchanged.

With Studio samples enabled, start Play and select **Inventory → Mythlings → Sparcub
→ Evolve**. The sample starts at level 30. In a separate check on the mock profile,
the server rejected a level-29 request with `LevelTooLow`. Inventory showed the level-30
requirement and disabled the action. After Shrine work raised Sparcub to level 30,
the player still had to confirm evolution. Both Flarecrest portraits loaded.

The same owned ID, acquisition time, level, fractional XP and Fire Shrine slot survived
the change. The existing pad switched to one nonblocking Flarecrest playing Idle.
Yield rose from 15.48 to 23.22 Fire Materials per hour. Measured the new rate and
1 XP per second, unassigned the worker, canceled the 100 Gold sale preview, reassigned
it and collected one Fire Material. Replaying the original request left the revision
unchanged. The next Fire form remained unavailable.

Tested the runtime copy separately in Play. Idle and Walking looped, Happy finished
once and all 32 animation markers fired with Root stationary. Studio screenshots in
the Fire project's `archive/previews/` are `Flarecrest-Studio-Evolution-20261231.jpg`,
`Flarecrest-Studio-Evolved-Inventory-20261231.jpg` and
`Flarecrest-Studio-Evolved-Fire-Shrine-20261231.jpg`.

**Inventory portrait, 2026-12-31.** Roblox approved Image
`139216530449371` under user `3078413523` in upload operation
`edc4c108-b218-4da4-934f-c62f129ce931`. The fire project's
`exports/Flarecrest-Thumbnail-512.png` is a transparent 512 × 512 RGBA render.
The isolated pose starts from Idle frame 2, with the chin raised and the
tail flame separated from the crest. The packed render scene is in
`archive/backups/Flarecrest-portrait-20261231.blend`. The main Blender
project, mesh, textures and approved actions are unchanged.

Checked the silhouette and transparency with 25 pixels of clearance above
and below. Compared all seven portraits at 77 and 62 pixels on dark backgrounds
in `archive/previews/Flarecrest-Inventory-Comparison-20261231.png`.

In Studio Play, passed the uploaded image ID directly to the game's
thumbnail renderer on temporary Inventory components. Preloading succeeded
and all five Flarecrest labels reported loaded with Fit scaling. Checked
the desktop detail, both phone layouts (84 and 62 pixels wide) and two
92-pixel grid cells beside Sparcub. The level badge overlaps the edge
of one front paw at level 1 and covers more of that paw at level 100.
The face, crest and tail flame remain visible. See
`archive/previews/Flarecrest-Studio-Inventory-Badges-20261231.jpg`.
Removed the test UI and returned to Edit mode. No runtime binding,
player data change, place save or game publication for this upload.

**Studio review, 2026-12-31.** Roblox approved four uploads under user
`3078413523`. Studio saved the linked model at
`ServerStorage.Authoring.Mythlings.Flarecrest` in unpublished version **4114**.
This is a review copy. Runtime bindings, evolution availability and Arena
spawns are unchanged.

| Asset | Roblox ID | Priority | Upload operation |
| --- | --- | --- | --- |
| Model | `72158414359508` | — | `c727b5eb-e7d5-4332-8c9c-ff4b2c96e192` |
| Idle | `113601385018341` | Idle | `ddb19dcb-f56a-4215-aa72-afe7b056a190` |
| Walking (Travel) | `93285978340025` | Movement | `da3fe480-77c0-40f9-acd8-fd7abce90b2c` |
| Happy | `130853846546184` | Action | `5dead19d-8284-46b0-ad65-3ab9ad2a3663` |

The anchored, nonblocking PrimaryPart `Flarecrest_Skin` uses mesh
`115621825049032` and faces −Z with its ground pivot at Root. The rest
size is 2.096 × 3.005 × 3.656 studs at scale 1 / 0.28.
`Variants.regular` holds color map `140407223453329` and roughness map
`119261253465357`. The editor folder `InitialPoses` retains 108 values.
Keep it in Authoring when preparing a runtime copy. Reinserting or updating
the original package can replace the local pivot, scale, material and
animation setup.

Matched all 34 imported rest transforms to Blender before converting the
approved clips to `Flarecrest-Idle.rbxmx`, `Flarecrest-Travel.rbxmx` and
`Flarecrest-Happy.rbxmx` under `exports/`. The animations use the imported
bone hierarchy and explicit KeyframeMarkers. `Walking.StudsPerSecond` is
0.405 / 0.28 and `Happy.DurationSeconds` is 1.5.

Studio Play loaded the mesh, both maps, all three clips and the 420 × 420
model thumbnail. Server Animator playback fired all 32 events in order,
including Blink and Takeoff together. Both loops wrapped, Happy ended once,
Root stayed fixed and no tracks remained after cleanup. Across 13 sampled
poses, all 442 bone positions matched Blender within 0.00033 studs.
Both loops matched the opening pose within 0.00039 studs at 0.1 ms before
the end. Across 22,878 planted sole samples, estimated ground error was
below 0.00019 studs and slip was below 0.0004 studs.

On a temporary clone, `ClaimEscort` completed a 21-stud route with Happy
and Walking, using the configured 4 studs/s and a peak track speed of
2.7654×. Three test clones played Idle on the configured Fire Shrine
perches. Removed all test instances. No player assignments, live Arena
capture, inventory integration or game publication took place.
See `archive/previews/Flarecrest-Studio-20261231.mp4` for playback at the
authored speed and `Flarecrest-Studio-Fire-Shrine-20261231.jpg` in the same
folder for the placement check.

**Approved local exports, 2026-12-31.** The fire project's `exports/` folder
contains `Flarecrest-Rig.fbx` in the unanimated rest pose and one baked
30 fps take each in `Flarecrest-Idle.fbx`, `Flarecrest-Travel.fbx` and
`Flarecrest-Happy.fbx`. Each FBX embeds the exact bytes of
`Flarecrest-BaseColor-1024.png` and `Flarecrest-Roughness-512.png`.
`Flarecrest-Timing.json` records all 32 events, including both `Blink` and
`Takeoff` at Travel frame 40. The seven files also match the contents of
`archive/Flarecrest-Roblox-20261231.zip`.

| Clip | Studio slot | Duration | Playback |
| --- | --- | --- | --- |
| Idle | Idle | 6 s | Loop |
| Travel | Walking | 2.4 s | Loop in place, 0.405 m/s at source scale |
| Happy | Happy | 1.5 s | Play once |

The export copy uses the approved triangle layout, UVs and normals and
omits the clay preview colors. Verified one `Flarecrest_Skin` mesh with
4,494 vertices, 8,984 triangles and one material. All four files match
Plipole's axes and units and share the same 34-bone hierarchy, bind
transforms and normalized weights. Each vertex has one to four influences.
Root has no skin weights.

Reimported the FBXs separately with both Blender 5.2.2 importers. Each
clip also played on the independently imported rest rig without edits.
Across all 300 samples including closing keys, Root stayed fixed and
maximum vertex deviation from the approved poses was below 0.001 mm.
Verified all 297 frames of `archive/previews/Flarecrest-FBX-Review-20261231.mp4`.
It shows the three reimported clips on the separate rig at normal speed,
omitting the duplicate closing frames. The walk plays in place.
The export left the source scene and review copies unchanged.

**Approved Happy, 2026-12-31.** `Flarecrest_Happy` plays once over
frames 0–45 at 30 fps. A small hop leads into a higher leap with raised
forepaws, closed eyes and an open beak. The legs bend on landing and
the crest and flame settle last. Markers are `Takeoff` at 6 and 19,
`Land` at 14 and 30, and `Celebrate` at 24. Use Action priority and set
`Happy.DurationSeconds` to 1.5 when integrating.

Reloaded `archive/backups/Flarecrest-happy-review-20261231.blend`.
All 181 quarter-frame samples matched the tested bone matrices and mesh
positions. Root stayed fixed and both endpoints matched Idle frame 0.
All 93 sole contacts stayed within 0.001 mm of their planted positions
on the ground. No intersections, flipped faces or degenerate triangles
were detected. Checked 160 blends with Idle and Travel. No intersections
or flipped faces occurred. The largest ground penetration during a blend
was 0.93 mm or less.

The review copy adds neutral Jaw keys to Idle and Travel so switching
directly from the celebration peak closes the beak. All prior curves
and markers are intact. Rechecked 361 Idle samples and 289 Travel samples
against the approved animations. All mesh positions matched exactly.
Verified all 126 frames of `archive/previews/Flarecrest-Happy-20261231.mp4`.
The video shows the one-shot at normal speed from two angles, with brief
holds between shots. The holds are only in the preview.
The main file on disk and the earlier review copies are unchanged.
No export, upload, Studio integration or publication.

**Approved walk, 2026-12-31.** `Flarecrest_Travel` is a four-beat
walk at 30 fps. Play 0–71 and keep the identical closing key at 72.
Three 0.324 m strides cover 0.972 m in 2.4 seconds. Root stays fixed.
For the eventual `Walking` slot at Movement priority, set
`Walking.StudsPerSecond` to 0.405 times the verified imported studs per
Blender metre. Recheck at escort speed after import.

The right forepaw lands at frame 2, left hind at 8, left fore at 14 and
right hind at 20. Repeat every 24 frames. Each paw stays down for 14
frames. The action marks `Land` every six frames from 2–68 and `Takeoff`
every six frames from 4–70. Frame 40 also has a `Blink` marker.

Reloaded `archive/backups/Flarecrest-travel-review-20261231.blend`.
All 289 quarter-frame samples matched the tested rig and mesh. Two or
three paws supported the body throughout. With forward movement along
local −Y, planted contact drift was below 0.001 mm at whole frames and
0.019 mm between them. No self-intersections, flipped triangles or
degenerate faces were detected. All 181 Idle poses matched after switching
back. The main file on disk, rig, skin and packed maps are unchanged.
Verified all 216 frames of `archive/previews/Flarecrest-Travel-20261231.mp4`
at 30 fps. The preview repeats the cycle three times. Only the preview
adds the forward translation, tracking camera and floor guides.

For a return to Idle, blend at the loop boundary. In 192 sampled pose
blends, entry and the matched return stayed within 0.3 mm of the floor.
Blending straight to Idle from an arbitrary stride phase can lower a paw
by up to 20.1 mm below the floor in these tests. Verify transitions in
Studio before activation. No Happy action, export, upload or Studio changes.

**Approved Idle, 2026-12-31.** `Flarecrest_Idle` starts and
ends in the approved staggered stance. Play frames 0–179 at 30 fps for
the six-second loop. Keep the matching key at 180. The three breaths
peak at frames 17, 73 and 139. Flarecrest turns its head and lifts its
chin slightly, with follow-through in the crest and tail. The flame
stays clear of the crest from the front. The `Blink` markers remain at
52 and 148. The leg bends follow the shoulders and hips while all four
paws stay planted.

Reloaded the rig, mesh and action from
`archive/backups/Flarecrest-idle-standing-review-20261231.blend`.
All 181 keyed poses and 180 intermediate half frames reproduced the
tested bone matrices and vertex positions exactly. Root stayed fixed.
Maximum drift across 93 sole contacts was below 0.001 mm. No
intersections, flipped faces or degenerate triangles were detected.
The 34-bone rest pose, weights, 8,984 triangles, UVs and packed textures
are unchanged. The main file on disk and the earlier idle copy are intact.
Verified all 180 distinct frames of the 30 fps preview and the loop
boundary in `archive/previews/Flarecrest-Idle-Standing-20261231.mp4`.
No Travel, Happy, export, Studio import or publication.

**Approved standing pose, 2026-12-31.** The static pose in
`archive/backups/Flarecrest-standing-pose-review-20261231.blend` uses the
field guide's staggered stance with a smaller forward lean. The right
forepaw reaches forward, the left hind paw steps back and the elbows
and hocks flex. The head reaches forward and the tail curves upward.
See `Flarecrest-Standing-Comparison-20261231.png` (original left, revised
right) and `Flarecrest-Standing-Views-20261231.png` in `archive/previews/`.

Reloaded the review mesh and rig. The vertex positions matched the live
pose exactly. All 93 paw contacts were within 0.001 mm of the floor.
Root stayed at the origin. The 8,984 triangles had no intersections,
flipped faces or zero-area faces. The posed bounds were 0.597 × 1.050 ×
0.843 m. The 34-bone rest pose, mesh, UVs, weights and packed textures
are unchanged. The main file on disk is unchanged.

The standing pose copy has no active action. It preserves the earlier
idle draft with 22,987 keys and both blink markers.

**Idle draft paused for pose review, 2026-12-30.** `Flarecrest_Idle` runs for six seconds
at 30 fps on `Flarecrest_Rig`. Play frames 0–179 in Blender. Retain the
matching closing key at frame 180. Three breaths vary in depth and timing.
Flarecrest glances to the side, raises its chin and settles. The crest
follows the head turn and the tail moves through the flame tip. The two
`Blink` action markers are at frames 52 and 148. The legs compensate for
the body motion so all four paws stay planted.

Reloaded the rig, skin and action from
`archive/backups/Flarecrest-idle-review-20261230.blend`. Verified all
181 keyed positions and 180 intermediate half frames. Root stayed fixed
and the opening and closing bone and mesh positions matched exactly.
Maximum drift across the 93 paw contacts was below 0.001 mm on whole
frames and 0.003 mm at half frames. No intersections, flipped triangles
or degenerate faces were detected. The approved rig, geometry, weights,
UVs and packed textures are unchanged. Verified all 180 frames of
`archive/previews/Flarecrest-Idle-20261230.mp4` at 30 fps, including the
loop boundary. The main file on disk is unchanged.
No Travel or Happy action, export, Studio import or publication.

**Approved rig, 2026-12-30.** In `02 - Flarecrest`, the approved
`Flarecrest_Tripo_Working` mesh is parented to `Flarecrest_Rig` with
one Armature modifier. Both object transforms are identity. The 34 bones
are grouped into Core, Face, Forelegs, Hindlegs, Crest and Tail. Keep the
unweighted Root fixed at the origin. Body is offset from Root with
Connected disabled. Pose the bones directly and place the paws manually.
Each foreleg has three bones. Each hind leg has four including the hock.
The crest has a base and three branches. Six bones follow the tail and flame.

The eyes are painted on the head. To blink, translate each paired
`LidUpper` and `LidLower` together along local Z, using −0.052 m for the
upper and +0.052 m for the lower at full compression. A narrow sliver of
the painted eye can remain visible up close. There is no independent
eyeball rotation. Rotate Jaw around local X to open the beak, tested to +30°.

Verified all 33 non-Root bones carry weights and all 4,494 vertices have
one to four normalized influences. Checked 900 mirrored pairs across the
body and legs, 93 ground contacts at rest and both diagonal paw lifts.
The planted paws moved less than 0.001 mm. All 192 temporary Blender pose
checks passed without self-intersections or flipped triangles. The
approved geometry, 8,984 triangles, UVs and both packed maps are unchanged.

Reloaded the rig and mesh from
`archive/backups/Flarecrest-rig-review-20261230.blend` and verified
the hierarchy, binding, weights, textures and seven representative poses.
See `Flarecrest-Rig-Skeleton-20261230.png` and `Flarecrest-Rig-Poses-20261230.png`
in `archive/previews/`. These are static review images. No Flarecrest
actions, keyframes, exports or Studio changes. The main file on disk is unchanged.

**Approved body textures and markings, 2026-12-30.** Matched the
center illustration in `references/Mythlings-Fire-Field-Guide.pdf` for
the scarlet coat, navy collar, ivory underside and toes, brick-red lower
legs, golden crest and two-tone flame inside the red tail tip. Painted
three swept gold feathers on each shoulder to keep the approved smooth
back. Inferred the opposite flank and underside from the illustrated side.

`Flarecrest_Tripo_Working` uses one material and one `FlarecrestUV` map.
The approved face artwork occupies one quadrant of the 1024 × 1024 sRGB
color map. Both that map and the 512 × 512 non-color roughness map are
packed. Checked the full UV layout for overlaps and flipped triangles
and reviewed both sides, the underside, the top and small Blender renders.
Vertex positions and topology match the waist review exactly. Verified
one closed, connected mesh with 4,494 vertices and 8,984 evaluated triangles.

Reloaded the mesh from
`archive/backups/Flarecrest-body-textures-review-20261230.blend` and
verified the geometry, UVs, material connections and both packed images.
See the `Flarecrest-Body-Review`, `Flarecrest-Body-Views` and
`Flarecrest-Body-Alternate` renders in `archive/previews/`. The main file
on disk is unchanged. No rig, export or Studio changes.

**Approved waist and torso smoothing, 2026-12-30.** Narrowed the waist
of `Flarecrest_Tripo_Working` from 281.1 to 226.2 mm at Y = 0.020 m.
Smoothed the existing vertices along the ribs, flanks and upper thighs
and tucked the belly up slightly. The chest profile, face, tail and
stance are unchanged. All four paws remain grounded.

Verified one closed, connected mesh with 4,494 vertices, 8,984 evaluated
triangles and one material. The foreleg and combined stride tests each
passed 25 temporary poses without intersections or degenerate triangles.
Reloaded the mesh from `archive/backups/Flarecrest-waist-review-20261230.blend`
and verified the geometry, UVs and packed face texture. See the overhead
comparison and four views under `Flarecrest-Waist` in `archive/previews/`.
The main file on disk is unchanged. No rig, export or Studio changes.

**Approved chest profile, 2026-12-30.** Brought the center of the chest
forward by up to 0.015 m on `Flarecrest_Tripo_Working`. Blended the
curve into the lower ivory throat feathers and collar. The approved
foreleg placement, ground contact, topology and UVs are unchanged.
Verified one closed, connected mesh with 4,494 vertices, 8,984 evaluated
triangles and one material. All 25 temporary foreleg poses passed without
intersections or degenerate triangles.

Reloaded the mesh from `archive/backups/Flarecrest-chest-review-20261230.blend`
and verified geometry, UVs and the packed face texture. See the chest
comparison and four views in `archive/previews/`. The main file on disk
is unchanged. No rig, export or Studio changes.

**Approved front leg position, 2026-12-30.** Moved the front paws and
lower legs of `Flarecrest_Tripo_Working` another 0.010 m rearward for a
total shift of 0.040 m from the approved smooth back. Blended the
shift into the upper legs and ribs beneath the collar. Kept the chest
tip, stance width, paw heights and rear legs fixed. All four paws remain
grounded. Temporary foreleg swings from −12° to +12° passed 25 paired
poses without intersections or degenerate triangles.

Verified one closed, connected mesh with 4,494 vertices, 8,984 evaluated
triangles and one material. Topology, UVs and overall dimensions are
unchanged. Reloaded the mesh from
`archive/backups/Flarecrest-forelegs-40mm-review-20261230.blend` and
verified the geometry, UVs and packed face texture. The 0.020 m and
0.030 m versions remain in `archive/backups/`. See the
`Flarecrest-Forelegs-40mm` profile comparison and four views in
`archive/previews/`. The main file on disk is unchanged. Body textures
remain pending. No rig, export or Studio changes.

**Approved smooth back, 2026-12-30.** Removed both shoulder fans from
`Flarecrest_Tripo_Working` and closed the openings on the main mesh.
The geometry and UVs match the approved smooth-back preview. Changes
were confined to the fans and their attachment points. The body still
uses the clay preview. No gold shoulder markings have been added.

Verified one closed, connected mesh with 4,494 vertices, 8,984 evaluated
triangles and one material. It measures 0.587 × 1.024 × 0.841 m. No
duplicate vertices, winding errors, degenerate triangles or intersections
were found. Reloaded the mesh from
`archive/backups/Flarecrest-smooth-back-review-20261230.blend` and
verified its geometry, UVs and packed 1024 × 1024 face texture. See
`archive/previews/Flarecrest-Smooth-Back-Views-20261230.png` for the four
views. The main file on disk is unchanged. No rig, export or Studio changes.

**Superseded shoulder feathers, 2026-12-30.** Replaced the four narrow
points on each shoulder with three overlapping feathers on
`Flarecrest_Tripo_Working`. The top feather arches upward, the middle
reaches farthest back and the lower follows the back. Both fans join the
main mesh at the collar. All vertices and UVs outside the two patches
match the beak revision. The feathers still use the clay preview.

Verified one closed, connected mesh with 4,992 vertices, 9,980 evaluated
triangles and one material. It measures 0.599 × 1.024 × 0.841 m. No
duplicate vertices, winding errors, degenerate triangles or intersections
found. Both fans cleared the body in 25 temporary combinations of lift
(−10° to +12°) and sweep (−8° to +10°).

Reloaded the mesh from
`archive/backups/Flarecrest-shoulder-feathers-review-20261230.blend`
and verified geometry, UVs and the packed 1024 × 1024 face texture.
See the shoulder comparison and four views in `archive/previews/`.
The main file on disk is unchanged. No rig, export or Studio changes.

**Beak opening in review, 2026-12-30.** Aligned the two rims along a
narrow seam that tapers into each cheek. Tucked the lower bill beneath the
hook and replaced the internal triangle fan with a connected mouth lining.
The pose remains neutral with the beak closed. The eye vertices, UVs and
sampled texture pixels match the approved brow version.

Verified one closed, connected mesh with 4,995 vertices, 9,986 triangles,
one material and a packed 1024 × 1024 face texture. Checked the closed
seam from five side angles and tested 23 temporary jaw positions up to
30° without degenerate triangles or self-intersections. No rig, animation,
export or Studio changes.

Reloaded the mesh from `archive/backups/Flarecrest-beak-review-20261230.blend`
and verified the geometry, UVs and packed image against the open session.
The comparison, four views and temporary jaw test are in `archive/previews/`.

**Approved brow and eyelid revision, 2026-12-30.** Reshaped the brow
and inner eye rims on the main mesh. Shortened the inner lash and blended
the outer point into the upper rim to follow the field guide. Repacked
`FaceDetail` so each eye and its upper line share one continuous UV island.
The rest of the model still uses the clay preview outside the face.

Reloaded the mesh from `archive/backups/Flarecrest-brow-review-20261230.blend`
and checked the UVs and packed texture against the open session. Verified
one connected, closed mesh with the same topology, 9,966 triangles, one
material and one packed 1024 × 1024 face texture. Only vertices around the
eyes moved. See the brow comparison and four views in `archive/previews/`.
No rig, export or Studio changes.

**Initial eyes and facial details, 2026-12-30.** Used the center portrait
in `references/Mythlings-Fire-Field-Guide.pdf` for the swept lids, amber
irises, single catchlights, red mask, ivory cheeks, tapered navy marks and
gold beak with a dark hook. Kept the closed beak from the neutral clay views.
Rounded the eye surfaces on `Flarecrest_Tripo_Working` and adjusted the bill
to close a small gap visible in profile. The eyes share the main mesh.

The packed 1024 × 1024 sRGB texture and `FaceDetail` UVs cover the face.
The rest of the mesh samples a plain clay swatch until the full UV and
material pass. Verified one material and one closed, connected mesh with
4,985 vertices and 9,966 triangles. The mesh topology and ground contacts
are unchanged. No duplicate vertices, flipped winding, intersections or
zero-area triangles detected. No rig, export or Studio changes.

Reloaded the mesh from `archive/backups/Flarecrest-face-review-20261230.blend`
and verified the geometry, UVs and packed image against the open session.
The main file on disk still contains the approved clay version. The
front, three-quarter, profile and close-up renders are in `archive/previews/`.

**Approved Tripo mesh and tail, 2026-12-30.** The user imported
`fire bird 3d model` (mesh `tripo_mesh_f4f2de50`) from the views in
`references/Flarecrest-Neutral-Clay/`. The source faces −Y and measures
0.635 × 1.000 × 0.842 m in Blender XYZ. It has 11,226 triangles in two
disconnected parts, one plain material, no UVs, textures, rig or actions.
The flame was detached, a rear paw had an open seam and the beak had
86 intersecting triangle pairs.

Blender closed unexpectedly while archiving the source before editing.
Recovered the session from autosave and verified the geometry hashes of
both the import and the latest hand-built `Flarecrest_Skin` against the
pre-recovery hashes. Both are preserved in the Fire project's
`archive/backups/Flarecrest-before-Tripo-cleanup-20261230.blend`.
Some earlier unlinked draft meshes did not survive recovery.

In `02 - Flarecrest`, the active copy `Flarecrest_Tripo_Working` has a
continuous curved tail with three flame tips. Closed the paw seam, leveled
all four paws, repaired the beak and softened the feather roots. Kept the
import and hand-built model hidden. The working copy measures
0.630 × 1.024 × 0.841 m. Its 4,985 vertices, 4,208 quads and 1,550
triangular faces yield 9,966 triangles. Verified one closed component,
consistent winding, ground contact at all four paws, no duplicate vertices
and no degenerate or intersecting triangles. Temporary tail tests passed
25 combinations of sweep (±25°) and lift (±16°).

Saved `archive/backups/Flarecrest-Tripo-tail-review-20261230.blend`
separately. The main project on disk is unchanged. One clay preview material.
Eyes, UVs, final surfacing and rigging are pending. No export or Studio changes.

**Hand-built body balance, 2026-12-29.** Moved the shoulders about 0.04 m,
the ribs 0.07 m and the hips 0.11 m toward the head. Reshaped the back and
legs around the fixed paw positions. The head, crest and all four paws stayed
in place.

Verified that `Flarecrest_Skin` remains one closed, connected mesh with
8,890 triangles, unchanged face layout, symmetric body and 26 ground contacts
per paw. Dimensions and material count are unchanged. No intersections or
zero-area triangles at rest or in 25 temporary head poses and 25 temporary
leg poses. No rig, export or Studio changes.

**Neck and legs, 2026-12-29.** Narrowed the neck by about 18%
at the collar and fitted the navy feathers to the new outline. Rounded the
upper legs and tapered the lower legs into the paws. Added local edge loops
around the bends and softened the red color transition at each joint.
The crest, toes and all 26 ground contacts per paw stayed fixed.

Verified one closed, connected `Flarecrest_Skin` with one preview material,
4,447 vertices, 4,339 quads and 212 triangular faces (8,890 triangles after
triangulation). Blender XYZ dimensions are 0.856 × 1.511 × 1.260 m. Checked
winding and symmetry below the crest. No self-intersections or zero-area
triangles at rest or in 25 temporary head poses and 25 temporary leg poses.
No rig, export or Studio changes.

**Head crest, 2026-12-29.** Two gold feathers rise from a shared
point above the brows. The taller feather arches over the lower one, which
extends farther back. Both grow directly from the crown on `Flarecrest_Skin`.
The slight sideways sweep follows the front view of the terracotta sheet.
The working mesh now includes both sides of the body so the crest can be
asymmetric.

The crest adds 876 triangles. Verified one closed, connected mesh with
4,223 vertices, 4,115 quads, 212 triangles and no n-gons (8,442 triangles
after triangulation). Blender XYZ dimensions are 0.856 × 1.513 × 1.260 m.
The body and collar vertices stayed fixed. Winding and paw contact passed.
No self-intersections or zero-area triangles at rest or in 25 temporary
head poses. One preview material. Shoulder plumes, tail and final surfacing
remain pending. No rig, export or Studio changes.

**Approved body, stance and collar, 2026-12-29.** The revised model
has a narrower stance with the paws closer under the shoulders
and hips. The rib cage is fuller and the back curves into the haunches.
Mean lower leg diameters measured across 16 directions just above the paws
are 0.201 m in front and 0.203 m in back. The head and collar kept their shape.

Before the crest, `Flarecrest_Skin` measured 0.856 × 1.513 × 0.962 m. Verified
one closed, connected mesh with 7,566 evaluated triangles, symmetric geometry,
consistent winding and 26 ground contacts per paw. No intersections or
zero-area triangles at rest or in temporary tests of 25 leg poses and 25
head poses. No rig, export or Studio changes.

**Superseded wide stance, 2026-12-29.** The front paws spanned 1.086 m
and the lowered body measured 0.912 m tall. The forelegs reached too far
outward and forward.

**Feather collar and neck smoothing, 2026-12-29.** Two broad navy feathers
meet in a V below the cream throat and sweep back over the shoulders.
The collar shares edge loops with the neck and chest. Smoothed the throat,
nape and upper shoulders while preserving the approved face and beak.

`Flarecrest_Skin` remains one connected, closed mesh with a live X Mirror
and one preview material. The collar adds 576 triangles for 7,566 total.
Verified winding, symmetry and ground contact. Found no self-intersections
or zero-area triangles at rest or in 25 temporary combinations of head
turn (±20°) and tilt (±12°). The crest, shoulder plumes, tail and final
surfacing remain pending. No rig, export or Studio changes.

**Neck before the feather collar, 2026-12-29.** The first refinement
gave the throat more volume and smoothed the transition from the nape into
the shoulders. The cream bib followed the chest into the underside of the jaw.
Eight of the 921 retained body vertices on the editable half moved along
the shared neck rim. The remaining 913, face and beak stayed fixed.

`Flarecrest_Skin` remained one connected mesh with one preview material and
6,990 evaluated triangles. Checked closure, winding and self-intersections.
A temporary deformation test found no intersections or zero-area triangles
in 25 combinations of head turn (±20°) and tilt (±12°). No rig or animation
was added. No exports or Studio changes.

**Head and beak rebuild before neck refinement, 2026-12-29.**
`Flarecrest_Skin` was one connected mesh with a live X Mirror
and one preview material. The crown now uses a quad grid. Three short
feathers on each side taper into a smooth central nape. The eyelids,
cheeks, hooked beak, nostrils, mouth lining and tongue share the surface.
All 921 retained body vertices on the editable half match the approved body.

Verified 3,497 evaluated vertices, 3,422 quads, 146 triangles and no n-gons
(6,990 triangles after triangulation). Dimensions are 0.725 × 1.554 × 0.967 m
in Blender XYZ. Checked symmetry, all 12 toe contacts, closed geometry and
consistent winding. No duplicate vertices, zero-area triangles or detected
self-intersections. A temporary jaw test passed at 21 positions from open
to closed. The review pose stays open. The crest, collar, shoulder feathers,
tail, final surfacing and rig remain pending. No export or Studio upload.

**Terracotta references approved, 2026-12-29.** The field guide and two
concept sheets are in `fire-evolution-line/references/`. Use
`Flarecrest-Head-Terracotta-Review.png` for the face and nape and
`Flarecrest-Full-Body-Terracotta-Review.png` for proportions. Each shows
front, left, back and three-quarter views. The sheets establish the nape
and staggered side feathers beyond the guide's single angle.

**Superseded head and beak study, 2026-12-29.** The previous version
had one connected `Flarecrest_Skin` with 6,688 evaluated triangles and one
preview material. The raised brows, taller amber eyes, feathered cheeks,
throat, beak, mouth lining and tongue share the body surface. Checked the
expression from the front, in profile and at the field guide angle. All 921
retained body vertices on the editable half match the approved body exactly.
The model measures 0.725 × 1.564 × 0.943 m in Blender XYZ. Verified symmetry,
closed geometry, consistent winding and all 12 toe contacts. A temporary
open-to-closed jaw test found no intersections or zero-area triangles at 21
sampled positions. The model remains in the open-beak pose without controls.
The crest, collar, shoulder feathers, tail and final surfacing are pending.
No rig, animations, exports or Roblox uploads yet.

**Approved body, 2026-12-29.** Fire Rare, `mythling_0002`. In
`fire-evolution-line/fire-evolution-line.blend`, collection `02 - Flarecrest`,
`Flarecrest_Skin` follows the middle illustration in
`references/Mythlings-Fire-Field-Guide.pdf`. No existing Flarecrest import was
available. The hand-modeled torso, legs and paws use one live X Mirror modifier
and one temporary vertex-color material.

The evaluated body measured 0.725 × 1.175 × 0.656 m in Blender XYZ and had
3,752 triangles in one closed surface. All 12 toes touched Z = 0. Checks found
no self-intersections, duplicate vertices, inconsistent winding or zero-area
triangles.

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
See [Spriglet](#spriglet), [Fiffi](#fiffi) and [Mewisp](#mewisp) for their Studio IDs and playback checks.

**Inventory portraits, 2026-12-20.** The six active forms use transparent
512 × 512 PNG renders from their respective `exports/` folders. In the
version 3658 playtest, captured the first four forms and verified the matching
image loaded in each Inventory grid cell and detail view. All four captures
started at level 1 with 0 XP. The server returned to 12 contests after each
capture with a maximum recorded refill time under 0.003 seconds. Fiffi's
escort model was removed after travel. The prototype theme displays
Common as Fabled.

| Form | Image asset | Source |
| --- | --- | --- |
| Sparcub | 109710528155472 | `Sparcub-Thumbnail-512.png` |
| Plipole | 102066414331960 | `Plipole-Thumbnail-512.png` |
| Spriglet | 132468869704491 | `Spriglet-Thumbnail-512.png` |
| Fiffi | 135329432087218 | `Fiffi-Thumbnail-512.png` |
| Glimpup | 122040175497483 | `Glimpup-Thumbnail-512.png` |
| Mewisp | 109974789605166 | `Mewisp-Thumbnail-512.png` |

| Asset or property | Salennu | Plipole | Sparcub |
| --- | --- | --- | --- |
| Model asset | — | 82412616144668 | 125702061327887 |
| PrimaryPart | Salennu | Plipole_Skin | Sparcub_Skin |
| Mesh | 71749755955847 | 101488596915007 | 95618830786657 |
| Color map | 85925298077007 | 125375810803950 | 84823387080865 |
| Roughness map | 93154169276908 | 71839992948014 | 125211552475926 |
| Thumbnail | Image 111265214611913 | Image 102066414331960 | Image 109710528155472 |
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

## Arena arrival playback

Unpublished version 3753 reuses the existing Happy clip on activation for all six
active forms. Idle continues underneath. The shared arrival effect uses mint rays
and rising stars. The capture effect stays gold. No new asset IDs or rig changes.
A Studio client verified the Happy animation ID and effect cleanup across 18
replacement spawns, including six simultaneous replacements.

## Shrine worker placement

Studio checks against place version 4035 used the existing Sparcub and Plipole rigs,
regular surfaces and six-second Idle loops. On a temporary Studio profile, assigning
each through its Shrine request placed it on the raised left platform. Removing it
cleared its model. Evolving an assigned Sparcub retained its display and one playing
Idle track while the owned form advanced to `mythling_0002`.

A separate three-worker test on both Shrine meshes verified ground pivots, idle playback
and the extra perches. [ShrineWorkerPads](../src/ReplicatedStorage/Shared/Configurations/ShrineWorkerPads.lua)
owns the offsets. These tests predate the per-form availability check.

**Current availability check.** Studio Play verified the six active bindings and no available
evolution targets. An assigned Sparcub used its own rig. A temporary profile simulating a saved
`mythling_0002` kept the assignment, earned work and XP without displaying Sparcub in its place.
Unassignment freed the slot and preserved the owned copy. No art, asset IDs or templates changed.

The Air Shrine uses Fiffi's existing regular rig and Idle animation in unpublished
version 4065. In a Studio sample session, assigning Fiffi through **Manage Shrine**
placed it over the left platform. Its Yield rose from 12.24 to 12.36 Air Materials
per hour on reaching level 4. Removing and reassigning Fiffi preserved XP and
unfinished work. Collecting one Air Material moved it from the basin to Inventory.
A separate display check verified all three positions and idle loops as the Shrine
unlocked the right and upper perches.

## Updating this registry

For each new binding, update the roster row and add a per-form record using the fields above.
Include the source and export locations, model and mesh IDs, texture and thumbnail references,
animation IDs, timing, attributes, dimensions, bone and triangle counts, Studio checks, date,
place version and outstanding work. Confirm values against the actual template and configuration.
Keep temporary preview IDs out of this registry and production configuration.
