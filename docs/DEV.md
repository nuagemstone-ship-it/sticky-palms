# Sticky Palms: notes for whoever works on this next

VR city sandbox for Quest 3, made in Godot (GL Compatibility + OpenXR). Everything in it is original.
Read `CLAUDE.md` first: it holds the owner's rules and the style.
Movement comes from Molehaul and must never change: `tests/gym` holds one of its caves and `tests/feel.tscn` checks that the numbers are identical.

## Size of things
You are small: your eyes are about 0.56 m above the ground. People are about 1.1 m tall, doors 1.6 m, a storey 1.9 m, a shop floor 2.3 m, a car 2.8 m long. Real world x 0.63.

## Axes and layout
x = east, z = south (the sea), y = up. Road level is y = 0, pavements 0.08, sea -2.6, storm drains -2.35 to -0.6. Sun from the south-east: (0.42, 0.78, 0.46).

## Layers
1 = solid world (hands and body touch it), 2 = loose things and tools, 4 = your body, 8 = people and ragdolls, 16 = cars.

## How the city is made
1. `python tools/blender/build.py` models (needs `pip install bpy`), `python tools/matter.py` flat materials, `python tools/leaves.py` leaves, `python tools/screens.py` screens and signs, `tools/sky.c` clouds
2. `python tools/citygen.py` the city, its light, outlines and what you can touch; then `python tools/papermap.py` the paper map (drawn from the city's plan)
3. `godot --headless --script res://tools/bake.gd` turns `tools/raw` into `models/` and `city/`
Colours are stored as their square root, the shader squares them. The renderer shows numbers as they are, so light is worked out linear and `to_screen()` comes last.

## The thin outline
Buildings and boxes: real lines, one pixel wide (`tools/city/ink.py`, `scripts/lines.gdshader`). Round things: the same mesh once more, one pixel fatter, seen from the inside (`scripts/ink.gdshader`). Both fade out with distance.

## Tests
`tests/feel.tscn` movement, `tests/rules.tscn` the hard rules, `tests/map.tscn` the wrist map, `tests/city.tscn` a walk through the city, `tests/shots.tscn` pictures of every area.
