class_name Place
extends Node3D
## Anywhere you can walk around in: the city, or a test level.

func water_level(_p: Vector3) -> float:
	return -INF


func ground_sound(_p: Vector3) -> String:
	return "step_hard"


## How hard the thing under p throws you back up. 0 = it doesn't.
func bounce_at(_p: Vector3) -> float:
	return 0.0


## Is there a wall where p is?
func inside_solid(_p: Vector3) -> bool:
	return false


## Deeper than this you have fallen out of the world.
func bottom() -> float:
	return -INF


## A free spot on the pavement closest to p, at head height.
func nearest_street(p: Vector3) -> Vector3:
	return p
