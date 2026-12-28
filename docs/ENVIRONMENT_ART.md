# Mythic Legends environment art

**Sunwing v1.0 · Approved visual direction**

The player lives in a restored sky temple. From the Arena, the gold sun and sweeping jade
wings identify home. From the steps, a tall arch frames the route through it. Inside, a
sunlit worktable, woven rugs and a screened sleeping terrace make it feel inhabited.

Use this guide for environment concepts, models, materials and lighting. Carry the same
construction and rendering style into the Arena, bridges and Shrine islands. Give each
location its own landmark. The winged sun belongs to the Base.

## Reference set

Open `mythic-legends-assets/design-system/environment/sunwing-v1.0/` in iCloud Drive.
`Sunwing-Environment-Art.pdf` is the illustrated guide. Use the original PNGs in
`references/` for close comparison and as image inputs. Choose the view that answers the
design question.

| Reference | Use it to judge |
| --- | --- |
| `01-temple-exterior.png` | Silhouette, stonework, columns, winged sun, roofline and daylight |
| `02-temple-restoration.png` | The three restoration stages, growth of the crest and surviving ruins |
| `03-sanctuary-cutaway.png` | Interior layout, open sightlines, floor levels and furniture groups |
| `04-spawn-and-altar.png` | Player arrival, Base Altar, light and the route to the Shrine Bridge |
| `05-living-terrace.png` | Residential scale, pottery, textiles, worktable and privacy screen |
| `06-shrine-bridge.png` | Island composition, Arena approach, rear expansion and reserved sides |

**Use 03–05 for all interiors.** They supersede the divided rooms in the older
`sunwing-temple/02-residential-cutaway.png`. Sunwing House, Sunwing Court, the ring gates,
earlier paint studies and rough Studio models remain available as design history. If the
pack is unavailable, the six originals live under
`base/concepts/temple-architecture/sunwing-temple/` in the asset library. Use exterior
files 01, 03 and 04 and the three files in `sanctuary-interior/`.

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

Keep the temple the dominant exterior shape. The player discovers the home behind the
colonnade. Keep the central arch clear and the residential areas below the skyline.

| View | What stays recognizable |
| --- | --- |
| From the Arena | Keep the bridge open so the temple is visible across the span. The permanent Crafting Station sits at front left, with the orange tree and ruined arch opposite. |
| From the entrance | One open sanctuary. A clear level aisle connects the forecourt and rear Shrine Bridge. Use shallow steps, rugs and low screens to divide the room. |
| From spawn | A flush jade and gold compass mosaic on the left faces the raised Base Altar. Keep a clear standing area on the red carpet at its front. The bridge is visible to the right. |
| From the living area | A low worktable, pottery and scrolls occupy the lower right. A bed, desk and folding screen share the upper terrace. The table is domestic furniture. Crafting stays outside. |
| From above | The short rear Shrine Bridge extends away from the Arena. Short branches line up with each island's stairs. Both sides of the main island stay available for later use. |

Restore the temple independently of the Shrines. Stage 1 has a small lotus bud, greenery
and broken outer columns. Stage 2 adds a partly risen sun, short wings and water channels.
Stage 3 opens the full jade wings over a gold sun and restored colonnade. Keep the spawn,
altar, entrance and bridge aligned across upgrades. Show one, two and three pairs of island
positions respectively. Individual unlocks are separate. Each island reflects its built
Shrine's element. Repeated elements are valid.

## Applying the style

For the [Arena](GDD.md#arena-layout-and-arrival-concept), repeat stone courses, arch profiles,
cedar and cloth across the octagonal colosseum. Keep the tiered crowd visible. Distinguish
player bridges from Mythling entrances by silhouette. For each Shrine, use its element to
shape the terrain and focal object while retaining familiar stone landings and clear approaches.

### Reusable concept brief

> Design [subject] from [camera position] in the supplied Mythic Legends Sunwing style.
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
