"""Run with tools/client assets. Author in metres, Y up, +Z facing the camera.

Each named GLB is a replaceable prop. One painted mesh per moving part keeps
the draw count independent of the number of details sculpted into the clay.
"""

import hashlib
import json
import math
import zipfile
from pathlib import Path

import bpy
from mathutils import Euler, Vector

OUT = Path(__file__).resolve().parents[1] / "build" / "clay"
OUT.mkdir(parents=True, exist_ok=True)
manifest = {}
cream, cocoa, toast, leaf, jade = "fff1cf", "41242b", "b36b49", "729341", "397868"
rose, gold, blue, ink = "e46959", "ffb532", "468c9d", "301d2b"


def linear(code):
    return tuple(((int(code[i : i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (
        1,
    )


def xyz(p):
    return p[0], -p[2], p[1]


def signed(x, power):
    return math.copysign(abs(x) ** power, x)


class Clay:
    """Round superellipsoids with hand-shaped taper and shared smooth normals."""

    def __init__(self):
        self.points, self.faces, self.colors = [], [], []

    def form(self, center, radius, tint, power=1.0, rot=(0, 0, 0), n=16, taper=0.0):
        base = len(self.points)
        matrix = Euler(rot).to_matrix()
        rings = n // 2
        for row in range(rings + 1):
            lat = math.pi * (row / rings - 0.5)
            y = signed(math.sin(lat), power)
            span = signed(math.cos(lat), power) * (1 + y * taper)
            pole = row in (0, rings)
            for col in range(1 if pole else n):
                angle = math.tau * col / n
                local = Vector(
                    (
                        0 if pole else span * radius[0] * signed(math.cos(angle), power),
                        y * radius[1],
                        0 if pole else span * radius[2] * signed(math.sin(angle), power),
                    )
                )
                self.points.append(xyz(Vector(center) + matrix @ local))
                self.colors.append(linear(tint))
        for i in range(n):
            j = (i + 1) % n
            a = base + 1
            self.faces.append((base, a + i, a + j))
            for _ in range(rings - 2):
                self.faces.append((a + i, a + n + i, a + n + j, a + j))
                a += n
            self.faces.append((a + i, a + n, a + j))

    def emit(self, name, pivot=(0, 0, 0), parent=None):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        colors = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
        colors.data.foreach_set("color", [v for color in self.colors for v in color])
        mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = parent
        obj.location = xyz(pivot)
        return obj


def export(name):
    path = OUT / (name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_animations=False,
        export_vertex_color="ACTIVE",
    )
    manifest[name] = hashlib.sha256(path.read_bytes()).hexdigest()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def companion(name, bob):
    """Soft layered hair, wire spectacles and a beret or zip jacket."""
    skin = "ffdab9"
    hair = "49302c" if bob else "432f30"
    cloth = "fff4e6" if bob else "658786"
    boots = "416683" if bob else "6e574b"
    body = Clay()
    f = body.form
    f((0, 0.59, 0), (0.264, 0.306, 0.205), cloth, 0.76, taper=-0.15, n=24)
    f((0, 0.38, 0), (0.235, 0.10, 0.177), boots, 0.72)
    f((0, 0.81, 0), (0.255, 0.078, 0.216), cream, 0.78)
    f((0, 0.69, 0.204), (0.05, 0.052, 0.022), gold)
    f((0, 0.52, 0.193), (0.14, 0.069, 0.026), boots, 0.65)
    if bob:
        for s in (-1, 1):
            f((s * 0.145, 0.65, 0.175), (0.035, 0.17, 0.035), boots, 0.6)
            f((s * 0.145, 0.594, 0.21), (0.028, 0.029, 0.018), gold)
        f((0, 0.503, 0.183), (0.202, 0.11, 0.036), boots, 0.5)
    else:
        f((0, 0.598, 0.21), (0.016, 0.196, 0.015), cream)
        for s in (-1, 1):
            f(
                (s * 0.102, 0.764, 0.196),
                (0.122, 0.061, 0.033),
                "715046",
                0.45,
                rot=(0, 0, s * 0.44),
            )
            for j in [-1, 0, 1]:
                f(
                    (s * 0.102 + j * 0.053, 0.764 + j * s * 0.023, 0.23),
                    (0.01, 0.055, 0.009),
                    cream,
                    rot=(0, 0, s * 0.44),
                )
    for i in range(7):
        f((0.021 * i - 0.063, 0.53, 0.221), (0.006, 0.005, 0.005), cream, n=6)
    for side in (-1, 1):
        f((side * 0.103, 0.474, 0.216), (0.009, 0.049, 0.008), cream, 0.33, n=8)
    root = body.emit(name)
    eyes = Clay()
    head = Clay()
    f = head.form
    f((0, 0.068, 0.065), (0.401, 0.377, 0.355), skin, 0.87, n=32)
    f((0, 0.148, -0.103), (0.488, 0.477, 0.433), hair, 0.79, n=32)
    f((0, 0.356, 0.085), (0.47, 0.28, 0.36), hair, 0.84, n=32)
    for s in (-1, 1):
        f((s * 0.396, 0.065, 0.06), (0.074, 0.095, 0.064), skin)
        x = s * 0.163
        eyes.form((x, 0, 0.408), (0.072, 0.093, 0.029), "492429")
        eyes.form((x, -0.036, 0.43), (0.05, 0.045, 0.014), "91484a")
        eyes.form((x - 0.023, 0.039, 0.437), (0.021, 0.024, 0.009), cream)
        for j in range(3):
            f(
                (s * (0.206 + j * 0.025), -0.065, 0.36 - j * 0.014),
                (0.011, 0.026, 0.014),
                "f19890",
                rot=(0, 0, -0.27),
            )
        for j in range(36):
            a = j * math.tau / 36
            power = 1 if bob else 0.52
            f(
                (
                    x + 0.145 * signed(math.cos(a), power),
                    0.047 + 0.12 * signed(math.sin(a), power),
                    0.446,
                ),
                (0.015, 0.015, 0.013),
                "6b4942" if bob else "392f34",
                n=8,
            )
        if bob:
            for j in range(5):
                a = j * math.tau / 5
                f(
                    (s * 0.428 + 0.023 * math.sin(a), -0.046 + 0.023 * math.cos(a), 0.153),
                    (0.018, 0.018, 0.02),
                    cream,
                    n=8,
                )
        f((s * 0.384, 0.144, 0.22), (0.082, 0.211, 0.109), hair, 0.85, rot=(0, 0, -s * 0.17))
        if bob:
            f(
                (s * 0.364, 0.003, -0.147),
                (0.16, 0.32, 0.328),
                hair,
                0.86,
                rot=(0, 0, s * 0.2),
                n=24,
            )
        else:
            f((s * 0.23, 0.333, 0.309), (0.175, 0.139, 0.136), hair, 0.85, rot=(0, 0, s * 0.32))
    f((0, 0.07, 0.439), (0.041, 0.012, 0.011), "553c33")
    f((0, -0.088, 0.399), (0.025, 0.019 if bob else 0.009, 0.014), "8d5146")
    for i in range(-3, 4):
        f(
            (i * 0.115, 0.351 + 0.018 * math.cos(i * 2), 0.361 - 0.014 * i * i),
            (0.102, 0.18 + 0.026 * math.sin(i * 3), 0.088),
            hair,
            0.96,
            rot=(0, 0, 0.38 - i * 0.16),
            taper=0.4,
        )
    if bob:
        f((0.035, 0.508, -0.014), (0.54, 0.207, 0.473), "b16e53", 0.83, rot=(0, 0, -0.19), n=36)
        f((0.042, 0.703, -0.021), (0.056, 0.05, 0.053), "925744")
        for s in [-1, 1]:
            f((s * 0.421, -0.132, 0.028), (0.089, 0.302, 0.177), hair, rot=(0, 0, s * 0.34))
    else:
        for i in range(3):
            f(
                (0.062 + i * 0.058, 0.615, 0),
                (0.045, 0.123, 0.066),
                hair,
                rot=(0, 0, -0.85 + i * 0.43),
            )
    # A separate pivot closes the eyes behind stationary frames.
    for i in range(7):
        x = (i - 3) * 0.063
        f(
            (x, 0.574 - 0.52 * x * x, 0.237),
            (0.039, 0.014, 0.021),
            "755449" if not bob else "ca9065",
            rot=(0, 0, -x),
        )
    eyes.emit("Eyes", (0, 0.048, 0), head.emit("Head", (0, 1, 0), root))
    for s, side in [(-1, "L"), (1, "R")]:
        arm = Clay()
        arm.form((s * 0.026, -0.076, 0), (0.101, 0.139, 0.116), cloth, 0.82, rot=(0, 0, 0.26 * s))
        arm.form((s * 0.058, -0.228, 0.01), (0.066, 0.143, 0.066), skin)
        arm.form((s * 0.058, -0.33, 0.028), (0.084, 0.09, 0.087), skin)
        arm.emit("Arm" + side, (s * 0.265, 0.757, 0), root)
        leg = Clay()
        leg.form((0, -0.119, 0), (0.074, 0.158, 0.073), skin)
        leg.form((0, -0.228, 0), (0.088, 0.079, 0.082), cream, 0.72)
        leg.form((0, -0.307, 0.034), (0.114, 0.091, 0.158), boots, 0.76)
        leg.emit("Leg" + side, (s * 0.134, 0.397, 0), root)
    export(name)


def canopy(tree, tint, profile, lobes, lean):
    """Leaf fans grow out from successive branch tips. Keep shade under each fan."""
    width, height, taper = profile
    pine = lobes == 6
    for i in range(16 if pine else 13):
        t = i / (15 if pine else 12)
        angle = i * 2.39996 + lobes
        x, z = math.cos(angle), math.sin(angle)
        spread = width * (1 - taper * t) * (1 - t**3)
        r = spread * (0.61 + 0.09 * math.sin(5 * angle))
        y = 3 + (t * 1.34 - 0.62) * height
        cx, cz = x * r + lean * (t + 0.1), z * r
        scale = (0.38 if pine else 0.46) * width + 0.17 * spread
        base = len(tree.points)
        tree.form(
            (cx, y, cz),
            (scale, scale * (0.48 if pine else 0.69), 0.81 * scale),
            tint,
            rot=(0, -angle, -0.18 if pine else 0.16),
            n=10,
        )
        for k in range(base, len(tree.points)):
            px, nz, up = tree.points[k]
            a = math.atan2(-nz - cz, px - cx)
            # Smooth undulations around the perimeter, no speckled pigment.
            ripple = 1 + 0.105 * math.sin(4 * a + i) + 0.052 * math.sin(7 * a)
            tree.points[k] = xyz((cx + (px - cx) * ripple, up, cz + (-nz - cz) * ripple))
            gain = 0.7 + t * 0.39 + 0.28 * (up - y) / scale
            tree.colors[k] = tuple(c * gain for c in tree.colors[k][:3]) + (1,)
        if i < 9:
            tree.form(
                (cx * 0.5, y - 0.37, cz * 0.5),
                (0.052, math.hypot(r, 0.74) * 0.56, 0.052),
                "675344",
                rot=(0, -angle, -math.atan2(r, 0.74)),
                taper=-0.5,
                n=6,
            )


def bough(tree, path, tint, sides=10):
    """Sweep circular rings along the centreline with a shared seam normal."""
    base = len(tree.points)
    points = [Vector(p[:3]) for p in path]
    axis = Vector((1, 0, 0))
    for k, (p, row) in enumerate(zip(points, path)):
        tangent = (points[min(k + 1, len(path) - 1)] - points[max(k - 1, 0)]).normalized()
        across = tangent.cross(axis).normalized()
        axis = across.cross(tangent).normalized()
        for i in range(sides):
            a = math.tau * i / sides
            tree.points.append(xyz(p + row[3] * (axis * math.cos(a) + across * math.sin(a))))
            tree.colors.append(linear(tint))
            if k:
                j = base + (k - 1) * sides
                u, v = j + i, j + (i + 1) % sides
                tree.faces.append((u, v, v + sides, u + sides))
    tree.faces.append(tuple(reversed(range(base, base + sides))))
    tree.faces.append(tuple(range(len(tree.points) - sides, len(tree.points))))


def trunk(tree, lean):
    """Flared foot and curved forks rooted inside the bole, also used in winter."""
    bough(
        tree,
        [
            (0, -0.3, 0, 0.29),
            (0, 0.04, 0, 0.245),
            (0, 0.24, 0, 0.19),
            (lean * 0.25, 1, 0, 0.158),
            (lean * 0.55, 1.68, 0, 0.13),
            (lean, 2.27, 0.03, 0.085),
            (lean * 0.87, 2.95, 0.04, 0.035),
        ],
        "695346",
        14,
    )
    for i in range(5):
        a = 2.4 * i
        x, z = math.cos(a), math.sin(a)
        y = 1.26 + 0.153 * i
        root = lean * (0.38 + 0.09 * i)
        bough(
            tree,
            [
                (root, y, 0, 0.086),
                (root + 0.22 * x, y + 0.23, 0.22 * z, 0.074),
                (root + 0.58 * x, y + 0.54, 0.55 * z, 0.055),
                (root + 0.8 * x, y + 0.98, 0.74 * z, 0.028),
            ],
            "695346",
            8,
        )


def grove():
    profiles = [
        ("oak", "54886a", (1.57, 1.09, 0.07), 5, 0.30),
        ("maple", "82a358", (1.38, 1.17, 0.16), 4, -0.32),
        ("pine", "377664", (1.14, 1.62, 0.54), 6, 0.18),
    ]
    for name, crown, profile, lobes, lean in profiles:
        tree = Clay()
        trunk(tree, lean)
        canopy(tree, crown, profile, lobes, lean)
        tree.emit(name)
        export(name)
    tree = Clay()
    trunk(tree, 0.14)
    tree.emit("bare")
    export("bare")
    stone = Clay()
    stone.form((0, 0.105, 0), (0.61, 0.454, 0.55), "89919e", 0.72, rot=(0.12, 0.19, -0.14), n=20)
    for i, (x, z, y) in enumerate(stone.points):
        stone.points[i] = (
            x * (1 + 0.18 * math.cos(z * 9 + y * 5)),
            z,
            min(0.39 + 0.15 * x, y + 0.041 * math.sin(x * 13 + z * 4)),
        )
        stone.colors[i] = linear("acb7aa" if y > 0.31 else "637f82" if y > 0.06 else "455e66")
    stone.emit("stone")
    export("stone")
    for name, petals in [
        ("daisy", "fff9e7"),
        ("marigold", "ffaf22"),
        ("poppy", "f56950"),
        ("aster", "9986de"),
    ]:
        flower = Clay()
        f = flower.form
        for stem in range(3):
            x, z, h = (
                0.126 * math.cos(stem * 2.3),
                0.115 * math.sin(stem * 2.3),
                0.23 + stem * 0.087,
            )
            f((x, h * 0.45, z), (0.009, h * 0.62, 0.009), "537654", 0.62, n=6)
            f((x + 0.05, h * 0.38, z), (0.102, 0.017, 0.031), leaf, rot=(0, 0, 0.58), n=6)
            for i in range(7):
                a = math.tau * i / 7
                f(
                    (x + 0.055 * math.cos(a), h + 0.017, z + 0.055 * math.sin(a)),
                    (0.056, 0.016, 0.029),
                    petals,
                    rot=(0, -a, 0.28),
                    n=6,
                )
            f((x, h + 0.022, z), (0.036, 0.022, 0.036), "edaa44", n=8)
        flower.emit(name)
        export(name)


def furniture():
    sofa = Clay()
    f = sofa.form
    f((0, 0.344, 0), (0.843, 0.167, 0.444), "835f48", 0.17, n=24)
    f((0, 0.765, -0.345), (0.854, 0.394, 0.164), "619994", 0.23, n=24)
    for s in [-1, 1]:
        f((s * 0.77, 0.584, 0), (0.122, 0.262, 0.49), "52847d", 0.25)
        f((s * 0.326, 0.519, 0.089), (0.338, 0.128, 0.346), "8fb6a1", 0.26)
        f(
            (s * 0.486, 0.791, 0.001),
            (0.195, 0.198, 0.086),
            cream if s == 1 else gold,
            0.53,
            rot=(-0.24, 0, -s * 0.19),
        )
        for z in [-0.31, 0.31]:
            f((s * 0.682, 0.128, z), (0.07, 0.141, 0.07), toast, 0.65)
    for side in [-1, 1]:
        f((side * 0.326, 0.52, 0.089), (0.344, 0.017, 0.35), "e6d4aa", 0.22)
        f((side * 0.77, 0.842, 0), (0.126, 0.027, 0.47), "ac815b", 0.2)
    sofa.emit("sofa")
    export("sofa")
    bed = Clay()
    f = bed.form
    f((0, 0.251, 0), (0.731, 0.21, 0.89), toast, 0.32, n=24)
    f((0, 0.581, -0.81), (0.736, 0.488, 0.095), toast, 0.38)
    f((0, 0.51, 0), (0.713, 0.174, 0.85), cream, 0.4)
    f((0, 0.634, 0.246), (0.735, 0.174, 0.614), "789ca9", 0.27, n=24)
    f((0, 0.725, -0.266), (0.732, 0.117, 0.114), "ceddd8", 0.35)
    for side in [-1, 1]:
        f((side * 0.333, 0.762, -0.564), (0.303, 0.138, 0.193), "fff7de", 0.46)
    for i in range(4):
        f((0, 0.808, 0.48 + i * 0.056), (0.701, 0.006, 0.013), cream, 0.24)
    bed.emit("bed")
    export("bed")
    table = Clay()
    f = table.form
    f((0, 0.714, 0), (0.724, 0.085, 0.551), "c79a6f", 0.16, n=24)
    for s in [-1, 1]:
        for t in [-1, 1]:
            f(
                (0.504 * s, 0.352, 0.346 * t),
                (0.078, 0.357, 0.078),
                toast,
                0.54,
                rot=(0, 0, s * 0.11),
            )
    f((0.24, 0.843, 0.05), (0.235, 0.048, 0.161), jade, 0.32, rot=(0, 0.18, 0))
    f((0.24, 0.841, 0.05), (0.229, 0.033, 0.165), "f8efce", 0.18, rot=(0, 0.18, 0))
    f((0.24, 0.892, 0.05), (0.233, 0.008, 0.168), jade, 0.18, rot=(0, 0.18, 0))
    for i in range(7):
        f(
            (0.23 * math.sin(i), 0.799, -0.42 + i * 0.139),
            (0.34, 0.0025, 0.004),
            "ac7950",
            0.26,
            n=10,
        )
    for side, glaze in [(-1, cream), (1, "da7357")]:
        x, z = -0.28 + side * 0.067, side * 0.183
        f((x, 0.904, z), (0.099, 0.103, 0.099), glaze, 0.58, taper=0.10)
        f((x, 1.005, z), (0.092, 0.007, 0.092), cocoa)
        for i in range(10):
            a = math.pi * (i / 9 - 0.5)
            f(
                (x - 0.087 - 0.071 * math.cos(a), 0.917 + 0.061 * math.sin(a), z),
                (0.019, 0.019, 0.017),
                glaze,
                n=8,
            )
    table.emit("table")
    export("table")
    pot = Clay()
    f = pot.form
    f((0, 0.28, 0), (0.348, 0.287, 0.348), "d27850", 0.75, taper=0.18)
    f((0, 0.49, 0), (0.373, 0.078, 0.373), "ffaf6a", 0.64)
    f((0, 0.553, 0), (0.33, 0.022, 0.33), "513e33")
    for i in range(11):
        a = i * math.tau / 11
        f(
            (0.207 * math.cos(a), 0.86 + 0.15 * math.sin(4 * a), 0.207 * math.sin(a)),
            (0.089, 0.411, 0.036),
            [jade, leaf, "9dbd53"][i % 3],
            rot=(0.66 * math.sin(a), a, -0.64 * math.cos(a)),
        )
    pot.emit("pot")
    export("pot")
    art = Clay()
    f = art.form
    f((0, 0, 0), (0.59, 0.453, 0.058), toast, 0.32)
    f((0, 0, 0.024), (0.516, 0.385, 0.052), cream, 0.32)
    f((0.17, 0.102, 0.081), (0.173, 0.173, 0.022), rose)
    f((-0.11, -0.189, 0.081), (0.361, 0.117, 0.027), jade)
    art.emit("art")
    export("art")


bpy.ops.wm.read_factory_settings(use_empty=True)
material = bpy.data.materials.new("Matte clay")
material.use_nodes = True
shader = material.node_tree.nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value = 0.94
shader.inputs["Specular IOR Level"].default_value = 0.04


def landscape():
    """PWI1 radial height field. The south shore meets the starting dock at z=15."""
    import struct
    from math import cos, exp, sin, tau

    def ease(a, b, x):
        t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)

    data = bytearray(b"PWI1")
    for i in range(512):
        a = i * tau / 512
        coast = (
            324 + 42 * cos(3 * a + 0.5) + 26 * sin(5 * a - 0.4) + 18 * cos(8 * a) + 7 * sin(15 * a)
        )
        coast += (376 - coast) * ease(0.82, 0.996, sin(a))
        lake = (
            112
            + 17 * cos(2 * a - 0.5)
            + 11 * sin(3 * a + 0.7)
            + 6 * cos(6 * a - 0.6)
            + 3 * sin(9 * a)
        )
        # Keep every old parcel, extending only into the ocean. The protected
        # landing faces south, with a pair of spurs to either side of the bay.
        headland = (0.5 + 0.5 * cos(11 * a + 0.8 * sin(6 * a))) ** 2
        headland *= 0.67 + 0.33 * sin(23 * a + sin(5 * a))
        coast += (29 * headland + 5 * (1 + sin(33 * a))) * ease(0.05, 0.25, 1 - sin(a))
        coast += 23 * exp(-(((a - 1.375) / 0.064) ** 2)) + 16 * exp(-(((a - 1.76) / 0.054) ** 2))
        if abs(a - tau / 4) < 0.078:
            coast = 376 + (coast - 376) * ease(0.061, 0.078, abs(a - tau / 4))
        data.extend(struct.pack("<ff", lake, coast))
        for j in range(97):
            u = j / 96
            r = lake + (coast - lake) * u
            x, z = r * cos(a), r * sin(a)
            inland = coast - r
            # Oblique mountain blocks, not concentric rings. Distances and
            # Gaussian half widths are metres in the original survey grid.
            xx = x + 6 * sin(z / 35) + 3 * sin(x / 18 + z / 21)
            zz = z + 7 * sin(x / 39) + 3 * cos(z / 23 - x / 27)

            def spur(cx, cz, length, width, bearing, xx=xx, zz=zz):
                dx, dz = xx - cx, zz - cz
                along = dx * cos(bearing) + dz * sin(bearing)
                across = dz * cos(bearing) - dx * sin(bearing)
                return exp(-((along / length) ** 2) - (across / width) ** 2)

            massif = (
                107 * spur(-117, -197, 151, 83, -0.48)
                + 73 * spur(136, -163, 121, 63, 0.72)
                + 57 * spur(231, 21, 144, 79, 1.36)
                + 68 * spur(-208, 42, 135, 69, 1.15)
                + 38 * spur(-96, 213, 125, 63, -0.74)
                + 32 * spur(135, 247, 121, 62, 0.87)
            )
            draw = abs(xx + 34 * sin(zz / 84) + 0.46 * zz - 137)
            fold = 1 - 0.35 * exp(-((draw / 24) ** 2))
            knoll = (
                5
                + 2.2 * sin(xx / 31 + zz / 47)
                + 1.6 * cos(zz / 22 - xx / 38)
                + 0.67 * sin(xx / 11) * cos(zz / 14)
            )
            # A coastal terrace carries the town west and east of the landing.
            apron = ease(22, 81, math.hypot(max(0, abs(x) - 26), z - 361))
            exposure = ease(0.06, 0.54, headland) * (1 - ease(0.82, 0.99, sin(a)))
            cliff = exposure * (9 + 6 * cos(7 * a) + 2 * sin(29 * a))
            # A low marine bench lies under each sharp bluff. Bays taper
            # gradually, and both valley floors and lake margins drain down.
            toe = cliff * (0.22 + 0.78 * ease(0, 7, inland)) * exp(-((inland / 47) ** 2))
            height = (
                apron
                * ease(0, 50, r - lake)
                * (
                    (massif * fold + knoll) * ease(-2, 74, inland)
                    + toe
                    + 0.19 * sin(xx / 4.6) * cos(zz / 6.8) * ease(3, 20, inland)
                )
            )
            data.extend(struct.pack("<f", height))
    (OUT / "world.pwi").write_bytes(data)
    manifest["world"] = hashlib.sha256(data).hexdigest()


if __name__ == "__main__":
    landscape()
    companion("Inviter", True)
    companion("Invitee", False)
    grove()
    furniture()
    (OUT / "manifest.json").write_text(json.dumps(manifest, sort_keys=True))
    with zipfile.ZipFile(OUT.parent / "clay.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        for filename in ["manifest.json"] + [
            "world.pwi" if k == "world" else k + ".glb" for k in sorted(manifest)
        ]:
            archive.write(OUT / filename, filename)
