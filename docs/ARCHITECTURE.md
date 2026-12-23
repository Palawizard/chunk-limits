# Architecture

## Overview

```text
core/                         pure Java 17, no Minecraft class, JUnit tests
versions/
  version-matrix.json         bands, loaders, Java and Gradle versions
  renames.json                classes Mojang renamed or moved, by the version that did it
  shared/                     build logic of every band, and the code written for the oldest version
  since-<mc>/                 files that a Minecraft version replaces or drops, for it and the next ones
  shared-<loader>/            code, resources and build logic of every band of one loader
  since-<mc>-<loader>/        the same as since-<mc>, for one loader
  <mc>-<loader>/              one standalone Gradle project per band and loader
testmod/join-bot/             headless vanilla client used by the smoke test
testmod/shared*/, since-*/    dev-only test mod (cqtest), in the same layers as versions/
scripts/                      build, smoke and check scripts (PowerShell 5.1 and 7)
```

### Source layers

`versions/shared/sources.gradle` picks the files of a band and writes them to its `build/generated` before the compilation (ADR-007). The layers come in this order, and a file of a later one replaces the file with the same path in an earlier one:

1. `shared`, written for Minecraft 1.20.1;
2. each `since-<mc>` from the oldest to the band's own version, never past it;
3. `shared-<loader>`;
4. each `since-<mc>-<loader>`, up to the band's own version;
5. `src/main` of the band's folder, for what a single band needs: today the `pack.mcmeta` and the `MushroomCowMixin` of 1.20.2 NeoForge.

A `removed.txt` in a `since` folder lists the files that version drops; a line that matches no file fails the build. `versions/renames.json` then replaces the names of the classes that Mojang renamed or moved, so a file that only changes by such a name has one copy. The mixin config is generated from the mixin classes that were picked, so none can be left out of it. `core/src/main/java` is compiled as it is.

To read the code of one band as it is compiled, build it and open `build/generated/`. An edit goes in the layer, not there.

`band.gradle` finds the band in `version-matrix.json` by its Minecraft version, takes from it the Java version to compile for and the Minecraft range the JAR declares, and generates `BandInfo`, the band id and loader, which the entrypoint logs.

## Packages

| Package | Where | Holds |
|---|---|---|
| `fr.palawi.chunklimits.core` | `core/` | logic with no Minecraft class: the mod identity and its log and command lines, the permission nodes |
| `fr.palawi.chunklimits.core.config` | `core/` | the config file and its small JSON reader and writer, copied from the maintainer's mod Chunk Pruner |
| `fr.palawi.chunklimits.core.rules` | `core/` | rules read from the config, their matching and its cache, the exemption model |
| `fr.palawi.chunklimits.core.count` | `core/` | chunk keys, tallies per chunk and rule, the counts of each dimension and the incidents they feed, palette count aggregation, recount schedule |
| `fr.palawi.chunklimits.core.incident` | `core/` | incidents and their registry |
| `fr.palawi.chunklimits.core.alert` | `core/` | the alert line model, its texts, and the cooldown and server-wide cap |
| `fr.palawi.chunklimits.core.action` | `core/` | the removal order, the action caps and the excess pass of one chunk and rule |
| `fr.palawi.chunklimits.core.marker` | `core/` | the marker sets sent to each player and their end tick |
| `fr.palawi.chunklimits.mc` | `versions/shared`, `versions/since-<mc>` | code that uses Minecraft classes: mod state, the server run's state and its counting (`LimitServer`, `ChunkScan`), staff alerts (`StaffAlerts`), the `/chunklimits` subcommands (`LimitCommands`), the permission check given by the loader, the target facts of blocks and entity types, `Game` (calls whose signature differs between Minecraft versions) |
| `fr.palawi.chunklimits.mixin` | every layer | mixins and accessor mixins, listed in the generated `chunklimits.mixins.json` |
| `fr.palawi.chunklimits.<loader>` | `versions/shared-<loader>`, `versions/since-<mc>-<loader>` | the loader entrypoint and its permission check |

## Startup and command

The loader builds the entrypoint (`ChunkLimitsNeoForge`, `ChunkLimitsForge`, `ChunkLimitsFabric`), which passes the mod version, the loader's config folder and its permission check to `ChunkLimitsMod` and logs `[chunklimits] loaded on <loader>, band <band>`. `CommandsMixin` injects at the end of the `Commands` constructor and registers `/chunklimits` on the dispatcher, the same way on every loader.

`MinecraftServerMixin` makes the server run's state, `LimitServer`, at the head of `MinecraftServer.loadLevel`, before any level loads a chunk: it reads the config with `Config.startup` (an error, a write failure of the defaults included, is logged and the defaults are used), builds the matchers, the incident registry and the recount schedule, ticks them at the head of `tickChildren` (which an empty server that is paused, from 1.21.2, does not run), and drops them at the end of `stopServer`. `ReloadableServerResourcesMixin` clears the matcher caches once the game has bound the registry tags again, which a datapack reload does. The hooks call `LimitServer` only on the server thread; a change made from another thread is fixed by the next recount.

## Game hooks

Checked by the hook spike on NeoForge 1.21.1 (2026-12-08): with `-Dchunklimits.hookTrace=true`, `HookTrace` logs the first time each hook fires, and the smoke test waits for every line. Every mixin injection is required (`defaultRequire: 1`), so a missing target stops the server at startup.

| Hook | Mixin and target | Fired in the spike by |
|---|---|---|
| Block change | `LevelChunkBlocksMixin`, return of `LevelChunk.setBlockState(BlockPos, BlockState, boolean)`, non-null old state on a server level | a block the game changed after startup (a mushroom becoming air), then `setblock` |
| Chunk load, unload | `LevelChunkMixin`, `LevelChunk.setLoaded(boolean)`: true once the chunk is full, false when it unloads, both on the server thread | spawn chunks at startup; `forceload remove` of a far area |
| Entity add, with its source | `PersistentEntitySectionManagerMixin`, return of `addEntity(EntityAccess, boolean loadedFromDisk)` when it returns true; source from `EntityAddTracker` (core), whose world generation and teleport marks are cleared at the head of `ServerLevel.tick` when a call ended with an exception | new: an item from `/give`; world generation: a pig of a generated chunk (`addWorldGenChunkEntities`); teleport: a cow sent to the Nether (`ServerLevelMixin`, `ServerLevel.addDuringTeleport`); disk: a minecart of a far area loaded again |
| Entity chunk change | `EntitySectionCallbackMixin`, `PersistentEntitySectionManager$Callback.onMove`, section key before and after | a cow walking over a chunk border near spawn |
| Entity removal | `EntitySectionCallbackMixin`, head of `Callback.onRemove(RemovalReason)` | `discarded` (the `/give` item), `unloaded_with_player` (the join bot leaving), `unloaded_to_chunk` (a horse of an unloaded chunk), `changed_dimension`, `killed` |
| Block placement from an item | `BlockItemMixin`, head of `BlockItem.place(BlockPlaceContext)` | the join bot placing stone (player), a dispenser placing a shulker box (no player) |
| Spawn egg | `SpawnEggItemMixin`, head of `SpawnEggItem.useOn(UseOnContext)` | the join bot using a cow spawn egg |

Facts seen in the spike: `/give` adds an item entity and discards it at once; players also reach the entity add and removal hooks (the counting skips them, `RULE-02`). On NeoForge, players join through `addEntityWithoutEvent`, which does not pass through `addEntity`.

The hooks are the same on every version. These mixins differ because the game or the loader does:

| From | Difference | Mixin |
|---|---|---|
| 1.20.1 | Commands run through `Commands.performCommand`, and datapack functions through `ServerFunctionManager.execute` without it | `CommandExecutionMixin` and `FunctionExecutionMixin`, which 1.20.2 has its own copy of as functions take arguments; from 1.20.3 the first covers both |
| 1.20.1 to 1.21.1, Forge; 1.20.2 only, NeoForge | The loader moves the body of `MushroomCow.shear`, which a dispenser calls, to its own `shearInternal`, which a player's shears reach through `onSheared` | `MushroomCowMixin` of `shared-forge` and of the 1.20.2 NeoForge band |
| 1.20.1 | Only mobs can be on a lead, and the saved lead is a tag of the mob | `MobLeashAccessor`; from 1.20.5 `Leads` asks `Mob.mayBeLeashed`, and from 1.21 the game's `Leashable` |
| 1.20.1 | The boat has its own `destroy`, which drops it but does not remove it | `BoatInvoker`; from 1.20.3 `VehicleEntityInvoker` |
| 1.20.3 | Trial spawners, behind an experiment until 1.21 | `TrialSpawnerMixin` |
| 1.21.2 | A sheared mooshroom goes through `convertTo`, as every other conversion | `MobMixin` covers it, no `MushroomCowMixin` |
| 1.21.5 | `LevelChunk.setBlockState` takes the update flags, an `int`, instead of a boolean | `LevelChunkBlocksMixin` of `since-1.21.5` |
| 1.21.6 | A dried ghast is removed, then its ghastling is added: a refusal would destroy the block | `DriedGhastBlockMixin`, which lets it through |
| 1.21.9 | A copper golem statue is removed, then its golem is added: the same | `WeatheringCopperGolemStatueBlockMixin` |
| 26.1 | The method that hatches an egg used on a mob of its type is static | `SpawnEggOffspringMixin` of `since-26.1` |
| 26.3 | No `BedItem` class: a bed is a plain `BlockItem`, which `BlockItemMixin` covers | no `BedItemMixin` |

The game has no public getter for the inventory of a horse (NeoForge adds one), so every band reads it through `AbstractHorseAccessor`, in `versions/shared`. On Fabric, players join through `addEntity`, like any entity.

## Rules

`RuleSet.read` turns the parsed `rules` list into `Rule` records; a rule's index in the list is its index everywhere else (tallies, incidents). A target is an id or a tag with its namespace, or a plain word naming a group of the rule's kind: a mob category for entity rules, `block_entities` for block rules. The band gives what the game knows about a block state or an entity type through `TargetFacts` (id, tag membership, group). `RuleMatcher` keeps, per block state or entity type, the indexes of the rules it matches, in a fastutil identity map; it is cleared on a datapack reload, and a config reload builds a new one. A rule's dimensions are checked by the caller, so one cache serves every dimension. `RuleSet.unknownTargets` lists the ids the game's registries do not hold and the tags no block or entity type carries (a typo, a mod not installed, a datapack disabled; the band asks the holders, since a registry keeps a tag that a datapack reload dropped): `LimitServer` logs them as a warning when it reads the config and again after each datapack reload, which may change the tags, and `status` and the `reload` answer name them, since such a target matches nothing; a dimension name is not checked, as the config is read before the levels exist. `Exemption` gives the first `RULE-02` reason an entity is left out; the band passes the facts and asks again at each recount and before each removal.

The matching tests run on `core/src/test/resources/target-facts-1.21.1-neoforge.json`: real ids, tags (nested tags resolved), mob categories and block entity holders of a few types, taken from the NeoForge 21.1.268 sources and data.

## Counting

`ChunkKeys` packs chunk coordinates like the game's `ChunkPos.asLong` (`CNT-05`, tested against values printed by the game). A `ChunkTallies` holds, for one dimension and one kind, a fastutil map from chunk key to an array of one count per rule plus their total: an update is a map lookup and a few array writes, and a chunk whose total falls to zero leaves the map. Block tallies are set when a chunk loads, from the game's per-section palette count summed by `PaletteCounts`, then follow every block change (old state minus one, new state plus one) and are dropped when the chunk unloads. Entity tallies follow adds, removals and chunk changes, so unloaded entities leave by their own removal. A count never goes below zero; the recount fixes any drift. `RecountSchedule` starts a pass every `recount.seconds` (or when the previous pass ends, if later) over the chunks loaded at its start, at most `recount.chunksPerTick` a tick.

The aggregation test runs on `core/src/test/resources/chunk-251-251-1.21.1.json`: the palette states and counts of every section of one chunk of the smoke test world, read from its region file.

`ChunkCounter` holds a `DimensionCounts` per dimension, which narrows the matcher's rule indexes to the rules that apply there (`Rule.appliesIn`; none in a dimension of `dimensions.ignored`) and gives each new count to the incident registry. In the band, `LimitServer` keeps the `DimensionCounts` of each level and feeds it from the game hooks:

- chunk load (`LevelChunk.setLoaded(true)`): block counts from `PalettedContainer.count` on each section whose palette may hold a matching state (`LevelChunkSection.maybeHas`); the registry hears of the load first;
- block change: the rules of the old and new states, and nothing more when both match the same rules (two cache lookups for most changes);
- entity add, chunk change and removal: each entity keeps, in a field added by `EntityMixin`, the rules and the chunk it was counted for, so its move or removal takes back exactly what its add gave, even after it was named or tamed. Exempt entities (`RULE-02`) are not counted.

Entities unload apart from their chunk: a chunk at the edge of the loaded area keeps its blocks and saves its entities. An entity that unloads therefore leaves the counts without telling the incidents, and a chunk load gives the incidents its block counts only, so an entity incident keeps the count measured while its entities were there and cannot close because they were saved. On NeoForge, entities added through `addEntityWithoutEvent` (players, and mods that skip the join event) are not seen at their add; the recount counts them.

The recount (`RecountSchedule`) goes over the loaded chunks of every level: blocks from the palettes again, and, when the chunk's entities are loaded (`ServerLevel.areEntitiesLoaded`), every entity of its entity sections, read through accessor mixins, with its exemption checked again and its field set again. A chunk whose counts differed is logged at debug level, then one line at the end of each pass. An incident opened without a position waits in `UnplacedIncidents` (core). When it opened at a chunk load or a recount, it gets the first block of its rule in that chunk, lowest section first, or the first entity counted for it (`CNT-04`). A lower count can also open one, after a reload that lowered a limit and before the recount reaches the chunk: it is placed the same way in its own chunk at the next tick, out of the removal hooks. Every opened and closed incident is logged with the console lines of `AlertMessages`.

Time is the ticks `LimitServer` counted while the game ran (`ServerTickRateManager.runsNormally`): `/tick freeze` stops the recount, the close countdowns and the alert windows with the game, and a reload keeps the count.

## Incidents and alerts

`IncidentRegistry` keeps the incidents of the server run. The band gives it each new count of a rule in a chunk (on change, at chunk load for every rule, at recount); the first count over the limit opens an incident, which the band completes with its main position. The open incidents are found by dimension, then by chunk key in a fastutil map, then by rule index, so a count at or under the limit with no open incident costs two lookups. An incident's close countdown starts when its count is at or under the limit, stops when it goes over again or when its chunk unloads, and closes the incident after `incidents.closeAfterSeconds`. From the unload until the band reports the chunk loaded again, the counts of its open incidents are ignored, so the entities leaving with the unload cannot close them. Past `incidents.keep` incidents, the oldest closed ones are dropped; an open incident is never dropped, since it still has to close and log its close.

`AlertMessages` builds the staff line as an `AlertLine` (parts with a colour, a click action and a hover text) that the band turns into a `Component` (`ChatComponents.of`, since the click and hover classes change between Minecraft versions), and the console lines. `AlertGate` decides which lines reach staff chat: the cooldown per dimension, chunk and rule name, which goes on over a reload, then the cap per 1200 ticks, whose overflow becomes one folded line when the window has room. An action line passes both, and takes a slot of the cap; when action lines keep the window full, the folded line goes out 1200 ticks after the first line it counts.

In the band, `LimitServer` logs each incident when it opens and closes, then hands a new incident to `StaffAlerts` with every rule over its limit in the chunk, for the hover. `StaffAlerts` asks the gate and sends the line to the online players who hold `chunklimits.alerts` and have not turned alerts off; each tick it sends the folded line when the gate gives one.

## Permissions

`Permission` (core) lists the nodes of `PERM-01` with the op level each falls back to: 2, and 3 for `command.reload`. The loader gives a `PermissionCheck` to `ChunkLimitsMod`. On NeoForge and Forge, `NeoForgePermissions` and `ForgePermissions` make one boolean `PermissionNode` per node, add them on `PermissionGatherEvent.Nodes`, whose default resolver is the op level, and ask `PermissionAPI.getPermission`, so a permission mod such as LuckPerms decides. On Fabric, `ChunkLimitsFabric` looks for the mod `fabric-permissions-api-v0`: when a permission mod brings it, `FabricPermissions` asks `Permissions.check` with the op level as the default, and the class is not loaded otherwise; without it, `PermissionCheck.OP_LEVELS` is the check (ADR-006).

## Commands

`LimitCommands` registers `/chunklimits` and its subcommands. The root needs one of the command nodes and answers the mod version; each subcommand needs its own node, asked through the loader's `PermissionCheck` for a player and through the node's op level for any other source (console, RCON, command block, command block minecart). Brigadier checks a node against the source the command started from, so `/execute as @e[type=cow] run chunklimits ...` is still decided by the player who typed it. The text of every answer is built in the core by `CommandLines`, as `AlertLine`s, so it is tested without a server. Over RCON, the game sticks the messages of an answer together; Forge and NeoForge end each with a line break, and `LimitCommands` does the same for its own lines on Fabric.

- `status`: mod version, whether the config file was read at startup or the defaults are in use and why, rule count, loaded chunks counted, open and kept incidents.
- `list [page]`: the kept incidents, newest first, 10 per page, each with its copyable position and a teleport button.
- `here`: the count and limit of each rule that applies in the chunk of the command source, highest ratio first.
- `top [rule]`: `TopChunks` keeps, over every loaded chunk, the highest ratio of count to limit per chunk (compared by cross multiplication, ties by count, a limit of 0 above any ratio) and gives the 10 highest. A chunk's button runs `/chunklimits tp <id>` when it has an open incident for that rule, otherwise the vanilla `/execute in <dimension> run tp @s` to the chunk centre, on top of the motion-blocking heightmap. That button needs the vanilla `execute` and `tp` permissions (op level 2), which a staff member given only the mod's nodes through a permission mod does not have.
- `tp <id>`: moves the player to the incident's main position, or to the centre of its chunk on top of the heightmap when it has none (`TeleportSpot`; the band reads the heightmap).
- `alerts on|off`: turns staff chat lines on or off for the player until the server stops.
- `show <id>`, `show off`: see Markers.
- `reload`: see the next section.

## Config reload

`LimitServer.reload` reads the file with `Config.startup`. On an error, the config in use stays and the error is logged and answered. Otherwise a new `LimitServer` is built from the previous one: a rule is known by its name, and a rule kept under the same name and kind keeps its open incidents and, if its targets did not change, its block counts where it still applies (`ChunkTallies.remapped`); with other targets its block counts start from zero until the recount pass reaches each chunk, and until then its open incidents keep their count and ignore the block changes, so their close countdown cannot start on the counts from zero. `IncidentRegistry.reloaded` moves its open incidents to the new rule index and limit; the open incidents of a rule gone or of another kind close and log their close, and so do those of a dimension the rule no longer counts in (left out of its `dimensions`, or ignored), which no count would reach any more. A kept incident's close countdown starts or stops against the new limit. The loaded chunks carry over, those of an ignored dimension included, so a dimension no longer ignored is counted by the recount pass that `RecountSchedule.passSoon` starts at the next tick. Entities are counted again at once, by the new state once it is in use: for each chunk that holds entity sections, every entity gets its rules and exemption under the new config and a field that names the new state (`DimensionCounts.entitiesCounted`), so their moves and removals go on being followed; a field naming an older state is ignored. Before the new state is built, the incidents still waiting for a position are announced, so none closes without its open line. The answer counts the incidents the reload closed and says when the file was missing and the defaults were written. Incident ids go on, the players with alerts off stay so, and the alert gate keeps its folded lines and the lines of the last minute (`AlertGate.reloaded`); its cooldowns per chunk and rule name go on under the new settings. The startup config error stays in `status`, followed by the error of the last failed reload.

## Refusals

Both refusals are off by default and read their switch from the config in use at each event. `LimitActions` holds what they keep between events for one config: `RefusalLog` (core) logs the first refusal of a dimension, chunk and rule at once and folds the next ones until the alert cooldown ends, then logs one line with their number; `PlayerNotices` (core) sends a player one action bar message every 2 s at most. A reload hands the folded lines of the old config to the new one, by rule name. Refusals never send a staff chat line and do not use the action budget.

New mobs (`DENY-01`): `PersistentEntitySectionManagerMixin` asks `Refusals` at the head of `addEntity` and makes it return false when the mob would put its chunk over an entity rule's limit; the game then drops the entity. `EntityAddTracker` (core) tells why the entity is added, from marks set around the calls that lead there: loaded from disk (the game's flag), world generation (`addWorldGenChunkEntities`), a teleport (`ServerLevel.addDuringTeleport`), a command (`CommandExecutionMixin`, around `Commands.executeCommandInContext`, which every command runs through since 1.20.3) or spared. Spared covers the adds where the game uses something up even when the add fails: a mob conversion (`MobMixin` around `convertTo`; `MushroomCowMixin`, `TadpoleMixin` and `LightningConversionMixin` for the sheared mooshroom, the grown tadpole and the pig or villager struck by lightning, which the game converts without `convertTo`, the mooshroom only before 1.21.2: the old mob is removed anyway), a built golem or wither (their blocks), allay duplication (the shard), a mob bucket (`MobBucketItemMixin`), a raider joining its wave (`RaidMixin`: the raid counts it before the add and would never end), a trial spawner's mob (`TrialSpawnerMixin`, in `versions/since-1.20.3`, around `spawnMob`: the spawner would count a refused mob as beaten), a ghastling that leaves its dried ghast and a copper golem freed from its statue (`DriedGhastBlockMixin`, `WeatheringCopperGolemStatueBlockMixin`: the block is already gone), a sniffer egg, turtle eggs and frogspawn that hatch (`SnifferEggBlockMixin`, `TurtleEggBlockMixin`, `FrogspawnBlockMixin`: the same), a bee that leaves its hive (`BeehiveBlockEntityMixin`: the hive gets the honey before the add, and tries again on each tick), the mount a player comes back with (`ServerLevelMixin`, around `addWithUUID`: the game saves it with the player) and a wandering trader with its llamas (`WanderingTraderSpawnerMixin`, around `spawn`: the llamas are leashed to the trader even when it is not added). All of these, the passengers of a vehicle let through, and every entity that is not a `Mob` are let through and counted. A refused mob is discarded as well, so its passengers get off before their own add, and game code that keeps it sees it gone; the ender dragon and the wither are never refused. A spawn egg is used up once its mob is made, even when the add fails, so `SpawnEggRefund` gives it back: `SpawnEggItemMixin` marks each use by a player on a block or a fluid, `SpawnEggOffspringMixin` its use on a mob of the egg's type, and `EntityTypeMixin` the use by a dispenser, and a refusal in between puts the egg back in the hand or the dispenser slot.

Player placements (`DENY-02`): `BlockItemMixin` reads the context at the head of `BlockItem.place` and asks `BlockRefusals` at the head of `placeBlock`, with the state about to be placed. `BedItemMixin` and `DoubleHighBlockItemMixin` ask first in their own `placeBlock`, which changes the world before `BlockItem`'s. The count is the chunk's, net of the block being replaced; only a `ServerPlayer` without `chunklimits.bypass` is refused, and not a fake player (one missing from the server's player list, as the players other mods make for their machines). A bed across a chunk border counts each half in its own chunk. On a refusal `placeBlock` returns false, so `BlockItem.place` fails before it uses the item; the player's menu sends all its slots again (`containerMenu.sendAllDataToRemote`), the placement position and its six neighbours are sent again so no ghost block stays, and the player gets the action bar message of `PlayerNotices`, the block named by its translation key.

## Removal

`RemovalOrder` picks what a removal pass takes from a chunk over a rule's limit: the counted targets sorted in removal order (entities by UUID; blocks highest y first, then x, then z), and the excess over the limit taken from the front of that order, so blocks go from the top, at most the number the pass may still remove. `ActionBudget` gives that number: what is left of the per-pass caps of each kind, within the removals allowed in the last 1200 ticks server-wide. Each removed block or entity is one action. `ExcessPass` (core) walks that order for one chunk and rule: it reads the count again before each removal, since one removal may take others with it (the other half of a door, the passengers of a vehicle), passes over a target that no longer counts or is never removed, and asks the budget each time. A removal is logged once done; one that leaves its target (a fluid source a block rule matches) or throws is logged as failed, still uses its action, and the pass goes on. One that throws after its target left the level (while dropping its loot) is logged as done, with the exception and a warning that part of what it held may be lost; a block still drops its loot, and when the exception left `LevelChunk.setBlockState` before the count hook, `Removals` finishes what the game skipped (the old block entity, the chunk's save flag, the client and neighbour updates) and applies the change to the count, so the pass does not break one more block. A linkage error is caught as well.

In the band, `Removals` runs from the server tick, so never during a chunk load or save. Every `actions.removeEntities.seconds`, a pass goes over the open incidents in id order whose rule's removal is on and whose chunk is loaded (with its entities, for an entity rule), and shares one budget. A chunk whose entities load from disk while it is over a limit waits in a set until the chunk and its entities are both loaded (`ServerLevel.areEntitiesLoaded`), then gets an entity pass of its own at that tick, so it does not wait for the next periodic pass; a periodic pass on the same tick shares its budget, and a reload keeps the chunks that wait. A block's loot is read first (its own item when the loot gives nothing, as for glass), then `Level.destroyBlock` removes it without its usual drops and `Block.popResource` drops that loot, which follows `doTileDrops`; a container drops its contents as it is removed. Entities go through `EntityDrops` (what differs between Minecraft versions is in small classes such as `VehicleDrops` and `Equipment`): what a chest boat or a container minecart holds, always, as in the game; when `doEntityDrops` is on, the inventory of a mob, the equipment whose drop chance is above 1 (picked up or given), what an armor stand holds, what an item frame holds (by its own drop chance, and never from a fixed frame), the block an enderman carries, and the entity itself as an item for vehicles, decorations and falling blocks (unless `DropItem` is off or `CancelDrop` on, as in the game); never a loot table nor experience. The ender dragon and the wither are never removed: they stay in the count, and a log line says why the chunk stays over. Each removal logs one line; each pass that acted on an incident sends staff one line with the number removed, through `AlertGate` like any action line, and logs when the action cap stopped it while the chunk stays over; a chunk the budget has no block removal left for is not scanned for blocks (entities are cheap to list, and a pass over them still says when the ender dragon or the wither keeps a chunk over). A target the pass failed to remove is kept per incident and passed over by the next passes, without using an action, until the incident closes. An entity named, tamed or leashed since the last recount is still in the count: the pass takes it out of the count when it meets it, so it does not remove another entity in its place.

## Markers

`/chunklimits show <id>` (`Markers`) sends the markers in packets to the player alone, so no other player, no save and no game rule sees them. It first answers without markers when the player is in another dimension than the incident, the incident's rule name is no longer in the config (a closed incident after a reload), its chunk is not loaded (with its entities, for an entity rule) or nothing in the chunk counts for the rule. Otherwise it takes the targets in removal order, at most `markers.maxPerShow`, and sends a glowing glass block display (gold glow, full brightness, 1.01 wide) around each block, or the outline of each entity (see below). A text display 2 blocks above the incident position (or the first target) shows the incident id, its rule and the count against the current limit. The displays are built with their constructor on the player's level and never added to it; their data is set through `Entity.load` from a tag, and the packets are the 11-argument `ClientboundAddEntityPacket`, then `ClientboundSetEntityDataPacket` with the non-default values. A text display gets an explicit `alignment`, since a missing key makes the client's decoder log an error.

`EntityGlow` outlines the entities of an entity rule. The client draws the outline on the entity, so it follows its moves. The player gets a `ClientboundSetEntityDataPacket` with the entity's shared flags and the glowing one added, and a team (`chunklimits.show`, on no server scoreboard) that makes the outline gold; an entity already in a team keeps it and glows in its colour. The game sends an entity's own flags when one of them changes and when the entity comes back into view, so the outline is sent again every 10 ticks. Its removal sends the entity's own flags and removes the team. Some clients draw no outline on a painting (seen in 26.3; up to 1.21.8 its render type has one).

`MarkerSets` (core) keeps, per player, the last set and the tick it ends, `markers.lifetimeSeconds` after the show. A new show replaces the previous set, `show off` removes it, and `LimitServer` expires the sets each tick; the player, when online, gets a `ClientboundRemoveEntitiesPacket` for the displays. Lifetimes run on the server's tick count, which goes on under `/tick freeze`, and the sets outlive a config reload. A player who changes dimension drops the displays on the client side; the later remove packet is harmless. One who leaves and comes back has a new client without the set, and gets nothing more for it.

## Configuration

`Config` reads `config/chunklimits.json`: each known key is checked (type and range) and an error names it, missing keys take their default, and `toJson` writes back the file's keys as they were, unknown ones included, plus the missing known keys. A missing `rules` key gives the starter rules (alert only); an empty list counts nothing. `Config.startup` writes the defaults when the file is absent (a link to a missing file is an error, not an absent file), and falls back to the defaults (every action off) with the error when the file cannot be read, cannot be written or has an error, without touching it. Defaults the SPEC leaves open: `recount.chunksPerTick` is 4.

## Performance and measurements

`scripts/perf-measure.ps1` measures `PERF-01` on the server that `scripts/prod-smoke.ps1` installed, copied to `build/perf`. It makes a reference world once, without the mod: the chunks 0 0 to 4 4, forced loaded, each with 64 hoppers and 60 cows in a barrier pen, mob spawning, daylight and weather cycles off, and a spawn chunk radius of 20, so a boot loads 1681 pregenerated chunks before its `Done` line. The mod runs on its default config, the starter rules: each scene chunk is at the farm animal limit (60) and over the hopper limit (48), so 25 incidents are open. Load time is the `Done (N s)` of a boot on a fresh copy of the world, 3 boots per mode taking turns; tick time is one boot per mode, 1 minute of warm-up, then 3 runs of 2 minutes, each the mean of `/neoforge tps` (Overall, a mean of the last 100 ticks) read every 5 s. Each result is the median run. The script refuses a band compiled for 1.21.9 or later, which no longer has the spawn chunk radius game rule of the scene.

| Date | Commit | Machine | Mean tick time without / with the mod | Area load time without / with the mod |
|---|---|---|---|---|
| 2026-12-08 | 038287f | Intel Core i7-13650HX (20 threads), heap 4 GB, OpenJDK 21.0.13, NeoForge 21.1.268 | 19.578 / 19.374 ms (-1.0 %; runs 19.578, 19.853, 19.385 / 19.374, 19.566, 19.350) | 1.705 / 1.726 s (+1.2 %; runs 1.693, 1.749, 1.705 / 1.721, 1.746, 1.726) |
| 2026-12-08 | 4a3624f | Intel Core i7-13650HX (20 threads), heap 4 GB, OpenJDK 21.0.13, NeoForge 21.1.268 | 19.290 / 19.556 ms (+1.4 %; runs 19.388, 19.290, 18.867 / 19.697, 19.556, 19.352) | 1.658 / 1.763 s (+6.3 %; runs 1.745, 1.658, 1.648 / 1.859, 1.763, 1.700) |
| 2026-12-08 | 88b3e73 | Intel Core i7-13650HX (20 threads), heap 4 GB, OpenJDK 21.0.13, NeoForge 21.1.268 | 20.366 / 19.923 ms (-2.2 %; runs 20.443, 20.366, 20.044 / 19.923, 19.997, 19.675) | 1.720 / 1.750 s (+1.7 %; runs 1.702, 1.720, 1.734 / 1.774, 1.724, 1.750) |
| 2026-12-10 | cfb23bc with uncommitted changes, every action on | Intel Core i7-13650HX (20 threads), heap 4 GB, OpenJDK 21.0.13, NeoForge 21.1.268, under another load (load average 4 to 10) | 28.313 / 31.092 ms (+9.8 %; runs 28.313, 28.910, 27.391 / 31.148, 31.092, 30.412) | 2.810 / 2.828 s (+0.6 %; runs 2.553, 2.810, 3.119 / 2.713, 3.435, 2.828) |
| 2026-12-14 | 3b86455, every action on | Intel Core i7-13650HX (20 threads), heap 4 GB, OpenJDK 21.0.13, NeoForge 21.1.268, Balanced power profile, no other load | 21.266 / 21.837 ms (+2.7 %; runs 21.266, 21.545, 21.082 / 22.009, 21.837, 20.964) | 1.807 / 1.903 s (+5.3 %; runs 1.807, 1.863, 1.784 / 1.931, 1.781, 1.903) |

The first three rows run the mod in notify mode. With `-Actions`, the mod runs the starter rules with every action on (refusals and both removals, their default budgets): its passes break the hoppers over the limit, 20 a minute, during the whole measurement (112 in the last row).

The notify-mode differences are under the `PERF-01` targets (5 % and 10 %). The runs of one mode spread over up to 0.5 ms of tick time and 0.16 s of load time, as large as most of the differences, so a single measurement does not tell them apart from noise.

The last row was measured while other servers ran on the machine: the tick time without the mod is 45 % above the earlier rows, and the +9.8 % with every action on is over the 5 % target. A JFR profile of the same scene right after (3 minutes, `settings=profile`, every action on) puts 2 of 8196 server thread samples (0.02 %) in a frame of the mod, against 0 of 8685 without the mod; the hopper ticks take 13.9 % of the samples with the mod and 15.6 % without. The mod's own code does not account for the difference.

The 2026-12-14 row repeats it on a quiet machine: with every action on, the mod is under both `PERF-01` targets, and its tick time runs overlap the runs without the mod.
