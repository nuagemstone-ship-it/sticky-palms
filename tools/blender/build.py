"""Builds the models: python tools/blender/build.py [module ...]   (pip install bpy numpy scikit-image fast_simplification), then ONLY=models tools/bake.gd"""
import sys, os, importlib; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
if __name__ == "__main__":
    for m in sys.argv[1:] or ["nature", "animals", "things", "places"]: getattr(importlib.import_module(m), "all_" + m)()
    report()
