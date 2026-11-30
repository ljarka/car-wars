"""Shared helpers for the Blender generators (T-007c, ADR 0016 item 6).

Run only through ./scripts/build-assets.sh. Blender is Z-up; the glTF exporter writes Y-up, so a
Blender +Y direction becomes Godot -Z (forward).
"""
import sys

import bmesh
import bpy


def out_dir():
    argv = sys.argv
    if "--" not in argv or len(argv) <= argv.index("--") + 1:
        raise SystemExit("usage: blender --background --python generate.py -- <out_dir>")
    return argv[argv.index("--") + 1]


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def flat_object(name, verts, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)  # outward, whatever the vertex order
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth = False
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new("surface")
    mesh.materials.append(mat)
    return obj


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export(obj, path, budget):
    tris = triangle_count(obj)
    if tris > budget:
        raise SystemExit(f"{obj.name}: {tris} triangles > budget {budget}")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_extras=False,
                              export_materials="EXPORT")
    print(f"generated {path} ({tris} triangles)")
