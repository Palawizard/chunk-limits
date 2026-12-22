# Supported versions

Each Minecraft band and loader gets its own artifact, built and tested on its own. There is no cross-version binary.

Side: required on the server only. Vanilla clients join.

## Policy

- A band compiles against one Minecraft patch and declares only the patches that passed the production-JAR smoke test.
- Bands are defined in `versions/version-matrix.json`, which the build, smoke and release scripts all read.
- Snapshots, pre-releases and release candidates are never published.

## Bands

| Band | Compiles against | Declared | Java | Loader | Release |
|---|---|---|---|---|---|
| 26.3 | 26.3 | 26.3 | 25 | Forge 66.x | 0.3.0 |
| 26.3 | 26.3 | 26.3 | 25 | NeoForge 26.3.x | 0.3.0 |
| 26.3 | 26.3 | 26.3 | 25 | Fabric loader 0.19.3 or later | 0.3.0 |
| 26.2 | 26.2 | 26.2 | 25 | Forge 65.x | 0.3.0 |
| 26.2 | 26.2 | 26.2 | 25 | NeoForge 26.2.x | 0.3.0 |
| 26.2 | 26.2 | 26.2 | 25 | Fabric loader 0.18.4 or later | 0.3.0 |
| 26.1 to 26.1.2 | 26.1.2 | 26.1, 26.1.1, 26.1.2 | 25 | Forge 62.x, 63.x, 64.x | 0.3.0 |
| 26.1 to 26.1.2 | 26.1.2 | 26.1.2 | 25 | NeoForge 26.1.2.x | 0.3.0 |
| 26.1 to 26.1.2 | 26.1.2 | 26.1, 26.1.1, 26.1.2 | 25 | Fabric loader 0.18.4 or later | 0.3.0 |
| 1.21.11 | 1.21.11 | 1.21.11 | 21 | Forge 61.x | 0.3.0 |
| 1.21.11 | 1.21.11 | 1.21.11 | 21 | NeoForge 21.11.x | 0.3.0 |
| 1.21.11 | 1.21.11 | 1.21.11 | 21 | Fabric loader 0.17.3 or later | 0.3.0 |
| 1.21.9 to 1.21.10 | 1.21.10 | 1.21.9, 1.21.10 | 21 | Forge 59.x, 60.x | 0.3.0 |
| 1.21.9 to 1.21.10 | 1.21.10 | 1.21.10 | 21 | NeoForge 21.10.x | 0.3.0 |
| 1.21.9 to 1.21.10 | 1.21.10 | 1.21.9, 1.21.10 | 21 | Fabric loader 0.17.0 or later | 0.3.0 |
| 1.21.6 to 1.21.8 | 1.21.8 | 1.21.6, 1.21.7, 1.21.8 | 21 | Forge 56.x, 57.x, 58.x | 0.3.0 |
| 1.21.6 to 1.21.8 | 1.21.8 | 1.21.8 | 21 | NeoForge 21.8.x | 0.3.0 |
| 1.21.6 to 1.21.8 | 1.21.8 | 1.21.6, 1.21.7, 1.21.8 | 21 | Fabric loader 0.16.13 or later | 0.3.0 |
| 1.21.5 | 1.21.5 | 1.21.5 | 21 | Forge 55.x | 0.3.0 |
| 1.21.5 | 1.21.5 | 1.21.5 | 21 | NeoForge 21.5.x | 0.3.0 |
| 1.21.5 | 1.21.5 | 1.21.5 | 21 | Fabric loader 0.16.10 or later | 0.3.0 |
| 1.21.4 | 1.21.4 | 1.21.4 | 21 | Forge 54.x | 0.3.0 |
| 1.21.4 | 1.21.4 | 1.21.4 | 21 | NeoForge 21.4.x | 0.3.0 |
| 1.21.4 | 1.21.4 | 1.21.4 | 21 | Fabric loader 0.16.9 or later | 0.3.0 |
| 1.21.2 to 1.21.3 | 1.21.3 | 1.21.3 | 21 | Forge 53.x | 0.3.0 |
| 1.21.2 to 1.21.3 | 1.21.3 | 1.21.3 | 21 | NeoForge 21.3.x | 0.3.0 |
| 1.21.2 to 1.21.3 | 1.21.3 | 1.21.2, 1.21.3 | 21 | Fabric loader 0.16.8 or later | 0.3.0 |
| 1.21 to 1.21.1 | 1.21.1 | 1.21, 1.21.1 | 21 | Forge 51.x, 52.x | 0.3.0 |
| 1.21 to 1.21.1 | 1.21.1 | 1.21, 1.21.1 | 21 | NeoForge 21.0.x, 21.1.x | 0.1.0 |
| 1.21 to 1.21.1 | 1.21.1 | 1.21, 1.21.1 | 21 | Fabric loader 0.15.11 or later | 0.2.0 |
| 1.20.5 to 1.20.6 | 1.20.6 | 1.20.6 | 21 | Forge 50.x | 0.3.0 |
| 1.20.5 to 1.20.6 | 1.20.6 | 1.20.6 | 21 | NeoForge 20.6.x | 0.3.0 |
| 1.20.5 to 1.20.6 | 1.20.6 | 1.20.5, 1.20.6 | 21 | Fabric loader 0.15.10 or later | 0.3.0 |
| 1.20.3 to 1.20.4 | 1.20.4 | 1.20.3, 1.20.4 | 17 | Forge 49.x | 0.3.0 |
| 1.20.3 to 1.20.4 | 1.20.4 | 1.20.4 | 17 | NeoForge 20.4.x | 0.3.0 |
| 1.20.3 to 1.20.4 | 1.20.4 | 1.20.3, 1.20.4 | 17 | Fabric loader 0.15.1 or later | 0.3.0 |
| 1.20.2 | 1.20.2 | 1.20.2 | 17 | Forge 48.x | 0.3.0 |
| 1.20.2 | 1.20.2 | 1.20.2 | 17 | NeoForge 20.2.x | 0.3.0 |
| 1.20.2 | 1.20.2 | 1.20.2 | 17 | Fabric loader 0.14.22 or later | 0.3.0 |
| 1.20 to 1.20.1 | 1.20.1 | 1.20, 1.20.1 | 17 | Forge 46.x, 47.x | 0.1.1 |
| 1.20 to 1.20.1 | 1.20.1 | 1.20, 1.20.1 | 17 | Fabric loader 0.16.10 or later | 0.2.0 |

The Fabric JARs do not need Fabric API; the loader version they ask for is the one the current Fabric API of that Minecraft version needs. The 1.20.5 one needs 0.15.10, the first loader whose Mixin knows Java 21, and the Forge 1.21 one needs Forge 51.0.23 for the same reason. A patch missing from the declared ones has no stable build of that loader. NeoForge for 1.20.1 has no JAR of its own: it is a fork of Forge 47 that loads Forge mods, and the Forge JAR is not tested on it. 26.4 waits for a stable build of the three loaders, after 1.0.0.

On 1.21 and 1.21.9, Forge itself sometimes does not exit after `stop`, with or without mods: its last versions for them (51.0.33 and 59.0.5) can leave their config file watcher running. The world is saved by then. Forge for 1.21.1 (from 52.0.30) and for 1.21.10 stops it.

The release is the first one with that JAR. Before 0.3.0, the JARs for 1.20.1 and 1.21.1 did not declare 1.20 and 1.21.

## Toolchains

| Project | Gradle | Gradle runs on | Build plugin |
|---|---|---|---|
| `core/` | 9.x | Java 21 | none (compiles with release 17) |
| NeoForge bands | 9.x | Java 25 | ModDevGradle 2 |
| Forge bands up to 1.21.10 | 8.x | Java 21 | ForgeGradle 6, with the Mixin plugin before 1.20.6 |
| Forge bands from 1.21.11 | 9.x | Java 25 | ForgeGradle 7 |
| Fabric bands | 9.x | Java 25 | Fabric Loom, without its remapping from 26.1 on |

## Mappings

Every band uses Mojang official names. Forge runs with SRG names before 1.20.6, so those builds map the JAR back to them and add a refmap for the mixins. Fabric runs with intermediary names up to 1.21.11: Loom maps the JAR and the mixin targets to them, with no refmap. From 26.1 on the game itself is not obfuscated and every loader runs with its names.
