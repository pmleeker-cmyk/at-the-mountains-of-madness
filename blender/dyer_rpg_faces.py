"""Faces to choose from for the RPG's Prof. Dyer. Each is a set of MakeHuman controls, a skin mix, hair and brows."""
def sides(d):
    out = {}
    for k, v in d.items():
        if "/*-" in k: out.update({k.replace("/*-", f"/{s}-"): v for s in "lr"})
        else: out[k] = v
    return out
DARK = ((.030, .019, .012), (.27, .185, .125)); BROWN = ((.05, .03, .018), (.34, .22, .13)); GREYING = ((.06, .052, .046), (.42, .38, .34)); SILVER = ((.17, .165, .16), (.66, .64, .61)); SANDY = ((.10, .062, .032), (.50, .36, .21))
BASE = {"torso/torso-vshape-decr": .2, "stomach/stomach-tone-decr": .3, "eyes/*-eye-scale-incr": .22, "mouth/mouth-angles-up": .22, "ears/*-ear-wing-decr": .35, "ears/*-ear-scale-decr": .15}
FACES = {
    # old: how much of the lined skin; age, muscle and weight feed the body
    "A": dict(age=.62, muscle=.56, weight=.46, skin=(.45, .45, .10), hair="short04", tint=DARK, brows="eyebrow001", shape={
        "head/head-rectangular": .30, "chin/chin-jaw-drop-decr": .1, "chin/chin-width-incr": .15, "chin/chin-prominent-incr": .25, "chin/chin-bones-incr": .25, "cheek/*-cheek-bones-incr": .3,
        "cheek/*-cheek-volume-decr": .2, "nose/nose-hump-incr": .1, "nose/nose-scale-vert-incr": .05, "nose/nose-width2-decr": .15, "eyebrows/eyebrows-trans-forward": .2, "mouth/mouth-scale-horiz-incr": .1}),
    "B": dict(age=.64, muscle=.50, weight=.50, skin=(.30, .50, .20), hair="culturalibre_hair_02", tint=BROWN, brows="eyebrow007", shape={
        "head/head-oval": .45, "chin/chin-width-incr": .05, "cheek/*-cheek-bones-incr": .15, "nose/nose-hump-incr": .15, "nose/nose-point-up": .1, "mouth/mouth-angles-up": .15, "mouth/mouth-laugh-lines-in": .25,
        "eyebrows/eyebrows-angle-down": .1, "eyebrows/eyebrows-trans-up": .15}),
    "C": dict(age=.63, muscle=.62, weight=.52, skin=(.20, .50, .30), hair="short04", tint=GREYING, brows="eyebrow009", shape={
        "head/head-square": .45, "chin/chin-width-incr": .30, "chin/chin-prominent-incr": .3, "chin/chin-cleft-incr": .35, "chin/chin-bones-incr": .35, "cheek/*-cheek-bones-incr": .2, "eyebrows/eyebrows-trans-forward": .3,
        "nose/nose-scale-horiz-incr": .1, "nose/nose-hump-incr": .2, "neck/neck-scale-horiz-incr": .1, "mouth/mouth-laugh-lines-in": .3}),
    "D": dict(age=.58, muscle=.55, weight=.44, skin=(.60, .35, .05), hair="culturalibre_hair_02", tint=DARK, brows="eyebrow010", shape={
        "head/head-invertedtriangular": .25, "head/head-rectangular": .15, "cheek/*-cheek-bones-incr": .45, "cheek/*-cheek-volume-decr": .3, "chin/chin-prominent-incr": .2, "chin/chin-cleft-incr": .2,
        "nose/nose-width2-decr": .2, "nose/nose-width3-decr": .15, "eyebrows/eyebrows-angle-up": .1, "mouth/mouth-lowerlip-volume-incr": .1}),
    "E": dict(age=.72, muscle=.52, weight=.48, skin=(.10, .45, .45), hair="short04", tint=SILVER, brows="eyebrow005", shape={
        "head/head-rectangular": .25, "head/head-oval": .15, "cheek/*-cheek-bones-incr": .35, "cheek/*-cheek-volume-decr": .1, "chin/chin-width-incr": .12, "chin/chin-prominent-incr": .2, "nose/nose-hump-incr": .2,
        "mouth/mouth-laugh-lines-in": .35, "mouth/mouth-angles-up": .1, "eyes/*-eye-bag-incr": .15}),
    "F": dict(age=.66, muscle=.50, weight=.56, skin=(.25, .50, .25), hair="short04", tint=SANDY, brows="eyebrow012", shape={
        "head/head-round": .15, "head/head-oval": .25, "chin/chin-width-incr": .1, "chin/chin-prominent-incr": .1, "cheek/*-cheek-volume-incr": .05, "nose/nose-point-width-incr": .1, "mouth/mouth-angles-up": .25,
        "mouth/mouth-laugh-lines-in": .25, "eyebrows/eyebrows-trans-up": .2, "eyebrows/eyebrows-angle-down": .15}),
}
# Paul's choice, December 30, 2026: C's face, D's hair, and a beard
FACES["dyer"] = dict(FACES["C"], hair=FACES["D"]["hair"], tint=FACES["D"]["tint"], brows="eyebrow009", beard=True)
def face(name):
    f = dict(FACES[name]); sh = dict(BASE)
    for k, v in f["shape"].items(): sh[k] = sh.get(k, 0) + v
    f["shape"] = sides(sh); return f
