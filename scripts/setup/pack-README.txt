FARM TOGETHER 2 MODS - ONE-STEP SETUP THROUGH VORTEX
=====================================================

What this does
--------------
Installs everything INSIDE Vortex, so the mods show up in Vortex's mod list
(Mods tab) and you can switch them on and off there:

  - Farm Together 2 support for Vortex (our extension)
  - BepInEx {{BEPINEX}} (the mod loader Farm Together 2 needs)
  - Our mods:
{{LOCAL_MODS}}
  - Mods from Nexus Mods (downloaded by Vortex itself):
{{NEXUS_MODS}}

Before you start (once)
-----------------------
  1. Farm Together 2 is installed from Steam. Start it once from Steam if you
     never have.
  2. Vortex is installed, has been opened once, and you are logged in to your
     Nexus Mods account (your name shows top right in Vortex). The Nexus mods
     below download by themselves ONLY with a Nexus PREMIUM account. Without
     Premium, Vortex shows a "Download mod" box for the first one and the
     script stops there (see "If it says FAILED", exit 5).
  3. Unzip this pack somewhere (Desktop is fine) if it came as a .zip.

The clicks
----------
  1. Double-click  Install-FT2-Mods.cmd
     (If Windows shows a blue "protected your PC" box: More info > Run anyway.)
  2. Wait. The script closes Vortex, reopens it, and feeds in each mod. Do not
     click inside Vortex while it works. Vortex may flash notifications; that
     is normal. It takes a few minutes (the Nexus downloads are the slow part).
  3. When it ends with a line starting "OK (exit 0)", you are done. Start
     the game from the Farm Together 2 .exe or from Vortex's Play button,
     NOT from the Steam Library: BepInEx does not load that way.

If it says FAILED
-----------------
  The last line shows a log file. Send that file to maintainer. Common cases:
    exit 1  Vortex or the game was not found, or a pack file is damaged.
    exit 5  The Nexus mods were not installed: Vortex is not logged in to
            Nexus, or the account is not Premium. BepInEx and our mods ARE
            installed. Log in with a Premium account and double-click the .cmd
            again (it skips what is already installed). On a free account use
            Vortex itself: Nexus website > each mod > "Mod manager download".
  Running it twice is always safe.

Notes
-----
  - The game folder may gain a folder named _ft2-pack-backup-<time>: any
    BepInEx files that were already there are moved into it so Vortex can
    manage them instead. Delete it once the game starts fine.
  - To undo: in Vortex, Mods tab, remove the mods (click Remove). The script
    only ever adds things through Vortex.

Keep the entire extracted folder together, including installer/ and its PowerShell helpers.
An extension ZIP missing or incompatible with archive-routing.json must be rebuilt: run the
extension's pack.ps1, then build-ft2-pack.ps1 -ExtensionZip <new zip>, and copy the complete pack.
