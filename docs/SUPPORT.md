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
| 26.1 to 26.1.2 | 26.1.2 | 26.1.2 | 25 | Forge 64.x | 0.3.0 |
| 26.1 to 26.1.2 | 26.1.2 | 26.1.2 | 25 | NeoForge 26.1.2.x | 0.3.0 |
| 26.1 to 26.1.2 | 26.1.2 | 26.1.2 | 25 | Fabric loader 0.18.4 or later | 0.3.0 |
| 1.21 to 1.21.4 | 1.21.1 | 1.21.1 | 21 | NeoForge 21.1.x | 0.1.0 |
| 1.21 to 1.21.4 | 1.21.1 | 1.21.1 | 21 | Fabric loader 0.15.11 or later | 0.2.0 |
| 1.20 to 1.20.1 | 1.20.1 | 1.20.1 | 17 | Forge 47.x | 0.1.1 |
| 1.20 to 1.20.1 | 1.20.1 | 1.20.1 | 17 | Fabric loader 0.16.10 or later | 0.2.0 |

The Fabric JARs do not need Fabric API; the loader version they ask for is the one the current Fabric API of that Minecraft version needs. The versions from 1.20.2 to 1.21.11 are planned before 1.0.0 (ADR-006 in [DECISIONS.md](DECISIONS.md)). 26.4 waits for a stable build of the three loaders.

## Toolchains

| Project | Gradle | Gradle runs on | Build plugin |
|---|---|---|---|
| `core/` | 9.x | Java 21 | none (compiles with release 17) |
| NeoForge bands | 9.x | Java 25 | ModDevGradle 2 |
| Forge 1.20.1 band | 8.x | Java 21 | ForgeGradle 6 with the Mixin plugin |
| Forge 26.x bands | 9.x | Java 25 | ForgeGradle 7 |
| Fabric bands | 9.x | Java 25 | Fabric Loom, without its remapping from 26.1 on |

## Mappings

Every band uses Mojang official names. Forge 1.20.1 runs with SRG names, so its build maps the JAR back to them and adds a refmap for the mixins. Fabric runs with intermediary names up to 1.21.11: Loom maps the JAR and the mixin targets to them, with no refmap. From 26.1 on the game itself is not obfuscated and every loader runs with its names.
