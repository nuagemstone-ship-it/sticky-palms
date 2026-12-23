# Ragyard: what the owner wants (newest wins)

- **Ragdoll GORE sim** (23 December 2026, 16:33): stylized, brutal and heavy, black, white and grey. No blood, nothing wet or realistic. "i'm not a child stop saying dumb shit": no cute theme, no jokes, no silly names.
- **Order** (16:53): movement first, copied exactly from molehaul and tested. Then ragdoll and guns, bullets and ripping, skeleton, slicing, x-ray, organs. First APK as soon as movement, one dummy and the pistol work.
- **Inside**: dark, solid, rough torn edges, dark fibers that stretch and snap. No white rubber, no gooey strings. A full skeleton that follows the ragdoll. He loves the inside, the bullet holes and the weapons as they are.
- **Bullets**: small hole in, bigger torn hole out, strong guns go on into what is behind. They chip and crack bones. Lots of damage in one place opens the body. Shotgun up close does far more than from far away.
- **Ripping**: hands, forearms, arms, head, body at the waist. Stretches, cracks, tears, strong vibration, a broken bone end sticks out.
- **Slicing**: exact angle and place. Fast goes through, medium gets stuck, slow only cuts the skin. Both halves are ragdolls, show the cut bone and can be cut again.
- **Reactions**: hits push the exact part. Broken arms hang loose. Dummies stagger, try to stay up, then fall.
- **Guns and sound**: realistic sizes, dark metal and wood, strong recoil, flash, smoke, casings, loading by hand. Loud shots with echo, deep hits, bone cracks. Nothing soft or funny. All sounds made by us, and good.
- **X-ray**: a button on the wrist. Skeleton through the skin, broken bones light up, one thin unbroken outline round the body.
- **FPS**: never under 72 with 4 dummies (the real number is on the settings board). Bones only where a body is open or in x-ray. Limit and clean up old pieces.
- **Later**: heart, lungs, stomach and brain as simple solid shapes that can fall out and be picked up.
- **Fixes he asked for**: skull with two clean dark sockets and a smaller jaw. Ground without hard straight lines or squares. The body is its own character: own face shape, no square chest patch. You look like the dummies.
- **The place**: a flat plate with weapons lying on the ground, a spawn and respawn area for the dummies, scenarios like a high building to push them off.
- **Movement**: the code in `player.gd` and `paw.gd` is copied from his game molehaul. Do not change how it feels or its numbers: jump 1.15, push 1.0, max speed 10, gravity 8.5, air 0.35, friction 4, keep 0.35, snap 0.55, push memory 0.18 s, grab window 0.22 s. Board with 5 steps for speed, jump and gravity.
- **Nothing else** from his other games: no models, no look, no sounds (16:12, 16:17). Never push to molehaul.
- Everything original: no names, characters, maps, logos or music of other games. No voices. Nothing glued to the view. Saves by itself.
- Look: low-poly facets with a soft brush, dark outlines on objects, coloured haze, dark corners, glowing windows.
- APK only, one link that is always the newest. Every push to main tests, builds, signs and publishes.
- He wants pictures often: models, snap points, areas.

# How it is built
- `tools/blender/*.py` (needs `pip install bpy scipy`) write `.mdl/*.mdl`, `godot --headless -s tools/import_models.gd` turns them into `models/*.res`. Sounds: `tools/make_audio.py`.
- `dummy.gd` ragdoll (joints straight on the physics server, so a joint can be made in any pose), `flesh.gd` real mesh cutting, `body_mesh.gd` + `shaders/skin.gdshaderinc` draw a body from 15 bone poses in one go.
- `item.gd` everything you hold; `gun.gd`, `shots.gd`, `blade.gd`, `gadget.gd`, `force.gd`; numbers in `arms.gd`.
- `pace.gd` measures the real frame rate (shown on the settings board) and gives up small things if it drops.
- `yard.gd` places everything; `jobs.gd` is the loop.
- Custom vertex data must be floats: byte formats arrive with only one number in the Compatibility renderer.
- Before a push: `tests/play.tscn` at HZ=72, 90 and 120 (`--fixed-fps` the same), then `tests/shots.tscn` and look at the pictures.
- `tests/soak.tscn` (SEED=, SECS=): minutes of random chaos, must end without a script error. `tests/fit.tscn`: solid shapes against the skin. `tests/cost.tscn`: draw calls. `tools/blender/poke.py`: bones that stick out of the skin.
- Anything that frees a physics body must call `Hold.release(body)` first, or the game can crash.
- Never tested on a real headset by me: say so.
