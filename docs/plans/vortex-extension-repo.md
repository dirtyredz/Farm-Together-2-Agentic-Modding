## 1. Goal

Extract the working extension into the public repository `dirtyredz/FarmTogether2Vortex`, checked out at `mods/FarmTogether2Vortex/`, preserving its available history. Deliver a standalone, tested packaging process and a Chrome-driven Nexus publishing workflow with versioned artifacts, reproducible page copy, and compliant artwork.

Implementation acceptance uses local fast checks. build-host deployment and Nexus publication have separate operational verification; neither has been performed during planning.

## 2. Placement

Paths below are relative to their respective repositories.

**Workspace repository**

| Path | Change and responsibility |
|---|---|
| `tools/vortex/farmtogether2/` | Remove tracked files after successful extraction and byte comparison. |
| `tools/build-host/deploy-vortex-extension.ps1` | Retain build-host transport and deployment; extract packaging responsibility into the child repository. |
| `.gitignore` | Existing `mods/` exclusion already covers the child. Clarify its comment to include standalone extensions; add no submodule. |
| `README.md`, `CLAUDE.md`, `STRUCTURE.md` | Document checkout location, public repository, standalone commands, and tooling boundaries. |
| `06-resources.md` | Update publishing guidance and source location. |
| `docs/ARCHITECTURE.md`, `docs/DECISIONS.md`, `docs/FEATURES.md`, `docs/GOTCHAS.md`, `docs/ROADMAP.md` | Update relevant architecture, decisions, status, and operational instructions. |

**New `mods/FarmTogether2Vortex/` repository**

| Path | Responsibility |
|---|---|
| `src/index.js` | Existing Vortex registration entry point, moved with behavior preserved. |
| `src/installers.js` | Existing pure installer planning, moved unchanged. |
| `tests/installers.test.js` | Existing assertions, with adjusted import and command comment. |
| `info.json` | Canonical extension metadata and sole release-version source. |
| `assets/gameart.png` | Validated distribution artwork. |
| `assets/README.md` | Artwork provenance, source/crop details, and visual checks; excluded from ZIP. |
| `pack.ps1` | Standalone packaging entry point: validate, run fast tests, stage allowlisted files, create and inspect ZIP. |
| `tools/release/validate.js` | Dependency-free metadata and PNG validation. |
| `tools/nexus/render.js` | Deterministic conversion of the documented `NEXUS.md` subset into styled BBCode. |
| `tests/release.test.js` | Negative metadata/artwork cases and renderer behavior. |
| `tests/package.test.ps1` | ZIP contract and packaging failure tests using temporary fixtures. |
| `NEXUS.md` | Authoritative page title, summary, and description source. |
| `nexus-paste.md` | Generated, committed BBCode; never edited independently. |
| `nexus.json` | Publication destination: domain `site`, actual listing ID once created, and last verified publication details. No credentials. |
| `.claude/skills/nexus-publish/SKILL.md` | Extension-specific create, update, description, and verification workflow. Resolve paths relative to this checkout. |
| `README.md`, `RELEASING.md`, `CHANGELOG.md`, `STRUCTURE.md`, `CLAUDE.md`, `LICENSE`, `.gitignore` | Standalone usage, release contract, history, layout, agent guidance, inherited MIT license, and generated-output exclusions. |

`mods/` follows the established independently published project convention. Both `status-mods.ps1` and `sync-mod-files.ps1` already skip directories without `src/*.csproj`; leave them unchanged. The tradeoff is that their dashboard excludes this extension—document its own commands rather than generalizing C# tooling for one JavaScript project.

Keep runtime source separate from authoring tools. Packaging flattens runtime files to the required archive layout. No bundler, npm dependency tree, generic release framework, or file approaching 800 lines is warranted.

## 3. Sequence

1. **Record the baseline and claim the work.**
   - Read `docket guide` before any item write; locate the relevant item using filtered `dk list --json`, inspect with `dk show --json`, and claim it in the current worktree.
   - Resolve open discussion notes with the owner before treating them as requirements.
   - Record root HEAD, status, extension file hashes, and relevant history. Planning found one extension commit, `6af4c74`; recheck before extraction.
   - Root `origin` already exists, contrary to `CLAUDE.md`’s “no remote yet” statement.

2. **Extract history without rewriting the workspace.**
   - Use a disposable clone and `git subtree split --prefix=tools/vortex/farmtogether2`.
   - Initialize the child from that filtered history, then move files into the proposed layout in a normal commit.
   - Verify the initial extracted tree matches the original four files and that unrelated workspace history/content is absent.
   - Preserve attribution and carry the root MIT license into the child. New commits use `dirtyredz <7119499+dirtyredz@users.noreply.github.com>`.
   - If subtree tooling is unavailable, use an equivalent path-filtered disposable clone. A fresh initial commit is a fallback requiring a recorded explanation, not the default.

3. **Establish metadata and artwork.**
   - Set `info.json.name` to `Farm Together 2`, retain author `dirtyredz`, add numeric `gameId: 7911`, and retain `version: "0.1.0"`.
   - Remove undocumented `type: "game"` unless implementation finds a concrete consumer requiring it.
   - Preserve runtime game ID `farmtogether2`, Steam ID `2418520`, installer IDs, mod-type IDs, and plugin folder identity.
   - Prefer suitable existing game artwork or an existing clean capture. Otherwise use `tools/build-host/run-test.ps1 -Seconds 90` and inspect `.tmp/test-runs/<timestamp>/screenshot.png`.
   - Crop and resize an actual scene to 640×360 PNG below 1,000,000 bytes. Reject visible text, logos, menus, desktop UI, and unsuitable compositions. Record provenance; keep raw captures in ignored scratch storage.
   - The runner neither loads a farm nor hides UI. If no suitable scene is obtainable, owner-supplied clean artwork is the fallback. Do not silently substitute AI-generated imagery.

4. **Implement the standalone package contract.**
   - Interface: `pwsh ./pack.ps1 [-OutDir <directory>] [-Json]`.
   - Default output: `dist/FarmTogether2Vortex-<info.version>.zip`; resolve paths independently of the caller’s working directory.
   - `-Json` emits one result object containing absolute archive path, version, SHA-256, and entry names; send progress elsewhere.
   - Require Node and PowerShell. Missing prerequisites, failed tests, invalid assets, or malformed metadata must fail packaging.
   - Archive root contains exactly `index.js`, `installers.js`, `info.json`, `gameart.png`, and `LICENSE`. Include no wrapper directory, tests, publishing tools, or BepInEx files.
   - Validate staged content before replacing the output archive. Failed packaging must never leave an apparently successful new artifact.
   - Package from explicit files, never a recursive repository glob. Preserve the relative `require('./installers')`.
   - Version changes happen only for publication; packaging never increments it.

   This adapts Moonlight Peaks’ version-derived naming and standalone packer. Its C# build/deploy behavior does not apply. The current MP template also does not run tests despite documentation saying it does; this packer must enforce its stated gate.

5. **Make deployment consume that artifact.**
   - Preserve `-DryRun`, `-HostName`, and `-PluginName`; add `-ExtensionRoot`, defaulting to workspace `mods/FarmTogether2Vortex`.
   - Invoke the child packer as a subprocess and consume its JSON result. Remove the old staging list and duplicate ZIP construction.
   - Packaging failure stops before SSH/SCP. A missing child checkout produces an actionable clone instruction.
   - Deploy the exact packaged bytes. Verify the remote entry set and hashes against the local artifact.
   - Preserve `-DryRun` semantics: local packaging plus a read-only remote probe. It is not an offline check.
   - Resolve and verify scratch and remote plugin target containment before recursive replacement. Retain the existing rig/config dependencies.
   - Existing callers remain compatible; documentation gains the optional checkout override.

6. **Create the page source and renderer.**
   - Interfaces: `node tools/nexus/render.js` regenerates `nexus-paste.md`; `node tools/nexus/render.js --check` fails on drift without writing.
   - Define a small supported Markdown subset: headings, paragraphs, lists, emphasis, links, and the promise panel. Reject unsupported constructs rather than silently degrading them.
   - Follow MP guides 14–15 for section order, left-aligned headings, gold/plum palette, real lists, quote panels, and character dividers. Emit raw BBCode without Markdown fences or a pasted-file banner.
   - Sections: description, main features, requirements, installation, configuration, compatibility, credits.
   - Explain extension installation separately from installing game mods. Vortex and FT2 are the extension prerequisites; BepInEx 6 IL2CPP is needed for relevant game plugins and is not automatically provisioned.
   - State there are no extension settings. Omit MP-specific Mod Nook, BepInEx 5, config-path, and save-safety boilerplate.
   - On later description updates, read live content first. Reconcile external changes into `NEXUS.md` before regeneration; do not overwrite owner edits blindly.

7. **Adapt the publishing skill.**
   - Support `create`, `update`, `description`, and `verify` modes.
   - Preflight the clean release commit, package hash, version, generated description, artwork, destination, and changelog.
   - Use the owner’s authenticated Chrome session. Upload through the actual file input, preserve MP’s SCEditor handling, inspect controlled-field state after changes, and verify saved public content.
   - Discover the new-page flow from current UI; MP explicitly marks its create flow unverified.
   - Publish under domain `site`, category **Modding Tools > Vortex Extensions**. Keep exactly one active Main file; updates replace/archive the previous Main file.
   - Explicitly set the file and page versions from `info.json`; never trust filename parsing or fields reset by selecting an existing file.
   - Do not port MP’s experimental upload-API interception. Browser form automation is the supported first implementation.
   - Record actual page/file IDs after creation and resume by those IDs after interruptions. Check for an existing matching release before uploading again.
   - Respect existing explicit publication authorization. If the request only authorizes preparation, present the completed artifact/page for approval at the final publishing boundary.

   Current Nexus guidance requires the archive-root metadata, artwork, entry point, matching versions, and one Main file. It describes automatic pickup within about two hours, without prior GitHub review. Reconfirm at upload and report discovery separately from upload success. [Vortex packaging guidance](https://github.com/Nexus-Mods/Vortex/wiki/How-to-package-a-game-extension), [retired review process](https://github.com/Nexus-Mods/Vortex/wiki/How-to-submit-a-game-extension-for-review).

8. **Complete repository migration and release bookkeeping.**
   - After comparing the extracted source and passing local checks, remove the old tracked directory and update root references.
   - Create public `dirtyredz/FarmTogether2Vortex` without generated starter files; push the child branch and establish upstream. Confirm public visibility and remote SHA.
   - Commit root migration separately. Do not include nested contents or a gitlink in the root commit.
   - For publication, commit version/changelog/page changes together, package that clean commit, and record its SHA/hash.
   - After confirmed upload, create and push annotated `v<version>` at that exact release commit. Never move an existing published tag; retries reconcile existing remote state.
   - Commit publication IDs/receipts separately if acquired after release creation.
   - Run `dk check` before applicable pushes, honor existing hooks, and release the work claim when finished.

## 4. Tests

Preserve existing installer cases: wrapped loader pack, wrapped BepInEx tree, plain DLL archive, and unsupported archive.

Add focused release tests:

- Metadata rejects missing fields, invalid semver, wrong numeric game ID, and a version-bearing game name.
- Artwork rejects invalid PNG data, incorrect dimensions, and excessive size. Human inspection establishes absence of text.
- Renderer preserves prose, links, and lists; rejects unsupported syntax; produces stable output and detects stale `nexus-paste.md`.
- Packaging verifies exact archive paths, metadata/version equality, source byte equality, and exclusion of authoring/private files.
- A temporary extracted archive resolves its local CommonJS dependency without requiring an installed Vortex.
- Missing artwork or failed validation returns nonzero and produces no successful replacement archive.
- Packaging works from another working directory and paths containing spaces.

Use temporary fixture directories. Avoid unrelated installer redesign or a browser-test framework.

## 5. Verification

The implementer must run these commands from the child repository:

- `node --check src/index.js`
- `node --check src/installers.js`
- `node tests/installers.test.js`
- `node tests/release.test.js`
- `node tools/nexus/render.js --check`
- `pwsh -NoProfile -File tests/package.test.ps1`
- `pwsh -NoProfile -File pack.ps1 -Json`
- `git diff --check`

Also parse every changed/new PowerShell script, run root `git diff --check`, and run applicable `dk check`. Confirm the root no longer tracks the old directory or child contents; confirm child origin, upstream, clean status, public visibility, and pushed SHA.

These are the fast acceptance gate. No .NET build, build-host game launch, or two-hour polling belongs in it.

Operational checks are separate:

- After deployment, restart Vortex and confirm FT2 registration and artwork using the packaged artifact.
- After publication, verify the public description, category, one Main file, full version, actual downloadable archive/hash, and page identity.
- Track Vortex discovery as pending until observed. An uploaded file alone does not establish discovery.

## 6. Docs

- **Root `STRUCTURE.md`:** replace the old source location; document the nested extension and C# tooling exclusion.
- **Root `CLAUDE.md`:** correct remote status and distinguish extension versioning from csproj rules.
- **Root `README.md`:** add a clearly labeled extension entry and clone/deploy commands.
- **`docs/ARCHITECTURE.md`:** describe child packaging → build-host deployment/Nexus publication.
- **`docs/DECISIONS.md`:** append the extraction, single-source version, canonical page-source, and browser-publishing decisions; preserve historical decisions.
- **`docs/FEATURES.md`, `docs/ROADMAP.md`:** replace stale planned status with verified implementation status; track publication/discovery separately.
- **`docs/GOTCHAS.md`:** document checkout prerequisite, Vortex restart, screenshot limitations, category/game-ID distinction, and one Main file.
- **`06-resources.md`:** update source links and distinguish artwork requirements from the earlier “same image as Nexus” recommendation.
- **Child docs:** document all interfaces, exact fast gate, public installation instructions, release recovery, artwork provenance, and owner-only prerequisites.

## 7. Open questions / assumptions

| Question | Recommended answer / planning assumption |
|---|---|
| Repository name and home? | `dirtyredz/FarmTogether2Vortex` at `mods/FarmTogether2Vortex/`. |
| First public version? | Retain `0.1.0`, following extension guidance and existing metadata. Explicitly document this exception to MP’s mod `1.0.0` convention. |
| Artwork source? | Use suitable real game artwork/capture first; owner-supplied art only if no compliant scene is available. |
| Page source of truth? | `NEXUS.md` generates committed `nexus-paste.md`. This deliberately differs from MP’s newer live-page-authoritative skill. |
| Fully unattended publishing? | Agent-driven Chrome with an authenticated owner session. No scheduled publishing service or Nexus credential storage. |
| Owner-only steps? | Nexus login/MFA/CAPTCHA; Chrome connection if unavailable; GitHub authentication if absent; possibly restoring maintainer’s RDP session after reboot. Agent handles packaging, drafting, upload, verification, and repository operations. |
| Additional owner approval? | No routine approval for already authorized work. Only unresolved ownership declarations, missing publication authorization, or account challenges require owner input. |
| Scope of behavior changes? | Preserve the already verified installer behavior. Migration and release tooling do not justify broadening game-support logic. |

The workspace docs contain stale status claims, and MP’s page/release documents conflict with its current skill/template. The decisions above resolve those conflicts explicitly; the implementer should not copy them forward.