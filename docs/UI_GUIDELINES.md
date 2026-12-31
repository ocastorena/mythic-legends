# Mythic Legends — UI Guidelines

This document owns player-facing menu behavior, visual conventions, accessibility, empty states, and
feedback. Follow the [GDD](GDD.md) for gameplay and launch scope and [Technical
Design](TECHNICAL_DESIGN.md#ui-composition-and-ownership) for UI architecture and code ownership.
Keep presentation consistent across Inventory, Shop, Shrine, Crafting Station, and future panels
unless a feature-specific design explicitly overrides these conventions.

## Launch scope

- Keep Mythlings, Equipment, Consumables and Materials visible in Inventory at all times.
  Potion samples and the six-slot Hotbar remain Studio-only.
- **Sword & Shield** is the launch Equipment archetype. Present the matching sword and shield
  as one item throughout Inventory, crafting and Shop. Keep future archetypes out of launch menus.
- Luck, Lucky Yield, and Passive Traits are deferred. Show no launch Luck or Trait statistics,
  acquisition rolls, bonus indicators, filters, controls, or locked placeholders. Mythling production
  follows its named form and XP level, with the same rate online and offline.
- Mythling and Equipment stage numbers are internal design/configuration shorthand. Do not expose
  them as badges, filters, or numbered suffixes in item/form names. Show actual names, rarity,
  elements, and relevant statistics. Evolution and future Equipment-upgrade previews identify the
  named result and its changes. Mythling XP levels and Shrine levels remain visible.
- Launch Equipment includes the wooden starter set and first crafted element variants. Show no
  Equipment Upgrade action, later-upgrade recipes, or locked upgrade placeholders; Equipment
  upgrades arrive in future updates.
- Equipment rarity is included in the launch UI. Show the item's confirmed rarity as a labeled value
  alongside its name, type, and element, keeping rarity distinct from element color.
  Each named item has one fixed rarity. Resolve it from that item's metadata in recipe previews,
  Shop offers, active jobs, completion feedback, and Inventory. Show **Wooden Sword & Shield**
  as Common starter gear and all six elemental sets as Rare. Use the
  same rarity names as Mythlings. Epic, Legendary, and Mythical Equipment have no launch catalogue entries
  or placeholders. Show no random
  rarity outcome or separate rarity choice when crafting, and do not derive rarity from stage.
  Equipment rarity describes quality; statistics and prices show the configured item values without
  an additional rarity bonus.
- Mythling Inventory and evolution details show the current form's name, appearance, element,
  rarity, and XP level/progress. Evolution previews show the named next form, required XP level,
  rarity, and statistics before/after. Offer the configured next form through the existing Evolve
  action when eligible; a form with no next target has no Evolve action. All three forms of each
  launch chain belong to the MVP, independently of the deferred Equipment upgrades.
  Evolution remains a player action after offline progress. If the next evolution is also eligible
  after a confirmed form change, show that next action without a new training timer.
- Read Mythling rarity from the confirmed form's metadata, independently of its position in the
  evolution chain. Evolution displays the target form and its own rarity while retaining displayed
  earned level/XP. Explain that launch Rare/Epic forms can be evolved or captured; copies of the
  same form at the same XP level have the same Yield, regardless of acquisition route.
  Legendary and Mythical Mythling content has no launch catalogue entries or locked placeholders.
- Capture feedback shows the form actually caught alongside **Level 1** and **0 XP**, including
  Rare and Epic captures. An evolved form does not imply an earned XP level. Do not reset displayed
  progression on evolution/reconnect. Mythlings without a next evolution retain their level/XP display.
- Show the Mythling's current Yield and XP progress. Level-up and evolution previews show the
  resulting Yield from its form and level, following the
  [GDD progression rules](GDD.md#mythling-progression). Use the same production rate for online
  and offline estimates.
- Mythling sale details identify the selected individual and show its current form's fixed Gold
  value. XP level and whether the form was evolved or captured do not change this payout.
  Evolution previews show the target form's sell value alongside its other changes. If
  the selected form or quoted value becomes stale, refresh the details before another Sell action;
  never silently sell a replacement instance or show an unconfirmed payout as earned.
- Mark the original **Wooden Sword & Shield** as protected starter gear. Allow Equip and Unequip
  and hide Sell and Discard. Unequipping a set clears both hands. The player still owns the set
  and it continues to use one Equipment slot. Keep future storage features out of launch menus.
- The Crafting Station uses **Weapons** and **Consumables** tabs with a shared queue and Inbox.
  Hide categories without available recipes. Only available recipes can appear as undiscovered.
  Keep the Inventory tabs unchanged.
- The Base Altar opens **Manage Base** for the owner. Match Inventory's panel, typography,
  selection feedback and actions. Use a single **Shrines** tab with an island map on the left,
  selected slot details on the right and one primary action at the bottom. Omit the secondary
  dropdown, Gold pill, map title and built count.
- Draw the temple at the bottom of the map with the Shrine Bridge running upward. Show only
  the pairs in the current layout, in [world order](GDD.md#shrine-rules). Stage 1 has one
  pair with slot 1 open on the left and slot 2 locked on the right. The lock opens the
  10,000 Gold unlock offer. Larger layouts add a middle (3–4) and far (5–6) pair.
  End the bridge at the last visible pair. Mark locked cards with a padlock and occupied
  ones with their Shrine.
- Empty cards read **Slot 1**, **Slot 2** and so on, without a placeholder image. Center only
  the selected slot name above **Build Shrine** in the details column.
- **Build Shrine** opens a modal with no location subtitle. Evenly space only the released
  choices under **Choose an element**. Currently these are Fire, Water, Earth and Air.
  Hide the build action if no Shrines are available. Keep the slot and unlock controls.
  Preview the chosen Shrine, matching Material cost, owned quantity and
  remaining balance or shortage. Keep **Confirm build** disabled when short. Buying Materials
  is a separate Shop action. Never substitute a Shop link or buy on the player's behalf.
- Only the next locked slot can be selected. Center its Gold unlock cost above **Unlock slot N**.
  Confirm the cost, balance and resulting capacity in a separate dialog. Select the new open
  slot after success. At six unlocked slots, omit further unlock offers.
- An occupied slot shows its Shrine, element, level, position, storage, assigned count and
  total hourly Yield. **Info** shows lore. The sole bottom action is **Dismantle Shrine** in
  red. Explain that the slot stays unlocked, assigned Mythlings return to Inventory and the
  Shrine and its upgrades are lost without a refund. Block confirmation while output remains
  and direct the player to collect it at the Shrine.
- Selecting a slot or element never submits a request. Only an explicit confirmation may
  submit once. If the target or quote changes, refresh and require another confirmation.
- A built Fire, Water, Earth or Air Shrine offers its owner **Manage Shrine** at the Shrine. Use the
  **Manage Base** panel and responsive layout without tabs. The Shrine model is the map.
  Overlay one card per unlocked Mythling slot and a ready count on the lower basin. Selecting
  a card changes the right column and its single bottom action. Opening the menu or tapping
  anywhere else on the map shows the Shrine's element, level, Base location, storage, assigned
  count, total Yield and next Material progress. **Info** toggles lore.
- Both management menus also close on an outside tap, E, Backspace or controller B.
- An empty slot shows **+**. Center only **Empty** above **Assign Mythling**. That action opens
  an Inventory-style grid of matching unassigned copies. Show the chosen copy's level, XP and
  the change in total Yield. Enable **Confirm** only after selection. If there are no candidates,
  explain how to catch or free a matching Mythling.
- An assigned card shows the worker and level. Its details show the named form, element,
  rarity, XP, Yield, working XP rate and remaining Yield after removal. **Unassign Mythling**
  frees that exact copy. Require removal before replacement.
- Selecting the basin shows the Material, whole output, storage, Inventory quantity and room,
  and progress toward the next item. **Collect Materials** opens the quantity picker. Disable
  it when nothing fits or nothing is ready. Explain full storage or paused work. Use the same
  server deadline for the overview, basin and guide countdowns. At zero, wait for confirmed
  storage and refresh in place without losing the selected card.
- The Shrine overview offers **Upgrade Shrine** for the next level, with a preview of assignment slots
  and storage before/after plus its Gold and matching-Material costs. Levels 1/2/3 offer 1/2/3
  Mythling slots; show **Maximum Shrine level** at level 3 without another purchase action.
  Keep Shrine levels distinct from Mythling XP levels and Base build slots. Do not show
  separate worker-slot/storage upgrades or promise an immediate production increase from an empty
  new slot.
  Read storage capacity from the confirmed Shrine level. The daily collection target is a tuning
  reference, not a guaranteed 24-hour countdown or a capacity that changes with assignments.
- The permanent Station's Proximity Prompt opens crafting from the first join. Use the same
  panel, tabs, category colors, grid selection and typography as Inventory. Keep the recipe grid
  on the left, selected recipe details on the right and the primary action at the bottom.
- Include every recipe from the start. Show a question mark, the item type, visible matching
  Material, Gold and duration until the player's first completed craft of that recipe. Show
  owned and needed amounts. A purchase, queued craft or cancellation does not reveal the result.
- A single **Sword & Shield** card represents a complete weapon. Use **Vulcan** (Fire),
  **Triton** (Water), **Atlas** (Earth), **Aura** (Air), **Sol** (Light), and **Nyx** (Dark),
  each followed by **Sword & Shield**. Each recipe has one price, timer and result.
- After discovery show the artwork, name, element and fixed rarity. Put lore and effects in
  **Info**. Potion effects are previews only. Discovered weapon Info, Shop and Inventory describe
  that effect, following the [GDD effect definitions](GDD.md#elemental-sword-effects). Fire drains
  Shield strength, Water slows walking, Earth roots movement after landing, Air increases horizontal
  push, Light weakens outgoing horizontal push, and Dark restores Shield strength on an accepted,
  unblocked hit. Use configured values when showing magnitudes or durations. The wooden sword has
  no elemental effect. All crafted Shield variants share gameplay values and have no elemental
  abilities. They hold one more charge than the wooden Shield. Future upgrades may
  develop different base statistics; their detailed UI remains to be designed.
- Disable Craft with the shortage or capacity reason when blocked. Confirm the recipe and show
  the cost and remaining balances before spending. Never silently change the selected recipe.
- Keep a single slim mint progress bar under both tabs, styled like the Mythling XP bar. Place
  status above the left end and the queue count (for example **0 / 3**) above the right.
  Use the active job's server timestamps. Selecting the bar opens running and waiting jobs
  with confirmation for cancellation and a preview of the exact refund.
- Put **Inbox** immediately left of **X**, with a badge for ready items. Open a checkbox grid
  with one card per finished copy. Keep selections across pages without a selected-count label.
  **Collect** requires a checked card. **Collect All** includes every page. Only confirmed
  collection moves items into Inventory.
- Reserve Material refund space while a craft is pending. Reserve one Equipment slot per
  weapon until cancellation or collection, including while that weapon is in the Inbox.
- Shrine Collect opens a quantity picker showing the stored amount, available Inventory room
  and selected quantity. Provide whole-number entry, minus/plus, 100, 500, 1,000 and Max,
  plus Cancel and Collect. Disable unavailable presets. Max respects both storage and room after
  reservations. Submit the exact selected amount. If it no longer fits, refresh the amounts and
  require another confirmation. Show the confirmed transfer and remaining storage. If nothing
  fits, show why. Keep selling in Inventory.
- Show ready Materials as whole quantities. Represent unfinished production separately as progress
  or time until the next item, never as a fractional Material count. Collecting ready items must not
  reset that progress display. Swaps and evolution retain progress while the estimate reflects the
  new production speed. When no workers remain, show production as paused and retain its progress;
  resume the display when workers return.
- Derive the next-item estimate from server-confirmed progress and current total Yield. Reflect
  worker assignments and level/evolution changes instead of presenting a fixed timer for every
  Shrine. Online and offline estimates follow the same production rules. Keep ingredient-production
  estimates separate from the recipe's crafting time, and show XP progress even when no whole
  Material has finished yet.
- Materials show adjacent cards of up to 100 each. For 235 Fire, show ×100, ×100 and ×35.
  Each opens the same Fire details with Owned, Sell Price per unit and Slots Used for the whole
  type. Info shows source, uses and stack limit. Sell and Discard use the total owned.
- Material entries offer **Sell** as their primary action. Let players choose a whole quantity and
  preview the configured unit price and total Gold before submitting. Support direct quantity
  entry, minus and plus controls, and 25%, 50% and Max presets. Round fractional presets down
  with a minimum of one. Use owned Inventory amounts;
  output still in Shrine storage and crafting refund reservations are not sellable quantities.
  Confirm the actual sold amount and Gold from the server response. Rejected or stale quantities
  refresh the available amount without silently selling a different quantity.
- Put Material Discard in the entry's secondary/overflow actions. Its confirmation identifies the
  Material and quantity, states that removal is permanent, and uses the destructive treatment.
  Distinguish Discard, which gives no Gold, from Sell.
- Keep the individual Shrine's dismantle requirements distinct from **Manage Base**. At the
  Shrine, require manual removal of assigned Mythlings and collection of stored Materials
  before confirmation. Both routes permanently remove the building and upgrades without refund.
- Clearly distinguish offline Materials waiting in Shrine storage from collected Inventory
  Materials. A full Shrine shows that production and XP have paused until storage space is freed.
- When showing XP rates, identify the shared Shrine-work rate per working Mythling. Show each
  Mythling's own confirmed XP as whole amounts; swaps do not transfer earned XP to the replacement.
  Material output and storage overflow do not multiply or reduce the final batch's earned XP.
- Show a compact circular countdown above each wild Mythling. Keep its size and position
  unchanged when progress rings appear or disappear. Only the local player's active contest
  shows rings. The green outer ring shows their progress. The red inner ring appears when
  the strongest rival has progress. Use equal widths with no outline or divider between rings.
  Both fill clockwise from twelve o'clock.
  Keep the countdown centered and omit player labels and percentages. Only the server confirms
  a capture.
- While gaining progress, show a short mint highlight at the tip of the green ring. In the
  final 10%, gently brighten and dim the green fill. When decay starts, pulse the ring once,
  then use a darker green without the tip until progress resumes. With Reduce Motion enabled,
  use steady colors. Keep the rival's red ring independent of these cues.
- On confirmed capture, clear the meters and rival marker. Fade the clock and golden floor
  ring together. Pair Happy with a short gold burst, rising sparkles and a nearby chime.
  With Reduce Motion enabled, use a stationary glint in place of the moving particles.
- Show the winner a brief, noninteractive card with the caught Mythling's portrait, name,
  rarity, level and XP. Rivals with progress left see who caught which Mythling, including
  after a knockback. Keep spectators' screens clear. A rival message from another contest
  must never interrupt a win card.
- During the walk to the Arena stairs, show a light gold outline and a short sparkle trail.
  Only the owner sees the small crown. Fade the Mythling through a temporary vertical golden
  portal at the foot of the stairs. Reduce Motion keeps the portal at a fixed size and omits
  the moving arcs, trail and closing burst. Keep movement, combat and capture available.
- While the player and their strongest rival are both capturing in the same ring, point a small
  red triangle at that rival's head. Only the local player sees it. Remove the triangle when
  either leaves, even if the red meter still shows decaying progress.
- Normal jumps within the Capture Ring retain server-confirmed progress and occupancy. Do not pause
  or reset the meter, remove the player from the contest, or end overtime merely because they are
  airborne within the server's horizontal bounds and finite vertical allowance. Reflect normal
  decay and the end of that visit when the player crosses either bound, including a high launch.
- Show the spawn lifetime countdown from the server's resolved expiry deadline, including any
  named-form override. Keep it distinct from capture progress; do not infer it from rarity or
  restart it when the player enters a ring or the display reloads.
  When the server enters overtime, replace it with **Overtime**
  and retain the progress meters. Explain that the contest ends when someone captures the Mythling
  or everyone leaves the ring. Do not show negative time or invent another countdown; follow the
  server's contest state when removing the display.
- Show Shield strength in a **segmented ring around the touch Shield button**. Each complete
  segment means one available block. Distinguish empty, recovering and full segments without
  relying on color alone. Keep the ring visible while guard is down or recovering from a
  break. Dim the button when less than one charge remains. Omit a separate resource bar.
- Keep the queued or raising outline distinct from the charge ring. Reserve the pressed symbol
  for confirmed guard and remove the protective shell as soon as the server ends protection.
  Tint the symbol amber under pressure, then rose with a static **!** when the next block will
  break guard. Increase visible cracks on the shell for both fighters, including with Reduce
  Motion enabled, so a thumb covering the control cannot hide the warning.
- Ordinary player-body collisions use Roblox's normal physics response. Do not present them as
  sword hits or Shield blocks, or show a charge loss or immunity activation.
- Attack and Shield controls reflect mutually exclusive actions: raising, holding, and lowering the
  Shield block attacks, and an active swing blocks Shield activation. Ending protection early must
  not make Attack appear available before lowering finishes.
- Attack and Shield controls are available only in the Arena; new hits require both players to be
  inside. Leaving sheathes equipped items without changing the saved Loadout. Existing active or
  pending elemental effects remain readable outside the Arena, including an existing
  Fire burn. Crossing the boundary or changing Equipment must not visually clear,
  pause, or restart those effects or their timers.
- Elemental effects use the existing Attack control, with no extra ability buttons. Clearly
  distinguish Earth's pending root from its active movement restriction and its post-root recovery
  window. Follow confirmed effect state and timing; visuals do not establish hit eligibility,
  duration, or capture membership. Earth restricts walking/jumping, not attacks or guard when
  otherwise available. All elemental feedback remains non-lethal.
- Present only the accepted lingering negative effect: later Fire, Water, Earth, or Light effects
  cannot replace, extend, or queue behind it. An ignored effect must not appear to activate or
  refresh, although the accepted hit still has normal knockback feedback. Air and Dark retain
  their immediate feedback when eligible. A Shield block prevents a new effect, including Dark's
  restoration, without clearing an existing effect. Misses and rejected hits show no benefit.
- Follow the [GDD Shield rules](GDD.md#shield-actions). A confirmed block spends one charge.
  Holding guard alone causes no drain. Pause recovery during raising, guarding and lowering.
  Keep fractional progress through those transitions. Resume the ring as soon as the Shield
  is fully lowered, including after a break and during attacks. Equipment changes and Arena
  re-entry preserve the fraction of maximum strength left. A completed segment makes guard
  available again after a break, but a fresh press is required.
- These are target launch rules; existing prototype screens must be aligned during implementation.

## Shop presentation

- Show **Materials** and **Upgrades**. Show **Featured** only when this period's set is available.
  Materials lists all six normal elemental
  Materials. Featured rotates through the six craftable Sword & Shield variants. Upgrades offers
  eligible Inventory-capacity purchases. Keep Shrine construction and structure upgrades in their world menus.
- Inventory upgrade details show capacity before/after, Gold cost, and all six normal Materials in
  the fixed recipe with individual owned/needed quantities. Explain specific shortages and protect
  crafting reservations;
  no element substitution or payment-Material selector is offered. A full Inventory does not block
  an upgrade when all costs are already owned. Confirm the resource deductions and capacity grant
  together from the server; upgrades have no Material/Featured restock allowance. Show only the
  next sequential upgrade for each category. Once its two upgrades are owned, show **Maximum
  capacity** for that category with no purchase action; do not imply a refresh will unlock more.
- Selecting a Material opens a quantity dialog. Show the name, element, owned quantity,
  unit Gold price, selected whole quantity, total cost and **Your stock remaining**.
  An owned Shrine is never required. Confirm **Buy** to purchase the selected amount.
  Limit the quantity selector to current stock, affordability, and unreserved Inventory capacity;
  server validation still decides the purchase. Never silently reduce a submitted quantity. The
  initial allowance is 10 of each Material per player per refresh, independent of Base size.
- Show a single Featured offer with the full set name, element, fixed rarity, attack and block
  statistics, sword effect, Gold price, and personal stock. Use the same preview and metadata as
  the matching recipe. The initial price is 300 Gold for the complete set. Buying adds one item
  directly to Equipment Inventory and leaves the player's loadout and Crafting Station unchanged.
- Show one server-derived **Refreshes in** countdown for Materials and Featured. At zero, request
  the current authoritative view; the timer alone cannot replenish displayed purchasable stock.
  The initial interval is one hour (60 minutes), resolved from server configuration. Featured
  rotates one Sword & Shield offer through **Fire → Water → Earth → Air → Light → Dark**,
  then repeats after six hours. All servers follow the same hourly period and Featured element;
  rejoining, resetting, or changing servers cannot restart the countdown, cycle, or personal
  allowance. Unused stock and missed refreshes do not accumulate. Upgrades have no restock countdown
  and retain their purchased state.
- Keep exhausted offer cards visible with **Sold out for you** and the next refresh time; all six
  Materials remain inspectable. Exhausted personal stock is distinct from a genuinely empty Featured
  selection. Explain blocked purchases with the specific Gold, stock, eligibility, or Inventory
  reason, including space held by an active Crafting Job.
  Exhausting an allowance is a normal waiting state: use **Restocks at the next refresh** and keep
  the countdown visible. The player can close the Shop and return later; staying online is not
  required for restocking. The initial Featured allowance is one set per player per refresh.
- Buy uses the selected offer, quantity, and displayed price. Show pending feedback and confirm
  delivery, Gold, and stock from the server result. If an offer expires or changes while selected,
  update the view and require a fresh Buy action; do not apply the previous action to its replacement.
  Loading or synchronization failure uses the existing distinct states, without implying empty stock.

## Equipment cards and actions

Follow the [Equipment compatibility rules](GDD.md#equipment-compatibility).

- Show all owned copies in each gallery without sort or filter buttons. List Mythlings newest
  first and Equipment with the starter set first.
- Use the Mythlings card template and responsive grid for every Inventory gallery. Keep card
  dimensions, spacing, corner radius and selection treatment consistent at the same viewport
  and input mode. Measure the available gallery after reserving the details column. Use
  near-square cards, eight logical pixels between cards and larger controller targets.
  Reflow on resize or input changes. A short inventory keeps the same column count as a full
  one. Across all four tabs on landscape phones, keep the grid on the left and the selected
  item's details on the right. Aim for three, four or five columns as available space grows.
  Select the first available item by default. Tapping another card updates the highlight and
  details in place without covering the grid or resetting its scroll position. Reserve overlays
  for item actions and confirmations, dismissing one layer at a time.
- On a controller, enter each tab on the selected card or the tab itself if empty. Moving
  focus between cards updates the preview and action target together. Keep the full rounded
  focus outline in view and retain the selected item when moving into its actions. Browsing
  never commits an action.
- Center the art inside the rarity ring. Use an element ring for Materials. The lower-left
  badge shows the Mythling level, Equipment element or Starter label, or stack quantity.
  Keep the Equipment name, type and full rarity label in the selected item's details.
- Show both pieces in a single preview on each Sword & Shield card and in the selected item's
  details. Use the authored models when available and element-colored icons where art is missing.
  Only the equipped copy carries a green check mark. Update it from the confirmed loadout.
  Selecting another card changes the preview alone.
- Match the Mythlings preview, information button, headline, two stat tiles and action row.
  Show the sword's Elemental Effect with a brief description, or **None** on starter gear.
  Show the attack cooldown and Shield strength in blocks on the two stat tiles. Explain in
  **Info** how much lowered time restores one charge and that blocking uses one charge.
  Keep the preview above the stats and actions on phones, as on larger screens.
- On short landscape phones, fit details inside the safe area by tightening gaps and reducing
  artwork first. Reserve about 38% of the content width for the details column, normally
  288–336 pixels. Place Info beside the artwork, clear of the name and rarity. At a 705 × 280
  safe area, keep tabs, Info and popup controls at least 44 pixels high and detail actions
  48 pixels high. Allow the details to scroll independently if less than 200 pixels of height
  remain below the header.
- On every screen size, **Info** swaps the active item's stats for its description in place.
  Keep the preview and action buttons visible. Keep the white **i** on a gray button.
  Make the gray fill more opaque while the description is visible. Press it again to restore
  the stats and normal opacity. Start with stats when opening details or selecting a different item. Keep the
  next-level Yield preview and starter protection note in the relevant descriptions.
- Use one blue **Equip** or **Unequip** action. Equipping a new set replaces the current set in
  one request. The sword goes in the right hand and the shield in the left. Omit the hand picker
  and separate slot panels. Wait for server confirmation before changing the badge or action.
- Omit incomplete sets from the gallery, details and controller navigation. Show no locked
  cards or readiness messages. A player with a hidden selection can equip a visible set.
- Show **Sell** through the neutral overflow control only for eligible unequipped sets. Confirm
  the full item name and the configured payout for the complete set, initially 50 Gold. Keep
  the confirmation in safe bounds, with large touch targets and controller focus inside.
  Focus Cancel initially. Cancel, Back or tapping the backdrop keeps the item.

## First collection guide

- Show one optional objective below the top bar after the first confirmed profile view.
  The header collapses or expands the instructions. The X dismisses the guide. The **?** in
  Inventory reopens a dismissed or completed guide, including for returning players.
- Leave movement, combat and the camera under player control. Hide the objective card inside
  menus and pause all hints during notifications. Recalculate the next action after player choices,
  including building first, catching a different element or spending part of the starting Gold.
- Recommend available workers and buildable Shrines. Explain the remaining purchase quantity,
  Gold shortfall or stock refresh when relevant. Extra capture sales are optional.
- For travel, show one local Inventory-style badge with the next destination and distance in
  studs. Use a gold diamond above a visible destination and a directional arrow when the
  destination is offscreen or obscured by controls. Keep it when the instructions collapse.
  Leave the clock, guide card and touch controls clear. Respect reduced motion.
- Yield to any active Capture Ring and to the destination's interaction prompt. Show no marker
  for menu-only actions, production estimates, missing targets or a hidden guide.
- Outline one relevant control in gold with a small pointer and, where helpful, a short
  rounded Inventory-style caption. Follow the player's selection as they open menus and
  dialogs. Keep taps, scrolling, keyboard and controller focus under player control.
- Only highlight Max when it exactly matches the missing quantity. Highlight Buy only for
  the recommended quantity and current quote. Keep a matching worker when suggesting a
  spare sale. End the sale hint at the review dialog and leave Cancel as the default.
- Show a production estimate while work continues. Offer collection only after confirmed
  stored output. Include congratulations in the normal success notification and retire
  the guide once the server confirms collection.

## Accessibility and feedback

- Place the same **X** at the top right of Inventory, Shop, Manage Base, Manage Shrine and Crafting Station.
  Reserve room for it when fitting tabs and controller hints. It closes the active menu.
  Keep confirmation dialogs above the header so they retain control of input.
- While using a controller, show the platform button glyphs on Inventory and Shop.
  Hide the Shop glyph when a nearby interaction uses the same button. Opening Shop
  focuses Featured when visible and Materials otherwise. Keep directional focus inside the menu.
- A/Cross on an Inventory card moves focus to the available primary action or Info.
  A separate activation is required to use that control. In Shop, A/Cross opens
  the Material quantity dialog or another offer's preview. B/Circle dismisses one layer at a time, restoring
  the originating control or card before closing the menu from the grid. Keep
  LB/RB tab changes out of confirmations and secondary menus.
- In **Manage Base**, move through eligible slots with the D-pad. A/Cross on a slot focuses
  its action. Activate again for the dialog. Focus the element picker for builds and Cancel
  for unlocks and dismantling. Keep focus inside each dialog. B/Circle dismisses one layer
  at a time, returning through the action and selected slot before closing the panel.
- In **Manage Shrine**, navigate between the Shrine, unlocked slots and basin. A/Cross on a
  map target moves to its action or Info. B/Circle steps back through the dialog, action,
  selected card and overview. Moving focus alone cannot submit a command.
- When the development Hotbar is visible, show one gold outline at the selected slot,
  including empty slots. D-pad navigation in menus leaves the Hotbar selection alone.
- Hold the nearby prompt for one second to open Manage Base, Manage Shrine or the Crafting
  Station. Releasing early cancels the hold. Keep menu actions and closing immediate.
- Base, Shrine, and Crafting Station menus use the same movement-lock behavior as Inventory:
  opening a menu locks voluntary movement until it closes. This does not pause production or
  started crafting. The server still validates world access; a menu-open flag is not authority.
- Keep panels and interactive controls inside mobile safe areas, with reachable touch targets,
  flexible layouts, legible text, and device-safe clipping.
- Communicate important capture, ownership, capacity, and action states through text, shape, icons,
  or other cues as well as color.
- Respect Reduce Motion and sound settings. Replace screen shake and flashing with static,
  non-flashing feedback when Reduce Motion is enabled.
- Distinguish pending requests from confirmed results and explain actionable failures. Feedback may
  acknowledge input immediately, but menus cannot present unconfirmed purchases or rewards as owned.
  Responsive combat presentation follows the exception in Technical Design.

## Element artwork

- Use the six full-color gemstone images and palettes in
  [ElementVisuals](../src/ReplicatedStorage/Shared/Configurations/ElementVisuals.lua).
  They match the design system 1.1 masters. Air uses white and silver. Keep the square canvas,
  original orientation, transparent openings and white image tint. Avoid circular frames.
- Use Core for accents, Shadow and Depth for shaded surfaces, Edge for lit edges and Tint
  for element names on a dark field. Keep names readable while artwork loads.
- Preserve portraits and gear previews. Show the gem beside the name or in a clear corner.
  Keep rarity, selection, equipped status and category actions distinct. Starter gear has no gem.

## Category color and actions

- Follow owned cards with one faint, non-interactive outline per free slot in Mythlings,
  Equipment and Materials. Respect server usage including crafting reservations. In Consumables,
  fill the grid to a minimum of 12 cells with the same outlines. This is a display choice only.
- Show available space through the grid. Omit the capacity button, count and summary popup.
  Notify once when a category fills. Keep controller focus on the tab when pressing Up.
  Keep hints where space allows. The backpack toggles Inventory.

- A category's tab icon and enabled primary action use the same semantic color.
- Inventory uses gold for Mythlings, blue for Equipment, green for Consumables and amber for
  Materials. Material Sell uses the amber primary-action treatment.
- Shop mappings are Materials/amber, Featured/pink, and Upgrades/violet. Purchase actions inherit
  the active Shop category color when an eligible offer exists.
- Disabled actions use the neutral disabled treatment, not a faded category fill.
- Inventory entries that are not sellable show no Sell action.
- The neutral **…** opens a compact dropdown directly above the button, aligned to its right edge.
  Draw it on a separate layer without dimming the screen, moving the details or changing Info.
  Dismiss it with **…**, Back or an outside tap. An outside tap only dismisses the dropdown.
  Hide **…** when no secondary action is available and let the primary button fill the row.
  Changing selection, switching tabs or closing Inventory dismisses the dropdown.
- Only show released Mythlings. When the immediate next form is also released, show **Evolve**
  disabled until eligible and the required level in **Info**. Otherwise omit the action, level
  hint and preview. Keep the description, level, XP and next-level Yield. Only unassigned,
  sellable copies offer **Sell** in the menu.
- A saved Shrine assignment whose form is unavailable shows **Assigned** and **Unassign Mythling**
  with a warning that the worker cannot be reassigned yet. Omit its identity, portrait and model.
- Equipment uses **Equip** or **Unequip** with **Sell** in the menu when eligible.
  Materials use **Sell** with **Discard** in the menu. Keep the existing confirmations.
- Show collected potion stacks in Consumables, with their descriptions and effects in **Info**.
  Only the Studio Consumables preview uses **Add to Hotbar** for unslotted sample potions.
  Slotted potions use **Move Slot** with **Remove from Hotbar** in the menu.
- Destructive confirmation actions remain red regardless of category.
- Client UI may present planned action placement before its server endpoint exists, but the action
  must remain disabled and must never fake an authoritative mutation. This applies to included
  launch features; it does not override the requirement to hide deferred systems.

## Menu empty states

- Empty Inventory tabs keep their usual grid of free slots. Hide the details and item actions
  while there is no selection. Keep controller focus on the tab.
- When a Shop tab has no offers, replace the grid/details composition with one centered,
  full-body empty state. Do not leave blank artwork, placeholder statistics, or action controls
  visible.
- Use the category's icon and semantic color, a direct title, and one concise acquisition hint.
- Do not add a call-to-action button when acquisition requires returning to world gameplay.
- Preserve the panel dimensions so switching between empty and populated tabs does not move the
  menu.
- Use the same directional page transition for every tab change, whether either tab is empty or
  populated. Empty-state content must not appear only after the page transition starts.
- Treat loading, synchronization failure, and confirmed empty results as different states. Do not
  flash the empty state before the first authoritative snapshot resolves. After a failure, retain
  any last confirmed view and show that it is unavailable or awaiting synchronization.

Approved Shop copy:

- Upgrades, once all three categories are fully upgraded: **Maximum Inventory capacity** — All
  Inventory upgrades purchased.

Materials has no normal empty catalogue state: all six are listed, including sold-out entries.
Missing catalogue data uses the loading or synchronization-failure treatment, including missing
upgrade definitions when the player has not purchased every upgrade.
