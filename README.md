# Reefhaul

A calm diving and mining adventure for Meta Quest 3, made in Godot. You are a small diver with a pickaxe, a metal detector, a speargun and a whole sea to explore. There is nobody else out here, only fish.

**Download:** the newest `Reefhaul.apk` is always here: https://github.com/nuagemstone-ship-it/sticky-palms/releases/latest/download/Reefhaul.apk

## How it plays
1. The orange arrow on your left wrist points at your hunt, the green one on your right wrist points home. The map in camp shows the same.
2. Buried treasure can only be found with a scroll. Break one out of a pale rock (any pickaxe will do, the metal detector beeps when one is near), or drop the ore the old stone on the beach asks for into its hollow. The rarer the ore, the better the treasure.
3. Take the scroll in your hand and it opens as a map with a red X. Follow the arrow there and scoop the sand away with your hands.
4. Spear fish: glide up slowly, pull the trigger, and the line brings the fish back. Pull the trigger again to pack it. If you rush at them they are gone.
5. Carry it all home: the first treasure of each kind goes on the shelf, the first fish of each kind on the wall (both pay extra), the rest into the barrel.
6. Buy a better pickaxe, fins, a sea scooter, a longer speargun. Then go further and deeper.
7. Find the four hearts of the sea and open the gate in the Sunken City.

## The Midnight Trench
Below the Heart of the Sea lies a second world. The diving bell in camp takes you down there at any time; once you have touched the heart, the floor opens and you can dive.

- **The Old Dock:** pump air into the sunken submarine, turn three valves into the green, pull three levers. Then it is yours: take the wheel to get in, push the lever forward to go, move the wheel to steer.
- **The Drowned Lighthouse:** wake its lamp and turn three mirrors until the light reaches the sun door.
- **Whale Hollow:** pull a whale free from its ropes and it takes you round the whole trench.
- **The Singing Cave:** five shells play a tune, you play it back.
- **The Abyss:** spear the King, hold on with both hands, and see who gets tired first.
- **Ring Run:** press GO at the dock and race through 18 rings. The clock starts at the first one; every medal pays once.
- Giant jellyfish: land on one and it throws you up.
- Scrolls from down here show a picture of the place instead of a map, and no arrow leads there.

Six music shells are hidden in both worlds. You hear them before you see them; each one gives the shell player in camp a new song. And with the hand net you can bring small fish home alive for the aquarium.

Nothing attacks you, you have plenty of air, and lava only bounces.

## Controls
| | |
|---|---|
| Move your arms | push off the ground to run and jump, stroke through water to swim (you go where you look) |
| Left stick | walk or swim slowly |
| Right stick | turn |
| Grip | hold on to walls, ropes and things; over your shoulder: your backpack; on a chest: lift the lid |
| Trigger | put things in your backpack, use the speargun, scooter, hookshot or drill |
| A or X | put the tool in your hand on your belt, or take one out |
| Hold B or Y | back to camp |

## Building
`python tools/seagen.py` makes the sea, `python tools/trench.py` the trench, `python tools/blender/build.py` the models, `tools/bake.gd` turns both into Godot resources. `tests/play.tscn` plays the game with simulated hands, `tests/shots.tscn` takes pictures. Every push to `main` tests the game and builds the APK (.github/workflows/apk.yml).

Font: Lilita One (OFL, see fonts/). Hit, stone and coin sounds are mixed from recordings by Kenney (CC0); the sea, the music and everything else were made for this game.
