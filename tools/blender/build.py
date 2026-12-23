"""Builds the models: python tools/blender/build.py [module ...]   (needs: pip install bpy numpy scikit-image)
Then run tools/bake.gd to turn them into res://models/*.res"""
import sys, os, importlib; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
MODS = ["hands", "street", "gear", "loft", "tunnel", "green", "figures", "cars", "people", "guns", "shop"]
if __name__ == "__main__":
    want = sys.argv[1:] or MODS
    for m in want: getattr(importlib.import_module(m), "all_" + m)()
    report()
