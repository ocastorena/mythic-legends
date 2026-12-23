# Mythic Legends — UI Guidelines

This document owns player-facing menu behavior, visual conventions, accessibility, empty states, and
feedback. Follow the [GDD](GDD.md) for gameplay and launch scope and [Technical
Design](TECHNICAL_DESIGN.md#ui-composition-and-ownership) for UI architecture and code ownership.
Keep presentation consistent across Inventory, Shop, Shrine, Crafting Station, and future panels
unless a feature-specific design explicitly overrides these conventions.

## Launch scope

- Launch Inventory tabs are Materials, Mythlings, and Equipment. The Consumables tab and six-slot
  Hotbar are introduced with the future Consumables update; do not show empty or disabled
  placeholders for these deferred systems in the launch UI.
- Launch Equipment types are swords and separate Shields. Show no additional-archetype catalogue
  entries, filters, controls, or placeholders; two-handed Equipment arrives in future updates.
- Luck, Lucky Yield, and Passive Traits are deferred. Show no launch Luck or Trait statistics,
  acquisition rolls, bonus indicators, filters, controls, or locked placeholders. Mythling production
  follows its named form and XP level, with the same rate online and offline.
- Mythling and Equipment stage numbers are internal design/configuration shorthand. Do not expose
  them as badges, filters, or numbered suffixes in item/form names. Show actual names, rarity,
  elements, and relevant statistics. Evolution and future Equipment-upgrade previews identify the
  named result and its changes. Mythling XP levels and Shrine levels remain visible.
- Launch Equipment includes the wooden starter pair and first crafted element variants. Show no
  Equipment Upgrade action, later-upgrade recipes, or locked upgrade placeholders; Equipment
  upgrades arrive in future updates.
- Equipment rarity is included in the launch UI. Show the item's confirmed rarity as a labeled value
  alongside its name, type, and element, keeping rarity distinct from element color.
  Each named item has one fixed rarity; resolve it from that item's metadata in recipe previews,
  Shop offers, active jobs, completion feedback, and Inventory. Identify the wooden starter pair as
  plain starter gear with Common rarity; all first-crafted elemental swords and Shields have Rare rarity. Use the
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
- The originally granted sword and shield allow Equip/Unequip but show no Sell or Discard action.
  Clearly identify them as retained starter gear. Unequip puts the item away without removing
  ownership or freeing an Equipment slot. Launch uses the existing Equipment inventory; do not show
  a storage-box interface or placeholder before its future update.
- Crafting Station menus show recipes and one active Equipment job. Jobs are not a separate
  Inventory tab. Waiting queues and station upgrades arrive in future updates.
- The Base menu builds only Shrines and shows Gold plus fixed Material-mix costs for additional build slots. Count
  only constructed Shrines in the build-space display: a fresh Base shows **0 / 2** used even with
  its included Crafting Station. Keep this distinct from a Shrine's Mythling assignment slots.
- Each expansion preview shows **+1 Shrine slot**, its Gold and required Material amounts, and the resulting unlocked
  capacity, up to **6 slots**. Keep used/unlocked capacity separate from this maximum. Once all six
  are unlocked, show **Maximum build slots unlocked** with no further purchase action or price.
  Dismantling reduces occupied slots without reducing the displayed unlocked capacity.
  Show each required element and owned/needed quantity; do not offer substitute-Material choices.
- Each Shrine has one **Upgrade** action for its next level, with a preview of assignment slots
  and storage before/after plus its Gold and matching-Material costs. Levels 1/2/3 offer 1/2/3
  Mythling slots; show **Maximum Shrine level** at level 3 without another purchase action.
  Keep Shrine levels distinct from Mythling XP levels and Base build slots. Do not show
  separate worker-slot/storage upgrades or promise an immediate production increase from an empty
  new slot.
  Read storage capacity from the confirmed Shrine level. The daily collection target is a tuning
  reference, not a guaranteed 24-hour countdown or a capacity that changes with assignments.
- The permanent Station's Proximity Prompt opens crafting from the first join. Show no Station
  purchase, construction, unlock, Sell, or Dismantle action. Equipment recipe details retain their
  own Gold and Material requirements; an included Station does not waive crafting costs.
  Read recipe duration from configuration (initially one minute); an active job's countdown follows
  its recorded server deadline, including after reconnect or a later recipe change.
- Group launch craftable Equipment variants under **Swords** and **Shields**. Each entry's details
  show six labeled element choices. Selecting one updates the variant name, fixed rarity, preview, matching
  Material requirement, owned quantity, Gold cost, and craft time. Use the approved name for each
  element's Sword and Shield: **Vulcan** (Fire), **Triton** (Water), **Atlas** (Earth), **Aura** (Air),
  **Sol** (Light), and **Nyx** (Dark). The plain starter pair remains **Wooden Sword** and
  **Wooden Shield**.
- Show that all launch swords share the wooden sword's base statistics, with each crafted sword
  adding its element's automatic effect. Crafting, Shop, and Inventory previews briefly describe
  that effect, following the [GDD effect definitions](GDD.md#elemental-sword-effects): Fire drains
  Stamina, Water slows walking, Earth roots movement after landing, Air increases horizontal push,
  Light weakens outgoing horizontal push, and Dark returns some attacker Stamina on an accepted,
  unblocked hit. Use configured values when showing magnitudes or durations. The wooden sword has
  no elemental effect. All crafted Shield variants share gameplay values and have no elemental
  abilities; their improvement over the wooden Shield is Stamina efficiency. Future upgrades may
  develop different base statistics; their detailed UI remains to be designed.
- Variant choices remain inspectable when unaffordable; disable Craft with the specific shortage
  or capacity reason. Spend only the selected variant recipe's listed inputs. A change in Inventory
  must not silently select another variant or substitute its Materials.
- Use element names alongside variant colors, retain the Equipment category's action color, and
  show the item's name, element, and fixed rarity in Inventory, active jobs, and completion feedback.
  Grouping the crafting catalogue does not merge owned Equipment copies or their capacity use.
  Plain starter gear has no element selector; an owned item's element cannot be changed through its
  detail view.
- Show job completion as a confirmed grant to Equipment, with the station ready for another recipe.
  Do not add a Claim button or an awaiting-claim slot.
- Where capacity is shown or blocks collection, distinguish owned items from space reserved for the
  active Crafting Job's output/refund. Identify the job holding that space and explain that it is
  released when the job resolves; spending Materials does not necessarily free their capacity.
- Shrine Collect opens a quantity picker showing the stored amount, available Inventory room
  and selected quantity. Provide whole-number entry, minus/plus, 100, 500, 1,000 and Max,
  plus Cancel and Collect. Disable unavailable presets. Max respects both storage and room after
  reservations. Show the confirmed transfer and remaining storage. If nothing fits, show why.
  Keep selling in Inventory.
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
- Put Dismantle in the Shrine menu's secondary actions. Explain that assigned Mythlings and stored
  Materials must be removed first. Its confirmation states that the building and its upgrades are
  lost without a refund; display no implied refund or reusable-building reward.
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
- The Shield control indicates when Stamina is below the configured guard minimum. A depleted Shield
  must lose its protective presentation immediately when the server removes protection.
  Outline a queued or raising Shield with a thin gold ring. Reserve the pressed symbol
  for confirmed guard. Keep the button in place through recovery and lowering.
- Ordinary player-body collisions use Roblox's normal physics response. Do not present them as
  sword hits or Shield blocks, or show a contact Stamina cost or immunity activation.
- Attack and Shield controls reflect mutually exclusive actions: raising, holding, and lowering the
  Shield block attacks, and an active swing blocks Shield activation. Ending protection early must
  not make Attack appear available before lowering finishes.
- Attack and Shield controls are available only in the Arena; new hits require both players to be
  inside. Leaving sheathes equipped items without changing the saved Loadout. Existing active or
  pending elemental effects remain readable outside the Arena, and Stamina stays visible while
  Fire continues there. Crossing the boundary or changing Equipment must not visually clear,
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
  return, without clearing an existing effect; misses and rejected hits show no granted benefit.
- Following the [GDD Shield rules](GDD.md#shield-actions), the Stamina display must not animate
  regeneration while the Shield is raising, raised, or lowering. Lowering must not visually credit
  time spent guarding as recovered Stamina. Reflect server-confirmed recovery from the fully lowered transition without
  adding a visual waiting period after release or guard break. Recovery continues during sword
  attacks and cooldowns while the Shield is fully lowered; do not pause the display for those
  actions or refill it on Equipment changes or Arena entry/re-entry.
- These are target launch rules; existing prototype screens must be aligned during implementation.

## Shop presentation

- Show **Materials**, **Featured**, and **Upgrades**. Materials lists all six normal elemental
  Materials; Featured rotates existing first-crafted swords and Shields; Upgrades retains eligible
  Inventory-capacity purchases. Keep Shrine construction and structure upgrades in their world menus.
- Inventory upgrade details show capacity before/after, Gold cost, and all six normal Materials in
  the fixed recipe with individual owned/needed quantities. Explain specific shortages and protect
  crafting reservations;
  no element substitution or payment-Material selector is offered. A full Inventory does not block
  an upgrade when all costs are already owned. Confirm the resource deductions and capacity grant
  together from the server; upgrades have no Material/Featured restock allowance. Show only the
  next sequential upgrade for each category. Once its two upgrades are owned, show **Maximum
  capacity** for that category with no purchase action; do not imply a refresh will unlock more.
- Material details show name, element, owned quantity, unit Gold price, selected whole quantity,
  total Gold cost, and **Your stock remaining**. A missing elemental Shrine does not disable Buy.
  Limit the quantity selector to current stock, affordability, and unreserved Inventory capacity;
  server validation still decides the purchase. Never silently reduce a submitted quantity. The
  initial allowance is 10 of each Material per player per refresh, independent of Base size.
- Featured details identify the exact named Equipment, element, fixed rarity, statistics, sword
  effect where applicable, Gold price, and personal stock. Make clear that it is a finished item
  delivered to Equipment Inventory. Retain the same item identity, statistics, and effect as its
  crafting entry; buying does not auto-equip it or start a Crafting Job. Do not show later Equipment
  tiers or deferred archetypes.
- Show one server-derived **Refreshes in** countdown for Materials and Featured. At zero, request
  the current authoritative view; the timer alone cannot replenish displayed purchasable stock.
  The initial interval is one hour (60 minutes), resolved from server configuration. Featured
  rotates one matching sword-and-Shield pair through **Fire → Water → Earth → Air → Light → Dark**,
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
  required for restocking. Initially, Featured shows one matching sword and Shield with one copy
  of each per player.
- Buy uses the selected offer, quantity, and displayed price. Show pending feedback and confirm
  delivery, Gold, and stock from the server result. If an offer expires or changes while selected,
  update the view and require a fresh Buy action; do not apply the previous action to its replacement.
  Loading or synchronization failure uses the existing distinct states, without implying empty stock.

## Equipment cards and hand selection

Follow the [Equipment compatibility rules](GDD.md#equipment-compatibility).

- Show all owned copies in each gallery without sort or filter buttons. List Mythlings newest
  first and Equipment with the starter pair first.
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
- Keep hand indicators on the cards without separate Sword Slot and Shield Slot panels.
  Only equipped cards carry
  a letter-only badge showing **L** or **R**. Show **L R** on one badge for a two-handed item.
  Hand badges follow confirmed ownership and loadout data, independent of card selection.
- Match the Mythlings preview, information button, headline, two stat tiles and action row.
  Swords show Elemental Effect, Stamina Cost and Attack Interval. Shields show Blocks at Full
  Stamina, Stamina per Block and Minimum Guard Stamina. Keep brief effect text on elemental swords.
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
- Use blue **Equip** or **Unequip**. Show the sale action through the neutral overflow control
  only for eligible unequipped items. Never offer Sell or Discard for the protected wooden pair.
- When an item needs an occupied hand, name the incoming item and ask which item to put away.
  Show the current item art and name beside each legal left or right hand choice. When replacing
  a Shield with a Shield, offer only the current Shield. Explain how replacing a sword with a
  Shield leaves the other sword on the right.
- Keep the dialog in safe bounds, with large touch targets and controller focus contained inside.
  Focus Cancel initially. Cancel, Back or tapping the backdrop leaves the loadout unchanged.
  Restore focus and wait for server confirmation before changing hand indicators.
- Future two-handed entries explain that equipping one puts both held items away. Disable Shield
  Equip with the reason while both hands hold one weapon. Keep the guard control unavailable.
  No future archetype entries or attack controls appear in the launch catalogue.

## Accessibility and feedback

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

## Category color and actions

- Follow owned cards with one faint, non-interactive outline per free slot in Mythlings,
  Equipment and Materials. Respect server usage including crafting reservations. Keep wholly
  empty categories on their guidance screen. Consumables have no cap or empty slots.
- Show available space through the grid. Omit the capacity button, count and summary popup.
  Notify once when a category fills. Keep controller focus on the tab when pressing Up.
  Keep hints where space allows. The backpack toggles Inventory. Keep close buttons on
  details and popups only.

- A category's tab icon and enabled primary action use the same semantic color.
- Launch Inventory mappings are Mythlings/gold, Equipment/blue, and Materials/amber. Material Sell
  uses the amber primary-action treatment. Consumables/green is retained for its future update.
- Shop mappings are Materials/amber, Featured/pink, and Upgrades/violet. Purchase actions inherit
  the active Shop category color when an eligible offer exists.
- Disabled actions use the neutral disabled treatment, not a faded category fill.
- Inventory entries that are not sellable show no Sell action.
- The neutral **…** opens a compact dropdown directly above the button, aligned to its right edge.
  Draw it on a separate layer without dimming the screen, moving the details or changing Info.
  Dismiss it with **…**, Back or an outside tap. An outside tap only dismisses the dropdown.
  Hide **…** when no secondary action is available and let the primary button fill the row.
  Changing selection, switching tabs or closing Inventory dismisses the dropdown.
- Mythlings with a next form show **Evolve**, disabled until eligible. Show the required
  level in **Info** alongside the description and next-level Yield. Only unassigned,
  sellable copies offer **Sell** in the menu.
- Equipment uses **Equip** or **Unequip** with **Sell** in the menu when eligible.
  Materials use **Sell** with **Discard** in the menu. Keep the existing confirmations.
- In the Studio-only Consumables preview, use **Add to Hotbar** for unslotted potions.
  Slotted potions use **Move Slot** with **Remove from Hotbar** in the menu.
- Destructive confirmation actions remain red regardless of category.
- Client UI may present planned action placement before its server endpoint exists, but the action
  must remain disabled and must never fake an authoritative mutation. This applies to included
  launch features; it does not override the requirement to hide deferred systems.

## Menu empty states

- When a tab has no items or offers, replace the grid/details composition with one centered,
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

Approved Inventory copy:

- Mythlings: **No Mythlings yet** — Capture Mythlings in the Arena.
- Equipment: **No Equipment yet** — Craft Equipment at your Crafting Station.
- Materials: **No Materials yet** — Collect Materials from your Shrines.

Add Shop acquisition hints when purchases are available. The Studio preview uses this copy.

- Consumables: **No Consumables yet** — No potions are currently available.

Approved Shop copy:

- Featured: **No Featured offers this refresh** — New offers arrive at the next refresh.
- Upgrades, once all three categories are fully upgraded: **Maximum Inventory capacity** — All
  Inventory upgrades purchased.

Materials has no normal empty catalogue state: all six are listed, including sold-out entries.
Missing catalogue data uses the loading or synchronization-failure treatment, including missing
upgrade definitions when the player has not purchased every upgrade.
