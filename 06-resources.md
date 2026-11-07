# Resources - other people's mods and publishing a Vortex extension

Snapshot taken **2026-11-06**. Mirrors Moonlight Peaks' `06-resources.md` (that guide lists
tooling; this one catalogues the FT2 mod scene and answers the Vortex publishing question).
Numbers move daily, so re-pull before relying on them.

## 1. Where the data came from

- **Nexus Mods** pages return HTTP 403 to plain fetches. The counts below come from the Nexus public
  GraphQL endpoint (`https://api-router.nexusmods.com/graphql`, `mods(filter:{gameDomainName:[{value:"farmtogether2"}]})`,
  no key needed), cross-checked against `https://data.nexusmods.com/file/nexus-data/games.json`
  (FT2 = Nexus game id **7911**, domain `farmtogether2`, 17 mods, 39 files, approved 2025-07-01).
  Re-run that query to refresh. Descriptions were read from the same API.
- **GitHub** via `gh search repos "farm together 2"` plus per-repo `gh api`.
- **Thunderstore**: no Farm Together 2 community (the community list was paged through; nothing matches).
- **Steam Workshop**: none. The store page's categories list co-op, controller and achievement
  features but no Workshop; a Workshop search needs an API key and was not possible. Treat as "no
  Workshop" and re-check on the store page.
- **WeMod** sells/hosts trainers (e.g. a coins multiplier). Not mods, see 3.4.

## 2. Nexus Mods catalogue (17 mods, all category "Miscellaneous")

Everything on Nexus is **BepInEx 6 IL2CPP, Windows x64** (pages link `builds.bepinex.dev`; the
numbered builds named are be.738 and be.755, we use be.793). Exceptions: #5 (asset-bundle patch)
and #15 (font file swap). Mod URLs are `https://www.nexusmods.com/farmtogether2/mods/<id>`.
Sorted by downloads. "Upd" is the last file update.

| # | Mod | Author | Purpose | Loader | Upd | DL | Endo | Source |
|---|---|---|---|---|---|---|---|---|
| 1 | AutoTractorMod v1.1.0 | SuperBlueCat | Faster Auto Tractor movement and work rate | BepInEx 6 IL2CPP (be.738) | 2025-07-21 | 1211 | 14 | none |
| 2 | WorkSpeedMod v1.1.0 | SuperBlueCat | Skips player work animations (incl. mining) | BepInEx 6 IL2CPP (be.738) | 2025-07-21 | 588 | 11 | none |
| 12 | TractorSpeedController v1.4.0 | JBluesword | Manual and auto tractor speed 1x-10x, hotkeys, HUD, split-screen | BepInEx 6 IL2CPP | 2026-10-05 | 494 | 4 | github.com/JBluesword/TractorSpeedController (404 at check, see note) |
| 9 | AutoFarmAnimals v1.2.0 | JBluesword | Harvest one animal, all ready same-breed animals in the pen | BepInEx 6 IL2CPP | 2026-10-05 | 385 | 5 | none linked |
| 6 | All Ore and Mushroom Mining Mod v1 | 1A2B3C4DABCD | Mine one ore/mushroom, mine all in that mine; F8 toggle | BepInEx 6 IL2CPP (be.755) | 2026-10-23 | 351 | 5 | github.com/chlghksgml01/AllOreAndMushroomMiningMod_FarmTogether2 (no licence) |
| 10 | AutoFarmFlowers v1.7.0 | JBluesword | Mass harvest/water matching flowers | BepInEx 6 IL2CPP | 2026-10-05 | 316 | 4 | github.com/JBluesword/AutoFarmFlowers (404 at check) |
| 11 | AutoFarmTrees v1.4.0 | JBluesword | Mass harvest matching trees | BepInEx 6 IL2CPP | 2026-10-05 | 310 | 2 | github.com/JBluesword/AutoFarmTrees (404 at check) |
| 7 | Increase Max FarmHands Mod v1 | 1A2B3C4DABCD | Raises the Farmhands Union max level | BepInEx 6 IL2CPP | 2026-08-09 | 263 | 4 | github.com/chlghksgml01/IncreaseMaxFarmHandsMod_FarmTogether2 (no licence) |
| 13 | PlayerMovementSpeedController v1.1.0 | JBluesword | Walk/sprint speed 0.25x-10x, split-screen aware | BepInEx 6 IL2CPP | 2026-10-05 | 209 | 0 | github.com/JBluesword/PlayerMovementSpeedController (404 at check) |
| 18 | Level Progress HUD - XP and Harvests Remaining v1.2.0 | JrLapdus | HUD: XP to next player/farm level, harvests to next item level; 8 languages | BepInEx 6 IL2CPP | 2026-11-01 | 100 | 0 | none linked |
| 17 | Farmhand Speed Controller v1.0.0 | JBluesword | Separate farmhand travel and work speed | BepInEx 6 IL2CPP | 2026-10-06 | 94 | 0 | github.com/JBluesword/FarmhandSpeedController (MIT, exists) |
| 8 | Increase Fast Travel Points Mod v1 | 1A2B3C4DABCD | More fast travel points | BepInEx 6 IL2CPP | 2026-06-04 | 73 | 0 | none |
| 16 | assistInfoMod v1 | LuckyClover | Predicted income per selected crop, level/unlock info (AI-assisted, per its page) | BepInEx plugin, no deps | 2026-08-29 | 51 | 0 | none |
| 5 | Neutral Color Palette v1 | (numeric handle) | Rebalances the colour palette by patching the `base` asset bundle with UABEA | asset bundle patch, no loader | 2026-04-02 | 25 | 0 | none |
| 15 | cutefont replacer v1 | LuckyClover | Replaces the UI font (EN and ZH-CN) | plain file swap in game folder | 2026-08-27 | 22 | 0 | none |
| 19 | Custom Sign Limit Extension v1 | roflrocket | Raises the "Sign with Arrow" area limit from 36 to 100 | BepInEx 6 IL2CPP | 2026-10-23 | 18 | 0 | none |
| 20 | Nivel de Progreso EXP v1 | Mintesa | Spanish port of #18 | BepInEx 6 (pre.2 linked) | 2026-10-31 | 3 | 0 | none |

Totals: roughly 4,500 downloads across 17 mods (games.json
says 4,572 at its last build). Two authors carry the scene: **JBluesword** (6 mods, plus AutoFarmFish on GitHub) and
**1A2B3C4DABCD** (3 mods).

Notes useful to us:

- **Game versions are almost never stated.** No page names a Steam build or game version. The only
  version-aware project is the GitHub org below (Steam build `24184988`). Whether a mod "still works"
  is judged only by the author's recent update date: the 2025 SuperBlueCat mods (be.738) are the
  oldest, and #6's page says it broke and was fixed on 2026-10-23, so game updates do break patches.
- **Install pattern is uniform**: BepInEx IL2CPP zip into the game root, run the .exe once, drop the
  DLL in `BepInEx/plugins`. #2/#1 tell users to pick build #738, #6 says it was made on #755. We
  use be.793; nothing recorded about build-number conflicts.
- **JBluesword's GitHub repos 404** (AutoFarmFlowers, AutoFarmTrees, TractorSpeedController,
  PlayerMovementSpeedController) while the account lists `FarmhandSpeedController` and `AutoFarmFish`
  (both MIT). They are renamed, private or removed; do not count on them as sources.
- **Approach shared by JBluesword's work-list mods**: "expand the vanilla work list so the base
  game still handles rewards, quests, progression, statistics and networking", with caps, optional
  fuel-free work and opt-in diagnostics. A good pattern for any mod that must stay multiplayer safe.
- #18 and #20 are the same idea in two languages; #16 and #15 declare themselves AI-made.
- No mod page mentions conflicts. #13 states compatibility with #12.

## 3. Outside Nexus

### 3.1 GitHub org `abmcar-ft2-mods` (best source to read)

Chinese-language READMEs, all **MIT**, BepInEx 6 IL2CPP (be.755), last pushed 2026-07-19 to 2026-11-05.
Not on Nexus. Key traits: version fingerprinting (the plugin checks the game build and the BepInEx
log reports a compatibility failure instead of crashing), GitHub-hosted builds without redistributing
game assemblies.

| Repo | Purpose | Notes |
|---|---|---|
| `FarmTogether2-ModKit` | Source-authored build contracts and tooling so CI compiles plugins without shipping game DLLs or generated interop | Most useful to us; pushed 2026-11-05 |
| `FarmTogether2-AutoSellMod` (v1.1.3) | Periodically scans warehouse and placed town shops and auto-sells stock above a target ratio | The closest thing to our sell-price idea (see 4); read its `AutoSellPolicy` and dispatcher |
| `FarmTogether2-QoLMod` (v1.0.2) | Walk, manual and auto tractor movement and work speed, hotkeys | Overlaps JBluesword's controllers |
| `FarmTogether2-FarmhandSpeedMod` (v1.0.2) | Farmhand work, travel, energy, range, idle interval; supports Steam build `24184988` | Version-pinned |
| `FarmTogether2-AutoModRangeMod` | Configurable tractor work range | Fingerprint check |

### 3.2 Other GitHub

- `LittleMonkeyJump/FarmTogether2-XPResourceMultiplier2.0` - Lua mod, 5x XP and resource rewards, uses
  the "QuantumToolkit" loader, single-player only, no licence, last push 2025-08. Shows a
  non-BepInEx route exists. Unverified beyond its README.
- `JBluesword/FarmhandSpeedController`, `JBluesword/AutoFarmFish` (MIT) - see 2.
- `chlghksgml01/*` - sources for Nexus #6 and #7, no licence file.
- `farmtogether2-fieldplanner/...github.io`, `dragonballzhart/farmtogether2-pixel-builder` - web
  planners, not mods.
- Noise to ignore: `*/Farm-Together-2-Trainer`, `*FreePlayHub`, `*Boost-Hub` (download-bait repos).

### 3.3 Thunderstore, Steam Workshop

Neither has FT2 content (see 1).

### 3.4 Trainers

WeMod lists an FT2 trainer including "Set Coins Multiplier" and "Set Diamonds Multiplier" (26 options).
Proprietary and memory-edit based, so not a reference for mod design, but it shows the demand.

## 4. What this tells us

**Popular categories** (by downloads): speed and automation dominate. Tractor speed (1211, 494),
animation skipping (588), mass-harvest/mining (385, 351, 316, 310). Info HUDs are the newest
trend (#18, #16, #20 all from the last 3 months). Visual and data-patch mods (#5, #15) sit at the bottom.

**Scene size**: small (17 mods, ~4.5k downloads, top mod 1.2k). The best-selling mod there is still a
niche by Moonlight Peaks standards (88 mods). Few endorsements; the top is 14.

**Gaps worth filling**:
- **Economy**: no Nexus mod changes sell prices, XP or coin rewards.
  only AutoSellMod (GitHub, Chinese README) and a Lua XP/resource multiplier (single-player) touch the
  economy. See below.
- Quality of life: inventory/shop UI, quick-sell, bulk crafting, stack-size or storage limits,
  crop planners/timers inside the game, a config UI (the Moonlight Peaks "Mod Menu" equivalent does
  not exist here).
- Cosmetic: only a palette and a font. Nothing for characters or buildings.
- Multiplayer-safe cheats: hosted-farm behaviour is unverified in every page; nobody documents
  cheater-kick interaction (see 01).

**Does anyone offer a sell-price multiplier (dk-abacc910)?** No evidence of one on Nexus, GitHub,
Thunderstore or Workshop as of 2026-11-06. Nearest neighbours: AutoSellMod (automates *when* items
sell, not the price), the Lua XP/resource 5x mod, and the WeMod coins multiplier (trainer, not a
mod). Caveat: the Nexus "recently submitted" tab was not browsed, only the API's 17 entries, and
searches are English-only. The idea looks unclaimed; re-check before publishing.

**Source we can learn from**: `abmcar-ft2-mods/ModKit` (CI without game DLLs), `AutoSellMod` (the
sell pipeline, where prices and the sell RPC are called), `FarmhandSpeedMod` (build fingerprinting),
JBluesword's descriptions (vanilla-work-list expansion, split-screen handling). All MIT; confirm
terms before copying.

## 5. Publishing a Vortex game extension (as of 2026-11-06)

Does an FT2 extension already exist? **No public one.** A name-wildcard search of Nexus's `site`
domain (where Vortex extensions live) for "Farm Together" and "Together" returned only
"Supermarket Together Extension"; the same search finds the Moonlight Peaks extension (site mod 2027,
NexusMods, 2042 downloads), so the search works. Our own is at `tools/vortex/farmtogether2/` and has
been verified on build-host only (see DECISIONS.md). Because Vortex shows one extension per game (the one
with the most endorsements), publishing first is not locked in by anyone else.

**Process (current Vortex wiki, "How to package a game extension" and "How to submit a game
extension for review"):**

1. Package an archive with `info.json`, `gameart.png` and `index.js` at the **top level** (no
   single wrapping folder). Extra assets may go in subfolders.
2. Upload it as a mod on the Nexus **site** area, category **Modding Tools > Vortex Extensions**,
   as **one file under Main Files**. The version typed on the Nexus upload must equal `info.json`
   `version`.
3. **No submission, no GitHub issue and no pre-approval.** The wiki page "How to submit a game
   extension for review" is marked deprecated ("This process has been retired"). Vortex's manifest
   picks the extension up automatically **within about 2 hours**, provided `info.json` has a valid
   `gameId`. Nexus reviews extensions afterwards (packaging, mod install behaviour, common issues,
   harmful code) and contacts the author if changes are needed.
4. Listing: once in the manifest, the game appears in Vortex's Games tab (so users can Manage it) and
   the extension appears under Extensions. Only one extension per game is shown, the one with
   most endorsements. Updates: bump the version in `info.json` and on Nexus; same ~2 hour cycle.

**Conflicting older sources**: search results and the legacy pages describe a GitHub Issue Form
review (answer in about 5 working days) with the extension "held in moderation" and Mod Manager
Download failing until reviewed. That matches the retired process and a Nexus forum thread
"Changes to how we review community game extensions" (forums.nexusmods.com topic 13480550), which I
could not open (403). Rely on the current wiki, but confirm on the Nexus upload page; if the first
upload is not picked up after a few hours, ask in the Vortex Discord.

**Required assets**

| Item | Requirement |
|---|---|
| `info.json` | `name` (the game's name as on Nexus; never contains a version; do not change later), `author`, `version` (semver, start `0.1.0`; below 1.0.0 shows as Beta), `description` (shown in Vortex's Extensions dialog), `gameId` (numeric Nexus game id; required for new extensions). FT2 = **7911** |
| `gameart.png` | **640 x 360 px** (16:9), PNG, max 1 MB, readable on a dark background, **no text** (Vortex overlays the name). Use the same image as the Nexus game art |
| `index.js` | Entry point; use paths relative to the game folder; create folders yourself (`fs.ensureDirWritableAsync` in setup) |

**Gaps in our current extension** (`tools/vortex/farmtogether2/`, read only, not changed here):
`info.json` has no `gameId` (should be 7911) and the folder has no `gameart.png`; its `name` is
"Farm Together 2 Support for Vortex" while the wiki wants the game's name as on Nexus. The `"type":"game"`
field is not in the documented list. Moonlight Peaks' official `info.json` is the example to copy;
check it before upload. Also run the wiki's test checklist (clean install on another machine by
extracting into `%APPDATA%\Vortex\Plugins`, the most popular Nexus mods from section 2).

**Sources**

- Vortex wiki, [How to package a game extension](https://github.com/Nexus-Mods/Vortex/wiki/How-to-package-a-game-extension)
- Vortex wiki, [How to submit a game extension for review](https://github.com/Nexus-Mods/Vortex/wiki/How-to-submit-a-game-extension-for-review) (retired)
- Vortex wiki, [How to test a game extension](https://github.com/Nexus-Mods/Vortex/wiki/How-to-test-a-game-extension)
- Nexus forum, [Changes to how we review community game extensions](https://forums.nexusmods.com/topic/13480550-changes-to-how-we-review-community-game-extensions) (not read, 403)
- Nexus [games.json](https://data.nexusmods.com/file/nexus-data/games.json) (FT2 id 7911) and the Nexus GraphQL API for the catalogue
- [Farm Together 2 on Nexus](https://www.nexusmods.com/farmtogether2/mods/), [abmcar-ft2-mods on GitHub](https://github.com/abmcar-ft2-mods)
- Steam store, [Farm Together 2](https://store.steampowered.com/app/2418520/Farm_Together_2/); [WeMod FT2 trainers](https://www.wemod.com/cheats/farm-together-2-trainers)
