"""Builds every model of the game: python tools/blender/build.py   (needs: pip install bpy numpy scikit-image)
Then run tools/bake.gd to turn them into res://models/*.res"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import ores, gear, nature, camp, sea, things, places, fish, deep
if __name__ == "__main__":
    only = sys.argv[1:]; J_ = dict(ores=lambda: (ores.all_ores(), ores.loot()), gear=gear.all_gear, nature=nature.all_nature, camp=camp.all_camp, sea=sea.all_sea, things=things.all_things, places=places.all_places, fish=fish.all_fish, deep=deep.all_deep)
    [J_[k]() for k in (only or J_)]
    report()
