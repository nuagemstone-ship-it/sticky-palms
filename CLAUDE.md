# Reefhaul: what the owner wants (newest wins)

- **The look is the look of his cave game Molehaul** (23 December 2026, 02:41 and 02:43): "go with the old artstyle and as always USE OUTLINES THEY MAKE EVERYTHING LESS ASHARP AND UGLY", "im sooooo loving the artstlye and water physcics in the image", "i just love whatever you did in the caves with the walls and like the blurry triangle textures". So: big facets, each with one colour and one tone of baked light, the soft brush texture over them, dark outlines on every object, fog and dark corners, the painted water. Never clean, flat, untextured rock again.
- Keep the faceted terrain, the stepped lava bands and the palette. Lava falls run out of the rock into the pool. No clouds of tiny dots.
- **No fish** ("dont add fish actually"). No other sea animals either, until he asks.
- **There has to be a loop** (02:56): "make the game have a loop like explore find etc not just the environment". It is: follow the hunt, dig, mine, open, carry home, shelf or barrel, buy, go deeper.
- What he finds fun: mining ore in beautiful caves, exploring, treasure in ruins and wrecks, metal detectors, the lava. Totally chill: nothing attacks, no air limit.
- Movement has to be better than before: strong strokes, long glides, you go where you look.
- **No mole hands, and no thin gloves either** (11:20 and 11:21): "can you please fucking stop with the mole hands", "no not the three followed ones they looked cursed use the mole proportions and turn them into single object turning three thingers". So: one closed, chunky hand with three round fingers, the same colour as the sleeve. No claws, fur, pads or loose pieces (`hand()` in `tools/blender/gear.py`, pictures with `tests/hands.tscn`).
- Everything original: no names, characters, maps or logos of other games. He uploads to itch.io himself.
- APK only, one link that is always the newest. Never under 72 fps on Quest 3. Nothing glued to his view: information is on the wrists or stands in the world. Saves by itself. No voices.
- "just dont go rouge ;)": only this repository.

# Notes for the next step
- World: `tools/seagen.py` + `tools/seaprops.py`. Look: `scripts/cave.gdshader`, `prop.gdshader`, `sea.gdshader`, `haze.gdshaderinc` (fog; the engine wants fog colours linear, everything else as seen on screen).
- `World.water_level(p)` knows for every spot whether it is water or air (`cave/bodies.res`). The generator prints it if water ever stands next to air.
- Hunts: `scripts/hunt.gd`. Prices, levels, luck: `scripts/game.gd`.
- Before sending a version: `tests/play.tscn` at 72, 90 and 120 Hz, then look at the pictures.
- Never tested on a real headset by me: say so.
