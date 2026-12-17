# Skills Menu: Improved

A PAYDAY 3 mod (UE4SS Lua) for the skills screen (Update 3.12 and later):

- **Tag picker** next to the skill list: pick tags (Damage, Stealth, Hostages, ...) and the matching skills move to the
  top while the rest dim. Choose between MATCH ALL and MATCH ANY, or use RESET to clear the picks.
- **Tags on the skill cards:** your picked tags come first, followed by a "+N" chip for the rest. Hover a card to
  scroll through all of its tags.
- **The info panel** lists the extra tags after the game's own.
- **Points per group** appear on the group tabs (Cunning, Firepower, ...) and update as you equip.

## Requirements

- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) installed in PAYDAY 3

## Install

From this folder, in PowerShell (change the path to your game's `Binaries\Win64` folder):

```powershell
./install-skillsmenuimproved.ps1 -GameBin "D:\SteamLibrary\steamapps\common\PAYDAY3\PAYDAY3\Binaries\Win64"
```

An update keeps your `settings.ini` and `tags.ini`. Add `-Tags` to replace your `tags.ini` with this repo's.

## Tags and settings

- `tags.ini` gives each skill its tags. Edit it while the game runs; changes show up within a few seconds.
- `settings.ini` holds the options (picker on or off, tags on cards, dimming, match mode, columns, card animations),
  each described in the file.

## Tests

The `sim` folder runs the mod offline against mocked game objects. It needs [lupa](https://pypi.org/project/lupa/)
and a dump of the game's skill table (`skills_dump.tsv`, not included), named by the `SMI_SKILLS` environment variable:

```powershell
python sim/run_sim.py <folder with lupa> SkillsMenuImproved/Scripts sim/sim_skillsmenuimproved.lua
```
