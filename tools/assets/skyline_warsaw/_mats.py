"""Cycles materials for the Warsaw panorama (T-046): facades with window grids drawn from metre
UVs, glass that reflects the sky, and distance haze mixed in by camera distance (aerial
perspective; the game's sky shader adds a little more)."""
import bpy

HAZE_SRGB = (0.83, 0.87, 0.92)
HAZE_DIST = 8000.0   # metres: haze reaches 1 - 1/e at this distance


def _lin(c):
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)


def _rgba(c):
    return (*_lin(c), 1.0)


class _Graph:
    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.nt = self.mat.node_tree
        self.nt.nodes.clear()

    def node(self, kind, **inputs):
        n = self.nt.nodes.new(kind)
        for k, v in inputs.items():
            if isinstance(v, bpy.types.NodeSocket):
                self.nt.links.new(v, n.inputs[k])
            else:
                n.inputs[k].default_value = v
        return n

    def math(self, op, a, b=0.0):
        n = self.nt.nodes.new("ShaderNodeMath")
        n.operation = op
        for i, v in enumerate((a, b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.nt.links.new(v, n.inputs[i])
            else:
                n.inputs[i].default_value = v
        return n.outputs[0]

    def mix_color(self, fac, a, b):
        n = self.nt.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        self.nt.links.new(fac, n.inputs["Factor"])
        for sock, v in ((n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.nt.links.new(v, sock)
            else:
                sock.default_value = v
        return n.outputs[2]

    def finish(self, surface):
        """Mixes `surface` toward the haze colour by camera distance and wires the output."""
        cam = self.nt.nodes.new("ShaderNodeCameraData")
        fac = self.math("SUBTRACT", 1.0, self.math("EXPONENT", self.math("DIVIDE", cam.outputs["View Distance"], -HAZE_DIST)))
        haze = self.node("ShaderNodeEmission", Color=_rgba(HAZE_SRGB), Strength=1.0)
        mix = self.node("ShaderNodeMixShader", Fac=fac)
        self.nt.links.new(surface, mix.inputs[1])
        self.nt.links.new(haze.outputs[0], mix.inputs[2])
        out = self.nt.nodes.new("ShaderNodeOutputMaterial")
        self.nt.links.new(mix.outputs[0], out.inputs["Surface"])
        return self.mat


def _cell_mask(g, cell_u, cell_v, frac_u, frac_v, off_v=0.0):
    """1 inside the window part of each facade cell (UV in metres), 0 on the wall / frame."""
    uv = g.node("ShaderNodeTexCoord").outputs["UV"]
    sep = g.nt.nodes.new("ShaderNodeSeparateXYZ")
    g.nt.links.new(uv, sep.inputs[0])
    fu = g.math("FRACT", g.math("DIVIDE", sep.outputs[0], cell_u))
    fv = g.math("FRACT", g.math("DIVIDE", g.math("ADD", sep.outputs[1], off_v), cell_v))
    mu = g.math("LESS_THAN", g.math("ABSOLUTE", g.math("SUBTRACT", fu, 0.5)), frac_u * 0.5)
    mv = g.math("LESS_THAN", g.math("ABSOLUTE", g.math("SUBTRACT", fv, 0.5)), frac_v * 0.5)
    return g.math("MULTIPLY", mu, mv), sep


def facade(name, wall, window, cell_u=3.2, cell_v=3.0, frac_u=0.55, frac_v=0.5, glossy_windows=True):
    """Punched-window facade: matte wall, darker windows that catch a little sky reflection."""
    g = _Graph(name)
    mask, _ = _cell_mask(g, cell_u, cell_v, frac_u, frac_v)
    col = g.mix_color(mask, _rgba(wall), _rgba(window))
    rough = g.math("SUBTRACT", 0.85, g.math("MULTIPLY", mask, 0.7 if glossy_windows else 0.2))
    bsdf = g.node("ShaderNodeBsdfPrincipled", **{"Base Color": col, "Roughness": rough})
    g.nt.links.new(g.math("MULTIPLY", mask, 0.5), bsdf.inputs["Specular IOR Level"])
    return g.finish(bsdf.outputs[0])


def glass(name, tint, frame, cell_u=1.5, cell_v=3.6, frac_u=0.9, frac_v=0.82):
    """Curtain wall: reflective tinted glass panes in a thin frame grid."""
    g = _Graph(name)
    mask, sep = _cell_mask(g, cell_u, cell_v, frac_u, frac_v)
    # A gentle per-floor variation: panes are not perfectly flat, reflections shift a little.
    noise = g.node("ShaderNodeTexNoise", Scale=0.08, Detail=1.0)
    g.nt.links.new(g.node("ShaderNodeTexCoord").outputs["Object"], noise.inputs["Vector"])
    col = g.mix_color(mask, _rgba(frame), _rgba(tint))
    rough = g.math("ADD", g.math("MULTIPLY", g.math("SUBTRACT", 1.0, mask), 0.5),
                   g.math("MULTIPLY", noise.outputs["Fac"], 0.12))
    metal = g.math("MULTIPLY", mask, 0.7)
    bsdf = g.node("ShaderNodeBsdfPrincipled", **{"Base Color": col, "Roughness": rough, "Metallic": metal})
    return g.finish(bsdf.outputs[0])


def stripes(name, white, band, period=3.4, band_frac=0.42):
    """Horizontal ribbon facade (white sills, dark glass bands), as on the twisted tower."""
    g = _Graph(name)
    mask, _ = _cell_mask(g, 1000.0, period, 2.0, band_frac)
    col = g.mix_color(mask, _rgba(white), _rgba(band))
    bsdf = g.node("ShaderNodeBsdfPrincipled", **{"Base Color": col,
                                                 "Roughness": g.math("SUBTRACT", 0.6, g.math("MULTIPLY", mask, 0.5)),
                                                 "Metallic": g.math("MULTIPLY", mask, 0.6)})
    return g.finish(bsdf.outputs[0])


def matte(name, color, rough=0.9, metal=0.0):
    g = _Graph(name)
    bsdf = g.node("ShaderNodeBsdfPrincipled", **{"Base Color": _rgba(color), "Roughness": rough, "Metallic": metal})
    return g.finish(bsdf.outputs[0])


def foliage(name, color):
    """Tree crowns: colour varies by world position so the canopy is not one flat green."""
    g = _Graph(name)
    noise = g.node("ShaderNodeTexNoise", Scale=0.02, Detail=3.0)
    tex = g.node("ShaderNodeTexCoord")
    g.nt.links.new(tex.outputs["Object"], noise.inputs["Vector"])
    dark = tuple(c * 0.6 for c in color)
    col = g.mix_color(noise.outputs["Fac"], _rgba(dark), _rgba(color))
    bsdf = g.node("ShaderNodeBsdfPrincipled", **{"Base Color": col, "Roughness": 0.95})
    return g.finish(bsdf.outputs[0])


def make_all():
    return {
        "palace": facade("palace", (0.66, 0.57, 0.44), (0.24, 0.22, 0.2), 2.4, 3.6, 0.42, 0.55, False),
        "palace_trim": matte("palace_trim", (0.71, 0.62, 0.48)),
        "gold": matte("gold", (0.85, 0.66, 0.3), 0.35, 1.0),
        "glass_blue": glass("glass_blue", (0.16, 0.3, 0.5), (0.16, 0.2, 0.26)),
        "glass_teal": glass("glass_teal", (0.14, 0.36, 0.4), (0.18, 0.22, 0.24)),
        "glass_dark": glass("glass_dark", (0.1, 0.15, 0.22), (0.1, 0.11, 0.13)),
        "glass_silver": glass("glass_silver", (0.3, 0.4, 0.52), (0.36, 0.38, 0.42), 1.8, 3.6),
        "office_grey": facade("office_grey", (0.62, 0.62, 0.6), (0.24, 0.3, 0.36), 1.6, 3.3, 0.7, 0.6),
        "office_white": facade("office_white", (0.78, 0.78, 0.76), (0.28, 0.34, 0.42), 1.8, 3.3, 0.66, 0.58),
        "stripes": stripes("stripes", (0.9, 0.9, 0.88), (0.3, 0.38, 0.48)),
        "panel": facade("panel", (0.7, 0.67, 0.6), (0.3, 0.32, 0.34), 3.6, 2.8, 0.42, 0.45),
        "panel_grey": facade("panel_grey", (0.6, 0.6, 0.58), (0.28, 0.3, 0.32), 3.6, 2.8, 0.42, 0.45),
        "brick": facade("brick", (0.62, 0.42, 0.34), (0.25, 0.24, 0.24), 3.4, 3.2, 0.45, 0.5),
        "roof": matte("roof", (0.36, 0.36, 0.36)),
        "mast": matte("mast", (0.75, 0.76, 0.78), 0.4, 0.8),
        "tree": foliage("tree", (0.2, 0.33, 0.14)),
        "ground": matte("ground", (0.5, 0.55, 0.4)),
    }
