# CurseForge page

Values used for the CurseForge project (authors.curseforge.com → Create A Project → World of Warcraft).

- **Project ID:** 1845484 — author console: https://authors.curseforge.com/#/projects/1845484/files
- **Public page (after moderator approval):** https://www.curseforge.com/wow/addons/groupbeacon
- **Status (2026-12-05):** project approved and public; `GroupBeacon 1.3.0` and `GroupBeacon 1.5.0` approved.
  `GroupBeacon 1.6.0` (Release, WoW Forever 1.60.1, auto-publish once approved) uploaded 2026-12-05 — waiting for
  file moderation. Description updated to 1.6.0 the same day.
  1.4.0 was never uploaded (superseded by 1.5.0). Description and gallery updated to the 1.5.0 look the same day.
- **Distribution:** allowed to 3rd party apps.

- **Name:** GroupBeacon
- **Logo:** `docs/images/logo.png` (400×400, AI-generated with Codex CLI imagegen; source `docs/images/src/logo-ring.png`). Uploaded 2026-12-03 via General → Logo → Upload image → Save As Logo → Save.
- **Media (gallery):** `docs/images/screenshot-ru.jpg`, `docs/images/screenshot-en.jpg` (re-uploaded 2026-12-04 for 1.5.0; Media → Add media → Upload or Drag Image). After deleting media the console list can stay stale; check `/_api/image-attachments/<projectId>` for the real state. These are illustrations (AI scene + overlay from `tools/make_screenshot.py`); replace with a real in-game screenshot once tested in WoW Forever.
- **Summary:** See your whole group: name bubbles with class icons above allies, visible through walls, plus screen-edge arrows pointing to anyone off screen.
- **Main category:** HUDs
- **Comments:** allowed
- **Supported game: World of Warcraft Forever.** When uploading a file, pick the flavor **Forever** and game version **1.60.1** (TOC `## Interface: 16001`). Do not tick Retail/Classic.
- **Source:** GitHub, https://github.com/IKrasnodymov/GroupBeacon (set in the Source tab)
- **License:** MIT

## Description

**GroupBeacon** helps you find your friends in World of Warcraft Forever.

- A name bubble with a class icon floats above every group member, visible through walls and terrain, with distance, a health bar, raid mark and leader crown. It takes the place of Blizzard's own plate (hidden), so each ally has one plate, not two.
- Allies far ahead (beyond nameplate range) get the same bubble on the horizon in their direction. The game does not tell addons where the camera looks, so this is an estimate, corrected by the bubbles of nearby allies.
- Anyone behind you or to the side gets a class-icon arrow on the edge of your screen pointing their way.
- Only the group is marked: friendly nameplates are turned on only while you are in a group, and other players' plates stay hidden unless you had friendly nameplates on yourself.
- Minimap button: left click opens options, right click turns the addon on/off, drag to move it.
- Allies more than 200 yards away are not tracked, so the screen stays clean when someone is far off.
- Only you need the addon to see everyone else.

**Commands:** `/beacon` (or `/маяк`, or the minimap button) opens options, `/beacon minimap` shows/hides the minimap button, `/beacon test` previews the look solo, `/beacon debug` prints what the addon sees for each group member, `/beacon off` turns it off and restores your nameplate settings.

**Game limits:** inside dungeons and raids the game locks friendly nameplates for addons, so bubbles are not shown there (Blizzard's own friendly names stay). In combat and instances the game can hide positions, so off-screen arrows may disappear.

**Supported game:** World of Warcraft Forever (1.60.1).

Source code: https://github.com/IKrasnodymov/GroupBeacon

## Changelog

- **1.6.1** — group members more than 200 yards away are no longer tracked: their edge arrow or horizon bubble disappears and comes back once they are within 200 yards again.
- **1.6.0** — fix: other players' Blizzard plates no longer appear all over cities. Friendly plates are turned on only while you are in a group (or in test mode), and strangers' plates stay hidden if you did not have friendly plates on yourself. New minimap button (left click: options, right click: on/off, drag to move; `/beacon minimap` hides it) and addon-compartment entry.
- **1.5.0** — the bubble is now the ally's nameplate: name + distance on top, a real health bar underneath, placed exactly where Blizzard's (hidden) plate was; version shown on login and in `/beacon debug`, which also reports Blizzard's plate state.
- **1.4.0** — fix: no edge arrow for an ally whose bubble is already on screen (bubble lookup now goes through `C_NamePlate.GetNamePlateForUnit("partyN")`); Blizzard's plate (name + health bar + level) hidden under the bubble; thin health line in the bubble; far allies ahead shown as bubbles on the horizon; `/beacon debug`.
- **1.3.0** — first public release.

## Releasing a new version

1. Bump `## Version:` in `GroupBeacon.toc`, commit, tag `vX.Y.Z`, push.
2. Build the zip (see README) into `dist/`.
3. Author console → project → Files → Add File (the bottom "Add File" submit button sits under the Help widget:
   click it via DOM `button.click()`, not by coordinates): upload the zip, display name `GroupBeacon X.Y.Z`,
   game version **WoW Forever → 1.60.1** only, release type Release, short changelog.
