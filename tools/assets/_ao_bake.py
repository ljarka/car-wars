"""Shared AO baking for the Blender generators (T-038): `bake_ao_into_base_color` (texture, for
pieces that keep their own materials) and `bake_ao_vertex_colors` (for pieces whose material
Godot swaps for a shared surface shader).

The arena is assembled at runtime, so Godot's LightmapGI cannot be used; instead Cycles bakes AO
(with a temporary ground plane, so facades darken where they meet the street) and the flat
material colours into one texture per piece. Every material keeps its own roughness / metal /
emission and samples the baked colour, so the look costs nothing at runtime.
"""
import bpy
import numpy as np

UV_NAME = "BakeUV"


def _set_active(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def _unwrap(obj, margin):
    mesh = obj.data
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    mesh.uv_layers.new(name=UV_NAME)
    _set_active(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=margin, area_weight=0.0,
                             scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def _ground_plane(obj, extra):
    lo = [min(v.co[i] for v in obj.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in obj.data.vertices) for i in range(3)]
    cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
    sx, sy = (hi[0] - lo[0]) / 2 + extra, (hi[1] - lo[1]) / 2 + extra
    z = lo[2]
    mesh = bpy.data.meshes.new("bake_ground")
    mesh.from_pydata([(cx - sx, cy - sy, z), (cx + sx, cy - sy, z), (cx + sx, cy + sy, z),
                      (cx - sx, cy + sy, z)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("bake_ground", mesh)
    bpy.context.scene.collection.objects.link(ground)
    return ground


def _target_nodes(obj, image):
    nodes = []
    for slot in obj.material_slots:
        mat = slot.material
        if mat is None:
            continue
        tree = mat.node_tree
        tex = tree.nodes.get("bake_target") or tree.nodes.new("ShaderNodeTexImage")
        tex.name = "bake_target"
        tex.image = image
        uv = tree.nodes.get("bake_uv") or tree.nodes.new("ShaderNodeUVMap")
        uv.name = "bake_uv"
        uv.uv_map = UV_NAME
        tree.links.new(uv.outputs["UV"], tex.inputs["Vector"])
        tree.nodes.active = tex
        nodes.append((mat, tex))
    return nodes


def _bake(kind, image, obj, nodes, **kw):
    for _mat, tex in nodes:
        tex.image = image
        _mat.node_tree.nodes.active = tex
    _set_active(obj)
    bpy.ops.object.bake(type=kind, margin=6, margin_type="EXTEND", use_clear=True, **kw)


def _grime_material():
    """Emission-only material: world-space weathering (vertical rain streaks + street dirt band),
    1 = clean. Baked with EMIT into a grey mask."""
    mat = bpy.data.materials.new("bake_grime")
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    coord = t.nodes.new("ShaderNodeTexCoord")
    mapping = t.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.6, 1.6, 0.12)   # stretched down the facade
    noise = t.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2.2
    noise.inputs["Detail"].default_value = 6.0
    streak = t.nodes.new("ShaderNodeMapRange")
    streak.inputs["From Min"].default_value = 0.35
    streak.inputs["From Max"].default_value = 0.75
    streak.inputs["To Min"].default_value = 0.78
    streak.inputs["To Max"].default_value = 1.0
    sep = t.nodes.new("ShaderNodeSeparateXYZ")
    band = t.nodes.new("ShaderNodeMapRange")
    band.inputs["From Min"].default_value = 0.0
    band.inputs["From Max"].default_value = 2.2
    band.inputs["To Min"].default_value = 0.72
    band.inputs["To Max"].default_value = 1.0
    mul = t.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    emit = t.nodes.new("ShaderNodeEmission")
    out = t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    t.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    t.links.new(noise.outputs["Fac"], streak.inputs["Value"])
    t.links.new(coord.outputs["Object"], sep.inputs["Vector"])
    t.links.new(sep.outputs["Z"], band.inputs["Value"])
    t.links.new(streak.outputs["Result"], mul.inputs[0])
    t.links.new(band.outputs["Result"], mul.inputs[1])
    t.links.new(mul.outputs["Value"], emit.inputs["Color"])
    t.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def _bake_grime(obj, image):
    """Temporarily swaps every slot to the grime material, bakes EMIT, restores the slots."""
    grime = _grime_material()
    tex = grime.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    uv = grime.node_tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = UV_NAME
    grime.node_tree.links.new(uv.outputs["UV"], tex.inputs["Vector"])
    grime.node_tree.nodes.active = tex
    saved = [slot.material for slot in obj.material_slots]
    for slot in obj.material_slots:
        slot.material = grime
    _set_active(obj)
    bpy.ops.object.bake(type="EMIT", margin=6, margin_type="EXTEND", use_clear=True)
    for slot, mat in zip(obj.material_slots, saved):
        slot.material = mat
    bpy.data.materials.remove(grime)


def _pixels(image):
    arr = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(arr)
    return arr.reshape(image.size[1], image.size[0], 4)


def bake_ao_into_base_color(obj, size=1024, samples=64, distance=5.0, strength=0.9,
                            ground=True, margin=0.003, grime=True, grime_strength=1.0):
    """Unwraps `obj`, bakes colour x AO into one image and points every material's base colour at
    it (image packed into the .glb on export). `grime_strength` scales the weathering mask
    (0 = clean, 1 = full streaks + street band). Returns the image."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    if scene.world is None:
        scene.world = bpy.data.worlds.new("bake_world")
    scene.world.light_settings.distance = distance
    _unwrap(obj, margin)
    ground_obj = _ground_plane(obj, distance * 2.0) if ground else None

    col_img = bpy.data.images.new(obj.name + "_col", size, size, alpha=False)
    ao_img = bpy.data.images.new(obj.name + "_ao", size, size, alpha=False)
    ao_img.colorspace_settings.name = "Non-Color"
    nodes = _target_nodes(obj, col_img)
    _bake("DIFFUSE", col_img, obj, nodes, pass_filter={"COLOR"})
    _bake("AO", ao_img, obj, nodes)
    if ground_obj is not None:
        bpy.data.objects.remove(ground_obj, do_unlink=True)
    grime_img = None
    if grime:
        grime_img = bpy.data.images.new(obj.name + "_grime", size, size, alpha=False)
        grime_img.colorspace_settings.name = "Non-Color"
        _bake_grime(obj, grime_img)

    col = _pixels(col_img)
    ao = _pixels(ao_img)[..., :1]
    shade = 1.0 - strength * (1.0 - np.clip(ao, 0.0, 1.0))
    if grime_img is not None:
        g = np.clip(_pixels(grime_img)[..., :1], 0.0, 1.0)
        shade = shade * (1.0 - grime_strength * (1.0 - g))
    out = col.copy()
    out[..., :3] = col[..., :3] * shade
    out[..., 3] = 1.0
    final = bpy.data.images.new(obj.name + "_baked", size, size, alpha=False)
    final.pixels.foreach_set(out.ravel())
    final.file_format = "PNG"
    final.pack()

    for mat, tex in nodes:
        tex.image = final
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bpy.data.images.remove(col_img)
    bpy.data.images.remove(ao_img)
    if grime_img is not None:
        bpy.data.images.remove(grime_img)
    return final


def bake_ao_vertex_colors(obj, samples=64, distance=6.0, strength=0.85, ground=True,
                          linear=False):
    """Bakes AO into a byte colour attribute (`COLOR_0` on export with `export_vertex_color`
    'ACTIVE'). For pieces whose material Godot replaces (e.g. `rock` -> `surface_rock.tres`):
    `world_surface.gdshader` multiplies its albedo by the vertex colour."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    if scene.world is None:
        scene.world = bpy.data.worlds.new("bake_world")
    scene.world.light_settings.distance = distance
    mesh = obj.data
    for attr in list(mesh.color_attributes):
        mesh.color_attributes.remove(attr)
    attr = mesh.color_attributes.new("ao", "BYTE_COLOR", "CORNER")
    mesh.color_attributes.active_color = attr
    ground_obj = _ground_plane(obj, distance * 2.0) if ground else None
    _set_active(obj)
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS", use_clear=True)
    if ground_obj is not None:
        bpy.data.objects.remove(ground_obj, do_unlink=True)
    data = np.empty(len(attr.data) * 4, dtype=np.float32)
    attr.data.foreach_get("color", data)
    data = data.reshape(-1, 4)
    data[:, :3] = 1.0 - strength * (1.0 - np.clip(data[:, :3], 0.0, 1.0))
    if linear:
        # Byte colours are sRGB: the glTF export decodes them to linear, which would darken the
        # multiplier (0.87 -> 0.73). `linear` stores the value so the game multiplies by it as is.
        data[:, :3] = np.where(data[:, :3] <= 0.0031308, data[:, :3] * 12.92,
                               1.055 * np.power(data[:, :3], 1.0 / 2.4) - 0.055)
    data[:, 3] = 1.0
    attr.data.foreach_set("color", data.ravel())
