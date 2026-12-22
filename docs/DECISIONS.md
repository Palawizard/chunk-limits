# Decisions

Architecture decision records for Chunk Limits (Chunk Quota before ADR-004). Each record has a status: Proposed, Accepted or Superseded. New records are added at the end. A decision that changes gets a new record, and the old one is marked "Superseded by ADR-x".

## ADR-001: Stack and build layout

Status: Accepted (2026-12-08). Amended by ADR-005: no Modrinth publishing.

Context: a server-side mod for Forge, NeoForge and Fabric over several Minecraft versions, by a solo maintainer who already ships other multi-version server mods with this layout.

Decision:

- Java 17, 21 or 25 per band; one standalone Gradle project per band and loader under `versions/`; `versions/version-matrix.json` read by the build, smoke and release scripts; a Gradle wrapper for the core and for each band, and Gradle run on the Java set by `gradleJava` for each project, since ForgeGradle 6 and recent Fabric Loom need different Java versions.
- A pure-Java `core/` compiled into every band as a second source folder, with JUnit and Spotless. Loader code only adapts hooks, commands, permissions, config paths and packets, so the logic is tested without Minecraft.
- No runtime dependency: no Architectury API, no Fabric API, no config library. Libraries Minecraft ships (fastutil, Gson, SLF4J) may be used, and the core compiles against fastutil `compileOnly` for its primitive maps. Mojang names everywhere.
- Hooks and commands through mixins, the same code on every loader. The command is registered by a mixin at the end of the `Commands` constructor, because Fabric has no command event without Fabric API. Permissions go through the Forge and NeoForge `PermissionAPI` (a loader API, not a dependency); on Fabric, op levels or runtime detection of a permission mod (open question of the SPEC).
- Config in `config/chunkquota.json`, read by the core's own small JSON code, so the core stays testable without Minecraft's Gson on its class path.
- MIT. Release by tag `v<version>` to GitHub, Modrinth and CurseForge.
- Production-JAR smoke test on real dedicated servers over RCON, plus a headless join client (`testmod/join-bot`) for checks that need a player.

Options considered:

- Architectury with a common module: fewer projects, but Architectury API becomes a runtime dependency on Fabric and Forge.
- A single multi-version JAR or runtime bytecode patching: one broken version breaks every version, and each version cannot be tested on its own.
- Gson for the config: works in the bands, but the core tests would need Gson added by hand.

Consequences: every Minecraft version needs its own band and smoke run; Fabric permissions wait for the SPEC's open question.

## ADR-002: Code shared with Clock Warden is copied

Status: Accepted (2026-12-08).

Context: Chunk Quota and its sister mod Clock Warden (redstone clock detection) share incidents, alerts, teleport, markers, commands, permissions and config. Both must install alone or together.

Decision: each mod has its own package (`fr.palawi.chunkquota`, `fr.palawi.clockwarden`) and mod id. Shared code is copied and renamed, never a shared library or a jar-in-jar. A fix to copied code is checked in the sister mod at the same time.

Options considered: a shared library mod (one more download and a runtime dependency); a jar-in-jar shared module (two copies of the same classes in one game if packages are not relocated, and relocation adds a build step to every band).

Consequences: some code exists twice and can drift.

## ADR-003: Bands of the first releases

Status: Accepted (2026-12-07).

Decision: 0.1.0 ships for NeoForge 1.21.1 only, and 0.1.1 adds Forge 1.20.1. The Forge band is created when it is ported. Fabric 1.20.1 and 1.21.1 follow, then 26.x up to the latest release, all before 1.0.0.

Why: these two bands hold most modded servers and modpacks, and starting with one band keeps the first release small. Clock Warden uses the same bands so both mods release on the same layout.

## ADR-004: Renamed from Chunk Quota to Chunk Limits

Status: Accepted (2026-12-14).

Context: server owners look for this kind of mod with words like "chunk limit", "entity limit" and "block limit". On Modrinth, a test on 2026-12-14 found that words present only in a project's description do not bring it up in search, while its title and summary do. Nothing was released under the old name.

Decision: before 0.1.0, the mod becomes Chunk Limits: mod id `chunklimits`, package `fr.palawi.chunklimits`, command `/chunklimits`, permission nodes `chunklimits.*`, config file `config/chunklimits.json`, repository `chunk-limits`. ADR-001 to ADR-003 keep the old name as written.

Options considered: keeping Chunk Quota and putting the search words in the summary only; a store title with a subtitle ("Chunk Quota: Entity & Block Limits") that would not match the JAR and the commands.

Consequences: the name is close to ChunkLimiter and Block Limits on the stores; the summary and description say what sets this mod apart (staff alerts, notify only by default).

## ADR-005: Releases go to GitHub and CurseForge only

Status: Accepted (2026-12-16). Amends ADR-001.

Context: Modrinth withheld the project from its public listing in December 2026. A release that still published there would send files nobody can find, or stop on a project it cannot read.

Decision: a `v<version>` tag creates the GitHub release and publishes to CurseForge. The workflow has no Modrinth job, variable or token any more.

## ADR-006: Fabric permissions and the versions before 1.0.0

Status: Accepted (2026-12-22). Completes ADR-001 and ADR-003.

Context: the SPEC left two questions open. Fabric has no permission API of its own, and the mod takes no runtime dependency. The versions between 1.20.1 and 1.21.1, and from 1.21.5 to 1.21.11, had no date.

Decision:

- On Fabric, the mod looks for fabric-permissions-api (mod id `fabric-permissions-api-v0`) at startup. When a mod on the server brings it, as LuckPerms does, the nodes of `PERM-01` go through it. Otherwise the op levels decide, 2 and 3. The API is only a compile-time dependency.
- Every version from 1.20.2 to 1.21.11 gets a band before 1.0.0, after 26.x, on each loader that has a stable build for it.

Options considered: op levels only on Fabric, which would leave LuckPerms users unable to give a node to staff who are not operators; bundling the API in the JAR, one more copy to update; the intermediate versions after 1.0.0.

Consequences: the smoke test runs the Fabric servers both ways, without the API and with it. 1.0.0 waits for the last band.

## ADR-007: One source tree in layers for every Minecraft version

Status: Accepted (2026-12-22). Completes ADR-001.

Context: with two Minecraft versions, the code that differed had one copy per version in `versions/common-<mc>`. The bands planned before 1.0.0 go from 1.20.1 to 26.3 on three loaders, about thirty in all. One copy per version would repeat the same file up to fifteen times, and a fix would have to reach each of them.

Decision:

- The code common to every band is written for the oldest version, 1.20.1. A file that a version changes gets a new copy in `versions/since-<mc>`, used from that version until a later copy replaces it. The same goes for a loader with `versions/shared-<loader>` and `versions/since-<mc>-<loader>`, and for the test mod.
- Classes that Mojang renamed or moved are listed in `versions/renames.json` and replaced when the sources are generated.
- The mixin config is generated from the mixin classes of the band.
- Each band stays a standalone Gradle project with its own JAR, which declares only the Minecraft patches it passed the smoke test on. The whole smoke suite runs on every band; the checks a version cannot run are listed in TESTING.md.
- A Fabric band asks for the loader version that the current Fabric API of its Minecraft version needs, since almost every server has it.

Options considered: a preprocessor with version comments in the code (Stonecutter, Manifold), which puts a tool and a second syntax in every file; one branch per Minecraft version, where each fix is merged fifteen times; one JAR per loader for a range of versions through reflection, which the smoke test could not prove for each patch without running on it anyway.

Consequences: a class whose signature changes often is kept small (`Game`, `Ids`, `EntityCalls`), so its copies are short. An IDE opens the generated sources of one band; an edit has to go back to the layer. A version bump starts with the build of the band, whose errors say which files need a copy.
