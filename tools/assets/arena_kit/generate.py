"""Desert arena kit, modern-remake look (ADR 0016 item 6, look round 2). One GLB per piece in
`game/assets/generated/arena_kit/`: rock formations (`mesa_wide`, `mesa_tall`, `butte`, `spire`,
`ridge`; material `rock` -> strata shader), gameplay dressing matching prefab footprints
(`fence`, `tank`, `ramp_wood`, `weapon_crate`, `crate_pad`) and scenery (`saguaro_a..c`,
`pole_line`, `billboard`) and the destructible gas station (T-048, `_station.py`: `gas_station`,
`gas_station_glass`, `gas_station_canopy`, `gas_station_sign`, `gas_station_ruin`). Original
1970s-Americana designs, CC0.

Run via: ./scripts/build-assets.sh arena_kit   (CARWARS_PREVIEW=<dir> renders previews)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy

import _mesh_kit as mk
from _blender_common import out_dir, reset_scene
from _buildings import billboard
from _station import STATION_COLOURS, canopy, canopy_fallen, glass, ruin, sign, station
from _props import crate_pad, fence, open_container, pole_line, ramp_wood, saguaro, tank, weapon_crate
from _terrain import FORMATIONS, formation
from _ao_bake import bake_ao_into_base_color, bake_ao_vertex_colors

BUDGETS = {"formation": 6000, "prop": 8000, "set_piece": 14000}
# T-038: baked AO. Formations keep vertex colours (Godot swaps `rock` for surface_rock.tres);
# props / set pieces get colour x AO textures (name -> size).
BAKE_TEXTURE = {"gas_station": 1024, "gas_station_canopy": 512, "gas_station_sign": 512,
                "gas_station_ruin": 1024, "gas_station_canopy_fallen": 512, "tank": 512, "billboard": 512}
mk.MATERIAL_SPECS.update(STATION_COLOURS)


def _finish(name, objs, budget):
    mk.bake_transforms(objs)
    obj = mk.join(objs, name) if len(objs) > 1 else objs[0]
    obj.name = name
    mk.shade_sharp(obj, 35.0)
    tris = mk.triangle_count(obj)
    if tris > budget:
        raise SystemExit(f"{name}: {tris} triangles > budget {budget}")
    return obj, tris


def pieces():
    for name, (seed, radius, height, bands, kw) in FORMATIONS.items():
        yield name, "formation", lambda m, s=seed, r=radius, h=height, b=bands, k=kw: [
            formation("rock", random.Random(s), m, r, h, b, **k)]
    yield "fence", "prop", lambda m: fence(random.Random(5), m)
    yield "tank", "prop", lambda m: tank(random.Random(6), m)
    yield "ramp_wood", "prop", lambda m: ramp_wood(random.Random(7), m)
    yield "weapon_crate", "prop", lambda m: weapon_crate(random.Random(11), m)
    yield "crate_pad", "prop", lambda m: crate_pad(random.Random(12), m)
    yield "open_container", "prop", lambda m: open_container(random.Random(13), m)
    for i, h in enumerate((7.5, 9.0, 5.5)):
        yield f"saguaro_{'abc'[i]}", "prop", lambda m, i=i, h=h: saguaro(random.Random(70 + i), m, h)
    yield "pole_line", "set_piece", lambda m: pole_line(random.Random(8), m)
    yield "billboard", "prop", lambda m: billboard(random.Random(9), m)
    yield "gas_station", "set_piece", lambda m: station(random.Random(10), m)
    yield "gas_station_glass", "prop", lambda m: glass(random.Random(14), m)
    yield "gas_station_canopy", "prop", lambda m: canopy(random.Random(15), m)
    yield "gas_station_sign", "prop", lambda m: sign(random.Random(16), m)
    yield "gas_station_ruin", "set_piece", lambda m: ruin(random.Random(17), m)
    yield "gas_station_canopy_fallen", "prop", lambda m: canopy_fallen(random.Random(18), m)


def main():
    out = out_dir()
    only = os.environ.get("CARWARS_ONLY")
    preview = os.environ.get("CARWARS_PREVIEW")
    for name, kind, build in pieces():
        if only and name not in only.split(","):
            continue
        reset_scene()
        mats = mk.make_materials()
        obj, tris = _finish(name, build(mats), BUDGETS[kind])
        vcol = "NONE"
        if os.environ.get("CARWARS_NO_BAKE") != "1":
            if kind == "formation":
                bake_ao_vertex_colors(obj)
                vcol = "ACTIVE"
            elif name in BAKE_TEXTURE:
                bake_ao_into_base_color(obj, size=BAKE_TEXTURE[name], grime=False, distance=3.0)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        path = os.path.join(out, f"{name}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=True, export_yup=True, export_extras=False,
                                  export_vertex_color=vcol)
        print(f"generated {path} ({tris} triangles)")
        if preview:
            from _preview import render_views
            size = max(obj.dimensions)
            render_views(os.path.join(preview, name), obj.dimensions.z * 0.4, size * 1.7,
                         {"front": -30.0})


main()
