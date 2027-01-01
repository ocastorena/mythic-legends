# Mythic Legends

A mobile-first Roblox creature-collection and Base-progression game. Players capture Mythlings in a
shared Arena, assign them to elemental Shrines, and grow their roster and Base.

## Documentation

| Document | Canonical content |
| --- | --- |
| [MVP plan](docs/MVP_PLAN.md) | Repo and Studio findings, recommended work order, and playtest milestones. |
| [Game Design Document](docs/GDD.md) | Player experience, gameplay rules, launch/future scope, pacing goals, and gameplay acceptance criteria. |
| [Environment Art](docs/ENVIRONMENT_ART.md) | Approved Base Temple exterior, Sunwing sanctuary and island layout, materials, lighting, and environment review criteria. |
| [Technical Design](docs/TECHNICAL_DESIGN.md) | Runtime architecture, networking, combat implementation, data schemas, persistence, UI code ownership, and implementation alignment. |
| [Coding Conventions](docs/CONVENTIONS.md) | Project layout, Rojo hierarchy, naming, module organization, typing, cleanup, formatting, and logging. |
| [UI Guidelines](docs/UI_GUIDELINES.md) | Menu behavior, visual conventions, accessibility, empty states, and player feedback. |
| [Mythling production pipeline](docs/MYTHLING_PIPELINE.md) | Blender workflow, animation setup, Roblox export and Studio validation. |
| [Mythling asset registry](docs/MYTHLING_ASSETS.md) | Launch roster, verified asset IDs, template dimensions, animation markers and outstanding work. |
| This README | Project setup and development/verification commands. |

Write each rule in its owning document and link to it from the others. The GDD describes approved
behavior; the [implementation alignment notes](docs/TECHNICAL_DESIGN.md#implementation-alignment)
identify work needed to bring the prototype into line with it. Runtime balance values belong in
`src/ReplicatedStorage/Shared/Configurations`.

## Getting started

Use Roblox Studio with the Rojo Studio plugin, Aftman, and PowerShell 7 (`pwsh`). Install the
pinned tools and shared packages:

```bash
aftman install
wally install
```

For gameplay testing, open the existing Studio-authored development place. This repository does not
include the complete map and model assets: the current bootstrap requires authored
`Workspace.World.Arena.Markers.Bounds` and `Workspace.World.BaseIslands`, along with the configured
model templates. A
clean Rojo build supplies the mapped code and hierarchy, but is not a complete playable place. See
[Studio/Rojo ownership](docs/TECHNICAL_DESIGN.md#roblox-studio-and-rojo-ownership) for the authored
containers to preserve.

Start the Rojo server from the repository root, then connect to it through the Rojo Studio plugin in
that development place:

```bash
rojo serve
```

### Plipole Studio template

Keep `ServerStorage.ServerAssets.Mythlings.Plipole` in the authored place. A fresh insertion
of model `82412616144668` requires the local setup below. Rojo preserves the authored template.

- Use the anchored, noncolliding `Plipole_Skin` as PrimaryPart. Set its PivotOffset to a
  translation by the Root bone position, scale the model to `1 / 0.28` and face local −Z.
- Move the SurfaceAppearance into `Variants.regular`. The Arena clones it onto the mesh.
- Under `Animations`, bind Idle, Walking (Travel) and Happy using the IDs in
  `Configurations.Mythlings.mythling_0004.variants.regular.assetIds`. Set the Walking attribute
  `StudsPerSecond` to `0.8125 / 0.28` and Happy attribute `DurationSeconds` to `1.5`.
- Check Idle in the Arena and confirm that a capture frees the ring before Happy and Walking.

## Verification

Before handing off source changes, run the static verification suite:

```bash
selene src tests
stylua --check --column-width 100 src tests
pwsh -File tools/Typecheck.ps1
rojo build default.project.json -o .verification/mythic-legends-check.rbxlx
rojo build test.project.json -o .verification/mythic-legends-tests-check.rbxlx
git diff --check
```

Selene checks first-party Luau under `src` and `tests`, excluding vendored/generated dependencies.
StyLua uses the checked-in 100-column, tab-indented, LF configuration in `.stylua.toml`; the
explicit width above matches it. Editor settings pin the same release as `aftman.toml`.
`.editorconfig` and `.gitattributes` keep encoding and line endings consistent. Report line-ending
failures separately from other formatting differences. [CI](.github/workflows/verify.yml) runs these
same static checks on pushes and pull requests.
The temporary production Rojo build verifies source mappings without adding a generated place file
to the repository. CI also builds the disposable test project. Neither build can verify missing
Studio-authored content; gameplay and device behavior still require a Studio playtest.

### Strict type checking

Linting, formatting, and building do not run Luau's type checker. `tools/Typecheck.ps1` uses pinned
luau-lsp 1.70.0 with the current Luau type solver (`LuauSolverV2`), strict mode, strict DataModel
resolution, separate production/test Rojo sourcemaps, installed
dependencies, and a SHA-256-verified Roblox API definition snapshot from that same release. It
checks the pinned Wally and wally-package-types versions, reinstalls the shared and test packages
from their manifests/lockfiles, and generates Wally type re-exports. Reinstalling regenerates Wally's
entrypoints before each check because wally-package-types 1.6.2 cannot process its own previous
output. The command supports repeated runs and repairs interrupted export generation without
hand-editing package implementations. Wally may refresh its registry/package cache, so installation
still needs the same cache permissions and network access as the setup commands.

The first run downloads the definitions into ignored `.tools/`; subsequent runs can use the
verified cached copy. Sourcemaps and build outputs use ignored `.verification/`.

The analyzer checks all first-party `src` and `tests` files, including any retained inactive source.
Vendor/generated diagnostics are excluded; first-party integration errors remain failures. To
cross-check against the installed Studio version:

1. Sync the intended checkout and installed dependencies into the Studio development place using
   `default.project.json`.
2. Use Studio Script Analysis to check the production source, including any retained inactive
   modules. Tests stay outside the authored place and are checked through the CLI test-project
   sourcemap. Confirm that the inspected files use strict checking; non-strict files remain
   compliance gaps even when they report no diagnostics.
3. Require no unresolved type errors in the stated scope. Record the Studio version, scope,
   exclusions, and remaining diagnostics. If the analysis cannot be completed, report it as
   unverified. A targeted check does not establish repository-wide compliance.

Record the checker/version, analyzed scope, unresolved diagnostics, and exclusions for either path.
A targeted check does not establish repository-wide compliance. The CLI API snapshot is deliberately
pinned; update its release and checksum together when adopting newer Roblox API types. The script
accepts `-Rojo`, `-LuauLsp`, `-Wally`, and `-WallyPackageTypes` executable paths when tool shims are
unavailable.

### Runtime tests

Jest Roblox tests are excluded from `default.project.json`, so production builds and new syncs do not
add them to the authored development place. If that place was previously synced with the old mapping,
delete `ServerStorage.Tests` once in Studio and save the place; the intentionally permissive
`ServerStorage` boundary may preserve that former child. Confirm it is absent before publishing.
Run the complete suite from Windows or macOS with:

```powershell
pwsh -NoProfile -File tools/Test.ps1
```

The command installs the locked shared and test dependencies, builds an ignored disposable place
from `test.project.json`, and uses Studio's command-line runner to execute Jest before closing Studio.
It prints the test output and exits nonzero on a failed or missing result. Studio must be installed;
pass `-Studio <path>` only when it is outside the documented default location. The runner discovers
`tests/__tests__/*.spec.lua` through `tests/jest.config.lua`. Keep unit tests deterministic: do not
call live DataStores, invoke production remotes, depend on wall-clock time, or mutate Studio-authored
content.

### Studio controller check

Select a landscape phone in Device Simulator and open **Controller Emulator**. In the
Arena, pull **RT/R2** once for the opener. Release and pull again for each follow-up.
Expect a sweep, then a rising cut. Holding the trigger should produce only one cut.
Jump with **A/Cross** and pull **RT/R2** in the air. Expect the next ordinary sword cut
and a normal jump arc. Hold **LT/L2** to guard. Check that
releasing the trigger and immediately pressing attack gives one counter after lowering.
Verify that jumping with **A/Cross** and playfield taps still work. Hold guard on touch
and controller together and release each in turn. Guard should end on the last release.
Disconnect during a hold, reconnect with the triggers released and try both actions
again. Verify that neither trigger starts combat in Inventory or outside the Arena.

Press **Y/Triangle** for Inventory and **X/Square** for Shop. Try switching
between them, pressing the same button again to close, and backing out with
**B/Circle**. Shop should focus Materials when Featured is hidden. Move right and press **A/Cross** for
Upgrades. Near a Shrine, the Shop shortcut icon should disappear while its prompt
uses X/Square. Hold to interact, back out and leave prompt range to restore Shop.

Open Inventory, Shop, Manage Base and Manage Shrine in turn. Check that the top-right
**X** clears the tabs and fits inside the safe area. Tap it and verify each menu closes
and movement resumes. Repeat with the D-pad and **A/Cross**.

Use the D-pad or left stick to browse cards and **LB/RB** to cycle tabs. In
Inventory, press **A/Cross** on Equipment to enter the selected card's actions.
Check that this first press leaves the loadout unchanged. From a Material card,
press A twice to open Sell with Cancel focused. Press B to return to Sell, B
again to restore the same card, then B to close. Check empty slots are skipped.

In Shop, use Down or A on the active tab to reach its offers. Inspect a capacity upgrade
and any available Featured set with A. From a Material card, A opens the quantity dialog with
Cancel focused. Verify that B restores the selected card and a second B closes the
Shop. Only an explicit purchase can change Gold, stock or ownership. Repeat with touch
and controller input in the same session.

With the six-slot tray visible and menus closed, press D-pad left from no selection
to highlight slot 6. Right wraps to 1. Repeated presses move the gold outline one
slot at a time. Check that holding does not repeat, browsing empty slots leaves
Equipment alone, and navigating an open menu never steps the tray. Switch back
to touch and verify both HUD buttons still work without controller hints.

### Studio sword contact check

In the synced development place, select a landscape phone in Studio's device simulator.
While in Edit mode, run [StudioSwordContact.lua](tools/StudioSwordContact.lua) from the
Command Bar. Use the current network settings or select the Standard Mobile preset for a
latency check. The script leaves those settings unchanged.

The test starts two local clients and taps the playfield through simulated touch input.
Before each trial the server and attacking client independently verify three settled frames
at the starting positions. The attacker waits for loading to finish, the sword to be equipped
and the guard and swing locks to clear.
Each player's first swing at 4.5 studs must produce one report and one confirmed hit. A swing
at 10 studs must start and produce neither. Against a runner approaching from 16 studs, tap
at 12.5 studs for a miss and 7.5 for a hit. The jump trials check a falling opponent
at close and long range while still airborne.
The attacker waits to see the movement before tapping.
Two more targets stand 4.5 studs ahead and 2.45 studs to either side. Each opener must
turn toward its target and confirm one hit.

A camera drag that returns to its starting point must produce no swing. During recovery,
a Shield press must show the pending ring. An early release sends no guard request. Holding
through recovery must replace a queued swipe with one confirmed guard and lower on release.
The counterattack trial taps during a voluntary Shield release. Expect one swing after
the Shield finishes lowering and one confirmed hit from 4.5 studs.
For steering and landing, the attacker turns away for two misses and turns back for a
confirmed finisher. The steering trial drags the defender's thumbstick after launch. The server
must observe sideways travel with forward momentum while the defender is still airborne.
The chain trial places the target 3.6 studs to the left and 2.6 studs ahead. A second tap
75 ms after the first release must queue a horizontal swipe. The opener must miss and the
swipe must hit once.
Run the script again with `landingsOnly` set to `true` in the Command Bar copy. This runs
the six launch recovery trials separately to fit Studio's multiplayer timeout.
A late tap while steering must start one swing and resume walking. The runner reports
whether it held the thumbstick or a movement key, which it uses on test clients without
touch controls. Holding Shield from ascent must start one raise on recovery. Releasing
it in flight and tapping attack during ascent must each produce no action. A Shield hold
after a late tap must replace the attack. The last trial uses a raised platform to test
a short descent. The runner checks local animation timing, server requests, accepted
actions, landing severity and movement.
It reports measured ping and the time between touchdown, recovery and the next action.

The runner also checks that the defender's immunity outline appears on confirmed hits,
stays off on misses and clears after recovery.
Output lists starting distances, swing requests, contact reports and confirmed hits.

The runner removes its temporary `Workspace.Runtime.SwordTrial` script when the test returns.
Wait for cleanup before saving. If Studio was interrupted, check for that script before saving.

### Studio sword chain and jump check

Run [StudioSwordMoves.lua](tools/StudioSwordMoves.lua) in the Edit mode Command Bar with
the same landscape phone and network settings. Two clients check playback on all three
cuts, including the opener's faster draw, and verify the Shield animation speeds.
Turn after earlier cuts miss to isolate the sweep and finisher. The next trial faces a
stationary defender at four studs and sends three presses 125 ms apart, all before
the sweep starts. Expect three distinct confirmed hits, two short recoils followed by a
full launch, and no Shield charge spent. The runner
checks the velocity and recovery of each cut. Each Shield block costs one charge.
Jump facing away from a defender at 4 studs and attack, both as an opener and as a
linked sweep. The jump must keep its normal arc. Landing must cause no contact report,
impact, reaction, pause or Shield cost.
Both owners must pause for about 33/50/67 ms across the three unblocked cuts and 50 ms
for a block, allowing for frame timing. The trial logs the time from the first local
report to the matching server reply, the delay from reply to freeze and the sword's
clip position at contact and freeze. With simulated latency, check that the blade
keeps moving slightly until confirmation. The trial also measures root and hand drift,
checks that launches begin after release and that blocked hits leave the defender
in place. A miss must produce no pause.
Set `gamepadTrial` to `true` in the Command Bar copy to exercise the controller attack and
guard actions without virtual touch input or a phone preset.
Wait for the temporary `Workspace.Runtime.SwordMovesTrial` script to clear before saving.

To check a rejected contact separately, simulate 75 ms of delay each way with two
clients. Start four studs apart. In a disposable test server, move the defender 18
studs farther away 80 ms after the server receives the start of the cut being
tested. Turn away for preceding cuts. Verify the attacker saw contact and the
report arrived after separation. The blade should resume without a freeze, strike
sound, burst, launch or Shield charge spent. Restore the network settings afterward.

### Studio Shield pressure check

Using the same landscape phone and network settings, run
[StudioShieldPressure.lua](tools/StudioShieldPressure.lua) from the Edit mode Command Bar.
One client holds the wooden Shield while the other taps three times from the same spot.
Guard and the full-size contact bubble must be active when the server accepts the press.
The blocks leave two, one and zero charges. The runner checks pressure colors, ring divisions,
the last-block warning, final protection and less than 0.1 studs of horizontal drift
on the defender and server. While the shield is broken, the
defender uses a second finger for a two-cut combo. The first full charge returns after
three lowered seconds. Pressing the outer ring then raises guard again and pauses partial
recovery. Releasing resumes the ring through full strength. Wait for
`Workspace.Runtime.PressureTrial` to be removed before saving.

Set `gamepadTrial` to `true` in the Command Bar copy to repeat the duel through
the controller actions. This checks trigger mappings and drives the actions with
scripted presses. Use Controller Emulator for physical input and disconnect checks.

### Studio playtest inventory

Press Play to start with sample data. To test a new account, stop Play, select **ServerStorage**
in Explorer, and uncheck **StudioSampleData** under **Properties → Attributes**. Check it again
to restore samples. If the attribute is missing, add it as a Boolean. An absent attribute
defaults to samples. The switch takes effect when the next Studio server starts.

| StudioSampleData | Gold | Mythlings | Materials | Equipment |
| --- | ---: | --- | --- | --- |
| On (default) | 25,000 | Six at levels 1–40 | 235 Fire, 75 of each other normal type | Wooden Sword & Shield |
| Off | 100 | None | None | Wooden Sword & Shield |

Both modes equip the protected wooden set. Each test player has an independent temporary
profile. Resetting a character keeps changes. Stop and start Play to reset the inventory.
With samples on, open **Inventory → Mythlings**, select **Sparcub** and choose **Evolve**.
The sample Sparcub starts at level 30 with 0 XP toward the next level, ready to evolve
into Flarecrest. New Arena captures still start at level 1.
Edit [StudioPlaytest](src/ReplicatedStorage/Shared/Configurations/StudioPlaytest.lua) to adjust
the sample contents. The sample items use the normal gameplay and Inventory paths, including
the existing limits on crafted models without asset bindings.

The Studio sample inventory also includes six [preview potions](src/ReplicatedStorage/Shared/Configurations/StudioPotions.lua).
Assigning, replacing or removing a slot changes only the Consumables tab for that playtest.
These preview slots affect only Studio samples. Collected potions stack separately in Inventory.
Potion use and combat effects remain deferred. Fresh-account mode starts with no potions.

To check controller navigation, use the Xbox preset and open Inventory with samples enabled.
Cycle tabs with the bumpers. While elemental sets are incomplete, verify that only the
protected wooden set appears in Equipment. Switch tabs and return, then unequip and re-equip it.
Repeat with a Mythling, potion and Material, checking that the
preview follows focus and canceling each dialog leaves inventory and assignments unchanged.

Studio uses ProfileStore's isolated mock. Published servers ignore this switch. The automated
test place explicitly disables samples for fresh-account tests. Neither path verifies durable
cross-session saves.

### First collection guide playtest

Start Play with **StudioSampleData** off. Use the mobile emulator for the touch checks.

1. Turn away from the exit. Verify the arrow stays clear of the objective, hotbar and touch
   buttons. Collapse the guide, dismiss it, then reopen it with **?** in Inventory.
2. Follow the exit and bridge markers. In the Arena, check the suggested Mythling against its
   clock and ring. Walk into a different ring and back out. The badge should hide and return.
3. Capture a worker. Follow the highlight into Shop, switch tabs and return to Materials.
   Open another Material and check that its Buy button stays unmarked. Cancel, buy half
   the suggested amount, then verify the remaining quantity and cost before buying the rest.
4. Try a different bridge first. Follow the route back to your Base Altar. Check Build Shrine,
   the matching element and Confirm build. At the Shrine, follow the empty slot, Assign
   Mythling, worker and confirmation. The hints should pause while production runs.
5. Wait for real stored output. Follow the basin and Collect Materials hints, cancel once,
   then confirm. Expect one congratulatory receipt and no further hints.
6. In a separate fresh session, spend some Gold on another element. Check that a lone
   matching worker is never suggested for sale. Catch an extra and follow Inventory to Sell.
   Verify the review dialog has no highlight and Cancel keeps both copies.

### Feature-first source-layout review

Server feature implementations live beside their owning service; reusable server-only contracts and
accounting live under `ServerScriptService.Shared`. These modules do not replicate through
`ReplicatedStorage.Shared`, and technical facilities such as logging, remotes, and lifecycle support
remain in `Infrastructure`. Moving a pure module beside a service does not expose or start it: the
service's `init.lua` remains its public lifecycle/API boundary, while deterministic tests may require
the private pure child directly.

After a source-layout change, rerun the complete static suite and runtime tests above. Then cleanly
sync the intended checkout into the authored development place and use a fresh play session to check
that the existing service bootstrap, prototype flows, and authored dependencies still load. A Rojo
build alone does not establish that Studio-authored content or live gameplay survived the move.

### Launch Mythling form catalogue review

`Shared.Configurations.MythlingForms` contains the 18 permanent, neutrally identified launch forms
and their approved business values; the [catalogue contract](docs/TECHNICAL_DESIGN.md#launch-mythling-form-catalogue)
lists the exact six evolution chains and scalable ID rules. Sparcub uses Fire Common `mythling_0001`
and evolves into Flarecrest, Fire Rare `mythling_0002`. Plipole uses Water Common `mythling_0004`,
Spriglet uses Earth Common `mythling_0007`, Fiffi uses
Air Common `mythling_0010`, Glimpup uses Light Common `mythling_0013` and Mewisp uses
Dark Common `mythling_0016`.
Each form has a separate front-facing Inventory portrait.
The catalogue keeps form IDs distinct from display names and owned-instance IDs.

`MythlingCatalogUtil.ValidateLaunch` validates this separate catalogue before server services start.
Run the static suite and runtime tests above for catalogue and invalid-fixture checks. After syncing,
a fresh Studio session should draw from Sparcub, Plipole, Spriglet, Fiffi, Glimpup and Mewisp.
Flarecrest is available through evolution only. The six wild forms and Flarecrest can work
at matching Shrines. Archived Axolotl and Satyr retain Inventory definitions. Saved copies
marked `legacyPrototype = true` remain ineligible for Shrine work and evolution.

Check Sparcub's **Info** panel for the level 30 requirement. At level 29 with no XP due,
**Evolve** should be disabled and a direct request should return `LevelTooLow`. At level 30,
evolve an assigned Sparcub for free. Verify that the same owned copy retains its level,
XP and Fire Shrine slot, that its portrait and worker model switch to Flarecrest, and that
its Yield changes from 15.48 to 23.22 Fire Materials per hour. Check leveling and assignment
after evolution. Unassign Flarecrest and confirm its sale price is 100 Gold.
Flarecrest and the other five Commons should omit **Evolve**
and evolution requirements while their targets are unreleased. A direct request for an
unreleased target should return `EvolutionUnavailable` and leave the worker and its earnings intact.

Canonical capture grants, Shrine commands, evolution, and Mythling sales consume the relevant
metadata directly. Explicit profile preparation adapts saved
Salennu `dragon` identities without changing earned state, production rules, namespace, or schema
version. See [identity compatibility](docs/TECHNICAL_DESIGN.md#salennu-identity-compatibility).

### Arena spawn-policy review

`MythlingSpawns.rarityWeights` configures the canonical Common/Rare/Epic 75/20/5 selection.
Private `MythlingSpawnService/SpawnSelection` validates and compiles each catalogue's rarity groups,
then selects one group and one equally likely form using independent rolls. The same implementation
drives live selection using `prototypeFormIds` and `prototypeRarityWeights`. Each initial or
replacement roll gives Sparcub, Plipole, Spriglet, Fiffi, Glimpup and Mewisp a one-in-six chance each.
The full 18-form roster remains inactive. The service validates both policies before startup.
The Arena warns and skips unavailable forms before drawing from the remaining rarity groups.
With no playable templates, capture stays closed. Sorted IDs establish deterministic intervals.

`SpawnLifetimeUtil` requires a positive rarity default and validates every configured override.
An override takes precedence; invalid values reject instead of falling back. Effective lifetime
must exceed that form's configured uninterrupted capture duration. All 18 initial forms resolve
to 240 seconds with no overrides. The real map must still prove sufficient arrival time.
Countdowns are fixed at capturable activation, after all initial contests are placed, not when
a form is selected; later configuration changes do not restart an active contest.

Run the verification commands above for exact selection boundaries/proportions, equal element
coverage, retained choices through placement retries, initial and simultaneous replacement paths,
canonical capture grants, invalid lifetime tuning, and disposable service wiring. These do not
prove eight-player performance, approved asset bindings, or durable saves. No GUI, Studio asset,
owned record, or capture/production value is changed. See the
[policy contract](docs/TECHNICAL_DESIGN.md#arena-spawn-selection-and-lifetime-policy).

### Canonical capture-grant review

The server-only `InventoryService.SaveWonMythling(player, params)` boundary accepts only
released forms through private `CaptureGrant`. A successful grant retains the exact
caught form and creates one owned instance with level 1, XP 0, and explicit pending XP 0. It grants
no Luck, Trait, copied rarity/Yield/sale value, automatic assignment, or Gold. Existing progression
and inactive legacy records remain unchanged.

The private closed selection is `{ typeId, variantId }`. New grants require the `"regular"`
variant and reject legacy provenance. The grant validates supported
form/variant IDs, current-schema owned state, owned-instance identity, server time, and available
Mythling capacity. Ownership creation and the repeated capacity check share one `DataService.Update`
transaction. ClaimService owns the non-yielding contest resolution
that prevents a second award; this is not a client-request endpoint or a retryable purchase API.
An asynchronous save request does not establish durable delivery. See the
[grant contract](docs/TECHNICAL_DESIGN.md#canonical-capture-grant-boundary).

Run the static suite and runtime tests above. Tests cover canonical grant defaults and rejection
boundaries, assignment of a newly caught Sparcub to a Fire Shrine, and preservation of archived
copies. After syncing, verify that only Sparcub, Plipole,
Spriglet, Fiffi, Glimpup and Mewisp can appear in new contests and that saved records keep their
original identity.
Activating the 18-form spawn pool still requires approved asset bindings and spawn
integration. Salennu's explicit identity compatibility does not activate that canonical pool or
convert old earnings; no new client acquisition endpoint is added. Verify actual
connected-player capture, reset/rejoin retention, and durable saves separately from injected and
serialized-state tests.

### Launch Material catalogue review

The six normal Materials now have stable element-based IDs and matching Shrine output references;
see the [catalogue contract](docs/TECHNICAL_DESIGN.md#launch-material-catalogue). Display names such as
`Fire Material` are temporary. Each launch thumbnail uses the corresponding approved gemstone in
[ElementVisuals](src/ReplicatedStorage/Shared/Configurations/ElementVisuals.lua).
Each launch Material is configured to buy for 10 Gold, sell for 2 Gold, and stack to the shared
100-unit limit. Metadata alone adds no purchase or sale action; the server-only Material
sale/discard and Shop commands below consume these shared definitions.

`MaterialCatalogUtil.Validate` checks the real catalogue before server services start. Run the static
suite and runtime tests above; catalogue tests include invalid element coverage, output references,
prices, and stack limits. Then sync and start a fresh Studio play session to check normal startup
and capture. Retained prototype Materials have `launchEnabled = false` for save compatibility.
Catalogue validation adds no save-schema change, UI, Shop, or crafting integration.

### Launch Equipment catalogue review

`Equipment.definitions` and `EquipmentRecipes` describe the wooden set and six named elemental
sets without granting or equipping them. `EquipmentCatalog.Resolve(definitionId, finishId)` returns
their fixed rarity, name, element, sword-effect reference, sell value, and shared base profile.
Crafted definitions require a valid finish; plain wooden items reject one. Names are not lookup keys.

`EquipmentCatalogUtil.ValidateLaunch` checks definitions, recipes, effects, Material references,
and resale relationships before startup. Run the verification commands above; real-catalogue tests
also pin the approved initial values and unchanged wooden gameplay. Server loadout/combat resolution
and non-GUI client attack/guard input use canonical definition/finish metadata. Existing previews
and VFX consumers retain the wooden-only compatibility map.

Crafted model bindings and thumbnails are explicitly empty while assets remain undecided. There is
no wooden-model fallback or saved-stat copy. Server elemental-effect logic is implemented
below, but crafted combat still needs approved assets and live verification.
Enable a finish in `enabledElementalSets` only after verifying both models. Until then, check
that Inventory, Featured, crafting and Studio samples all omit it. See the
[catalogue contract](docs/TECHNICAL_DESIGN.md#launch-equipment-catalogue).

### Starter initialization and atomic loadout review

The recurring player template has empty Equipment and loadout tables. Schema preparation grants the
protected wooden set with one primary reference for untouched profiles. Existing starter pairs
merge under the original sword ID. An empty loadout stays empty on reconnect. See the
[initialization contract](docs/TECHNICAL_DESIGN.md#one-time-starter-equipment-initialization).

Canonical `CombatService.EquipEquipment` and `UnequipEquipment` use revision-bound transactions
and exact owned identities. Equip selects one set for both hands. Unequip requires the primary
reference and its expected occupant. The legacy `Combat.Equip` endpoint adapts its request to that
atomic command, while `Combat.GetLoadout` is read-only and never selects a replacement automatically.
The matching `Combat.EquipEquipment`/`UnequipEquipment` RemoteFunctions preserve caller-owned retry
envelopes and return `TransactionResult`. All four loadout endpoints share request admission; legacy
and canonical changes share the existing configurable 0.5-second interval. Use the projected
`transactionRevision`, not the State packet sequence. No profile loads are added.
See the [request/result contract](docs/TECHNICAL_DESIGN.md#atomic-loadout-implementation).

Only a fresh successful selection change updates the current live character: it invalidates the
old swing authorization, removes guard protection, and rebuilds attachments without resetting
Shield Strength, cooldowns, swing locks, or an existing lowering deadline. Replays and unchanged selections
skip those runtime effects. Server actions require the exact owned instance, definition, finish,
and matching hand-mounted model. Client attack/guard input uses private `EquipmentSelection` to
bind prediction to the same instance/definition/finish and mounted model, Hitbox, and hand Motor6D.
Delayed activation/contact callbacks reject replaced selections; Equipment changes invalidate local
actions without resetting cooldowns or swing locks. Guard release/lowering still completes using
the original profile when the old selection disappears. Crafted assets
remain unbound, with no wooden fallback. Existing effects survive loadout changes under the
accounting rules below.

In Inventory, check that a new player has one protected Wooden Sword & Shield card and uses one
of 12 Equipment slots. Tap Unequip to clear both mounts. Tap Equip to restore both. With sample
items, verify that incomplete sets leave both wooden mounts intact. An older save with an
incomplete set equipped must allow switching back to the wooden set. Selling a spare set
should release one slot and pay its combined price once.

Run the verification commands above for one-time defaults, retained/ambiguous saves, empty-slot
reconnects, stale/replayed commands, compatibility, mount identity, rollback, and cross-endpoint
admission/cleanup. Client selection tests use disposable models and explicitly bound fixture profiles;
they do not activate production assets. Playtest normal wooden combat, death/reset, and Equipment
changes during attack/guard transitions separately, including replication and animation timing.
In-memory and serialized tests do not prove durable persistence or crafted combat readiness.

### Player-data foundation review

Development uses the intentionally separate `MythicLegends_MVP_v1` data namespace; the prototype
`MythicLegends_PlayerData_v2` store is left untouched and is not migrated. At launch readiness,
change the configured store once to `MythicLegends_v1`, leaving both earlier stores untouched.
Do not make that switch during ordinary development. After launch, reconnects and future updates
keep `MythicLegends_v1` and use forward-only schema migrations rather than another reset. Current
fresh development profiles start with 100 Gold and the protected wooden pair. Existing profiles
retain their retired stand assignments and production ledgers. The game leaves these records
inactive and does not convert them to Shrine workers or Materials.

The runtime suite covers transaction rollback, duplicate/stale requests, bounded receipts, session
loss, client-safe projection, category capacities, active reservations, and partial collection.
After syncing source, turn off StudioSampleData and check a fresh profile for 100 Gold, both
wooden items, normal capture, and two available Shrine slots. Use the
[Base interaction checks](#base-request-and-proximity-review) for the first build. Mock tests
do not establish live durable-save behaviour.

### Base foundation review

The Base foundation keeps the same configured data namespace and adds Base state to schema-4 profiles
without resetting Gold, Inventory, purchased upgrades, active-job bookkeeping, receipts, or legacy
stand records. A Base starts with one unlocked Shrine slot and one free permanent Crafting Station.
Schema 8 keeps occupied second slots and all purchased slots on older profiles.
The Station keeps its identity across rebuilds and reconnects and occupies no Shrine slot.
Capacity derives from the unlock count and the layout. Stage 1 allows two slots. Larger
saved layouts retain four or six positions. The [Base interaction checks](#base-request-and-proximity-review) cover
construction and expansion.

After syncing source and starting a fresh play session, inspect the player's runtime Base attributes:
`UsedShrineSlots = 0`, `UnlockedShrineSlots = 1`, `MaxShrineSlots = 2`. The existing
`PB_CraftingStation_Root` should have `OwnerId`, `StationInstanceId`, and
`StationDefinitionId = basic_crafting_station`. Reset should retain that identity. Check that
the Base contains two `ShrineSlots` markers and no `Stands` folder or legacy prompts.

Check the [Sunwing layout](docs/TECHNICAL_DESIGN.md#base-placement) on join and reset.
You should spawn on the temple's front-left compass, facing the raised Base Altar. Check that
its prompt appears only as you approach.
Walk through all four entrances. From the open Arena bridge, check the Crafting Station
on the left of the octagonal main island. Follow the center aisle through the rear door to the
Shrine Bridge. Walk each branch onto its octagonal island without jumping. Check the
foundation on the left, the lock on the right and the rail at the end of the bridge.

Hold **Manage Base**, **Manage Shrine** or **Craft** for one second at the corresponding
interaction point. Releasing early should leave the menu closed.
Automated tests cover schema additions, identity reuse
after serialization, derived capacity, safe allocation failure, and Base reconstruction.
Durability still requires a live save test.

### Base management read view review

`BaseService.GetBase(player)` returns the loaded transaction revision, derived Base capacity,
permanent Station identity and sorted Shrine summaries. Check `stored`, `workerCount` and
`yieldPerHour` against the committed accounting snapshot. Each available construction quote shows
its required and owned matching Materials. The next unlock quotes its Gold cost and the player's
balance. At the current layout's limit, expect `MaxBaseSlots` and no further price.

Reading the Base never settles work, allocates a Shrine ID, spends resources or requests a save.
Real actions recheck their target, quote, access and affordability inside the transaction.

Run the verification commands above for released build choices, every sequential expansion and cap,
same-snapshot quote/action parity, reservation pressure, retained over-capacity holdings, strict
state validation, projection isolation, and service admission. See the
[read-view contract](docs/TECHNICAL_DESIGN.md#base-management-read-view). Test all six catalogue
entries with fixtures. In Studio, a missing world model or preview should remove only its offer.

### Base request and proximity review

`Network.Base.GetBase`, `BuildShrine`, and `ExpandBase` forward the existing service requests and
results. Together with the five Shrine routes below, all eight canonical Base routes share a
configured twelve-token burst/four-per-second budget. Admission precedes loaded-profile and
world access. Fresh Base-management actions
require the caller's current living character within four studs of their own server-owned Base's
explicit `Collision/CentralAltar/BasePromptAttachment` binding. No client position, OwnerId
attribute, model pivot, or menu-open flag grants access.

Read access precedes projection; mutation access is inside the transaction after receipt/revision
admission. Exact retries return their recorded result after reset, relocation, or Base removal,
without refreshing world attributes. Fresh denied actions roll back payment and preparation together.

Use the [authored Base and Shrine templates](docs/TECHNICAL_DESIGN.md#base-placement)
in the development place. Run the verification commands above, then playtest on a disposable
profile with a second player.

1. Open **Manage Base** at your Base Altar. Check that the panel matches Inventory and Shop,
   locks movement and denies the other player access. Only slots 1 and 2 should appear.
2. Check that slot 1 is ready for building. Select slot 2, review the 10,000 Gold cost
   and cancel. Confirm once with enough Gold and check for one debit and an empty foundation.
   Open **Build Shrine** on slot 2. Only Fire, Water, Earth and Air should appear. Switch
   between them and check the model, Material and balance for each.
   Check that **Confirm build** stays disabled with no Materials. Cancel and close.
3. Open Shop, select the Fire Material, review ten units for 100 Gold and cancel. Verify that
   nothing changed. Confirm the purchase once and check Inventory, Gold and personal stock.
   Return to slot 2, confirm the build and verify a single ten-Material debit with no Gold
   charge. Walk out the rear door and check for one Fire Shrine on the first island to the
   right. Verify its matching biome where available. Rejoin and check the same slot.
4. Check that Stage 1 still has two islands and no further offer. Restore a profile with
   existing paid expansions. Verify the extra rows, stairs and end rail match that layout.
   After the player leaves, check the next fresh player gets just the first pair.
5. Select the occupied slot and check the model, level, location, storage, worker count, hourly
   Yield and lore. Assign a worker at the Shrine. At the altar, cancel **Dismantle Shrine**,
   test the stored-output block, collect at the Shrine, then confirm removal. Verify the worker
   returns with its XP, the slot stays open and no building Materials are refunded.
   The island should remain in place with its Shrine and biome removed.
6. Repeat on a landscape phone and controller. A/Cross moves from a slot to its action.
   Activate again to open a modal. Back out one layer at a time with B/Circle. Check range
   loss, stale selections and rapid double presses for unintended charges or removal.

Disposable tests do not prove durable saves. See the
[endpoint contract](docs/TECHNICAL_DESIGN.md#base-request-endpoints-and-world-access).

### Atomic Base-expansion review

`BaseService.ExpandBase(player, request)` purchases the next permanent Shrine-only build slot through
one server-side transaction. Starting from two slots, four sequential purchases reach the six-slot
MVP maximum. `Configurations.Bases` sets the prices at 10,000/50,000/150,000/500,000 Gold.
The permanent Crafting Station has no cost and never consumes a Shrine slot.

Requests contain `requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`,
`expectedUpgradeCount` and `expectedGoldCost`. The server resolves the next slot and rejects
stale progression or prices. Retry the original request unchanged. Old quotes that include
Materials may only replay an existing receipt. Success returns `previousUpgradeCount`,
`upgradeCount`, `unlockedShrineSlots`, `maxShrineSlots` and `goldSpent` in transaction `values`.

Only Gold pays for expansion. Preserve Materials, active crafting reservations, existing
Shrines, worker assignments, storage, XP, the production clock and Station identity. Confirm
the unlocked count in State and the runtime Base attributes after a fresh success.

Run the static suite and runtime tests above, then verify connected-player dispatch and saved
purchase retention through reset/rejoin in a suitable playtest. Tests cover sequential purchases,
Gold affordability, stale/replayed requests, capacity limits and preservation of unrelated state.
See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-base-expansion-command).

### Atomic Inventory-capacity upgrade review

`InventoryService.UpgradeCapacity(player, request)` buys the next capacity upgrade for exactly one
category on the player's already-loaded profile. Materials and Equipment each progress from
12 to 24 to 36 slots; Mythlings progress from 24 to 36 to 48. The three purchase counts are independent.
Every category's first upgrade costs 20,000 Gold plus 50 of each normal Material, and its final
upgrade costs 300,000 Gold plus 200 of each. The server resolves these configured prices and limits.

The closed request contains `requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`,
`category` (`materials`, `mythlings`, or `equipment`), `expectedUpgradeCount`, `expectedGoldCost`,
and `expectedMaterialQuantity`. The Material quote is per type across the fixed six-Material mix.
No substituted ingredient, skipped upgrade, or purchase beyond the category's second upgrade is
accepted. Reuse the original request for retries; stale counts/prices reject instead of changing
what is purchased, and recorded receipts prevent duplicate payment or capacity grants.
Success returns `category`, `previousUpgradeCount`, `upgradeCount`, `limit`, `maxLimit`, `goldSpent`,
and `materialsSpentPerType` in the transaction's `values`.

Payment and the selected purchased count commit in one transaction. The complete recipe plus active
refund reservations must fit the **old** Material capacity: upgrading Materials cannot make room for
its own payment. Gold and all ingredients must already be owned in Inventory; Shrine output and
crafting reservations cannot pay costs. Other categories, Equipment/Loadout, Mythlings, Base state,
Shrine accounting, and job reservations remain unchanged. No copied capacity is saved.

Inventory upgrades use no Shop stock allowance, need no refresh period, and remain owned through
refresh, reset, reconnect and price changes. The final upgrade grants maximum capacity.
`Inventory.capacityUpgradeCosts` owns the two prices and `Configurations.UpgradeMaterials` owns
the six-Material mix.

Run the static suite and runtime tests above for each category's two purchases, independent limits,
pre-upgrade payment capacity, reservation protection, stale/replayed requests, rollback, and retained
state. Connected-player dispatch and durable persistence still require playtesting. This increment
adds no GUI, remote, timer, Shop refresh, model, or schema migration. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-inventory-capacity-upgrade-command).

### Shrine-construction logic review

`BaseService.BuildShrine(player, request)` uses the six elemental definitions in
`Shared.Configurations.Shrines`. Each build or rebuild costs ten matching normal Materials
from Inventory and starts at level 1. Duplicate elements are allowed. Players can build
without an owned Mythling. New builds require a released Shrine with its world model,
preview and worker positions for every level. Light and Dark requests should return
`ShrineUnavailable` without spending Materials or occupying a slot. Keep all six Materials
in the Shop and preserve stored output and assigned workers on older saves.

The menu sends `requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`, `shrineId`,
`expectedMaterialId`, `expectedMaterialQuantity` and the selected numeric `buildSlotId`.
Only omitted slots use automatic lowest-free placement. An unavailable selection never
redirects to another slot. Success returns `shrineInstanceId`, `shrineId`, `buildSlotId`,
`level`, `materialId` and `materialsSpent`. Check the Material debit and owned Shrine in State.
Stale inputs reject. Exact retries replay receipts, including earlier Gold-priced purchases.

The schema-6 layout upgrade adds missing slot IDs and levels to v4/v5 records without resetting
earned state. Existing valid slots and levels are retained; incomplete older records receive
deterministic lowest-free slots and level 1. Corrupt or conflicting ownership is rejected rather
than erased or remapped.
The automated suite exercises all six elements, duplicate and stale requests, full capacity,
insufficient Materials, rollback, explicit placement, automatic gap filling, projection privacy, and
serialized reconnects. Individual Shrine management remains separate from Base construction.
Use a live playtest to verify save durability.

### Shrine-accounting save foundation review

Schema 7 adds empty `stored`, `progress`, `newWork`, and `workerIdsBySlot` fields to constructed
Shrines, plus one private profile-wide `productionClock` with `lastAccruedAt` and `nextBatchAt`.
Load initializes that schedule once from current server time, never from an old login time. New
Shrine construction initializes its empty fields in the existing purchase transaction without
shifting the shared clock. No production or XP is awarded by these additions.

Run the static suite and runtime tests above. Schema tests cover additive v4–v6 upgrades, repeated
preparation, serialized-state retention, invalid/partial accounting rejection, and projection
privacy; construction tests check empty fields and unchanged clock timing. Existing valid state,
identities, unrelated fields, and legacy stand records must survive. Schema preparation itself
awards no work or XP; the commands and automatic lifecycle below perform settlement separately.
Existing DataService saves own the new fields; tests and ordinary Studio mocks do not prove live
durable persistence. See the
[schema contract](docs/TECHNICAL_DESIGN.md#schema-7-shrine-accounting-foundation).

### Shrine-accounting draft adapter review

`ServerScriptService.Shared.ShrineAccounting.SettleToDraft` adapts a prepared current-schema
transaction draft to the shared accrual engine and merges only accounting fields back on success.
It defaults to the real launch form and Shrine metadata without changing saved `typeId` identities. Known forms
must already have explicit level, XP, and pending XP; no capture defaults or migrations are added.
Unreferenced legacy forms without pending credit remain untouched. See the
[adapter contract](docs/TECHNICAL_DESIGN.md#shrine-accounting-draft-adapter) for rejection boundaries.

Run the static suite and runtime tests above. Tests exercise detached failures, preserved unrelated
state, transactions through `Transactions.Run`, and serialized continuation. Projection keeps pending
XP private. The server-shared adapter supports on-demand settlement, atomic assignment, collection,
Shrine upgrades, dismantling, Mythling evolution, sales, and profile lifecycle settlement. It does not
own a timer, remote, or menu action.
Callers must use it inside a DataService transaction; it neither authenticates a player nor
saves a profile by itself.
These tests do not establish live durable persistence.

### On-demand Shrine settlement review

`ProductionService.SettleShrines(player)` is a server-only command returning the normal transaction
result, with `values.settledAt` on success. It uses the player's already-loaded profile and reads
server time inside its transaction; callers cannot provide elapsed time, metadata, or a ledger.
The service must be running and the player connected. The command itself starts no timer or save
checkpoint and adds no remote or menu. Automatic profile
settlement uses the separate lifecycle hook below, not this connected-player command.

Run the static suite and runtime tests above. Controlled DataSource tests cover transaction results
and repeated settlement, not live durable saves. Settling twice at the same time awards no duplicate
work, though each accepted `Update` has its own revision/receipt. Future worker or production changes
must settle and mutate in the same draft, not call this command before a separate transaction. See
the [command contract](docs/TECHNICAL_DESIGN.md#on-demand-shrine-settlement).
The disposable runner cannot create engine `Player` instances; automated service-gate tests cover
lifecycle and impostor rejection. Actual connected/disconnected-player dispatch still needs a playtest.

### Automatic Shrine-production lifecycle review

Canonical Shrine work and XP now settle before a prepared profile becomes publicly loaded, at
online checkpoints, and before normal release. `ProductionService` registers the pure
`ProfileProduction.Settle` hook during initialization; DataService owns the session boundaries and
runs every registered hook on one detached transaction draft with one server timestamp. An invalid,
erroring, yielding, or session-lost operation cannot partially commit accounting.

The private production clock adds optional `lastOnlineCheckpointAt` and `offlineSince` bookkeeping.
Existing schema-7 clocks with both absent remain valid: the first successful Ready settlement
initializes the checkpoint without resetting earned work or the batch schedule. Ready settles from
the saved accrual cursor before clearing the offline marker; checkpoints settle before advancing
their marker; release settles before recording the offline boundary. These markers neither replace
`lastAccruedAt` nor apply an offline bonus. Invalid partial or out-of-order markers are rejected.

`Production.onlineCheckpointIntervalSeconds` initially configures a 30-second Heartbeat-driven
checkpoint interval, separate from one-second accounting batches. The scheduler also checks
cached Material deadlines every `Production.deadlineCheckIntervalSeconds` (initially 0.25 seconds).
When a Material is due, one checkpoint updates all of that player's Shrines. A delayed tick or
coincident regular checkpoint requires only one settlement. The scheduler visits loaded profiles
only and never requests a save. The boundary hook remains available for finalization after stop.

Run the static suite and runtime tests above for clean release/reconnect, checkpoint recovery,
repeated boundaries, full-storage pauses, offline equivalence, preserved partial work/XP, invalid
markers, hook rollback, and scheduler cleanup. `SaveNow` checkpoints before requesting the normal
asynchronous save; this is not a durable acknowledgement. Final-save fallback and failed-release
behavior follow the [lifecycle contract](docs/TECHNICAL_DESIGN.md#automatic-shrine-production-lifecycle).
Actual join/leave/shutdown ordering and durable persistence still need live playtests outside the
default ephemeral Studio mock. No GUI, remotes, capture grants, schema bump, or prototype-production
migration are included.

### Shrine-accounting logic review

`ServerScriptService.Shared.ShrineAccrual.Accrue` is a pure server-side calculation, not a live
service or player command. It accepts an accounting ledger, a server-authored time, and resolved
form/Shrine metadata. It returns a detached updated ledger or an error without changing its inputs.
Production configuration starts at one-second accounting batches and one XP per eligible working
second; progression configuration supplies the shared level curve, cap, and linear Yield bonus.
These accounting batches do not set save or replication frequency.

Tests use synthetic Mythlings and Materials, leaving the unfinished roster and prototype assets
untouched. They exercise whole output, retained partial work, worker changes, chronological XP and
levels, full/empty pauses, offline equivalence, and repeated-time safety. Long offline intervals skip
identical batches up to the next level/storage event rather than iterating every elapsed second.
Server-only settlement, assignment,
collection, Shrine upgrades, dismantling, evolution, and sales use the engine through the shared adapter.
The profile lifecycle above uses the same engine. Migration of retained prototype work and final
content remain separate tasks; pure tests do not prove live persistence.

Capped Mythlings continue production but stop earning new XP; any XP
already earned (including pending credit and the cap-reaching batch's remainder) is retained.

### Shrine-assignment logic review

`ServerScriptService.Services.BaseService.ShrineAssignments.Assign` and `.Remove` are
feature-private pure operations on one profile's accounting view. Assignment requires an owned,
unassigned Mythling and an empty unlocked slot in a matching-element Shrine. Remove the current
worker before moving it elsewhere or replacing it. Removal checks the expected worker so an
outdated selection cannot remove a different Mythling. Emptying slot 1 leaves any worker in slot 2
in slot 2.

Accepted changes settle prior production and XP before changing the slot map. Unassignment retains
ownership, pending XP, stored Materials, unfinished work, and the shared batch schedule. Invalid
requests return an error without changing the input, and backdated changes are rejected. Tests cover
all six elements with synthetic content.

The ledger uses `workerIdsBySlot` with string slot keys instead of its former dense array. That
earlier test-ledger shape was never persisted, so no player-data migration is needed. The atomic
commands below now derive this view from canonical owned state and commit through the existing
transaction and duplicate-request protection.

### Stage 3 quick collection trial

This separate trial requires `Workspace.Stage3Prototype` with
`PrototypeId = ML-ShrineBridge-Review-01`. Use the [Base checks](#base-foundation-review)
above to test the assigned Sunwing Base. For the trial, start solo Play on a fresh Studio
profile. Once spawned, run [StudioShrineCollection.lua](tools/StudioShrineCollection.lua)
in the **Server** Command Bar. This moves the character and runtime slot markers to the
prototype and sets up six temporary Shrines with five Materials each. Stop Play to clear the trial.
The tool is outside both Rojo builds.

- Tap **Collect** on the screen, press **F**, or press **RB/R1** at each basin. Check for
  one receipt per Shrine, no menu, and five more of each Material in Inventory after the loop.
- Where a management model is available (Fire, Water, Earth, Air), hold **Manage Shrine**,
  **E** or **X/Square** for one second. Releasing early should cancel. Double-tapping
  Collect should neither begin a Manage hold nor give a second grant.
- Open Inventory with **Y/Triangle** near a full Shrine. **RB/R1** should change tabs
  without collecting anything. Close the menu and test touch again with a controller paired.

### Shrine menu playtest

With Studio samples off, assign a fresh catch and compare the next Material countdown in the
guide, Shrine overview and basin. Reopening the menu must preserve the deadline. With Inventory
room and the basin selected, check that **Collect Materials** enables within about one second
of zero without another tap. Repeat with the menu closed and the guide active, checking for
the collection objective. Collect once and verify one credit and continued production.

On a disposable profile, [build two Shrines](#base-request-and-proximity-review) in separate slots.
Test Fire, Water, Earth and Air across two runs and obtain a matching Mythling for each. Run the
[Shrine menu](docs/TECHNICAL_DESIGN.md#shrine-menu) checks for each pair. Alternate between them
and verify that the prompt, model, details, worker list and output Material switch
together. Water's floating droplet and waterfall and Earth's glow and pollen belong only on
the world models.

1. Approach your built Shrine and open **Manage Shrine**. Check that the panel matches
   **Manage Base**, locks movement while open and closes on character reset. Check that the
   Shrine is the map and its overview shows the right Base slot and lore. Tap the **X** or
   tap outside, or use E, Backspace or controller B to leave. Empty build slots and another
   player's Shrines should have no management prompt for you.
2. Tap **+**. Look for just **Empty** and **Assign Mythling** on the right. Open the grid,
   select the catch and check its XP and projected Yield. Cancel and verify the slot stays
   empty. Repeat and confirm. With two copies of the same form, verify
   the selected copy starts work and disappears from the available list at every Shrine.
   Close the menu. Verify the Mythling stands on the matching platform and idles without
   blocking movement. Face the Shrine to check the left, right and upper slots in order.
3. Tap away from the cards on the map. Check total Yield, storage and progress toward the
   next Material. Wait for server checkpoints and confirm progress and XP advance without
   losing selection. Select the occupied slot and choose **Unassign Mythling**. Check
   that work pauses and earned XP and output remain. Reassign the worker to resume production.
   Check that only the selected worker disappears from the world and returns on reassignment.
4. Tap the basin and verify the Inventory balance and room. With at least two Materials
   ready and room for both, open **Collect Materials**, enter 1 and cancel.
   Reopen and collect 1. Verify the confirmation, remaining storage and Inventory gain. Repeat with
   less room than stored output and check **Max**. Test empty storage and a full Inventory.
5. Tap the Shrine background and open **Upgrade Shrine**. Check the next slot, capacity and
   costs. Check that a shortage disables confirmation. With sufficient resources, confirm and
   verify the charge, empty new slot, retained workers, output and progress. At level 3 check
   that **Maximum Shrine level** replaces the upgrade action.
6. Repeat on a landscape phone and with a controller. Check rapid taps, losing access during a
   request and reopening a different Shrine while a reply is pending. Rejoin to verify saved
   assignments and Materials.

### Shrine management read view review

`BaseService.GetShrine(player, { shrineInstanceId })` returns the loaded transaction
revision and a detached view of that owned Shrine: numeric unlocked worker slots, matching unassigned
canonical candidates, confirmed worker XP/Yield, whole stored output, storage capacity, collection
room, and next-level upgrade costs/capacity. Maximum Shrine level has no further purchase offer.
Dismantle eligibility reports assigned workers before stored Materials; it grants no refund.

Reads do not advance accounting, complete jobs, award XP, or save. Separate derived production
progress and a batch-aware nominal next-item estimate preserve unfinished work without presenting
it as stored Materials. The estimate is relative to committed state, not a realtime countdown.
Collection protects crafting reservations and allows partial transfers. Actual mutations settle
and revalidate atomically: pending work can change dismantle eligibility, and a due job can free
collection space after the preview. Private ledgers, inactive Luck/Traits, and receipts stay private.

Run the verification commands above for all elements/levels, offer/action parity at the same cursor,
capacity pressure, malformed state, detached/frozen reads, and no unintended settlement. The endpoint
below serves individual Shrine management separately from Base construction. See the
[read-view contract](docs/TECHNICAL_DESIGN.md#shrine-management-read-view).

### Shrine request and proximity review

`Network.Base.GetShrine`, `AssignShrineWorker`, `RemoveShrineWorker`, `UpgradeShrine`, and
`DismantleShrine` share the existing canonical Base twelve-token/four-per-second budget.
`Network.Production.CollectShrine` has its own configured twelve-token/four-per-second budget.
All routes require a running service and a connected Player before rate admission, profile access,
or world checks. They forward the original request and domain result without checking proximity
in the adapter.

A **Manage Base** dismantle with `expectedBuildSlotId` requires
[Base Altar access](#base-request-and-proximity-review) and a matching saved slot.
Every other request here uses the saved Shrine's `buildSlotId` to select the permanent anchor
`ShrineSlots` Folder → anchored `SlotN` BasePart → direct `ShrinePromptAttachment` Attachment.
Each named child must be unique. All six slots and elemental Shrine types are supported independently
of replaceable Shrine visuals. The caller's living character must be within the configured four
studs. Missing or ambiguous anchors fail closed; there is no prototype, model-pivot, client-position, or menu-state
fallback.

Production explicitly requires BaseService's Shrine access dependency. Fresh mutation access runs
inside the transaction after receipt/revision admission and shared preparation, before its clock
or accounting work. Read access follows revision and closed-request validation, before projection.
Unchanged committed retries skip world checks, preparation, and clocks. Fresh successful dismantling
refreshes existing Base capacity attributes; replay does not. Automatic production and lifecycle
settlement remain independent of proximity. See the
[endpoint contract](docs/TECHNICAL_DESIGN.md#shrine-request-endpoints-and-world-access).

Run the verification commands above for admission, cleanup, exact slot/distance resolution,
transaction replay and rollback, and retained automatic settlement. Follow the
[Shrine menu playtest](#shrine-menu-playtest) for connected players and saved state.

### Atomic Shrine-assignment command review

`BaseService.AssignShrineWorker(player, request)` and `RemoveShrineWorker(player, request)` are
atomic commands behind the admitted Shrine endpoints, for a connected player's already-loaded
profile.
Assignment requests contain `requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`,
`shrineInstanceId`, numeric `slotId`, and `workerId`. Removal uses `expectedWorkerId` instead of
`workerId`. Retry the original request unchanged. Success returns `shrineInstanceId`, `slotId`,
`workerId`, and `settledAt` in transaction `values`.

Each command settles prior work and changes the slot map in one `DataService.Transact` callback,
using one server timestamp and the real form/Shrine metadata. It never calls standalone settlement
before a second transaction. Moving workers still requires explicit unassignment; removal retains
ownership and earned/pending XP. The shared adapter stages only accounting, progression, and slot
maps while preserving unrelated state. The retired legacy-delete endpoint rejects all requests
without touching assignments or earned work; its private removal helper retains its protections.

Run the static suite and runtime tests above. Transaction fixtures cover duplicate/stale requests,
profile isolation, rollback, assignments across all six elements, and retained work. Actual connected/
disconnected-player dispatch and durable saves still need a playtest.
The [command contract](docs/TECHNICAL_DESIGN.md#atomic-shrine-assignment-commands) owns implementation details.

### Shrine-collection logic review

`ServerScriptService.Services.ProductionService.ShrineCollection.Collect` is a feature-private pure
operation taking the selected Shrine, its expected Material ID and an optional quantity. It settles
elapsed production and XP, transfers the requested whole amount and retains the remainder in the
Shrine. Omitting the quantity transfers as much as fits. Capacity accounts for separately rounded
Material stacks, purchased upgrades, and active crafting-refund reservations. Collection neither
releases reservations nor grants extra XP.

Tests cover partial/full bags, matching and other Material reservations, retained unfinished work,
full-storage pauses, repeated timestamps, stale selections, and detached serialized results using
synthetic content. Empty storage returns `NothingToCollect`, including when Inventory is full.
An amount above positive storage returns `QuantityChanged`. Insufficient room returns
`InventoryFull`. Rejections leave both inputs unchanged.

The result contains the settled accounting ledger and updated Material map; the atomic command
below now commits both in one profile transaction with revision/receipt protection. The shared
capacity helper lives under `ServerScriptService/Shared/InventoryCapacity`; existing prototype
callers retain their behavior. Isolated tests do not establish durable-save behavior.

### Atomic Shrine-collection command review

`ProductionService.CollectShrine(player, request)` is the atomic command behind the admitted
Production endpoint for a connected player's already-loaded profile. Requests contain `requestId`
(`<expectedRevision>:<unique token>`), `expectedRevision`, `shrineInstanceId`, `expectedMaterialId`
and optional `quantity`. The menu always sends the exact selected quantity, including for **Max**.
Retry the original request unchanged. Success returns `shrineInstanceId`,
`materialId`, `collected`, `remaining`, and `settledAt` in transaction `values`.

The command derives accounting, Materials, purchased capacity, and crafting reservations from the
same transaction draft. One `DataService.Transact` callback settles prior work and commits the
Shrine debit with the Inventory grant, using one server timestamp and real launch metadata. It
never calls standalone settlement or a separate Material grant. The server rejects a selected
quantity it cannot transfer in full. Rejection rolls back gameplay changes, including staged
accounting, though DataService may record the rejection receipt and revision. Receipt replay never
resamples time or grants Materials twice. Jobs and reservations remain unchanged.

Run the static suite and runtime tests above. Transaction fixtures cover receipt safety, stale
selections, profile isolation, rollback, reservations, partial transfers, and retained work. Actual
connected/disconnected-player dispatch and durable saves still need a playtest. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-shrine-collection-command).

### Shrine-upgrade logic review

`ServerScriptService.Services.BaseService.ShrineUpgrades.Upgrade` is a feature-private pure
operation. It purchases only the next Shrine level using collected matching Materials and Gold.
Level 2 costs 1,000 Gold and 400 Materials. Level 3 costs 21,000 Gold and 1,000 Materials. The
shared Shrine configuration owns all six elements' 1/2/3 worker slots, 300/1,200/3,600 storage, and
target-level costs. Pure tests inject synthetic content; the atomic command below uses the
existing canonical launch definitions without changing the unfinished names or prototype assets.

Accepted upgrades settle the whole profile under the old storage limit before paying and increasing
the level. Existing workers, stored output, unfinished work, earned XP, and the batch schedule survive;
the new slot remains empty. Increased storage resumes production without backfilling full-storage
time. Neither Shrine output nor crafting-refund reservations can pay the cost. Tests cover both
transitions, all six elements, stale quotes/levels, insufficient funds, reservation protection,
full-storage pauses, and serialized mid-batch continuation.

The result contains the accounting ledger, replacement Material map, and remaining Gold. The
atomic command below now commits them together with its revision/receipt record, preserving
all other profile fields. Rejections leave every input unchanged. The pure reducer itself supplies
no authentication, remote, save migration, timer, auto-assignment, or UI.

### Atomic Shrine-upgrade command review

`BaseService.UpgradeShrine(player, request)` is the atomic command behind the admitted Shrine
endpoint for a connected player's already-loaded profile. `Types.UpgradeShrineRequest` contains
`requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`, `shrineInstanceId`, `expectedLevel`,
`expectedMaterialId`, `expectedGoldCost`, and `expectedMaterialQuantity`. Retry the original request
unchanged. Success returns `shrineInstanceId`, `previousLevel`, `level`, `materialId`, `goldSpent`,
`materialsSpent`, and `settledAt` in transaction `values`.

One `DataService.Transact` callback uses one server timestamp to settle at the old capacity, charge
owned Inventory Materials and Gold, and install exactly the next level with its receipt. It derives
resources and accounting from the same draft and resolves the quote against real launch metadata.
The shared level bridge preserves every assignment, identity, other Shrine level, stored output,
unfinished work, and earned/pending XP; new slots start empty. Neither uncollected Shrine output nor
crafting-refund reservations can pay the price. A failed purchase rolls back gameplay changes,
including staged accounting, though DataService may record the rejection receipt and revision.
Receipt replay never resamples time or charges twice.

Run the static suite and runtime tests above. Transaction fixtures cover next-level purchases,
stale quotes, receipt safety, rollback, reservation protection, and retained work. Actual connected/
disconnected-player dispatch and durable saves still need a playtest. The endpoint adds no menu,
model, automatic production lifecycle, profile auto-load, save request, or schema migration. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-shrine-upgrade-command).

### Shrine-dismantling logic review

`ServerScriptService.Services.BaseService.ShrineDismantling.Dismantle` is a feature-private pure
operation selecting a built Shrine instance and its expected level. It requires matching
Base/accounting views for every constructed Shrine. Individual Shrine requests require empty
worker slots. The altar route checks the selected slot and releases workers after settling
production. Either route requires collection of all whole output, including any due at removal.

Success removes only the selected Shrine from the returned accounting ledger and built-Shrine map.
Its unfinished progress and unresolved work are discarded; owned Mythlings and their earned/pending
XP remain. Purchased build slots, other Shrine positions, the permanent Station, and legacy stand
records are untouched. Players can reuse the freed slot for a new Shrine. There is no Gold or
Material refund, stored building or automatic collection.

Tests cover all six elements and levels, purchased-slot retention, stale/replaced instances, mismatched
views, batch boundaries, rollback, pending-XP continuation, and serialized detached state. The
atomic command below now commits the removal and surviving accounting with the profile's
revision/receipt record. It preserves canonical accounting rather than replacing surviving records
with the reducer's ownership-only map. Rejections leave every input unchanged. The pure operation
itself supplies no authentication, save-schema migration, model deletion, or menu.

### Atomic Shrine-dismantling command review

`BaseService.DismantleShrine(player, request)` is the atomic command behind the admitted Shrine
endpoint for a connected player's already-loaded profile. Requests contain `requestId`
(`<expectedRevision>:<unique token>`), `expectedRevision`, `shrineInstanceId` and `expectedLevel`.
Include `expectedBuildSlotId` only for a confirmed altar action. The guards are independent.
Retry the original request unchanged. Success returns `shrineInstanceId`, `shrineId`, `buildSlotId`,
`level`, and `settledAt` in transaction `values`.

One `DataService.Transact` callback uses one server timestamp, derives both views from the same
draft and settles production before removing the selected Shrine. `MaterialsStored` blocks
removal on either route. A stale altar slot returns `BuildSlotChanged`. Unfinished Shrine work
is discarded without forcing an early batch, while every owned
worker and its earned/pending XP remain. Other Shrine accounting, purchased slots, the permanent
Station, legacy state, Materials, Gold, jobs, and reservations are preserved. No refund is granted.

Failed removal rolls back gameplay changes, including staged accounting, though DataService may
record a rejection receipt and revision. Receipts bind identity, level and optional slot.
Replaying a removal cannot affect a replacement or resample time. Transaction fixtures
cover empty/occupied/storage gates, stale selections, receipts, rollback, and retained state.
Actual connected/disconnected-player dispatch and durable saves still need a playtest. Check that
the model disappears only on confirmed removal and a retry leaves any replacement intact. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-shrine-dismantling-command).

### Mythling-evolution logic review

`ServerScriptService.Services.InventoryService.MythlingEvolution.Evolve` is a feature-private pure
operation selecting an owned Mythling, its expected current form, and its expected next form. It
follows the current form's optional `evolution = { targetFormId, requiredLevel }` metadata; no link
means no further evolution, independently of rarity or stage. The catalogue sets the first
evolution at level 30 for Sparcub and level 6 for the other five Commons. All second links
require level 40. Each link also requires both forms to be released.

Evolution is manual and free, including while assigned or while Shrine storage is full. It settles
elapsed work under the old form before checking the earned level, then changes only that owned
worker's form ID. Identity, level, XP, pending credit, assignment slot, completed Materials, unfinished
work, and batch timing survive. Due XP can unlock evolution; incomplete batches are never awarded
early. An already-eligible Mythling can take two separate evolution actions at the same timestamp.

Tests cover eligibility, old/new-form production within a batch, stale requests, invalid/cyclic or
cross-element links, terminal forms, preserved inactive legacy fields, arithmetic rollback, and
serialized continuation. The reducer validates the selected reachable chain, while catalogue validation
checks all six complete launch chains. The server-only command below now commits the canonical form
change and accounting through revision/receipt protection, preserving unrelated owned/profile fields.
The pure operation itself adds no authentication, save-schema change, acquisition reset, or menu.

### Atomic Mythling-evolution command review

`InventoryService.EvolveMythling(player, request)` is a server-only command for the running service
and a connected player's already-loaded profile. `Types.EvolveMythlingRequest` contains only
`requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`, `workerId`, `expectedFormId`,
and `expectedTargetFormId`. Retry the original request unchanged. Success returns `workerId`,
`previousFormId`, `formId`, `level`, `xp`, and `settledAt` in transaction `values`; pending XP stays
private.

One `DataService.Transact` callback uses one server timestamp and real launch evolution links to
settle prior work under the old form, check eligibility, and update only the selected owned `typeId`.
Evolution is free and manual, including while assigned. Due XP can satisfy the configured level
requirement, but unresolved partial-batch credit is never awarded early. Identity, level, XP,
pending credit, assignments, stored output, unfinished work, inactive legacy fields, and the common
schedule survive. A sufficiently leveled Mythling can follow the next link in a separate request
without retraining.

Failed evolution rolls back gameplay changes, including staged accounting, though DataService may
record a rejection receipt and revision. Identity/current-form/target-bound receipts replay the
original result without resampling time or evolving again. Run the static suite and runtime tests
above for eligibility, all six chains, stale selections, replay, rollback, and retained-state checks.
Actual connected/disconnected-player dispatch and durable saves still need a playtest. This adds no
remote, menu, capture grant, schema migration, automatic production lifecycle, profile auto-load, or
explicit save request; the prototype roster remains unchanged. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-mythling-evolution-command).

### Mythling-sale logic review

`ServerScriptService.Services.InventoryService.MythlingSales.Sell` is a feature-private pure
operation selecting one owned Mythling with its expected current form and quoted Gold value. The
current form's optional `sale = { gold }` metadata owns eligibility and payout; no sale definition
means not sellable. Tests use synthetic forms with the approved 25/100/300-Gold launch prices,
without changing the unfinished roster.

The Mythling must be unassigned, including from a full Shrine. Final-copy sales are allowed. Level,
XP, inactive legacy Luck/Traits, rarity, and acquisition route never multiply the configured value.
Evolution changes which form supplies that value. Stale form/price requests, assigned workers,
invalid metadata, and unsafe Gold arithmetic reject without changing inputs.

Success settles the whole production ledger normally, removes only the selected worker, and returns
the replacement ledger and Gold balance together. Earned Shrine work and other workers' XP remain;
remaining pending XP leaves with the sold instance and never transfers to a replacement. Selling
does not force a partial batch, collect Shrine output, or touch crafting reservations.

Tests cover fixed prices, assignment/removal and evolution sequences, stale/repeated requests,
accounting boundaries, final-copy sales, overflow rollback, and detached serialized results. The
server-only command below commits the ledger, canonical owned-record deletion, Gold, and request
receipt atomically, serialized with assignment/evolution. The pure operation itself adds no
authentication, save-schema change, catalogue change, or menu. Prototype deletion remains separate
and rejects canonical forms or retained entries with Shrine assignments/pending credit; it is not a
sale API.

### Atomic Mythling-sale command review

`InventoryService.SellMythling(player, request)` is a server-only command for the running service
and a connected player's already-loaded profile. `Types.SellMythlingRequest` contains only
`requestId` (`<expectedRevision>:<unique token>`), `expectedRevision`, `workerId`, `expectedFormId`,
and `expectedGoldValue`. Retry the original request unchanged. Success returns `workerId`, `formId`,
`goldGranted`, and `settledAt` in transaction `values`.

One `DataService.Transact` callback uses one server timestamp and the current canonical form's sale
metadata to validate ownership, unassignment, and the expected form/price. It settles accounting,
removes exactly the selected owned Mythling, and credits Gold with the receipt in the same draft.
Final-copy sales are allowed; assigned workers must first be unassigned, even if storage is full.
Level, XP, acquisition route, and inactive legacy values never modify the payout. The sold worker's
remaining pending XP retires with that instance; every other worker's progression, earned Shrine
work, Materials, and unrelated currency fields survive. The shared Gold-credit guard also retains
headroom for every active canonical job's exact paid-Gold refund. DataService may resolve a due job
as transaction preparation, described below; the sale itself never consumes its reservations.

Failed sales roll back gameplay changes, including staged accounting, though DataService may record
a rejection receipt and revision. Identity/form/price-bound receipts replay without resampling time,
settling again, or paying twice. Run the static suite and runtime tests above for configured payouts,
stale selections, assignment gates, replay, rollback, and retained-state checks. Actual connected/
disconnected-player dispatch and durable saves still need a playtest. There is no new remote, menu,
capture grant, schema migration, production timer, profile auto-load, or explicit save request.
See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-mythling-sale-command).

### Atomic Material-sale and discard review

`InventoryService.SellMaterial(player, request)` and `DiscardMaterial(player, request)` operate on a
connected player's already-loaded profile. Exact quantity/owned-total selections and sale-price
quotes reject stale state rather than clamp to another amount; unchanged retries replay their
receipt. Only the six enabled normal Materials are eligible. Sale grants the configured payout
(initially 2 Gold per Material); discard grants zero Gold and leaves currency untouched.

Materials must first be collected from Shrine storage. Neither command collects or settles Shrine
work, spends crafting reservations, resets Shop stock, or blocks removal merely because Inventory
is over capacity. Sale also protects exact paid-Gold refund headroom. DataService can resolve due
jobs before the requested mutation in the same transaction. See the
[command contract](docs/TECHNICAL_DESIGN.md#atomic-material-sale-and-discard-commands)
for closed request/result fields and numeric-safety rules.

Run the static suite and runtime tests above for all six IDs, partial/full removal, stale quotes,
replay/conflicts, overflow, rollback, reservation retention, and over-capacity recovery. Playtest
connected-player dispatch and durable retention separately. There is no new GUI, remote, schema,
timer, profile auto-load, or explicit save request.

### Equipment sale review

`InventoryService.SellEquipment(player, request)` is a server-only, revision-bound command.
Select an owned instance with its exact definition/optional finish and quoted Gold value. The
command requires it to be unequipped, protects original starter grants, resolves the fixed sale
value from metadata, and removes the item and credits Gold in one transaction. All six crafted
sets initially sell for 50 Gold, independently of their acquisition route. Crafting refund
headroom remains protected, and retries cannot sell twice. The sale itself never changes loadout,
jobs, reservations, or Shrine work; shared transaction preparation may complete a due job first.

See the [Equipment sale contract](docs/TECHNICAL_DESIGN.md#atomic-equipment-sale-command).
Run the verification commands above for variant identity, ownership, starter/equipped rejection,
quote conflicts, numeric limits, and rollback. The sale adds no GUI, remote, asset binding, or combat
effect; loadout edits use the atomic commands above. Connected-player and durable-persistence checks
remain separate.

### Crafting Station playtest

Start Play with [Studio samples](#studio-playtest-inventory) enabled. Repeat the menu checks
with a controller and a narrow touch viewport.

1. Within four studs of your permanent Station, hold **Craft** for one second. Check that
   opening the menu locks movement, that **X** restores it and that another player's Station offers
   no prompt. The Station occupies no Shrine slot.
2. Check the six **Consumables** recipes. While no elemental set is available, confirm the
   **Weapons** tab and its question marks are absent. An undiscovered potion shows its cost
   of 20 Gold and three matching Materials and its 30-second craft time.
3. Queue two identical potions and one different potion. Verify the bar stays under the tabs, the
   counter changes from **0 / 3** to **3 / 3** and a fourth start is disabled. Check that
   costs are paid immediately and only the first job progresses. Close and reopen the menu
   while the queue runs.
4. Verify each result appears in the **Inbox** beside **X** when its timer finishes. Its
   recipe should become visible then, before collection. Check the revealed item's effect
   in **Info**.
5. On a phone, check that opening the Inbox dims only the rounded Station panel without
   drawing a rectangle at the safe area edges. Tap outside to dismiss it and check the panel
   returns to its usual brightness. Reopen it and check that **Collect** starts disabled.
   Select one of the duplicate potions,
   verify its checkmark and collect it. The other two potions should remain. Use
   **Collect All** and verify three additional potions in Inventory overall.
   The equipped weapon should stay unchanged.
6. Start another job for a fresh recipe. Cancel before completion and check that the exact
   payment returns, the recipe stays hidden and any waiting job moves forward. Repeat with
   samples disabled to check how insufficient Materials affect the action.

The server uses the unique Station mesh under the runtime Base and its
`CraftingPromptAttachment`. If only the mesh is authored, `BaseRuntime` adds the attachment
to the clone at the [configured local offset](src/ReplicatedStorage/Shared/Configurations/CraftingStations.lua).
An authored attachment keeps its placement. Check missing or duplicate meshes, removed
characters and out-of-range calls against the [access rules](docs/TECHNICAL_DESIGN.md#crafting-request-endpoints-and-world-access).

### Crafting transaction review

Run the verification commands above for `Network.Crafting.GetStation`, `StartJob`, `CancelJob`
and `CollectItems`. The [Station view](docs/TECHNICAL_DESIGN.md#crafting-station-read-view)
supplies the transaction revision, exact quotes, queue schedule and ready job IDs. Verify
retries, conflicting selections, shared rate limits and rollback of a stale batch. Both
collection buttons submit explicit job IDs. A later completion stays in the Inbox.

Check offline deadlines and retained discoveries separately with a disposable persisted
profile. Stopping Studio Play discards temporary profiles. Completion wins over cancellation
at the deadline, including during offline settlement. Existing paid jobs without `enqueuedAt`
keep automatic delivery. Older opaque reservation-only jobs stay intact. See the
[command and receipt rules](docs/TECHNICAL_DESIGN.md#crafting-commands-and-receipts).

### Inventory request review

`Network.Inventory` exposes rate-limited `EvolveMythling`, `SellMythling`, `SellEquipment`,
`SellMaterial`, `DiscardMaterial`, and `UpgradeCapacity` RemoteFunctions. Each forwards its matching
closed request to the existing atomic service command and returns its `TransactionResult`. Use the
projected `transactionRevision`, not the State packet sequence, and retry an unchanged envelope.
Admission precedes profile access; stopped or disconnected callers do no protected work.

The legacy `DeleteMythling` remote remains resolvable but now returns `UnsupportedAction` without
deleting, unassigning, settling work, or granting Gold. This removes its former unassign-before-delete
side effect. Saved Mythlings and prototype work are not removed; GUI callers are unchanged here.

Run the verification commands above for all six dispatch paths, strict payload rejection, duplicate
receipts, shared rate admission, non-mutating legacy rejection, and lifecycle cleanup. Real-client
transport and durable saves remain separate checks. See the
[Inventory endpoint contract](docs/TECHNICAL_DESIGN.md#inventory-request-endpoints).

### Headless Shop review

`ShopService.GetShop(player)` returns the current server-derived offers, personal remaining stock,
purchase eligibility, refresh time, and independent Inventory-upgrade quotes without changing data.
`ShopService.BuyOffer(player, request)` is a revision-bound atomic purchase: Gold, exact item delivery,
and personal usage commit together. The request quotes the period and lossless offer revision, never
a client-selected result or price. All six Materials remain listed after selling out.

The initial schedule uses Unix epoch zero and hourly boundaries. Featured rotates Fire, Water,
Earth, Air, Light, Dark, with one matching Sword & Shield at 300 Gold per player per hour.
If the scheduled set is unavailable, the Shop omits Featured and keeps the same refresh time.
Each normal Material has ten personal units per hour at its configured buy price. Reconnects,
server changes, catalogue revisions, Base size, and Inventory upgrades do not replenish stock;
missed allowances never accumulate. Publish future catalogue changes at a shared period boundary.

Saved `shop` state contains only a period index and purchased quantities. It is initialized or
advanced only with a successful purchase, not by opening a view or by a reset timer. Malformed or
future-period state fails closed without being erased. Crafting output/refund reservations remain
protected. Featured delivery retains the exact definition/finish and never equips or grants XP.

`Network.Shop.GetShop` and `BuyOffer` expose those commands through rate-limited RemoteFunctions.
Get returns the read-only Shop result; Buy returns `{ transaction, shop? }`, adding a fresh Shop
result only for expired/changed offers. Successful retries still replay after refresh. Quote revisions
are transaction revisions. The Material quantity dialog submits the selected amount through
`BuyOffer`. Test cancellation, shortage and expiry. Building remains a separate confirmation at
the altar.

On a landscape phone, double-tap **Buy** about 250 ms apart with another Material card behind
the button. Verify stock, Inventory and Gold change once and the grid stays open. Repeat with
three quick taps. Once the grid returns, another card outside the button area should respond
immediately. The card under **Buy** should respond 350 ms after confirmation or as soon as the
grid returns if the server took longer. Closing and reopening the Shop clears the guard.

Run the verification commands above for refresh boundaries, stale quotes, retry/reconnect behavior,
exact delivery, old capacity, crafting reservations, numeric limits, rollback, request admission,
and endpoint cleanup. Connected-player transport and durable saves remain separate checks. See the
[Shop endpoint contract](docs/TECHNICAL_DESIGN.md#shop-request-endpoints).

### Elemental combat accounting review

Accepted, unblocked server hits now resolve the sword's configured effect from its authorized
definition/finish. Fire, Water, pending/active Earth, and Light share one first-wins slot. Air scales
only the same hit's horizontal launch, followed by any outgoing Light reduction. Dark restores
one tenth of a shield charge per accepted unblocked hit, capped at capacity. Even a final block
prevents the new effect. Sword swings require no charges.

Fire drains half a charge per second for two seconds. Fire and ordinary recharge share
one chronological accounting path, including loss of the last complete charge,
guard transitions, effect expiry, and zero/maximum limits. Earth requires a strictly post-hit airborne
observation followed by a later server-observed supported landing before its fixed timeout. Its
completed root grants the configured Earth-only recovery window. Water/Earth change voluntary
movement without anchoring, collision changes, or cancellation of forced knockback.

Effects survive Arena/equipment changes and original-attacker departure, but affected-character
death/removal clears them. Character attributes expose confirmed effect identity, phase, token,
server-time deadlines and Earth protection. Player attributes expose fractional `ShieldStrength`
and `MaxShieldStrength` for the guard shell and touch control.
All authority remains in monotonic server accounting; no client landing signal sets a deadline.

Run the verification commands above for partitioned accounting, overlaps, exact deadlines, composed
movement, support sampling, and accepted-hit effects. Multiplayer physics/tumbling, crafted model
bindings, variant-aware client input, GUI, and effect visuals are not proven by these isolated tests.
See the [runtime contract](docs/TECHNICAL_DESIGN.md#elemental-effect-runtime-implementation).

### Admin commands

Public chat commands use `/admin <command> <argument>` after syncing and starting a fresh play session:

- `/admin event blockstorm` starts the existing eight-second, non-colliding visual event. Only one
  Blockstorm runs at a time; it does not change combat, rewards, or player state.
- `/admin teleport fire` moves the requesting character to Fire Island's authored landing point.
- `/admin teleport base` returns the requesting character to their own assigned Base's `Spawn` part.

The old `/admin blockstorm` spelling is replaced; there is no `tp` alias or `help` command. Command
arguments are case-insensitive. Usage errors and results appear privately in chat, with a toast
fallback if the standard chat channels are unavailable. All current players have access, with
server-side rate limiting and one pending teleport per player.

For Fire, place an anchored, level Part named `TeleportPoint` under
`Workspace.World.ElementalIslands.FireIsland.Markers`. Use size `4, 0.2, 4`, disable `CanCollide`,
`CanTouch`, `CanQuery`, and `CastShadow`, and set `Transparency` to `1` after positioning. Put its top
just above solid walkable ground, with space for an avatar, and rotate around Y to choose the arrival
facing. Save these map edits in Studio. No `SpawnLocation` or respawn change is needed.

Water, Earth, Air, Light, and Dark resolve their configured island models the same way and report
that the island is not ready until its marker exists. Model names and request/landing settings live
in `src/ReplicatedStorage/Shared/Configurations/AdminCommands.lua`; update those names when replacing
island models. Missing destinations never fall back to an arbitrary model pivot. Teleports check
ground and overhead clearance, account for avatar height, request streaming when enabled, and cancel
if the character or destination changes while waiting. They do not reset Shield Strength, effects, capture
state, or progression; ordinary Arena/ring boundary checks continue to apply.

For more help, check out [the Rojo documentation](https://rojo.space/docs).

## Working in the repository

Read [AGENTS.md](AGENTS.md) before making changes. Follow the [project structure and coding
conventions](docs/CONVENTIONS.md), along with the [Studio/Rojo ownership
rules](docs/TECHNICAL_DESIGN.md#roblox-studio-and-rojo-ownership) in Technical Design.
