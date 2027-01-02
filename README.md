# LootTally

A WoW: Forever addon that does four things:

1. **Rolls**: while the group rolls on an item, it shows who chose Need, Greed or Pass, every number, and who won. When
   several items drop at once, each has a tab at the window's side with how many want it; click one to look at it.
   A tab goes away 20 seconds after the result, or at once with a right-click.
2. **Group Loot**: once every roll is over, it shows everyone in the group, the items they got in this run and what
   those are worth.
3. **Sound**: a cash register rings when an item worth 30 gold or more drops, so you don't miss it. The value and the
   sound can be changed.
4. **History**: every run with loot is kept, with its place and date, what you got and what the group got. Click one to
   see who got what.

The game's own window for choosing Need, Greed or Pass stays as it is. LootTally only shows, it never rolls.

**What an item is worth**: the higher of its vendor price and the auction house price
[Auctionator](https://www.curseforge.com/wow/addons/auctionator) last saw. Without Auctionator, the vendor price.

It is drawn with the original game's art (the character panel, the spellbook's side tabs, the skill bars), which is
still in the client; the addon ships no pictures.
Its own sounds are free recordings: [CREDITS.txt](LootTally/Sounds/CREDITS.txt).

## Install

1. Run `./package.sh` and unzip `dist/LootTally-<version>.zip` into the game's `_forever_/Interface/AddOns` folder, so
   that there is an `Interface/AddOns/LootTally/LootTally.toc`.
2. Restart the game.

## Use

The window opens when a roll starts, goes from item to item, shows the group's loot 4 seconds after the last roll and
closes 20 seconds later (both can be changed in the settings). It doesn't close while the mouse is over it, or once you
opened it or clicked one of its tabs.

| | |
|---|---|
| Move it | Drag it, or use the game's **Edit Mode** (Esc > Edit Mode), where it shows up with test loot |
| **Settings** | Click the window in the **Edit Mode**, or right-click it at any time and choose Settings: a box like those of the game's own frames |
| Its height | In the settings. **Auto**: as high as the loot needs. **Grow up to a maximum** (the default): the same, but never higher than the slider says. **Fixed**: always as high as the slider says. What doesn't fit scrolls. In the Edit Mode the gold line at the lower edge can be dragged instead of the slider |
| **Test mode** | `/lt test`, or the menu: a made-up group rolls on four items. Again, or the window's X, ends it. A real roll ends it too |
| Open or close | `/lt`, or the addon button by the minimap (right-click there: the history) |
| Closing by itself | In the settings. **After the last roll**: the group's loot stays 5 to 30 seconds, as the slider says. **When leaving the dungeon**: stays open until then, also if you opened it yourself; running back as a ghost isn't leaving, and in the open world the seconds count. **Never by itself** |
| **Sound** | In the settings: on or off, from which value (10 to 1000 gold), and which sound: three of its own or some of the game's. Picking one plays it. It plays once when a roll starts, also for several valuable items at the same time, and on the master volume, so it is heard with the sound effects turned off |
| **History** | Right-click the addon button by the minimap, or `/lt history`. A large window in the middle of the screen, just to look something up: all runs at the left, the loot of one at the right. Escape closes it. Dungeons and raids go by their name, loot from elsewhere by the date and the place. Click a run for its loot. **Delete Run** (or a right-click on a run) deletes it, after a question. Each character has its own, with the last 100 runs; the values are today's prices |
| Right-click | Test mode, settings. **End this run**: puts it into the history and starts again with an empty list. |
| Tabs at the side | One for each item, until 20 seconds after its result. Click: look at it. Right-click: remove it, also while it is still being rolled on; whoever wins it still gets it in Group Loot |
| Items | Point for the tooltip (with the price that was counted), shift-click to link |

**A run** begins when you enter another dungeon or raid, after a reset, with a new group, or after more than 30 minutes
away, or when you end one yourself (right-click). Going out and back in, and `/reload`, keep it. Rolls in the open world are a run of their own, until half an hour goes by without loot. Only items that were
rolled on are listed: the addon doesn't see what others simply pick up.

## Development

```sh
./check.sh                                       # luacheck and the tests, outside the game
tools/fetch_art.sh && python3 tools/render.py    # draws the window with the real art: build/preview/*.png
```

- `LootTally/Core`: `Rolls.lua` reads the game's loot history (`C_LootHistory`) and knows when a run begins,
  `Session.lua` holds what the window shows, `History.lua` the runs before, `Items.lua` names and prices, `Alert.lua` the sound for valuable ones, `TestMode.lua` the made-up group.
- `LootTally/UI`: `Art.lua` the classic parts, a file for each page, `Window.lua` what happens when, `Settings.lua` the settings.
- `tools/make_sounds.py` makes the sounds from the original recordings.
- `tests/wow.lua`: a small stand-in for the game that runs the whole addon. It knows nothing of taint or of the
  client's quirks, so try a change in the game too.
- `/lt names` prints the version and what the game calls the player, for when names don't match.
- Good to know: the loot history can hold huge junk numbers before the real roll, and values the game keeps secret from
  addons; both are left out. Blizzard's own UI code for this client is the `forever` branch of
  [wow-ui-source](https://github.com/Gethe/wow-ui-source).
