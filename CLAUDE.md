# Reefhaul: what the owner wants (newest wins)

- **The look is the look of his cave game Molehaul** (23 December 2026, 02:41 and 02:43): "go with the old artstyle and as always USE OUTLINES THEY MAKE EVERYTHING LESS ASHARP AND UGLY", "im sooooo loving the artstlye and water physcics in the image", "i just love whatever you did in the caves with the walls and like the blurry triangle textures". So: big facets, each with one colour and one tone of baked light, the soft brush texture over them, dark outlines on every object, fog and dark corners, the painted water. Never clean, flat, untextured rock again.
- Keep the faceted terrain, the stepped lava bands and the palette. Lava falls run out of the rock into the pool. No clouds of tiny dots.
- **No moles, and no people at all** (11:39): "fuck the moles also make it so there are no people at all". No shopkeepers, no faces, no statues of people either.
- **Buried treasure needs a scroll** (11:39): "you need to either trade in a specific ore that it asks it might be the rarest ore or you can find the scroll stuck in a rock and have to dig it out any picaxe is good". So: `scroll_rock.gd`, `old_stone.gd`, `scroll.gd`; a treasure is invisible (`dig.gd`) until a scroll shows its X.
- **Spear fishing, with a lot of fish** (11:39; this replaces "dont add fish actually" from the night): `shoals.gd`, `fish.gdshader`, the speargun in `gear.gd`. Only fish so far, nothing that attacks.
- **More water particles, subtle** (11:39): "actually scrap the colors add only more water particles i love what you did". So: `motes.gd`. The colours and the look stay exactly as they are.
- **There has to be a loop** (02:56): "make the game have a loop like explore find etc not just the environment". It is: get a scroll (rock or old stone), follow the map, dig, mine, spear, open, carry home, shelf, wall or barrel, buy, go deeper.
- What he finds fun: mining ore in beautiful caves, exploring, treasure in ruins and wrecks, metal detectors, the lava. Totally chill: nothing attacks, no air limit.
- Movement has to be better than before: strong strokes, long glides, you go where you look.
- **No mole hands, and no thin gloves either** (11:20 and 11:21): "can you please fucking stop with the mole hands", "no not the three followed ones they looked cursed use the mole proportions and turn them into single object turning three thingers". So: one closed, chunky hand with three round fingers, the same colour as the sleeve. No claws, fur, pads or loose pieces (`hand()` in `tools/blender/gear.py`, pictures with `tests/hands.tscn`).
- Everything original: no names, characters, maps or logos of other games. He uploads to itch.io himself.
- APK only, one link that is always the newest. Never under 72 fps on Quest 3. Nothing glued to his view: information is on the wrists or stands in the world. Saves by itself. No voices.
- "just dont go rouge ;)": only this repository.

- **0.3 "massive expansion"** (23 December 2026, 12:30): "think more about the reef models yk corals they look a little bad", "many new models a large area quests that aren't boring collectibles". So: corals are real shapes now (`corals()` in `tools/blender/sea.py`), the Midnight Trench (`tools/trench.py`, `scripts/trench.gd`), quests where you do something with your hands (`dock.gd`, `submarine.gd`, `lighthouse.gd`, `whale.gd`, `singing.gd`, `king.gd`), and collecting that gives you something: songs (`shell_player.gd`, `tune_shell.gd`), an aquarium (`aquarium.gd`), picture scrolls (`tests/riddles.tscn` + `tools/riddles.py`).

# Notes for the next step
- Trench quests keep their state in `Game.story["deep"]`. Things you hold and move are `Handle`s (`handle.gd`, `lever.gd`); things that carry you use `Player.board()`. If the trench is generated again, run `tests/riddles.tscn` and `tools/riddles.py` again too: the pictures belong to the exact spots.
- Songs and trench sounds: `tools/make_trench_audio.py`.
- World: `tools/seagen.py` + `tools/seaprops.py`. Look: `scripts/cave.gdshader`, `prop.gdshader`, `sea.gdshader`, `haze.gdshaderinc` (fog; the engine wants fog colours linear, everything else as seen on screen).
- `World.water_level(p)` knows for every spot whether it is water or air (`cave/bodies.res`). The generator prints it if water ever stands next to air.
- Hunts: `scripts/hunt.gd`. Prices, levels, luck: `scripts/game.gd`.
- Before sending a version: `tests/play.tscn` at 72, 90 and 120 Hz, then look at the pictures.
- Never tested on a real headset by me: say so.
