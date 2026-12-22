# Release checklist

The version lives in the repository, and pushing a `v<version>` tag publishes everything (ADR-001).

## Store setup (once)

- Create the CurseForge project.
- Store its id in the repository variable `CURSEFORGE_ID`.
- Create the `release` environment, limited to the `dev` and `main` branches and to tags matching `v*` (Settings > Environments, deployment branches and tags: selected, branch rules `dev` and `main`, tag rule `v*`).
- Set the secret `CURSEFORGE_TOKEN` in that environment from a file, `gh secret set <name> --env release < <file>`, then delete the file. Do not pass the token with `--body`, which leaves it in the shell history, nor paste it into the hidden prompt, which can store an empty value. Never commit it. The upload token comes from `legacy.curseforge.com/account/api-tokens`.
- Prove the values: `gh workflow run ci.yml --ref dev`, then check that the `Check the release settings` job of that run passed. `gh secret list` only shows that a name exists.

## Before the release

1. On `dev`, move the `CHANGELOG.md` entries from `Unreleased` to a `## [<version>] - <date>` section, and update the links at the bottom (`[Unreleased]` compares from the new tag, `[<version>]` points to its release).
2. Write `.github/release-notes/v<version>.md`.
3. Bump `mod_version` in the root `gradle.properties`. The core and every band read it from there.
4. Run the full checks: build of every band, unit tests, `check-release-artifacts`, and the production-JAR smoke test on every band, loader and declared patch (`build-all-version-bands.ps1`). When a Fabric band is new or the `loader_version_range` of a band changed, run its smoke test on the oldest loader that range accepts too (`prod-smoke.ps1 -FabricLoader <version>`, or `-LoaderVersion <version>` for Forge and NeoForge, with `-Minecraft <version>` for an earlier patch).
5. Run the CI by hand on `dev` (`gh workflow run ci.yml --ref dev`), which smoke tests every band on every patch, and wait until it is green, `Check the release settings` included.
6. Open a pull request from `dev` to `main` so CI runs on the exact commit to release. It is never merged through GitHub: the next step closes it.

## Release

7. Fast-forward `main` to `dev` (`git push origin dev:main`), only on the maintainer's explicit request. `main` never gets a merge commit.
8. Tag the same commit `v<version>` and push the tag, only on the maintainer's explicit request.

## What the tag does

- The usual CI jobs run on the tagged commit, unit tests and production-JAR smoke test included.
- The `release-check` job runs beside the builds, and the release and CurseForge jobs wait for it. It fails before anything is published when the tagged commit is not on `main`, when the tag does not match `mod_version`, when `.github/release-notes/v<version>.md` or the `CHANGELOG.md` section of the version is missing, when the CurseForge variable or secret is not set or empty, or when CurseForge refuses `CURSEFORGE_TOKEN`. It does not check `CURSEFORGE_ID`. Run by hand on `dev` or `main`, it only checks the CurseForge variable and token.
- The `release` job creates the GitHub release, marked as a pre-release, with every JAR (`release/**/*.jar`) and the release notes as its text.
- The `publish-curseforge` job publishes one file per band and loader with mc-publish v3.3.2 (`Kir-Antipov/mc-publish`, pinned by commit SHA), release type beta. The version string is `<version>+<compile target>-<loader>`, for example `0.1.0+1.21.1-neoforge`. Each file is listed for the Minecraft patches its metadata declares: the one the band compiles against and those of `patches` in `versions/version-matrix.json`, all smoke tested.
- If a job fails, nothing is deleted or uploaded again by hand. Rerun a failed job only when the log shows a cause outside the code (network, CurseForge outage). Before rerunning a failed `publish-curseforge` cell, check on CurseForge that its file is not there: mc-publish uploads again on a rerun without checking. Once CurseForge has received a file from the run, rerun each failed cell on its own with "Re-run job", which also reruns the jobs that need it, and never use "Re-run failed jobs" or "Re-run all jobs". Rerun a failed `release` job only when it attached no JAR to the release; otherwise stop and look. In every other case, look at CurseForge before doing anything.

## Notes

- CurseForge rejects a file it has already received, even after deletion. A new upload always needs a new version.
- Each loader gets its own file. CurseForge rejects multi-loader bundles.
