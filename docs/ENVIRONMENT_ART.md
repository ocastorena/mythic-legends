# Mythic Legends environment art

**Base Temple v1.0 · Approved exterior and restoration stages**

**Crafting Station v1.0 · Approved Open Smithy (B)**

**Sunwing v1.0 · Sanctuary interior, island layout and shared environment style**

The player lives in a restored sky temple. From the Arena, the jade dome and changing
celestial crest identify home. From the steps, a gold star marks the entrance. Inside, a
sunlit worktable, woven rugs and a screened sleeping terrace make it feel inhabited.

Use this guide for environment concepts, models, materials and lighting. Carry the same
construction and rendering style into the Arena, bridges and Shrine islands. Give each
location its own landmark. Reserve the temple's celestial crest for the Base.

## Reference set

Open `mythic-legends-assets/design-system/environment/` in iCloud Drive.
For the [Base Temple exterior](#player-base), use
`base-temple-v1.0/references/01-base-temple-stages.png`. This sheet replaces Sunwing
views 01 and 02 for all three stages. The original Sunwing pack remains intact.

For the [Crafting Station](#crafting-station), use
`crafting-station-v1.0/references/01-open-smithy.svg`. This replaces the small workshop
depiction in Sunwing view 06. Keep its location in that view.

For other subjects, use `sunwing-v1.0/Sunwing-Environment-Art.pdf` and the following
PNGs in `sunwing-v1.0/references/`. Where the old exterior appears, use those views
only for the interior or layout details listed here.

| Reference | Use it to judge |
| --- | --- |
| `03-sanctuary-cutaway.png` | Interior layout, open sightlines, floor levels and furniture groups |
| `04-spawn-and-altar.png` | Player arrival, Base Altar, light and the route to the Shrine Bridge |
| `05-living-terrace.png` | Residential scale, pottery, textiles, worktable and privacy screen |
| `06-shrine-bridge.png` | Island composition, Arena approach, rear expansion and reserved sides |

**Use 03–05 for all interiors.** They supersede the divided rooms in the older
`sunwing-temple/02-residential-cutaway.png`. Sunwing House, Sunwing Court, the ring gates,
earlier paint studies and rough Studio models remain available as design history. If the
Sunwing pack is unavailable, the interior originals live under
`base/concepts/temple-architecture/sunwing-temple/sanctuary-interior/` in the asset library.

## Shape, color and light

- **Shape first.** Build bold, low-poly silhouettes with broad, flat color planes, stepped
  profiles and visibly faceted curves. Leave clean openings between forms. Group foliage
  into angular masses. Cut cloth into a few folds with a strong outer contour.
- **One architectural tradition.** Combine the [six influences](GDD.md#architectural-influences)
  in the construction. A Greek fluted shaft can sit on a Hindu lotus foot beside a Roman
  wedge-stone arch. Egyptian tapered pylons frame the sun. Interlaced Norse cedar braces
  support Chinese bracketed eaves. Repeat a few parts wherever they serve the building.
- **Light texture.** Pick out large block joints, a chipped corner, a repaired metal seam or
  one tapered woodgrain cut. Leave most faces quiet. Gather moss, fallen stones and vines
  around broken edges, away from paths. Avoid fine noise, all-over cracks, realistic grain,
  heavy outlines and mirror finishes.
- **Light guides movement.** Use warm directional sun, clear planes of shade, deep plum
  recesses and small amber lamps. Slit windows cast long angular bands across stone.
  Preserve the contrast between lit floor, shaded columns and bright exits. Keep glow local.
- **Color has a job.** Cream limestone carries paths and columns. Coral defines supports,
  cedar frames openings, jade crowns the roof, and gold picks out landmarks and routes.
  Use saffron cloth, green foliage and turquoise water sparingly. Stone and shade should
  separate the [element colors](GDD.md#element-palettes) from the architecture.

The pack's `Sunwing-Palette.json` and `Sunwing-Palette.ase` contain sRGB samples from lit
concepts. Match the rendered result under scene lighting. The existing design system still
owns gemstone colors, icons and branding. [UI Guidelines](UI_GUIDELINES.md) owns menus.

## Player Base

Keep the temple the dominant exterior shape. All three stages share warm sandstone,
lavender eaves, a jade dome, a star above the central arch, stepped window surrounds,
guardians and luminous gold carvings. Keep the central arch clear.

| Stage | Approved exterior |
| --- | --- |
| 1 | Compact hall with a short stair, inscribed obelisks, paired braziers and a small sunburst crest. |
| 2 | Intermediate footprint with planted side terraces, stepped windows, twin waterfalls and an orb held in a gold crescent. |
| 3 | The largest footprint, with the falls and feathered guardians close to the entrance. A complete jade and gold ring crowns the taller portal. Use **one short, broad stair flight** to a low landing between braziers. |

The sheet sets the relative sizes and silhouettes. Confirm final stud dimensions and
camera clearance in a blockout. The earlier 36 × 36 study is a scale reference only.

| View | What stays recognizable |
| --- | --- |
| From the Arena | Keep the bridge open so the temple is visible across the span. The permanent Crafting Station sits at front left, with the orange tree and ruined arch opposite. |
| From the entrance | One open sanctuary. A clear level aisle connects the forecourt and rear Shrine Bridge. Use shallow steps, rugs and low screens to divide the room. |
| From spawn | A flush jade and gold compass mosaic on the left faces the raised Base Altar. Keep a clear standing area on the red carpet at its front. The bridge is visible to the right. |
| From the living area | A low worktable, pottery and scrolls occupy the lower right. A bed, desk and folding screen share the upper terrace. The table is domestic furniture. Crafting stays outside. |
| From above | The short rear Shrine Bridge extends away from the Arena. Short branches line up with each island's stairs. Both sides of the main island stay available for later use. |

Restore the temple independently of the Shrines. Keep the spawn, altar, entrance and
bridge aligned across upgrades. Show one, two and three pairs of island
positions respectively. Individual unlocks are separate. Each island reflects its built
Shrine's element. Repeated elements are valid.

### Crafting Station

Use the same open smithy at every temple stage. A gold hammer sign marks the center
of the swept jade roof. Lavender trim, cedar posts and carved sandstone feet connect
it to the temple. Keep the front open so players can see the anvil and reach the bench
from the forecourt. Place the lit hearth at the back left and the sword and round
shield on the right. Keep the hand hammer on the bench beside the anvil.

## Applying the style

For the [Arena](GDD.md#arena-layout-and-arrival-concept), repeat stone courses, arch profiles,
cedar and cloth across the octagonal colosseum. Keep the tiered crowd visible. Distinguish
player bridges from Mythling entrances by silhouette. For each Shrine, use its element to
shape the terrain and focal object while retaining familiar stone landings and clear approaches.

### Reusable concept brief

> Design [subject] from [camera position] using the approved Mythic Legends reference
> for that subject. For the temple exterior, match the requested stage in Base Temple v1.0.
> Make [landmark] recognizable on a phone and keep [route] clear. Build ancient sky ruins
> with clean low-poly facets, large areas of solid color, warm limestone, coral supports,
> cedar, jade and restrained gold. Show age through a few block seams, chipped silhouettes
> and clustered greenery. Use warm directional light, crisp shadows and a bright readable
> exit. Match the reference's material detail and scale. Omit text and interface elements.

### Review before adopting a new view

1. Compare with the closest reference at landscape phone size. Can a player identify the
   landmark, destination and walkable path without labels or color alone?
2. Compare at full size. Do seams follow construction, and do quiet surfaces outnumber
   decoration? Can the furniture and stonework plausibly fit a player?
3. In Studio, check third-person camera clearance, room entry, altar reach, prompt separation
   at spawn and the uninterrupted bridge route. Adjust dimensions, light intensity, prop
   spacing and collision for playability.

This approval covers visual direction. The concepts are not measured plans or evidence of
a completed Studio build. [Game design](GDD.md) and [technical design](TECHNICAL_DESIGN.md)
own gameplay and implementation. Keep explorations separate from this reference set. When
the direction changes, record what replaces which view here and preserve the prior edition.
