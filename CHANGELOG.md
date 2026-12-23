# Changelog

All notable changes to Chunk Limits are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-24

First stable release. `/chunklimits show` now outlines the counted mobs themselves.

### Changed

- `/chunklimits show` outlines the counted mobs and other entities themselves, and the outline follows them as they move. Before, it put a box where each one stood when you ran the command. Only you see it, as before. Blocks keep their boxes. A painting counted by a rule of yours has no outline on the newest Minecraft versions, which draw none on paintings.

## [0.3.0] - 2026-12-22

Adds Fabric, and every Minecraft release from 1.20 to 26.3. Version 0.2.0 was never published; its changes are here.

### Added

- Fabric, with the same rules, commands, alerts, markers and actions as the other loaders. Fabric API is not needed. Permission nodes work with the mods that bring fabric-permissions-api, such as LuckPerms; without one, op levels decide.
- Every Minecraft release from 1.20 to 26.3, on Forge, NeoForge (from 1.20.2) and Fabric, wherever the loader has a stable build. The 1.20.1 JARs also run on 1.20, and the 1.21.1 ones on 1.21.
- A ghastling that leaves its dried ghast and a copper golem freed from its statue are never refused, since the game has already removed the block.

### Fixed

- In single player and on a LAN world, duplicating an allay, shearing a mooshroom, building a wither or a tadpole growing up could now and then disturb the refusal of new mobs. This is fixed.
- With `actions.denyEntities` on, a full chunk no longer loses the mount of a player who left the game on it and comes back.
- With `actions.denyEntities` on, a full chunk no longer uses up sniffer eggs, turtle eggs and frogspawn without giving their young.
- With `actions.denyEntities` on, bees that leave their hive are never refused. Before, a refused bee added honey to the hive, and was lost if the hive was broken.

## [0.1.1] - 2026-12-18

Adds Minecraft 1.20.1 on Forge, and fixes removals, alerts and teleports on both loaders.

### Added

- Forge for Minecraft 1.20.1, with the same rules, commands, alerts, markers and actions as NeoForge 1.21.1.

### Changed

- The items in the inventory of a removed horse, donkey, mule or llama drop even with Curse of Vanishing, instead of being lost.

### Fixed

- A config file that is a link to a missing file is reported as an error, instead of having the defaults written over it.
- A default config that could not be written whole, on a full disk for example, is reported as such.
- The staff line about a removal is always sent, even past the cap of lines per minute, and the `N more incidents` line waits one minute at most.
- An entity whose removal fails because another mod refuses one of its drops with an error keeps the items it has not dropped, and those it has dropped are no longer also on it. The log then says that part of what it held may be on the ground.
- The block carried by a removed enderman, and a removed falling block, drop as items instead of being lost.
- `/chunklimits reload` no longer lets a second alert or refusal line out for the same chunk and rule before `alerts.cooldownSeconds` has passed.
- A map in a removed item frame with `Fixed` set no longer keeps the marker of that frame.
- `/chunklimits tp` answers that the teleport was refused when another mod cancels the change of dimension, instead of saying it succeeded.
- A staff member who uses `[Teleport]` or `/chunklimits tp` while sleeping is woken up first, instead of being put back beside the bed on waking up, and keeps facing the same way.

## [0.1.0] - 2026-12-14

First release, for Minecraft 1.21.1 on NeoForge.

### Added

- Per-chunk limits on entity types, entity type tags, mob categories, blocks, block tags and every block with a block entity, optionally per dimension.
- Live counts: blocks counted when a chunk loads and on every block change, entities on every add, removal and chunk change, and a bounded recount of the loaded chunks every 5 minutes.
- Incidents, one per chunk over a rule's limit, kept in memory and logged when they open and close.
- Staff alerts with the rule, the count, the dimension and the coordinates, a `[Teleport]` and a `[Show]` button, a cooldown per chunk and rule, and a server-wide cap of lines per minute.
- `/chunklimits status`, `list`, `here`, `top`, `tp`, `show`, `show off`, `alerts on|off` and `reload`.
- Markers sent to one staff member only: glowing outlines around the counted blocks and entities of an incident and a label with its count, removed after 60 s.
- Actions, all off by default: refuse new mobs over an entity limit, refuse blocks placed by players over a block limit, remove the excess entities and break the excess blocks, with their drops, capped per pass and per minute.
- Permission nodes `chunklimits.alerts`, `chunklimits.command.<subcommand>` and `chunklimits.bypass` through the loader's permission API, with op level defaults.
- `config/chunklimits.json` with starter rules on hoppers, spawners, farm animals, villagers, armor stands, item frames and block entities, which only alert.

### Known limitations

- Removal does not know who placed what: anyone who adds blocks or entities to a chunk can push someone else's over the limit.
- Machines from other mods that only drop their inventory when a player breaks them lose it when the mod breaks them.
- Clients from Minecraft 1.21.6 ask for confirmation before running the commands behind the `[Teleport]` and `[Show]` buttons.

[Unreleased]: https://github.com/Palawizard/chunk-limits/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/Palawizard/chunk-limits/releases/tag/v1.0.0
[0.3.0]: https://github.com/Palawizard/chunk-limits/releases/tag/v0.3.0
[0.1.1]: https://github.com/Palawizard/chunk-limits/releases/tag/v0.1.1
[0.1.0]: https://github.com/Palawizard/chunk-limits/releases/tag/v0.1.0
