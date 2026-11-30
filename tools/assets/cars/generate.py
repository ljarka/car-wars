"""Generate combat-upgraded car GLBs from the CC0 Kenney Car Kit (ADR 0016 item 6).

Run via: ./scripts/build-assets.sh cars
Imports each base Kenney .glb, refines paint roughness/spec, upgrades the 4 wheels with chunky
combat tires & alloy rims (exact radius 0.30, preserving node names & pivots), and bolts on
vehicle-specific combat hardware (bullbars, roll cages, armor plates, exhausts, superchargers,
louvers, subwoofers, missile pods, dozer plow).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
from _blender_common import out_dir, reset_scene, triangle_count
from _parts import KitBuilder, build_combat_wheel_mesh, make_materials

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
KENNEY_DIR = os.path.join(REPO_ROOT, "game", "assets", "kenney_car-kit")
CAR_TRI_BUDGET = 4500


def refine_kenney_materials():
    """Give Kenney's flat chalky colormap a slightly sharper satin car-paint finish."""
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is None:
            continue
        bsdf.inputs["Roughness"].default_value = 0.42
        bsdf.inputs["Metallic"].default_value = 0.12


def upgrade_wheels(mats, width=0.34, hub_spike=False, tread_count=10):
    """Replace the 4 Kenney wheels in-place with combat wheels, keeping exact pivots & names."""
    wheel_names = [
        ("wheel-front-left", True),
        ("wheel-front-right", False),
        ("wheel-back-left", True),
        ("wheel-back-right", False),
    ]
    for wname, is_left in wheel_names:
        obj = bpy.data.objects.get(wname)
        if obj is None:
            continue
        # Shift wheel center slightly outward by 0.03 so beefier tires sit proud of the body.
        sign = 1.0 if is_left else -1.0
        base_x = sign * 0.47
        obj.location.x = base_x
        obj.location.z = 0.30
        old_mesh = obj.data
        obj.data = build_combat_wheel_mesh(
            f"{wname}_mesh", mats, radius=0.30, width=width,
            is_left=is_left, hub_spike=hub_spike, tread_count=tread_count,
        )
        if old_mesh.users == 0:
            bpy.data.meshes.remove(old_mesh)


# ---------------------------------------------------------------------------
# Per-vehicle combat kits (all coordinates in Blender Z-up; front is -Y)
# ---------------------------------------------------------------------------

def kit_prototype(kit: KitBuilder):
    """Armored street brawler (`sedan.glb` -> `prototype.glb`)."""
    # Front heavy bullbar + angled skid plate + amber tow hooks.
    kit.box((0.0, -1.30, 0.40), (1.36, 0.12, 0.14), mat="gunmetal")
    kit.tube((-0.62, -1.32, 0.34), (-0.62, -1.32, 0.72), 0.032, mat="gunmetal")
    kit.tube((0.62, -1.32, 0.34), (0.62, -1.32, 0.72), 0.032, mat="gunmetal")
    kit.tube((-0.64, -1.32, 0.70), (0.64, -1.32, 0.70), 0.030, mat="gunmetal")
    kit.tube((-0.34, -1.32, 0.36), (-0.34, -1.32, 0.72), 0.026, mat="gunmetal")
    kit.tube((0.34, -1.32, 0.36), (0.34, -1.32, 0.72), 0.026, mat="gunmetal")
    kit.wedge((0.0, -1.26, 0.24), (0.86, 0.20, 0.14), mat="armor_plate", slope_axis="y")
    kit.box((0.46, -1.37, 0.36), (0.06, 0.08, 0.09), mat="hazard_amber", mirror_x=True)

    # Recessed twin headlights (emissive) with dark bezels.
    kit.box((0.46, -1.26, 0.56), (0.28, 0.05, 0.12), mat="dark_trim", mirror_x=True)
    kit.box((0.46, -1.28, 0.56), (0.22, 0.03, 0.08), mat="headlight", mirror_x=True)

    # V8 supercharger blower bursting out of the hood.
    kit.box((0.0, -0.78, 0.78), (0.38, 0.42, 0.18), mat="gunmetal")
    kit.box((0.0, -0.80, 0.90), (0.34, 0.36, 0.12), mat="chrome")
    kit.box((0.0, -0.98, 0.90), (0.30, 0.04, 0.09), mat="dark_trim")
    for ox in (-0.09, 0.0, 0.09):
        kit.cyl((ox, -0.99, 0.90), 0.032, 0.04, mat="missile_red", segments=6, rot_deg=(90, 0, 0))

    # Wide flared wheel arches + bolted side skirts + twin chrome side exhausts.
    kit.fender_arch(0.66, -0.66, width=0.12)
    kit.fender_arch(0.66, 0.66, width=0.12)
    kit.box((0.67, 0.0, 0.27), (0.10, 0.68, 0.14), mat="armor_plate", mirror_x=True)
    kit.cyl((0.72, 0.02, 0.25), 0.034, 0.66, mat="chrome", segments=8, rot_deg=(90, 0, 0),
            mirror_x=True)
    kit.cyl((0.72, 0.02, 0.32), 0.030, 0.56, mat="chrome", segments=8, rot_deg=(90, 0, 0),
            mirror_x=True)

    # External tubular roll cage framing the cabin + roof lightbar.
    kit.tube((0.56, -0.34, 0.76), (0.48, -0.14, 1.32), 0.026, mat="gunmetal", mirror_x=True)
    kit.tube((0.48, -0.14, 1.32), (0.48, 0.56, 1.32), 0.026, mat="gunmetal", mirror_x=True)
    kit.tube((0.48, 0.56, 1.32), (0.58, 0.88, 0.74), 0.026, mat="gunmetal", mirror_x=True)
    kit.tube((-0.48, 0.56, 1.32), (0.48, 0.56, 1.32), 0.026, mat="gunmetal")
    kit.tube((-0.48, 0.20, 1.32), (0.48, 0.20, 1.32), 0.024, mat="gunmetal")
    kit.lightbar(-0.10, 1.35, half_w=0.38, count=4)

    # Rear window armored louvers (flush against slanted rear glass, visible from chase cam!).
    for i in range(4):
        t = i / 3.0
        y = 0.54 + t * 0.23
        z = 1.22 - t * 0.34
        kit.box((0.0, y, z), (0.86, 0.085, 0.026), mat="armor_plate", rot_deg=(28.0, 0.0, 0.0))

    # Rear combat spoiler + bumper guard + diffuser + twin upturned boost exhausts.
    kit.box((0.44, 1.16, 0.80), (0.06, 0.16, 0.22), mat="gunmetal", mirror_x=True)
    kit.box((0.0, 1.20, 0.91), (1.18, 0.22, 0.05), mat="armor_plate", rot_deg=(-12.0, 0.0, 0.0))
    kit.box((0.59, 1.20, 0.90), (0.04, 0.24, 0.14), mat="hazard_amber", mirror_x=True)
    kit.box((0.0, 1.31, 0.35), (1.32, 0.12, 0.16), mat="gunmetal")
    for ox in (-0.32, -0.11, 0.11, 0.32):
        kit.box((ox, 1.30, 0.22), (0.04, 0.14, 0.12), mat="dark_trim")
    kit.cyl((0.28, 1.33, 0.30), 0.048, 0.24, mat="chrome", segments=8, rot_deg=(72, 0, 0),
            mirror_x=True)
    kit.box((0.46, 1.28, 0.58), (0.32, 0.06, 0.12), mat="taillight", mirror_x=True)


def kit_crusher(kit: KitBuilder):
    """Armored hydraulic compactor garbage truck (`garbage-truck.glb` -> `crusher.glb`)."""
    # Massive spiked dozer plow / compactor jaw reinforcement at the front.
    kit.wedge((0.0, -1.80, 0.34), (1.54, 0.30, 0.36), mat="armor_plate", slope_axis="y")
    kit.box((0.0, -1.86, 0.20), (1.56, 0.12, 0.08), mat="hazard_amber")
    for ox in (-0.56, -0.28, 0.0, 0.28, 0.56):
        kit.wedge((ox, -1.94, 0.24), (0.12, 0.20, 0.22), mat="gunmetal", slope_axis="y")
    # Armored headlight cages + windshield visor & vertical grille bars.
    kit.box((0.46, -1.76, 0.62), (0.28, 0.06, 0.12), mat="headlight", mirror_x=True)
    kit.box((0.0, -1.16, 1.44), (1.34, 0.22, 0.08), mat="armor_plate", rot_deg=(-18, 0, 0))
    for ox in (-0.42, -0.21, 0.0, 0.21, 0.42):
        kit.tube((ox, -1.24, 0.84), (ox, -1.12, 1.40), 0.018, mat="gunmetal")
    # Twin tall vertical chrome smokestacks behind the cab (iconic silhouette!).
    kit.cyl((0.72, -0.34, 1.22), 0.055, 1.15, mat="chrome", segments=8, mirror_x=True)
    kit.cyl((0.72, -0.34, 1.78), 0.065, 0.16, mat="gunmetal", segments=8, rot_deg=(20, 0, 0),
            mirror_x=True)
    # Heavy bolted side armor slabs along the compactor bin + wheel arches.
    kit.fender_arch(0.68, -1.11, width=0.14)
    kit.fender_arch(0.68, 0.51, width=0.14)
    kit.box((0.70, 0.45, 0.96), (0.10, 1.38, 0.42), mat="armor_plate", mirror_x=True)
    kit.box((0.75, 0.45, 0.96), (0.04, 1.26, 0.07), mat="hazard_amber", mirror_x=True)
    # Roof floodlight bar.
    kit.lightbar(-0.92, 1.62, half_w=0.46, count=4)
    # Rear reinforced compactor tailgate struts + cross-bar + heavy bumper.
    kit.box((0.0, 1.72, 0.34), (1.46, 0.16, 0.22), mat="gunmetal")
    kit.box((0.54, 1.72, 0.34), (0.28, 0.18, 0.14), mat="hazard_amber", mirror_x=True)
    kit.tube((0.52, 1.62, 0.44), (0.52, 1.48, 1.06), 0.038, mat="chrome", mirror_x=True)
    kit.box((0.0, 1.60, 0.88), (1.18, 0.10, 0.12), mat="armor_plate")
    kit.box((0.46, 1.70, 0.62), (0.30, 0.06, 0.12), mat="taillight", mirror_x=True)


def kit_interceptor(kit: KitBuilder):
    """Twin-plasma muscle coupe (`sedan-sports.glb` -> `interceptor.glb`)."""
    # Aggressive low front splitter + twin-prong ram bar.
    kit.wedge((0.0, -1.32, 0.22), (1.36, 0.22, 0.09), mat="gunmetal", slope_axis="y")
    kit.box((0.42, -1.34, 0.36), (0.10, 0.20, 0.22), mat="armor_plate", mirror_x=True)
    kit.tube((-0.56, -1.34, 0.42), (0.56, -1.34, 0.42), 0.026, mat="gunmetal")
    kit.box((0.44, -1.27, 0.50), (0.26, 0.05, 0.09), mat="headlight", mirror_x=True)

    # Exposed twin-plasma hood intakes (glowing cyan coils!).
    kit.box((0.20, -0.78, 0.76), (0.20, 0.44, 0.12), mat="gunmetal", mirror_x=True)
    kit.cyl((0.20, -0.82, 0.81), 0.045, 0.36, mat="plasma_cyan", segments=6, rot_deg=(90, 0, 0),
            mirror_x=True)
    kit.box((0.0, -0.68, 0.77), (0.16, 0.38, 0.09), mat="chrome")

    # Widebody wheel arches + aerodynamic side skirts + twin side pipes.
    kit.fender_arch(0.66, -0.66, width=0.12)
    kit.fender_arch(0.66, 0.66, width=0.12)
    kit.box((0.68, 0.0, 0.24), (0.11, 0.72, 0.12), mat="armor_plate", mirror_x=True)
    kit.cyl((0.74, 0.08, 0.23), 0.032, 0.62, mat="chrome", segments=8, rot_deg=(90, 0, 0),
            mirror_x=True)

    # Roof air scoop + rear window louvers.
    kit.wedge((0.0, 0.10, 1.15), (0.34, 0.42, 0.12), mat="gunmetal", slope_axis="y")
    for i in range(4):
        t = i / 3.0
        kit.box((0.0, 0.50 + t * 0.26, 1.04 - t * 0.24), (0.82, 0.09, 0.024),
                mat="armor_plate", rot_deg=(24, 0, 0))

    # Twin-deck GT combat wing + heavy rear diffuser + quad chrome exhausts.
    kit.box((0.46, 1.12, 0.86), (0.05, 0.18, 0.28), mat="gunmetal", mirror_x=True)
    kit.box((0.0, 1.16, 1.00), (1.30, 0.24, 0.045), mat="armor_plate", rot_deg=(-10, 0, 0))
    kit.box((0.65, 1.16, 0.99), (0.04, 0.26, 0.16), mat="plasma_cyan", mirror_x=True)
    kit.box((0.0, 1.31, 0.28), (1.26, 0.12, 0.16), mat="gunmetal")
    for ox in (0.18, 0.34):
        kit.cyl((ox, 1.34, 0.26), 0.040, 0.20, mat="chrome", segments=8, rot_deg=(82, 0, 0),
                mirror_x=True)
    kit.box((0.44, 1.29, 0.56), (0.32, 0.05, 0.10), mat="taillight", mirror_x=True)


def kit_bruiser(kit: KitBuilder):
    """Lifted off-road Bass-Quake pickup (`truck.glb` -> `bruiser.glb`)."""
    # Heavy off-road bullbar + winch drum + front skid plate.
    kit.box((0.0, -1.50, 0.38), (1.38, 0.14, 0.16), mat="gunmetal")
    kit.cyl((0.0, -1.52, 0.48), 0.075, 0.36, mat="chrome", segments=8, rot_deg=(0, 90, 0))
    kit.tube((-0.62, -1.52, 0.36), (-0.54, -1.52, 0.78), 0.032, mat="gunmetal")
    kit.tube((0.62, -1.52, 0.36), (0.54, -1.52, 0.78), 0.032, mat="gunmetal")
    kit.tube((-0.56, -1.52, 0.76), (0.56, -1.52, 0.76), 0.030, mat="gunmetal")
    kit.wedge((0.0, -1.46, 0.23), (0.90, 0.22, 0.14), mat="armor_plate", slope_axis="y")
    kit.box((0.46, -1.47, 0.56), (0.26, 0.05, 0.12), mat="headlight", mirror_x=True)

    # Chunky flared off-road fenders + tubular rock-sliders + snorkel on left A-pillar.
    kit.fender_arch(0.68, -0.86, width=0.14)
    kit.fender_arch(0.68, 0.76, width=0.14)
    kit.tube((0.71, -0.46, 0.24), (0.71, 0.36, 0.24), 0.034, mat="gunmetal", mirror_x=True)
    kit.tube((0.62, -0.58, 0.72), (0.54, -0.36, 1.32), 0.036, mat="dark_trim")
    kit.box((0.54, -0.34, 1.34), (0.09, 0.10, 0.08), mat="gunmetal")

    # Roof 4-lamp LED off-road lightbar.
    kit.lightbar(-0.22, 1.34, half_w=0.44, count=4)

    # Bed tubular roll bar + twin giant Bass-Quake subwoofers angled back/up!
    kit.tube((0.54, 0.36, 0.70), (0.48, 0.36, 1.34), 0.036, mat="gunmetal", mirror_x=True)
    kit.tube((-0.48, 0.36, 1.34), (0.48, 0.36, 1.34), 0.036, mat="gunmetal")
    kit.tube((0.48, 0.36, 1.32), (0.52, 1.18, 0.72), 0.032, mat="gunmetal", mirror_x=True)
    # Twin subwoofer enclosures in the pickup bed, angled back & up toward the chase camera!
    kit.box((0.28, 0.84, 0.84), (0.46, 0.42, 0.46), mat="armor_plate", rot_deg=(24, 0, 0),
            mirror_x=True)
    kit.cyl((0.28, 1.03, 0.92), 0.19, 0.08, mat="dark_trim", segments=12, rot_deg=(-66, 0, 0),
            mirror_x=True)
    kit.cyl((0.28, 1.06, 0.94), 0.15, 0.06, mat="hazard_amber", segments=12, rot_deg=(-66, 0, 0),
            mirror_x=True)
    kit.cyl((0.28, 1.08, 0.95), 0.07, 0.05, mat="chrome", segments=8, rot_deg=(-66, 0, 0),
            mirror_x=True)

    # Heavy tubular rear bumper + dual angled chrome exhausts.
    kit.box((0.0, 1.52, 0.34), (1.36, 0.14, 0.18), mat="gunmetal")
    kit.cyl((0.34, 1.52, 0.28), 0.048, 0.26, mat="chrome", segments=8, rot_deg=(72, 0, 0),
            mirror_x=True)
    kit.box((0.48, 1.50, 0.56), (0.24, 0.05, 0.14), mat="taillight", mirror_x=True)


def kit_viper(kit: KitBuilder):
    """Agile combat buggy / Swarm Storm striker (`race-future.glb` -> `viper.glb`)."""
    # Angular desert-buggy brush guard + twin rally fog lamps.
    kit.tube((-0.44, -1.36, 0.30), (0.44, -1.36, 0.30), 0.028, mat="gunmetal")
    kit.tube((0.44, -1.36, 0.30), (0.36, -1.04, 0.58), 0.026, mat="gunmetal", mirror_x=True)
    kit.tube((-0.36, -1.04, 0.58), (0.36, -1.04, 0.58), 0.024, mat="gunmetal")
    kit.cyl((0.20, -1.14, 0.56), 0.065, 0.09, mat="gunmetal", segments=8, rot_deg=(90, 0, 0),
            mirror_x=True)
    kit.cyl((0.20, -1.18, 0.56), 0.050, 0.03, mat="headlight", segments=8, rot_deg=(90, 0, 0),
            mirror_x=True)

    # Exposed tubular desert-buggy roll cage arching over the cockpit.
    kit.tube((0.36, -0.44, 0.62), (0.32, -0.08, 1.06), 0.028, mat="gunmetal", mirror_x=True)
    kit.tube((0.32, -0.08, 1.06), (0.32, 0.42, 1.06), 0.028, mat="gunmetal", mirror_x=True)
    kit.tube((0.32, 0.42, 1.06), (0.44, 0.88, 0.62), 0.028, mat="gunmetal", mirror_x=True)
    kit.tube((-0.32, -0.08, 1.06), (0.32, -0.08, 1.06), 0.026, mat="gunmetal")
    kit.tube((-0.32, 0.42, 1.06), (0.32, 0.42, 1.06), 0.026, mat="gunmetal")

    # Side radiator pods + flared combat fenders.
    kit.box((0.54, 0.16, 0.44), (0.16, 0.64, 0.24), mat="armor_plate", mirror_x=True)
    kit.box((0.54, -0.16, 0.44), (0.12, 0.04, 0.18), mat="dark_trim", mirror_x=True)

    # Signature 6-tube Swarm Storm micro-missile pod behind the cockpit (tubes visible front & back)!
    kit.box((0.0, 0.62, 0.94), (0.56, 0.28, 0.26), mat="armor_plate", rot_deg=(24, 0, 0))
    for row_z in (-0.06, 0.06):
        for col_x in (-0.17, 0.0, 0.17):
            kit.cyl((col_x, 0.62, 0.94 + row_z), 0.046, 0.40, mat="gunmetal", segments=6,
                    rot_deg=(114, 0, 0))
            kit.cyl((col_x, 0.44, 1.02 + row_z), 0.036, 0.09, mat="missile_red", segments=6,
                    rot_deg=(114, 0, 0))
            kit.cyl((col_x, 0.81, 0.86 + row_z), 0.036, 0.05, mat="dark_trim", segments=6,
                    rot_deg=(114, 0, 0))

    # Exposed rear engine block + upturned twin chrome exhaust headers + high twin-fin wing.
    kit.box((0.0, 1.04, 0.58), (0.48, 0.36, 0.26), mat="gunmetal")
    kit.cyl((0.20, 1.24, 0.68), 0.045, 0.32, mat="chrome", segments=8, rot_deg=(58, 0, 0),
            mirror_x=True)
    kit.box((0.46, 1.18, 0.80), (0.05, 0.22, 0.30), mat="gunmetal", mirror_x=True)
    kit.box((0.0, 1.22, 0.96), (1.16, 0.22, 0.045), mat="armor_plate", rot_deg=(-10, 0, 0))
    kit.box((0.58, 1.22, 0.94), (0.04, 0.26, 0.16), mat="hazard_amber", mirror_x=True)
    kit.box((0.36, 1.32, 0.48), (0.24, 0.05, 0.09), mat="taillight", mirror_x=True)


CARS = [
    ("prototype", "sedan.glb", kit_prototype, {"width": 0.34, "hub_spike": False, "tread_count": 10}),
    ("crusher", "garbage-truck.glb", kit_crusher, {"width": 0.38, "hub_spike": True, "tread_count": 12}),
    ("interceptor", "sedan-sports.glb", kit_interceptor, {"width": 0.34, "hub_spike": False, "tread_count": 10}),
    ("bruiser", "truck.glb", kit_bruiser, {"width": 0.40, "hub_spike": True, "tread_count": 12}),
    ("viper", "race-future.glb", kit_viper, {"width": 0.36, "hub_spike": False, "tread_count": 10}),
]


def build_car(name, src_glb, kit_fn, wheel_cfg, dest_dir):
    reset_scene()
    src_path = os.path.join(KENNEY_DIR, src_glb)
    bpy.ops.import_scene.gltf(filepath=src_path)
    refine_kenney_materials()
    mats = make_materials()
    upgrade_wheels(mats, **wheel_cfg)

    kit = KitBuilder("combat_kit", mats)
    kit_fn(kit)
    kit_obj = kit.build_object()
    body = bpy.data.objects.get("body")
    if body is not None:
        kit_obj.parent = body
        kit_obj.matrix_parent_inverse = body.matrix_world.inverted()

    total_tris = sum(triangle_count(o) for o in bpy.data.objects if o.type == "MESH")
    if total_tris > CAR_TRI_BUDGET:
        raise SystemExit(f"{name}: {total_tris} triangles > budget {CAR_TRI_BUDGET}")

    bpy.ops.object.select_all(action="SELECT")
    out_path = os.path.join(dest_dir, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_extras=False,
        export_materials="EXPORT",
    )
    print(f"generated {out_path} ({total_tris} triangles)")


def main():
    dest_dir = out_dir()
    os.makedirs(dest_dir, exist_ok=True)
    for name, src_glb, kit_fn, wheel_cfg in CARS:
        build_car(name, src_glb, kit_fn, wheel_cfg, dest_dir)


if __name__ == "__main__":
    main()
