#!/usr/bin/env python3
"""
Build the script-generated Blender assets (no .blend source needed) into assets/models/.

    blender -b --python blender/build_generated.py                 # everything
    blender -b --python blender/build_generated.py -- professor    # only names containing "professor"

The twelve hand-modelled .blend exports are handled by export_glb.py and are left untouched here.
"""

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
OUT_DIR = os.path.join(os.path.dirname(HERE), "assets", "models")

# output file -> (module, function)
GENERATED = {
    "char_professor.glb": ("build_professor", "build"),
}


def build_generated(filters=None):
    os.makedirs(OUT_DIR, exist_ok=True)
    for out_name, (mod_name, fn_name) in GENERATED.items():
        if filters and not any(f in out_name for f in filters):
            continue
        mod = importlib.import_module(mod_name)
        getattr(mod, fn_name)(os.path.join(OUT_DIR, out_name))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    build_generated(argv)
