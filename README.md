# Craft Ready

Craft Ready tracks **Mooncloth**, **Dedicated Study**, **Salt Shaker** and **Alchemy transmutes** across your World of Warcraft Forever characters. A colored icon means at least one character is ready. A gray icon shows how long until the first character is ready. When some characters are ready and others are waiting, the top number counts the ready characters and the bottom timer shows the next cooldown. Hover over an icon to see each character's status.

## Alchemy

Log into each alchemist and open their own Alchemy window once to register learned recipes and any cooldowns already running. Iron to Gold and Mithril to Truesilver each have a separate one-hour timer. Arcanite, Legionite, the eight essence conversions and Elemental Fire use one shared icon. Hover over it to see which recipes each character knows.

The tracker reads the cooldown reported by the game. After a successful cast it can immediately start the expected timer for that recipe, including 47 hours for Arcanite or Legionite, 23 hours for an essence conversion, and 10 minutes for Elemental Fire. These groups follow the Forever client's [spell categories](https://wago.tools/db2/SpellCategories?build=1.60.1.71139) and [cooldown data](https://wago.tools/db2/SpellCooldowns?build=1.60.1.71139).

## Show or hide cooldowns

**Show remaining cooldowns** is on by default for the whole account. Turn it off under **Settings → AddOns → Craft Ready** to show only ready skills. You can also use `/craftready timers off` and `/craftready timers on`.

## Installation

1. Download the `CraftReady-<version>.zip` asset from the [latest release](https://github.com/rafaeltojas/CraftReady/releases/latest).
2. Extract the `CraftReady` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Enable **Craft Ready** for all characters on the character selection screen. Log into each character once to register their skills. Their recorded cooldowns keep counting down while you play another character.

If a learned Mooncloth recipe does not appear on the first visit, open that character's Tailoring window. Salt Shaker tracking requires Leatherworking 250 and the device in the character's bags. Icons indicate cooldown availability. Materials and crafting locations are separate requirements.

## Position the icons

Type `/craftready move` to preview all icons. Drag the handle and click **Done** to save the account-wide position. Use `/craftready reset` to restore the default position.
