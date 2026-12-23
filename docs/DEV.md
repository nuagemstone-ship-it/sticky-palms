# Sticky Palms: notes for whoever works on this next

VR city sandbox for Quest 3, made in Godot (GL Compatibility + OpenXR). Everything in it is original.
Read `CLAUDE.md` first: it holds the owner's rules and the style.
Movement comes from Molehaul and must never change: `tests/gym` holds one of its caves and `tests/feel.tscn` checks that the numbers are identical.

## Size of things
The city is built at 0.68 of life-size: people are about 1.1 m tall, doors 1.6 m, a storey 1.9 m, a shop floor 2.3 m, a car 2.8 m long. The player is shrunk to match:
`Game.m` (0.68 by default) is how many city metres one of the player's own metres is, and `XROrigin3D.world_scale` is set to it. Every length and speed in player.gd and hand.gd is in the player's own metres times `Game.m`.
The eyes are about 0.78 own metres above the ground (0.53 in the city). Hands reach to about 0.95 city metres. `Gear.K` shrinks life-size models (guns, bag, loot) to the city.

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

## People and police
`tools/blender/people.py` one body with 34 parts of clothing, `tools/acts.py` 44 movements, baked into a texture. `scripts/folk.gd` draws everybody with three multimeshes, `person.gd` is one person, `crowd.gd` looks after all of them, `doll.gd` is a floppy body, `ways.gd` finds the way (`tools/ways.py` works out the free ground).
`scripts/law.gd` is what the police know: a crime counts when a witness has phoned, an alarm rings, a camera saw it or an officer sees it. `last` only changes when somebody really sees or hears the player. `cop.gd` is one officer.

## Places you can enter
`tools/city/rooms.py` furnishes them, `scripts/room.gd` is the base, `hideout.gd`, `store.gd`, `station.gd` make them work. Things with a job are listed as `r.thing(...)` and end up in `city/city.json`.

## Weapons
`tools/blender/guns.py` models and `models/guns.json` (where muzzle, magazine, slide are), `scripts/gun.gd` handles them, `fx.gd` flashes, holes, cases.

## Tests
`tests/feel.tscn` movement, `tests/size.tscn` every size and hands against the ground, `tests/guns.tscn` weapons, `tests/people.tscn` people, `tests/ways.tscn` walking, `tests/heist.tscn` robbing the store, getting away, being caught, `tests/perf.tscn` how long the scripts take, `tests/rules.tscn` the hard rules, `tests/map.tscn` the wrist map, `tests/city.tscn` a walk through the city, `tests/shots.tscn` pictures of every area.
