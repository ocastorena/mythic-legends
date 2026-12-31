# Mythic Legends environment art

The illustrated **Mythic Legends Art Bible v1.1** lives in the iCloud asset library
under `design-system/art-bible-v1.1/`. Open `Mythic-Legends-Art-Bible.pdf` for a
portable copy or `Mythic-Legends-Art-Bible.html` beside the design system for the
editable guide. Use the [80/20 rule](#architectural-fusion) when extending a design.

**Base Temple v1.1 · Approved exterior and restoration stages**

**Crafting Station v1.0 · Approved Open Smithy (B)**

**Arena v1.0 · Approved wingless colosseum (D + A) and entrance layout**

**Water Foundry v1.0 · Approved mechanism and appearance for all levels**

**Fire Foundry v1.0 · Approved Option A with a separate glass chamber**

**Earth Foundry v1.0 · Approved A + B design with living roots splitting a geode**

**Air Foundry v1.0 · Approved curved sails and floating silver crystal**

**Light Foundry v1.0 · Approved crystalline obelisk and four floating mirrors**

**Dark Foundry v1.0 · Approved refined C with a clamped obsidian spike in a ground rift**

**Sunwing v1.0 · Sanctuary interior, island layout and shared environment style**

The player lives in a restored sky temple. From the Arena, a cyan diamond above a
tall, open gateway marks home. As the temple grows, a crystal rises between two
stone spires. Inside, a sunlit worktable, woven rugs and a screened sleeping terrace
make it feel inhabited.

Use this guide for environment concepts, models, materials and lighting. Carry the same
construction and rendering style into the Arena, bridges and Shrine islands. Give each
location its own landmark. Reserve the paired spires and floating rune stone for the Base.

## Reference set

Open `mythic-legends-assets/design-system/environment/` in iCloud Drive.
For the [Base Temple exterior](#player-base), use
`base-temple-v1.1/references/01-base-temple-stages.png`. This sheet replaces Base
Temple v1.0 and Sunwing views 01 and 02 for all three stages. Keep the v1.0 temple
sheet and art bible as archives. Sunwing views 03–06 still guide the interior and layout.

For the [Crafting Station](#crafting-station), use
`crafting-station-v1.0/references/01-open-smithy.svg`. This replaces the small workshop
depiction in Sunwing view 06. Keep its location in that view.

For the [Arena](#arena), use `arena-v1.0/references/01-arena-isometric.png` for the
architecture and `arena-v1.0/references/02-arena-top-down.png` for entrance placement.
Together they replace earlier Arena studies, including the two-gate version.

For the [Water Foundry](#water-foundry), use
`water-foundry-v1.0/references/01-water-foundry.png`. This view replaces the waterwheel
studies and the earlier version with no visible connection from the pool to the flask.
Sunwing view 06 still guides island placement.

For the [Fire Foundry](#fire-foundry), use
`fire-foundry-v1.0/references/01-fire-foundry.png`. This view replaces the open
bowl, windowed boiler and tilting crucible studies.

For the [Earth Foundry](#earth-foundry), use
`earth-foundry-v1.0/references/01-earth-foundry.png`. This view replaces the four
individual Earth Foundry studies.

For the [Air Foundry](#air-foundry), use
`air-foundry-v1.0/references/01-air-foundry.png`. This view replaces the version
with a weather arrow above the sails.

For the [Light Foundry](#light-foundry), use
`light-foundry-v1.0/references/01-light-foundry.png` for the obelisk, mirror
placement and path of the sunlight.

For the [Dark Foundry](#dark-foundry), use
`dark-foundry-v1.0/references/01-dark-foundry.png` for the spike, clamping
mechanism, sealed conduit and offset crystal chamber. This replaces the earlier
rift studies and the preliminary version of C.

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

## Architectural fusion

Use **80% monumental architecture and 20% landmark detail** as a guide to visual
emphasis. The proportions describe what catches the eye. They do not assign
percentages to cultures, colors, surface area or triangle counts.

- **Monumental structure (80%).** Establish the stepped foundation, tapered supports,
  broad opening and roofline first. Hide the carvings and check that a player on a
  phone can still identify the building and the way in.
- **Landmark detail (20%).** Concentrate ornament where it helps players find a
  destination. On the Base Temple, gold outlines the cyan diamond above the entrance.
  At full restoration, two spires frame the rune stone. A simpler asset can use less
  ornament. Keep the Arena wingless and the Foundries free of animal faces.

Fuse the [architectural influences](GDD.md#architectural-influences) within
the same construction. For example, use Aztec-inspired stepped terraces and
Maya-inspired recessed geometric bands on a single foundation. Continue the
band through an Egyptian-style tapered pier into a Roman arch. A Greek fluted
shaft can rise from a Hindu-inspired lotus foot. A Norse interlace can follow
the joint of a cedar brace beneath swept Chinese eaves. Choose the details
that clarify how a structure fits together. Keep the stone courses and trim
consistent from one side to the next.

## Shape, color and light

- **Shape first.** Build bold, low-poly silhouettes with broad, flat color planes, stepped
  profiles and visibly faceted curves. Leave clean openings between forms. Group foliage
  into angular masses. Cut cloth into a few folds with a strong outer contour.
- **One architectural tradition.** Apply [architectural fusion](#architectural-fusion)
  to the approach, side walls and roof as one continuous structure.
- **Light texture.** Pick out large block joints, a chipped corner, a repaired metal seam or
  one tapered woodgrain cut. Leave most faces quiet. Gather moss, fallen stones and vines
  around broken edges, away from paths. Avoid fine noise, all-over cracks, realistic grain,
  heavy outlines and mirror finishes.
- **Light guides movement.** Use warm directional sun, clear planes of shade, deep plum
  recesses and small amber lamps. Slit windows cast long angular bands across stone.
  Preserve the contrast between lit floor, shaded columns and bright exits. Keep glow local.
- **Color has a job.** Use the [Base Temple palette](#player-base) for the temple
  exterior. For Sunwing, blend warm sandstone and warm gray stone in closely related
  values. Use limestone on steps and columns, lavender along trim, cedar around openings,
  jade on roofs and gold at landmarks and routes. Keep coral local to the sanctuary.
  Use saffron cloth, green foliage and turquoise water sparingly. Stone and shade should
  separate the [element colors](GDD.md#element-palettes) from the architecture.

The pack's `Sunwing-Palette.json` and `Sunwing-Palette.ase` contain sRGB samples from lit
concepts. Match the rendered result under scene lighting. The existing design system still
owns gemstone colors, icons and branding. [UI Guidelines](UI_GUIDELINES.md) owns menus.

## Player Base

Keep the temple the dominant shape on the octagonal island. At each stage, recess
one broad stair flight into a nearly square foundation. Align the bottom step with
the front edge. Keep the landing and tall rectangular gateway clear all the way into
the sanctuary. Flat terraces cover the side colonnades.

Contrast sunlit limestone with fluted indigo columns, deep teal panels and gold
fretwork. Set a luminous cyan diamond into the lintel and repeat it in the paving.
Keep the light in the hall warm and cluster moss at ledges and joints. Use geometric
ornament throughout the exterior. Leave out water features, faces, statues and
household windows.

| Stage | Approved exterior |
| --- | --- |
| 1 | A low stone cap with an inset diamond tops the compact hall. Keep the roof free of spires and floating crystals. Repeat the diamond at the landing. |
| 2 | Stepped terraces and shallow arcades flank a taller gateway. A small blue shard floats between short stone spires. A gold circle surrounds the landing diamond. |
| 3 | Tall spires with indigo panels and gold scrollwork frame a suspended blue rune stone, detached tip and broken gold orbit. Amber medallions flank the stair. A bright compass seal leads into the hall. |

The v1.1 sheet sets the relative sizes and silhouettes. Keep its compact rear
terraces at every stage. Confirm stud dimensions, camera clearance and room for the
approved Sunwing sanctuary in a blockout.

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
of its swept jade roof. Keep the lavender trim, cedar posts and carved sandstone feet.
Keep the front open so players can see the anvil and reach the bench
from the forecourt. Place the lit hearth at the back left and the sword and round
shield on the right. Keep the hand hammer on the bench beside the anvil.

## Arena

Keep the open-air octagon wingless. Sloping sandstone supports with luminous gold
carvings frame the lower arches. Fluted columns carry weathered arcades above the
eight tiered spectator sections. Repeat the jade and gold diamond pattern on the
stepped foundation and gate lintels. Keep the pale court clear inside its gold border.

- **Eight player bridges** meet the midpoints of the eight sides. Each open span
  leads through a broad arch with a swept jade roof, banners and paired braziers.
- **Eight Mythling entrances** face the court from the corners, one between each
  pair of player gates. Use low rectangular openings with mint-lit thresholds.

Use the [Arena layout and arrival rules](GDD.md#arena-layout-and-arrival-concept)
to check player routes, creature travel time and Capture Ring clearance in a blockout.

## Elemental Foundries

Create **one Foundry model per element** and reuse it at every level. Keep the
footprint, production mechanism and collection box unchanged. Each upgrade adds
one Mythling slot. Show that change with a matching platform, following the
[Shrine assignment layout](GDD.md#shrine-rules). Facing the Foundry, the first
platform is on the left, the second on the right and the third above the basin.

Use the element to shape the terrain and machinery. Keep the stone landing clear
and the front of the collection box visible with all three Mythlings present.
Place the element icon only on the front of the box.

### Water Foundry

Keep the water path visible from the spring on the right to the collection box
at the front. A short intake connects the pool to the flask. A clear pipe carries
water up to the brass valve above the raised glass basin. Leave space between the
fluted columns to see a crystal form in the mold and slide down the chute.
The approved view shows the machine alone. Check the upper Mythling platform
against the pipe and nozzle when sizing the model.

### Fire Foundry

Keep the twin-chimney firebox on the left, the round iron boiler under its swept
red roof and the small pressure tank on the right. A glowing pipe runs from the
opaque boiler to a separate glass chamber above the collection chute. Keep the
forming crystal visible through the glass and the Fire icon on the box below.
Match the Water Foundry’s stone base and gold fittings across all levels.

### Earth Foundry

The roots of one windswept tree grip a geode and pull it apart over curved gold
supports. Keep the glowing green seam and suspended stone fragments visible
between the halves. Mineral energy flows through a funnel into the glass chamber
below, where a crystal forms above the collection chute. Keep the twin-leaf
Earth icon on the front of the box.

### Air Foundry

A single silver crystal floats above the gold hub of the curved sails. Omit the
arrow and its mount. Keep the rotor suspended above the glass chamber so the
white spiral of wind is visible beneath the lower prism. Use silver shadows
and pale cyan highlights on the crystals. Place the three-gust Air icon only
on the front of the collection box.

### Light Foundry

Four floating mirrors rotate to track the sun and focus their beams on a single
core inside the crystalline obelisk. Keep the core bright and the beams narrow.
One beam travels straight down into the glass chamber where a golden crystal
forms. Place the eight-ray Light icon only on the front of the collection box.

### Dark Foundry

Seat the point of the obsidian spike in the cracked floor on the left. Bolt a
segmented iron rim around the rift. Two stepped stone braces support the iron
collar and its brass handwheel. Violet seams lead from the fissure to the collar.
One clear pipe carries energy into the lid of the glass chamber on the right.
Leave the contact point visible beside the chamber. A violet crystal forms
above the short chute into the collection box. Place the Dark crescent and its
separate star only on the front of the box. Check the wheel, pipe and sightline
to the rift with all three Mythlings in place.

## Applying the style

### Reusable concept brief

> Design [subject] from [camera position] using the approved Mythic Legends reference
> for that subject. For the temple exterior, match the requested stage in Base Temple v1.1.
> Make [landmark] recognizable on a phone and keep [route] clear. Build ancient sky ruins
> with clean low-poly facets and the materials in the subject's reference. Fuse stepped
> terraces and recessed fretwork with the supporting piers. Give monumental forms 80%
> of the visual emphasis and reserve 20% for landmark details. Show age through a few
> block seams, chipped silhouettes and clustered greenery. Use warm directional light,
> crisp shadows and a bright readable exit. Match the reference's material detail and
> scale. Omit text and interface elements.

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
