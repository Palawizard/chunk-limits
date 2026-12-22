<p align="center">
  <img src="docs/assets/logo.svg" alt="Chunk Limits" width="120" height="120">
</p>

# Chunk Limits

### Per-chunk limits on entities and blocks for Minecraft servers, with staff alerts

[![Minecraft](https://img.shields.io/badge/Minecraft-1.20.1%20%7C%201.21.1%20%7C%2026.1.2%20to%2026.3-62B47A?logo=minecraft&logoColor=white)](docs/SUPPORT.md)
[![Loader](https://img.shields.io/badge/Loader-Forge%20%7C%20NeoForge%20%7C%20Fabric-2d6a4f)](docs/SUPPORT.md)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

<p align="center">
  <img src="docs/assets/show.png" alt="Gold boxes on the cows of a chunk over its farm-animals limit, drawn by /chunklimits show" width="820">
</p>

Chunk Limits is a server-side Minecraft mod that limits entities and blocks per chunk, from mobs and item frames to hoppers and spawners. Farms and builds that pile hundreds of animals, hoppers or spawners into one chunk slow a server down. The mod counts entities and blocks per chunk against limits you set, and tells staff when a chunk goes over one, with the coordinates and a button that teleports them there.

By default it only reports. Refusing new mobs, refusing blocks placed by players, and removing the excess are separate actions that stay off until you turn them on in the config.

- Limits on entity types, entity tags, mob categories, blocks, block tags and every block with a block entity.
- One alert per chunk and rule, with `[Teleport]` and `[Show]` buttons; `[Show]` outlines what is counted, for the staff member who clicked only.
- Named, tamed and leashed entities, and entities carrying a player, are never counted or removed.
- Required on the server only. Vanilla clients join.
- Adds no blocks, items or registry entries. No dependencies beyond the loader, not even Fabric API on Fabric.

Paper and Spigot servers have plugins for this, such as ChunkSpawnerLimiter and Insights. Chunk Limits is a mod for modded servers. It is in beta, for Minecraft 26.1.2, 26.2 and 26.3 on Forge, NeoForge and Fabric, Minecraft 1.21.1 on NeoForge and Fabric, and Minecraft 1.20.1 on Forge and Fabric. The other versions from 1.20.2 to 1.21.11 are next.

## Installation

1. Download the JAR that matches your Minecraft version and loader from the [releases](https://github.com/Palawizard/chunk-limits/releases) (see [docs/SUPPORT.md](docs/SUPPORT.md)).
2. Put it in the server's `mods` folder.
3. Start the server. It writes `config/chunklimits.json` with the starter rules below.

## Starter rules

The config shipped with the mod only alerts. Change the limits, remove rules or add your own in `config/chunklimits.json`, then run `/chunklimits reload`.

| Rule | Counts | Limit per chunk |
|---|---|---|
| `hoppers` | `minecraft:hopper` | 48 |
| `spawners` | `minecraft:spawner` | 8 |
| `farm-animals` | cows, mooshrooms, sheep, pigs, chickens, goats, rabbits | 60 |
| `villagers` | `minecraft:villager` | 40 |
| `armor-stands` | `minecraft:armor_stand` | 32 |
| `item-frames` | item frames and glow item frames | 64 |
| `block-entities` | every block with a block entity | 1024 |

A rule looks like this:

```json
{"name": "hoppers", "kind": "blocks", "targets": ["minecraft:hopper"], "limit": 48}
```

`kind` is `entities` or `blocks`. Entity targets are entity type ids, entity type tags (`#minecraft:skeletons`) and mob categories (`monster`, `creature`, `ambient`, `axolotls`, `underground_water_creature`, `water_creature`, `water_ambient`, `misc`). Block targets are block ids, block tags and `block_entities`. An optional `dimensions` list limits a rule to some dimensions. A block or entity can match several rules, and each rule counts it. `/chunklimits status` names the ids and tags of the config that match nothing the game knows.

## Actions

Each action is off until you set its `enabled` to `true` under `actions` in the config.

| Action | What it does |
|---|---|
| `denyEntities` | Refuses a new mob that would put a chunk over an entity limit: natural spawns, spawners, breeding, spawn eggs (given back), dispensers and other mods. Mobs from commands, world generation, portals, conversions, buckets, raids and trial spawners are let through (full list in the SPEC). |
| `denyBlocks` | Refuses a block a player places over a block limit. The block stays in their hand and they see `Hopper limit reached in this chunk (48)` in the action bar. Players with `chunklimits.bypass` are never refused. |
| `removeEntities` | Every 60 s, and when a chunk loads, removes the entities over the limit. They drop what they carry, and vehicles, decorations and falling blocks drop as items. |
| `removeBlocks` | In the same pass, breaks the blocks over the limit, highest first, with their drops and contents. |

Removal is capped at 50 entities and 16 blocks a pass, and 20 actions a minute for the whole server. Removals are logged and reported to staff; refusals are only logged. The ender dragon and the wither are never refused or removed. Drops follow the `doEntityDrops` and `doTileDrops` game rules (`entity_drops` and `block_drops` on 26.x), except what a chest boat or a container minecart holds, which always drops.

Before you turn removal on, note that:

- It does not know who placed what. It breaks the highest blocks first and removes entities in a fixed order, so anyone who adds blocks or entities to a chunk can push someone else's over the limit. Turn on the matching refusal where there is one (vehicles and decorations are never refused), and name the entities you want to keep.
- A block whose loot is empty drops its own item, so a rule on spawners or other blocks players cannot get in survival can hand those items out.
- Machines from other mods: some only drop their inventory when a player breaks them, and lose it when the mod breaks them. Keep them out of your block rules while block removal is on.

## Commands

| Command | Does |
|---|---|
| `/chunklimits` | Shows the mod version |
| `/chunklimits status` | Config state, counts and open incidents |
| `/chunklimits list [page]` | Incidents, newest first, 10 a page |
| `/chunklimits here` | Every rule with its count and limit in your chunk |
| `/chunklimits top [rule]` | The 10 loaded chunks with the highest count against the limit, for one rule or all |
| `/chunklimits tp <id>` | Teleports you to an incident |
| `/chunklimits show <id>` / `show off` | Outlines what an incident counts, for you only, for 60 s |
| `/chunklimits alerts on\|off` | Turns your alerts on or off until the next restart |
| `/chunklimits reload` | Reads the config again |

Clients from Minecraft 1.21.6 ask for confirmation before they run a clicked command that needs a permission level above 0, so the `[Teleport]` and `[Show]` buttons open a confirmation screen on those clients.

## Permissions

| Node | Default |
|---|---|
| `chunklimits.alerts` | op level 2 |
| `chunklimits.command.<subcommand>` | op level 2, op level 3 for `reload` |
| `chunklimits.bypass` | op level 2 |

On Forge and NeoForge the nodes go through the loader's permission API, so LuckPerms and other permission mods can grant them. On Fabric they work with the mods that bring fabric-permissions-api, such as LuckPerms; without one, the op levels decide.

## Documentation

- [docs/SPEC.md](docs/SPEC.md): rules, alerts, actions, commands and configuration in full
- [docs/SUPPORT.md](docs/SUPPORT.md): supported versions and loaders
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): code layout and performance measurements
- [docs/TESTING.md](docs/TESTING.md): test strategy
- [docs/DECISIONS.md](docs/DECISIONS.md): decision records
- [CHANGELOG.md](CHANGELOG.md)
- [CONTRIBUTING.md](CONTRIBUTING.md)

## License

Distributed under the [MIT License](LICENSE).
