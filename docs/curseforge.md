# CurseForge page

Values used for the CurseForge project (authors.curseforge.com → Create A Project → World of Warcraft).

- **Name:** GroupBeacon
- **Logo:** `dist/logo.png` (generate with `python3 tools/gen_logo.py dist/logo.png`)
- **Summary:** See your whole group: name bubbles with class icons above allies, visible through walls, plus screen-edge arrows pointing to anyone off screen.
- **Main category:** HUDs
- **Comments:** allowed
- **Supported game: World of Warcraft Forever.** When uploading a file, pick the flavor **Forever** and game version **1.60.1** (TOC `## Interface: 16001`). Do not tick Retail/Classic.
- **Source:** https://github.com/IKrasnodymov/GroupBeacon
- **License:** MIT

## Description

**GroupBeacon** helps you find your friends in WoW Forever.

- A name bubble with a class icon floats above every group member, visible through walls and terrain,
  with distance, raid mark and leader crown.
- Anyone off screen (behind you, to the side, or too far for a nameplate) gets a class-icon arrow
  on the edge of your screen pointing their way.
- Only you need the addon to see everyone else.

Commands: `/beacon` (or `/маяк`) opens options, `/beacon test` previews the look solo,
`/beacon off` turns it off and restores your nameplate settings.

Game limits: inside dungeons and raids the game locks friendly nameplates for addons, so bubbles are not shown there
(Blizzard's own friendly names stay). In combat and instances the game can hide positions, so off-screen arrows may disappear.
