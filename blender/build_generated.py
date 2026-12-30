#!/usr/bin/env python3
"""
Build the script-generated Blender assets (no .blend source needed) into assets/models/.

    blender -b --python blender/build_generated.py                 # everything
    blender -b --python blender/build_generated.py -- professor    # only names containing "professor"

The ten hand-modelled .blend exports are handled by export_glb.py and are left untouched here.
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
    "char_dyer.glb": ("build_dyer", "build"),
    # Mythos creatures of the expedition chapters
    "creature_migo.glb": ("build_creatures", "build_migo"),
    "creature_polyp.glb": ("build_creatures", "build_polyp"),
    "creature_jenkin.glb": ("build_creatures", "build_jenkin"),
    "creature_nightgaunt.glb": ("build_creatures", "build_nightgaunt"),
    # The two hero creatures: the Shoggoth and the Awakened Elder Thing
    "creature_shoggoth.glb": ("build_hero_creatures", "build_shoggoth"),
    "creature_elder_thing.glb": ("build_hero_creatures", "build_elder_thing"),
    # Professor's Study and fittings shared by all three campus rooms
    "prop_campus_wingback.glb": ("build_campus_study", "build_wingback"),
    "prop_campus_fireplace.glb": ("build_campus_study", "build_fireplace"),
    "prop_campus_desk.glb": ("build_campus_study", "build_desk"),
    "prop_campus_grandfather_clock.glb": ("build_campus_study", "build_grandfather_clock"),
    "prop_campus_globe.glb": ("build_campus_study", "build_globe"),
    "prop_campus_radio.glb": ("build_campus_study", "build_radio"),
    "prop_campus_vitrine.glb": ("build_campus_study", "build_vitrine"),
    "prop_campus_crate.glb": ("build_campus_study", "build_crate"),
    "prop_campus_door.glb": ("build_campus_study", "build_door"),
    "prop_campus_bookcase.glb": ("build_campus_study", "build_bookcase"),
    "prop_campus_stack_lower.glb": ("build_campus_study", "build_stack_lower"),
    "prop_campus_stack_upper.glb": ("build_campus_study", "build_stack_upper"),
    "prop_campus_chandelier.glb": ("build_campus_study", "build_chandelier"),
    "prop_campus_sconce.glb": ("build_campus_study", "build_sconce"),
    # Small hero props that dress the campus rooms
    "prop_campus_mail_tray.glb": ("build_campus_heroes", "build_mail_tray"),
    "prop_campus_armillary.glb": ("build_campus_heroes", "build_armillary"),
    "prop_campus_library_ladder.glb": ("build_campus_heroes", "build_library_ladder"),
    # Orne Memorial Library
    "prop_campus_alcove.glb": ("build_campus_library", "build_alcove"),
    "prop_campus_cage_gate.glb": ("build_campus_library", "build_cage_gate"),
    "prop_campus_card_catalog.glb": ("build_campus_library", "build_card_catalog"),
    "prop_campus_reading_table.glb": ("build_campus_library", "build_reading_table"),
    "prop_campus_lectern.glb": ("build_campus_library", "build_lectern"),
    "prop_campus_mezzanine.glb": ("build_campus_library", "build_mezzanine"),
    "prop_campus_spiral_stair.glb": ("build_campus_library", "build_spiral_stair"),
    # Faculty Lounge
    "prop_campus_chesterfield.glb": ("build_campus_lounge", "build_chesterfield"),
    "prop_campus_chess_table.glb": ("build_campus_lounge", "build_chess_table"),
    "prop_campus_hearth.glb": ("build_campus_lounge", "build_hearth"),
    "prop_campus_sideboard.glb": ("build_campus_lounge", "build_sideboard"),
    "prop_campus_gramophone.glb": ("build_campus_lounge", "build_gramophone"),
    "prop_campus_portrait_frame.glb": ("build_campus_lounge", "build_portrait_frame"),
    "prop_campus_coffee_table.glb": ("build_campus_lounge", "build_coffee_table"),
    "prop_campus_ottoman.glb": ("build_campus_lounge", "build_ottoman"),
    # Chapter V: coastal Innsmouth
    "prop_innsmouth_gambrel_facade.glb": ("build_innsmouth", "build_gambrel_facade"),
    "prop_innsmouth_wharf_pilings.glb": ("build_innsmouth", "build_wharf_pilings"),
    "prop_innsmouth_gilman_door.glb": ("build_innsmouth", "build_gilman_door"),
    "prop_innsmouth_reef_beacon.glb": ("build_innsmouth", "build_reef_beacon"),
    "prop_innsmouth_tide_surge.glb": ("build_innsmouth", "build_tide_surge"),
    # Chapter VI: autumn Dunwich
    "prop_dunwich_stone_wall.glb": ("build_dunwich", "build_stone_wall"),
    "prop_dunwich_stone_wall_gap.glb": ("build_dunwich", "build_stone_wall_gap"),
    "prop_dunwich_monolith.glb": ("build_dunwich", "build_monolith"),
    "prop_dunwich_altar_ring.glb": ("build_dunwich", "build_altar_ring"),
    "prop_dunwich_elm.glb": ("build_dunwich", "build_elm"),
    "prop_dunwich_whateley_porch.glb": ("build_dunwich", "build_whateley_porch"),
    # Chapter VII: glacial Commoriom beneath Mount Voormithadreth
    "prop_commoriom_ice_arch.glb": ("build_commoriom_stregoicavar", "build_ice_arch"),
    "prop_commoriom_obsidian_pillar.glb": ("build_commoriom_stregoicavar", "build_obsidian_pillar"),
    "prop_commoriom_toad_idol.glb": ("build_commoriom_stregoicavar", "build_toad_idol"),
    "prop_commoriom_glacier_spire.glb": ("build_commoriom_stregoicavar", "build_glacier_spire"),
    "prop_commoriom_brazier.glb": ("build_commoriom_stregoicavar", "build_brazier"),
    # Chapter VIII: the Black Stone of Stregoicavar
    "prop_stregoicavar_black_stone.glb": ("build_commoriom_stregoicavar", "build_black_stone"),
    "prop_stregoicavar_pine.glb": ("build_commoriom_stregoicavar", "build_pine"),
    "prop_stregoicavar_ruin_wall.glb": ("build_commoriom_stregoicavar", "build_ruin_wall"),
    "prop_stregoicavar_watch_fire.glb": ("build_commoriom_stregoicavar", "build_watch_fire"),
    "prop_stregoicavar_crag.glb": ("build_commoriom_stregoicavar", "build_crag"),
    # The Scholarly RPG: three faculty patrons and the Northwing Study's gear and commission props
    "char_armitage.glb": ("build_rpg_campus", "build_armitage"),
    "char_wilmarth.glb": ("build_rpg_campus", "build_wilmarth"),
    "char_pabodie.glb": ("build_rpg_campus", "build_pabodie"),
    "char_gedney.glb": ("build_rpg_campus", "build_gedney"),
    "char_mercer.glb": ("build_rpg_campus", "build_mercer"),
    "prop_rpg_mercer_satchel.glb": ("build_rpg_campus", "build_mercer_satchel"),
    "prop_rpg_newspaper_stick.glb": ("build_rpg_campus", "build_newspaper_stick"),
    "prop_rpg_coffee_cup.glb": ("build_rpg_campus", "build_coffee_cup"),
    "prop_rpg_commission_board.glb": ("build_rpg_campus", "build_commission_board"),
    "prop_rpg_condenser_lens.glb": ("build_rpg_campus", "build_condenser_lens"),
    "prop_rpg_ice_pick_rack.glb": ("build_rpg_campus", "build_ice_pick_rack"),
    "prop_rpg_darkroom_rack.glb": ("build_rpg_campus", "build_darkroom_rack"),
    "prop_rpg_coat_stand.glb": ("build_rpg_campus", "build_coat_stand"),
    # The eight Curio Vitrine relics, the five Orne Library study tomes and three field companions
    "prop_curio_pickman_camera.glb": ("build_rpg_relics_and_companions", "build_curio_pickman_camera"),
    "prop_curio_armitage_seal.glb": ("build_rpg_relics_and_companions", "build_curio_armitage_seal"),
    "prop_curio_pabodie_drill.glb": ("build_rpg_relics_and_companions", "build_curio_pabodie_drill"),
    "prop_curio_munoz_flask.glb": ("build_rpg_relics_and_companions", "build_curio_munoz_flask"),
    "prop_curio_innsmouth_tiara.glb": ("build_rpg_relics_and_companions", "build_curio_innsmouth_tiara"),
    "prop_curio_ibn_ghazi_phial.glb": ("build_rpg_relics_and_companions", "build_curio_ibn_ghazi_phial"),
    "prop_curio_eibon_seal.glb": ("build_rpg_relics_and_companions", "build_curio_eibon_seal"),
    "prop_curio_black_stone_shard.glb": ("build_rpg_relics_and_companions", "build_curio_black_stone_shard"),
    "prop_tome_eibon.glb": ("build_rpg_relics_and_companions", "build_tome_eibon"),
    "prop_tome_polar.glb": ("build_rpg_relics_and_companions", "build_tome_polar"),
    "prop_tome_almanac.glb": ("build_rpg_relics_and_companions", "build_tome_almanac"),
    "prop_tome_drill.glb": ("build_rpg_relics_and_companions", "build_tome_drill"),
    "prop_tome_von_junzt.glb": ("build_rpg_relics_and_companions", "build_tome_von_junzt"),
    "char_zadok.glb": ("build_rpg_relics_and_companions", "build_zadok"),
    "char_armitage_field.glb": ("build_rpg_relics_and_companions", "build_armitage_field"),
    "char_pabodie_field.glb": ("build_rpg_relics_and_companions", "build_pabodie_field"),
    # The creatures of Chapters V-VIII and the third field companion
    "creature_deep_one.glb": ("build_ch5_8_creatures_and_wilmarth", "build_deep_one"),
    "creature_dunwich_horror.glb": ("build_ch5_8_creatures_and_wilmarth", "build_dunwich_horror"),
    "creature_voormis.glb": ("build_ch5_8_creatures_and_wilmarth", "build_voormis"),
    "creature_black_stone_entity.glb": ("build_ch5_8_creatures_and_wilmarth", "build_black_stone_entity"),
    "char_wilmarth_field.glb": ("build_ch5_8_creatures_and_wilmarth", "build_wilmarth_field"),
    # Chapter I: Lake's Camp hero props (these replace code-built boxes in world_builder.gd)
    "prop_camp_sled.glb": ("build_camp_props", "build_sled"),
    "prop_camp_specimen_tarp.glb": ("build_camp_props", "build_specimen_tarp"),
    "prop_camp_workbench.glb": ("build_camp_props", "build_workbench"),
    "prop_camp_cairn.glb": ("build_camp_props", "build_cairn"),
    # Modular expedition architecture & prop kits (replace raw boxes in world_builder.gd)
    "kit_expedition_crate.glb": ("build_expedition_kits", "build_expedition_crate"),
    "kit_cyclopean_catwalk.glb": ("build_expedition_kits", "build_cyclopean_catwalk"),
    "kit_ice_shelf.glb": ("build_expedition_kits", "build_ice_shelf"),
    "kit_basalt_arch.glb": ("build_expedition_kits", "build_basalt_arch"),
    "tile_glacier_snow.glb": ("build_expedition_kits", "build_tile_glacier_snow"),
    "tile_cyclopean_flagstone.glb": ("build_expedition_kits", "build_tile_cyclopean_flagstone"),
    "kit_fg_cover_basalt.glb": ("build_expedition_kits", "build_fg_cover_basalt"),
    "kit_fg_silhouette_arch.glb": ("build_expedition_kits", "build_fg_silhouette_arch"),
    "kit_fg_cover_wharf.glb": ("build_expedition_kits", "build_fg_cover_wharf"),
    "kit_fg_cover_fieldstone.glb": ("build_expedition_kits", "build_fg_cover_fieldstone"),
    "kit_fg_cover_library.glb": ("build_expedition_kits", "build_fg_cover_library"),
    "kit_catwalk_corbel.glb": ("build_expedition_kits", "build_catwalk_corbel"),
    "kit_catwalk_pillar.glb": ("build_expedition_kits", "build_catwalk_pillar"),
    "kit_camp_stove.glb": ("build_expedition_kits", "build_camp_stove"),
    "kit_mural_frame.glb": ("build_expedition_kits", "build_mural_frame"),
    "kit_bulkhead_lever.glb": ("build_expedition_kits", "build_bulkhead_lever"),
    "kit_sea_beacon.glb": ("build_expedition_kits", "build_sea_beacon"),
    "kit_stair_steps.glb": ("build_expedition_kits", "build_stair_steps"),
    # v5.8 apparatus kits
    "kit_apparatus_zann_pipe.glb": ("build_expedition_kits", "build_apparatus_zann_pipe"),
    "kit_apparatus_gilman_sextant.glb": ("build_expedition_kits", "build_apparatus_gilman_sextant"),
    "kit_apparatus_yith_scroll.glb": ("build_expedition_kits", "build_apparatus_yith_scroll"),
    "kit_apparatus_u29_hydrophone.glb": ("build_expedition_kits", "build_apparatus_u29_hydrophone"),
    "kit_apparatus_geology_assay.glb": ("build_expedition_kits", "build_apparatus_geology_assay"),
    "kit_astral_pylon.glb": ("build_expedition_kits", "build_astral_pylon"),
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
