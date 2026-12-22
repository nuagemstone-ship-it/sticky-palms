class_name Person
extends RefCounted
## One person: what they are doing, how they feel, and what they do when something happens.

## eyes open, brows up, brows angry (+) or sad (-), mouth wide, mouth open, smile (+) or frown (-)
const MOODS: Dictionary = {
	"fine": [1.0, 0.0, -0.05, 0.45, 0.0, 0.35], "happy": [1.0, 0.45, -0.15, 0.95, 0.35, 1.0], "laugh": [0.05, 0.9, -0.2, 1.0, 1.0, 1.0], "talk": [1.0, 0.25, 0.0, 0.45, 0.5, 0.3], "bored": [0.62, -0.1, -0.1, 0.35, 0.0, -0.1],
	"wow": [1.25, 1.1, -0.1, 0.25, 0.9, 0.0], "scared": [1.32, 1.0, -1.0, 0.75, 0.95, -0.6], "worry": [1.15, 0.7, -0.9, 0.55, 0.12, -0.8], "angry": [0.85, -0.35, 1.0, 0.8, 0.45, -0.9], "mean": [0.75, -0.4, 0.9, 0.6, 0.0, -0.6], "out": [0.0, 0.2, -0.4, 0.3, 0.25, -0.3], "ouch": [0.05, 0.3, -0.9, 0.9, 0.7, -0.7],
}
