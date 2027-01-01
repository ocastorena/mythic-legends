# Mythic Legends — Technical Design

This document is the canonical implementation contract for architecture, networking, persistence,
transactions, and source ownership. The [GDD](GDD.md) owns gameplay rules, progression, launch
scope, pacing targets, and gameplay acceptance criteria. [UI guidelines](UI_GUIDELINES.md) own menu
behavior and presentation. [Conventions](CONVENTIONS.md) owns project structure and coding practices;
the [README](../README.md) owns setup and verification commands. Runtime tuning lives in
[shared configuration](../src/ReplicatedStorage/Shared/Configurations).

Requirements below describe the approved launch target unless explicitly labeled as current
implementation or a future update. Moving a contract into this document does not mean the prototype
implements it. See [implementation alignment](#implementation-alignment) before treating target schemas or transactions
as available APIs. Technical work must not add excluded or unapproved gameplay. The full Divine
Intervention system remains deferred and requires separate design approval. The existing public
`/admin event blockstorm` visual prototype is explicitly enabled; other launch systems must not
depend on it.
Ragdoll requires explicit post-launch approval. The GDD's six [elemental sword
effects](GDD.md#elemental-sword-effects) are approved for launch: first-crafted swords share the
wooden sword's base statistics and each adds its configured effect. All first-crafted Shield
variants share gameplay values and have no elemental ability. Sword & Shield is the launch archetype.
The wooden starter and each crafted variant occupy one Equipment slot apiece.
Additional archetypes and Stage 2 or later upgrades are future updates. Higher-stage stat divergence
still needs its detailed design and implementation contract; launch needs no Equipment-upgrade
endpoint or transaction.

## Runtime architecture

The first release uses the approved Rojo Bootstrap architecture and ProfileStore-backed player
persistence. `default.project.json` defines the canonical Roblox Explorer hierarchy; Studio-authored
descendants are preserved only at explicitly mixed-ownership containers.

- **MainServer** is the only server bootstrap. It initializes modules under
  `ServerScriptService.Services` in deterministic lifecycle order and owns the player join/leave
  wiring. `AdminCommandService` owns the existing Blockstorm visual prototype through its private
  helper. No post-launch services are auto-loaded.
- **Server services** own validation, authoritative simulation, mutations, persistence requests, and
  grants. No domain service independently loads a profile or writes a Roblox DataStore.
- **Feature-private modules** live beside their owning service's `init.lua`. Pure reducers there are
  directly testable but are not auto-started, remotely exposed, or part of the service's public API
  unless `init.lua` deliberately delegates to them.
- **Server-only shared modules** under `ServerScriptService.Shared` own contracts, arithmetic, and
  support used across feature services. They are not client-visible. `Infrastructure` separately
  owns technical runtime mechanisms such as logging, remotes, rate limits, and lifecycle support;
  it does not own gameplay or economy policy.
- **MainClient** is the only client bootstrap. It initializes state/networking before feature
  controllers under `StarterPlayerScripts.Controllers`.
- **Client controllers** own input, UI, local animation, sound, VFX, and rendering of
  server-confirmed state. They cannot mutate persistent player data, Arena ownership, capture state,
  or economy state.
- **Shared configuration** is version-controlled Luau content under
  `ReplicatedStorage.Shared.Configurations`. It contains static definitions and balance values only;
  it must never be written at runtime.
- **DataService** owns one ProfileStore session per Roblox user ID using the configured development
  namespace `MythicLegends_MVP_v1`. It reconciles defaults, associates the user ID, handles session
  termination, and ends the session when the player leaves. At launch readiness, the approved
  one-time switch to `MythicLegends_v1` leaves both the old prototype and development stores
  untouched. Within whichever namespace is active, forward-only schema upgrades
  add Base ownership, Shrine slots and levels, schema-7 accounting and
  [schema-8 slot unlocks](#schema-8-shrine-slot-unlocks) before reconciliation.
  The old v2-to-v3 prototype migration stays inactive.
  Future target-schema changes still require explicit migrations; reconciliation alone is not a
  migration. Registered pure profile hooks settle canonical production before loaded-state
  publication, at online checkpoints, and before release. Studio uses an isolated, ephemeral mock
  store. At startup the server reads the Boolean `ServerStorage.StudioSampleData` attribute
  (default on) only for sample eligibility in Studio. Published servers always disable samples.
  On a fresh current-schema mock profile, [StudioSamples](../src/ServerScriptService/Services/DataService/StudioSamples.lua)
  adds the [playtest inventory](../README.md#studio-playtest-inventory) alongside the one-time
  starter grant before Ready settlement. The template, reconciliation defaults and schema
  version stay unchanged. Reopening the same profile never replenishes spent or sold items.
- **Combat is the stated exception.** Its client-reported, server-validated relay and immediate
  local presentation remain exactly as defined in [client-reported sword
  combat](#client-reported-sword-combat). This architecture must not be changed by the general UI
  synchronization rule below.

## Initial loading

`ReplicatedFirst.LoadingScreen` owns the early loading presentation and its private `Assets` helper.
Preload only the initial view: visible startup UI, the current character, and nearby spawn geometry
selected from explicit map and owned-base roots. Do not scan all of Workspace/ReplicatedStorage or
preload catalogues, unopened menus, other players' bases, or every island at join.

Request streaming once around the actual character position, with the player's own Base Spawn as a
fallback. Bounded readiness checks re-resolve the character root, owned Base Spawn, and HUD as they
arrive; an empty container or global descendant count is not a readiness signal. Preserve the loading
timeout, minimum display, fade, and owned input/camera cleanup. Later content loads when needed.
Validate cold joins on target devices before claiming a load-time improvement.

## Project structure and coding conventions

`ServerScriptService.Shared.ProductionLedger` supports migration of historical stand production.
Live Shrine settlement uses the separate server-only `ShrineAccounting` and `ShrineAccrual` modules.
`ServerScriptService.Shared.Types` owns server service protocols;
`StarterPlayerScripts.Types` owns client controller and view-prop contracts. Saved-state, payload,
and configuration types needed by both runtimes remain in `ReplicatedStorage.Shared.Types`.
Feature-specific pure operations live beside the owning service: Base owns assignment, Shrine
upgrade, and dismantling; Production owns Shrine collection; Inventory owns Mythling evolution and
sale. Base owns assignment, upgrade, and dismantling commands, Production owns settlement and
collection, and Inventory owns evolution and Mythling sales. Canonical action endpoints delegate
to these command owners; automatic settlement remains server-only.
`Shared.ShrineAccounting` is the common transaction-draft adapter consumed by Base,
Production, and Inventory. Tests may require pure children directly.
Combat geometry helpers likewise remain private children of CombatService.

[Conventions](CONVENTIONS.md) owns the [repository layout](CONVENTIONS.md#project-structure),
[Roblox Explorer hierarchy](CONVENTIONS.md#roblox-explorer-hierarchy), naming, file organization,
typing, lifecycle cleanup, formatting, and logging rules. `default.project.json` is the executable
source of the Rojo mapping. This document retains runtime responsibilities, network and persistence
contracts, UI ownership, and the [Studio/Rojo boundary](#roblox-studio-and-rojo-ownership).

## Network contract

Rojo is the only creator of production remotes. `RemoteUtil.Resolve` validates their classes and
returns the typed domain structure; it must not silently create or replace missing remotes.

```text
Network
  Admin       Feedback
  State       Update, Request, SetGuideDismissed
  Inventory   EvolveMythling, SellMythling, SellEquipment, SellMaterial, DiscardMaterial,
              UpgradeCapacity, DeleteMythling (retired compatibility response)
  Shop        GetShop, BuyOffer
  Crafting    GetStation, StartJob, CancelJob, CollectItems
  Production  CollectShrine
  Base        GetBase, BuildShrine, ExpandBase, GetShrine, AssignShrineWorker,
              RemoveShrineWorker, UpgradeShrine, DismantleShrine
  Combat      StartAttack, ReportHit, SetShieldGuard, Reaction, Impact, GetLoadout, Equip,
              EquipEquipment, UnequipEquipment
  World       Spawned, ClaimState
```

- Client-to-server messages are untrusted intent. The owning service validates types, lengths,
  ranges, ownership, permissions, world state, and cooldowns before mutating anything.
- Every client-triggered endpoint must have an appropriate server-side rate limit. Client-side
  debounce exists only for responsiveness and is never a security boundary.
- Apply request admission before profile access or other protected work. Rejections must remain
  small and must not construct full state snapshots or start profile loads. `Combat.GetLoadout` and
  `Combat.Equip` use already-loaded profiles; while bootstrap is loading, return `NotReady`.
  Failed loadout responses omit `snapshot`; clients keep their last confirmed view. Successful
  responses retain the existing snapshot fields, including a valid empty Equipment collection;
  owned entries additionally carry optional `finishId`. Get is read-only, and the existing
  instance-only Equip endpoint uses the [atomic loadout adapter](#atomic-loadout-implementation).
- Use a `RemoteEvent` when no immediate response is required. Use a client-to-server
  `RemoteFunction` only when the caller needs an explicit success or error result. Never invoke a
  client synchronously from the server.
- Reliable gameplay state uses `RemoteEvent`; disposable high-frequency cosmetic telemetry may use
  `UnreliableRemoteEvent` only when loss and reordering are acceptable.
- Persistent state is confirmed through the revisioned State channel. Domain remotes do not accept
  arbitrary state keys, Instance paths, or generic mutation commands.

This endpoint inventory matches [default.project.json](../default.project.json). Declared endpoints
do not establish authored interaction bindings, GUI integration, or verified live-client dispatch.
`Inventory.DeleteMythling` is a non-mutating compatibility response, never a sale API.
Existing remote names stay unchanged unless an explicit migration updates declarations, resolver
types, server handlers, and client callers together.

### Inventory request endpoints

`Network.Inventory` declares six canonical RemoteFunctions: `EvolveMythling`, `SellMythling`,
`SellEquipment`, `SellMaterial`, `DiscardMaterial`, and `UpgradeCapacity`. Each accepts the matching
closed request type in `Shared.Types` and returns the existing `TransactionResult` unchanged.
`InventoryRemotes` binds them to the public InventoryService facade rather than constructing a
second set of mutation handlers. Its private `InventoryRequests` adapter forwards the original
payload; the owning command validates exact fields, quotes, ownership, and action-specific rules.
There is no client-selected target Player, arbitrary mutation key, price override, or timestamp.

Availability requires a running endpoint lifetime and the genuine connected calling Player. One
shared per-player budget admits all Inventory endpoints before profile access or other protected work;
`Configurations.InventoryRequests` initially allows a burst of six and refills two per second.
Unavailable/rate-limited canonical calls return `DataUnavailable`/`RateLimited` with revision zero.
Inventory actions are globally available, without character-alive, proximity, Base, or Arena gates.
Neither the adapter nor its rejection path loads profiles, constructs snapshots, changes saved state,
settles production, requests a save, unassigns workers, or unequips items. Canonical transactions retain
their existing shared preparation and settlement rules. Departures forget request buckets; Stop
clears all seven handlers and buckets, and retained callbacks reject after the lifecycle closes.

Do not preflight ownership, quantities, form, progression, or price before forwarding a retry:
transaction receipt lookup must still replay a committed sale after its item is gone or an evolution
after its form changed. Use projected `transactionRevision` for `expectedRevision`, never the State
packet sequence, and retry the original revision-bound envelope unchanged. Confirmed projected owned
identities/quantities and static catalogue metadata supply sale/evolution quotes; Shop's read-only
upgrade rows supply capacity quotes. These are selections, not authority; the server revalidates them.
No additional full Inventory snapshot or private reservation/pending-XP/receipt projection is added.

The old `DeleteMythling` RemoteFunction stays declared so existing clients can resolve it, but admitted
calls always return `{ ok = false, code = "UnsupportedAction" }`. It never reads/deletes a Mythling,
settles work, unassigns a worker, grants Gold, or starts a transaction. Unavailable and rate-denied
legacy responses keep its small `{ ok, code }` shape. In particular, the former unassign-before-delete
sequence is removed: a rejected legacy request cannot alter placement or earned work. Do not silently
translate instance-only deletion into a sale. Removing its old menu caller belongs to the separate
GUI integration. Live-client transport and durable persistence remain independent verification gates.

### Public admin chat commands

`AdminCommandService` is the single server listener for `TextChatService.AdminCommand`. Its strict
`/admin <command> <argument>` parser accepts `teleport` with a configured element or `base`, and
`event blockstorm`. The previous direct `/admin blockstorm` spelling is removed; no `tp` or `help`
command is registered. All current players have access, preserving the public prototype policy.
Malformed requests cannot select another player or pass an arbitrary position/Instance path.

`Configurations.AdminCommands` owns request limits, streaming timeout, landing clearance, and the
element-to-model mapping. Island markers are `Markers.TeleportPoint` children of the configured
models under `Workspace.World.ElementalIslands`, consistently named `<Element>Island`. The
configuration's `islandName` selects the model; missing markers remain unavailable.
`BaseService.GetSpawnPoint` resolves only the requesting player's assigned Base through its server
slot ownership records. The teleport helper verifies a living, unseated character, an anchored and
level marker, walkable ground, and overhead clearance before moving the character with `PivotTo`.
It accounts for avatar height and preserves the model's root-to-pivot offset, then clears existing
linear/angular velocity without resetting character or player data.

Only one teleport may be pending per player. Streaming is requested with a bounded timeout when
enabled; character identity, marker identity/transform, destination validity, and service lifecycle
are checked again after the yield. Reset, disconnect, or shutdown invalidates the pending move.
Shield strength, action deadlines, elemental effects, and capture state stay with their owning services;
ordinary position-based Arena/ring checks handle the new location.

`AdminCommandService.Blockstorm` implements only the existing Blockstorm presentation. The service
constructs one helper when it starts and destroys it when it stops, retaining the single-event guard
and cleanup of temporary parts, tweens, and tasks. It is not a separately bootstrapped service or a
shared service dependency; the full Divine Intervention system remains deferred.
`Network.Admin.Feedback` is server-to-client only: the server sends authored messages exclusively to
the requesting player. `AdminCommandController` displays them in the standard system chat channel,
with the existing toast system as fallback. Unfiltered command text is never echoed to clients.

## Client/server state synchronization

The Inventory header reads the owner-only `inventoryCapacity` projection. It contains
`used` and `limit` for Materials, Mythlings and Equipment from `InventoryCapacity.GetUsage`,
including stack rounding, active reservations and purchased upgrades. When all Material
slots are occupied exactly, the Materials entry also includes `roomById` from
`InventoryCapacity.GetMaterialRoom` for each launch type. This conveys compatible space
after reservations without disclosing job records. The projection is derived at runtime and adds no saved fields.

For every system other than the documented combat exception, clients send an intent request and wait
for a server-confirmed result before changing authoritative UI state.

1. The client may immediately show input feedback and a pending/loading state.
2. The server validates the request against the cached player document, metadata, runtime
   eligibility, capacity, affordability, and permissions.
3. For persistent mutations, the server uses a duplicate-safe DataService transaction while the
   ProfileStore session is active. The owning service applies runtime-only mutations without adding
   them to the profile. The server then returns or replicates the authoritative result.
4. The client updates inventory, Gold, Shrine output, Crafting Jobs, capture state, Equipment,
   Shield strength, and elemental effect state only from that confirmed result. Future Consumable buffs
   follow the same rule.
5. A rejection does not spend costs or grant the requested result and supplies a player-facing
   reason when appropriate, such as `InventoryFull`, insufficient Gold/Materials, invalid selection,
   unavailable capacity, or not-in-Arena. Independent production, completed jobs and Shield
   recovery can still advance.

Capture meters, Shield strength, active Shield state, temporary knockback immunity, elemental effect state
and deadlines, and active Arena contests are server-owned runtime state. They are not persistent;
they clear on disconnect or server shutdown. Reset clears the affected character's active/pending
effects and all capture progress. Arena transitions and Equipment changes preserve already-applied
effects and their deadlines. Owned Mythlings, earned Gold,
and other confirmed persistent progression are retained under the normal player-save contract.
Active Consumable buffs do not exist at launch, and their future disconnect behavior remains a
separate design decision.

Private player UI state uses a client-ready `Network.State.Request` snapshot followed by revisioned
incremental `Network.State.Update` packets. Only an explicit client-safe projection may be
replicated; the complete ProfileStore document, permissions, internal flags, and server-only state
must never be sent to the client. `LocalData` owns the client cache and change signal. A missed or
out-of-order revision triggers a bounded snapshot resynchronization instead of polling.

The [network contract](#network-contract) defines endpoint ownership and transport rules. Runtime
combat values may use an explicit server-confirmed presentation channel; they must not be added to
persistent profiles merely to display them.

### First collection guide

New profiles start with `guideStatus = "active"` at the one-time starter grant. Studio sample
profiles and existing saves without this optional field start with the guide hidden. The
rate-limited `State.SetGuideDismissed` RemoteFunction accepts only a boolean and returns whether
the loaded profile accepted the preference. Dismissal saves `"dismissed"`. Explicit reopening
sets `"active"` even after completion. Neither action changes the gameplay transaction revision.
Only a successful Shrine collection sets `"complete"`, in the same draft as the Material credit.

The active guide receives a private State projection of buildable Shrine IDs, remaining personal
Material stock, the refresh deadline, and owned Shrine storage, work status and estimated next
output time. These values come from the same readiness, Shop and accounting rules as their menus.
The client combines them with confirmed ownership, capacity, assignments and live Arena models.
It derives the current objective on changes and requests one new snapshot at a relevant Shop
rollover. No saved step index or client timer authorizes progress, a purchase or a collection.

The objective can carry one local destination. Wild targets retain the exact streamed Model
among equally suitable candidates. A Shrine target uses the owned instance ID and its current
slot attachment. The client derives the next crossing from the player's position, Arena bounds,
and the owner's Base pivot. Door and bridge offsets live in `Configurations.GuideNavigation`.
Missing or retired targets clear the marker. The guide never moves the player or the camera,
and ring and prompt distances here only control presentation.

An objective may also identify a menu action by Material, Shrine definition, owned Shrine or
owned Mythling ID. Each screen registers a scoped resolver with `UI.State.GuideHints` and
checks its current selection, quote and dialog before returning a live control. A single
non-interactive `GuideHighlight` follows that control while the hint applies. It never selects
an item, submits an action or changes focus. A confirmed partial purchase recalculates the
shortfall. A sale suggestion excludes assigned or retired copies and keeps a matching worker.
The Shrine screen remembers whether guidance was active on submission so the success notice
can acknowledge completion even if the State change arrives before the collection reply.

### Transaction and save guarantees

- Serialize persistent mutations per active profile. Validate against the same state that will be
  committed, then atomically apply every affected field and the request's resolution record. A
  failure must not leave a deducted cost without its result, receipt, or refund guarantee.
- Keep request IDs and bounded resolution records sufficient to reject stale/replayed commands or
  return the original result. Reusing an ID with a different payload is invalid. The same
  transaction includes inventory, currency, assignment links, reservations, and production cursors
  whenever they are affected together.
- In-session atomicity and durable persistence are distinct. A confirmed runtime mutation must be
  included in the profile's save lifecycle, but requesting a save is not proof it reached durable
  storage. An operation that requires durable acknowledgement must observe its transaction ID in the
  persisted save result before claiming that guarantee.
- `DataService.Transact` uses an already-active profile, stages edits on a detached document, rejects
  yielding/erroring callbacks, and commits the resolution receipt with the resulting state. Callback
  code must not perform outside effects or mutate borrowed live records. IDs have the form
  `<expectedRevision>:<unique token>`; the owning server feature derives the operation/signature from
  validated input. Retries carry the original ID, revision, operation, and signature. Changed payloads
  conflict; stale revisions cannot execute after bounded receipt eviction. Successful and domain-rejected
  decisions retain their original result, without retaining unbounded history. Replication exposes the
  current transaction revision, never private receipts or request signatures.
- `DataService.Update` gives server-authored transitions the same atomic path with a fresh request ID.
  Their source must already prevent duplicate events; retryable purchase/job commands must instead use
  `Transact` with a stable original request. Capture grants/removals, Material grants, and
  on-demand Shrine settlement use `Update` for server-authored changes.
- `DataService.RegisterMutationPreparation(owner, callback)` registers an ordered, non-yielding
  draft rule before DataService starts; registration then closes. After a new request passes
  revision/replay admission, `Transact` samples one server timestamp, runs every preparation on its
  detached draft, then calls the requested mutation with that same draft and timestamp. `Update`
  uses this path too. Preparation never opens a nested transaction or publishes an intermediate
  result. A domain rejection rolls back preparation and action together while retaining the normal
  rejection receipt; an error, yield, or lost session commits neither gameplay changes nor receipt.
  Receipt replays, conflicts, and stale requests never run preparation. Crafting uses this boundary
  to resolve due promises before acquisitions and other transactional mutations. Feature-specific
  preservation rules below describe their own edits, not a prohibition on this shared due resolution.
- `DataService.RegisterProfileSettlement(owner, callback)` registers a server-owned, non-yielding
  lifecycle rule during initialization. Registration closes before profiles load. All callbacks for
  one Ready, Checkpoint, or Release boundary receive one draft and server timestamp inside one
  transaction; none may perform outside effects. `DataService.Checkpoint(player)` uses only an
  already-loaded active profile. See the [production lifecycle](#automatic-shrine-production-lifecycle).
- The legacy `DataService.MarkDirty` API invalidates stale transaction revisions and publishes
  direct changes without preparation or rollback. All Base purchases use `Transact`.
  `SaveNow` requests an asynchronous ProfileStore save without acknowledging durable storage.
- Keep the store name and profile-key namespace stable when increasing the document's schema
  version. Changing a namespace is a separate data migration, not a routine version increment.

**Approved data boundaries:** the 2026-09-28 implementation trial started schema 4 in the separate
`MythicLegends_MVP_v1` namespace without migrating or overwriting the old
`MythicLegends_PlayerData_v2` prototype store. Development remains on that namespace. When the
experience is ready to launch, change the configured store once to `MythicLegends_v1`; do not make
that change during ordinary development. Launch creates fresh profiles in the current schema
without reading, copying, deleting or overwriting either earlier store. New launch profiles receive the
configured 100 Gold, protected starter identities, Inventory-upgrade defaults, empty crafting
reservation bookkeeping, and private transaction state. This is a one-time release boundary, not a
reset mechanism. Reconnects and future updates retain balances and ownership in
`MythicLegends_v1`; later schema versions require ordinary forward-only migrations without changing
its name.

The four prototype stands are retired. Keep saved `base.stands`, Mythling `standId` links,
`legacyPrototype` flags, and earned output intact. The private state projection omits the stand
ledgers and hides prototype copies. Inventory labels stand links on visible copies **Retired**.
Players cannot place workers on retired stands, collect from them, or earn additional stand output.
Converting assignments or balances to the Shrine system requires a separate migration.

## Client-reported sword combat

Gameplay behavior is defined by the GDD's [MVP player combat
system](GDD.md#mvp-player-combat-system) and [Shield actions](GDD.md#shield-actions). This protocol
preserves the approved MVP tradeoff: responsive visible-blade contact is reported by the attacker
and validated by the server. There is no independent server arc scan, position rewind, or
server-selected substitute target.

The logical message names used below are mapped to the existing endpoints:

| Logical message | Existing endpoint | Direction |
| --- | --- | --- |
| `MeleeSwing` | `Network.Combat.StartAttack` | Attacking client to server |
| Accepted swing acknowledgement | `Network.Combat.StartAttack` | Server to attacking client |
| `HitReport` | `Network.Combat.ReportHit` | Attacking client to server |
| Immunity rejection | `Network.Combat.ReportHit` | Server to reporting client |
| Guard request/release | `Network.Combat.SetShieldGuard` | Owning client to server |
| Accepted launch | `Network.Combat.Reaction` | Server to target client |
| Confirmed impact | `Network.Combat.Impact` | Server to observing clients |

The logical names are explanatory labels, not additional remotes to create.

`StartAttack` carries `{ sequence, character, previousSequence?, aimYaw? }`. Only an opener
can supply a yaw in radians. It sends no target ID. A follow-up names the preceding swing's
sequence. The owner receives `(character, sequence, isFollowUp, unlockAt, move)`. The server
supplies the swing's end time and the accepted move. `ReportHit` carries
`{ sequence, character, targetUserId, targetCharacter, contact? }`. Both character references must match the
current characters when the server validates the request. An otherwise valid report rejected
for immunity returns `(character, sequence, targetCharacter)` only to the attacker.
The optional `contact` is a cosmetic hint containing the contacted part and an offset in
units of its local half-size. It cannot establish contact, change the target or influence
any eligibility, guard, immunity or launch calculation.
`Reaction` includes the target character and server-authorized `move`,
and the receiving client rejects reactions for a replaced character.

`SetShieldGuard` carries `{ action, sequence, character }`. Send `Begin` once per eligible
press with a new sequence and the sender's current character. The server enters `Guarding`
and protects that character immediately on acceptance. Send `Release` on the last release
and `Lowered` at the lower marker for the same attempt. The raise track is cosmetic.
Messages from a previous character and stale markers cannot affect a later attempt.
Release and lowering cleanup bypass the activation rate limit. Hold LT/L2, the touch Shield, the right mouse button or `F` to guard.
Right mouse input still allows camera drag. Overlapping holds share a guard sequence until
the last release. Forced lowering clears held intent and requires a fresh press.

[Gamepad](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Gamepad.lua)
binds RT/R2 and LT/L2 as boolean actions in a client-owned input context. The separate
press and release thresholds in `CombatRuntime.gamepad` allow one action per pull. Bind once
for the controller lifetime across input modes. Disconnect cancels the gamepad hold and
clears latched trigger states. Touch and desktop holds keep their own release events.

Accept a Shield hold during the final `CombatRuntime.guard.bufferSeconds` of a swing,
during lowering or throughout an incoming hit reaction. Cancel all unsent cuts immediately.
While reacting, keep the hold through hit-stop, flight and landing. The reaction safety
timeout applies during flight. Outside a reaction, bound the wait for action locks by
`bufferTimeoutSeconds`. Wait for the local swing lock, playing track, matching server deadline
(falling back to `SwingLocked`), and full lowering. Recheck the exact mounted Shield
and at least one complete charge before sending one `Begin`. Losing focus, opening a menu, leaving the Arena,
changing Equipment or releasing the last input clears the queue. An unstarted hold sends
no guard messages and leaves movement and Shield recovery unchanged.

The server publishes character `GuardPhase` (`Lowered`, `Guarding`, `Lowering`),
`GuardSequence`, `ShieldGuarding` (actual protection), and `SwingLocked`. `GuardRequestSequence`
records a processed Begin request; `GuardRejectedSequence` identifies a rejected press in one
attribute, avoiding a split sequence/boolean acknowledgment. Client prediction grants no protection.
The server publishes `ShieldStrength` and `MaxShieldStrength` on the player. The client
requires a fresh press after a rejection or guard break, even when strength recovers.
The client allows `CombatRuntime.guard.confirmationTimeoutSeconds` plus one measured round
trip capped at that timeout for acknowledgement of `Begin`. Missing confirmation ends the
predicted hold. Release, cancellation and explicit rejection take effect immediately.

### Combat Loadout presentation

One owned Sword & Shield supplies both character-mounted Models. The saved
`combatLoadout.primaryWeaponInstanceId` points to the set. `EquipmentCatalog.Component` uses the
same finish for the right-hand sword and left-hand shield. Both mounts carry the set's instance
ID and their own component definition IDs. Keep the same hand attachments in the Arena and
sheath attachments outside. Attack resolves the sword and guard resolves the shield. Changing
equipment or crossing the boundary preserves active elemental timers.

#### Atomic loadout implementation

Canonical `CombatService.EquipEquipment(player, request)` and `UnequipEquipment(player, request)`
require a running service, connected Player, and already-loaded profile. Private `LoadoutCommands`
uses the existing `DataService.Transact` path, including shared mutation preparation, under
operations `Combat.EquipEquipment` and `Combat.UnequipEquipment`.

Equip accepts only `requestId`, `expectedRevision`, `instanceId`, `expectedDefinitionId`, and
optional `expectedFinishId`. Hand choices are invalid. Unequip accepts only `requestId`,
`expectedRevision`, `slot`, and `expectedInstanceId`. Inventory uses `PrimaryWeapon` for the whole
set. The server accepts `SecondaryWeapon` and `Shield` only to clear matching legacy references.
IDs are nonempty and bounded to 128 bytes and
revisions are nonnegative safe whole numbers. Signatures bind the exact selection, with absent
finish distinct from any finish ID. Validate the schema, owned entry, saved slot references, and
canonical definition/finish pair inside the transaction. Equip derives its slot and compatibility
from metadata. Unequip requires the expected occupant but does not resolve it, so explicit removal
can recover an unsupported or dangling reference without deleting retained Equipment. The loadout
edit itself changes no ownership, starter protection, capacity, or static item metadata; shared
preparation may still resolve a due Crafting Job in the same transaction.

Equip success values are `instanceId`, `definitionId`, optional `finishId`, `slot`, `changed`, and
`shieldUnequipped`. Unequip returns `instanceId`, `slot`, and `changed = true`. Selecting the already
equipped compatible item succeeds with `changed = false`; selecting a different saved occupant
for unequip rejects with `SlotChanged`. Stale definition/finish quotes reject with `EquipmentChanged`.
A launch selection must resolve both components from the same set. Reject standalone components.
Inside the Equip transaction, use `EquipmentReadiness` to check activation and both component bindings against
the server's Equipment folder. Both models must clone with a primary part, a Hitbox part and
the hand-grip and sheath attachments. Reject incomplete sets with `EquipmentNotReady` before
changing any reference. Inventory uses the same checks for display. Replays keep the original
receipt and Unequip remains available regardless of model readiness.
Equip replaces the primary reference and clears both legacy offhand references in the same
transaction. Unequip removes the selected reference. Neither action promotes a different item.
The `shieldUnequipped` result records removal of a legacy shield reference. Confirmed Inventory
updates put one check mark on the selected copy. Reject sales of that set or any retained equipped
reference. A future two-handed primary still excludes a shield.

`Combat.GetLoadout` only snapshots confirmed owned IDs/finishes and bounded saved slot references;
it never repairs or auto-selects an empty/unsupported slot. The existing rate-limited `Combat.Equip`
RemoteFunction remains an instance-only compatibility adapter. It resolves the owned selection and
uses a fresh server-generated revision-bound request ID for the canonical command. It does not
supply client-controlled retry identity or a hand choice. New callers use the canonical request envelope.

`Combat.EquipEquipment` and `UnequipEquipment` are the Rojo-declared retryable RemoteFunctions.
`LoadoutRequests` binds their raw envelopes to those same public CombatService methods and returns
`TransactionResult` without a second snapshot or mutation path. Callers quote projected
`transactionRevision`, not the State packet sequence, and retry the unchanged request. Do not check
current ownership, slot, definition, or finish before canonical receipt lookup: a previous unequip
must replay even when the slot is now empty. The existing `afterLoadoutCommit` gate is the only
post-transaction reconciliation; successful replay and unchanged selections still skip it.

All four loadout endpoints share the configured request budget (initial burst 12, refill four per
second). Legacy Equip and both canonical changes share the existing 0.5-second mutation interval;
Get does not consume that interval. `Configurations.LoadoutRequests` owns these limits. Availability,
rate admission, and any change interval are checked before loaded-profile access. A not-ready profile
does not start the change interval. Canonical rejections return `DataUnavailable`/`RateLimited` with
revision zero and no snapshot; legacy response shapes/codes remain unchanged. No endpoint loads a
profile or requires an alive character, proximity, or Arena membership. The server validates the
genuine connected calling Player rather than accepting a target identity. Departure clears shared
request state; stopping removes all four handlers, and retained callbacks reject before doing work.

After a fresh successful `changed` commit, reconcile only the current live R15 character: force
guard protection off, invalidate the previous swing authorization, and rebuild attachments from
current saved state. Replayed receipts and unchanged selections skip these runtime effects. Keep
the existing accounting object, remaining Shield fraction, attack cooldown, unfinished swing lock, immunity, sequences,
and any already-running lowering deadline. Combat timing stays in its monotonic `os.clock` domain;
the persistence transaction timestamp never advances or resets combat deadlines. Dead-character
presentation remains cleared until the next character initialization.

`LoadoutUtil` resolves ownership without writes. Mounted Equipment, authorized swings, and active
guard selections bind the exact instance ID, definition ID, and optional finish ID. Character/model
attributes and the hand Motor6D endpoints must match the saved selection before actions are eligible;
unknown or incompatible retained selections fail closed without rewriting them. Server resolution
and non-GUI client input use canonical definitions and finishes; existing previews and VFX retain
their compatibility map.
Crafted model bindings remain empty. Unavailable selections are omitted from the projected
loadout, character attributes and mounted gear without changing the saved reference.
Unbound items cannot mount or authorize combat and never borrow wooden assets.

#### Two-handed loadouts — future update contract

The loadout rules already use the definition's `handsRequired` value. Two-handed weapon content,
its authored grip and its attacks are future work. Validate compatibility even while sheathed.
A two-handed primary excludes left-hand actions. Keep previously owned sets in Inventory until explicitly
selected again. Preserve existing Shield strength and timing rules.

### Attacking client

1. Left mouse down, a right-trigger press and a completed playfield tap call the same attack function.
   [AttackTap](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/AttackTap.lua)
   checks eligibility on touch-down and release. Reject processed input, UI controls, holds,
   drags (even returning to the origin) and multi-finger camera gestures. A separate
   thumbstick finger can stay down. Tune tap duration and travel in `CombatRuntime.attackTap`.
2. The client sends one `StartAttack` activation with a monotonically increasing sequence,
   immediately plays the visible swing animation, and opens its contact window from animation
   markers, with a configured timing fallback when an animation lacks those markers. A player
   needs a fully lowered Shield to attack. A depleted Shield does not block attacks.
   At the descending diagonal opener's start,
   [SwordAim](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordAim.lua)
   chooses one upper-body yaw. Among eligible opponents in reach and in the forward
   cone with clear sight, prefer the most centered, including guarding players.
   Limit relative lateral lead and rotation using `CombatRuntime.swordOpener`.
   Each distinct press reserves one cut. A queued or playing opener can store two more
   presses for the reverse sweep and rising finisher. A sweep can store just the finisher.
   Extra presses cannot extend the opener deadline or spill into the next chain.
   A voluntary jump preserves the same sequence and buffered input.
   Consume one press per start, waiting each time for the previous cut's server
   acknowledgement and minimum link interval.
   After the last blade sample, a cut with no contact reports can blend into the next
   move. Otherwise wait for the track and hit-stop to finish. Recheck eligibility
   before sending the linked request with `previousSequence`.
   Expired inputs never turn into a new opener.
   For a fresh opener, `CombatRuntime.attackRecovery` allows one tap or click in the
   final 150 ms of cooldown, including during voluntary Shield lowering. A recent
   manual release also permits the input when cooldown is over. Normally the queue
   expires after 450 ms. A tap accepted during voluntary lowering can wait until
   that guard's lowering timeout if later. The matching guard must finish lowering
   and the swing lock and cooldown must expire. Recheck the weapon mount and Arena.
   A fresh guard, menu, loss of focus, character or Equipment change clears the input.
   Movement and aim remain live until the attack starts.
3. During that window, the client sweeps the visible sword blade through interpolated grip poses
   between frames. The mounted box stays at its fixed offset from the grip as the sword rotates.
   For each blade sample, compare the defender's limbs at the same instant in the frame.
4. Keep the sweep open through the end marker. Collect the first contact for each other eligible
   player. Within a frame order reports by sample, contact distance, root distance and user ID.
   Both client and server use `SwordSight` to check scenery. Player bodies, accessories and
   guard bubbles are excluded from the ray so they cannot obstruct another player's contact.
5. Send a separate `HitReport` per touched player using the same swing sequence. Remember
   user IDs across samples and frames so repeated limb or bubble contact sends no further
   reports. The first report gives `HitStop` a local timestamp for sword playback only.
   For each opponent,
   [SwordContact](../src/ReplicatedStorage/Shared/SwordContact.lua) expresses the blade
   point in the sampled limb or bubble pose and clamps it to that volume. Only this
   part-relative hint accompanies the report. No pose history is transmitted.
6. A swing without contact sends no hit report. It still starts normal recovery and cooldown.
   Walking near another player without activating the sword must never produce a hit.

Before welding a sword, `CombatService.EquipmentPresentation` aligns the mounted Hitbox's local
Z axis from the authored Trail's guard to its tip. The narrowest authored box dimension supplies
the cross-section. Swords without usable endpoints keep their authored box. Shields are unchanged.

For the marked opener, `hitMarkers` on the sword profile records the clip times of
`HitStart` and `HitEnd` (frames 8 and 10 at 30 fps for the wooden clip). Keep these times in
sync when replacing the animation. `CombatRuntime.swordPlaybackSpeed` sets all three sword
attacks to 1.5×. The marked opener draws at an additional 1.9× for the first five clip
frames (2.85× total), then returns to 1.5× before contact. Blend time and lateral prediction
scale with playback. Guard transitions, attack intervals and hit-stop stay in real seconds.
The start marker enables
contact. After simulation, the client clips the sweep to the marker times, including
the last partial frame. Trail markers only affect presentation. The horizontal cut
uses its own contact interval and
trail clock from `CombatRuntime.swordChain` (frames 5–11). Only unmarked clips use `hitStartFallbackSeconds` and
`contactWindowSeconds` for contact, measured in clip time. A stopped or missing swing cannot hit.
Only R15 body parts and the active Shield bubble can take contact. Accessory handles and
the invisible character root do not count. Every report shares the same server deadline.

During a swing the attacking client keeps two consecutive local poses of each eligible R15
part. It tests the blade against oriented limb boxes and the active Shield's spherical contact
volume, including its changing radius. Clipping the swing to a marker also clips the interval
used for target movement. A new part or a change beyond `CombatRuntime.maxContactStepStuds`
in one frame (initially four studs for either the attacker's origin or a target part) can only
make contact at the current frame endpoint if that endpoint is active. Pose history stays on
the attacker and expires with the swing. Server distance, line of sight and eligibility checks
still use the state at report receipt.

Each accepted launch or block publishes the target character's `KnockbackImmuneUntil` in
`Workspace:GetServerTimeNow()` time. Aim skips immune players. After an unblocked opener
or sweep the character also publishes `KnockbackFollowUpUserId`, `KnockbackFollowUpSequence`
and `KnockbackFollowUpAt`. The attacking client may sample the target as eligible at that
time only when its current cut links to that exact swing. Otherwise it still tests immune
bodies and active bubbles for a local glance using the same geometry and sight rules. A glance
plays once per opponent per swing, without a report, impact sound or hit-stop. It leaves the
target eligible for a later sample after immunity expires. Never interpolate an immune pose
into a hittable one. At expiry use the current endpoint, independent of the Player flag.

Simultaneous attackers can report before either sees the deadline. The server uses its own
monotonic timer and accepts only the first valid hit. A matching immunity rejection resolves
the other attacker's pending feedback without a pause and draws the glance at the saved blade
point. Discard old swing and character replies. No rejection broadcasts an impact.

Private `CombatController.EquipmentSelection` resolves the replicated character's definition,
owned-instance, and finish attributes through `EquipmentCatalog`. Prediction requires the correct
hand/item kind, a nonempty configured model binding, matching model identity/slot attributes,
PrimaryPart and Hitbox geometry, and the hand Motor6D's exact endpoints. A captured selection binds
the character, IDs, model, Hitbox, and motor; re-resolution compares those identities, not the
newly derived metadata table. Delayed attack and guard activation callbacks reject stale selections.
Changes to either hand's definition, instance, or finish invalidate local actions without resetting
attack deadlines or sequences. Guard release and lowering cleanup remain valid after selection loss
and retain the original guard profile's timing. The server still owns Shield strength, hit acceptance,
and elemental effects.
This integration does not change GUI rendering or bind provisional crafted assets.

### Server validation and relay

The server never independently scans the blade arc, rewinds player positions or replaces a
reported target. Each accepted `StartAttack` requires a fully lowered Shield,
starts the weapon cooldown and creates a short-lived authorization for that sequence. The server
then accepts or rejects matching attacker-target reports. It rejects conflicting guard and sword
requests, so a player cannot swing while protected.

Sword attacks spend no Shield strength. The normal cooldown is one second from activation.
The opener and sweep each allow one follow-up between 0.33 and 1.2 seconds after starting.
`SwingAuthorization` matches the previous sequence and mounted selection. Guard, unmount,
Arena exit and character replacement invalidate the link. The third cut ends the chain.
For network jitter, hold one request arriving up to 150 ms early until its server deadline
and revalidate it then. Allow 85 ms of grace at expiry. A fast cut can make contact during
this wait. Retain the first eligible report per
opponent for that pending sequence. Recheck all reports in arrival order only after accepting
the start. Canceling or rejecting the start discards them. Each accepted start replies to
its owner on `StartAttack` with the accepted move and recovery deadline.

The same blade report and validation rules apply throughout a voluntary jump.
Touchdown never selects targets, spends Shield strength or confirms an impact.

For accepted openers with a nonzero yaw within bounds, the server sets `SwordAimYaw`
and `SwordAimAt` on the character. Observers use a recent angle only during the draw
to set the swing pose. Yaw never enters server hit validation.

Before accepting a `HitReport`, the server verifies:

- The attacker still owns and equips the supported melee weapon recorded in the server-authorized
  swing. The server resolves its definition from the Combat Loadout; `HitReport` does not supply a
  weapon definition.
- The attacker and reported target are distinct playable characters.
- Both characters satisfy the Arena-only rule for that weapon.
- The swing sequence matches the attacker's latest server-authorized activation and this
  target user ID has not already been claimed on that swing.
- The authorization has not expired and the target is eligible under the immunity rule below.
- The reported characters are within the weapon's configured reach plus a bounded server-tolerance
  distance.

After checking the characters, Arena, weapon, sequence and deadline, `SwingAuthorization`
claims that target before the immunity, distance and sight checks. This prevents retries after
immunity expires or a character respawns. Other targets on the same swing remain eligible.
The report limiter supports seven opponents per shortest swing interval with a burst of 21.

For each accepted target, the server assigns a hit ID, settles combat accounting and checks
for a block. It resolves the launch or block, applies eligible elemental effects, records
temporary knockback immunity, relays the reaction to the target client and broadcasts the
confirmed impact. Each hit, including any Dark restoration, resolves once. The server
never applies health damage.

`KnockbackImmunity` stores the current target's monotonic deadline. Only an unblocked opener
or sweep records the attacking character, accepted sequence and a minimum interval of
`CombatRuntime.swordChain.rehitSeconds` (120 ms). Before immunity expires, only that
character's immediately linked swing can hit the target after this interval.
`SwingAuthorization` validates the predecessor and carries it into the accepted swing.
The server checks immunity both when queuing a report and on activation. Each accepted hit
replaces the window. A block or finisher clears the exception. Character cleanup and expiry
remove the window and its replicated hints.

`CombatRuntime.swordReaction` scales the equipped sword's planar speed, lift, initial
push duration and landing recovery per authorized move. Air and Light still modify only
horizontal speed. The opener and sweep use low lifts so real support still controls Earth
and landing input. The finisher uses the full profile. A Shield block carries zero
launch velocity and zero launch timers.

The server keeps only a finite, bounded offset on a direct R15 body part of the
target or its Shield bubble. It checks queued hints again at activation. A body hint is
valid only for a launch and a bubble hint only for a block. A missing, stale or invalid
hint drops out of the confirmation without affecting the result.

For a full 360° Shield, a valid attacker directly above or below the defender still falls
inside the guard arc, including while the defender is tilted. Narrower arcs require a
horizontal direction and facing. Coincident positions cannot establish a direction.

Reporting hits does not end the swing's action lock. Guard remains unavailable
until the configured, server-owned swing duration ends. An accepted guard activation invalidates any
outstanding hit authorization from the finished swing, so a late report cannot land while the
attacker is guarding. Equipment changes, Arena exit, or character replacement also invalidate
outstanding hit authorizations and clear incompatible action state; switching Equipment cannot reuse
a previous swing's authorization.

Changing Equipment must not refill Shield strength or reset the accepted attack's cooldown or action
lock, or skip a remaining guard transition. Clear invalid hit/visual state while retaining those
timing limits; an Equip request cannot be used to attack faster or raise a Shield before the
accepted swing ends.

### Elemental sword effects

Implement the GDD's [elemental sword effects](GDD.md#elemental-sword-effects) and
[initial effect tuning](GDD.md#initial-elemental-effect-tuning) through the existing accepted-hit
path. Resolve the effect from the authorized Equipment's definition/finish IDs, never a display
name or client-supplied effect. Keep effect parameters in configuration and snapshot the accepted
effect's parameters and server deadlines into runtime state; Equipment changes cannot rewrite them.

- Misses, rejected hits, immunity rejections and Shield blocks grant no elemental effect,
  including Dark restoration. The last available block still prevents a new effect before
  guard drops. Blocking leaves an existing negative effect in place.
- Fire, Water, Earth, and Light share one negative-effect slot per affected character. The first
  eligible accepted effect occupies it; later timed effects are ignored without replacing,
  extending, stacking, or queuing. A pending Earth root also occupies this slot. Ignoring the new
  effect does not reject the accepted hit's normal knockback or immunity.
- Fire drains `shieldDrainPerSecond` charges per second, initially 0.5 for two seconds.
  A fully lowered Shield continues normal recovery during the burn. Water modifies voluntary
  walking speed. Light modifies the affected attacker's total outgoing horizontal weapon force.
  Read their rates and durations from the effect configuration.
- Earth reserves the slot until the first server-observed landing after that hit's knockback,
  then roots voluntary walking/jumping for 0.75 seconds. Do not interpret the pre-launch grounded
  frame as that landing. Its pending deadline is three seconds after the accepted hit; no landing
  by that deadline releases the slot without granting recovery protection. Later hits do not
  extend the pending deadline or pause/extend an active root.
- When an actual Earth root ends, release the negative-effect slot and start three seconds of
  Earth-only protection. Another Earth effect cannot queue during that window; other negative
  effects may occupy the free slot. Neither Water nor Earth blocks forced knockback, changes body
  collisions, or independently prohibits attack/guard. Derive movement restrictions from current
  guard/effect state when an effect expires; do not restore stale movement values over another rule.
- Air adds 15% horizontal force to the same unblocked hit. If its attacker is affected by Light,
  multiply the entire horizontal force by 0.80 after the Air bonus: `1.15 * 0.80 = 0.92` of normal.
  Neither changes vertical launch or charges per block. Air does not create a
  second hit or bypass immunity.
- Dark restores `shieldRestore` charges to the attacker, initially 0.1 per accepted unblocked
  opponent, up to capacity. Air and Dark apply immediately even when the affected character's
  negative-effect slot is occupied.
- Both participants must be inside the Arena for a new hit. Existing effects and their landing,
  expiry, and Earth recovery deadlines continue across either player's Arena transition or
  Equipment change. Fire may drain outside and a pending Earth root may activate there. Reset or
  disconnect clears the affected character's effect state and capture progress; removing the
  original attacker does not clear effects already on another character. Bind callbacks to the
  affected character identity so an old timer cannot modify its replacement.
- Publish confirmed active/pending status and relevant deadlines for presentation. Outside the
  Arena, keep effects readable and disable attacks and guard.
  Clients may render visuals and countdowns, but cannot authorize effects or determine expiry.

#### Elemental-effect runtime implementation

`CombatState` owns the shared Shield and effect timeline. Its `negativeEffect` is an immutable
scalar snapshot with effect ID, kind, pending/active phase, unique monotonic token, accepted-hit start,
current deadline, and the relevant configured parameters. Expiry is resolved at the original deadline
even during a delayed update. `earthProtectedUntil` is separate from the one-effect slot. Effect-only
cleanup retains active deadlines and Shield strength. A new character starts with its own state.

`Advance` integrates the net lowered-recovery-minus-Fire rate over each interval and splits at guard
transitions, effect expiry, and analytical guard-minimum crossings. A burn ending exactly at the guard
minimum does not force lowering; any subsequent positive burning interval does. The engine never
credits guarded time afterward or caps regeneration separately before subtracting the burn.
`ApplyNegative` rejects replacement/extension while any timed effect is pending or active and observes
Earth-only protection. `RestoreShield` settles first and caps the Dark restoration at capacity.

Private `ElementalHits.ApplyAcceptedHit` resolves the outcome for each eligible opponent after
the server checks the swing, loadout, Arena, immunity, distance, sight and guard. Only an
unblocked hit applies the authorized named sword's effect metadata, never a client effect
ID. Its returned multiplier changes only the horizontal launch. The same owners still control
lift, charge use and immunity. One swing cannot grant another
effect or restoration for the same target. Plain sword hits still receive an outgoing Light modifier.

`EarthLanding.Sample` observes the affected current character each Heartbeat while Earth is pending.
It uses self-excluded, collidable-only server raycasts in the root's collision group. The upright
probe covers HipHeight plus the root's vertical half-extent and configured allowance; tipping removes
unearned upright reach, with a short LowerTorso support fallback. A qualifying upward velocity or lack
of support supplies an airborne observation; ascending contact is not a landing. `ObserveEarth`
requires a strictly post-hit airborne sample and a later supported sample with the same effect token.
The fixed timeout wins at its exact deadline. Neither later hits nor Arena/equipment transitions
replace this token, delay the timeout, or refresh a root/recovery window. Configurable observation
parameters and publication cadence live in `Configurations/CombatRuntime`.

`MovementRestrictions` owns only the Humanoid properties it overrides. `CombatState.GetMovement`
composes guard, Water, and active Earth before applying a rule. Walking, jumping, and rotation baselines
are captured independently and restored only when their restriction ends; releasing guard while
Water remains never restores full speed over the slow. No PlatformStand, anchoring, velocity, or
collision override is added by effects. All affected-character death/removal/disconnect paths clear
effects and owned overrides; ClaimService independently clears that character's capture progress.
Original-attacker departure does not traverse another character's state.

Confirmed character attributes are `CombatEffectId`, `CombatEffectKind`, `CombatEffectPhase`,
`CombatEffectToken`, `CombatEffectStartedAt`, `CombatEffectExpiresAt` and `EarthProtectedUntil`.
Empty effects use empty strings and zero. Published deadlines are converted to
server time for consumers without feeding those values back into monotonic `os.clock` accounting.
Publication continues outside the Arena. GUI/visual consumers remain separate work; no new remote,
model substitution, or crafted-asset readiness claim is made here. Deterministic
tests cover accounting, accepted-effect reduction, movement ownership, and support observations;
connected-player launch behavior still needs multiplayer verification with approved assets.

### Target client and presentation

- The target client accepts increasing server hit IDs across `Launch` and `ShieldBlock`
  reactions. Discard old and repeated IDs before replacing the active reaction. Remove
  launch forces on character cleanup. A block applies only the paired hit-stop and visuals.
- [LaunchMotion](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchMotion.lua)
  replaces the defender's running momentum once on the first simulation step after hit-stop.
  Each cut starts at its configured fraction of the authorized horizontal speed. The finisher
  takes the full horizontal speed immediately. The eased pulse integrates the remaining
  change and gravity compensation over the active part of each step. Extreme incoming
  velocities fall back to a single bounded pulse. If the floor cancels a fall during launch,
  the remaining lift stops at the authorized vertical speed.
- The defender captures the horizontal facing at impact, before hit-stop. The reaction keeps
  its existing `angularVelocity` field at zero for compatibility. On release the defender
  clears residual spin and holds the captured heading with one `AlignOrientation` on the
  launch attachment. It constrains only rotation. The launch force ends after the initial
  pulse. The attachment and orientation persist through the skid and are removed together
  on recovery, replacement, cancellation or timeout. Settling uses the same saved heading.
- Directional influence runs on the launched client's simulation steps after the server-authorized
  push finishes. Use the current intended movement velocity divided by walking speed, projected
  sideways relative to the original launch. This keeps the thumbstick's analog strength and
  the camera-relative input of the standard controls. Anchor a held input to the original
  camera heading until the stick returns to neutral so follow-camera turns cannot reverse
  steering in flight. Ignore input during guard transitions,
  guard, active Earth roots, zero walking speed, menus and text entry.
  `CombatRuntime.directionalInfluence` sets a 14% lateral dead zone and a maximum turn of
  16° over 360 ms. The window elapses even with no input. Clip the final step and apply only
  the impulse needed to rotate the current horizontal velocity at constant speed. Never
  restore lost speed or redirect a rebound. Steering stops at ground support or landing braking
  and shares the launch's replacement and cleanup lifetime. Blocks skip flight steering.
  No additional input remote, capture rule or server-side hit calculation is involved.
- Temporary knockback immunity protects against other attackers and unlinked hits. It
  leaves player-body collisions unchanged. Those contacts cannot grant or refresh immunity.
- `ImmunityFeedback` uses the replicated deadline to drive one occluded outline per avatar.
  The outline follows the visible reaction rig, yields to the initial impact flash, then
  returns to the live character if the pose ends first. Late replication never restarts the
  effect. `CombatRuntime.immunityFeedback` tunes the pulse, fade and local glance duration.
- [CombatAudio](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatAudio.lua)
  preloads each distinct recording in `CombatRuntime.swingAudio` and `impactAudio`.
  The local and replicated sword tracks trigger one spatial swish per cut. The opener's
  `SwingSound` marker and the blade trail clock share a single trigger. The sweep
  and finisher start their sounds when their procedural cuts begin. A missing
  ribbon does not silence the swing. The mounted legacy `SwordSlash` stays silent.
  Swings use a separate mix from confirmed hits and blocks.
- Only a confirmed impact triggers the full sound and burst, once per target character and hit
  ID. The accepted move selects the blade and punch layers. A block replaces them with
  a short metallic ping and thump. The last block drops the pitch and shatters as the
  shell breaks. The audio mixer schedules the shatter and finisher ring one hit-stop
  interval after impact, independent of playback pitch. A rejected contact produces
  none of those cues. Impact audio stays at the contact point through launch or character
  removal. The air rush follows the defender from observed takeoff and the landing thud
  plays at the floor with the dust burst. `CombatRuntime.combatMix` controls distance,
  pitch variation by hit ID and the time limit for late loads. Overlapping impacts play
  progressively quieter, with separate counts for participants and observers.
  Participants get the full burst and audio. Other players see smaller strikes and cyan
  Shield ripples without a target flash and hear the same pitches at reduced volume. Tune both
  scales in `CombatRuntime.observerImpact`. A final block keeps its true fracture radius for
  everyone, with the collapsing shell, expanding white ring and flying shards reserved
  for participants.
- [BladeTrail](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/BladeTrail.lua)
  samples the mounted sword after joint updates on each client. Its curved bands follow the
  grip from `TrailStart` (frame 6) through `HitEnd` (frame 10) for the opener, or through
  each procedural cut's own interval, interpolating the last partial
  frame just like contact. The measured tip carries a white edge, a white crescent and
  a translucent blue inner band. The descending opener fills early, the narrow sweep
  carries a long crest and the finisher widens as it rises. The clip clock sets the
  endpoints. Distance along the sampled path sets the taper so repeated poses during
  hit-stop share a width and tangent. A completed arc narrows and fades in world space
  even during hit-stop. Observers see a lighter crescent without the inner blue band.
  Reduce Motion keeps a short, narrow edge only. Tune the arc in `CombatRuntime.bladeTrail`.
  The trail can play on a miss and never reports contact.
- On a confirmed hit or block, `HitFreeze` holds each owner's movement and animation for
  the accepted cut's `pauseSeconds` (2, 3 or 4 frames at 60 Hz) or `hitStop.blockSeconds`
  (50 ms) on any block. The attacker uses the matching swing's
  `Impact`. The defender uses the matching `Reaction`. Only an unblocked hit starts a launch
  on release. A trade gives the incoming reaction priority. Other clients hold only the
  displayed pose. Impact sounds, bursts and camera feedback start on confirmation.
- `HitStop` separates consecutive attacker pauses with an advancing frame and caps them
  at two per swing. Every eligible defender gets a full pause. Keep listening briefly
  after the clip for replies matching a reported character, user ID and swing sequence.
- From the first local report, the sword track can ease to 12% speed for the measured
  ping plus 90 ms of scheduling allowance, capped at 300 ms. A reply ends the wait early.
  Keep the active arc at full speed while another nearby player could be hit. During
  slowdown, spend the normal sampling budget and clip both blade and target poses to
  its end. Subsequent reports cannot extend the wait. A confirmed impact, resolution
  of all reports as immune, or timeout ends the slowdown. Recover the lost motion at
  up to 190% speed without rewinding. A timeout alone produces no impact or pause.
  The next attack or guard clears the previous listener. Report, cooldown, immunity
  and Shield timers keep their original deadlines.
- The confirmed impact carries the target character, hit ID, accepted swing's `move` and
  the server's launch velocity. The receiving client uses the move for the visual and sound.
  The client requires the matching live character, even if the previous character has
  disappeared from replication. Each viewer resolves the part-relative contact against
  their current pose once for the sound and strike. The flash moves toward the viewer
  along the same sightline to remain visible over a limb or torso. A block projects the
  contact onto the visible shell. Missing parts fall back to the torso or guard effect.
  The opener flashes diagonally downward with a compact recoil. The sweep sends parallel
  streaks across the target as the shoulders twist. The finisher opens the chest under
  a rising fan of sparks. All three preserve facing. The two short recoils settle
  feet first without the finisher's full body lean.
  A white core holds through the hit pause inside a green slash. Short yellow points
  form an asymmetric outline along the cut, then the sparks separate as the pause ends.
  Nearby overlapping hits and bystanders skip secondary points and traveling sparks.
  Unrecognized moves use a radial burst. Tune the release and overlap in
  `CombatRuntime.swordImpact`.
  A paid block lights the contact point and sends elliptical ripples across the Shield.
  Participants also see a short burst of gold sparks deflect away from the guard.
  Only an accepted block that ends protection includes
  `exhaustedBubbleSize` and `exhaustedGuardSequence`. The client retires the shell for
  that guard even if the impact arrives before the guard flag clears. A newer guard keeps
  its own shell. The client replaces the normal ripple with a
  nonqueryable fracture and a deeper recoil on the visual rig. The server still clears the real
  bubble immediately. Cracks start on the incoming side, and the pieces scatter from the
  last point of protection around the stationary defender. Replayed hit IDs and impacts
  for a replaced character are ignored.
  Reduce Motion uses a stationary fracture and suppresses camera movement and impact flashes.
- [ImpactCamera](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ImpactCamera.lua)
  adds brief directional recoil for participants after confirmation. The three cuts build
  in weight, and a final block kicks harder than a normal block. Overlapping contacts keep
  the strongest kick. Observed takeoff adds a short lead and only the local defender gets
  a vertical dip on a hard landing.
  [CombatFraming](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatFraming.lua)
  uses the two participants' positions, avatar heights and relative velocity to pan
  horizontally and vertically at the player's current zoom. Depth offsets stay zero
  throughout the kick, launch, landing and return. The controller reads the field of
  view to calculate margins and never writes it. Long launches can carry the opponent
  out of frame to keep the local fighter visible. Simultaneous contacts prefer the
  local defender's exchange, then a launch over a block. A turn past the opponent,
  teleport or missing fighter ends tracking. Scenery bounds travel. Tune these responses
  in `CombatRuntime.impactCamera`. The controller restores its own position offset
  before each follow update and on cleanup. Roblox retains rotation, subject and zoom.
  First person, VR, Scriptable cameras and Reduce Motion skip these effects.
- [ShieldRing](../src/StarterPlayer/StarterPlayerScripts/UI/Components/ShieldRing.lua)
  surrounds the touch Shield button with a segment per charge. The colored arc shows
  whole charges. The white arc shows partial recovery from replicated strength, including
  while the button is disabled. The pressure tint and a static exclamation mark warn of the
  last block. The separate outline indicates a queued hold or a press awaiting confirmation. Only server-confirmed
  guard shows the pressed symbol. No separate bar or HUD binding is required.
- [ActionPose](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ActionPose.lua)
  drives the wooden pair's R15 poses for the local player and observers.
  [CombatMovement](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/CombatMovement.lua)
  fits the grounded ready stance to the avatar's joint offsets, standing height and boots.
  The Shield leads and the chest breathes over planted feet. The sword elbow rests
  beside the ribs, with the grip forward of the shoulder and the wrist aligned with
  the forearm. Changes to the rig or body scale trigger a new fit. During travel the
  Animator supplies the stride. Local velocity and thigh motion drive the lean, shoulders
  and sword carry. The wrist limits blade drop using the mounted sword length and the
  available clearance. Reduce Motion softens the breathing and step accents.
  Empty arms, sheathed Equipment and jumping retain the avatar's normal motion.
  One joint writer composes this base with guard and attacks. The base fades away before
  sword contact and returns through the release of a cut or guard, independent of the
  replicated action lock. No movement forces or root part transforms drive the poses.
  [SwingAnimation](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwingAnimation.lua)
  composes each cut with locomotion and keeps the opener's aim through
  the sample crossing `HitEnd`. A linked draw starts at the last visible pose.
  Otherwise the pose eases back to the avatar animation without extending the action lock.
  [SwordSweep](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordSweep.lua)
  keys the descending diagonal, reverse sweep and rising cut on the existing track.
  Each finish shares a pose with the next draw. The wrist rotation is solved from the
  interpolated torso, shoulder, elbow and desired blade orientation. The actual mounted
  sword still drives contact and trails. Track weight identifies the move to observers.
  Clip time, markers and hit-stop are shared with the input and contact code.
  [SwordStance](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/SwordStance.lua)
  keys the hip shift and rear heel roll separately from the sword's torso travel.
  The opener loads the left knee, the sweep pivots back to the right and the finisher
  drives upward from a deeper bend. [FootPlant](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/FootPlant.lua)
  measures each thigh, shin and boot from the fitted ready pose. For standing attacks
  it solves both legs around the planted left boot and right toe through draw, contact,
  linked cuts and release. A waist correction preserves the sampled chest and both
  hands. The same travel blend as locomotion returns the legs to the Animator during
  a stride. Reduce Motion softens the pivot and heel roll. Neither physical root
  movement nor airborne foot placement comes from the standing pose.
  [GuardAnimation](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardAnimation.lua)
  supplies full-body R15 keys for the lift, extension, planted brace and breathing loop.
  One joint writer spans guard transitions. Release blends from the last visible pose into
  the underlying avatar motion, including on cancellation. Input preloads the clips and
  plays the existing Shield tracks at negligible weight for marker timing and replication.
  Source marker times in `CombatRuntime.guard` must match the bound tracks. Playback speed
  maps the lift to `Equipment.presentationDefaults.raiseSeconds` and the lowering
  motion to the equipped Shield's `lowerSeconds`.
- After the confirmed hit pause, the client poses a temporary, noncolliding R15 copy near
  the camera. The live assembly retains its normal joints and mass distribution.
  If the defender is also swinging, keep the live blade visible through its final
  contact sample. On the next animation step, blend the copy into the current flight
  phase. Launch motion and dust continue during the handoff. The interrupted swing's
  replicated lock and its eventual release cannot cancel the airborne pose.
  [LaunchAnimation](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchAnimation.lua)
  times the short recoil from release, since replication can skip a low arc entirely.
  A settled remote on a supported floor can release its pose without a landing sound.
  The finisher waits for vertical motion accompanied by launch control or sufficient
  speed along the authorized launch direction. This separates it from a jump, even if a
  remote update first arrives on descent. During replication gaps the flinch relaxes.
  The pose catches up using projected forward travel without counting time twice.
  [ReactionPose](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/ReactionPose.lua)
  samples the limbs and body tilt together. The copy banks with steering inside the
  launch cone while preserving its captured heading. The finisher tucks at the apex.
  Remaining flight time above the measured floor controls when the legs extend. The
  shield-side boot leads through the catch and return to the ready stance. The pose
  and skid dust use the same move and impact severity as physical recovery.
  A hard impact holds the deeper bend briefly during the skid.
  On fixed support, the lower edge of the posed boots sets the copy's height. Recovery
  rechecks support through the skid so the copy can follow a fall from a ledge.
  A new attack or guard releases the landing pose. An Equipment change releases the
  copy at any point.
- On a Shield block the visual rig braces during hit-stop. Feet stay planted as the
  Shield arm folds and extends. The last block opens the arms and blends back to idle,
  interrupted by movement or a new action. Reduce Motion softens the recoil. Blocks
  produce neither skid dust nor flight trails.
- The finisher's observed takeoff starts the camera lead, air rush and
  [LaunchDust](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LaunchDust.lua).
  The tapered ribbon follows steering. Two short streaks flank the initial plume for
  participants. Smoke clusters by distance traveled, then gives way to smaller wisps
  as the gaps widen. Tune the spacing and fade in `CombatRuntime.launchSmoke`.
  Looking along the flight from either end fades the plume. Position corrections
  over ten studs clear the ribbons without drawing across the gap.
  Ordinary opener and sweep recoils skip these cues and their light landings skip the
  dust and thud. A hard drop still gets landing feedback. The first supported descent
  or matching local landing signal over a fixed floor ends the trail. Hard landings fan
  out along the ground using the last travel heading. Small puffs follow the skid
  until recovery ends or support is lost. Short drops raise only two puffs.
  Bystanders see a shorter trail, fewer particles and no skid. Reduce Motion keeps
  a softer upright pose, a stationary strike and two still landing puffs without a
  trail or burst. These visuals are independent of the server's Earth landing check.
- The defender's [Knockback](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/Knockback.lua)
  checks for a fixed floor within one step of a hard descent. It uses the avatar's hip
  height and remaining clearance to brake into boot contact. While the floor supports
  the skid, the last 60 ms ease out the remaining horizontal speed within the steering
  cone. The brake preserves prior friction losses and leaves rebounds alone.
  [LandingRecovery](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/LandingRecovery.lua)
  uses vertical speed and gravity to predict up to 160 ms of descent. A fixed floor within
  that range opens a local input window. Only observed support after simulation starts
  recovery. The pre-brake descent speed distinguishes hard impacts from short drops.
  Small rebounds against the same floor keep the timer running. Hard landings require
  at least 120 ms of settling. On level ground the opener and sweep have 30 and 40 ms of
  recovery. A finisher recovers in 200 ms on a hard landing or 100 ms on a short drop.
  Recheck support before standing the avatar upright and returning held movement to the
  Humanoid. Loss of support and replacement clear queued cuts while preserving a valid
  Shield hold. A reaction timeout clears both. Never move the character onto a lower floor.
  `CombatRuntime.landing` owns the thresholds and the late attack window.
- Accept a held Shield from incoming hit-stop onward. Defer attacks pressed within the
  landing window and held guard until recovery finishes. Recheck mounted Equipment,
  action locks and Arena membership. Check available
  charges only for guard. A held Shield takes priority over a queued opener. Releasing
  before recovery sends no guard request. A queued input neither spends a charge nor grants
  protection. Preserve any accepted swing and its contact window. Ordinary jumps and
  stationary blocks skip landing recovery. The matching local landing signal includes impact
  severity. Observers use visible descent. A new action or resumed walking releases the
  temporary landing pose without waiting for a replicated action lock.
- Visual and audio presentation is cosmetic. Failure to render an effect must not change hit
  validation, capture progress, temporary knockback immunity, or server-owned elemental effect state.

### Security boundary

Because the attacking client chooses the target, an exploit can fabricate plausible sword reports
within the server's distance, cooldown, Combat Loadout, immunity, and Arena checks. This
risk is accepted for the MVP and must be revisited if competitive stakes increase. Lightweight rate
monitoring and server telemetry may be added without restoring an independent server hit scan.

The client-reported exception ends at the positional combat reaction. Capture Ring membership,
capture meters, contest resolution, Mythling awards, Shield accounting and eligibility,
elemental effect selection/limits/timing, persistent progression, and all rewards remain
server-authoritative. Approved elemental effects do not expand client authority beyond reporting
contact and applying the confirmed physical reaction.

The target client applies the relayed physical reaction; server-owned capture meters do not make
client physics tamper-proof. A client that ignores displacement can affect its position in a
contest. Do not describe this architecture as fully exploit-resistant. Any later mitigation must
preserve the approved contact-reporting boundary unless the design is explicitly revised.

## Shield strength and guard accounting

The GDD's [Shield actions](GDD.md#shield-actions) define the charge rules. Strength belongs
to the current character's server runtime. Clients cannot spend, restore or grant charges.
Only guard requires a complete charge. Sword attacks rely on authorized timing and action
exclusion even when guard is depleted.

The current implementation isolates deterministic accounting in
[CombatState](../src/ServerScriptService/Services/CombatService/CombatState.lua). A completed hit
does not shorten its independent swing deadline. Equipment defines the initial 0.60-second swing
lock and 1-second start interval separately. Guard begins on acceptance. Voluntary lowering
uses a 100 ms minimum and a 0.8-second timeout measured from release. Early lower markers
wait for the minimum. Missing lower markers finish cleanup at the timeout.
Lazy settlement splits at those deadlines before adding lowered-time recovery.

- `Equipment.combat.shieldRechargeSeconds` must be positive and finite. Each Shield profile
  supplies a positive whole `shieldCapacity` in blocks, initially three for wood and four
  for all crafted variants, including Featured copies. Strength is a fractional number
  of charges clamped to that capacity.
- Initialize the first equipped Shield at full strength for each character. On a capacity
  change, `CombatState.SetCapacity` settles elapsed time before multiplying the current
  strength by the ratio of new to old capacity. Unequipping preserves the existing runtime
  balance. Re-equipping, crossing the Arena boundary or releasing guard cannot refill it.
- Recover one charge per three seconds fully lowered, including during sword attacks.
  Guarding and lowering pause recovery without erasing its fractional progress.
  Holding alone causes no drain. A full charge is necessary both to start and to keep guard.
- When processing guard requests, lowering markers and incoming hits, grant Shield protection
  only for an owned, equipped Shield and a compatible Loadout. Remove protection immediately if
  eligibility is lost, regardless of delayed callbacks. The two-handed compatibility
  contract uses this same path; ordinary unshielded hits remain valid.
- `CombatState.Block` settles elapsed time and validates active protection and at least
  one charge. A block spends exactly one charge and grants immunity without moving the
  defender. A remainder below one forces immediate lowering after the paid block.
  Preserve the remainder. Recovery requires a fresh press to restart guard. Rejected
  contacts and ordinary body collisions consume nothing.
- [ShieldPressure](../src/ReplicatedStorage/Shared/ShieldPressure.lua) uses the number
  of full charges available to tint and crack the visual shell. For capacity above one,
  divide `capacity - floor(strength)` by `capacity - 1`. A one-charge Shield always uses
  maximum pressure when ready. Every successful block prevents weapon displacement.
- Serialize Loadout changes, attack authorization, guard activation/release, elemental effect
  application/expiry, and incoming-hit resolution against the same combat state. Guarding and lowering reject
  attacks, independently of whether protection remains eligible. An active swing rejects guard
  activation until its action lock ends. An animation transition cannot leave Shield protection
  active during an attack.
- The server activates protection and creates a full-size queryable `ShieldBubble`
  on accepted `Begin`. Normal protection ends after lowering. Insufficient strength, Arena
  exit or unequipping ends protection immediately. The client sends no raise marker.
- [GuardShell](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardShell.lua)
  predicts a full-size, nonqueryable shell on local `Begin` and reuses it on confirmation.
  Pending input during recovery draws no shell. Remote observers follow `ShieldGuarding`
  and `GuardSequence`. A canceled or rejected prediction is retired. A confirmed final
  block fractures the shell and retires that sequence. The shell follows the root outside
  the character hierarchy to keep immunity outlines on the avatar.
  Replicated strength and capacity drive the cyan, amber and rose pressure colors. The
  last available block shows three cracks. The rim flexes and brightens on a hit, or
  stays still with Reduce Motion. Diameter and visual timing live in `CombatRuntime.guard`.
- [GuardFeedback](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/GuardFeedback.lua)
  starts a stationary brace and ripple on confirmed block. Resolve direction from contact,
  attacker position or the defender's facing. The recoil runs for `blockRecoilSeconds`
  independently of root travel. Reduce Motion keeps the warning and a smaller brace,
  omitting the rim pulse, expanding shock wave and flying pieces.
- For each refresh, action, incoming hit, effect change and forced cleanup, advance the
  timeline under the previous guard and effect state. Split at transition deadlines, effect
  expiry and Fire crossing the guard minimum. Apply the net recovery minus burn rate before
  clamping, so a fully charged Shield at the start of a burn receives the right result.
  Round only numerical noise at whole-charge boundaries. Advance the accounting clock even
  when strength stays unchanged. Publish the server-confirmed values.
- A burn dropping strength below one removes protection immediately and starts forced
  lowering. Losing protection alone does not begin recovery. Start recovery on reaching
  fully lowered, without an extra delay or retroactive credit for time spent guarding.

Validate unlimited sword swings at legal intervals with an empty Shield. From empty,
three fully lowered seconds restore one block. A complete refill takes nine seconds on
wood and twelve on a crafted Shield. Verify interruption at half a charge, guard breaking
with a partial charge left and a fresh press after recovery. Ring displacement can occur
before all charges are spent. Test the [configured effect values](GDD.md#initial-elemental-effect-tuning)
with normal recovery and depletion, including a burn expiring at exactly one charge and
Dark restoration capped at capacity.

## Arena population lifecycle

The current services share a server-time clock. `ClaimService/ContestState` settles per-contest,
per-player meters and returns ordered completion candidates before expiry is finalized; ClaimService
rechecks character identity, profile availability, and Inventory capacity before granting once.
The same finite-height ring membership governs progress, uninterrupted visits, and overtime.
Each client receives a private, character-bound `ClaimUpdate` for the current ring or a retained
decaying meter. The server selects the strongest other positive meter in that same contest, even
when its owner has moved to another ring. Changes to focus, rival identity or fill/decay mode
send immediately on the next sample. Stable active meters refresh once per second. The display
uses server timestamps and rates to interpolate up to 99%. Only the server resolves a winner.

`MythlingTimerController` reads the server's `State` and fixed `ExpireAt` for each Mythling.
`CaptureDisplay` draws a circular countdown in the existing world billboard. Only the focused
contest creates progress rings, with local progress on the outside and the strongest rival's
positive progress on the inside. Both follow server samples through decay and overtime.
Changing focus removes the rings from the previous clock. Characters have no capture bars.
While the local meter fills, the controller uses the same server-selected `rivalUserId`
and `rivalInside` to place one private marker in the local PlayerGui. A new target must stay
selected for 120 ms. Losing the target clears the marker immediately. A rival with decaying
progress can still own the red meter without being marked outside the contest.

The Arena draws Sparcub, Plipole, Spriglet, Fiffi, Glimpup and Mewisp with equal probability from
`MythlingSpawns.prototypeFormIds`. Capture takes 20 seconds,
progress decays one second per second absent, and lifetime is 240 seconds.
Stream Axolotl and Shadow Satyr retain Inventory metadata for their archived forms.
Startup independently validates the [18-form launch catalogue](#launch-mythling-form-catalogue)
and its 75/20/5 rarity weights. Author the launch assets and integrate the new catalogue into spawning before
release; do not infer live roster readiness from the six-contest target or validated business metadata.

Active encounters expose a `MythlingAura` tag and `MythlingTypeId`
on the model. The Environment controller resolves the element from the form and mounts
local effects at the primary part's pivot. Nearby effects use the environment quality setting.
Reduced Motion and medium distances retain only a static outline and glow. Farther models
release the effects entirely. Removing the tag on claim or expiry clears the aura immediately
to prevent overlap with the gold capture and escort effects.

Saved `dragon` records migrate to `mythling_0001` as described below. Sparcub replaces
Salennu for this ID.
All seven released forms record model, mesh, texture and animation IDs in `variants.regular.assetIds`.
Each `thumbnail` references a front-facing Inventory portrait. Templates may provide published `Animations.Idle` and
`Animations.Walking` references. Idle loops on the server after Arena placement, remains
active through overtime, and stops before escort. Walking uses Movement priority during escort;
idle uses Idle priority. Encounter teardown stops and destroys the animation tracks.
Missing optional clips leave the model static without changing capture.
Editor clips and source models remain authoring data; temporary Studio preview IDs must not be
retained as production animation references.

Plipole uses Water Common `mythling_0004`, Spriglet uses Earth Common `mythling_0007`,
Fiffi uses Air Common `mythling_0010`, Glimpup uses Light Common `mythling_0013` and Mewisp uses
Dark Common `mythling_0016`.
The Studio template owns the ground pivot, rig, regular surface and three animation references.
On capture, an available escort plays Happy once for its authored `DurationSeconds` before
turning toward the owner's Arena stairs. The encounter has already released its ring.
Walking uses the Travel asset at
escort speed divided by the clip's authored `StudsPerSecond`. Other templates retain their
existing playback speed when that attribute is absent.

`ClaimEscort` snaps the Base's bearing to one of eight radial entrances. Arch and island
suffixes differ. The current floor is flat up to the first step at 155 studs. The server
moves the ground pivot across the floor, curves the last turn and finishes one stud through
the portal at radius 154.5. Recheck the route and `MythlingJourney` configuration if the
stairs move or obstacles are added. No bridge navigation or second grant occurs.

The captured model carries `EscortOwnerId`, `PortalFrame` and the server time
`PortalOpensAt`. Each client uses these to join the current phase when the model streams in.
The owner alone sees the crown. The gate, outline, sparkle trail and spatial sound are
local effects. The server removes the model after the closing spark. The route is fixed
at the win and independent of the player's later movement, reset or departure.

On a successful grant, the server removes the zone tag and contest registration immediately.
The timer and inert zone remain for up to 0.6 seconds so clients can fade them on either
`CLAIMED` or `ESCORT`. The existing `World.Spawned` event's `Claimed` payload includes the
capture position. Nearby clients play one burst and spatial chime there, independently of
model streaming. Neither progress prediction, expiration nor streaming an escort back in
can trigger the cue. Presentation never delays a replacement.

`ClaimService` retains the contest's meters just before accepting the winner. After the grant
and contest closure, it sends a private `CaptureResult` on `World.Spawned` to the winner
and each rival with positive progress, including during decay. The winner receives the
variant ID, level and XP from the capture. Rivals receive the winner's display name.
Both use the form ID for catalogue presentation. `NotificationController` passes these
results to `ToastBus`. The public celebration never opens a personal notification.

Capture grants now enforce the configured Mythling limits of 24/36/48, derived from optional saved
`inventoryUpgrades.mythlings` (absent means zero purchases). Existing owned entries, including those
assigned to Shrines or above capacity, are retained and counted. The server-only
[capacity-upgrade command](#atomic-inventory-capacity-upgrade-command) purchases the next category
limit. The [capture-grant boundary](#canonical-capture-grant-boundary) supports the
18 canonical forms without activating their live spawn pool. New canonical captures alone initialize
`level = 1`, `xp = 0`, and `pendingXp = 0`; existing progression is not reset or migrated.

Enforce the GDD's [population and availability
rules](GDD.md#server-population-and-spawn-availability) through server-owned contest state. The
deployed launch server limit is eight players, and shared configuration specifies a capturable
target initially set to six and a maximum refill delay initially set to three seconds. Use the
same target in quiet and full servers; player count does not scale availability.

- For every new contest, independently select the rarity with initial probabilities of 75% Common,
  20% Rare, and 5% Epic, then uniformly select one of its six elemental forms. Apply this to both
  initial fill and replacements; do not enforce fixed rarity counts or roll rarity onto an owned
  form. Retain the chosen form through placement retries so failed positions cannot bias selection.
- Separate capturable-contest registration from model lifetime. Only unclaimed contests with valid
  active Capture Rings contribute to availability; pending attempts, claimed/escort models,
  decoration, and ended contests do not. Overtime contests remain registered and capturable.
- Populate to all six before enabling capture on a fresh server. Claiming or despawning a contest
  unregisters its capturable capacity immediately and schedules replenishment; delayed model cleanup
  must not hold the slot. Reaching the countdown deadline alone does not free an overtime contest's
  slot or trigger replacement.
- On activation, defer the existing Happy clip over Idle under the encounter's cleanup scope.
  The server's Spawned event triggers a short mint burst and rising stars at the spawn position
  for clients within 300 studs. Reduce Motion uses one stationary glint. Streaming a model
  back in cannot replay the cue. The Claimed event keeps its gold burst and spatial chime.
- Resolve each contest's spawn lifetime once: use the named form's optional override when present,
  otherwise its configured rarity's default. Initially all three launch defaults are 240 seconds
  and all 18 launch forms have no override. At the moment it becomes capturable, record the
  server start time and expiry deadline in runtime contest state. The initial population starts
  its countdowns together when capture opens; placement retries and prefill must consume no lifetime.
  Replacements start their own countdowns when registered as capturable. Entry, re-entry, and later
  configuration changes cannot reset or recompute an existing deadline. This is spawn state,
  not an owned Mythling attribute or player-save field; clients render the authoritative deadline.
- Measure each replacement deadline from the old contest's removal from capturable registration
  to the replacement's valid capturable registration, initially at most three seconds. Permit
  enough replenishment work to replace simultaneous removals within their individual deadlines;
  do not apply a three-second wait to each successive spawn in a serial queue.
  Validate non-overlap and ring placement before registering a new contest; a failed placement
  retries an alternative without counting as a spawn. Persistent placement failure is a
  map/configuration failure, not permission to overlap rings or extend the refill deadline.
- Capacity and exactly-one-award checks remain authoritative through contest resolution. Disconnect,
  reset, reaching Mythling capacity, and contest termination clear the relevant capture meters;
  entering overtime does not.
- Resolve progress, occupancy changes, countdown expiry, and awards through one ordered server
  contest lifecycle. Select the earliest eligible server-calculated completion time. For exact
  ties, use the server-recorded entry order for each player's current uninterrupted ring visit;
  leaving and re-entering starts a new visit. Record a unique entry sequence to resolve entries
  observed in the same update without using client timestamps.
- Resolve eligible completions through a lifecycle event's time before ending the contest. This
  includes a completion exactly at the countdown deadline or at the last occupant's departure.
  Award or despawn once; stale timers, entry events, and award requests cannot reopen an ended
  contest or produce a second result.
- At the countdown deadline, despawn an empty ring; otherwise enter overtime and preserve all
  meters. During overtime, continue normal capture and decay, allow new entrants, and end with
  capture or the first server-observed empty-ring state. There is no extra overtime timer.
- Track occupancy from connected players' current characters inside the ring independently of
  inventory capacity or meter existence. A full-inventory occupant keeps overtime active but
  cannot gain progress or receive an award. Reset/disconnect remove old-character occupancy; if
  this empties an overtime ring, end it. Delayed model cleanup does not preserve occupancy.
- Use one server membership test for capture progress/decay, uninterrupted visit and entry order,
  and overtime occupancy. Test the character root's horizontal position against the ring footprint,
  with a finite configured vertical allowance around the ring's floor that includes standing and
  the full normal-jump arc. A normal jump inside the footprint remains one uninterrupted visit;
  crossing the horizontal edge starts decay normally. Ground contact and airborne animation states
  do not determine membership. A character far above or below the ring must not count as inside.
- Store meters per contest and per player. Entering a different Capture Ring starts or resumes that
  contest's meter while previous meters decay normally; it does not reset them merely because the
  player's current target changed.
- Initialize every Common/Rare/Epic launch form to a 20/35/60-second uninterrupted capture
  respectively. Resolve rates from that form's configuration, not a runtime stage/rarity formula.
  For a meter normalized from zero to one, its progress rate is `1 / captureDurationSeconds` and
  its initial decay rate equals its progress rate. Scale both consistently if the representation
  uses percentages. Apply elapsed server time inside/outside the shared membership rule, clamp
  progress to its valid range, and award at completion through the ordered lifecycle above.
  Decay starts on leaving the ring, with no delay or immediate full reset; normal jumps inside
  retain progress. Re-entry retains remaining progress but receives new uninterrupted-visit priority.
- Validate authored island boundaries under walking, jumping, and configured knockback. Spawn
  placement must leave room to push players out of a Capture Ring before an outer barrier stops
  them; the population target does not justify rings pinned against boundaries.
- Wild Mythling presentation models must not physically block player movement or support standing
  on them. Keep Capture Ring membership detection independent of the model's physical collision.
  Player bodies retain [Roblox's default character collision behavior](https://create.roblox.com/docs/workspace/collisions#disable-character-collisions)
  in the Arena. Let the normal physics response handle body contact without extra push forces,
  custom contact resistance, or charge loss on ordinary contact. Do not change body-collision behavior
  when guarding or weapon-knockback-immune; the existing restriction on voluntary walking/jumping
  while guarding still applies. Ordinary contact never creates a sword-hit authorization, Shield
  block charge, combat-impact effect, or immunity event.
- A reset returns the player to the assigned Base spawn. Clear that player's capture meters and
  invalidate the old character's attack authorizations, guard state, forces, and pending reactions
  before rebuilding character presentation from the existing profile. Late messages from the old
  character must not affect its replacement. Reset is not a profile join or an online/offline
  production transition: it must not regrant starter items, replay offline accrual, or cancel Shrine
  assignments and Crafting Jobs.

### Canonical capture-grant boundary

`InventoryService.SaveWonMythling(player, params)` is a server-only award boundary used by
ClaimService, not a client-selectable acquisition or retryable purchase command. The existing
Inventory session must still refer to the player's loaded owned-Mythling collection. Private
`InventoryService.CaptureGrant` validates the closed selection payload and resolves the form from
the canonical launch catalogue. The server creates the owned-instance ID and acquisition timestamp.

The private selection is `{ typeId, variantId }`, with nonempty IDs of at most 128 bytes and
no extra fields or metatable. Accept only `variantId = "regular"` and recheck
[Mythling availability](#mythling-availability) inside the transaction. Reject retired IDs,
unreleased forms and legacy provenance. New captures qualify for matching Shrine work. Private
`CaptureGrant.new(dataSource, clock?, createId?, isAvailable?).Grant(player, params)` returns the normal transaction
result with `values.instanceId` on success; the public wrapper retains its `string?` result.

Use one `DataService.Update` with operation `CaptureMythling` to recheck the current derived Mythling
capacity, reject an existing instance-ID collision, and install the newly owned entry. Retain the
exact selected canonical `typeId`, initialize `level = 1`, `xp = 0`, and `pendingXp = 0`, and save only
owned state and metadata IDs. Neither stage nor rarity supplies starting XP. Do not grant Luck or a
Trait, copy static rarity/Yield/sale values, assign a Shrine slot, or award Gold. Reject malformed input, invalid
server-generated identity/time, unavailable data, or full capacity without a partial grant.
The transaction retains all existing entries and their earned/legacy state.

The draft must use the current player-data schema and a plain owned collection with valid owned
IDs/records and form IDs. Optional Mythling capacity-upgrade state must be a valid configured
purchase count, never coerced from malformed data. Sample `workspace:GetServerTimeNow()` only inside
the transaction after these state, definition, and capacity checks; the default identity generator
then supplies a `myth_`-prefixed GUID. Reject nonfinite/negative time or a malformed/colliding generated
ID. Tests may inject the clock, ID generator and availability check. Throwing or yielding callbacks retain the transaction
engine's rollback guarantees.
Adding a new unassigned worker changes no prior production input and grants no earlier work/XP.

ClaimService remains the source of award uniqueness: its ordered resolution rechecks the current
character/profile/capacity, marks the contest as claiming, calls this non-yielding grant, and closes
the contest after success. `DataService.Update` provides atomicity but does not make repeated
independent calls with fresh server request IDs idempotent. Do not expose this internal boundary as
a client retry endpoint or claim that its asynchronous save request acknowledges durable storage.

The seven released and two archived prototype definitions remain readable for existing saves.
Saved `dragon` records adopt Salennu's permanent `mythling_0001` identity during profile
preparation and receive `legacyPrototype = true`. These copies remain ineligible for Shrine work.
New Arena grants of the same ID omit the flag. The verified spawn pool and selection weights
remain unchanged. Validate multiplayer capture and durable saves separately from tests with
injected dependencies and serialized data.

## Production accrual

The [production calculation](GDD.md#production-calculation) and [Mythling
progression](GDD.md#mythling-progression) rules in the GDD own Yield, XP, storage, and evolution
behavior. The server implements those rules as fixed chronological batches on a common schedule
across a profile's Shrines, using saved accrual time and mutable state. The initial configured batch
interval is **one second**; it does not require one save or network update per second. Worker changes
do not shift that schedule.

Set each launch Common/Rare/Epic form's initial unmodified base Yield to **12/18/32 Materials/hour**
respectively in Mythling metadata, shared across the six elements. These are fixed form values,
not an additional rarity multiplier. Convert rates consistently when accruing working seconds;
one unchanged worker earns one Material's worth of progress in 300/200/112.5 seconds respectively
before level scaling. These are nominal production times, not batch intervals or separate per-item
timers. Use the configured batch cadence for production and activity-based XP, including intervals
that advance unfinished progress without completing an item. Resolve completed whole output at the
normal batch boundary; clients cannot grant it from a displayed countdown.

Resolve level-adjusted Yield as `currentFormBaseYield * (1 + yieldGainPerLevel * (level - 1))`,
with shared initial `yieldGainPerLevel = 0.01` and a level cap of 100 across all launch forms.
Sum assigned workers' level-adjusted Yield. The same deterministic rate applies online and offline;
launch production has no Luck rolls, Lucky Yield bonus, or Passive Trait modifiers.
This is an additive base-Yield bonus, not compound growth. Derive it from current form metadata
and saved level, without persisting a copied rate or accumulated Yield bonus. Preserve fractional
rate precision until whole-output accounting. Evolution settles prior work first, then uses the
new form's base Yield at the retained level; levels gained in a batch affect later batches only.

Shrine storage and Material inventory contain non-negative whole quantities only. Track unfinished
production separately as progress toward the next completed Material; it is not a stored or
collectible item. Preserve enough progress for low Yield to eventually complete an item.

Unfinished progress belongs to the built Shrine instance. Swaps, removals, and evolution retain the
work already earned there; new Yield affects subsequent work only. A moved Mythling does not carry
production progress to another Shrine. With no assigned workers, retain progress without accruing
output or XP; resume when workers are assigned and never backfill the empty interval. Online/offline
transitions likewise retain progress and do not change production rates or worker eligibility.

The activity owns the XP earning rate. Launch has one shared Shrine-work `baseXpPerSecond = 1` in
production configuration, used across all elements and Mythlings. Shared progression metadata
sets the next-level requirement to `120 * currentLevel` XP, with cap 100; it does not set the
activity's earning rate. Cumulative XP from level 1 to level N is `60 * N * (N - 1)`.
At the initial activity rate, levels 6, 30, 40 and 100 take 1,800, 52,200, 93,600 and 594,000
eligible working seconds respectively, resolved at normal batch boundaries.
Keep these values configurable. Chronological accrual must
process every earned level before subsequent batches, including during offline settlement.
Reaching the level cap stops new XP accrual but not Material production when storage is available.
Preserve already-earned XP, including unresolved pending credit and the cap-reaching batch's
remainder. Capped working time does not bank additional XP. Yield, form,
rarity, and online/offline status do not modify the activity's XP rate. No additional activity system
or player XP is needed for launch.

Luck, Lucky Yield, and Passive Traits are deferred together. New launch captures neither roll nor
require Luck or a Trait. Preserve any existing saved Luck values and Trait IDs as inactive legacy
data; they affect neither production nor XP and are not exposed in launch UI. Their future
acquisition, effects, configuration, and migration behavior need a separate approved design.
Initial Shrine capacities are 300/1,200/3,600 whole Materials at levels 1/2/3 across all elements;
derive capacity solely from Shrine level, never from assigned workers or a target fill duration.

1. Resolve the Shrine's output Material, capacity, assigned Mythlings, and current form/level
   statistics from saved IDs and the current production configuration. On join, process unresolved
   offline time with that configuration; retaining old production-rule versions per player is not
   required. Keep the configuration consistent throughout
   one accrual transaction. Never reprice already settled output or awarded XP.
   Sum eligible workers' level-adjusted Yield without a Shrine-level production multiplier. Upgrading
   capacity does not increase individual Yield or the activity's XP rate, and empty slots produce
   nothing.
2. On join, collection, and any change to production conditions, settle the preceding interval under
   its saved assignments and form/level progression, using the configuration policy above. Perform
   this settlement before assignment/removal, evolution, or a Shrine upgrade mutates those inputs.
   Preserve earned contributions to an unfinished batch under the inputs that produced them;
   do not recalculate prior work using the replacement worker's stats.
   Changes do not restart batch timing or force an extra completion. The normal accounting schedule
   continues through empty intervals, which add no work.
3. Resolve working batches in chronological order across affected Shrines. Each Mythling earns
   `baseXpPerSecond * eligibleWorkingSeconds` for its own time assigned while storage is available,
   including work toward an unfinished Material. Concurrent workers each earn independently. Retain
   earned XP contributions by owned Mythling instance ID when workers change; never calculate the
   whole batch from its final roster. Award at the normal batch boundary, including credit earned by
   removed but still-owned workers. Pending credit belongs to the owned Mythling and survives
   dismantling its former Shrine. Resolve due credits on the profile schedule, including on join
   and before level-dependent actions, even if no source Shrine remains. Empty/full intervals add no
   credit; a level gained in one batch affects later batches only.
4. For each interval with unchanged inputs, accumulate new production work as
   `newWork += summedLevelAdjustedYieldPerHour * eligibleWorkingSeconds / 3600` for the current
   batch. Empty/full-storage intervals add no work. At the normal batch boundary, add `newWork`
   to prior unfinished progress, store the completed whole Materials that fit, and retain the
   remainder only while storage has space. Clear the resolved batch's new work together with its
   result. No random roll or additional multiplier is applied to new or retained work.
   The batch that fills storage grants each worker's normal time-earned XP even when some output
   cannot fit. Discard overflow rather than banking it as output or unfinished work. Subsequent
   full-storage time produces no Materials or XP.
5. Commit stored output, unfinished production progress, any unresolved batch work,
   pending XP contributions, level/XP changes, and the common accrual/batch cursors through DataService.
   Consume each pending credit once; moving, selling, or replacing a Mythling must not redirect its
   XP to a different instance. Retain sub-unit XP precision with the earned state instead of
   rounding each short interval independently.
   Retries and repeated collection requests must not award a resolved batch's output or XP twice.
   Full-storage time must not become deferred production or XP after space is freed.
6. Use the same accrual calculation online and offline, with server-authored timestamps; clients
   do not supply elapsed production time. Session boundaries are recovery bookkeeping, not modifiers.
   Settle online accrual before normal profile release and record `offlineSince`. At online
   checkpoints, settle each Shrine before advancing `lastOnlineCheckpointAt`; commit both together.
   After an unclean shutdown, the precise disconnect time may be unavailable: use the last persisted
   checkpoint as an estimated offline boundary. This recovery can treat unsaved online time as
   offline; it must never replay time before the profile's saved `lastAccruedAt`. On join, settle
   the saved offline interval before clearing `offlineSince` and starting online accounting.
7. Collection settles accrual and computes the whole quantity that fits in destination Material
   capacity after active crafting reservations. Transfer the exact requested quantity atomically
   or reject if it exceeds storage or available space. Requests without a quantity transfer as
   much as fits. Keep uncollected Materials in the Shrine and preserve unfinished production
   progress and batch timing. Return the transferred quantity and remaining stored output.
   If no completed Material is stored, return the empty-storage state before checking capacity.

Production and XP retain their working-batch cadence; completing an individual Material does not
create an extra XP award. Future Luck, Traits, and rare-Material output must preserve whole-output,
capacity, and settlement guarantees, but need no launch configuration or runtime support.

For accounting verification, 0.8 previously retained progress plus 0.2 newly earned work gives
one whole Material and zero remaining progress, assuming storage has space. Splitting an unchanged
interval into smaller settlements, swapping workers, or reconnecting must preserve already earned
work and XP rather than rounding each interval or replaying its result.

The server-shared `ShrineAccrual.Accrue` reducer implements this arithmetic with injected
form/Shrine metadata and a profile-wide `lastAccruedAt`/`nextBatchAt` schedule. Its returned ledger is
not a replacement PlayerDoc or owned-Mythling record. Its callers merge the accounting fields into
a single transaction, preserving identity and inactive legacy metadata. ProfileSchema
initializes the common schedule once under the [schema-7 foundation](#schema-7-shrine-accounting-foundation).
The server-shared [draft adapter](#shrine-accounting-draft-adapter) retains this schedule; live
callers must settle before changing inputs. Changing cadence requires explicit schedule
reconciliation, not resetting partially earned work.
Shrine-to-Material IDs are fixed by the [launch Material catalogue](#launch-material-catalogue).
Preserve these identities when integrating persistence so settled output cannot be reinterpreted.
Long intervals coalesce identical complete batches only as far as the next level or storage-fill
boundary; later work uses the changed inputs. There is no offline time cap. Empty/full intervals still
advance the cursor, and pending XP resolves even after its source Shrine is removed. Existing whole
output and progress are retained if current capacity is reduced below stored output; it earns no new
work until space is available. The [on-demand command](#on-demand-shrine-settlement) and
[automatic profile lifecycle](#automatic-shrine-production-lifecycle) use the adapter inside a
profile transaction. Player-facing integration remains separate work.

### Shrine-accounting draft adapter

`ServerScriptService.Shared.ShrineAccounting` is a server-only draft adapter shared by Production,
Base, and Inventory; consumers do not reach into another service's private children.
Its `SettleToDraft(draft, now, metadata?, production?, progression?)` returns `(boolean, code?)`.
Its input is a prepared current-schema player-document draft, not a client-supplied ledger. It
defaults to the real `MythlingForms` and `Shrines` metadata and shared production/progression tuning;
tests can inject them. It maps each participating owned record's existing `typeId` to the detached
engine's `formId`, using the owned dictionary key as worker identity. It neither renames `typeId`
nor persists a second worker map.

Known forms require explicit valid `level`, `xp`, and `pendingXp`; absent values are not acquisition
defaults. The adapter rejects a canonical entry with a legacy `standId` to prevent double assignment.
An unknown form, or a known ID explicitly marked `legacyPrototype = true`, may be skipped unchanged
only when no Shrine references it and its `pendingXp` is absent or zero. Archived prototype entries and
canonical Shrine workers may therefore share a form ID without sharing production eligibility. An opaque
assigned form or one with invalid/nonzero pending credit rejects
the operation rather than losing earned work or advancing its clock past unresolved credit.
Backdated time, unprepared/invalid state, and engine validation failures reject without changing
the supplied draft. This adapter does not migrate old saves, initialize clocks, or fix corrupt state.

`ReadSnapshot(data, metadata?, production?, progression?)` reuses that canonical adaptation for
server-only queries. It validates the complete ledger at its saved cursor without sampling time or
accruing work, returning `{ state, metadata }` plus an optional error. The state is detached and
deeply frozen; reading neither freezes nor modifies the source profile (already-frozen valid input
is accepted). Default metadata is immutable; injected metadata is borrowed read-only. Consumers
must explicitly project approved public fields, never replicate this internal ledger. There is no
Apply counterpart: mutations still use the narrow transactional bridges below and reject frozen
draft roots.

After successful detached accrual, stage cloned changed roots before assigning the complete result.
Merge only `productionClock.lastAccruedAt`/`nextBatchAt`, each Shrine's `stored`/`progress`/`newWork`,
and participating Mythlings' `level`/`xp`/`pendingXp`. Preserve clock extras, Shrine identity and
definition, build slots, assignment maps, the permanent Station, owned identity and `typeId`,
unknown legacy fields, inactive Luck/Trait data, prototype ledgers, and all unrelated profile state.
`SettleToDraft` performs no form change, worker move, collection, currency payment, or ownership grant.

`ChangeAssignmentsToDraft(draft, now, change, metadata?, production?, progression?)` is the narrow
assignment bridge. It builds and freezes a fresh accounting view, calls the trusted synchronous
assignment reducer, and validates its result before staging accounting/progression and slot maps
together. The result must retain the exact worker and Shrine key sets, each worker's form, each
Shrine's definition and level, and have `lastAccruedAt` equal to the supplied time. It is not a
general snapshot/apply API and does not support acquisition, evolution, sale, collection, upgrade,
or dismantling. Assignment policy remains in Base's reducer; the shared bridge owns adaptation.

`ChangeStorageToDraft(draft, now, change, metadata?, production?, progression?)` is the corresponding
narrow storage bridge. It supplies the same fresh frozen view to a trusted synchronous accounting
change and requires the exact worker/Shrine key sets, forms, Shrine definitions/levels, and
assignment maps to survive, with `lastAccruedAt` equal to the supplied time. After validation it
stages only accounting and progression fields; it cannot move workers or install arbitrary owned
state. Collection policy and the matching Inventory grant stay in Production's private collector,
which commits both together in the same DataService transaction.

`ChangeShrineLevelToDraft(draft, now, shrineInstanceId, change, metadata?, production?, progression?)`
is the narrow sequential-level bridge. It supplies the same fresh frozen view to a trusted
synchronous change, requiring the selected Shrine's result level to be exactly its prior level plus
one and every other Shrine level to remain unchanged. Exact worker/Shrine key sets, forms, Shrine
definitions, and all assignment maps must survive; `lastAccruedAt` must equal the supplied time.
Revalidate Base state before staging the selected level with accounting/progression fields. This
permits no new assignments or arbitrary replacement owned state. Base's upgrade reducer owns the
next-level configuration and payment policy; its private purchase adapter commits Materials and
Gold in the same transaction.

`RemoveShrineToDraft(draft, now, shrineInstanceId, change, metadata?, production?, progression?)`
is the narrow removal bridge. Its trusted synchronous reducer receives a fresh frozen accounting
view and must return exactly the original Shrine key set minus the selected instance, retaining
all workers and their forms. Every surviving Shrine retains its definition, level, and assignment
map, and `lastAccruedAt` must equal the supplied time. Validate the returned accounting and cloned
Base state before staging removal with the surviving accounting/progression fields. Preserve all
other canonical record fields; never replace surviving records with a reducer's ownership-only
Shrine map. Base's dismantling reducer owns route-specific worker and completed-output checks, while the
shared bridge owns adaptation and the selected removal boundary.

`ChangeWorkerFormToDraft(draft, now, workerId, targetFormId, change, metadata?, production?, progression?)`
is the narrow form-change bridge. Its trusted synchronous reducer receives the same fresh frozen
accounting view and may change only the selected worker's form to the specified target. Exact
worker/Shrine key sets, every other worker form, and all Shrine definitions, levels, and assignment
maps must survive; `lastAccruedAt` must equal the supplied time. After validating the result, stage
the selected canonical `typeId` with normal accounting/progression fields, preserving every other
owned-record field. Inventory's evolution reducer owns link validation and eligibility.

`RemoveWorkerToDraft(draft, now, workerId, change, metadata?, production?, progression?)` is the
narrow worker-removal bridge. Its trusted synchronous reducer receives the same fresh frozen
accounting view and must return exactly the original worker key set minus the selected instance.
All surviving worker forms and every Shrine key, definition, level, and assignment map must remain
unchanged, with `lastAccruedAt` equal to the supplied time. Stage only the selected canonical owned
deletion and normal accounting/progression fields after validating the result, retaining every
other field on surviving records. Inventory's sale reducer owns eligibility and price validation;
its command credits the returned Gold inside the same transaction. None of these bridges is a
generic snapshot/apply API or a replacement for feature validation.

The optional `MythlingEntry.pendingXp` type field accommodates the retained legacy boundary; it
does not add defaults to existing captures. `Projection.Build` omits pending XP from Mythling views
while preserving their other existing projected fields; private Shrine accounting and the root
clock remain excluded by the current allowlist. No schema version change is required.

Service operations and lifecycle hooks must call this helper inside a DataService transaction, with
server-owned time, and commit the result with the rest of their mutation.
The helper itself supplies neither authorization, request receipts, persistence, nor a durable-save
acknowledgement. Production's profile lifecycle hook calls it at session/checkpoint boundaries;
the adapter itself owns no timer and is not a public service API, remote, or menu action. Tests
compose it with `Transactions.Run` and serialized state to check atomicity/continuation without
claiming live save durability. Its on-demand,
assignment, collection, upgrade, dismantling, evolution, and sale callers are described below; sharing
the adapter does not expose it to clients.

### Automatic Shrine production lifecycle

`ProductionService` registers `ProfileProduction.Settle` with
`DataService.RegisterProfileSettlement("Production", callback)` during initialization. The callback
receives `(draft, serverTimestamp, boundary)` and returns a normal transaction outcome; `boundary`
is `Ready`, `Checkpoint`, or `Release`. It is a pure profile mutation, not a connected-player API,
and remains callable after Production's runtime tasks stop. DataService owns session access and
does not reach into Production's private modules.

Private `DataService/ProfileSettlements` accepts each unique owner's hook before registration is
sealed at DataService startup. For each boundary it executes the registered hooks in registration
order inside one `Transactions.Run`, sampling `workspace:GetServerTimeNow()` once inside that
transaction. A rejected, invalid, yielding, or erroring hook rolls back all staged gameplay changes;
an active-session check guards the final commit. Hooks must not publish, save, load profiles, yield,
or perform outside effects. The runner owns its server-generated revision-bound operation
`Data.ProfileReady`, `Data.ProfileCheckpoint`, or `Data.ProfileRelease`; this is not a client request.

The Production hook delegates to `Shared.ShrineAccounting.SettleToDraft`, preserving chronological
accounting, worker contributions, full-storage pauses, and earned/pending XP. Its session markers
live on the private `productionClock` beside, not instead of, `lastAccruedAt` and `nextBatchAt`:

- `Ready` settles from the saved accrual cursor before the profile is published or `OnLoaded` fires,
  then sets `lastOnlineCheckpointAt` to the server timestamp and clears `offlineSince`.
- `Checkpoint` requires a ready online profile, settles to the server timestamp, and only then
  advances `lastOnlineCheckpointAt`. It does not reset the batch schedule or request a save itself.
- `Release` requires a ready online profile, settles to the server timestamp, and records
  `offlineSince` while retaining the last online checkpoint. DataService finalizes while the profile
  is still active, before ending its session.

`Shared.ProductionClockUtil.ValidateLifecycle` validates these optional fields in both schema
preparation and the accounting adapter. Both absent is the supported pre-lifecycle schema-7 state;
Ready initializes the hints without a schema bump or erased work. A present checkpoint must be a
valid timestamp no later than `lastAccruedAt`; an offline marker requires that checkpoint and must
fall between it and `lastAccruedAt`. Invalid partial/out-of-order hints reject instead of being
repaired. Checkpoint/Release cannot initialize missing readiness or clear an offline marker.

Online and offline work use identical rates, eligibility, and configuration. After an unclean stop,
the last persisted online checkpoint is only an estimated boundary; actual recovery still starts
at the saved `lastAccruedAt`, never replaying earlier work. No offline cap, multiplier, early XP
award, or collection is added. Character reset is not a profile boundary.

Private `ProductionService/ProfileCheckpoints` is driven by an owned Heartbeat connection. Its
configurable `Production.onlineCheckpointIntervalSeconds` initially equals 30 seconds, independent
of the one-second accounting batch. It calls `DataService.Checkpoint` only for already-loaded
profiles, never `Load` or `SaveNow`. A delayed tick performs one current-time catch-up per loaded
profile rather than replaying missed checkpoint ticks. Stop disconnects the scheduler while leaving
the pure registered hook available for DataService's finalization.

Between regular checkpoints the scheduler checks loaded profiles every
`Production.deadlineCheckIntervalSeconds` (initially 0.25 seconds). It caches the earliest
`readyAt` across each profile's Shrines until the transaction revision changes. This runs
independently of the guide and open menus. A due deadline requests one current-time checkpoint
for that profile, including all its Shrines. Regular and due checkpoints on the same tick merge.
The settlement uses server time and publishes confirmed changes through the existing State path.
A failed checkpoint waits for the next revision or regular checkpoint before retrying.

The normal ProfileStore save lifecycle persists committed checkpoints; an in-memory checkpoint is
not a save receipt. `SaveNow` must successfully checkpoint before requesting its asynchronous save.
ProfileStore's `OnLastSave` fallback covers Manual, External, and Shutdown session endings before
active ownership is dropped. Normal release and fallback share per-profile finalization so the
same profile is not settled twice. DataService Stop rejects new admissions/public mutations, then
finalizes active profiles before cleaning their listeners, even if other feature services already
stopped. A failed release logs the failure, retains
the last valid ledger/cursor, and still ends the session; it must not invent an offline marker or
advance past unresolved work. A failed Ready settlement never exposes the profile as loaded.

No new GUI, remote, capture grant, prototype-ledger migration, or durable-save guarantee is included.
Controlled hook/scheduler and serialized
continuation tests check atomicity and arithmetic; real join/leave/shutdown ordering, session loss,
and durable persistence still require playtesting outside the default ephemeral Studio mock.

### On-demand Shrine settlement

`ProductionService.SettleShrines(player)` exposes server-only settlement through the typed
`ProductionApi` and `MainServer` service facade. The public method requires a running service and a
connected player. It accepts no elapsed time, timestamp, metadata, or submitted ledger, and never
loads a profile automatically. Normal transaction failures/revisions are returned to the caller;
success includes `values = { settledAt = timestamp }`.

Private `ShrineProduction.new(DataService, clock?)` supplies `Settle(player)`, which calls
`DataService.Update(player, "Production.SettleShrines", callback)`. Read the server clock exactly
once inside that callback, after entering the transaction, and pass it with the detached draft to
`ShrineAccounting.SettleToDraft`. The default clock is `workspace:GetServerTimeNow()`; deterministic
tests may inject it. Use the loaded player's canonical state and default launch metadata; no caller
overrides are accepted by the public service method.

An accepted call participates in the existing DataService transaction/save machinery; it is not a
durable-save acknowledgement. Repeated calls at the same timestamp accrue no duplicate output or
XP, although each successful server-authored `Update` records its own receipt and revision. This
command adds no explicit `SaveNow`, new save/checkpoint loop, join/leave/timer settlement, automatic
profile load, assignment/capture action, remote, or UI.
Controlled DataSource tests exercise the command boundary without claiming live persistence.

Assignment, evolution, upgrade, collection, and other production mutations must compose
settlement and their change inside one transaction draft. Do not call `SettleShrines` and then
change inputs in a separate transaction: this command is an on-demand settlement operation, not
the atomic mutation wrapper for another feature.

### Shrine management read view

`BaseService.GetShrine(player, { shrineInstanceId })` returns
`{ ok, code?, revision, view? }` for a genuine connected Player while running, using only an
already-loaded profile. Private `ShrineView` validates the loaded transaction revision, closed
one-field request, canonical accounting snapshot, currency, and Material capacity/reservations.
Its injected access guard runs after revision/request validation and before accounting projection.
Unavailable profiles return `DataUnavailable` with revision zero; invalid revisions return
`InvalidTransaction` with revision -1. Other failures retain the loaded revision and omit the view.
Unowned Shrine selections return `ShrineNotOwned`. No other owner, timestamp, or supplied ledger is
accepted; this revision is not the State packet sequence.

The detached public allowlist contains selected Shrine identity/definition/build slot, current and
maximum Shrine levels, element and Material ID, whole `stored` output and configured storage capacity.
`gold` and `ownedMaterialQuantity` are the confirmed balances for Gold and the matching Material
in Inventory, including at maximum level. They exclude output still in the Shrine.
`slots` lists only unlocked numeric slot IDs in order, with optional worker summaries containing
owned ID, form ID, XP level, confirmed XP, and derived Yield. `availableWorkers` is sorted by owned
ID and contains released, matching-element canonical workers not assigned anywhere. Choosing one
still requires an empty unlocked slot. An unavailable assigned form exposes only its opaque
`unavailableWorkerId` for exact removal. Keep its production in aggregate estimates and omit
its model. Retained prototypes are excluded without being deleted or converted.
No internal form stage, inactive Luck/Trait data, pending XP, raw work accumulator, clock cursor,
receipt, or arbitrary saved field is exposed.

`yieldPerHour` is the current nominal assigned total, and `isProducing` is false at full storage or
zero Yield. `ShrineAccrual.ReadProduction` derives `productionProgress` (zero through one) from
retained unfinished work using the same near-integer correction as accounting. It never turns that
progress into a stored Material. Optional `estimatedSecondsToNextMaterial` is a nominal duration
relative to the committed accounting cursor, rounded to its next eligible fixed batch, not a
wall-clock countdown or promised completion time. It is absent when full or when unfinished work
cannot advance without workers; already-earned whole work awaiting a batch still has an estimate
after unassignment. Future level gains or roster changes can change the estimate.

The scheduler, Manage Shrine view and guide use the same optional absolute `readyAt` timestamp.
It forecasts the first batch with new whole output from a detached copy of that Shrine and its
assigned workers. The calculation includes retained work, pending XP and Yield changes on level
gains. It does not advance the saved cursor, settle a job, award XP or start a transaction.
The UI counts down using server time. Only confirmed storage and Inventory room enable collection.

`inventoryRoom` counts the whole units of the selected Material that can fit, including compatible
partial stacks and excluding space reserved for crafting refunds. It remains visible when the Shrine
is empty. The collection picker's maximum, `collectable`, is the lesser of `stored` and `inventoryRoom`.
`canCollect` and `collectCode` distinguish `NothingToCollect` from `InventoryFull`, with emptiness
taking precedence. Positive partial collection remains available. `canDismantle`/`dismantleCode`
report `ShrineOccupied` before `MaterialsStored`; unfinished work alone does not prohibit removal.
These are committed-state previews: a due batch can create stored output before a real dismantle,
and due-job settlement can release space before a real collection. The mutation still revalidates
after its normal atomic preparation and settlement.

The optional `upgrade` supplies the existing command's current-level and price quotes, matching
Material/owned quantity, target level, worker slots and storage, `canUpgrade`, and a specific shortage
code. Maximum level returns no further offer and `upgradeCode = "MaxLevel"`. Private
`ShrineUpgradePurchase.ReadOffer` supplies canonical metadata to `ShrineUpgrades.ReadOffer`, sharing
the mutation's path and pre-debit checks without calling it or changing its stale-quote ordering.
Only ordinary Gold/Material shortages remain offer reasons; malformed state/configuration rejects
the whole view. Stored production and reservations cannot pay a purchase.

The [Shrine endpoint](#shrine-request-endpoints-and-world-access) supplies the individual Shrine
menu with this view after server-owned world access checks.

### Shrine menu

[ShrinePrompt](../src/StarterPlayer/StarterPlayerScripts/Controllers/ShrinePrompt.lua) binds
**Manage Shrine** to the local owner's permanent [slot attachments](#base-placement). The prompt
is available for a built Shrine with a configured template while no modal is open. The slot's
`ShrineDefinitionId` supplies the prompt and loading artwork. Only the `ShrineInstanceId` selects
the server view, which supplies the confirmed element, model and worker options. Character removal,
loss of the attachment or replacement of the selected Shrine closes the menu. The server checks
ownership and range on every fresh request.

The [Shrine screen](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/init.lua)
shares [ManagementPanel](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/ManagementPanel.lua)
with **Manage Base**. Its [map](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Map.lua)
layers the unlocked slot cards and collection basin over the selected Shrine model. The
[details column](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Shrine/Details.lua)
uses one local selection (`Shrine`, a numeric worker slot ID, or `Basin`) and the
[confirmed view](#shrine-management-read-view). Opening or tapping the map around the cards
selects the Shrine. A checkpoint refresh preserves the selected card and any still-valid dialog.

- **Assign Mythling** opens a grid of matching available workers. Confirm targets the selected
  owned ID and the original empty slot. **Unassign Mythling** targets the visible worker and
  slot together. Replacing a worker requires separate removal and assignment.
- **Collect Materials** uses Inventory's
  [quantity dialog](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Inventory/QuantityDialog.lua).
  Even **Max** submits an exact amount with the selected Material ID.
- **Upgrade Shrine** previews the next level using the confirmed offer. A changed level,
  capacity, Material or price dismisses the dialog. Confirm sends the current view's quote
  to [the upgrade command](#atomic-shrine-upgrade-command). No offer is shown at maximum level.

[ShrineMenu](../src/StarterPlayer/StarterPlayerScripts/Controllers/ShrineMenu.lua) owns one session
per opening. It reads `Base.GetShrine` on open, after each action and when `LocalData` publishes
a newer `transactionRevision`, including production checkpoints. It coalesces updates during a
read and retains the last confirmed view during background refreshes. The client never polls or
advances production locally. A write blocks another submission until a fresh view arrives.
Success requires a matching Shrine and worker/slot, Material/quantity or upgrade levels and costs in the reply. Rejected
or missing replies trigger a fresh read without repeating the action. Closing or switching
Shrines discards late replies. See the [playtest](../README.md#shrine-menu-playtest).

### Atomic Shrine-assignment commands

`BaseService.AssignShrineWorker(player, request)` and `RemoveShrineWorker(player, request)` expose
assignment through the typed Base API and `MainServer` service facade. Both require a
running service and connected player; they do not auto-load a profile. Assignment takes `requestId`,
`expectedRevision`, `shrineInstanceId`, numeric `slotId`, and `workerId`. Removal substitutes
`expectedWorkerId` for `workerId`. The request ID is `<expectedRevision>:<unique token>`; retry the
original request unchanged. The server derives a length-delimited signature from the selected
identities/slot, so reusing an ID for different intent rejects rather than replaying another action.

Private `BaseService/ShrineWorkers.new(DataService, clock?, checkAccess?)` implements `Assign` and
`Remove` using `DataService.Transact`. Each fresh callback checks access, reads server time once, and calls
`Shared.ShrineAccounting.ChangeAssignmentsToDraft` with the appropriate private `ShrineAssignments`
reducer. The default clock is `workspace:GetServerTimeNow()` and the metadata is the real launch
catalogue; deterministic tests may inject the clock. Callers supply no ledger, timestamp, metadata,
or progression defaults. Canonical forms still assigned to prototype stands reject at the adapter
boundary. The reducer settles the preceding interval before changing slots, all inside the same
detached draft transaction. It never composes two separate service transactions.

Success returns `values = { shrineInstanceId, slotId, workerId, settledAt }`; removal reports the
removed worker. DataService owns revision-bound receipts, rollback, active-session checks, and
normal state publication/persistence. Rejected or duplicate commands do not independently advance
accounting; receipt replay does not resample time or rerun the reducer. Unassignment preserves the
owned instance, pending XP, all earned Shrine work, and the common batch schedule.

The retired `Inventory.DeleteMythling` endpoint now rejects all requests without reading ownership,
unassigning, or deleting anything; retained prototype and canonical entries remain untouched. The
private legacy removal helper also retains its canonical/pending-work protections. The
[admitted endpoints](#shrine-request-endpoints-and-world-access) preserve the transaction boundary.
Controlled transaction tests establish in-session atomicity, not durable saves; actual
connected/disconnected-player dispatch and persistence still require a playtest.

### Atomic Shrine-collection command

`ProductionService.CollectShrine(player, request)` exposes collection through the typed
`ProductionApi` and `MainServer` service facade. It requires a running service, connected player,
and already-loaded profile. The menu sends `requestId`, `expectedRevision`, `shrineInstanceId`,
`expectedMaterialId`, and a positive whole `quantity`. The server rejects malformed quantities
and unknown fields with `InvalidRequest` before starting a transaction. Retry the original
`<expectedRevision>:<unique token>` request unchanged. The server binds the selected Shrine,
expected Material, and exact quantity to the `Production.CollectShrine` receipt. Older requests
that omit `quantity` retain their original signature and collect all that fits. Clients cannot
supply a ledger, clock, metadata, capacity, or reservations.

Private `ProductionService/ShrineCollector.new(DataService, clock?, checkAccess?)` implements `Collect`
using `DataService.GetLoadedData` and `Transact`. Inside the fresh callback, check access, read the
clock once, then call
`Shared.ShrineAccounting.ChangeStorageToDraft` with the private `ShrineCollection.Collect` reducer.
The default clock is `workspace:GetServerTimeNow()` and metadata resolves to the real launch
catalogue; tests may inject the clock. Build the reducer's Material view from that same draft's
Materials, Inventory upgrades, and crafting reservations. After the accounting bridge succeeds,
install the reducer's returned Material map in the same callback. Never use separate
`SettleShrines` and Material-grant transactions: the cursor, stored debit, earned work/XP, and grant
must commit or roll back together.

Success returns `values = { shrineInstanceId, materialId, collected, remaining, settledAt }`.
After settlement, transfer the exact quantity and retain the rest in storage. Preserve unfinished
production, assignments, identities, inactive metadata, jobs, and reservations. No whole output
returns `NothingToCollect` even when Inventory is full. A selection exceeding positive stored
output returns `QuantityChanged`. Insufficient room for the selected amount returns `InventoryFull`.
The client refreshes the picker before another confirmation. All domain rejections discard staged
gameplay changes, including accounting; DataService may still record a failure receipt and revision.
DataService owns active-session checks, rollback, revision-bound receipts, normal state publication,
and persistence. A matching retry replays the original result without resampling time, rerunning
accrual, or granting Materials again.

The [admitted endpoint](#shrine-request-endpoints-and-world-access) uses the loaded profile and
normal save lifecycle. Controlled transaction tests cover atomicity and serialized continuation.
Verify connected-player dispatch and durable persistence in a playtest.

### Atomic Shrine-upgrade command

`BaseService.UpgradeShrine(player, request)` exposes upgrades through the typed `BaseApi`
and `MainServer` service facade. It requires a running service, connected player, and already-loaded
profile. The strict `Types.UpgradeShrineRequest` contains only `requestId`, `expectedRevision`,
`shrineInstanceId`, `expectedLevel`, `expectedMaterialId`, `expectedGoldCost`, and
`expectedMaterialQuantity`. The request ID is `<expectedRevision>:<unique token>`; retry the original
request unchanged. The server fixes the operation as `Base.UpgradeShrine` and derives a
length-delimited signature binding the selected Shrine, current level, and every expected quote
field. The quote is a stale-selection check, not purchase authority. Callers cannot supply a target
level, ledger, timestamp, metadata, capacity, or reservations.

Private `BaseService/ShrineUpgradePurchase.new(DataService, clock?, checkAccess?)` implements `Upgrade`
using `DataService.GetLoadedData` and `Transact`. Check access and read the clock exactly once inside
the fresh callback, then call
`Shared.ShrineAccounting.ChangeShrineLevelToDraft` with the selected instance and private
`ShrineUpgrades.Upgrade` reducer. The default clock is `workspace:GetServerTimeNow()`; tests may
inject it. The accounting view uses canonical launch form/Shrine metadata; the purchase adapter
adds each Shrine definition's configured `maxLevel` for the reducer's complete path validation.
Build its resources from the same draft's Materials, Inventory upgrades, crafting reservations, and
Gold. After the bridge succeeds, install the returned Material map and Gold in the same callback,
preserving other currency fields. Do not call standalone settlement or separate payment mutations.

The reducer settles the entire profile at the old level/capacity before committing the selected
next level. Gold, matching owned Inventory Materials, accounting, level, and the revision-bound
receipt commit or roll back together. Uncollected Shrine output and crafting refunds cannot pay the
price, and jobs/reservations remain unchanged. Preserve identities, assignments, other Shrine levels,
stored output, unfinished work, earned/pending XP, and the common schedule. The new slot starts empty;
larger storage affects future work without backfilling time previously paused at full storage.

Success returns `values = { shrineInstanceId, previousLevel, level, materialId, goldSpent,
materialsSpent, settledAt }`. Stale quotes/levels, unaffordable costs, malformed state, and terminal
levels reject without committing staged gameplay changes; DataService may still record the failure
receipt and revision. DataService owns active-session checks, rollback, normal state publication,
and persistence. A matching retry replays the original result without resampling time, rerunning
accrual, or charging again.

Its [admitted endpoint](#shrine-request-endpoints-and-world-access) adds no menu, model, acquisition path,
schema migration, automatic lifecycle settlement, profile auto-load, or explicit `SaveNow` call.
Existing prototype paths remain unchanged. Controlled
transaction tests cover purchase and receipt safety, retained state, and rollback, not durable saves.
Actual connected/disconnected-player dispatch and persistence still require a playtest.

### Atomic Mythling-evolution command

`InventoryService.EvolveMythling(player, request)` supplies canonical evolution through the typed
`InventoryApi` and `MainServer` service facade. It requires a running service, connected player, and
already-loaded profile. The strict `Types.EvolveMythlingRequest` contains only `requestId`,
`expectedRevision`, `workerId`, `expectedFormId`, and `expectedTargetFormId`. The request ID is
`<expectedRevision>:<unique token>`; retry the original request unchanged. The server fixes the
operation as `Inventory.EvolveMythling` and derives a length-delimited signature binding the owned
identity, expected current form, and expected target. These expected IDs detect stale selections;
callers cannot supply eligibility, progression, metadata, accounting, or time.

Private `InventoryService/MythlingEvolutionCommand.new(DataService, clock?, isAvailable?)` implements `Evolve`
using `DataService.GetLoadedData` and `Transact`. Read the clock exactly once inside the transaction
callback, then call `Shared.ShrineAccounting.ChangeWorkerFormToDraft` with the selected worker and
target and the private `MythlingEvolution.Evolve` reducer. The default clock is
`workspace:GetServerTimeNow()`; tests may inject it. Extend the shared accounting metadata with the
canonical `MythlingForms` evolution links, keeping each configured target and required level.
Before applying the reducer, reject an unavailable current form with `MythlingUnavailable`
or an unreleased immediate target with `EvolutionUnavailable`. A replay returns the original
receipt. Do not call standalone settlement or mutate the form in a second transaction.

The reducer validates the chain and expected forms, then settles the whole profile under the old
form before checking the resulting level against the configured requirement. Due XP may make the
action eligible; partial-batch XP stays pending. Evolution is free, manual, and valid while assigned
or while storage is full. Each success follows exactly one link and preserves owned identity,
level, XP, pending credit, assignments, stored output, unfinished work, inactive legacy values, and
the common schedule. Consecutive eligible links need separate requests but no retraining. The
bridge merges only the selected `typeId` plus normal accounting/progression, never replacing owned
records or saving copied static metadata.

Success returns `values = { workerId, previousFormId, formId, level, xp, settledAt }`; pending XP
remains private. Form change, accounting, progression, and the revision-bound receipt commit or
roll back together. Stale forms/targets, insufficient level, terminal forms, and malformed state
reject without committing staged gameplay changes; DataService may still record the failure
receipt and revision. DataService owns active-session checks, rollback, normal state publication,
and persistence. A matching retry replays the original result without resampling time, repeating
settlement, or following another link.

The admitted [Inventory endpoint](#inventory-request-endpoints) delegates to this command without
adding a menu, capture grant, schema migration, automatic production lifecycle, profile auto-load,
or explicit `SaveNow` call. Controlled transaction
tests establish in-session and serialized-state behavior, not durable saves. Actual connected/
disconnected-player dispatch and persistence still require a playtest.

### Atomic Mythling-sale command

`InventoryService.SellMythling(player, request)` supplies canonical sales through the typed
`InventoryApi` and `MainServer` service facade. It requires a running service, connected player, and
already-loaded profile. The strict `Types.SellMythlingRequest` contains only `requestId`,
`expectedRevision`, `workerId`, `expectedFormId`, and `expectedGoldValue`. The request ID is
`<expectedRevision>:<unique token>`; retry the original request unchanged. The server fixes the
operation as `Inventory.SellMythling` and derives a length-delimited signature binding the owned
identity, expected current form, and quoted Gold value. The quote detects stale selections, not
payment authority; callers cannot supply owned records, progression, metadata, accounting, or time.

Private `InventoryService/MythlingSaleCommand.new(DataService, clock?)` implements `Sell` using
`DataService.GetLoadedData` and `Transact`. Read the clock exactly once inside the callback, then
call `Shared.ShrineAccounting.RemoveWorkerToDraft` with the selected worker and the private
`MythlingSales.Sell` reducer. The default clock is `workspace:GetServerTimeNow()`; tests may inject
it. Extend shared accounting metadata with canonical `MythlingForms` sale definitions and take Gold
from the same draft. After the bridge succeeds, install the returned Gold inside that callback,
preserving unrelated currency fields. Never delete, settle, and pay in separate transactions.

Require explicit unassignment before selling, even if the assigned Shrine is full. Final-copy sales
are allowed. The current form's configured value supplies the payout without a level, XP, rarity,
acquisition, or inactive legacy modifier. Settle the whole ledger on its normal schedule, remove
exactly the selected owned record, and credit its configured Gold together. Retain all Shrine output
and unfinished work, every other worker's earned/pending XP, the common schedule, Materials,
crafting jobs/reservations, and unrelated profile state. Pending XP remaining on the sold instance
retires with it rather than being awarded early or transferred. No copied price, metadata, or new
progression defaults are saved.

Success returns `values = { workerId, formId, goldGranted, settledAt }`. Deletion, accounting, Gold,
and the revision-bound receipt commit or roll back together. Stale forms/prices, assigned workers,
invalid state, or unsafe currency arithmetic reject without committing staged gameplay changes;
DataService may still record the failure receipt and revision. DataService owns active-session
checks, rollback, normal state publication, and persistence. A matching retry replays the original
result without resampling time, repeating settlement, or paying again.

The admitted [Inventory endpoint](#inventory-request-endpoints) delegates to this command without
adding a menu, capture grant, schema migration, automatic production lifecycle, profile auto-load,
or explicit `SaveNow` call. Legacy `DeleteMythling` rejects every request without side effects;
deletion is not a sale API. Controlled
transaction tests do not establish live durable saves. Actual connected/disconnected-player
dispatch and persistence still require a playtest.

### Atomic Shrine-dismantling command

`BaseService.DismantleShrine(player, request)` exposes removal through the typed
`BaseApi` and `MainServer` service facade. It requires a running service, connected player, and
already-loaded profile. The strict request contains `requestId`, `expectedRevision`,
`shrineInstanceId`, `expectedLevel` and optional `expectedBuildSlotId`. Retry the original
`<expectedRevision>:<unique token>` request unchanged. The `Base.DismantleShrine` receipt binds
instance, level and, when present, slot. Omitting the slot preserves existing signatures.

- **Manage Base** sends the selected slot. Require the Base Altar access guard and match the
  server-owned instance, level and slot. A stale slot returns `BuildSlotChanged`.
- Individual Shrine requests omit the slot. Require access at the saved Shrine and reject assigned
  workers with `ShrineOccupied`. Neither path falls back to the other prompt.

Private `BaseService/ShrineRemoval.new(DataService, clock?, checkShrineAccess?, checkBaseAccess?)`
implements `Dismantle` using
`DataService.GetLoadedData` and `Transact`. Check access and read the clock exactly once inside the
fresh transaction callback, then call `Shared.ShrineAccounting.RemoveShrineToDraft` with the selected instance and
private `ShrineDismantling.Dismantle` reducer. The default clock is `workspace:GetServerTimeNow()`;
tests may inject it. Pass the same draft's Base ownership to the reducer and resolve accounting
against canonical launch metadata. The bridge merges surviving canonical accounting records and
removes only the selected record; it must not install the reducer's ownership-only Shrine map over
records containing saved work and assignments. Do not use a separate settlement transaction.

Settle the entire profile with the existing assignments. If the selected Shrine contains any
whole output, including a newly due batch, reject with `MaterialsStored` and require collection.
A successful altar removal releases the assignments with the removed record. The Mythlings
already belong to Inventory and consume no additional slots. Discard only the removed Shrine's
unfinished `progress` and `newWork` without changing the batch schedule. Keep every
owned worker, earned/pending XP, surviving Shrine's accounting and assignment, purchased build
slots, permanent Station, legacy stand records, and unrelated profile state. The operation grants no
Gold, Materials, refund, or stored-building record and touches no crafting reservations. The
existing construction allocator can reuse the free slot with a new unique Shrine identity.

Success returns `values = { shrineInstanceId, shrineId, buildSlotId, level, settledAt }`. Removal,
surviving accounting, progression, and the revision-bound receipt commit or roll back together.
Stale identity/level, occupied/storage gates, or invalid state reject without committing staged
gameplay changes; DataService may still record the failure receipt and revision. DataService owns
active-session checks, rollback, normal state publication, and persistence. A matching retry replays
the original result without resampling time or touching a replacement occupying the old slot.

After a fresh successful removal, BaseService refreshes [runtime placement](#base-placement).
Controlled transaction tests cover removal gates, receipt safety, retained
state, and rollback, not durable saves. Actual connected/disconnected-player dispatch and persistence
still require a playtest.

### Shrine operations over detached accounting

`ServerScriptService.Services.BaseService.ShrineAssignments.Assign` and `.Remove` compose that same
reducer with validated slot changes.
Their input is one server-selected profile's accounting view, not a client-submitted ownership map.
`workerIdsBySlot` uses canonical string keys (`"1"`, `"2"`, `"3"` for the launch levels), preserving
empty gaps and JSON round trips. It is the sole assignment map; worker records carry no mirrored
assignment authority. Accrual sums workers in numeric slot order and rejects duplicate ownership
links, locked/noncanonical slots, or element mismatches. The earlier detached dense `workerIds`
test-ledger shape was never saved or used by the live game; replacing it requires no save migration.

Assignment takes `workerId`, `shrineInstanceId`, and numeric `slotId`; it rejects any already-assigned
worker or occupied target. Removal takes `shrineInstanceId`, `slotId`, and `expectedWorkerId` and
rejects stale occupants. Both validate before accrual, then settle the preceding interval and change
only the selected slot in a detached result. Reject backdated changes; two accepted commands at the
same time do not earn additional work. Unassigning leaves the Mythling owned, retains its pending XP,
and preserves all Shrine output/progress and other slot identities. The caller must commit the whole
returned ledger, never only the slot change. The pure operations provide neither authentication nor
request receipts: the [assignment commands](#atomic-shrine-assignment-commands) now supply the
authenticated loaded profile, serialized DataService transaction, revision/receipt checks, and
server-authored time through the shared draft adapter. The adapter rejects canonical forms
that retain a legacy stand link. The isolated Shrine view cannot detect this conflict.

`ServerScriptService.Services.ProductionService.ShrineCollection.Collect` composes the same reducer
with whole-Material collection. Its accounting and Inventory views must come from the same
authenticated loaded profile. The request selects `shrineInstanceId`, `expectedMaterialId` and an
optional `quantity`. Reject an unowned Shrine, changed output ID, backdated time, malformed Material
quantities/reservations, or invalid purchased Material-capacity state without changing either input.
Settle all prior work before calculating the selected Shrine's transfer, preserving unfinished work,
pending XP, and the existing batch schedule. A previously full Shrine resumes work after collection
time, never retroactively during its full-storage pause.

The server-only shared `ServerScriptService/Shared/InventoryCapacity` owns per-type stack rounding,
derived category limits, and active crafting reservations. `ValidateMaterialState` adds strict
validation for new collection callers; the existing capacity methods and live prototype callers
retain their previous behavior. Refund reservations reduce available space but are never consumed
or released by collection, and unknown retained Material IDs still occupy capacity.
`NothingToCollect` takes precedence over `InventoryFull` when settlement leaves no whole output.
Otherwise transfer the exact selection or, when omitted, all that fits. Retain any excess in Shrine
storage. Collection itself awards no XP.

A successful result returns the detached accounting ledger, replacement Material map, actual
collected quantity, and remaining storage. The [collection command](#atomic-shrine-collection-command)
now commits both views together, preserving the profile's other fields and jobs; committing only
the grant or debit is invalid. Rejections return no staged result and leave both inputs unchanged.
The pure operation itself has no authentication, revision/receipt persistence, remote, or live save
integration; its command supplies those transaction guarantees using the fixed launch Material
references. Synthetic-content tests verify reducer behavior, while command tests exercise canonical
state and transaction composition.

`ServerScriptService.Services.BaseService.ShrineUpgrades.Upgrade` performs detached payment and
sequential level changes over the same accounting engine. `Configurations/Shrines` shares one level
table across all six definitions: levels 1/2/3 own 1/2/3 worker slots and 300/1,200/3,600 storage.
`upgradeCost` belongs to the target level: level 2 costs 1,000 Gold plus 400 matching Materials;
level 3 costs 21,000 Gold plus 1,000 matching Materials.
Level 1 has no upgrade cost and retains its separate construction price. These static values are
not copied into saved Shrine records. The [upgrade command](#atomic-shrine-upgrade-command) resolves
the canonical launch Material IDs and forms; isolated reducer tests continue to use synthetic content.

The operation takes accounting and resource views from one authenticated profile, server time, and
the expected current level, Material ID, Gold cost, and Material quantity. It validates the selected
definition's explicit maximum, contiguous level path, one added slot per level, increasing storage,
and positive whole costs. Re-resolve the next level rather than accepting a requested target level.
Reject stale selections/quotes, malformed state, unaffordable costs, and terminal-level requests
without committing even the staged accounting. Reuse strict Inventory/reservation validation, but
spend only owned Inventory quantities; outstanding refunds and uncollected Shrine output are not
payment. Spending neither resolves a Crafting Job nor changes its reservations.

After validating the payment, settle prior production/XP under the old level, debit Gold and matching
Materials, and increase only the selected Shrine's level in a detached result. Remove the Material
entry when its owned quantity reaches zero. Retain assignments, other Shrines, unfinished production,
pending credit, and the batch schedule; new slots start empty. Increased storage changes future
eligibility without recovering full-storage time or multiplying worker Yield/XP. The
[upgrade command](#atomic-shrine-upgrade-command) now commits the returned ledger, Material map, and
Gold together with its revision-bound receipt, merging only those fields into the profile. The pure
reducer itself supplies no authentication, network request, durable save, or schema migration; its
command supplies the authenticated transaction boundary without adding player-facing integration.

`ServerScriptService.Services.BaseService.ShrineDismantling.Dismantle` pairs the accounting view
with the same loaded profile's Base ownership. Validate Base capacity/Station records and accounting
first, then require a one-to-one match of all built/accounting Shrine instance IDs, definition IDs,
and levels. A missing ledger must not be interpreted as an empty Shrine. This consistency check
does not authenticate either view; the [dismantling command](#atomic-shrine-dismantling-command)
selects both from the requesting player's loaded canonical draft with complete accounting for every
constructed Shrine. These are views of the same owned records, not separate persisted identity/level
authorities. Check the unique instance ID and expected level. A Base request also binds the
exact saved slot. Reusing a slot cannot redirect a stale request to its replacement.

Only individual Shrine requests require empty worker slots. Settle the entire
profile before checking the selected Shrine's completed storage. If settlement produces any whole
Material, reject and require collection. Before the next batch boundary, unresolved work remains
unfinished and can be discarded; dismantling neither completes a batch early nor shifts the schedule.
Remove only the chosen Shrine's accounting and built record, discarding its progress/new work while
retaining every worker and its earned or pending XP. Due credit continues on the retained profile
schedule even when no source Shrine remains. Rejections return no staged state, including when a
detached settlement completed output or failed arithmetic validation.

The result supplies the complete replacement accounting ledger and built-Shrine map, not a whole Base
or PlayerDoc. The [dismantling command](#atomic-shrine-dismantling-command) now commits removal with
revision/receipt protection through the shared removal bridge. Merge surviving accounting into the
canonical records rather than overwriting them with the reducer's ownership-only map; preserve
purchased build slots, other Shrine slot identities, Station identity, legacy stand records, and all
unrelated profile state. No refund or stored-building record is created. Construction can reuse
the released slot with a new unique ID. Remove the runtime model only after success. The isolated reducer
itself adds no authentication, live endpoint, model deletion, persistence migration, or UI.

`ServerScriptService.Services.InventoryService.MythlingEvolution.Evolve` performs a manual, free
form change over the same detached accounting view. Its form definitions extend the accounting
metadata with optional `evolution = { targetFormId, requiredLevel }`. The link owns its required
level; there is no runtime rarity/stage formula or fallback threshold. Absence means terminal. The
separate [launch form catalogue](#launch-mythling-form-catalogue) supplies each form's link.
This isolated reducer's tests inject synthetic definitions. The
[evolution command](#atomic-mythling-evolution-command) supplies those real links and canonical
owned-record adaptation. Legacy prototype-roster replacement remains separate work.

The request selects `workerId`, `expectedFormId`, and `expectedTargetFormId`. Validate ownership,
state, server-authored time, and both expected IDs, rejecting backdated or stale changes. Validate
the selected form's entire reachable chain for existing definitions, finite non-negative base Yield,
same element, whole required levels within the configured cap, and no self-links or cycles. This
generic safety check does not replace the full launch-catalogue validation below (six complete
chains, rarity/stage assignments, unique predecessors, and increasing base Yield).

Settle the whole accounting view with the **old** form before testing the settled level against the
link requirement. Due XP may satisfy eligibility; unresolved partial-batch XP is not granted early.
On success change only the selected worker's `formId`, then validate the result including the target
form's level-adjusted Yield. Retain owned identity, level, XP, pending credit, Shrine assignments,
stored output, unfinished work, and the batch schedule. Existing inactive legacy worker fields are
preserved, never required or rerolled. Same-element evolution remains valid while assigned; full
storage does not block an already-eligible request. Each action follows one link, so a sufficiently
leveled worker can take consecutive same-timestamp actions without retraining or extra settlement.

Rejections return no staged state and leave inputs unchanged, including after detached settlement or
target arithmetic failure. The evolution command commits the whole successful ledger through an
authenticated profile transaction with revision/receipt protection, merging changed accounting
fields and the selected form into owned records without replacing acquisition or legacy data.
Repeating a stale form request cannot evolve again, but the pure reducer itself supplies no durable
receipt, authentication, live endpoint, schema migration, or UI.

### Atomic Base-expansion command

`BaseService.ExpandBase(player, request)` is the command for the requesting connected
player's already-loaded profile while BaseService is running. Private
`BaseExpansionPurchase.new(dataSource, checkAccess?, checkSlot?).Expand(player, request)` owns
payment and the sequential purchase through one revision-bound `DataService.Transact`.
Production supplies the [altar and slot checks](#base-request-endpoints-and-world-access).

The closed request carries `requestId`, `expectedRevision`, `expectedUpgradeCount` and
`expectedGoldCost`. Resolve the next price from `Configurations.Bases.buildSlotUpgradeCosts`.
New Bases start with slot 1 unlocked. Unlocking slot 2 costs **10,000 Gold** and gives the
player an empty build site. Building a Shrine there is a separate action. Slots 3–6 retain
configured prices of 10,000, 50,000, 150,000 and 500,000 Gold respectively.
A legacy request with `expectedMaterialQuantity` may only replay a recorded receipt.

`BaseState.GetSlotLimits` derives the unlocked count from the initial slot and sequential
grants. It selects the smallest capacity in `Bases.shrineSlotsByStage` that fits those
unlocks, preserving larger [migrated layouts](#schema-8-shrine-slot-unlocks).

| Unlocked count | Visible island IDs | Expansion offer |
| --- | --- | --- |
| 1 or 2 | 1–2 | Slot 2 when only slot 1 is unlocked |
| 3 or 4 | 1–4 | Slot 4 when three slots are unlocked |
| 5 or 6 | 1–6 | Slot 6 when five slots are unlocked |

An unlock cannot advance the Base to the next stage. A full Stage 1 Base has no offer for slot 3.

Validate the schema, Base, Station, slot assignments, next world binding, current Gold balance
and Inventory integrity in the same draft. Reject a stale count with `UpgradeCountChanged`,
changed price with `PriceChanged`, insufficient funds with `InsufficientGold` and a Base
at its current stage limit with `MaxBaseSlots`. No Materials or particular Shrine layout are required.

Debit only Gold, advance `base.buildSlotUpgrades` by one and commit the receipt together.
Derive capacity from configuration and the purchase count. The new slot is empty. Preserve
existing slots, the permanent Station, workers, production clock, accounting, XP, Materials
and crafting reservations.

Use transaction operation `Base.Expand` and bind the receipt signature to every quoted field.
Success returns `previousUpgradeCount`, `upgradeCount`, `unlockedShrineSlots`, `maxShrineSlots`,
and `goldSpent`. The normal State projection carries derived Base status.
A fresh success also refreshes capacity attributes on the player's runtime Base.
Replayed results do not perform that refresh or a second profile read. The private purchase arithmetic
remains headless; fresh public purchases require the caller's live Base and authored interaction anchor.

Retrying the original request returns its recorded result; reusing the ID with different quotes
conflicts, and stale/evicted requests cannot purchase again. Purchased slots remain owned through
dismantling, reset, reconnect, and later price changes
without retroactive payment. Runtime transaction success and serialized tests do not establish
durable-save acknowledgement.

### Base management read view

`BaseService.GetBase(player)` returns `{ ok, code?, revision, view? }` for a genuine
connected Player while the service is running. It reads only that caller's already-loaded profile;
unavailable callers/profiles return `DataUnavailable` with revision zero. Private `BaseView` validates
the transaction revision, current schema, Base/Station/slot ownership shape, Gold, owned Material
quantities, purchased Material capacity, and active refund reservations before returning any view.
An invalid revision returns `InvalidTransaction` with revision -1; other failures retain the
loaded transaction revision and omit the whole view. This revision is not the State packet sequence.
Production injects the same Base world-access guard used for fresh purchases; the read invokes it
after loaded-profile/revision validation and before projecting any offers.

The detached, allowlisted view contains:

- `status`: existing derived `BaseStatus`, including used/unlocked/maximum Shrine slots and the
  permanent Station identity, which never occupies a build slot;
- `buildSlotUpgradeCount` and `shrines` sorted by slot then ID. Each Shrine has `id`, `shrineId`,
  `buildSlotId`, `level`, `stored`, `workerCount` and `yieldPerHour`. Use one committed
  `ShrineAccounting.ReadSnapshot` and derive nominal Yield with `ShrineAccrual.ReadProduction`.
- `buildOffers` for available Shrines sorted by definition ID. Each offer has `shrineId`, `materialId`,
  `materialQuantity`, `ownedQuantity`, `canBuild` and optional `buildCode` (`BaseFull` or
  `InsufficientMaterials`).
- The next `expansion` contains `expectedUpgradeCount`, `goldCost`, `ownedGold`,
  `nextUnlockedSlots`, `canPurchase` and optional `purchaseCode`. Maximum capacity omits the
  offer and sets `expansionCode = "MaxBaseSlots"`.

`ShrineConstruction.ReadOffer` and fresh build transactions share `BaseService.ShrineReadiness`.
Require `launchEnabled = true` on the Shrine definition, a valid upgrade path, worker positions
for every level and a unique, cloneable, anchored model in both the world and preview folders.
Omit unavailable offers and reject a new build with `ShrineUnavailable` before spending or
allocating an ID. Keep saved Shrines, their occupied slots, assignments and earnings independent
of release status. All six Material definitions remain active.

`ShrineConstruction.ReadOffer` also checks free slots and owned Inventory Materials.
`BaseExpansionPurchase.ReadOffer` checks progression and Gold. Each purchase rechecks the
specific slot and [world binding](#base-placement). Malformed data fails the whole view.

Reads never call a purchase, allocate a Shrine identity, settle production/crafting, modify a
reservation, sample time, load a profile, or save. Eligibility describes committed state, not a
simulation of mutation preparation: a due job may still reserve space in the view until its normal
settlement releases it. Every real action revalidates its quote and state after transactional
preparation. Private receipts, progress/XP ledgers, prototype stands, other inventory, and arbitrary
saved extras are omitted; returned rows never alias saved/configuration tables. The admitted
transport and world boundary follow below.

The owner's [Base menu session](../src/StarterPlayer/StarterPlayerScripts/Controllers/BaseMenu.lua)
reads this view on open. At confirmation it uses the newer of the view revision and the last
server-projected `transactionRevision`, since a production checkpoint can advance the profile
while the player chooses a slot. Retain the original Material or Gold quote, or the exact
Shrine instance, level and slot selected for dismantling. Consume the view on submission and
refresh after a reply or uncertain result without automatically retrying. Closing the panel
invalidates pending responses.

The [island map](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Locations.lua)
shows one, two or three rows of two islands according to `status.maxShrineSlots`. Omit
later rows from display and controller navigation. Select an unlocked empty slot to open
the element picker with **Build Shrine**.
[Offers](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Base/Offers.lua) retains all six
quotes and enables only integrated templates. Insufficient Materials disable confirmation.
Only the next locked slot has a Gold unlock offer. Occupied slots offer **Dismantle Shrine**
at the altar. See [UI Guidelines](UI_GUIDELINES.md) for the selection and confirmation states.

### Base request endpoints and world access

`Network.Base.GetBase`, `BuildShrine`, and `ExpandBase` are Rojo-declared RemoteFunctions returning
the existing `BaseViewResult` and `TransactionResult` shapes. Get takes no payload; the two purchases
forward their closed envelopes unchanged to the public Base service. Private `BaseRequests` admits
the genuine connected Player and running service before its shared token bucket, profile, or world
work. `Configurations.BaseRequests` initially allows twelve tokens and refills four per second.
Unavailable and limited calls return `DataUnavailable` or `RateLimited` with revision zero.
The five Base-owned Shrine routes below share the same bucket as these three Base routes.
Departures clear the player's bucket. Stop clears all eight Base handlers and limiter state.
Retained callbacks reject after Stop.

Production injects the Base Altar guard into BaseView, ShrineConstruction, BaseExpansionPurchase
and ShrineRemoval. The altar dismantle path always requires this guard. `BaseAccess`
validates saved Base state, resolves the caller's unique server-owned slot, and requires its Base
model to remain directly under the runtime Bases folder in Workspace. `Configurations.Bases`
owns `interactionAnchorPath` (`Collision/CentralAltar/BasePromptAttachment` beneath BaseLevel1)
and `interactionDistanceStuds`, initially four. Every path segment must be unique. The final Attachment
must be parented to a BasePart. Missing, detached, wrong-class, or ambiguous bindings return
`BaseUnavailable`; malformed saved ownership returns `InvalidBaseState`.

The current character must remain in Workspace with a living Humanoid and unique HumanoidRootPart.
Its finite three-dimensional root-to-anchor distance must be within the inclusive configured radius.
Missing/dead characters return `CharacterUnavailable`; outside or nonfinite positions return
`OutOfRange`. Private same-feature `WorldAccessUtil` supplies this rule and unique ownership/path
resolution to BaseAccess, CraftingAccess, and ShrineAccess. There is no client Instance, position, OwnerId
attribute, model-pivot fallback, or menu-open claim. These checks do not implement movement locking;
that remains the separate GUI's responsibility.

Read checks occur before projection. Fresh purchase checks occur only inside the transaction
callback, after receipt/revision admission and shared draft preparation, before costs, slots, or IDs
are changed. A fresh access denial rolls back preparation with the purchase. Exact recorded success
and rejection receipts replay without checking current character/anchor state, including after reset,
relocation, or Base removal. Public success replays also skip capacity-attribute refresh and its
profile reread. Automatic work never depends on proximity.

### Base placement

Each island model in `Workspace.World.BaseIslands` (`BaseIsland0` through `BaseIsland7`)
includes the octagonal main platform, the rear Shrine Bridge with its first pair of
octagonal Shrine islands and a movable `BridgeEnd`. On assignment, `BaseRuntime`
clones `ServerStorage.ServerAssets.Bases.BaseLevel1`
for the player. This template contains the temple, terraces, furnishings and interaction points.
Placement uses the center of the main platform's `Collision.Grass`, adds `PlacementBottomOffset`
to the top surface and faces the front entrance toward the Arena. Preserve these Studio bindings
when syncing.

The Sunwing temple placeholder is shared across stages. Before placing the runtime Base
in Workspace, the server removes every `ShrineSlots` marker beyond the current stage cap.
For four islands it clones `ServerStorage.ServerAssets.Bases.ShrineExtensions.Pair2`
into the assigned Base. For six it also clones `Pair3`. Each extension shares the Base pivot.
Move `BridgeEnd` to the last extension's `Landing` pivot so the end rail and two island
guards close the final row. On removal, restore the original `BridgeEnd` pivot and destroy
the runtime Base with its extensions. Keep all six slot IDs stable across template changes.

The eight open Arena bridges in `World.Bridges` use the original decks and parapets.
Each `Bridge0` through `Bridge7` has matching rails in `World.InvisibleWalls.Bridges`.
The main island centers sit 430 studs from the Arena center so the front edges overlap
the bridge decks by about two studs. Island boundaries and Shrine Bridge guards travel
with the islands. `ServerStorage.Authoring.PreSunwingBases` retains the original assets.
`ServerStorage.Authoring.SunwingArenaTunnels` holds the retired tunnels and the island
pivots for that layout.

- Keep `Spawn` on the front-left compass facing the raised rear-left Base Altar. Attach
  `BasePromptAttachment` to `Collision.CentralAltar` within reach of the standing area in
  front of the altar. The owner's client creates **Manage Base** here.
- Keep `NameSign/SurfaceGui/Name` for the player's display name and the permanent
  `PB_CraftingStation_Root` in the front-left courtyard.
- Keep six anchored parts named `Slot1` through `Slot6` in the template's `ShrineSlots` Folder.
  Place each at the surface of its own octagonal island along the rear Shrine Bridge in
  [slot order](GDD.md#shrine-rules). Point local −Z down the island's stairs toward the
  bridge. Place a direct `ShrinePromptAttachment` on each marker within reach of the landing.
- Name optional biome models in `ServerStorage.ServerAssets.Shrines.Biomes` by `shrineId`,
  such as `fire_shrine`. Place the matching model at each built slot and remove it on
  dismantle. The underlying island stays in place.
- Keep `FireShrineLevel1`, `WaterShrineLevel1`, `EarthShrineLevel1` and `AirShrineLevel1` under
  `ServerStorage.ServerAssets.Shrines` with a bottom-center pivot and local −Z front.
  `Configurations.Bases.shrineTemplates` maps `fire_shrine`, `water_shrine`, `earth_shrine` and
  `air_shrine` to these models across all levels. Verify the matching previews and
  `ShrineWorkerPads` layout in Studio before enabling each new Shrine.
- The world templates use model scale 18. Keep all three MeshParts in each template
  anchored and collidable with touch events disabled. The menu previews under
  `ReplicatedStorage.Assets.Shrines` stay noncolliding at scale 1. World effects, including the
  floating Water droplet and Earth's seed glow and pollen, stay on the server templates.
  Reuse a preview only while the Shrine definition is unchanged.
- The Earth source model `76480370461903` contains the shrine body, badge and raised twin leaves.
  All three share texture `114763413854595`. The authored template uses white mesh tints
  and the same collision settings as Fire. Reapply these settings and the
  world effects if replacing it from the source model.
- The Air source model `136990688744971` shares texture `90232938979935` across the
  shrine body, badge and gold wind emblem. Preserve the white tints, pivot, scale and
  collision settings on the world copy when updating the package. The left platform
  is part of the mesh. The right perch rests in the cloud and the upper one sits behind
  the wind crest.

Before charging for expansion, the server verifies that the next numbered slot has a unique
anchored marker and prompt attachment on the owner's current Base. Building checks the selected
slot and the Shrine template. A missing binding or required template returns `ShrineUnavailable`
without spending Gold or Materials. Each saved Shrine keeps its assigned slot even when its art
is unavailable. `BaseRuntime` uses private `ShrinePlacement`
to reconstruct the layout from committed state on spawn and refresh it after each fresh build,
expansion, upgrade, or dismantle. A visible locked island carries a decorative `Locked`
seal under its marker. On unlock, remove the seal and add a `Foundation`. Occupied slots expose
`ShrineInstanceId`, `ShrineDefinitionId`, and `ShrineLevel` for presentation and carry a
`Shrine` clone when its template is available. Keep the current stage's anchors through changes.

After the Base enters Workspace, `BaseService` uses `ShrineWorkerDisplay` to reconcile each
Shrine's numbered worker models with the committed `workerIdsBySlot` assignments. Repeat after
fresh assignment, removal, evolution or layout changes. Keep unchanged models and their Idle
tracks alive. Destroying the Shrine removes its workers. No player-owned IDs are attached to
the models, and neither placement nor animation affects accounting.

`Configurations.ShrineWorkerPads` gives ground pivots at `Bases.shrinePadReferenceScale` (12).
The display scales these offsets and perch dimensions by the Shrine's model scale divided
by that reference scale. Each Mythling keeps its own rig size and orientation. Slot 1
uses the authored pad. Higher levels add nonblocking perches to the shared mesh as slots
unlock. Match the owned form and variant in the server templates. An evolution without
its own visual binding reuses the most recent bound rig in that chain. Missing templates
leave the assignment intact. The shared `MythlingAnimation` module owns track cleanup.

### Shrine request endpoints and world access

`Network.Base` declares `GetShrine`, `AssignShrineWorker`, `RemoveShrineWorker`, `UpgradeShrine`,
and `DismantleShrine`. These five RemoteFunctions share the existing configured twelve-token,
four-per-second canonical Base budget with GetBase/BuildShrine/ExpandBase. Private `BaseRequests`
forwards unchanged payloads and results to the corresponding public command owners. Production
separately owns `Network.Production.CollectShrine` through private `ProductionRequests`, with its
own twelve/four budget in `Configurations.ProductionRequests`. Every adapter admits a genuine connected
Player and running service before its budget or protected work; failure returns `DataUnavailable`
or `RateLimited` with revision zero. Stop clears the new handlers and limiter state; departures
forget the player's buckets and retained callbacks reject after Stop.

A `DismantleShrine` request with `expectedBuildSlotId` uses the
[Base Altar](#base-request-endpoints-and-world-access) and verifies that slot against the
selected instance. All other Shrine interactions use the saved Shrine binding below.

`BaseService.CheckShrineAccess` and private `ShrineAccess` resolve the selected owned Shrine from
validated saved Base state. Only its server-saved `buildSlotId` selects the permanent world binding:
the unique `ShrineSlots` Folder beneath the caller's own runtime Base, unique anchored `SlotN`
BasePart inside it, and unique direct `ShrinePromptAttachment` Attachment. N is the saved build slot
number, not a worker slot or client-selected position. `Configurations.ShrineInteractions` owns
these names and the initial four-stud inclusive three-dimensional range. All six build slots use
the same rule. These permanent parts are independent of temporary Shrine visuals and survive
upgrade, dismantle, and rebuild. A rebuilt Shrine receives a new saved identity, so a stale request
cannot select its replacement even when the world slot is reused.

Malformed saved ownership returns `InvalidBaseState`; a missing selected ID returns `ShrineNotOwned`.
Missing, duplicate, wrong-class, detached, or unanchored bindings return `ShrineUnavailable`.
`WorldAccessUtil` applies the same live-character, finite root position, and range checks used by
Base/Crafting: `CharacterUnavailable` or `OutOfRange`. No prototype Stands, Shrine model name/pivot,
OwnerId attribute, supplied Instance/position, or menu-open flag substitutes for this binding.
Asset/UI work owns its placement and prompts, and the GUI owns voluntary movement locking.

Production initialization always injects a guard into `ShrineView`, `ShrineWorkers`,
`ShrineUpgradePurchase`, `ShrineRemoval`, and `ShrineCollector`; private constructors may omit it
only for headless use. ProductionService asserts the public Base guard dependency. Read checks run
after loaded revision and closed request validation, before accounting projection. Each mutation
checks access first inside its fresh transaction callback, after receipt/revision admission and
shared draft preparation but before its feature clock, production settlement, or mutation.
Access denial rolls back preparation with the action. Exact success and rejection receipts replay
without current world checks, clock sampling, preparation, or repeated payment/output. This remains
true after relocation, reset, Base removal, or Shrine replacement. Successful fresh dismantling
refreshes Base capacity attributes from committed state; replay skips that refresh and profile reread.

Automatic Ready/Checkpoint/Release production, server settlement, and started Crafting Jobs never
require proximity. The [Shrine menu](#shrine-menu) opens at its own slot, independently
of **Manage Base** at the Base Altar.
Disposable tests cover routes, ordering, rollback/replay,
saved-slot resolution, range, and cleanup, not positive connected-player dispatch or durable saves.

### Atomic Inventory-capacity upgrade command

`InventoryService.UpgradeCapacity(player, request)` is the canonical command for a connected player's
already-loaded profile while InventoryService is running. Private
`CapacityUpgradePurchase.new(dataSource).Upgrade(player, request)` owns the sequential purchase in
one revision-bound `DataService.Transact`. It neither loads a profile nor
adds a GUI, timer, schema migration, or Shop stock mutation. The admitted
[Inventory endpoint](#inventory-request-endpoints) uses this same command.

The closed request carries `requestId`, `expectedRevision`, `category`, `expectedUpgradeCount`,
`expectedGoldCost`, and `expectedMaterialQuantity`. Categories are exactly `materials`, `mythlings`,
and `equipment`; the last field quotes the amount of each normal Material, not a combined total or
chosen substitute. Resolve the next upgrade and full fixed mix from server configuration. Each
category has two independent +12-slot purchases: Materials/Equipment 12/24/36 and Mythlings 24/36/48.
First purchases cost 20,000 Gold plus 50 of each normal Material; final purchases cost 300,000 Gold
plus 200 of each, defined by `Inventory.capacityUpgradeCosts`. The caller cannot buy multiple
upgrades at once or skip to a later one.

Validate the current player-data schema, category purchase state, quoted count/prices, owned Gold
and Material quantities, and all active refund reservations against the same draft. Check the full
fixed recipe plus those reservations against the Material capacity available **before** increasing
any purchased count. A Material-capacity upgrade cannot bootstrap space for its own ingredients.
A full category may still be upgraded when the player already owns a valid payment; no free output
slot is required because this action acquires capacity, not an item.
Absent saved category counts mean zero purchases. Validate every known category's present count as
a whole value from zero through two, retaining unknown saved upgrade fields. Validate the selected
owned collection's shape and bounded instance/Material IDs without deleting or rejecting entries
merely because their retained count is above the current limit.

Inventory's `upgradeMaterialIds` come from `Shared.Configurations.UpgradeMaterials`.
`UpgradePaymentUtil.PayToDraft` validates the six normal Materials, whole costs, pre-purchase
capacity and active reservations. Spend only owned collected Materials and Gold. Preserve
Shrine storage, reservations and active jobs.

Commit the payment, exactly one increment to `inventoryUpgrades[category]`, and the request receipt
together. Derive capacity from configuration and the saved purchase count; save no copied static
limit, recipe, or price. Preserve other categories' counts, all owned Mythlings and Equipment,
Combat Loadout, purchased Base slots, Shrines/output/XP, production clock, and crafting receipts.
Bind the receipt to the category and all quotes so retries replay the original result and altered
payloads conflict; stale or evicted requests cannot buy capacity twice.
The transaction operation is `Inventory.UpgradeCapacity`; success returns `category`,
`previousUpgradeCount`, `upgradeCount`, `limit`, `maxLimit`, `goldSpent`, and `materialsSpentPerType`.
Changed progression/prices return `UpgradeCountChanged`/`PriceChanged`; a third purchase returns
`MaxCapacity`. Invalid saved upgrade state fails with `InvalidInventoryUpgrade` instead of being
coerced to a cheaper purchase. The payment helper's capacity/affordability/reservation failures roll
back both payment and the capacity grant.

These purchases consume no Shop allowance and depend on no stock period. Shop refresh, reconnect,
reset, and later price changes neither revoke purchased capacity nor charge retroactively. The
second purchase is that category's maximum, not an offer waiting to restock. Automated transaction
and serialized-state tests do not establish connected-player dispatch or durable-save acknowledgement.

### Atomic Material-sale and discard commands

Canonical `InventoryService.SellMaterial(player, request)` and `DiscardMaterial(player, request)`
require a running service, connected player, and already-loaded profile. Private
`MaterialDisposalCommand.new(dataSource).Sell`/`.Discard` use only `GetLoadedData` and `Transact`;
neither loads a profile, reads a clock, nor settles or collects production.

Both closed requests carry `requestId`, `expectedRevision`, `materialId`, `quantity`, and
`expectedOwnedQuantity`; `SellMaterialRequest` additionally requires `expectedUnitGold`.
IDs are bounded nonempty strings. Numeric fields are finite safe whole integers, with positive
`quantity` and sale quote; the expected owned total may be zero. The server fixes operations as
`Inventory.SellMaterial` and `Inventory.DiscardMaterial` and binds each receipt to the Material ID,
quantity, expected owned total, and sale quote when present. Use the standard revision-bound request
ID and retry unchanged; neither a changed payload nor switching sale/discard may reuse a receipt.

Inside one transaction, validate the current schema and `InventoryCapacity.ValidateMaterialState`,
including active refund reservations. Resolve a launch-enabled normal Material with a supported
element and matching configured stack limit. Prototype and unknown IDs are not eligible for either
new command, but their retained entries remain unchanged. Compare the actual owned total with
`expectedOwnedQuantity` before checking affordability; `QuantityChanged`, `NotOwned`, or
`InsufficientMaterials` rejects instead of removing a different amount. Existing valid overflow is
not a rejection: these removals can recover capacity without releasing a job's reservations.

Sale resolves positive safe whole `sellGold` from metadata and checks `expectedUnitGold`, returning
`InvalidSaleDefinition` or `PriceChanged` when appropriate. Validate current Gold and both payout
multiplication and balance addition before mutation. The exact-integer ceiling is `2^53 - 1`, a
numeric-safety bound rather than a gameplay Gold cap; invalid currency or unsafe arithmetic returns
`InvalidCurrency`/`ArithmeticOverflow`. Discard neither validates nor modifies Gold and always grants
zero. Both subtract only owned Inventory quantity, retain extra fields on a partially consumed
entry, and remove its map entry when the remaining total is zero.
The shared `GoldCreditUtil` also reserves headroom for active canonical jobs' recorded paid Gold;
a sale cannot make a later exact cancellation refund overflow. Mythling sales use the same guard.

Removal, sale Gold, and the receipt commit together. Both success results contain `materialId`,
`quantity`, `remainingQuantity`, and `goldGranted`; sale adds `unitGold` and `goldBalance`. Receipt
replays return that original outcome without another removal/payment, while normal revisioned
State supplies the current authoritative inventory. A rejection rolls back gameplay changes,
though DataService may retain its decision receipt and revision.

The requested sale/discard leaves Shrine storage, unfinished work, XP, production clocks, purchased
upgrades, Shop stock, and unrelated state unchanged. It never spends a Crafting Job reservation;
registered preparation may resolve a due job in that same atomic transaction. No reserved refund
or uncollected output can be sold/discarded; collect online/offline output separately first.
The [Inventory endpoints](#inventory-request-endpoints) add admission and dispatch only, with no GUI,
schema migration, timer, or `SaveNow` call. Controlled transaction tests
establish in-session atomicity, not connected-player dispatch or live durable persistence.

### Atomic Equipment-sale command

Canonical `InventoryService.SellEquipment` requires a running service, connected Player, and
loaded profile. Private `EquipmentSaleCommand` accepts only `requestId`, `expectedRevision`,
`instanceId`, `expectedDefinitionId`, optional `expectedFinishId`, and `expectedGold`, then submits
`Inventory.SellEquipment` through `DataService.Transact`. The signature binds the exact instance,
definition, optional-finish identity, and safe-integer quote; display names and rarity are not keys.

Inside the transaction, validate the schema, owned entry, starter-grant flag, and saved loadout.
Reject any equipped copy until explicitly unequipped, protect original starter instances even
when their metadata would permit a sale, and reject changed definition/finish or price selections.
Resolve eligibility and price through `EquipmentCatalog`; crafted/Featured copies have the same
configured set value (initially 50 Gold). There is no per-copy price or rarity multiplier.

Remove exactly one owned instance and credit its fixed value through `GoldCreditUtil` in the same
draft. This preserves safe-integer headroom for active crafting refunds. Retained over-capacity
Inventory may sell down; reservations are never owned items and cannot be sold or released by a
sale. Return `instanceId`, `definitionId`, `finishId` when present, `goldGranted`, and `goldBalance`.
Replays return the original receipt; failed actions roll back gameplay edits, including any shared
due-job preparation. A rejected domain action may retain its normal decision receipt/revision.

The sale itself leaves loadout, Materials, Mythlings, Shrine work, jobs, and reservations unchanged
apart from the selected item/Gold; DataService preparation may resolve due crafting first. No
auto-unequip, discard action, GUI, model binding, or combat change is introduced here. Its admitted
[Inventory endpoint](#inventory-request-endpoints) delegates to this same command.
Tests establish transaction behavior, not live durable persistence or connected-player dispatch.

### Space recovery transactions

- **Shrine construction** accepts `shrineId`, `expectedMaterialId`, `expectedMaterialQuantity`,
  `expectedRevision`, `requestId` and optional `buildSlotId`. **Manage Base** always sends
  the selected slot. Bind the exact Material quote and slot to the receipt. Only an omitted
  slot selects the lowest free unlocked slot. A legacy Gold quote can only replay a recorded
  receipt. Validate current access, ownership, matching enabled normal Material,
  `buildMaterialQuantity`, available Inventory and [placement](#base-placement).
  Reject a stale Material or quantity with `MaterialChanged` or `PriceChanged`, a locked or
  occupied destination with `BuildSlotLocked` or `BuildSlotOccupied`, and missing inputs with
  `InsufficientMaterials`. Atomically debit ten matching Inventory Materials and create one
  unique level-1 Shrine in the selected slot. Never charge Gold, buy missing inputs or spend
  uncollected output or refund reservations. Duplicate elements are allowed. Neither Mythling
  ownership nor an existing Shrine is required.
- **Base expansion** uses the [atomic command](#atomic-base-expansion-command) to purchase
  only the next slot with Gold. Built Shrines alone consume capacity. The permanent Station
  occupies no slot. Dismantling, reset, reconnect and price changes preserve purchased slots.
- **Shrine upgrade:** validate ownership, the expected current level, the next configured level,
  and sufficient Gold and collected matching normal Material. Launch permits only level 1 to 2
  and level 2 to 3. Settle production under the old level, then atomically spend the costs and
  update the saved level; derive the added assignment slot and increased storage from metadata.
  Retain the Shrine instance, existing assignments, stored Materials, unfinished production, and
  earned XP. The added slot is empty; upgrades never assign a Mythling automatically. A stale,
  duplicate, unaffordable, or level-3 upgrade request cannot spend costs or advance the level again.
  Changing storage does not backfill time previously spent full. Use one level field and one
  upgrade operation, with no independent storage or worker-slot purchase state.
- **Shrine dismantling** checks the [prompt and target](#atomic-shrine-dismantling-command),
  settles accrued state and requires zero stored whole Materials. Altar requests release assigned
  workers on success. Individual requests require no workers. Atomically remove the Shrine record
  and free its build slot, then remove its runtime model. Discard its unfinished production progress;
  do not issue a refund or create a stored-building record. A stale or repeated request cannot
  remove a replacement structure or generate value. The permanent Crafting Station cannot be
  sold, dismantled, or replaced through a construction request.
- **Mythling sale:** validate the selected owned instance, sell eligibility, and that it is
  unassigned. Resolve the fixed Gold value from its current form metadata; XP level, inactive legacy Luck/Traits,
  and acquisition route do not modify the payout. Do not use the originally captured form, an
  inferred rarity/stage multiplier, or a client-supplied payout as authority. If the selected form
  or quoted price changed before commit, reject the sale and refresh its details. Atomically remove
  that owned instance, grant its Gold value, and record the result. Serialize with assignment and
  evolution; retries return the recorded result without another removal or payment. Selling the
  final copy is allowed. Do not persist a second sale-price field on owned Mythlings.
- **Material sale:** validate a positive finite whole quantity, enabled Material metadata, and enough
  owned Inventory quantity. Resolve the fixed unit Gold value from server configuration and compute
  the total; the client cannot set the price or payout. Atomically remove the requested quantity,
  grant Gold, and record the request result through the existing per-profile transaction path.
  Reject stale or insufficient quantities rather than selling a different amount. Duplicate requests
  return the recorded result without repeating the sale. Shrine storage and crafting refund
  reservations are not owned Inventory quantity; the sale cannot consume either or release a job's
  reservations. Offline output must be collected before sale, using the same path as online output.
- **Material discard:** validate ownership and a positive whole quantity, then atomically remove
  only the requested owned amount. Return the actual authoritative inventory state. Do not touch job
  receipts, refund reservations, Shrine storage, or Gold. Stale quantities are rejected rather than
  silently discarding a different amount.
- Collection, sales, discard, assignment, upgrades, and dismantling share the per-profile transaction path.
  UI confirmations do not replace server validation, and retries must not repeat completed mutations.
  The [Material commands](#atomic-material-sale-and-discard-commands) implement launch sale/discard
  without their player-facing confirmation or remote integration.

### Isolated Mythling-sale reducer

`ServerScriptService.Services.InventoryService.MythlingSales.Sell` implements detached sale
accounting over the shared `ShrineAccrual.State` plus the same profile's Gold balance. Inventory
owns the removal/payout rule; the server-shared accrual engine owns settlement. The accounting view
must include every owned worker and Shrine assignment, not a client-provided selection. Per-form
optional `sale = { gold }` metadata provides eligibility and a positive safe whole-Gold value;
absence means not sellable. The separate [launch form catalogue](#launch-mythling-form-catalogue)
supplies and validates the approved per-form prices across all six elements. This reducer's tests
use synthetic metadata; neither the reducer nor the catalogue prices or enables the legacy forms.

The strict request is `{ workerId, expectedFormId, expectedGoldValue }`. Validate accounting,
configuration, Gold, server-authored time, ownership, and current form. Reject an assigned worker
without automatic unassignment, even at full storage. Validate the selected sale definition, compare
the quoted price against its authoritative value, and check addition against safe-integer overflow
before calculating the new balance. No minimum-copy protection or rarity/level/acquisition modifier
applies. No copied sale value is added to an owned record.

Settle the whole ledger on its normal schedule, then remove only the selected worker and return
`production`, `gold`, `workerId`, `formId`, and `goldGranted`. Preserve Shrine output, unfinished work,
other workers' earned/pending XP, and the accounting clock. Any unresolved XP on the sold worker
retires with that owned instance; it is neither forced into an early award nor transferred to another
worker. The sale does not collect Materials, change reservations, or create a replacement instance.
Rejections return no staged result and leave inputs unchanged, including settlement failures.

The [sale command](#atomic-mythling-sale-command) derives both views from one authenticated loaded
profile, serializes with assignment/evolution, and commits the ledger, canonical owned-record
deletion, Gold, and revision-bound receipt together. It merges only the affected fields and retains
unrelated profile/acquisition/legacy state for every remaining instance. A second request against
the resulting state cannot pay again because the worker is no longer owned; the reducer itself has
no durable retry receipt, live command, persistence migration, or UI. The retained prototype
`DeleteMythling` endpoint now rejects every request without unassignment or deletion; it grants no
sale payout. The private legacy removal helper retains its canonical/pending-work protections.

## Crafting transactions

The [permanent Station](GDD.md#crafting) serves both Weapons and Consumables. Both tabs use
one queue per Base. `Configurations.Crafting` sets the queue limit (three including the running
job), Inbox limit (60 including unfinished promises), history limit (32 resolved jobs) and
one-second scheduler interval. The Station needs no purchase, upgrade or Shrine slot.

### Crafting commands and receipts

`CraftingService` sends validated operations through `DataService.Transact`. Each mutation has
a closed envelope with `requestId` and `expectedRevision` plus the fields below. Retry the same
request after a transport failure. The transaction revision and operation protect receipt replay.

| Command | Additional request fields | Successful result values |
| --- | --- | --- |
| `StartJob` (`Crafting.Start`) | `stationInstanceId`, `recipeId`, `expectedGoldCost`, `expectedMaterialId`, `expectedMaterialQuantity`, `expectedDefinitionId`, `expectedFinishId`, `expectedQuantity`, `expectedDurationSeconds` | `jobId`, `status`, `completesAt`, `resultDefinitionId`, `resultFinishId`, `quantity`, `stationInstanceId`, `goldSpent` |
| `CancelJob` (`Crafting.Cancel`) | `jobId` | `jobId`, `status`, `goldRefunded` |
| `CollectItems` (`Crafting.Collect`) | `stationInstanceId`, `jobIds` | `stationInstanceId`, `collected` (number of selected jobs) |

`CraftingCommands` validates nonempty UTF-8 IDs up to 128 bytes, safe whole numbers and the
exact envelope before transaction admission. Start and Cancel signatures use length-prefixed IDs
and exact integer formatting. Both Inbox buttons send a dense, nonempty array of distinct job IDs
from the confirmed view, bounded by `maxInbox`. Collect All sends every displayed Inbox job across
pages. A later arrival cannot silently join that request. To fit the shared receipt size limit,
`EncodingService` takes a SHA-256 digest of the length-prefixed Station ID followed by sorted,
length-prefixed job IDs and encodes it as Base64. Reordering the same selection replays the result.
Changing the Station or any selected job under the same token returns `RequestConflict`.

`CraftingJobs` owns the following transitions on a detached profile draft. One server timestamp
covers preparation and the selected command. A rejection rolls back both edits.

1. **Start.** Check the permanent Station, available queue and Inbox room, exact quote, matching
   collected Materials, Gold and Inventory usage. Check every reservation before allocating the
   job and output IDs. Pay at enqueue time and reserve the paid Materials for refunds. Swords and
   Shields form one Equipment item and reserve one slot per copy. Potions use no Equipment slot.
   `GoldCreditUtil` protects safe-integer headroom for all outstanding paid Gold refunds.
2. **Schedule.** The saved `craftingJobs[jobId]` contains status, reservations and a version 1
   receipt. The receipt holds `recipeId`, `stationId`, `craftingStationId`, `enqueuedAt`,
   `startedAt`, `completesAt`, `paid = { gold, materials }`, and
   `result = { kind?, definitionId, finishId, quantity, instanceIds }`. Equipment omits
   `kind`. Potions use `Consumable` with their potion ID and element. Both running and waiting
   jobs are `Active`. `CraftingQueue` schedules each successor at its predecessor's deadline.
   Reconnects and new prices or durations leave these paid promises unchanged.
3. **Cancel.** Before the deadline, return the exact paid Gold and Materials, release reservations,
   mark the job `Cancelled` and record `resolvedAt`. Move only later jobs forward, preserving their
   durations and the progress of an unaffected running job. Cancellation never reveals a recipe.
4. **Finish.** Completion wins at the deadline. Move each due job to `Ready`, record its recipe
   ID in `discoveredRecipes`, release refund capacity and retain any Equipment reservation.
   Ready jobs form the Inbox and no longer occupy the queue. Cancellation now returns zero refund.
5. **Collect.** Validate the whole selection against the saved Station and Ready receipts before
   granting anything. A missing or already collected entry returns `InboxChanged`. Grant each
   Equipment copy using its promised instance and variant IDs or add the potion quantity to
   `craftedConsumables`. Release output reservations and mark the selected jobs `Completed`
   with `resolvedAt`. Unselected copies stay in the Inbox. Collection never equips or uses items.

The service registers the same pure resolver for mutation preparation and profile Ready,
Checkpoint and Release. A live `DueJobs` scheduler requests `DataService.Update("Crafting.Resolve")`
only for loaded profiles with due jobs. The transaction timestamp decides which jobs have
finished, including all deadlines crossed offline. Exact retries and stale requests skip
preparation. These callbacks remain usable after service shutdown. Session-atomic results alone
do not acknowledge a durable save.

Only canonical Completed and Cancelled receipts enter bounded history, ordered by resolution time
and ID. Uncollected output cannot be pruned. Existing paid jobs without `enqueuedAt` keep their
original automatic Equipment grant, deadline and costs. Retained successful receipts also reveal
their recipes, including converted legacy components. Opaque reservation-only records stay
untouched. Active opaque records block new starts and cannot be refunded from invented history.
Malformed canonical receipts fail closed.

### Crafting Station read view

`GetStation({ stationInstanceId })` returns `{ ok, code?, revision, view? }`. The server reads an
already-loaded profile and samples `Workspace:GetServerTimeNow()` once. Reading never settles
jobs or mutates the profile. Failed reads omit the view. Unavailable profiles return
`DataUnavailable` at revision zero and invalid revisions return `InvalidTransaction` at -1.

The detached view includes `sampledAt`, `stationInstanceId`, `craftingStationId`, `gold`, `busy`,
optional `blockingCode` and the following lists.

- `recipes` contains sorted recipe IDs, Gold and Material quotes, `materialOwned`, result
  definition/finish IDs, optional `resultKind`, quantity, duration, `discovered`, `canStart` and
  optional `startCode`. Unknown results show a question mark while costs remain visible.
  Discovery controls presentation. The server independently validates every start.
- `queue` contains the scheduled jobs in order, with `activeJob` mirroring the first entry.
  Each entry identifies the job, recipe, Station and promised result, plus scheduled start and
  completion, remaining seconds, `canCancel`, `cancelRefundGold` and `cancelRefundMaterials`.
  An unsettled due job shows zero time, `completionPending = true` and no refund. A busy Station
  can still accept another job until `QueueFull`, `InboxFull` or another start restriction applies.
- `inbox` contains `jobId`, `recipeId`, result IDs and kind, quantity and `completedAt` for each
  Ready job, ordered by completion then job ID. Selection uses the job ID so identical items
  remain independently selectable.

Private receipts, promised output instance IDs and reservation tables stay server-side.
`CraftingMenu` refreshes from confirmed Station views and transaction revisions. The progress
bar estimates time from server deadlines. Only server confirmation moves items into Inventory.

### Crafting request endpoints and world access

Rojo declares four `Network.Crafting` RemoteFunctions. `CraftingRequests` checks service
availability and a genuine connected Player, then one shared rate limit of twelve requests
with four tokens restored per second. Denials return `DataUnavailable` or `RateLimited` with
revision zero before any profile, clock or world work. Player removal clears that player's
bucket. Stop clears all handlers and buckets and retained callbacks reject further calls.

`BaseService.CheckCraftingAccess` resolves the caller's server-owned slot, live Base and saved
permanent Station. Its unique path under the Base is
`PB_CraftingStation_Root/PB_CraftingStation/PB_CraftingStation_Mesh/CraftingPromptAttachment`.
When the unique mesh exists and the final child is missing, `BaseRuntime` adds an Attachment
on the runtime clone at the configured local `promptPosition`. An existing authored attachment
keeps its position. Missing, ambiguous or invalid bindings fail with `StationUnavailable`.
A changed Station ID returns `StationChanged`.

`CraftingPrompt` binds the local player's prompt to that attachment. Server access still
requires the caller's living character and root in Workspace within four studs of the anchor.
Invalid characters return `CharacterUnavailable` and invalid or distant positions return
`OutOfRange`. Attributes, menu state and client positions confer no authority.

Reads check access after profile, revision and payload validation and before sampling time.
Fresh Start, Cancel and Collect check access within the transaction after replay and revision
admission. Cancel resolves the saved Station. Start and Collect also verify the selected ID.
Committed retries return the original result after displacement or reset. Automatic settlement
never depends on proximity or an open menu.

## Shop transactions

Implement the GDD's [Shop](GDD.md#shop) through the existing server-authoritative, per-profile
transaction path. The launch catalogue contains all six normal Materials, rotating first-crafted
Equipment, and eligible Inventory upgrades; purchases do not require the corresponding Shrine.
Initialize configurable schedule, stock, and pricing from the GDD's [Shop tuning](GDD.md#shop).
The initial refresh interval is one hour (60 minutes), shared by Materials and Featured. Featured
offers one Sword & Shield per period, rotating Fire → Water → Earth → Air → Light
→ Dark → repeat over six hours. Clients display the server's schedule rather than hard-coding it.
Exhausted allowances remain unavailable until their scheduled restock.

- **Refresh authority:** use server time and one configured schedule to identify the current
  refresh period and its Featured selection consistently across servers. Resolve the fixed rotation
  from a shared configured epoch and period index, not from server start or player join. Opening the Shop,
  reconnecting, server hopping, and character reset do not reroll offers or restore stock. Period
  definitions and prices are stable within their window; publish changes at a scheduled boundary
  without granting an extra restock. Do not accept client time or a server-local random assortment
  as the authority. Unavailable current catalogue data blocks purchases until it can be resolved.
- **Personal stock:** save the current period ID and purchased quantities by stable stock key.
  Material stock keys identify the normal Material; Featured keys identify the configured offer.
  Derive remaining quantities from configured limits minus saved usage. When entering a newer
  period, replace previous usage with the new period's usage; do not accumulate missed allowances.
  A catalogue revision must not reset usage within a period. Inventory-upgrade ownership is separate
  and is never cleared by restocking. Persist stock usage with the same active profile session as Gold.
- **View:** return a client-safe snapshot with period/offer revision, exact item references, Gold
  prices, personal remaining stock, eligibility, and next refresh time. Material offers reference
  the Material's configured unit buy price; Featured offers own their premium Equipment price.
  Inventory upgrades include their configured Gold cost, fixed Material IDs/quantities, owned
  spendable amounts, and eligibility. The view reserves no stock, Gold, Materials, or Inventory space.
- **Purchase:** for Materials and Featured, validate a bounded request ID, current period and offer
  revision, offer ID, positive finite whole quantity, launch eligibility, remaining personal stock,
  affordability, and capacity.
  Resolve item/variant and price on the server; never accept a client-selected result or price.
  Use the shared Inventory calculation, including active crafting output/refund reservations.
  Atomically deduct the exact Gold cost, grant the exact owned quantity, increment stock usage,
  and record the result. Reject the entire request if anything is unavailable; do not silently
  reduce quantity, substitute an item, or release a Crafting Job's reservations.
- **Delivery:** purchased Materials enter ordinary Inventory stacks. Each purchased Equipment copy
  gets a unique owned instance with the offer's definition/finish IDs and normal fixed rarity;
  `isStarterGrant` is false. Delivery is immediate, uses one Equipment slot per copy, creates no
  Crafting Job, does not auto-equip, and awards no Shrine-work XP.
- **Inventory upgrades:** validate exactly one requested next upgrade, expected current level,
  eligibility, configured Gold cost, and every owned Material quantity in its fixed elemental mix;
  reject a requested quantity other than one, a skipped upgrade, or a purchase after that category's
  second upgrade. Each purchase adds 12 slots to its category only; track progression independently
  for Materials, Mythlings, and Equipment. Resolve the exact recipe on the server; do not accept
  substituted elements or silently change a quoted cost. Atomically spend Gold and collected
  Materials, grant the upgrade, and record the result. Protect crafting refund reservations.
  These purchases require no available item slot or stock period and consume no Shop restock
  allowance. A full Inventory can still upgrade when it already owns all required costs; those
  ingredients must fit before the upgrade. Preserve purchased capacity through later price changes
  without retroactive charges. The [server-only capacity command](#atomic-inventory-capacity-upgrade-command)
  implements the purchase independently of the remaining Shop view/endpoint work.
- **Races and retries:** serialize purchases with sales, crafting, and other profile mutations.
  For stock-limited offers, check the period at transaction commit, including requests arriving
  near refresh. An uncommitted expired offer is rejected with an updated view, never replaced by the
  new period's offer. A
  previously committed retry returns its recorded result without another grant or charge, including
  after refresh; do not erase its receipt merely because stock has restocked. Keep receipt history
  bounded under the existing duplicate-safe mutation rules and reject expired unresolved requests.

### Headless Shop implementation

Server-only `ShopService.GetShop(player)` and `BuyOffer(player, request)` require a running service,
a connected Player, and an already-loaded profile. `Init` validates the complete launch catalogue;
there is no refresh task, lifecycle stock mutation, or GUI binding. The transport endpoints below
delegate to these same public service methods. Private `ShopCatalog`
derives one period with six Material offers and one Featured set from `Configurations/Shop`.
The launch epoch is Unix zero, with 3,600-second periods; period zero is Fire and the rotation is
Fire → Water → Earth → Air → Light → Dark. Material prices come from their owning definitions;
Featured references name the exact definition, finish, and matching recipe. Startup validation checks
launch references, stock, and resale economics. Empty crafted model bindings remain unchanged.

`GetShop` returns `{ ok, code?, revision, view? }`. The view includes `sampledAt`, `periodId`,
`startsAt`, `refreshAt`, `featuredElement`, `offers`, and `upgrades`. Each offer exposes `offerId`,
`offerRevision`, `stockKey`, `kind`, exact Material or Equipment references, `unitGold`, `stockLimit`,
`remainingStock`, `maxPurchasable`, and optional `purchaseCode`. Exhausted Materials remain listed.
These quotes reserve nothing and expose no raw save, private job receipt, or mutation history.
`ShopUpgrades` derives the current/maximum/next capacity, cost, owned spendable inputs, and eligibility
for each category using the existing payment rules on detached payment fields. Maximum capacity has
no further quote. `InventoryService.UpgradeCapacity` remains the only upgrade mutation owner.

Buy accepts only `requestId`, `expectedRevision`, `periodId`, `offerId`, `offerRevision`, and
`quantity`. IDs/revisions are bounded, quantities are positive safe whole numbers, and signatures
bind the exact envelope. The period and offer are resolved inside `DataService.Transact` using its
single admitted callback timestamp after shared mutation preparation. The lossless offer revision
binds category, stock key, exact result IDs, price, and stock limit; it is not saved in stock state.
An expired period or changed offer rejects without silently substituting a new item. Committed
receipt retries skip current catalogue validation and return the recorded result even after refresh.
Existing bounded receipt/revision rules govern stale requests after receipt eviction.

Success values include `offerId`, `offerRevision`, `periodId`, `quantity`, `unitGold`, `goldSpent`,
`goldBalance`, and `remainingStock`, plus `materialId` or `instanceId`/`definitionId`/`finishId`.
Headless rejection returns its code; the remote adapter pairs expired/changed-offer rejection
with a fresh `GetShop` result rather than embedding mutable catalogue data in the persisted receipt.

The optional saved shape is `shop = { periodId, purchased = { [stockKey] = quantity } }`. Absence
means no purchases yet. Stable keys are the Material IDs and `featured_sword_shield`.
A purchase under either retired key (`featured_sword` or `featured_shield`) consumes the set
allowance for that period. `ShopStock.Read` returns detached effective usage. In the same period,
valid unknown keys and over-limit historical counts survive; a newer period has an empty virtual
allowance ledger. Only a successful purchase installs that newer period. A saved future period
rejects with `ShopClockBehind`; partial, malformed, or unknown-root records reject with
`InvalidShopState` rather than being repaired or discarded. No schema/store/template reset is added.

Buy validates exact stock, Gold, safe arithmetic, and unreserved category capacity before delivery.
Materials enter ordinary owned stacks. Featured grants one ordinary instance with exact definition
and finish, `isStarterGrant = false`, and a unique ID that cannot collide with owned Equipment or
retained crafting promises. It creates no job, XP, or automatic loadout change. Failed purchases roll
back both the purchase and any due-job preparation; receipts still follow normal rejection rules.
Inventory upgrades, unrelated ownership, Shrine work, and retained reservations remain independent
of stock rollover. Success is session-atomic, not a durable-save acknowledgement.

Offer revisions prevent accepting a different quote but do not synchronize rolling deployments by
themselves. Keep catalogue values stable within a window and publish future tuning at an agreed
shared boundary; changing a revision is never grounds for another allowance. Hot-reloaded catalogue
distribution is not introduced by this launch implementation.

### Shop request endpoints

Rojo declares `Network.Shop.GetShop` and `BuyOffer` as RemoteFunctions; `RemoteUtil.Resolve` validates
their classes without creating instances. `ShopService.Start` binds both handlers and owns their
cleanup. They accept only the engine-supplied calling Player; payloads cannot choose another account.
Shop access has no character-alive, Arena, Base-ownership, or proximity prerequisite. The permanent
Station and Shrine interaction rules do not apply to this globally available Shop.

Private `ShopRequests` rejects unavailable callers before rate admission, then spends one token from
the shared per-player Shop request budget before any profile read, view construction, or mutation.
`Configurations.ShopRequests` initially permits a burst of six requests and refills two per second.
Rejected requests return small `DataUnavailable`/`RateLimited` results with revision zero and no view.
The adapter neither loads profiles nor adds settlement, saving, or direct profile writes. Player
departure forgets the bucket; stopping clears handlers and all buckets. Retained callbacks reject
after shutdown before doing protected work.

`GetShop:InvokeServer()` returns `ShopViewResult`. `BuyOffer:InvokeServer(request)` returns
`BuyShopOfferResult = { transaction, shop? }`, where `transaction` is the original canonical
`TransactionResult`. Buy forwards the closed envelope described above to the existing command parser;
it does not accept prices, result IDs, player IDs, time, or arbitrary state mutations. It never
pre-rejects a stale period before transaction receipt lookup. Only unsuccessful `OfferExpired` or
`OfferChanged` responses add a fresh `ShopViewResult` under `shop`. That refresh is covered by the
already-admitted request and is separate from the recorded result, including when refreshing the
view itself fails. Replayed expired/changed rejections also receive current quotes; successful
replays and responses with other codes construct no extra view. No response rewrites a receipt.

At confirmation, the Shop uses the newer of the view's `revision` and the projected
`transactionRevision` for both `expectedRevision` and the request ID prefix. A profile checkpoint
can advance this value while the dialog is open. The selected period, offer ID, offer revision
and quantity remain fixed. State updates confirm owned balances/items. No raw profile, purchase ledger,
crafting receipt, or transaction history is exposed. Inventory upgrade quotes remain read-only here;
`InventoryService.UpgradeCapacity` retains its separate mutation contract. The
[Shop screen](../src/StarterPlayer/StarterPlayerScripts/UI/Screens/Shop/init.lua) reads
offers and upgrade quotes through a [ShopView session](../src/StarterPlayer/StarterPlayerScripts/Controllers/ShopView.lua).
Opening the panel starts one read. The server's refresh deadline schedules the next one.
Closing cancels pending work. Selecting a Material opens its quantity dialog. Confirming
submits the chosen whole quantity through `BuyOffer`. Building a Shrine remains a separate
transaction initiated at the Base. No build request invokes the Shop.

## Content configuration

Content and balance data must be separate from game logic and versioned. At minimum, configuration
defines:

- Mythling: `id`, display name, element, fixed form rarity, `evolutionStage` (1, 2, or 3 for the
  launch roster, internal metadata only), visual assets, form-specific base Yield, shared acquisition
  and progression settings, one optional evolution target and its required level, lore, an optional
  spawn lifetime override, sell eligibility, and a fixed Gold sell value for that named form.
  XP level, inactive legacy Luck/Traits, and acquisition route do not
  modify the sell value; evolution resolves the new current form's value. Stage describes the
  form's position in its chain, not its level or rarity. Resolve rarity directly from each form;
  do not derive it from stage or roll an owned rarity variant.
  Initialize all six Common forms at 12 Materials/hour, all six Rare forms at 18/hour, and all six
  Epic forms at 32/hour before level scaling. Keep these trial values configurable and validate
  increasing base Yield within each chain.
- Mythling progression: shared configurable `yieldGainPerLevel = 0.01`, level cap 100, and next-level
  XP coefficient 120. All launch forms use the same curves above; level 1 has no Yield bonus.
  Each [evolution link](#launch-mythling-form-catalogue) sets its own required level.
  No additional time in the current form is required.
- Production: fixed batch interval and one shared Shrine-work `baseXpPerSecond`, initially 1.
  XP earning rates belong to activity configuration, not Mythling definitions. Add rates for other activities only
  when those activities are approved.
- Mythling acquisition: starting level 1 and 0 XP for every new capture, independent of captured
  stage, rarity, or element. Keep these defaults in shared configuration and validate the launch
  values; clients cannot supply starting progression. No Luck range, Trait pool, or acquisition
  roll is required for launch. Retained legacy Luck/Trait data remains inactive and must not make
  those definitions, effects, or APIs launch dependencies.
- Shrine: element, output Material, levels 1/2/3 with 1/2/3 assignment slots and increasing shared
  storage capacities initially 300/1,200/3,600, ten matching Materials for a level-1 build,
  and Gold/matching normal Material upgrade costs. All six elements use the same level
  structure. No Shrine production multiplier
  is needed for the MVP; validate the three-level limit, slot counts, increasing storage, and
  matching-Material costs before enabling construction or upgrades.
- A new Base has one unlocked Shrine slot and a second visible slot available for purchase.
  Configure stage capacities of two, four and six and a Gold price for each additional slot.
  The included permanent Crafting Station uses no build slot.
- `CraftingStations` defines the model, interaction attachment path, local prompt offset and
  range. `Crafting` sets the queue, Inbox and resolved history limits.
- Material: id, element, display information, crafting uses, sell eligibility, fixed unit Gold
  sell and buy prices, stack limit, and optional rare variant. All six normal launch Materials are
  sellable and listed for purchase, with an initial stack limit of 100 each. Material metadata owns
  their unit prices; Shop offers reference
  these values without a second price override. Prices are static tuning, not market prices or
  saved per-player values; tune sales as supplementary Gold under the GDD economy rules.
- Arena spawn: eligible stationary Mythlings, rarity-weighted selection pool, valid positions/ring
  spacing, ring vertical membership allowance accommodating normal jumps, capturable-population
  target initially six for every server population, maximum refill delay initially three seconds,
  default spawn lifetimes keyed by rarity, references to named-form lifetime overrides, and per-Mythling
  `captureProgressPerSecond` and `captureDecayPerSecond`.
  The deployed server player limit must match the eight-player launch rule.
  Initial rarity probabilities are 75% Common, 20% Rare, and 5% Epic, with equal element weights
  within each group. Initialize per-form rates for 20/35/60-second captures respectively, with
  decay equal to capture growth. Spawn lifetimes remain separate from capture durations: resolve
  the form override first, then the rarity default. Set Common, Rare, and Epic lifetime defaults
  to 240 seconds for the first trial, with no overrides on the 18 launch forms. Retain optional
  named-form override support for future content; do not use capture duration as a lifetime default.
- Equipment: id, category, visuals, knockback/protection behavior, cooldown, Shield capacity
  in blocks, Primary Weapon `handsRequired` (`1` for launch
  swords; `2` is reserved for future two-handed archetypes), sell eligibility/value, internal stage,
  Equipment type, and supported element variants. Each Stage 1 base
  Equipment definition owns the type's shared model and base gameplay values. Its variant metadata
  defines an ID, element, full item display name, fixed rarity, recolor, and, for swords, an approved
  elemental effect reference. All six swords retain the wooden sword's base statistics, timing,
  reach and contact geometry. Effects are their only gameplay difference. Shield variants
  share the crafted Shield's values and have no elemental effect. Use the GDD's named pairs:
  Fire/Vulcan, Water/Triton, Earth/Atlas, Air/Aura, Light/Sol, and Dark/Nyx, each with Sword and Shield.
  These are element-variant names, not shared progression-stage identifiers.
  Equipment rarity is fixed static metadata for each named item, independent of stage. Resolve it
  from the named variant selected by `definitionId` and `finishId`, or from the base definition for
  plain items. Display names are presentation, not lookup keys. Every copy resolves the same rarity;
  do not roll rarity, accept a client-supplied rarity, or add an owned rarity field. Equipment uses
  the GDD's shared Common/Rare/Epic/Legendary/Mythical vocabulary as quality categories. Resolve gameplay
  values, recipe costs, and sell values from their owning definitions without a separate rarity
  multiplier. Preserve existing player data when aligning the implementation. Rarity must not bypass
  the shared base statistics or add another effect multiplier across element variants.
  When two-handed archetypes arrive in a future update, their configured knockback implements the
  GDD's [stronger-force tradeoff](GDD.md#equipment-compatibility) at the same Equipment stage. Handedness
  does not change the cooldown or charges spent per block, bypass protection or force a break.
- Player combat: Shield recharge time, immunity duration, swing/guard transition timing and
  fallbacks, and bounded validation tolerances. Use the [initial Shield strength and attack
  tuning](GDD.md#initial-shield-strength-and-attack-tuning). Variant metadata and acquisition
  routes cannot override shared gameplay values. `CombatRuntime.swordChain` sets the timing
  for both linked cuts. Elemental effects use the accepted-hit contract.
- Elemental sword effect: stable ID, role, magnitude, duration, and applicable landing/recovery
  timings. Initialize Fire/Water/Earth/Air/Light/Dark from the GDD's
  [initial effect tuning](GDD.md#initial-elemental-effect-tuning). Only the six approved roles are
  launch-enabled. The timed-negative-effect limit and immediate Air/Dark behavior follow the
  [effect contract](#elemental-sword-effects). Store no effect definition or active timer in owned
  Equipment or player saves; presentation text and visuals reference the same effect metadata.
- `CraftingRecipes` combines six `EquipmentRecipes` with six potion recipes from `CraftedPotions`.
  Each recipe identifies a result, Station, matching normal Material, Gold cost, quantity and
  duration. Each Sword & Shield costs 100 Gold and ten Materials and takes 60 seconds. Each
  potion costs 20 Gold and three Materials and takes 30 seconds. Changes to these settings
  preserve the terms of existing paid jobs. Potion lore and effects appear in item previews.
- Inventory upgrade: tab affected, slot increase, Gold cost, fixed mix of multiple normal Material
  IDs/quantities, eligibility, and prerequisite upgrade. Configure two sequential +12-slot upgrades for each
  launch category, independently purchased. Initial limits are Materials 12 → 24 → 36,
  Mythlings 24 → 36 → 48, and Equipment 12 → 24 → 36. Each category's first upgrade costs
  20,000 Gold plus 50 of each of the six normal Materials; its final upgrade costs 300,000 Gold
  plus 200 of each. Players cannot select alternative payment Materials.
- Shop: shared refresh schedule, stable period/offer revisions, all six normal Material references
  and personal quantity limits, and the Featured rotation with offer IDs, Equipment definition/finish
  references, premium Gold prices, and personal quantity limits. Inventory upgrades reference their
  existing definitions and do not participate in stock refresh. Static offers, limits, and schedules
  belong here, not in player saves; Material unit prices remain owned by Material metadata. Start
  with a 3,600-second shared period and the GDD's fixed six-element matching-pair rotation.
- New-player defaults: starting Gold, Inventory capacities, starter Equipment definition IDs, and
  initial Base/unlock state, including the permanent Crafting Station definition.

Initialize the owning configuration modules from the GDD's
[initial economy tuning](GDD.md#initial-economy-tuning). Keep new-player Gold, Mythling and Material
sell values, Shrine costs, recipe inputs, and Shop offers consistent with that budget. Starting Gold
is a once-only new-profile grant; do not overwrite existing balances on reconnect or migration.
Price changes apply through their existing metadata/refresh rules and cannot rewrite active Crafting
Job receipts or repeat a completed transaction. UI reads confirmed configured values without its own
hard-coded price table.

Mythling `evolutionStage` and Equipment stage describe internal progression positions for content
organization and validation. Do not generate player-facing labels, filters, or item/form name suffixes
from these fields. UI resolves actual display names, rarity, and statistics; evolution previews use
the configured next-form reference. Mythling XP levels and Shrine levels remain visible under the
[UI Guidelines](UI_GUIDELINES.md).

Validate configuration references and launch invariants before enabling their systems.
Starting Equipment capacity must hold the protected set plus the first recipe's output.
Shield capacity must be a positive whole number and recharge time must be positive and finite.
Evolution targets must retain the element and form an acyclic progression. Enabled recipes,
structures and spawn pools must resolve to valid launch definitions. Numeric values remain
configurable. Invalid metadata must not create an unfinishable job or an invalid grant.

Validate the GDD's [launch Mythling roster](GDD.md#launch-mythling-roster) as an MVP catalogue
constraint: six chains, exactly one per element, with three distinct form IDs at stages 1/2/3.
Each Stage 1 target is that element's Stage 2 form; each Stage 2 target is its Stage 3 form; Stage 3
has no target. Reject branching, skipped stages, cross-element links, and incomplete enabled launch
chains. This catalogue's rarity mapping is Stage 1/Common, Stage 2/Rare, and Stage 3/Epic; it is not
a generic evolution rule. Every form is eligible for wild spawning. Initial aggregate probabilities
are 75% Common, 20% Rare, and 5% Epic, with equal chances for the six elements within each rarity;
keep these weights configurable. Validate normalized group probabilities and uniform within-group
selection for both initial fill and replacements, not exact population counts in a small sample.
All six forms within each launch rarity initially share the 20/35/60-second capture durations
respectively and equal progress/decay rates. Validate positive finite rates, consistent meter units,
and a positive finite resolved spawn lifetime that permits each form's uninterrupted capture
without requiring overtime. Require a valid default for every enabled rarity, reject invalid
configured overrides rather than silently falling back, and validate arrival time on the actual map.
For the initial trial, validate all 18 launch forms resolve to 240 seconds from their rarity
defaults without per-form overrides. Capture times remain 20/35/60 seconds; a shared lifetime
does not make capture progress rates equal. Later configuration changes affect new spawns only,
preserving active contests' recorded deadlines.
The roster does not require every form to be present simultaneously. Legendary and Mythical content
must not enter the launch spawn pool. Retain legacy owned form references when introducing the
approved launch roster.

Validate positive whole-Gold sell values for the launch forms: one equal value across all six
Common forms, one higher equal value across the six Rare forms, and one higher equal value across
the six Epic forms. These are configured catalogue values, not runtime rarity multipliers. Preserve
existing owned levels and inactive legacy Luck/Trait data; sale valuation does not rewrite progression. Resolve any
retained legacy forms through their metadata without enabling them as new launch acquisitions.

Evolution logic follows the current form's optional target and required level. Absence of a target
means no further evolution; do not infer this from rarity or a hard-coded Stage 3 check. The target
form supplies its own rarity, which may retain or change the previous rarity. This metadata model
also supports standalone Mythlings without evolution chains and shorter, two-form chains when
those future updates ship. They are excluded from the launch catalogue; a terminal form within one
of the six complete launch chains remains valid even though it has no next-evolution target.
Evolution is a requested player action, never an automatic consequence of offline accrual. Settle
due XP before checking its required level, preserve level/XP through the form change, and resolve
the new form's next link afterward. A sufficiently leveled Common can evolve twice through two
valid sequential actions; do not reset XP or add a training requirement after the first action.

Validate increasing base Yield through each launch chain. New launch captures receive no Luck or
Trait roll, and no retained legacy value modifies launch behavior. Evolution preserves any existing
legacy values without activating them. Resolve rarity from current form metadata, without a
separate owned rarity roll or production/XP multiplier. Production is determined by assigned forms,
levels, eligible working time, and Shrine storage, equally online and offline.

On a new capture grant, retain the captured form's metadata ID and initialize `level = 1`, `xp = 0`,
and no pending earned XP. Do not derive starting level from that form's evolution threshold.
Use these defaults only when creating the newly awarded owned instance; repeated award requests,
reconnect, character reset, evolution, and migrations must not reinitialize existing progression.
Captured launch Stage 2 forms use their own next-evolution requirement, while launch Stage 3 forms continue
earning levels under the normal cap without another evolution target.

Validate that enabled launch Equipment is limited to the wooden Sword & Shield and six matching
elemental sets. Enabled recipes produce one Stage 1 set. New crafting, Shop offers,
and rewards must not introduce Stage 2 or later Equipment or depend on Equipment upgrades. Apply
these acquisition restrictions to new requests; preserve existing owned Equipment records and
resolve recorded Crafting Jobs under their original receipts.

Each Stage 1 Equipment type must have all six supported element variants and matching fixed recipes.
Recipe results must reference a finish supported by that Equipment definition; all Stage 1 variants
resolve that type's same base gameplay values. Each sword variant references exactly its approved
elemental effect, while wooden starter gear and all Shields have none. Validate effect magnitudes
and durations against the GDD's starting values, finite positive timing parameters, matching
elements, first-effect-wins behavior and Dark's capped Shield restoration. Crafted and
Featured copies resolve identical effects. Each enabled named item or variant must resolve one
valid configured rarity: Common for the wooden starter definitions and Rare for all six first-crafted
variants of each launch Equipment type. Epic, Legendary, and Mythical Equipment are excluded from new
launch acquisitions; preserve existing owned records. These are catalogue assignments, not a generic
stage-to-rarity formula. Crafting grants take the named item from the recipe's result references;
there is no separate rarity selection or roll. Existing plain Equipment and legacy recipes may omit
the finish ID for compatibility; this does not enable additional plain recipes for launch.

Validate Shop offers against the same launch catalogue: all six normal Materials remain listed and
every Featured item is an existing craftable Stage 1 Sword & Shield variant with its fixed recipe.
Validate a positive refresh interval, coherent period/offer references, and positive finite whole
stock quantities and Gold prices. Each Material's unit buy price must exceed its unit sell price.
For every enabled Equipment recipe, total output resale value must be below the cost of buying its
Material inputs plus its Gold cost. Each Featured price must exceed that purchased-input crafting
cost for the same output quantity, and exceed the output's resale value. Validate these inequalities
together when changing recipes, buy prices, or sell values; a stock limit is not a substitute for valid prices.
Check the configured Material allowances and prices make buying missing inputs a usable alternative,
while preserving the GDD's first-craft route after purchasing the initial building Materials.
Each hourly Material allowance covers one Shrine build or one matching set. Rotate one Featured set per player
through Fire → Water → Earth → Air → Light → Dark over six hours. Verify that offers and stock
survive server changes. A recipe costs 100 Gold plus 10 matching Materials, giving a total cost of
200 Gold with purchased inputs. The Featured price is 300 Gold and the resale value is 50 Gold.
Changing recipe quantities requires rechecking the corresponding allowance and Equipment price.

Reference validation is insufficient for progression. Check cost/unlock dependencies against the
GDD's [Shrine and recovery rules](GDD.md#shrine-rules): required Materials must be obtainable through
already available Shrines or approved Shop stock before their cost is charged, and required inputs must
fit the Inventory capacity reachable before the relevant upgrade. Reserved Equipment output must fit
alongside items the player cannot sell. A full launch Mythling inventory must have a valid
space-recovery action. Initial spawn countdowns must allow an uninterrupted configured capture before
overtime is needed, including the initial 60-second Epic capture. Verify these paths with actual
launch configuration; valid IDs alone do not make them reachable.

Verify all six level-1 builds and rebuilds require ten matching normal Materials. Starting
Gold must buy that quantity from a fresh Shop allowance without selling the first capture.
Validate one starting slot and one additional slot per Gold purchase within the current stage.
After unlocking slot 2, verify that slot 3 stays hidden and the server refuses another purchase.
Validate initial access to one permanent Station outside the Shrine-only build slots. Equipment
recipes retain their Gold/Material costs. Check the first craft and evolution against the GDD's
[early progression targets](GDD.md#early-progression-targets) using
one Shrine and the included Station, with no Station purchase cost. After unlocking slot 2,
verify the Station remains usable with both slots occupied.
Repeat this route for each first-Shrine element and its corresponding Stage 1 variant recipe;
no route may require a second element's Material to reach that first craft.
Baseline timing must work without rare captures. Derive the first
evolution target from the shared activity XP rate and that Mythling's eligible working time across
sessions; full-storage and unassigned intervals do not contribute.
At the Common base rate, ten recipe Materials take 50 minutes of eligible work. Distinguish
time since joining from eligible production time and ingredient readiness from job completion.
Each Equipment craft adds 60 seconds after its start. Shop inputs can shorten acquisition time but
cannot substitute for validating each Shrine's independent route. Keep the roughly 30-minute
first-evolution work target independent of this lower Material throughput.

Validate all upgrade recipes against the GDD's [upgrade saving targets](GDD.md#upgrade-saving-targets),
including a first Shrine upgrade taking days. Inventory upgrades use equal quantities of
all six normal Materials. Shrine upgrades retain matching-element inputs. Required inputs must be reachable
with pre-purchase Shrine slots, realistic limited Shop stock, and pre-purchase Material capacity.
Do not use the capacity being purchased to justify fitting its own costs. Pacing calculations must
account for Materials retained for payment instead of treating them as simultaneous Gold-sale income.
Initialize the level-1-to-2 Shrine price at 1,000 Gold plus 400 matching normal Materials for all
six elements, following the GDD's initial economy values. The starting Material Inventory must
hold this payment without a capacity upgrade. Collect and accumulate it across Shrine visits;
do not raise the level-1 Shrine's 300 storage or spend uncollected output to make the recipe fit.
Initialize the level-2-to-3 Shrine price at 21,000 Gold plus 1,000 matching normal Materials for
all six elements. At 100 per stack the payments require four and ten slots respectively, both within
the 12-slot starting Material Inventory when that space is available. Level-2 Shrine storage
remains 1,200. Validate each Inventory-capacity upgrade's own costs against the capacity available
before that purchase, including crafting reservations. The Material category's first and final
upgrades must fit 12 and 24 Material slots respectively; Mythling and Equipment upgrade costs must
fit Material capacity reachable beforehand. Round required stack slots up separately for every Material ID.
A single full level-3 Shrine needs 36 free slots. Six require 216. Verify partial collection
across all bag tiers and account for existing stock and reservations. The quantity picker sends
the explicit whole quantity selected by the player, including when they choose Max.
Recheck availability server-side and reject a stale selection without silently reducing it.
Keep the current Max behavior for requests without a quantity.
Validate the other categories' initial limits, both +12 grants, and
independent maximums against the GDD's [Inventory limits](GDD.md#inventory-capacity-and-overflow).
Verify the [Base expansion prices](#atomic-base-expansion-command) without any Materials.
Test retained larger layouts separately. At 100 per stack, the two Inventory upgrades per category
occupy 6 and 12 slots before accounting for other holdings and reservations.
Validate every required Material ID and quantity. An equal
total quantity of substituted elements is not a valid payment. Purchases do not require owning
the matching Shrines. Test missing-element acquisition at the existing 10-per-refresh allowance,
including duplicate-element Base layouts, without scaling Shop stock or requiring dismantling.
Only Inventory upgrades depend on missing-element Shop allowances.
Preserve existing paid upgrades through cost changes without retroactive charges.

Luck, Passive Traits, potion activation, buff stacking and Station upgrades remain deferred.
Launch validation must accept records without Luck or a Trait.

### Arena spawn selection and lifetime policy

Private `MythlingSpawnService/SpawnSelection.Build(forms, weights)` compiles a detached, recursively
frozen pool from the catalogue's explicit rarity metadata. It requires nonempty form IDs, plain
definition records, positive finite weights with exact group coverage, and a safe strictly increasing
total. A missing or extra weighted rarity, empty pool, zero/invalid weight, or unsafe accumulation
rejects instead of silently renormalizing the remaining content. Alphabetically sorted rarity names
and form IDs make intervals deterministic; no property is inferred from an ID, stage, or model.

`Choose(pool, rarityRoll, formRoll)` takes independent normalized rolls from zero through one,
chooses a weighted rarity and then a uniform form within that rarity, and returns only the selected
form ID. Internal intervals are half-open; the exact upper endpoint selects the final interval.
Invalid rolls return no selection. The six complete launch chains give one form of each element
per rarity, so uniform forms provide equal element probabilities. No rarity is rolled onto an
owned instance, no fixed Arena quota is imposed, and repeated forms remain possible.

`Configurations.MythlingSpawns.rarityWeights` holds the initial Common/Rare/Epic 75/20/5 weights;
the separate `prototypeRarityWeights` contains only Common. Unknown or duplicate live IDs fail startup.
The service validates both catalogues with the same compiler during Init and delegates its actual
picker to `Choose` using the prototype pool until approved assets are bound. No canonical names,
models, radius, or prototype substitutions are invented. `SpawnPopulation.QueueDeficits` invokes
the picker once per initial/replacement attempt and retains its result across placement retries.
Simultaneous deficits have independent selections/deadlines; overtime does not release capacity.

Private `SpawnLifetimeUtil.Resolve(formId, rarity, captureProgressPerSecond, tuning)` validates
the shared lifetime maps and the selected form's capture duration. Every enabled rarity requires
a positive finite default, even when that form has an override. A present override replaces the
default; malformed or nonpositive overrides never fall back. All configured keys/values are checked,
including currently unselected entries; well-formed override IDs may span the separate catalogues.
The retained `defaultExpireSeconds` field cannot substitute for a missing rarity default. Effective
lifetime must safely exceed `100 / captureProgressPerSecond` on the existing percentage scale.
This establishes positive arrival slack, not sufficient travel time on an authored map.

`Validate(forms, tuning, rateField)` runs for canonical `captureProgressPerSecond` and retained
prototype `fillRate` before startup. The service also resolves before each placement attempt and
again when the contest becomes capturable, using that contest's recorded rarity and capture rate.
`GetDeadline` rejects nonfinite/unsafe start times or sums and durations lost to clock precision.
Initial activation prepares every deadline after full prefill with one shared start time, opening
none if any is invalid. Failed initial activation retains the selected forms for retry and reports
`RefillFailed`; replacements validate before consuming capacity and retain their pending selection
on failure. Each replacement starts at its own activation. Existing runtime
`startedAt`, `lifetimeSeconds`, and `expireAt` stay fixed through later configuration changes and
overtime. No lifetime or copied rate is added to owned records. Initial-config tests check all 18
240-second lifetimes without overrides; validators still permit future valid per-form tuning.

Deterministic policy/population/grant tests and disposable service tests verify the selection,
validation, and activation boundaries, not live roster activation, map arrival, eight-player
refill performance, or durable capture delivery. Approved model/radius bindings and those live
checks remain release requirements. No GUI or authored asset is changed by this policy integration.

### Mythling availability

`ServerScriptService.Shared.MythlingAvailability` resolves the exact regular template for each
canonical form. It requires `launchEnabled = true` in `Configurations.Mythlings`, a name and
description, matching rarity, portrait and asset references, and a cloneable Studio rig with
the configured mesh, a root bone, regular surface, AnimationController and matching Idle,
Walking and Happy clips. Verify texture IDs and playback in Studio before activation.
Game scripts cannot inspect the texture properties directly.

Inventory receives `availableMythlingForms`, a server-derived map of released IDs, including
unowned targets. A release applies to a single form. Evolution requires the source and its
direct target. Arena selection additionally requires roster membership in
`MythlingSpawns.prototypeFormIds`. Filter unavailable bindings before selection, omit empty
rarity groups and keep capture closed if no forms remain. Recheck the template at spawn.
Flarecrest is released for evolution from Sparcub only. The Arena roster still contains
the six Commons. Adding Flarecrest to wild encounters requires a separate roster change.

Apply the same rule to capture grants, Studio samples, sales, new Shrine assignments and
worker displays. Hide unavailable copies and their assignment locations from Inventory.
Preserve their saved ownership, capacity usage, assignments and earnings. The accounting
ledger always resolves the full catalogue. No availability flags are saved.

### Launch Mythling form catalogue

`Shared.Configurations.MythlingForms` is the read-only business catalogue for the 18 launch forms,
separate from the live prototype `Configurations.Mythlings`. Sparcub, Flarecrest, Plipole,
Spriglet, Fiffi, Glimpup and Mewisp share IDs across both catalogues. The prototype
definitions supply presentation and historical production metadata.
Canonical definitions own launch business values.
Per-entry `legacyPrototype` provenance keeps those paths distinct. Other form presentation decisions
remain open. Each key identifies one form:

| Element | Internal Stage 1 / Common | Internal Stage 2 / Rare | Internal Stage 3 / Epic |
| --- | --- | --- | --- |
| Fire | `mythling_0001` | `mythling_0002` | `mythling_0003` |
| Water | `mythling_0004` | `mythling_0005` | `mythling_0006` |
| Earth | `mythling_0007` | `mythling_0008` | `mythling_0009` |
| Air | `mythling_0010` | `mythling_0011` | `mythling_0012` |
| Light | `mythling_0013` | `mythling_0014` | `mythling_0015` |
| Dark | `mythling_0016` | `mythling_0017` | `mythling_0018` |

IDs use `mythling_` followed by a permanent positive identifier with at least four decimal digits,
zero-padded below 10,000. Continue with `mythling_10000` and beyond rather than truncating, renumbering,
or reusing IDs. The number encodes no element, rarity, evolution stage, ordering rule, or future
content limit; resolve those properties from metadata. Finalizing the same form's name or assets
retains its ID, while a distinct form receives a new ID. A form ID is separate from the unique owned-instance
ID of each captured copy. The saved `typeId` field retains its name. Salennu's explicit `dragon`
identity adaptation preserves owned-instance IDs and earned state; it does not activate canonical
production for retained prototype copies. Further adaptations must preserve the same guarantees.

Each form explicitly configures `element`, fixed `rarity`, internal `evolutionStage`,
`baseYieldPerHour`, `sale.gold`, `captureProgressPerSecond`, and `captureDecayPerSecond`.
The initial Common/Rare/Epic values are 12/18/32 Materials per hour and 25/100/300 Gold.
On the existing 100-point capture scale, progress rates are `100 / 20`, `100 / 35`, and `100 / 60`
per second respectively. Decay equals progress for each form. Sparcub (`mythling_0001`) links
to Flarecrest through `evolution = { targetFormId = "mythling_0002", requiredLevel = 30 }`.
The other five first forms require level 6. Each second form links to its final form at
level 40. Final forms have no `evolution` link, but still use the shared level cap.
These values belong to each explicit definition, not a runtime stage/rarity multiplier.
The shared spawn configuration retains 240-second rarity lifetimes and no overrides for these
IDs; the [spawn policy](#arena-spawn-selection-and-lifetime-policy) validates effective lifetimes
against their capture rates without activating the forms or copying rates into saves.

`ServerScriptService.Shared.MythlingCatalogUtil.ValidateLaunch(forms, levelCap)` runs from
`MainServer` before service startup. It checks the launch-specific cardinality, element/rarity/stage
coverage, complete same-element chains, safe configured values, capture-rate relationships, and
sale-price relationships. Valid tuning changes remain allowed; validation is not a hard-coded
copy of the initial numbers. This launch-catalogue contract does not narrow the generic accrual,
evolution, or sale reducers into a universal three-stage/rarity rule.

The catalogue is not passed into the prototype definition map in the live service context. Spawn
policy validation requires it directly; actual selection still uses the explicit prototype pool.
Only the configured subset of the prototype definitions can spawn.
The canonical
[capture-grant boundary](#canonical-capture-grant-boundary), Shrine commands, evolution, and sales
consume the relevant metadata directly. Capture grants retain the caught form with new-grant
progression defaults; evolution changes only the selected owned `typeId`, and sales remove only the
selected owned instance, through their protected transactions. Validation alone enables none of
these mutations. Activating the canonical live spawn pool and completing creative asset readiness
require separate increments; metadata and grant tests do not establish those features.

### Launch Material catalogue

`Shared.Configurations.Materials` defines the stable IDs `fire_material`, `water_material`,
`earth_material`, `air_material`, `light_material`, and `dark_material`, one per matching launch
element. Each has `launchEnabled = true`, `category = "material"`, its `element`, configured
`buyGold = 10` and `sellGold = 2`, and `stackLimit` derived from
`Shared.Configurations.Inventory.materialStackLimit` (initially 100). The key is the Material's
identity. Use the ID for lookups even if temporary names such as `Fire Material` change.
Each launch Material takes its thumbnail and GUI accent from the matching entry in
`Shared.Configurations.ElementVisuals`. This shared configuration owns the six Roblox Image IDs
and the five sRGB palette roles per element. Prototype Materials retain their separate artwork.
Each definition in `Shared.Configurations.Shrines` has a required `materialId` pointing to its
same-element launch Material. Future production, recipe, upgrade, Shop, and sale integrations must
use these shared references rather than inventing feature-specific IDs or copied prices.

`ServerScriptService.Shared.MaterialCatalogUtil.Validate(materials, shrines, stackLimit)` is a pure
validator called by `MainServer` before service startup. It requires one enabled normal Material
per launch element, valid same-element Shrine output references, positive safe-integer buy/sell
prices with buy greater than sell, and stack limits consistent with Inventory configuration.
Invalid catalogue metadata prevents service startup; validation does not grant items, charge Gold,
or implement production or trading. Deterministic tests cover the real catalogue and malformed
injected fixtures.

The prototype `essence`, `crystal`, and `shadow_dust` entries remain with `launchEnabled = false`
and retain their metadata for historical production references and owned quantities.
Catalogue validation itself supplies no save
migration, gameplay action, menu change, or Mythling-roster replacement. Canonical Shrine, upgrade,
[Material-disposal](#atomic-material-sale-and-discard-commands), crafting, and Shop commands
consume these references. Player-facing endpoints and menus remain separate integration work.

### Launch Equipment catalogue

`Shared.EquipmentReadiness.IsAvailable` checks the explicit `launchEnabled` flag on the
starter set or the exact elemental finish, then checks both authored models. The
`enabledElementalSets` table in `Configurations.Equipment` controls each finish independently.
Keep the full catalogue for validation, saved IDs and the hourly rotation. Filter player
views, Studio grants, and new transactions through the same availability rule. A hidden
Featured offer has no replacement and leaves `ShopView.featuredElement` absent.

Hidden copies and paid jobs retain their normal capacity reservations. Keep active jobs
cancellable with their original deadlines and refunds. Omit their item identity and hold
unavailable Inbox results until the set returns. Existing automatic delivery receipts keep
their original delivery behavior. Replaying a request still returns its original receipt.

The two inventory definitions in `Shared.Configurations.Equipment.definitions` are
`wooden_sword_shield` and `elemental_sword_shield`. Each links to a sword and shield in
`components`. Keep `wooden_sword`, `wooden_shield`, `elemental_sword`, and `elemental_shield` as
combat and preview definitions. The compatibility `profiles` map still exposes only the wooden
components. Server resolution and client input use exact mounted identities.
The crafted definitions share base gameplay by type, with swords retaining
the wooden sword's values and crafted Shields owning their configured charge capacity.

Each crafted definition has six named `finishes`, keyed `fire`, `water`, `earth`, `air`, `light`, and
`dark`. A finish owns its name, description, fixed rarity, element, optional thumbnail, and sword
effect reference—not independent gameplay overrides. Static rarity remains Common for the wooden
pair and Rare for the named crafted items. Stage is internal; no owned rarity, copied statistics,
new saved field, or automatic equip is introduced. Crafted model names/thumbnails remain explicitly
unbound until assets are approved; there is no implicit wooden-model substitution.

`Shared.EquipmentCatalog.Resolve(definitionId, finishId)` returns immutable derived item metadata
with its shared definition as `profile`, or nil for an unknown/invalid pair. Crafted definitions
require a valid finish; plain definitions reject unexpected finishes. The owning definition supplies
`sellGold` when sellable, while original starter protection remains an owned-instance rule.

`Configurations.EquipmentRecipes` contains six fixed matching-Material recipes, keyed by base
definition plus finish (for example `elemental_sword_shield_fire`). Each references the included Station,
Gold/Material costs, exact result IDs, quantity, and duration. `ElementalSwordEffects` owns the six
approved effect roles, descriptions, and tuning. The crafting lifecycle consumes recipes
and snapshots agreed promises; Shop grants retain the same definition/finish identity. CombatService
consumes effect metadata only after accepting an unblocked hit. Client attack/guard input resolves
the same named variants, while approved asset bindings and live verification remain separate. The
catalogue never rewrites owned records or infers missing
historical receipts from today's recipes.

`ServerScriptService.Shared.EquipmentCatalogUtil.ValidateLaunch` checks launch coverage, compatible
base profiles, finish/effect roles, references, safe recipe arithmetic, and resale relationships
before services start. Balance values remain configurable; real-catalogue tests assert the GDD's
initial tuning separately. Catalogue verification does not prove asset readiness, accepted-hit
effect behavior, connected-player integration, or durable persistence, and adds no GUI behavior.

## Player save data

The persistent player document stores lightweight, mutable player state. It references static
metadata by ID rather than duplicating names, descriptions, models, recipes, visual assets, or
immutable base statistics.

At minimum, the target document shape is:

```text
version
profile                 -- user/profile timestamps and approved flags only
currency.gold           -- uncapped mutable Gold balance
materials[materialId]   -- whole quantity only; stack rules come from Material metadata
inventoryUpgrades[tabId] -- purchased upgrade IDs/levels; derive capacity from configuration
shop                    -- current refresh period ID and purchased quantities by stable stock key
equipment[instanceId]   -- definitionId, optional finishId, isStarterGrant, unique mutable state
combatLoadout           -- optional primaryWeaponInstanceId for the whole set
mythlings[instanceId]   -- owned Mythling schema below
base                    -- build-slot upgrades, constructed Shrines, permanent Station record
productionClock         -- common lastAccruedAt/nextBatchAt; future recovery metadata below
craftingJobs[jobId]     -- scheduled jobs, Ready Inbox entries and bounded terminal history
discoveredRecipes[id]   -- true for successfully finished recipes
craftedConsumables[id]  -- collected potion totals by definition ID
unlocks                 -- approved progression/unlock flags
requestReceipts         -- bounded mutation IDs/results for duplicate-safe resolution
```

`shop` stores only mutable current-period usage. The implemented optional record is initialized
lazily by a successful purchase; a read returns an unused or refreshed virtual allowance without
writing the profile. Derive offers, prices, limits, and refresh times
from configuration. Reconnects restore usage before purchases are enabled; a new profile receives
an unused current-period allowance, and an existing profile advances only when the schedule reaches
a newer period. Keep completed purchase results in bounded `requestReceipts` independently of stock
rollover. Forward-only migrations preserve Gold, Inventory, upgrades, and any existing purchase usage.

`base` saves only player-specific state. Each built Shrine record contains a unique `id`, its static
`shrineId`, a unique `buildSlotId` within unlocked capacity, current level, whole `stored` output,
unfinished `progress`, unresolved batch `newWork`, and assigned Mythling instance IDs in
`workerIdsBySlot`. One profile-wide `productionClock.lastAccruedAt` and `nextBatchAt` schedule
all Shrines; do not save a copied cursor on each Shrine. Keep prior unfinished progress separate
from unresolved batch work so reconnects cannot replay it and worker changes cannot recalculate
work already earned. The required permanent Crafting Station record
contains a stable unique `id` and its static `craftingStationId`, independently of
Shrine build slots. Station levels are introduced with the future upgrade system. Structure
elements, Material output, capacities, slot grants, and Shrine build costs are resolved from metadata.

Initialize the permanent Station once per profile without charging currency or Materials. Base
allocation, reset, and reconnect reconstruct its world presentation from the same saved identity;
they must not create another Station or restart its job. Migrations reuse an existing Station
identity when present and preserve active-job links, promised result/finish, paid costs, deadline,
and reservations. Remove any legacy Station occupancy from the build-slot count without removing
Shrines or jobs. No separate purchased-Station flag or construction receipt is required at launch.

### Schema-8 Shrine slot unlocks

Schema 8 keeps the existing store, profile keys and `base.buildSlotUpgrades` field.
Zero upgrades now means only slot 1 is unlocked. Each additional unlock increments the count
by one. Derive stage capacity at load time from [the slot rules](#atomic-base-expansion-command).

For schemas 4–7, validate the former purchase count of zero through four and resolve the
Shrine layout using its original two free slots plus purchases. This includes the deterministic
assignment of unnumbered schema-4/5 Shrines. Then convert the saved count once.

- With no purchases and slot 2 empty, keep the count at zero.
- With no purchases and slot 2 occupied, record one unlock so the Shrine stays in place.
  Dismantling it later leaves slot 2 unlocked.
- With one through four purchases, add one to the count, even if every Shrine was dismantled.

Stage the conversion on a detached candidate. Only after all validation succeeds may
`ProfileSchema.Prepare` commit the new count and version. Preserve existing identities,
production, balances and receipts. A schema-8 reconnect uses the recorded count directly.

### Schema-7 Shrine accounting foundation

`ProfileSchema.Prepare(data, createStationId, now?)` adds the empty Shrine accounting foundation
within the configured namespace. Server time defaults to `os.time()` and may be injected for
deterministic tests. The schema-4/5 layout upgrades remain; schema-4–6 Shrine records with wholly
absent accounting receive `stored = 0`, `progress = 0`, `newWork = 0`, and `workerIdsBySlot = {}`.
The common clock is initialized once at preparation time with `lastAccruedAt = now` and
`nextBatchAt = now + Production.batchIntervalSeconds`, never from `lastLoginAt` or a prior feature's
cursor. Empty initialization grants no output or XP and introduces no pre-feature backfill.
`PlayerDataTemplate` contains no static production timestamps; load creates the clock.

Preparation preserves existing valid complete accounting and clocks, Station/Shrine identities,
and unrelated fields. Ambiguous partial accounting, invalid state, or existing Shrine accounting
without its clock is rejected without rewriting earned state. Schemas 7 and 8 require complete
accounting. Only a genuinely new empty template profile with its original
initialization sentinels may receive its first clock. Repeated preparation retains that clock.
`BaseService.BuildShrine` initializes the four empty accounting fields inside its existing
transaction without restarting or advancing the profile schedule.

The existing DataService persistence path owns these fields, and its explicit client projection
continues to omit the private Shrine accounting and root clock. This foundation creates no second
owned-Mythling/worker map and changes no Mythling progression or inactive Luck/Trait data. The
[draft adapter](#shrine-accounting-draft-adapter) now has on-demand settlement, atomic assignment,
collection, upgrade, dismantling, evolution, and sale callers. Automatic production lifecycle
settlement now uses the same adapter through the [profile hook](#automatic-shrine-production-lifecycle).
Preparation validates and preserves optional `lastOnlineCheckpointAt` and `offlineSince` hints.
Both may be absent. Ready, Checkpoint, and Release update them with their successful settlements.
Preparation itself neither initializes these hints nor awards work. Serialized-state tests do
not establish live durable-save behavior.

### Salennu identity compatibility

After all preparation validation succeeds, `ProfileSchema.Prepare` changes only saved entries whose
`typeId` is `dragon` to `mythling_0001` and sets `legacyPrototype = true`, independently of schema
version. Preserve entry/table identities, owned-instance dictionary keys, stand links, progression,
inactive Luck/Trait fields, production ledgers, Materials, currency, and every unrelated field.
Repeated preparation is idempotent, and rejected preparation installs no identity changes. Existing
canonical `mythling_0001` entries without the flag remain canonical. No namespace or schema-version
change, conversion to Shrine production, new earnings, or destructive saved-data cleanup is implied.

New Arena captures omit the flag even when their visual binding shares the same form ID as a
retained prototype. Only canonical entries are eligible for Shrine
operations. Shared Shrine accounting leaves flagged entries opaque and unchanged, failing closed
if one has a Shrine assignment or unresolved Shrine XP. The flag records how an owned entry
was acquired.

### One-time starter Equipment initialization

The recurring `PlayerDataTemplate` contains empty `equipment` and `combatLoadout` tables. Vendor
reconciliation therefore cannot recreate starter records or fill intentionally nil slot references.
After all schema/Base/production-clock validation succeeds, `ProfileSchema.Prepare` applies a
detached candidate from private `StarterEquipment.Stage`, preserving existing table identities.

Grant only clearly untouched data: all three profile timestamps/identity sentinels (`userId`,
`createdAt`, `lastLoginAt`) are zero; Gold equals configured starting Gold; Equipment, loadout,
Materials, Mythlings, jobs, stands, and Shrines are explicitly empty; purchased counts and transaction
revision are zero with no receipts. Missing bookkeeping or unknown retained fields makes this grant
ineligible, not grounds for erasing state or failing otherwise-valid schema preparation. A valid
pre-created permanent Station and zero-work clock may survive an interrupted initialization.
Existing profiles receive no repeat grant. Keep intentionally empty selections empty.

The grant creates `starter_wooden_sword` with definition `wooden_sword_shield`, marks it
`isStarterGrant = true`, and sets the primary reference to its instance ID. Retain server-owned
starter protection after unequip and reconnect. Character resets rebuild the saved selection.

After validation, [EquipmentMigration](../src/ServerScriptService/Shared/EquipmentMigration.lua)
converts recognized older component records once. Match finishes and starter status, retain
the sword ID for each pair, and keep unmatched or extended shield records as individual sets.
Favor the previous primary selection, then the shield or secondary selection. Translate absorbed
shield IDs to their surviving set ID. Unrecognized ownership remains intact. Existing paid jobs
preview and deliver the equivalent set while retaining their original receipt, instance IDs,
payment, reservations, and deadline. This conversion needs no new grant flag or storage namespace.

### Shrine assignments and retained ownership

The Shrine slot map is the sole persisted source of assignment. An owned Mythling may appear in at
most one slot across the Base. Build reverse lookup indexes from this map on load;
`assignedShrineId` and `assignedSlotId` may be derived for a client-safe view, but are not a second
saved authority. Validate ownership, matching elements, and valid slots before counting production.
Resolve invalid legacy links without deleting the owned Mythling. Assignment or removal settles
affected production and changes the slot map in one transaction.

Require explicit unassignment before assigning an already-working Mythling elsewhere. Assign only
to an empty unlocked slot; never move, swap, or replace workers as a side effect. Removal identifies
the selected Shrine, slot, and expected worker, rejecting a changed occupant instead of removing
someone else. Slot identities remain stable when another slot is emptied; do not compact the map.

Each owned Mythling occupies one Mythling slot whether assigned or unassigned. The initial 24-slot
capacity therefore supports 18 Shrine workers and six spares; assignment grants no extra capacity.
All launch Equipment remains in `equipment[instanceId]` and counts toward Equipment capacity whether
equipped or unequipped, including the protected starter set. Each copy occupies one of
the initial 12 Equipment slots. The deferred storage box adds no launch
container schema or transfer path.

For the Stage 1 contract, `finishId` is the saved element-variant reference; the player-facing term
is **element variant**. Save it beside the base `definitionId`; resolve the internal stage, element,
full item name, fixed rarity, colors, shared model/base statistics, and sword effect from metadata. Crafting receipts
retain the promised definition/finish IDs; do not duplicate static rarity in owned items or receipts.
Stage 2 and later upgrades are outside the MVP and require their own approved progression contract
rather than adding arbitrary base-stat overrides to Stage 1 finish metadata. The approved launch
sword effect reference is the only gameplay-specific addition to that variant metadata.
The server sets the variant from the crafting receipt or validated Shop offer and retains it through
equip/unequip, reset, and reconnect. It is fixed on that instance. Each acquired copy uses one
Equipment slot; UI grouping introduces neither stackable Equipment nor a separate
cosmetic-unlock inventory. Missing finish IDs retain the plain appearance of starter and existing
prototype Equipment without regranting items or changing `isStarterGrant`.

Material quantities are aggregated by metadata ID; occupied stack slots are derived from quantity
and configured stack size, rounding up separately per Material ID (initially 100 units per slot).
Capacity checks also account for active reservations and purchased
per-tab upgrades. Inventory upgrades persist as ownership/level state, never as copied static prices
or slot-grant definitions.

Use one shared server-side capacity calculation for collection, capture awards, purchases, and
crafting. Feature services supply their intended changes; they must not maintain independent copies
of stack/slot or reservation arithmetic. Likewise, online, offline, and pre-mutation production use
the same accrual path so collection timing cannot change how much work has already been earned.

Active jobs store the receipt fields and reservations defined in [crafting
transactions](#crafting-transactions). Those amounts, IDs, and timestamps preserve each agreed
result, refund, and timing across metadata changes. Resolved history must remain bounded.

The optional `discoveredRecipes` and `craftedConsumables` maps initialize on first use.
Legacy prototype Consumable and Hotbar fields stay intact and separate from collected potions.
Accessible progression through ordinary Arena captures uses existing Mythling
ownership, Material, and Gold state; it adds no separate participation balance or
fallback-progression record.

The owned collection is keyed by unique instance ID. New canonical capture entries use the existing
saved field names rather than introducing duplicate IDs or renaming older records:

```text
mythlings[instanceId]
typeId             -- current Mythling-form metadata ID
variantId          -- ordinary "regular" sentinel for canonical launch forms
level
xp                 -- progress toward the next level, retaining earned precision
pendingXp          -- earned credit, awarded on the common profile batch schedule
claimedAt          -- server-authored acquisition timestamp
legacyPrototype?   -- true only for retained prototype provenance; absent on canonical grants
```

Evolution updates `typeId` to the evolved form's metadata ID. The saved entry stays small while
the game resolves the current form's base Yield and other immutable data from metadata. Resolve
`evolutionStage` from the current form definition; do not duplicate it or the chain's static data in
the owned record. Mythling Stage 2/3 support is part of launch and is independent of the deferred
Equipment-upgrade system. New records need no Luck or Trait fields. Preserve any existing `luck`
and `traitId` values through saves, evolution, and migration as inactive legacy data; do not delete,
overwrite, reroll, display, or apply them during the MVP.

When migrating legacy production state, retain already stored Materials, awarded/pending XP,
unfinished progress, and recorded unresolved new work exactly once. These are earned state;
do not reverse an already settled bonus. A legacy `luckWeightedWork` value is not production work
and must never become an additional grant, chance, or multiplier under launch accounting. Retain
that legacy value inertly if present, without requiring it in new Shrine records. Advance production
only from the saved cursor with the deterministic launch rules; do not reroll or reprice earlier
work. Use an explicit forward-only migration before resuming accrual if a prototype schema needs
translation; do not infer a missing work quantity from its former Luck weight.

Pending XP is earned mutable credit, not a saved copy of the activity's rate. Keep it on the owned
Mythling so unassignment, moving, or Shrine dismantling cannot erase it. Clear it once awarded or
when that owned instance is retired; never transfer it to a replacement instance.

## Data ownership matrix

Equipment rarity belongs to the named item's static metadata. Owned records retain the IDs needed
to resolve it, without a separate rarity roll or saved copy of the static value.

| Game data | Metadata (static, version-controlled) | DataService player document (mutable) | Runtime-only server state |
| --- | --- | --- | --- |
| Mythling form | `mythlingId`, name, element, rarity, evolution stage, visuals, base Yield, shared acquisition defaults and progression curves, evolution target/level, Arena eligibility, capture tuning, optional spawn lifetime override, sell eligibility and fixed form Gold value | Owned instance ID, current `mythlingId`, level, XP with retained precision, acquisition data; inactive legacy Luck/Trait values only if already present | Spawned contest, occupancy/entry order, per-player capture meters, countdown/overtime state; reverse Shrine-assignment index |
| Shrine-work XP | Shared activity `baseXpPerSecond` | Pending earned credit on each owned Mythling; awarded XP stays on that instance; timing uses the common production clock | Per-worker eligible time and resolved activity rate |
| Luck and Passive Traits (future) | No required launch definitions; future update needs an approved design | Existing legacy `luck` and `traitId` retained unchanged; absent on new launch captures | None at launch |
| Material | `materialId`, element, display data, stack limit, fixed unit Gold sell/buy prices, crafting use | Quantity by `materialId` | World pickup/claim state, if introduced in an approved system |
| Equipment | Base definition ID, stage/type, category, model, Primary Weapon hands required, base gameplay values, sell eligibility/value, supported variant IDs/elements/item names/recolors/sword effect references, fixed rarity per named item | Owned instance ID, definition ID, optional finish ID referencing the Stage 1 variant, starter-grant identity, Combat Loadout references, approved unique mutable state | Equipped selection and variant presentation, cooldowns, Shield state |
| Gold | None beyond balance presentation/configuration | Uncapped `currency.gold` balance | None |
| Inventory capacity | Initial per-tab limits, stack rules, upgrade IDs, slot grants, Gold costs and fixed Material mixes, eligibility | Purchased per-tab upgrade IDs/levels | Derived occupied/available capacity, including job reservations |
| Shop | Refresh schedule, period/offer revisions, Material references and limits, Featured selection, Equipment references/prices/limits; Inventory-upgrade references | Current period ID and purchased quantities by stable stock key; bounded purchase results in mutation receipts | Current catalogue view, derived personal remaining stock and next refresh time |
| Base | Build-slot upgrades with Gold costs, slot grants/limits, Shrine eligibility, included Station definition/placement | Purchased build-slot upgrade state, constructed Shrine records, permanent Station record | Spawned Base model references and Shrine-only build-slot occupancy |
| Shrine | `shrineId`, element, output Material, `buildMaterialQuantity`, lore, levels 1–3, storage capacities, 1/2/3 assignment slots, upgrade costs | Instance ID, level, whole stored output, unfinished progress, unresolved batch new work, assigned Mythling IDs by slot | Current production resolution during accrual/collection |
| Production clock | Batch interval and approved accrual rules | One profile-wide `lastAccruedAt`/`nextBatchAt`, plus optional online checkpoint/offline-start bookkeeping initialized by Ready settlement | Active session/transition accounting |
| Crafting Station | `craftingStationId`, model, prompt path, offset, range, queue and Inbox limits | Stable permanent instance ID and definition ID | World presentation and current menu references |
| Recipe and Crafting Job | Recipe ID, fixed inputs, Gold cost, result kind, result IDs, quantity and duration | Recipe discoveries, job ID, Station ID, status, schedule, promised results, payments and output/refund reservations | Completion scheduling and Inbox selection |
| Crafted potions | Potion ID, element, name, rarity, lore and effect preview | Collected quantities by potion ID | Inventory presentation |
| Arena spawn rules | Rarity-weighted pool, capturable-population target, refill window, positions, rarity-default lifetimes and optional named-form overrides, capture rates | None | Capturable Mythlings and Capture Rings including start/expiry timestamps and overtime, initial-population readiness, pending replenishment |
| Player combat | Equipment/effect tuning and animation/VFX references | Equipment ownership and Combat Loadout | Shield strength, hit sequence/recent hit IDs, immunity, cooldowns, active Shield, knockback, active/pending negative effect and deadlines, Earth recovery deadline |
| Mutation resolution | Request validation and retention rules | Bounded request IDs and recorded results | Per-profile serialization and pending save tracking |

The server validates every client request that changes inventory, currency, Equipment, production,
or capture. Persistence must use bounded document sizes, retry handling, periodic saves, safe
failure behavior, and forward-only schema migrations. Reconciliation only supplies missing defaults;
it does not migrate renamed fields or reinterpret old records. Use the [transaction and save
guarantees](#transaction-and-save-guarantees) for atomicity and durability.

## UI composition and ownership

Production GUI is Rojo-owned and composed under one Fusion-managed application lifetime. Screens may
use scoped Fusion composition or focused imperative component factories such as
`UI/Components/Panel`; both must register cleanup with the owning scope. Studio is a preview and
runtime-testing surface, not the source of truth for application UI. `UIController` owns one Fusion
scope and mounts one `UI/App` root after client state/network initialization.

### ScreenGui roots

- Create production `ScreenGui` roots from `StarterPlayerScripts.UI.Screens` and parent them
  directly to the local player's `PlayerGui` from the single `UI/App` composition root.
- Use stable `PascalCase` names for semantic instances such as `MainPanel`, `ItemList`, and
  `CloseButton`; code must not depend on incidental decorative wrappers.
- Set root lifecycle properties explicitly, including `ResetOnSpawn`, `DisplayOrder`, inset
  behavior, and `ZIndexBehavior`.
- Interactive application panels use `CoreUISafeInsets`, device-safe clipping, and no legacy
  fullscreen-extension transform. The persistent HUD may use a full-screen canvas only for
  deliberately top-bar-aligned chrome.
- Do not create a controller per visual widget. Add a component when it has a reusable visual
  contract; otherwise keep the element inside its owning screen.

### Visual ownership

- Define frames, labels, buttons, constraints, layouts, padding, fonts, gradients, strokes, corners,
  responsive layout, and selection navigation in repository-owned UI modules.
- Keep component-specific visual properties with the component. Put only genuinely shared colors,
  spacing, typography, responsive metrics, layer values, and animation durations in `UI/Theme.lua`.
- Use Studio to inspect and tune the runtime result. Any accepted visual change must be made in Rojo
  source so a clean build reproduces it.

### Behavior ownership

- Keep feature input and domain behavior in bootstrapped modules under
  `StarterPlayerScripts.Controllers`. Keep visual composition in `UI/Screens` and reusable
  presentation in `UI/Components`.
- A controller captures shared dependencies through `Init(context)`, resolves required UI
  descendants and subscribes to state/domain events in `Start()`, and releases every owned
  connection or task in `Stop()`.
- Controllers must update views from `LocalData` or a server-confirmed domain event. Do not use
  polling loops, duplicate remote listeners, or UI properties as authoritative game state.
- `UIController` coordinates replication and the single Fusion scope. Focused feature controllers
  own domain interactions; they do not rebuild visual hierarchies. Avoid both a monolithic UI router
  and controller-per-widget fragmentation.
- Adapt `LocalData` keys into Fusion state through `UI/State`. Do not create a second client cache:
  the adapter subscribes to `OnStateChanged` and exposes only the reactive value needed by a screen
  or component.

Inventory equipment requests and Base interactions use controller-owned view sessions. A session
owns pending requests and refreshes, and invalidates their results when the screen closes, changes
selection, or is destroyed. Screens supply presentation callbacks and register session cleanup with
their Fusion scope. View-binding records are input props; their camelCase instance fields are not
public component handles.

`MenuState`, `ModalState`, and `ToastBus` share `UI/State/SubscriptionList`: callbacks run synchronously,
errors are isolated, each registration has an idempotent unsubscribe, and duplicate registrations are
independent. State subscriptions deliver an initial snapshot; event-only Toast subscriptions do not
replay. Listeners removed during dispatch are skipped, and listeners added during dispatch begin with
the next publication. Native `RBXScriptSignal` APIs retain Roblox connection semantics; callers own
their connections. `MainClient` stops controllers and the application scope before terminally
destroying the session-owned `LocalData` cache and its signal.

`UIController` owns the [HUD gamepad bindings](../src/StarterPlayer/StarterPlayerScripts/Controllers/HudGamepad.lua).
Menu shortcuts use `MenuState.Toggle`. The HUD reads the same actions for device-specific
button hints. A visible prompt sharing the Shop button disables that action until the last
matching prompt hides. The input context leaves native GUI navigation available.
Inventory, Shop and Manage Base use Roblox selection links and `GuiButton.Activated` for native
gamepad selection. Each screen handles Back only while it owns the active menu.
`HotbarController` owns the local slot selection and existing tool handling. Ignore D-pad
steps during menu transitions, UI navigation and text entry. Selection adds no saved
state, item grants or consumption.

### Reusable components

- Put declarative visual components under `StarterPlayerScripts.UI.Components`. Reserve
  `ReplicatedStorage.Assets.UI` for client-visible image, model, and effect assets rather than
  executable UI composition.
- Give each component a small props-and-callback contract. Components never read or mutate server
  data directly and never create their own authoritative state store.
- Store published image, font, sound, and animation IDs in metadata/configuration rather than
  scattering IDs through view controllers.

### Mythling thumbnails

- Inventory and detail views render the `thumbnail` declared by the current Mythling form; clients
  never receive cloned gameplay models solely for UI previews. Existing prototype `variants.regular`
  entries are legacy metadata to align with form definitions, not approval for launch cosmetic
  Mythling variants.
- Generate thumbnails during authoring from the canonical model in
  `ServerStorage.ServerAssets.Mythlings`, using consistent camera framing, lighting, background, and
  output dimensions.
- Upload the generated image as a Roblox Image asset and record its `rbxassetid://` value in
  `ReplicatedStorage.Shared.Configurations.Mythlings`. API keys and upload credentials remain
  outside the repository and are never available to runtime scripts.
- Adding a Mythling requires its server model, configuration entry, and thumbnail asset ID; it must
  not require changes to UI controllers or server services.

### Security and presentation boundary

- The client may present input feedback, pending states, and cosmetic prediction, but it may not
  grant currency/items, approve purchases or crafting, or mutate persistent data.
- The server validates every intent and replicates the confirmed result that drives the final UI
  state.
- Presentation, mobile safe-area behavior, touch targets, legibility, and accessibility follow [UI
  guidelines](UI_GUIDELINES.md). Technical ownership does not change the approved UI rules.

## Roblox Studio and Rojo ownership

Rojo and Studio are complementary, but a given instance must have one clear owner. Never edit the
same instance hierarchy independently in both places and expect Rojo to merge it safely.

### Keep in the Rojo repository

- All Luau source, bootstraps, services, controllers, utilities, types, tests, and vendored
  packages.
- The canonical Explorer hierarchy, instance classes, important properties, and all network
  definitions in `default.project.json`.
- Static metadata, balance values, feature configuration, schema versions, and player-data
  templates. Mutable player state never belongs in source files.
- All production application UI composition, components, responsive rules, state bindings, and
  behavior.
- Published asset IDs and their configuration. Keep editable source assets such as `.blend` files in
  the repository when practical; do not treat a published Roblox asset as the only source copy.
- Toolchain configuration, documentation, and migration notes.

### Author in Roblox Studio

- Terrain and large spatially authored map composition.
- Spawn placement, lighting composition, attachments, particle emitters, and other content whose
  authoring depends on the 3D viewport.
- Complex Roblox models, rigs, and animations. UI may be explored in Studio, but accepted
  application layouts are implemented in Fusion source rather than retained as Studio-only
  instances.
- Instance properties that cannot be represented safely or ergonomically through the current Rojo
  source format.

Studio-authored production content should still be backed up or exported into version control when
practical. Reusable models can be checked in as model artifacts; external art source files belong
in the separate asset workspace and need their own backup strategy. Published animations, sounds,
meshes, and images must have their asset IDs recorded in metadata.

Keep production runtime templates under `ServerStorage.ServerAssets`. Put inactive source templates,
place backups, and future Mythling models under `ServerStorage.Authoring`; runtime services must
never search that folder. Keep editor-only model data such as `InitialPoses` and `AnimSaves` under
`ServerStorage.Authoring.Mythlings.<ModelName>` so it is not cloned into the runtime world.
`ServerStorage.ServerAssets.RBX_ANIMSAVES` and `ServerStorage.RBX_ANIMSAVES` are retained in place
as Roblox Animation Clip Editor authoring data and are not production assets or legacy code.
The production mapping does not create `ServerStorage.Authoring` or `ReplicatedStorage.Assets.UI`
while those collections have no retained content. Add them to the mapping only when populated.
Obsolete map backups and source imports can be archived in the external asset workspace instead
of the live place; retain authoring collections only while they contain useful content.

### Environment model interiors

Use the following role folders inside each authored island, individual bridge, Arena structure,
and other substantial environment model. Create a folder only when it has content:

- `Visuals`: visible geometry, retaining imported model roots and reusable submodels intact.
- `Collision`: dedicated invisible collision parts. Existing visible meshes that also supply
  collision may stay in `Visuals`; moving a part into a folder never changes its physics settings.
- `Effects`: standalone effect carriers, beams, and ambient effect groups. Lights, emitters, and
  attachments that depend on visible geometry stay attached to that geometry under `Visuals`.
- `Markers`: invisible authored gameplay reference points.

Folders group roles; Models identify objects that can be moved as a unit. Apply this convention at
the environment model boundary, not recursively to every imported submodel or single-part prop.
Preserve model pivots, geometry transforms, attributes, tags, and effect attachment references when
reorganizing. Character rigs, Equipment, and runtime Base templates retain their own service
contracts rather than adopting the environment folder layout.

Base placement and nearby asset loading both use `World.BaseIslands.BaseIsland<N>.Collision.Grass`.
Preload nearby authored island assets and the assigned runtime Base separately.
The Arena's dedicated surfaces live under
`World.Arena.Collision`, with its imported geometry under `World.Arena.Visuals.RBX_Arena_Root`
and its floating foundation under `World.Arena.Visuals.FloatingIsland`. Its non-colliding gameplay
boundary is `World.Arena.Markers.Bounds`; `MainServer` passes that BasePart as
`context.Instances.Arena` so gameplay services continue using the same boundary geometry.

The eight Studio-authored `Arena.Visuals.Spectators00` through `Spectators07` models contain
anchored, non-colliding fans. Each fan streams as a unit. Keep its Tunic primary part, Head,
paired Sleeves and Pose attribute when editing. The Environment controller derives shoulders
from sleeve positions and keeps hats, hair and pennants attached during local gestures.
It samples visible fans facing the camera within 285 studs. The target density rises from
60% at rest to 100% during a win. Graphics quality caps movement at 32–80 fans across the Arena.
The client batches movement at 15 or 24 updates per second. Leaving view, streaming out,
stopping the controller or enabling Reduced Motion restores the authored poses.

ClaimService sets the `Contested` attribute on a wild Mythling while two or more eligible
players occupy its ring. This public flag contains no identities or meter values. The crowd
checks it and the existing `OVERTIME` state only on capture-ready models. Contests build
intensity over six seconds and overtime sustains a stronger reaction. Unblocked
`Combat.Impact` events prompt a short reaction near the hit. A `World.Spawned` claim
raises arms across the visible stands and takes priority over impacts. All reactions
respect the same graphics budget and Reduced Motion setting.

One client-owned `SoundService.ArenaCrowd` output mixes a murmur, a shared cheer loop
and a single victory recording. The mix fades beyond the Arena floor. Overlapping contests
use the strongest response and simultaneous wins share a roar. Audio continues under
Reduced Motion. The audience has no Humanoids, server animation loop or combat interactions.

### Runtime-only content

- Objects created for a live server session belong under `Workspace.Runtime` and must never be
  authored, persisted, or synced back through Rojo.
- Player save data belongs only in the server data framework. Do not store it in replicated
  Instances, attributes, source modules, or Studio mock objects.
- Temporary combat state, cooldowns, capture progress, active effects, and spawned encounters remain
  server-owned memory unless the data contract explicitly marks a client-safe projection.

For mixed Studio/Rojo parents such as `Workspace.World`, its mapped collection folders, and
`ServerStorage.ServerAssets`, use `$ignoreUnknownInstances` deliberately so Rojo preserves
Studio-authored children. Rojo owns the mapped container and source-backed descendants; Studio owns
only the explicitly documented unknown descendants.

Rojo owns `TextChatService.AdminCommand`, including its enabled `/admin` alias. The service preserves
other chat descendants with `$ignoreUnknownInstances` so Roblox's chat configuration and default
commands remain intact. `AdminCommandService` owns its server handler; island landing markers stay
with the Studio-authored environment models and are not generated or repositioned by Rojo.

`ReplicatedStorage.Network`, `ReplicatedStorage.Shared`, `ReplicatedStorage.Packages`,
`ServerScriptService`, and `StarterPlayerScripts` are strict Rojo-owned code boundaries. Unknown
descendants there are architectural drift and are removed by a clean sync; Studio-authored content
belongs only in the documented mixed-ownership containers.

The generated root `Packages/` directory maps to `ReplicatedStorage.Packages` and contains shared
Wally dependencies. Server-only vendored libraries stay under `src/ServerScriptService/Packages`;
server-only Jest dependencies map under `ServerStorage.Tests` only in the disposable
`test.project.json` build. See [dependencies](#dependencies).

## Dependencies

These facts are verified from repository manifests, lockfiles, source headers, and Rojo mappings:

| Dependency | Repository record | Ownership |
| --- | --- | --- |
| Rojo 7.7.0, Wally 0.3.2, Selene 0.31.0, StyLua 2.5.2, luau-lsp 1.70.0, wally-package-types 1.6.2 | [aftman.toml](../aftman.toml) | Development toolchain |
| Fusion 0.3.0 and Trove 1.8.0 | [wally.toml](../wally.toml), [wally.lock](../wally.lock) | Generated shared `Packages/` |
| Jest and JestGlobals 3.20.0 | [test manifest](../tests/wally.toml), [test lockfile](../tests/wally.lock) | Server-only test packages |
| ProfileStore | [vendored source](../src/ServerScriptService/Packages/ProfileStore.luau) | Server-only package; its header credits MAD STUDIO / loleris |

An exact upstream revision and local-change history for the vendored ProfileStore file are not
established here. Do not infer either from its credit header. Generated packages and built place
files are not hand-edited; use the installation and verification workflow in the
[README](../README.md).

## Implementation alignment

This is a bounded list of prototype differences verified against source on 2026-09-08. Update or
remove each item when the implementation is aligned; these notes do not authorize new gameplay.

| Area | Current source | Target contract / required alignment |
| --- | --- | --- |
| Player document | [PlayerDataTemplate](../src/ServerStorage/Databases/PlayerDataTemplate.lua) uses schema 8 with initial Gold, Inventory upgrades, transactions, crafting reservations, and Base ownership; recurring Equipment/loadout defaults are empty. [ProfileSchema](../src/ServerScriptService/Services/DataService/ProfileSchema.lua) stages one-time protected starter grants only for clearly untouched initialization state, preserves established/ambiguous data and chosen empty slots, and [converts v4–v7 slot counts once](#schema-8-shrine-slot-unlocks) after the existing layout and accounting checks. New Crafting Jobs add versioned receipts without reconstructing legacy payment history. | Add remaining atomic feature mutations and replace prototype form consumers separately. Schema preparation awards no work and does not prove durable persistence. The deliberate fresh namespace is not permission to reset subsequent progress, regrant missing items, or invent job payments. |
| Base foundation | [BaseState](../src/ServerScriptService/Shared/BaseState.lua) derives one free Shrine slot and a two-, four- or six-island layout from the saved unlock count. Load initializes one free, unique Station identity. [BaseRuntime](../src/ServerScriptService/Services/BaseService/BaseRuntime.lua) binds it to the existing authored `PB_CraftingStation_Root` model. `base.status`, allowlisted `base.shrines`, and world attributes expose presentation state, not purchase authority; crafting validates the saved Station identity. | Preserve archived stand assignments and earned work during future migrations. |
| Base expansion and build offers | `BaseService.GetBase` uses private [BaseView](../src/ServerScriptService/Services/BaseService/BaseView.lua) to return detached capacity, owned Shrine summaries, available build offers, and the next expansion quote or explicit maximum state. [BaseRequests](../src/ServerScriptService/Services/BaseService/BaseRequests.lua) admits GetBase/BuildShrine/ExpandBase; [BaseAccess](../src/ServerScriptService/Services/BaseService/BaseAccess.lua) checks fresh actions against the caller's live Base and configured anchor. Owning modules share read-only eligibility and revision-bound payments; ExpandBase preserves layout, accounting, Station identity, and reservations. | The Base Altar opens **Manage Base**. Verify authorization, sequential purchases, and reconnects with the [Studio checks](../README.md#base-request-and-proximity-review). |
| Shrine construction | [ShrineConstruction](../src/ServerScriptService/Services/BaseService/ShrineConstruction.lua), exposed through admitted `Network.Base.BuildShrine`, validates the selected slot and authored bindings before spending the configured ten matching Materials for a level-1 Shrine. Saved records contain identity, definition, slot, level, and empty `stored`/`progress`/`newWork`/`workerIdsBySlot` fields. Construction leaves the common clock unchanged; projection exposes only identity, definition, slot, and level. | [Base placement](#base-placement) supports Fire, Water, Earth and Air. Integrate each remaining elemental template and menu choice before release. Verify that selected and restored slots match. |
| Profile transactions and durability | [DataService](../src/ServerScriptService/Services/DataService/init.lua) supplies detached, non-yielding `Transact`/`Update` commits and bounded revision-bound receipts. [MutationPreparations](../src/ServerScriptService/Services/DataService/MutationPreparations.lua) resolves registered draft work before an admitted mutation with one shared timestamp and rollback boundary. [ProfileSettlements](../src/ServerScriptService/Services/DataService/ProfileSettlements.lua) runs Ready/Checkpoint/Release hooks before publication or finalization. `SaveNow` checkpoints before requesting ProfileStore's asynchronous save. | Base and loadout changes use transactions. Runtime success, an in-memory checkpoint, or `SaveNow == true` still does not prove durable persistence. Playtest real session/shutdown/save ordering. |
| Material catalogue | [Materials](../src/ReplicatedStorage/Shared/Configurations/Materials.lua) contains six launch-enabled element-based IDs, configured 10/2-Gold buy/sell prices, and the shared 100-unit stack limit. [Shrines](../src/ReplicatedStorage/Shared/Configurations/Shrines.lua) maps each output to its matching Material. [MaterialCatalogUtil](../src/ServerScriptService/Shared/MaterialCatalogUtil.lua) validates the catalogue before server services start. Prototype Material metadata remains with `launchEnabled = false`; prototype runtime paths are unchanged. | Final display names remain open. The six gemstone icons are shared across the UI. Canonical production, collection, construction, paid upgrades, Material sale/discard, Shop and crafting commands use these references. Metadata alone adds none of those actions. |
| Material sales and discard | `InventoryService.SellMaterial`/`DiscardMaterial` and their matching admitted Inventory endpoints delegate to private [MaterialDisposalCommand](../src/ServerScriptService/Services/InventoryService/MaterialDisposalCommand.lua). One revision-bound `DataService.Transact` validates the exact owned quantity and configured sale quote, removes only the selected owned amount, and grants sale Gold or zero for discard. Receipts prevent repeated removal/payment, and [GoldCreditUtil](../src/ServerScriptService/Shared/GoldCreditUtil.lua) protects recorded cancellation headroom. | Add player-facing confirmation and verify connected-player dispatch and durable retention separately. Only enabled normal Materials are eligible; valid over-capacity inventories can recover space. The command never consumes reservations or uncollected output; shared preparation may resolve due jobs atomically before it. |
| Inventory capacity | Server-shared [InventoryCapacity](../src/ServerScriptService/Shared/InventoryCapacity.lua) derives category limits, per-type 100-unit stacks, and active job reservations. `InventoryService.UpgradeCapacity` and its admitted Inventory endpoint delegate to [CapacityUpgradePurchase](../src/ServerScriptService/Services/InventoryService/CapacityUpgradePurchase.lua), atomically purchasing the selected category's next +12 slots with Gold and the fixed six-Material mix. [UpgradePaymentUtil](../src/ServerScriptService/Shared/UpgradePaymentUtil.lua) checks Inventory upgrade payments, including ingredient capacity before the grant and preserved refunds. | Add player-facing integration and validate connected-player dispatch/durable retention. Crafting consumes the same reservation accounting; capacity purchases themselves do not grant output or spend a reservation. No GUI, schema migration, Shop allowance use, or refresh reset is added. |
| Mythling form catalogue | [MythlingForms](../src/ReplicatedStorage/Shared/Configurations/MythlingForms.lua) defines 18 permanent neutral IDs, six complete launch chains, and explicit Yield, sale, capture, rarity, and evolution metadata. [MythlingCatalogUtil](../src/ServerScriptService/Shared/MythlingCatalogUtil.lua) validates the business catalogue; spawn initialization also compiles its configured 75/20/5 selection pool and validates every form's capture/lifetime policy. Canonical grants, Shrine commands, evolution, and sales consume these IDs. See [spawn selection and lifetime policy](#arena-spawn-selection-and-lifetime-policy). | Finalize creative names/concepts/assets and bind the live canonical pool separately. Validated asset-independent selection and lifetimes do not activate launch models or replace the active Sparcub, Plipole, Spriglet, Fiffi, Glimpup and Mewisp templates. No model/radius substitution or menu is supplied; ownership changes remain transactional. |
| Capture grants | Server-only `InventoryService.SaveWonMythling` retains its loaded Inventory-session gate and delegates to private [CaptureGrant](../src/ServerScriptService/Services/InventoryService/CaptureGrant.lua). It validates supported selection, generated identity/time, and capacity before granting the exact canonical form at level 1, XP 0, and pending XP 0 through `DataService.Update`. Only [released forms](#mythling-availability) qualify. Preserve existing prototype copies without issuing new ones. | ClaimService supplies contest-level award uniqueness; the grant is not a retryable client endpoint. Canonical model bindings and live spawn selection remain separate work; Salennu identity compatibility is documented above. Validate connected-player capture and durable saves; injected/serialized tests and asynchronous save requests do not establish them. No GUI, remote, or schema migration is added. |
| Mythling production | [ProductionLedger](../src/ServerScriptService/Shared/ProductionLedger.lua) supports legacy save migration. Canonical [ProfileProduction](../src/ServerScriptService/Services/ProductionService/ProfileProduction.lua) settles Ready/Checkpoint/Release through shared [ShrineAccounting](../src/ServerScriptService/Shared/ShrineAccounting.lua), with [ProfileCheckpoints](../src/ServerScriptService/Services/ProductionService/ProfileCheckpoints.lua) scheduling a checkpoint when the next whole Material is due and at the regular 30-second interval. Server-only `SettleShrines` and atomic assignment/collection/upgrade/dismantling/evolution/sale commands use the same accounting engine in their own transactions. | Integrate remaining features and player-facing views separately. Keep settlement and input changes in one draft. Preserve archived stand records and inactive Luck/Traits. The private clock and pending XP stay out of projection. Mock/serialized tests and asynchronous save requests do not establish live durable persistence; validate join/leave/shutdown and reconnect behavior in play. |
| Shrine management view | `BaseService.GetShrine` and its admitted Base endpoint use [ShrineView](../src/ServerScriptService/Services/BaseService/ShrineView.lua) and the shared read-only accounting snapshot to return detached worker slots/candidates, committed storage/progress, the next Material deadline, collection room, upgrade quotes, and dismantle eligibility. World access follows revision/request validation and precedes projection; the read never settles or saves. | The [Shrine menu](#shrine-menu) reads this view on open and refreshes it after actions and production checkpoints. Real actions settle and revalidate after the preview. Private work and XP ledgers stay on the server. |
| Shrine assignment | `BaseService.AssignShrineWorker`/`RemoveShrineWorker` and their admitted Base endpoints delegate to private [ShrineWorkers](../src/ServerScriptService/Services/BaseService/ShrineWorkers.lua). It uses [ShrineAssignments](../src/ServerScriptService/Services/BaseService/ShrineAssignments.lua) and the shared adapter to check fresh world access, settle, and mutate canonical state in one revision-bound transaction. Explicit unassignment, empty matching slots, stable slot identities, expected-worker checks, and duplicate-safe receipts are enforced. | The Shrine map targets an exact slot and owned copy for assignment and removal. Preserve legacy stand ownership and prevent double production. |
| Shrine collection | `ProductionService.CollectShrine` and its admitted Production endpoint delegate to private [ShrineCollector](../src/ServerScriptService/Services/ProductionService/ShrineCollector.lua), with a required production Base-access guard and separate configured twelve/four admission budget. [ShrineCollection](../src/ServerScriptService/Services/ProductionService/ShrineCollection.lua) and the shared storage bridge settle work/XP and commit the stored debit with the Inventory grant in one revision-bound transaction. Partial transfers retain excess and unfinished work; receipts prevent replayed grants. | The basin sends the exact amount selected in **Collect Materials**. Verify partial transfers with crafting reservations. Automatic settlement never requires proximity. |
| Shrine upgrades | `BaseService.UpgradeShrine` and its admitted Base endpoint delegate to private [ShrineUpgradePurchase](../src/ServerScriptService/Services/BaseService/ShrineUpgradePurchase.lua). It composes fresh access checks, [ShrineUpgrades](../src/ServerScriptService/Services/BaseService/ShrineUpgrades.lua), and the shared sequential-level bridge inside one revision-bound transaction, settling at the old capacity and committing collected Material/Gold payment and exactly the next level together. Real launch metadata owns prices, capacity, slots, and output IDs; quote-bound receipts prevent replayed charges. | The Shrine overview offers a confirmed sequential upgrade. Retain assignments, stored output, earned work and XP, and crafting reservations. |
| Shrine dismantling | `BaseService.DismantleShrine` and its admitted Base endpoint delegate to private [ShrineRemoval](../src/ServerScriptService/Services/BaseService/ShrineRemoval.lua). It composes fresh access checks, [ShrineDismantling](../src/ServerScriptService/Services/BaseService/ShrineDismantling.lua), and the shared removal bridge inside one revision-bound transaction, rejecting stored output on either route and assigned workers on individual Shrine requests. Base requests release workers on success. Unfinished work is discarded without erasing owned workers or pending XP; receipts bind instance, level and optional slot to protect replacements. A fresh success refreshes Base capacity and placement. Replay skips the refresh and profile reread. | Connect dismantling to individual Shrine menus. Remove only the confirmed model. Preserve purchased slots, surviving accounting, Station identity, and crafting reservations. No refund is granted. |
| Shrine world access | [ShrineAccess](../src/ServerScriptService/Services/BaseService/ShrineAccess.lua) resolves the saved Shrine `buildSlotId` to its own server-owned Base's unique `ShrineSlots/SlotN/ShrinePromptAttachment` binding, requiring an anchored slot part and living character within four studs. All six slots are supported, without prototype/model/client fallbacks. Fresh mutation guards run after receipt/revision admission and shared preparation, before feature clocks/accounting; committed retries skip world checks, preparation, and clocks/accounting. See [Shrine endpoints and world access](#shrine-request-endpoints-and-world-access). | The owner’s **Manage Shrine** prompt uses the permanent [Base slot bindings](#base-placement) for built Fire, Water, Earth and Air Shrines. Playtest connected-player access and durable saves separately. |
| Mythling evolution | `InventoryService.EvolveMythling` and its admitted Inventory endpoint delegate to private [MythlingEvolutionCommand](../src/ServerScriptService/Services/InventoryService/MythlingEvolutionCommand.lua). It composes [MythlingEvolution](../src/ServerScriptService/Services/InventoryService/MythlingEvolution.lua) with the shared form-change bridge and canonical launch links inside one revision-bound `DataService.Transact`. Old-form settlement, eligibility, selected `typeId`, and identity/form/target-bound receipts commit together. Assigned and consecutive eligible evolutions retain work, progression, inactive legacy fields, and batch timing. | Add player-facing integration separately and playtest connected-player dispatch and durable saves. No menu, acquisition grant, schema migration, or automatic lifecycle is added. Prototype capture remains separate. Pending XP stays private. |
| Mythling sales | `InventoryService.SellMythling` and its admitted Inventory endpoint delegate to private [MythlingSaleCommand](../src/ServerScriptService/Services/InventoryService/MythlingSaleCommand.lua). It composes [MythlingSales](../src/ServerScriptService/Services/InventoryService/MythlingSales.lua) and the shared worker-removal bridge with canonical sale definitions inside one revision-bound `DataService.Transact`. Unassignment and stale form/price checks protect the selected deletion and Gold grant; final-copy sales remain allowed. All earned Shrine work and surviving workers' XP are retained, while the sold instance's pending XP retires. | Add player-facing integration separately and playtest connected-player dispatch and durable saves. The legacy `DeleteMythling` endpoint returns nonmutating `UnsupportedAction` after admission, without unassignment or ownership access; it is not a sale API. Materials and crafting reservations remain unchanged. No menu, acquisition grant, or schema migration is added. |
| Equipment sales | `InventoryService.SellEquipment` and its admitted Inventory endpoint delegate to private [EquipmentSaleCommand](../src/ServerScriptService/Services/InventoryService/EquipmentSaleCommand.lua). One revision-bound transaction checks ownership, exact definition/finish/price, starter protection, and all hand references before removing the selected item and crediting configured Gold while preserving refund headroom. | Equipment asks for confirmation before selling an eligible unequipped item. Verify connected-player dispatch and durable retention separately. |
| Equipment catalogue | [Equipment](../src/ReplicatedStorage/Shared/Configurations/Equipment.lua) defines the wooden set and six named elemental sets through shared bases and explicit finishes. [EquipmentCatalog](../src/ReplicatedStorage/Shared/EquipmentCatalog.lua) resolves fixed item metadata by IDs; recipes/effects have separate static owners and startup validation. Crafting, Shop grants, server combat, and client attack/guard input use canonical definitions. Private [EquipmentSelection](../src/StarterPlayer/StarterPlayerScripts/Controllers/CombatController/EquipmentSelection.lua) binds predicted actions to exact replicated identities and mounted objects; preview/VFX consumers retain the compatibility map. | Bind approved assets separately; empty crafted model names cannot authorize combat and never select a wooden fallback. Live multiplayer and animation/replication behavior remain unverified. Inventory reads stats from the catalogue. |
| Atomic loadout | [LoadoutCommands](../src/ServerScriptService/Services/CombatService/LoadoutCommands.lua) implements revision-bound EquipEquipment/UnequipEquipment through the public CombatService API and matching canonical remotes. [LoadoutRequests](../src/ServerScriptService/Services/CombatService/LoadoutRequests.lua) shares admission across these routes, read-only GetLoadout, and legacy Equip; all three mutation routes share the configured cooldown. The legacy endpoint retains its snapshot response and server-generated request identity. [LoadoutUtil](../src/ServerScriptService/Services/CombatService/LoadoutUtil.lua) binds saved, mounted, guard, and swing identities to instance/definition/finish. Fresh changed commits retain the Shield strength fraction, action deadlines, and elemental effects; replay/no-op results skip runtime reconciliation. | Inventory equips one owned set and derives both mounts from the same ID. Verify live multiplayer transitions, resets and durable selections separately. Unbound crafted models remain unavailable for combat. |
| Crafting Jobs | [CraftingService](../src/ServerScriptService/Services/CraftingService/init.lua) supplies GetStation, StartJob, CancelJob and CollectItems. BaseService checks the live Station and prompt anchor. [CraftingJobs](../src/ServerScriptService/Services/CraftingService/CraftingJobs.lua) owns the queue, reservations, discoveries, Inbox and atomic delivery. | Verify connected-player interaction and durable retention separately. Preserve paid legacy auto-delivery and opaque reservations under the [receipt rules](#crafting-commands-and-receipts). |
| Shield strength and guard | [CombatService](../src/ServerScriptService/Services/CombatService/init.lua) owns guard phases, swing deadlines and charge publication. [CombatState](../src/ServerScriptService/Services/CombatService/CombatState.lua) tracks whole blocks and fractional recharge alongside Fire and guard transitions. Loadout changes preserve the remaining strength fraction and action deadlines. | Verify touch input and the segmented recovery ring in multiplayer. Crafted asset bindings and live elemental testing follow the MVP. |
| Elemental combat | [ElementalHits](../src/ServerScriptService/Services/CombatService/ElementalHits.lua) integrates the six configured effects after accepted-hit and block decisions. CombatState owns snapshotted deadlines, first-effect-wins occupancy, Earth landing/recovery state, and immediate Air/Light/Dark arithmetic. [EarthLanding](../src/ServerScriptService/Services/CombatService/EarthLanding.lua) supplies bounded server support observations; [MovementRestrictions](../src/ServerScriptService/Services/CombatService/MovementRestrictions.lua) composes current voluntary movement rules without changing forced motion or collisions. | Verify server-observed takeoff/landing, effect persistence, movement composition, and knockback and Shield strength in live multiplayer. Client effect presentation and approved crafted bindings remain separate; this implementation adds no GUI or asset activation. |
| Arena spawning | [MythlingSpawnService](../src/ServerScriptService/Services/MythlingSpawnService/init.lua) compiles detached canonical and prototype pools through [SpawnSelection](../src/ServerScriptService/Services/MythlingSpawnService/SpawnSelection.lua), with weighted rarity and uniform sorted forms. [SpawnLifetimeUtil](../src/ServerScriptService/Services/MythlingSpawnService/SpawnLifetimeUtil.lua) validates both catalogues' defaults/overrides, capture slack, and safe activation deadlines. Live selection draws uniformly from the six verified Common prototypes. The service prefills six before capture, retains each replacement selection across retries with a three-second deadline, and fixes lifetimes at activation; ClaimService owns expiry/overtime. See [policy details](#arena-spawn-selection-and-lifetime-policy). | Author approved model/radius bindings, activate the neutral launch IDs, and verify their configured 75%/20%/5% distribution and equal element chances in play. Deadline and headless selection validation do not establish asset readiness or sufficient map arrival time. Configure the published experience for eight players; the inspected development place still allows 60. Validate full-server refill and boundary clearance before release. |
| Capture meters | [ClaimService](../src/ServerScriptService/Services/ClaimService/init.lua) retains independent meters with equal-rate decay, finite-height membership, visit tie priority, capacity checks, reset cleanup, and ordered completion/expiry. Full inventories retain occupancy without progress. | Validate multiplayer displacement and tie cases on the authored map alongside the launch roster. Connect the server-only capacity purchase to its player-facing flow and complete the remaining progression loop separately. |
| Menus and deferred features | [UI screens](../src/StarterPlayer/StarterPlayerScripts/UI/Screens) include the Crafting Station and Inbox. Inventory shows crafted potions separately from Studio samples. | Follow [UI guidelines](UI_GUIDELINES.md) for Shrine terminology, four persistent Inventory tabs and jobs shown at their station. Only three categories have server capacity limits. Preserve saved prototype data and keep potion samples and Hotbar controls in Studio. |
| Shop | [ShopService](../src/ServerScriptService/Services/ShopService/init.lua) supplies the Shop's read-only catalogue and upgrade quotes. [ShopRequests](../src/ServerScriptService/Services/ShopService/ShopRequests.lua) checks callers and keeps refreshed quotes separate from recorded purchase results. A shared hourly schedule rotates the Featured set. The Material quantity dialog calls `BuyOffer`. | Verify purchase dispatch, refresh boundaries and durable retention. Featured and upgrade controls remain separate work. Future tuning must be deployed at a shared period boundary. |
| Feature endpoints and transactions | [default.project.json](../default.project.json) exposes typed Shop and Crafting endpoints, eight canonical Base routes including Shrine read/assignment/removal/upgrade/dismantling, separate Production.CollectShrine, six Inventory actions, and retryable Combat EquipEquipment/UnequipEquipment resolved by [RemoteUtil](../src/ServerScriptService/Infrastructure/RemoteUtil.lua). All eight Base routes share twelve/four admission; Production collection has its own twelve/four budget. Adapters admit genuine connected callers before protected work and forward unchanged requests/results to command owners; the retained delete endpoint never mutates. | Supply required authored access bindings and integrate GUI callers separately. Existing server commands and disposable endpoint tests do not by themselves establish positive connected-player dispatch or durable-save guarantees. Preserve bounded results without exposing private receipts, profiles, or extra loadout snapshots. |
| Authored gameplay assets | [MainServer](../src/ServerScriptService/MainServer.server.lua) requires authored `Workspace.World.Arena.Markers.Bounds`, Base Islands, and model templates that are not supplied by a clean source build. | Use the existing authored development place for gameplay checks. A successful Rojo build verifies source mappings, not asset completeness or playable readiness; see [README](../README.md#getting-started). |

`HUDGui`, `InventoryGui`, `ShopGui`, `BaseGui`, `HotbarGui`, `CombatActionGui`,
`ModalBackdropGui`, and `ToastGui` are current application-owned roots under `PlayerGui`.
The Shield ring belongs to `CombatActionGui`. `HotbarGui` remains a Studio prototype.
`StarterGui` remains intentionally empty and strictly Rojo-owned.
