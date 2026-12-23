# Sticky Palms: hard rules

Read this before every step. Check every version against it before sending it.
Written by the owner on 22 December 2026. Where these rules disagree with anything said before, these win.

## RULE 1: ONLY THIS COMES FROM MOLEHAUL
- running, jumping, climbing and swimming
- holding and throwing things, and A or X to put them on my belt
- reaching over my shoulder for the bag
- the movement settings and fps screens
- saving, the test setup and the APK build

Everything else from Molehaul is out unless I ask for it. If you're not sure, leave it out and ask me.

## RULE 2: DELETE THESE NOW
- hold B or Y to go home
- the lost-and-found chest and anything else that brings my stuff back to me
- the spring and claw upgrades
- the trigger shortcut that drops loot in my bag. I put it in by hand.
- the magnet and the levels, if they're still in there

Then go through all the code and every screen yourself and delete whatever else breaks rule 1. Update the "How it works" screen to match, and use the free cards for the wrist map and what the stars mean.

## RULE 3: NO CHEAP WAY TO LOSE THE COPS
- No teleporting. I get home by running, climbing or driving.
- The game only moves me in three cases: I get caught and wake up in the cell, I die and wake up at the hideout, or I'm stuck or fall out of the map and land on the nearest street with my stars still on.
- Getting caught or dying always costs me the loot I'm carrying.
- If I drop my bag, it stays where it fell, and the cops can take it.
- Quitting doesn't save me. If I quit with stars, I come back to the same place with the same stars.
- With stars I can't sleep, sell loot or change the movement settings.
- If the cops see me go into my hideout, they come in after me.

## RULE 4: PROVE IT
- Add a test that fails if the game ever moves me more than 3 metres at once outside those three cases.
- Add a test that tries to lose the stars by quitting, sleeping or selling loot. None of them can work.
- With every version, send me a short list of everything that still comes from Molehaul, so I can say what has to go.

## STYLE: SIMPLE AND CARTOONY (22 December 2026, 22:42; replaces the style he sent a minute earlier)
Make the whole game way less detailed and clearly cartoony, like Fortnite but simpler, in a modern city like Leonida. Where this disagrees with anything I said before, follow this.

- Way less detail: clean, almost flat colors instead of realistic textures. No grain, dirt, stains or cracks. Roads, walls and sand are smooth colors with a few big, soft shapes. Brick walls only show a few bricks here and there.
- Fewer, bigger shapes: simple windows, signs and props. If I can't see a detail from 5 meters away, leave it out.
- Bright, happy colors: blue sky, green trees, colorful stores and hotels.
- Exaggerated shapes: chunky cars, curvy palm trees, puffy clouds, big funny signs.
- People and cops: big heads, hands and feet, and simple faces with big expressions. Still adults in normal clothes and uniforms.
- Animations with personality: bouncy walks, panicked running, floppy ragdolls.
- Guns: simple and chunky, but I can still tell which one it is, and all the moving parts work.

It still must not look like the cave game. Keep the smooth light and smooth round shapes: no black outlines, no cel shading, no sharp facets, no rock paint, no wooden signs.

Don't rebuild the city. Change the textures and colors once for everything, then use this style for everything you make next. Send me the same street before and after.

He added right after: "but not simple like not many objects just the textures and outlines". So: simple surfaces and simple outer shapes, but still lots of objects in the city.

### His notes on the first pictures of this style (22 December 2026, 23:04, newest, wins over everything above)
"okayyy soooo i hate the trees make them like the photo i sent also add subtle like 1 thicness cell shading or even smaller not even cell shading just an outline and make the water better the foam is like weird the sand is also something the spikey trees the leaves are like weird the grass should look like ( picture 2 ) and picture 3 i love it its sooooo good also in the hideout like overall make it less bland like a paper map of the city something like that so include the changes i love the shadows but like sand grass should be one color or like a invisible and only visible from far away gradient so enroll the changes send me photos and ill tell you to iunclude the artstlye fully"

What that means here:
- Trees: the OLD tree model, exactly the one in his photo (23:11: "just use the old model thats on the pic"). It is `tree()` in tools/blender/green.py with the leaf picture from tools/leaves.py. Never change it.
- Bushes and flower pots: only smooth round green shapes, a bit darker at the bottom. The pink and red flowers and the small spiky plant stay (23:09). He then said "love it but the plants could also get a little bushy" (23:17), so bushes now have the same bunches of leaves as the trees.
- One very thin, subtle outline (1 pixel or less) on everything. Still no cel shading. This replaces "no black outlines".
- Sea: better water, better foam. Sand and grass: one colour, with at most a gradient you only notice from far away. Grass in the green of his second photo (the park).
- Palms: about 8 big, thick, curved, dark green leaves. Brown trunks, never white (23:09).
- Picture 3 is the hotels on Flamingo Drive AT NIGHT (he sent it again at 23:08: "just saying i love what this is"). The night look stays exactly like that. Keep the shadows.
- Hideout: less bland, with a paper map of the city and other things to look at.
- Then send pictures and wait for his OK before the style goes into everything else.

### After his first test on the headset (v0.0.1, 23 December 2026, 00:26, newest)
"i had to change speed and jump to 1/5 and gravity to 5/5 to feel more real and grounded i also felt that the world was too small like i mean i felt gigantic like in a toy world so think about that i want real scaling or player size like changer and ive experienced many bad things with the map first of all on roads and many other places my hand phased through the ground ... i couldnt put it back ... the cars were ugly but youve fixed them it seems ... mostly the sizing and i want real gun feel btw"
And before that (22 December, 23:56 to 00:04): "dont make voices yet just make a 0.1v for now with at least working guns and other stuff and robbery etc", "lets do polsihing later", "just dont go rouge ;)", "if you see the credit usage at like 90% try to finish up everything that will be fast".

What that means here:
- One of his metres is 0.68 metres of the city (`Game.m`): doors, cars and people are life-size. "Your size" in the hideout goes from a huge city (0.50) to a toy town (1.0). Anything he has to reach hangs at most 0.95 city metres above the floor, buttons at about 0.7.
- The middle step of speed, jump and gravity is what he set himself (slow, low, heavy). Molehaul's numbers stay in `Game.MOLEHAUL` for the test.
- Solid ground is laid in pieces of at most 5.5 metres and hands look twice (`tests/size.gd`), so no hand can go through it.
- Weapons: weight, kick, two hands, everything reloaded by hand.
- No voices yet. Polishing later.

---

# Notes that follow from the rules (written by Claude, for the next step)
- Only `Player.wake_up(where, why)` may move the player, and `why` is one of CAUGHT, DIED, STUCK. `tests/rules.gd` checks it, in the game and in the code.
- The game always starts you where you stopped playing, stars or not. A brand new game starts in the hideout.
- The movement functions in `scripts/player.gd` and `scripts/hand.gd` stay exactly as they are; `tests/feel.gd` compares them with Molehaul (with Molehaul's numbers and size). The normal numbers are his own, see above.
- Still valid from earlier: the look he approved (light levels stay as they are), three-fingered black gloves, nothing glued to his view, never under 72 fps on Quest 3, everything original, APK only, one link that is always the newest.
- The list for him is in `docs/FROM_MOLEHAUL.md`. Update it with every version.
- The four pictures he sent (22 December) are for the mood and what stands around: turquoise sea with glitter, green trees next to the palms, power lines, metal roofs, parked cars, lots of signs. The surfaces follow the style above. Never their names, signs, logos or people.
