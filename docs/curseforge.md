# CurseForge page

Values used for the CurseForge project (authors.curseforge.com → Create A Project → World of Warcraft).

- **Project ID:** 1845484 — author console: https://authors.curseforge.com/#/projects/1845484/files
- **Public page (after moderator approval):** https://www.curseforge.com/wow/addons/groupbeacon
- **Status (2026-12-02):** project created, file `GroupBeacon 1.3.0` (Release, WoW Forever 1.60.1) uploaded,
  "publish automatically once approved" — waiting for CurseForge moderation.
- **Distribution:** allowed to 3rd party apps.

- **Name:** GroupBeacon
- **Logo:** `docs/images/logo.png` (400×400, AI-generated with Codex CLI imagegen; source `docs/images/src/logo-ring.png`). Uploaded 2026-12-03 via General → Logo → Upload image → Save As Logo → Save.
- **Media (gallery):** `docs/images/screenshot-ru.jpg`, `docs/images/screenshot-en.jpg` uploaded 2026-12-03 (Media → Add media → Upload or Drag Image). These are illustrations (AI scene + overlay from `tools/make_screenshot.py`); replace with a real in-game screenshot once tested in WoW Forever.
- **Summary:** See your whole group: name bubbles with class icons above allies, visible through walls, plus screen-edge arrows pointing to anyone off screen.
- **Main category:** HUDs
- **Comments:** allowed
- **Supported game: World of Warcraft Forever.** When uploading a file, pick the flavor **Forever** and game version **1.60.1** (TOC `## Interface: 16001`). Do not tick Retail/Classic.
- **Source:** GitHub, https://github.com/IKrasnodymov/GroupBeacon (set in the Source tab)
- **License:** MIT

## Description

**GroupBeacon** helps you find your friends in World of Warcraft Forever.

- A name bubble with a class icon floats above every group member, visible through walls and terrain, with distance, raid mark and leader crown.
- Anyone off screen (behind you, to the side, or too far for a nameplate) gets a class-icon arrow on the edge of your screen pointing their way.
- Only you need the addon to see everyone else.

**Commands:** `/beacon` (or `/маяк`) opens options, `/beacon test` previews the look solo, `/beacon off` turns it off and restores your nameplate settings.

**Game limits:** inside dungeons and raids the game locks friendly nameplates for addons, so bubbles are not shown there (Blizzard's own friendly names stay). In combat and instances the game can hide positions, so off-screen arrows may disappear.

**Supported game:** World of Warcraft Forever (1.60.1).

Source code: https://github.com/IKrasnodymov/GroupBeacon

## Releasing a new version

1. Bump `## Version:` in `GroupBeacon.toc`, commit, tag `vX.Y.Z`, push.
2. Build the zip (see README) into `dist/`.
3. Author console → project → Files → Add File: upload the zip, display name `GroupBeacon X.Y.Z`,
   game version **WoW Forever → 1.60.1** only, release type Release, short changelog.
