# Skills Menu: Improved

A PAYDAY 3 mod that makes the new skills screen (Update 3.12) easier to use.

## Why I made this

Update 3.12 replaced the skill trees with one big list: nearly 150 skills in five groups, each with its own price. I like
the new system, but planning a build got tedious fast. If I wanted every skill that helps with hostages, or
everything that works with a sentry, I had to scroll through the whole list and read every card. The game puts a
few tags on the cards, but they only cover gear and weapon types, not what a skill actually does.

So I added the tags I was missing and a way to filter by them, and tried to make it all look like the game's own
menu.

## What it does

**Tag picker.** A panel next to the skill list with two tabs:

- **Effects:** what a skill does, like Damage, Stealth, Hostages, Revives, Marking or Crew.
- **Gear:** the game's own tags (ECM Jammer, Sentry, Flash, weapon types, ...) plus broader ones like Tools,
  Deployables and Throwables. These work both ways: Throwables also finds the Frag skills, and Frag also finds the
  skills that work with any throwable.

Pick a tag and the skills that have it move to the top of the list. The rest dim. MATCH ALL narrows it down with
each pick, MATCH ANY adds to it, and RESET clears your picks.

**Tags on the cards.** Every card shows the game's tags first, then mine, with the ones you picked first. If they
don't all fit, a "+N" chip says how many are left, and hovering the card scrolls through all of them.

**Info panel.** The panel on the right lists the extra tags under the game's own when you look at a skill.

**Points per group.** Each group tab (Cunning, Firepower, Logistics, Ordnance, Survival) shows how many points
you've spent in it, and the number updates as you equip and unequip skills.

The mod only changes the menu. It doesn't change any skill, any price or your loadout.

## Install

1. Install [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) for PAYDAY 3 if you don't have it yet.
2. Download this repo (Code > Download ZIP) and copy the `SkillsMenuImproved` folder into
   `PAYDAY3\Binaries\Win64\ue4ss\Mods`.
3. Start the game and open the skills screen.

To update, copy the new folder over the old one. If you've edited `tags.ini` or `settings.ini`, back them up first.

## Make it yours

**`tags.ini`** lists every skill and its tags. Don't agree with how I tagged something? Change it. The file is
read again every couple of seconds while the skills screen is open, so you can see your edits without restarting.

**`settings.ini`** has the options: turn the picker or card tags off, change how much unpicked skills dim, choose
MATCH ALL or ANY as the default, use two columns instead of three, or turn the card animations off. Each one is
explained in the file. If you use a mod menu that reads `settings.ini` files (like Will's Mod Menu), the options
show up there too.

## How it was made

It's written in Lua on UE4SS. Wherever I could, I reused the game's own widgets instead of drawing new ones: the
tag chips are the game's chips, the buttons are styled like the game's buttons, and the point counts use the
game's font. That's what keeps it looking like part of the game.

I built it with AI assistance (Claude). I came up with the features and the look, made the design calls, wrote
and checked the tag list, and playtested every version in game. Most of the code came out of that back and
forth. It went from 0.1 to 1.0 in a few days of play, fix and repeat. The hover scrolling alone went through
four versions before it felt right.

## Known limits

- It's built for the 3.12 skills screen. A future game update that changes that screen could break it until I
  update the mod.
- Hover scrolling follows the skill shown in the info panel, so it stays on the last card you hovered until you
  hover another one.
