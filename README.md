# Reefhaul

A calm diving and mining adventure for Meta Quest 3, made in Godot. You are a small diver with a pickaxe, a metal detector and a whole sea to explore.

**Download:** the newest `Reefhaul.apk` is always here: https://github.com/nuagemstone-ship-it/sticky-palms/releases/latest/download/Reefhaul.apk

## How it plays
1. The orange arrow on your left wrist points at your hunt, the green one on your right wrist points home. The map in camp shows the same.
2. Swim out, follow the arrow, dig up treasure, mine ore, open chests and clams, look into the caves.
3. Carry it home: put the first treasure of each kind on the shelf (double pay), tip the rest into the barrel.
4. Buy a better pickaxe, fins, a sea scooter, a stronger detector. Then go further and deeper.
5. Find the four hearts of the sea and open the gate in the Sunken City.

Nothing attacks you, you have plenty of air, and lava only bounces.

## Controls
| | |
|---|---|
| Move your arms | push off the ground to run and jump, stroke through water to swim (you go where you look) |
| Left stick | walk or swim slowly |
| Right stick | turn |
| Grip | hold on to walls, ropes and things; over your shoulder: your backpack; on a chest: lift the lid |
| Trigger | put things in your backpack, use the scooter, hookshot or drill |
| A or X | put the tool in your hand on your belt, or take one out |
| Hold B or Y | back to camp |

## Building
`python tools/seagen.py` makes the world, `python tools/blender/build.py` the models, `tools/bake.gd` turns both into Godot resources. `tests/play.tscn` plays the game with simulated hands, `tests/shots.tscn` takes pictures. Every push to `main` tests the game and builds the APK (.github/workflows/apk.yml).

Font: Lilita One (OFL, see fonts/). Hit, stone and coin sounds are mixed from recordings by Kenney (CC0); the sea, the music and everything else were made for this game.
