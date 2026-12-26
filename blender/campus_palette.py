"""
Named materials shared by every campus prop. Godot swaps each one for a richer
shared material of the same name (scripts/world/campus_materials.gd), so the
.glb files stay tiny; the colours here are the fallback and the reference.
"""

from northwing_kit import mat

# name: (sRGB colour, roughness, metallic, emission colour or None, emission strength)
PALETTE = {
    "Mahogany": ((0.29, 0.125, 0.075), 0.42, 0.0, None, 0.0),
    "Walnut": ((0.17, 0.095, 0.055), 0.48, 0.0, None, 0.0),
    "Oak": ((0.40, 0.27, 0.15), 0.55, 0.0, None, 0.0),
    "Ebony": ((0.055, 0.045, 0.04), 0.35, 0.0, None, 0.0),
    "CrateWood": ((0.46, 0.35, 0.22), 0.85, 0.0, None, 0.0),
    "Bark": ((0.15, 0.09, 0.055), 0.95, 0.0, None, 0.0),
    "Brass": ((0.80, 0.62, 0.28), 0.28, 0.9, None, 0.0),
    "Gilt": ((0.78, 0.60, 0.24), 0.36, 0.85, None, 0.0),
    "Silver": ((0.78, 0.79, 0.80), 0.20, 0.92, None, 0.0),
    "Iron": ((0.085, 0.085, 0.09), 0.48, 0.75, None, 0.0),
    "LeatherOxblood": ((0.33, 0.08, 0.07), 0.40, 0.0, None, 0.0),
    "LeatherGreen": ((0.09, 0.19, 0.12), 0.50, 0.0, None, 0.0),
    "LeatherBrown": ((0.26, 0.15, 0.08), 0.46, 0.0, None, 0.0),
    "Velvet": ((0.27, 0.06, 0.075), 0.95, 0.0, None, 0.0),
    "VelvetGreen": ((0.07, 0.17, 0.11), 0.95, 0.0, None, 0.0),
    "Baize": ((0.06, 0.24, 0.13), 0.96, 0.0, None, 0.0),
    "Stone": ((0.52, 0.49, 0.44), 0.86, 0.0, None, 0.0),
    "StoneDark": ((0.30, 0.285, 0.265), 0.88, 0.0, None, 0.0),
    "Brick": ((0.38, 0.17, 0.12), 0.90, 0.0, None, 0.0),
    "Soot": ((0.03, 0.027, 0.025), 0.97, 0.0, None, 0.0),
    "China": ((0.90, 0.88, 0.82), 0.22, 0.0, None, 0.0),
    "Paper": ((0.84, 0.78, 0.63), 0.90, 0.0, None, 0.0),
    "Ivory": ((0.86, 0.82, 0.70), 0.40, 0.0, None, 0.0),
    "Wax": ((0.90, 0.86, 0.74), 0.60, 0.0, None, 0.0),
    "Rope": ((0.58, 0.48, 0.31), 0.95, 0.0, None, 0.0),
    "Shellac": ((0.03, 0.03, 0.035), 0.18, 0.0, None, 0.0),
    "Bakelite": ((0.07, 0.06, 0.055), 0.26, 0.0, None, 0.0),
    "RadioCloth": ((0.42, 0.33, 0.20), 0.95, 0.0, None, 0.0),
    "Soapstone": ((0.36, 0.42, 0.38), 0.55, 0.0, None, 0.0),
    "GlobeMap": ((0.36, 0.44, 0.38), 0.42, 0.0, None, 0.0),
    "ClockFace": ((0.90, 0.86, 0.74), 0.55, 0.0, None, 0.0),
    "Canvas": ((0.20, 0.15, 0.11), 0.70, 0.0, None, 0.0),
    "BookRed": ((0.42, 0.10, 0.09), 0.70, 0.0, None, 0.0),
    "BookGreen": ((0.10, 0.23, 0.15), 0.72, 0.0, None, 0.0),
    "BookNavy": ((0.10, 0.15, 0.27), 0.72, 0.0, None, 0.0),
    "BookOchre": ((0.52, 0.37, 0.16), 0.66, 0.0, None, 0.0),
    "BookCalf": ((0.30, 0.19, 0.11), 0.74, 0.0, None, 0.0),
    "BookBlack": ((0.07, 0.065, 0.07), 0.60, 0.0, None, 0.0),
    # glowing parts (Godot animates their energy)
    "LampGlass": ((1.0, 0.86, 0.58), 0.25, 0.0, (1.0, 0.80, 0.45), 2.2),
    "BankerGlass": ((0.10, 0.42, 0.24), 0.18, 0.0, (0.16, 0.62, 0.32), 1.3),
    "DialGlow": ((0.98, 0.74, 0.34), 0.25, 0.0, (1.0, 0.68, 0.26), 1.8),
    "TubeGlow": ((1.0, 0.56, 0.20), 0.30, 0.0, (1.0, 0.50, 0.16), 1.4),
    "Ember": ((0.90, 0.30, 0.06), 0.60, 0.0, (1.0, 0.36, 0.08), 1.8),
    "CandleFlame": ((1.0, 0.80, 0.40), 0.40, 0.0, (1.0, 0.72, 0.30), 2.4),
    "CrateSeam": ((0.46, 0.34, 0.88), 0.25, 0.0, (0.56, 0.42, 0.96), 1.8),
    "LeadedGlass": ((0.16, 0.20, 0.27), 0.12, 0.0, (0.20, 0.26, 0.36), 0.5),
    "Glass": ((0.75, 0.82, 0.84), 0.06, 0.0, None, 0.0),
}


def M(name):
    color, rough, metal, em, em_s = PALETTE[name]
    return mat(name, color, rough=rough, metal=metal, emission=em, em_strength=em_s, alpha=0.18 if name == "Glass" else 1.0)
