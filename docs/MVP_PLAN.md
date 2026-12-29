# Mythic Legends MVP plan

**Current focus — win a contested Mythling and see it in your collection.** Use the wooden
Sword & Shield and existing Arena roster. Check Shield pressure during contested captures.
The [remaining combat additions](#combat-after-the-mvp) follow the MVP.

## Core loop playtest plan

### 1. Make the wooden Shield feel responsive

- [x] **Activate guard immediately and hold position.** The server protects on an
  accepted press, including full-size sword contact. In the two-client
  [pressure test](../tools/StudioShieldPressure.lua), the defender and server measured
  0.000 studs of horizontal movement on all three wooden Shield blocks. The last block
  still broke guard and granted immunity. Earlier raise delays, bubble expansion and
  slide distances below describe previous builds.
- [x] **Speed up the raise and bubble.** Unpublished Studio version 3688 uses a 30 ms
  raise blend, an earlier lift and a 75 ms visual expansion. Solo keyboard tests measured
  334–366 ms from press to full size across three trials, down from 433–478 ms in two
  baseline trials. At 122 ms simulated ping, the shell appeared 2 ms after protection
  replicated and reached full size 433 ms after input. A quick tap produced no shell.
  Normal lowering and Arena exit removed it with protection.
- [x] **Keep sword contact separate.** The invisible queryable part keeps its original
  180 ms expansion. Two scripted clients saw a hit during raising and a block after
  activation. A separate duel showed two ripples, one fracture and a clean hit on both
  clients. The third block ended guard. No shell remained after break.
- [x] **Use Shield Strength for blocks only.** The wooden Shield has three charges.
  Holding it pauses recovery without draining it. Each block spends one charge and
  increases pressure. The final block protects before guard breaks. Attacks and chains
  remain available at zero charges after lowering.
  Two Studio clients ran the [pressure test](../tools/StudioShieldPressure.lua) on a
  landscape iPhone 16 Pro Max simulator at 123 and 402 ms ping with jitter and loss.
  The blocks moved the defender 7.92, 8.91–8.92 and 9.83–9.90 studs. Both runs confirmed
  a two-cut attack during recharge, the first full charge at 3.05 seconds, paused partial
  progress under guard and full recovery on release. A press on the ring raised guard.
- [x] **Keep a counterattack through delayed guard release.** A voluntary release
  now gives a timely tap until the matching lowering timeout if the ordinary buffer
  would expire first. At 397 ms ping, the attacker saw protection end 511 ms after
  tapping and landed one counterattack. All 14 sword and input trials passed on
  a simulated mobile connection.
- [x] **Enlarge the wooden Shield.** The Studio face mesh is 7% taller and wider.
  The handle, attachment offsets, depth and hitbox are unchanged. Checked the running
  grip, sword clearance, guard pose and back mount on the test avatar.
- [x] **Add the hybrid guard.** Unpublished Studio version 3690 replaces the previous
  movement with custom R15 keys. Guard now has a 120 ms minimum, a 60 ms settle,
  a 50 ms bubble expansion and a 150 ms release. Verified the server timing boundaries,
  early cancellation and continuous pose through the raise-to-hold transition. In a
  scripted duel the server activated after 134 ms and both clients saw the brace,
  release, two normal blocks and the final break.
- [x] **Keep block feedback readable under latency.** Two- and four-client Studio
  tests covered 75 ms each way and simulated mobile delay, jitter and loss. The
  ripple stayed on the sliding shell. The wooden Shield showed a cracked
  rose rim before its final block, then shattered once and lowered. All four clients saw
  the correct outcomes when the same swing launched a second opponent. Replaying
  the old guard's break notification left the next guard intact.
- [ ] Compare manual guard timing from both sides of a duel under latency and check
  clearance with different avatar outfits.

### 2. Show capture progress around the Mythling timer

- [x] **Make every Mythling countdown circular.** Only the active contest shows
  a green outer ring for the player and a red inner ring when a rival has progress.
  Both rings have equal widths and fill clockwise inside the existing timer without
  resizing it. Omit outlines, labels and percentages.
- [x] **Keep progress readable during displacement.** A scripted launch from 18 to 21.1
  studs in a 20-stud ring showed progress draining to zero. A normal jump retained progress.
  Reset cleared the display. A simulated full Inventory showed **Inventory full**, and a
  scripted overtime transition kept both rings visible.
- [x] **Show the strongest rival for this ring.** Three Studio clients verified late entry,
  lead changes, preserved decay in the old ring during a ring switch, re-entry and cleanup
  after capture. Predictions stop at 99%. The server alone awards the capture.

### 3. Playtest control of the ring

- [x] **Shorten sword launches.** Unpublished Studio version 3713 uses 36 horizontal
  and 48 vertical studs per second, down from 56 and 58. Two scripted clients repeated
  three center hits, three outward hits from 18 studs and two inward hits per setting.
  With immediate return input, average travel fell from about 57 to 31 studs. Center
  re-entry took 1.82 seconds instead of 3.19, and outward re-entry took 2.69 instead
  of 4.09. Both inward hits kept the defender inside with progress filling.
- [x] **Check control after contact.** In one race per setting, a single center hit
  overturned a four-second lead at the old values. At the new values the defender
  returned 8.9 percentage points ahead and won. A normal jump preserved progress.
  Before pressure tuning, three wooden Shield blocks from center moved the defender to 9.6,
  19.1 and 28.6 studs. The third ended guard and started decay.
- [x] **Identify the strongest rival.** A small red triangle follows the rival shown
  by the red ring while both players are inside. Four scripted Studio clients verified
  lead changes, tied rivals, separate contests, re-entry, reset and capture cleanup.
  A staged eight-avatar phone preview checked visibility beside active Shields.
- [x] **Distinguish capture gain and decay.** In unpublished Studio version 3720,
  two scripted clients verified the moving mint tip, one pulse per exit, darker green
  during decay, re-entry and cleanup. The leading player's ring glowed from 90%.
  Simulated Reduce Motion kept the pulse and glow colors steady.
- [ ] Verify a normal jump preserves tie priority.
  Leaving for three seconds should cost three seconds of earned progress, and returning
  starts a new visit for ties. Check occupied overtime, empty overtime and exact ties.
- [ ] Run four- and eight-player contests on desktop and phone layouts. With sound off,
  players should be able to tell whether guard is active, who leads and whether they
  are gaining or losing progress. Use these results to decide if combat tuning is needed.

### 4. Finish the capture and collection loop

- [x] **Reduce the Arena to six available Mythlings.** Unpublished version 3753 plays
  Happy with mint sparkles on arrival. A solo Studio test replaced six simultaneous
  expirations in under 0.01 seconds while a captured Glimpup walked home. The client
  saw all 18 observed arrivals play and clean up. Earlier tests below used 12 contests.

- [x] **4A. Celebrate the capture.** On a confirmed capture, the floor ring turns gold
  and fades with the timer. A short burst, rising stars and a spatial chime accompany Happy.
  Two-client Studio tests checked both views, marker cleanup, refill and the start of Walking.
  A mobile recording checked Sparcub. Simulated Reduce Motion kept the glint stationary.
- [x] **4B. Show personal results.** Four Studio clients verified one Plipole capture.
  The winner saw its portrait, name, Common rarity, level 1 and 0 XP. The rival inside
  the ring and the rival losing progress outside saw the winner's name. The spectator
  received no result. The win card survived a competing rival notice and faded on its own.
- [x] **4C. Send the Mythling home through a golden portal.** Two Studio clients followed
  a contested win to the owner's Arena stairs. The winner gained one copy immediately,
  the Arena refilled during the walk and both clients saw the crossing and cleanup.
  During Sparcub's walk, the winner started another capture and reached 10.5% progress.
  A winner reset during Mewisp's walk, retained the new copy, then disconnected.
  The remaining player saw the portal complete and clear.
  Eight simultaneous staged routes verified all entrances. Simulated Reduce Motion kept
  the gate stationary without a trail or rotating arcs.
- [x] **4D. Verify the collection in Studio.** Unpublished version 3740 opens Inventory
  on the newest catch and shows each copy's saved level and XP. On the Galaxy A06
  simulator, a second Spriglet arrived while the level 6 copy stayed selected at 75 XP.
  Reopening selected the new Common Spriglet at level 1 with 0 XP. With 23 slots in
  use, a second Mewisp filled slot 24. Another ring showed “Inventory full” and stayed
  available past the full capture duration.
  Two scripted Studio clients tied for Glimpup. The winner kept the same copy through
  reset during the escort and the rival received none. Each then won a separate ring
  in the same server update. All 12 contests were available at the first check after
  both the single and simultaneous wins, within the three-second refill target.
- [ ] Verify a real same-account rejoin across servers before release. Releasing and
  reopening the same Studio mock profile retained Mewisp's ID, form, level and XP.
  Studio assigned the replacement multiplayer client a different user ID.
- [ ] Finish with a normal-controls playtest from entry through a contested win,
  Inventory check and return to the next ring.

## PvP presentation plan

**Goal.** At normal Arena camera distance, a player watching with sound off can tell when
a swing is coming, whether it connected or was blocked, and where the defender is going.
Use bold poses, sharp shapes and short bursts that leave the Capture Ring visible.

### First playtest with the wooden pair

- [ ] Record the current swing, miss, hit and block from both players’ views. Use the same
  camera distance and positions for the comparison. Include a defender at the edge of a ring.
- [x] **Make contact readable first.** Unpublished Studio version 3669 uses a tapered ivory
  and gold arc, a small local contact glint, gold rays on confirmed hits and cyan ripples on
  blocks. This version used the original 45 ms contact pause. Solo Studio checks covered
  actual swings, raising and lowering guard, simulated hit and block messages, unconfirmed
  glints and cleanup. Check replication and the last paid block with two players.
- [x] **Connect launch to landing.** Unpublished Studio version 3673 adds recoil, a tucked
  roll, smoke puffs, speed lines, a low dust fan and bent-knee recovery. Solo Studio tests
  used simulated reaction and impact events. Normal and Air-strength launches each produced
  one touchdown. A second hit during flight replaced the first pose and the final landing
  fired once. A braced Shield slide produced no smoke or landing dust.
- [ ] Check visibility with different avatar outfits, respawns and frame time during
  simultaneous launches on physical phones.
- [x] **Polish the swing and guard animations.** Unpublished Studio version 3677 adds a
  shoulder wind-up, cross-body follow-through, forward Shield raise, breathing hold and
  relaxed release on the wooden pair. Solo tests compared blade and hitbox positions at
  matching clip times, checked the guard markers, and verified that an early release
  granted no protection and two clicks 115 ms apart produced one swing. The wooden Shield
  grip and size were adjusted in version 3678. The player confirmed the smaller equipped
  arm swing from version 3681 looked good in a two-player test.

### Phase 4 combat feedback

- [x] **Distinguish the final block.** Unpublished Studio version 3686 adds a collapsing
  cyan shell, fractures, fragments and recoil when a paid block ends protection. A scripted
  three-client Studio test confirmed all three blocks. The attacker, defender and
  observer each saw two ripples, one fracture, no impact for the miss and one clean hit.
  Only participants received camera movement. Duplicate reports produced no extra effects.
- [x] **Reduce post-impact bounce.** Ten solo trials produced one landing each. Stopping
  distances were 57.8–60.3 studs for six wooden launches and 66.8–69.3 for four simulated
  Air-strength launches. The existing recovery follows 0.12 seconds of supported settling
  on hard landings. Launch force, guard cost and immunity settings are unchanged.
- [x] **Check overlapping fights.** Four Studio clients in two simultaneous scripted duels
  each counted seven sword impacts, seven landings, two normal blocks and one fracture.
  No effects remained at cleanup. Server-observed unblocked travel ranged from 55.3 to
  63.7 studs. The three Shield slides measured roughly 9.6 studs each.
- [x] **Show available blocks on mobile.** The Shield button ring shows complete charges
  as thick colored segments and partial recovery as a thin white arc. The ring remains
  visible while broken. A static exclamation mark warns of the final block.

### Sword & Shield playtests

- [x] **Align wooden sword contact with the visible blade.** Two Studio clients exercised
  15 touch attacks with network simulation off. The mounted box followed the guard and tip
  within 0.000002 studs across 475 sampled poses. Nine clean hits (including a moving swing)
  and two blocks each generated one report and one confirmed impact. Side, rear, out-of-range
  and interrupted swings sent none. Hair and scarf contact alone did not consume a swing.
  Check physical devices and simulated latency separately.
- [x] **Check the original mobile button on press (superseded by playfield taps).**
  Three scripted Studio sessions with the iPhone 16
  Pro Max simulator and network simulation off recorded 26 swings before release. Holds,
  drags and simultaneous touches produced no extra swings. A second press at 934 ms was
  ignored through release. A fresh press at 1,034 ms worked. Guard and open menus prevented attacks.
- [x] **Separate blade contact from confirmed hits.** Attacker, defender and observer each
  received one full sound and effect per accepted impact across ten clean hits, four ordinary
  blocks and two final blocks. Two simulated stale contacts produced only the attacker's
  blade glint and quiet tap. Misses produced neither.
- [x] **Investigate the opening miss at 4.5 studs.** With 75 ms delay each way, the server
  saw the intended spacing after test placement while the attacker still saw the defender
  about 428 studs away during the blade sweep. The original trial lacked a client position
  trace. Its server distance alone could not establish contact. After checking both views,
  seven swings per setting connected once each with simulation off, 75 ms each way and
  the Standard Mobile (4G/LTE) preset. These included four Arena re-entries per setting.
  Each 7-stud control missed with the earlier idle pose. In the combat stance a forward
  hand can meet the blade at 7.5 studs. The [Studio regression test](../tools/StudioSwordContact.lua)
  checks both players' first swings and uses 10 studs for a clear miss.
- [x] **Check moving and jumping targets.** A runner's head grazed the padded contact box
  about 303 ms into a swing. Testing earlier blade positions against the latest head position
  missed the overlap. The detector now samples both at the same instant. In 36 scripted
  two-client trials with 75 ms delay each way or the Standard Mobile preset, a separate
  check interpolated the blade from its Trail attachments and the observed R15 body boxes.
  All 19 overlaps produced one report and one confirmed hit. The 17 clearances produced none.
  Cases included lateral runs, approach, retreat, rising and falling jumps, running jumps
  and an advancing attacker. This checks contact geometry in Studio.
- [x] **Verify crowded sword fights in Studio.** Four clients used 75 ms delay each way and the
  Standard Mobile preset. Across 25 touch swings the server confirmed 23 unblocked hits and
  six blocks, including two final blocks. Both races for the same defender gave one launch.
  Nine swings reached multiple defenders. A bystander's accessory no longer blocked
  contact. A solid wall still did.
  All clients logged the expected reaction, sound and effect for their role. A separate
  landscape phone preview exposed close-range occlusion. Moving the blue ripple to the visible
  side of the bubble and lifting the gold burst kept them visible behind the attacker.
- [x] **Check knockback and recovery under latency.** At 75 ms each way, a jumping target
  rebounded 5.24 studs above standing height. Braking before floor impact reduced that
  rebound to 0.20 studs in the repeat trial. Each of seven jump launches landed once.
  With four Studio clients on Standard Mobile, 13 swings produced 15 launches and three
  Shield slides of 9.83–9.90 studs. The three-target swing launched all three players.
  Walls and other players interrupted travel. Replaying an old slide during a launch or
  an old launch during a slide left the current reaction intact. All 15 launches landed
  once and restored control. No slide or launch constraint remained active. With network
  simulation off, a defender sliding off a ledge kept falling through recovery, and a
  reset during launch left the new character free to move.
- [x] **Check launch poses and impact effects in Studio.** With 75 ms delay each way, an
  ordinary jump could consume the turn before the launch appeared on the attacker's client.
  The repeat showed a turn and one dust burst on both clients for each of five launches.
  On a ledge, the visible avatar now follows the fall instead of hovering at the original
  floor height. Four clients on Standard Mobile also exercised simultaneous fights, mixed
  hits and blocks, a final paid block, misses and three-target strikes. Reduce Motion
  kept the avatar upright, suppressed the ribbon and flight smoke, and retained landing dust.
- [x] **Check combat audio in Studio.** Two clients at 75 ms each way and four with simulated
  mobile delay, jitter and packet loss heard distinct strikes, blocks, final blocks, launches
  and landings. Playback checks found one full impact per confirmed target on each client,
  including a three-target swing. Misses and immunity rejections produced no full impact.
- [x] **Preserve the player's zoom.** Both Studio clients measured zero camera pullback
  and zero field of view change during finisher launches. Sideways and vertical framing
  remain active. This supersedes the previous zoom behavior.
- [x] **Check earlier combat camera effects in Studio.** With two clients at 75 ms each way and four
  under simulated mobile latency, jitter and loss, the camera tightened on confirmation and
  widened on observed takeoff. A three-target swing produced one bounded zoom. Observers,
  misses, rejected hits, locked cameras and Reduce Motion received no added movement.
  The view recovered after interruptions and preserved a field of view changed mid-launch.
- [x] **Check sword swings and trails in Studio.** Two clients at 75 ms each way and four
  with simulated mobile delay, jitter and packet loss saw the edge follow the blade tip
  through the last contact sample. Running into range, jumping targets, mixed blocks
  and hits, and simultaneous swings left no stray trails. A three-target cut drew one arc
  through the attacker's pauses. Interrupting a swing cleared the arc on both clients.
  Reduce Motion kept only a thin edge.
- [x] **Tap the playfield and chain a second sword cut.** On the landscape iPhone 16 Pro Max
  simulator, two clients at 75 ms each way verified that a camera drag never started a swing
  and a buffered sweep hit an opponent missed by the opener. Four clients under mobile
  delay, jitter and packet loss exercised simultaneous chains, moving targets, held movement,
  repeated taps, blocks and multi-target cuts. A follow-up arriving 117 ms early waited for
  the server deadline and hit once.
- [x] **Recover after a launch.** All six landing trials passed with two Studio clients on
  the phone simulator across simulated 4G and 3G connections. Checkpoints included steering,
  buffered attacks and guard input during recovery. Hard landings take 200 ms to recover
  and short drops take 100 ms.
- [x] **Check sword cuts during normal jumps.** Two Studio clients verified that jumping
  preserves the opener and linked sweep. Facing away at 4 studs, both landings produced
  no reports, reactions, pauses or Shield cost. Direct blade hits with each cut launched
  at 36 horizontal and 48 vertical studs per second. Each block spent one charge.
- [x] **Check paired hit freezes.** Two simulated phones with 4G latency verified that the
  attacker and defender pause on contact and release before launch or slide. A miss did
  not pause either player.
- [ ] Compare the same situations on a phone and desktop, then with several fights nearby.
  Try quick double taps and off-center running targets. Check that the opener leaves
  movement and camera control intact and the sweep follows the player's new facing.
  Ask testers to call out hit, block or miss with sound off. Check that they can follow
  their own avatar and still see ring progress and Shield Strength.
- [ ] Check attack and guard markers, contact geometry, movement, Shield Strength, immunity, recovery
  and capture against the combat rules. Verify one hit per opponent per swing, the final paid
  block and knockback out of a ring. Check interrupted clips, reset and respawn for lingering effects.

Use the existing [input and animation markers](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Input.lua)
and [impact presentation](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/VFX.lua).
Preserve the [combat contract](TECHNICAL_DESIGN.md#client-reported-sword-combat).

### Combat after the MVP

These three items can wait until after release. The MVP retains all six elemental sets,
their recipes, Inventory and Shop actions, and the existing combat configuration and effect logic.

- [ ] **Perfect blocks.** Explore a reward for raising the Shield just before impact.
- [ ] **Elemental weapon assets and live tuning.** Bind approved models and animations for
  all six sets. Show active effects and keep hit and block shapes consistent. Test and tune
  the [sword effects](GDD.md#elemental-sword-effects) and four-block Shields in live
  multiplayer with both crafted and Featured copies.
- [ ] **New weapon archetypes.** Choose moves and tradeoffs for weapons beyond Sword & Shield,
  including [two-handed weapons](GDD.md#equipment-compatibility).

## What works and where players get stuck

Reviewed the working tree at `bfe99a4` including local changes and Studio place
`140508739035476` on 2026-12-20. All 198 first-party Luau sources matched by checksum.
The initial review covered the open place and a solo session with mock data. The wall
playtest and unpublished save in version 3667 followed that review.

| Area | Evidence |
| --- | --- |
| Arena | The solo session started with 12 contests across all five active Commons. Sparcub entered escort and a new Spriglet restored 12 available contests. |
| Traversal | Bridge0 and BaseIsland0 originally allowed jumps into the void. Both reproductions passed after the wall work below. Studio still reported a 60-player limit for eight Base islands. |
| Progression | The caught Sparcub was level 1 with 0 XP and `legacyPrototype = true`. [Shrine accounting](../src/ServerScriptService/Shared/ShrineAccounting.lua) excludes those historical copies from workers. |
| Base and menus | The Base had two unlocked Shrine slots in state, four prototype stand prompts, and no Base or Station interaction attachment. The six-slot Hotbar was visible. [Shop](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Shop/init.lua) had empty tabs at review time. It now displays read-only offers and upgrade previews. |
| Content | Five of 18 launch forms have active templates. Studio's Equipment folder contains the wooden pair. The server already has [commands and validation](TECHNICAL_DESIGN.md#implementation-alignment) for much of the remaining loop. |

## 1. Make the first trip safe and rewarding

- [x] **Add invisible walls before the drop.** Saved in unpublished Studio version 3667.
  `Workspace.World.InvisibleWalls` contains 166 anchored, transparent collision parts grouped
  by location. Both rails of eight bridges, all eight Base islands, the Arena rim and both
  sides of Fire Island’s loop are protected. Keep this Studio model aligned when moving terrain.
  - Solo playtest passed running jumps and simulated Air-boosted launches on every bridge
    and Base island, plus the Arena and Fire Island. Tests used the client knockback controller
    at 64.4 horizontal and 58 vertical studs per second. A launch still cleared a Capture Ring.
  - All 332 wall ends overlap. The avatar and seven local test copies crossed all eight bridges
    in both directions. Repeated jumps on Bridge0 and BaseIsland0 stayed on the map.
  - Recheck player contact, real multiplayer hits, mobile camera behavior and escort routes
    during release testing. Add walls as the five scenery-only elemental islands become playable.
- [ ] **Verify new captures through Shrine work.** New
  [Arena catches](../src/ServerScriptService/Services/InventoryService/Mythlings.lua) now arrive
  without the prototype flag. Test a real Arena win through assignment, XP and sale eligibility.
  Preserve existing IDs, archived stand assignments, saved output and earned XP.
  Test old saves alongside new catches and prevent double production during migration.
- [x] **Build Fire Shrines from the central altar.** Saved in unpublished Studio version 4003.
  In a solo playtest with mock data, selecting slot 2 kept slot 1 empty and spent 100 Gold once.
  Expanding to slot 3 preserved the first build. After filling slots 3 and 1, a character reset
  kept all three Shrines and the expansion. Locked and occupied requests spent nothing. Checked the menu on
  desktop and in the iPhone 7 and iPhone 17 Pro landscape simulators.
- [x] **Retire the four prototype stands.** Saved in unpublished Studio version 4005.
  The Base spawns without the old models, prompts or menu. The central altar opened Manage Base
  and a Fire Shrine built in slot 2 for 100 Gold while slot 1 stayed empty. Legacy assignments
  and stored output remain in saved data, inactive until a separate migration.
- [x] **Manage a built Shrine.** The owner's **Manage Shrine** prompt opens a map of the
  Shrine. Select a worker slot to assign or unassign a Mythling, the basin to collect a
  chosen quantity, or the Shrine itself to inspect its stats and purchase the next level.
  - In solo Studio play with mock data, removing and reassigning Sparcub retained XP and
    unfinished work. A second Shrine excluded the assigned copy. With two Materials ready,
    cancellation preserved both, collecting one left one, and Max transferred the remainder.
  - A character reset closed the menu and retained the assignment. The server rejected a read
    from the central altar. Earlier desktop and simulated landscape phone checks covered
    Shrine details and dismissal. A separate three-slot UI fixture checked exact copy selection.
- [ ] **Verify Base management across sessions.** Check the saved placement on another island,
  the four sequential expansions, gamepad controls, and access from another player's Base.
  Follow the [Base checks](../README.md#base-request-and-proximity-review) and
  [Shrine menu playtest](../README.md#shrine-menu-playtest).
- [x] **Integrate the Water Shrine.** Build Water or Fire at the altar. Match the world model,
  management prompt, preview, workers and production display to the selected Shrine.
- [x] **Integrate the Earth Shrine.** Use the twin-leaf model in the build picker and on the Base.
  A Studio sample purchase spent ten Earth Materials. Spriglet played Idle on the left pad
  and started production at 12 Earth Materials per hour.
- [x] **Integrate the Air Shrine.** Building it in Studio spent ten Air Materials and placed
  the wind crest and Air biome. Assigning the sample level 3 Fiffi through **Manage Shrine**
  started production at 12.24 Air Materials per hour and earned worker XP.
- [ ] **Finish Shrine and Station interactions.** Add the remaining Light and Dark Shrine models
  and build choices. Extend **Manage Shrine** to those elements and add the individual
  dismantle action. Author the separate
  [Station attachment](../src/ReplicatedStorage/Shared/Configurations/CraftingStations.lua).
- [ ] **Make the next action clear.** From spawn, point players toward the Arena. After
  capture, surface the matching Shrine and its cost. Show production progress and collection
  readiness. Follow the [UI guidelines](UI_GUIDELINES.md) and hide deferred Hotbar and
  Consumable surfaces while preserving saved data.

**Playtest milestone.** A new player using only normal controls captures a Common, spends the
starting 100 Gold on a matching Shrine, assigns that same copy and collects one Material.
Measure against the [first-session targets](GDD.md#early-progression-targets) of 1–3 minutes
to capture, 3–5 to start work and 8–10 to first output.

## 2. Give the player a reason to return to the Arena

- [ ] Test Inventory sales through the existing transaction endpoints. Keep the first worker,
  sell four spare Commons for 100 Gold total and collect ten matching Materials. Confirm that
  retrying a sale cannot grant Gold twice.
- [ ] Open the permanent Station from its prompt. Spend 100 Gold and ten matching Materials
  on one 60-second Sword & Shield job. Show remaining time, cancellation and completion.
  Test full Inventory, refunds and reconnect during crafting.
- [ ] Verify that one set occupies one Equipment slot and that Equip and Unequip change both
  hands together. Preview the sword effect. Without approved combat assets the selected set
  cannot attack, guard or borrow wooden models. Re-equip the wooden set to resume combat.

**Playtest milestone.** Finish the first set around minute 54–56 at base Yield without Shop
purchases or admin help. Equip it and confirm the same owned copy survives reset and rejoin.

## 3. Complete the launch content and economy

- [ ] **Playtest rarity variety in the core loop.** All six active development forms are
  [Common](MYTHLING_ASSETS.md#launch-roster). Finish one element's Rare and Epic forms
  through the [asset pipeline](MYTHLING_PIPELINE.md). Verify portraits, animations,
  placement and capture. In a controlled playtest, offer all three rarities together.
  Watch which rings players choose, whether longer contests feel worth the extra Shrine
  Yield, and what they want to capture next. Test both manual evolutions from a Common
  so players can also reach Epic through Shrine work.
- [ ] Apply the playtest findings to the other five chains. Verify each remaining form
  before enabling the [launch distribution](GDD.md#initial-capture-and-spawn-tuning)
  across all 18 forms (six Common, six Rare and six Epic).
- [ ] Finish the three Inventory categories, Material sale and discard, Equipment sale,
  evolution previews, Shrine upgrades and dismantling, Base expansion and capacity purchases.
  Verify full storage, duplicate elements and recovery after spending all starting Gold.
- [ ] Test Materials, Featured and Inventory Upgrades in the Shop. Check stale offers,
  hourly refresh and personal limits across reconnects. Buy one Featured set for 300 Gold
  without auto-equipping it. Verify that an unequipped crafted or Featured set sells for
  50 Gold and the starter set stays protected. Repeat the first-craft route for all six
  elements and measure saving times.

## 4. Verify before release

- [ ] Set and verify the eight-player cap before full-server testing. Confirm distinct Bases,
  six ready contests before capture opens, and simultaneous replacements within three seconds.
  Exercise overtime, jumping, tie priority and displacement with multiple players.
- [ ] Check ring displacement from the center and edge, Arena exits and guard recovery
  in a crowded fight with the wooden set. Check touch controls, readable pressure cues,
  frame rate and streaming on a lower-end phone.
- [ ] Run automated regression checks for all six sword effects and the crafted Shield's
  four paid blocks. Live elemental combat testing belongs to [combat after the MVP](#combat-after-the-mvp).
- [ ] Use isolated persistent test data to verify leave, shutdown, reconnect, offline production,
  legacy saves, job delivery and purchase retries. Ordinary Studio sessions use mock profiles.
- [ ] Run the [verification suite](../README.md#verification) and record results against the
  [GDD acceptance scenarios](GDD.md#11-acceptance-criteria) before a release decision.
