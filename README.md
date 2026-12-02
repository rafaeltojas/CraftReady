# Craft Ready

Craft Ready tracks profession cooldowns **longer than one hour** across your World of Warcraft Forever characters. A colored icon means at least one character is ready. A gray icon shows how long until the first character is ready. When some characters are ready and others are waiting, the top number counts the ready characters and the bottom timer shows the next cooldown. Hover over an icon to see each character's status.

[What's new in each version](CHANGELOG.md)

| Profession | Cooldown | Time after use |
| --- | --- | --- |
| Tailoring | Mooncloth | 95h |
| Leatherworking | Salt Shaker | 71h |
| Alchemy | Arcanite or Legionite / essence conversions / Refined Scale of Onyxia | 47h / 23h / 2h, shared |
| Blacksmithing | Signet of Expertise (summons a Hammer of Expertise) | 3h |
| Engineering | Snowmaster 9000 | 23h |
| Engineering devices | Everlook, Gadgetzan and Mt. Hyjal transporters | 4h, shared |
| Legacy profession talent | Dedicated Study | 23h |

## Alchemy

Log into each alchemist and open their own Alchemy window once to register learned recipes and any cooldowns already running. Hover over the shared icon to see which eligible recipes each character knows. Iron to Gold and Mithril to Truesilver take exactly one hour and are excluded.

The timer starts on a successful cast and follows the cooldown reported by the game. Casting Elemental Fire can block a learned long transmute for ten minutes. The shared icon shows when that long recipe becomes available again. [Forever spell categories](https://wago.tools/db2/SpellCategories?build=1.60.1.71139) and [spell cooldowns](https://wago.tools/db2/SpellCooldowns?build=1.60.1.71139).

## Profession tools

Carry or equip the device on each character you want to track. The Signet requires Blacksmithing 185 and the Snowmaster requires Engineering 190. The reusable transporters require Goblin Engineering 260 for Everlook, Gnomish Engineering 260 for Gadgetzan, or Engineering 300 for Mt. Hyjal. The three limited-charge field transporters also count for characters carrying them. All six use the same four-hour timer per character. Hover over the transporter icon to see the devices available to each character. [Forever item effects](https://wago.tools/db2/ItemEffect?build=1.60.1.71139).

## Show or hide cooldowns

**Show remaining cooldowns** is on by default for the whole account. Turn it off under **Settings → AddOns → Craft Ready** to show only ready skills. You can also use `/craftready timers off` and `/craftready timers on`.

## Installation

1. Download the `CraftReady-<version>.zip` asset from the [latest release](https://github.com/rafaeltojas/CraftReady/releases/latest).
2. Extract the `CraftReady` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Enable **Craft Ready** for all characters on the character selection screen. Log into each character once to register their skills. Their recorded cooldowns keep counting down while you play another character.

If a learned Mooncloth recipe does not appear on the first visit, open that character's Tailoring window. Salt Shaker tracking requires Leatherworking 250 and the device in the character's bags. Icons indicate cooldown availability. Materials and crafting locations are separate requirements.

## Position the icons

Type `/craftready move` to preview all icons. Drag the handle and click **Done** to save the account-wide position. Use `/craftready reset` to restore the default position.
