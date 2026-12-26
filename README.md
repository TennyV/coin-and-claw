# Coin & Claw

A browser loot battler made with Godot 4.8. Defeat foes, collect enough coins to pay each gate's toll, and gear up for the boss: a giant kitten.

## Controls

| Action | Keyboard and mouse | Touch |
|---|---|---|
| Move | WASD or arrows | Drag |
| Dash | Space, Shift or click | Tap with a second finger |
| Attack | Automatic in reach | Automatic in reach |
| Pause / mute | P / M | |

## Build

Open the folder in Godot 4.8, or run:

    godot --headless --path . --export-release Web docs/index.html

GitHub Pages serves the `docs` folder. The build is single-threaded, so it needs no special headers.

Automated playtest (the number is the starting stage, 0 to 3):

    godot --headless --fixed-fps 60 --path . res://tests/bot.tscn -- 0

## Credits

This work incorporates material from the [RPG Resource Repository](https://github.com/phd20/rpg-resource-repository) by Kirk Wiebe of [PhD20.com](https://phd20.com/), provided under the [Creative Commons Attribution 4.0 International License](https://creativecommons.org/licenses/by/4.0/).

Changes: weapon, trinket and location names and descriptions were adapted, and their rules were rewritten for real-time combat. The kitten is original.

Art and sound are generated in code. Made with [Godot Engine](https://godotengine.org/license), MIT licence.
