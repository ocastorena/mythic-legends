# Mythling production pipeline

Use this workflow for one form at a time. Start at the first unfinished step in the
[asset registry](MYTHLING_ASSETS.md). For a revision, repeat the checks affected by the change.
Use Plipole as the complete rig and animation example and archived Salennu as a historical
template reference. Preserve each creature's silhouette, proportions, personality and gait.

## Start a session

> Prepare my existing Tripo model [link, model ID, local file or Blender object] for Roblox
> as [element and stage]. Follow the Mythling pipeline. Assess the imported mesh first,
> preserve the original and edit a working copy in Blender. Keep the other forms intact.
> Report what you verified and leave the game unpublished.

## Project setup

1. Match the requested form to [MythlingForms.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingForms.lua).
   Use its permanent ID. Stage numbers are internal. Confirm the approved name and references
   before assigning a public identity. Treat reference files as source material.
2. Use MCP for Blender, Tripo and Roblox Studio. Check the open file, active scene, selection,
   existing actions and unsaved work. For Tripo, reuse the supplied model or confirmed task.
   Check the Studio place and creator before making edits.
3. Use the existing iCloud Drive folder `mythic-legends-assets/<element>-evolution-line/`.
   Resolve the actual directory from Blender. Keep one `<element>-evolution-line.blend` per
   element, a collection per form, and sibling `references/`, `exports/` and `archive/` folders.
   Create a recovery copy before destructive edits. Export only the target mesh and rig.

## Bring the Tripo model into Blender

1. Start with the user's existing Tripo model. If it is already in Blender, identify its
   collection and reuse the import. Otherwise use the supplied local GLB or FBX, or locate
   the matching model through Tripo MCP. Prefer a textured GLB for an unrigged source.
   If the share link cannot be resolved, ask for the exported file or the imported object.
   Do not substitute the newest asset or generate a replacement without a request.
2. Check the destination Blender project before import. Preserve a pristine source in
   `archive/` or a recovery file. Keep imported materials and images with the source.
   Record the source filename or stable Tripo ID in the registry. Never store signed links.
3. Inspect the untouched model from the front, side, rear and underneath. Record dimensions,
   orientation, triangle count, mesh parts, material slots, UVs and any existing rig or actions.
   Look for fused features, loose shells, uneven surfaces, asymmetry and joints that cannot bend.
4. On a working copy, correct stance and ground contact, clean geometry and simplify for animation.
   Preserve the silhouette, expression, toes and other defining details. Use a mirrored half only
   for symmetric regions. If topology prevents clean deformation, rebuild those regions and
   transfer or rebake the textures. Compare with the original before rigging.

## Build and inspect

- **Shape.** Compare front, side, rear and three-quarter views. Check balance over the feet,
  readable features and joint transitions. Use symmetry where appropriate. Preserve intentional
  asymmetry. Inspect the silhouette again after smoothing or reducing geometry.
- **Geometry.** Aim for 5,000–10,000 triangles where practical. Check the evaluated, triangulated
  mesh against [Roblox general specifications](https://create.roblox.com/docs/art/modeling/specifications).
  Check normals, holes, zero-area faces, duplicate geometry and intersections through motion.
- **Materials.** Prefer one skinned mesh and one material. Start with a 1024² sRGB color map and
  512² non-color roughness map. Inspect UVs, seams and small facial details at gameplay distance.
  Adjust resolution when needed. Pack images, use relative paths and check that they reopen.
- **Rig.** Use a ground-level Root at the origin, identity object transforms and only the bones
  needed for deformation. Normalize weights, with one to four influences per vertex and no Root
  weights. Check mirrored weights, extreme poses, toe contact, eyelids and appendages.

## Animate

Use 30 fps by default. Name Blender actions `<Name>_Idle`, `<Name>_Travel` and `<Name>_Happy`.
Keep Root stationary. Match the movement to the anatomy and let the server move the model.

| Blender action | Studio child under Animations | Priority | Playback and events |
| --- | --- | --- | --- |
| Idle | Idle | Idle | Loop while available or on a stand. Mark blinks where applicable. |
| Travel | Walking | Movement | Loop during escort. Use Takeoff and Land for hops or gait-appropriate events. |
| Happy | Happy | Action | Play once on arrival and again on capture, mark Celebrate at the expressive peak and settle into Idle. |

Check loop boundaries, transitions and deformations frame by frame. Preview Travel with forward
motion and measure planted-foot slip. At 1× playback, divide the intended distance in studs by
the clip length in seconds to get `Walking.StudsPerSecond`. Set `Happy.DurationSeconds` to the
actual clip duration. These are attributes on the Animation instances. Recalculate after rescaling
or retiming. See [ClaimEscort.lua](../src/ServerScriptService/Services/MythlingSpawnService/ClaimEscort.lua).

## Export and upload

1. Export `<Name>-Rig.fbx` in the rest pose without animation, then one FBX per action with
   exactly one baked track. Keep the same skeleton, scale and axes. Disable leaf bones, NLA
   strips and all-actions export. Embed textures and retain the PNGs alongside the FBXs.
2. Check the exported mesh count, triangles, bones, texture payloads, clip lengths and root
   motion. Save loop flags, marker names and times in `<Name>-Timing.json`. Restore the
   original scene state. Archive obsolete files only after checking dependencies.
3. For an authorized upload, use the approved exports directory and the intended Roblox creator.
   Reuse existing assets where possible. Track operation IDs through moderation to avoid duplicate
   uploads. Stop on permission errors. Never move files to bypass upload restrictions.
4. Inspect the actual imported rig before converting clips. Compare rest transforms, units and
   bone names. For Open Cloud, export a Roblox KeyframeSequence per animation in a supported
   format such as `.rbxmx`. Include KeyframeMarkers explicitly. Verify the uploaded IDs through
   Animator playback and marker callbacks. Blender markers alone do not verify Roblox events.

## Integrate and verify

- Follow [Technical Design](TECHNICAL_DESIGN.md) and [Coding Conventions](CONVENTIONS.md).
  Author `ServerStorage.ServerAssets.Mythlings.<Name>` in Studio. Rojo preserves these assets.
  Use an anchored PrimaryPart with a ground pivot, face local −Z, and verify the intended size in
  studs. Set up AnimationController, Animations and `Variants.regular` for the SurfaceAppearance.
  See the [Plipole setup](../README.md#plipole-studio-template). Local template edits can be lost
  on package replacement.
- Bind the model, thumbnail and asset IDs in [Mythlings.lua](../src/ReplicatedStorage/Shared/Configurations/Mythlings.lua).
  Preserve existing saves, form IDs, capture rules and production paths. Set `launchEnabled`
  only after verifying the exact form, including the texture IDs, thumbnail, all three animations
  and Shrine placement in Studio. This also releases any eligible evolution into that form.
  Wild spawning requires a separate entry in
  [MythlingSpawns.lua](../src/ReplicatedStorage/Shared/Configurations/MythlingSpawns.lua).
  Change roster membership only when requested. Keep the launch catalogue independent.
- Inspect the actual textured mesh and animations in Studio. Check ground contact, loop seams,
  event counts, track cleanup, thumbnail loading and stand placement. For Arena integration,
  verify a fresh fill, nonblocking models, capture, replacement timing, Happy and escort movement.
  Confirm the captured identity in Inventory and check that retained forms still work.
- Run the [project verification commands](../README.md#verification) for code changes. Remove
  temporary test instances. Verify Studio and Rojo agree. Record the saved place version when
  available. Publishing the game requires explicit authorization.
- Update the [asset registry](MYTHLING_ASSETS.md) with IDs, dimensions, source files, test
  evidence and unresolved issues. Distinguish local exports, approved assets, Studio integration
  and publication. Report any skipped checks or assumptions.
