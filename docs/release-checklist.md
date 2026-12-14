# Release checklist

The version lives in the repository, and pushing a `v<version>` tag publishes everything (ADR-001).

## Store setup (once)

- Create the Modrinth and CurseForge projects.
- Store their ids in the repository variables `MODRINTH_ID` and `CURSEFORGE_ID`.
- Create the `release` environment, limited to the `dev` and `main` branches and to tags matching `v*` (Settings > Environments, deployment branches and tags: selected, branch rules `dev` and `main`, tag rule `v*`).
- Set the secrets `MODRINTH_TOKEN` and `CURSEFORGE_TOKEN` in that environment from a file, `gh secret set <name> --env release < <file>`, then delete the file. Do not pass the token with `--body`, which leaves it in the shell history, nor paste it into the hidden prompt, which can store an empty value. Never commit them. The Modrinth token needs the scopes Read user data, Read projects, Create versions, Read versions and Write versions. The CurseForge upload token comes from `legacy.curseforge.com/account/api-tokens`.
- Prove the values: `gh workflow run ci.yml --ref dev`, then check that the `Check the release settings` job of that run passed. `gh secret list` only shows that a name exists.
- Modrinth categories must describe the mod accurately.

## Before the release

1. On `dev`, move the `CHANGELOG.md` entries from `Unreleased` to a `## [<version>] - <date>` section, and update the links at the bottom (`[Unreleased]` compares from the new tag, `[<version>]` points to its release).
2. Write `.github/release-notes/v<version>.md`.
3. Bump `mod_version` in the root `gradle.properties`. The core and every band read it from there.
4. Run the full checks: build of every band, unit tests, `check-release-artifacts`, and the production-JAR smoke test on every band and loader (`build-all-version-bands.ps1`).
5. Run the CI by hand on `dev` (`gh workflow run ci.yml --ref dev`) and check that `Check the release settings` passed.
6. Open a pull request from `dev` to `main` so CI runs on the exact commit to release. It is never merged through GitHub: the next step closes it.

## Release

7. Fast-forward `main` to `dev` (`git push origin dev:main`), only on the maintainer's explicit request. `main` never gets a merge commit.
8. Tag the same commit `v<version>` and push the tag, only on the maintainer's explicit request.

## What the tag does

- The usual CI jobs run on the tagged commit, unit tests and production-JAR smoke test included.
- The `release-check` job runs beside the builds, and the release and store jobs wait for it. It fails before anything is published when the tagged commit is not on `main`, when the tag does not match `mod_version`, when `.github/release-notes/v<version>.md` or the `CHANGELOG.md` section of the version is missing, when a store variable or secret is not set or empty, when Modrinth refuses `MODRINTH_TOKEN` or does not show `MODRINTH_ID` to it, or when CurseForge refuses `CURSEFORGE_TOKEN`. It does not check `CURSEFORGE_ID` or the scopes of the Modrinth token. Run by hand on `dev` or `main`, it only checks the store variables and tokens.
- The `release` job creates the GitHub release, marked as a pre-release, with every JAR (`release/**/*.jar`) and the release notes as its text.
- The `publish-curseforge` and `publish-modrinth` jobs publish one file per band and loader, each to its store, with mc-publish v3.3.2 (`Kir-Antipov/mc-publish`, pinned by commit SHA), release type beta. `publish-modrinth` skips a file whose version is already on Modrinth. The version string is `<version>+<compile target>-<loader>`, for example `0.1.0+1.21.1-neoforge`. Each file is listed for the band's `declaredRange` in `versions/version-matrix.json`, the patches that passed the smoke test; a range of more than one patch fails the `bands` job until its jq in `ci.yml` lists the patches.
- The `finalize-modrinth-metadata` job sets each new Modrinth version's environment to `server_only` (required on the server, unsupported on the client, also works in singleplayer) through the Modrinth v3 API (the workflow passes no environment to mc-publish), and fails when Modrinth does not have one version per band and loader. It also runs after a failed `publish-modrinth` cell, so the versions already published get their environment.
- If a job fails, nothing is deleted or uploaded again by hand. Rerun a failed job only when the log shows a cause outside the code (network, store outage). Before rerunning a failed `publish-curseforge` cell, check on CurseForge that its file is not there: mc-publish uploads again on a rerun without checking. Once a store has received a file from the run, rerun each failed cell on its own with "Re-run job", which also reruns the jobs that need it, and never use "Re-run failed jobs" or "Re-run all jobs". Rerun a failed `release` job only when it attached no JAR to the release; otherwise stop and look. A failed `publish-modrinth` cell can be rerun even if it uploaded its file, because it looks for its version on Modrinth first and skips it; `finalize-modrinth-metadata` then runs again. Otherwise, stop and look at the store before doing anything.

## Notes

- CurseForge rejects a file it has already received, even after deletion. A new upload always needs a new version.
- Each loader gets its own file. CurseForge rejects multi-loader bundles.
