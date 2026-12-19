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
    """Soft bob and berry clip, or windswept curls and a tiny sprout."""
    skin = "ffcfaa" if bob else "efb488"
    hair = "4b2325" if bob else "693426"
    cloth = "698439" if bob else "d88335"
    boots = "395835" if bob else "315460"
    body = Clay()
    f = body.form
    f((0, 0.59, 0), (0.264, 0.306, 0.205), cloth, 0.76, taper=-0.15, n=24)
    f((0, 0.38, 0), (0.235, 0.10, 0.177), boots, 0.72)
    f((0, 0.81, 0), (0.255, 0.078, 0.216), cream, 0.78)
    f((0, 0.69, 0.204), (0.05, 0.052, 0.022), gold)
    f((0, 0.52, 0.193), (0.14, 0.069, 0.026), boots, 0.65)
    root = body.emit(name)
    head = Clay()
    f = head.form
    f((0, 0.068, 0.065), (0.401, 0.377, 0.355), skin, 0.87, n=32)
    f((0, 0.148, -0.103), (0.488, 0.477, 0.433), hair, 0.79, n=32)
    f((0, 0.356, 0.085), (0.47, 0.28, 0.36), hair, 0.84, n=32)
    for s in (-1, 1):
        f((s * 0.396, 0.065, 0.06), (0.074, 0.095, 0.064), skin)
        f((s * 0.144, 0.068, 0.409), (0.026, 0.061, 0.019), ink, n=16)
        f((s * 0.23, 0.006, 0.37), (0.055, 0.026, 0.017), "ed8e7b", rot=(0, s * 0.5, 0))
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
    f((-0.119, 0.346, 0.326), (0.282, 0.134, 0.129), hair, 0.86, rot=(0, 0, 0.23), n=24)
    f((0.18, 0.332, 0.319), (0.184, 0.112, 0.13), hair, 0.9, rot=(0, 0, -0.38))
    if bob:
        for i in range(5):
            a = math.tau * i / 5
            f(
                (0.325 + 0.059 * math.cos(a), 0.426 + 0.055 * math.sin(a), 0.329),
                (0.049, 0.051, 0.046),
                "ff9180",
                n=12,
            )
        f((0.325, 0.426, 0.37), (0.042, 0.042, 0.038), gold)
        f((0.401, 0.472, 0.267), (0.047, 0.109, 0.041), leaf, rot=(0, 0, -0.71))
    else:
        f((0, 0.621, 0), (0.036, 0.096, 0.036), jade)
        for s in (-1, 1):
            f(
                (s * 0.085, 0.711, 0.01),
                (0.113, 0.046, 0.069),
                leaf if s == 1 else jade,
                rot=(0, 0, s * 0.45),
            )
    head.emit("Head", (0, 1, 0), root)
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
    """Sculpt one continuous crown. Low-frequency variation fades at the poles."""
    base = len(tree.points)
    tree.form((0, 3, 0), (1, 1, 1), tint, n=40)
    width, height, taper = profile
    for i in range(base, len(tree.points)):
        x, neg_z, up = tree.points[i]
        z, y = -neg_z, up - 3
        a = math.atan2(z, x)
        belt = max(0.0, 1 - y * y)
        wave = math.sin(lobes * a + y * 1.8) + 0.52 * math.cos(3 * a - y)
        radius = width * (1 - taper * y) * (1 + 0.083 * belt * wave)
        lift = 0.13 * belt * math.sin(3 * a + 0.6)
        tree.points[i] = xyz(
            (x * radius + lean * (y + 0.6), 3 + height * y + lift, z * radius * 0.91)
        )
        # A pale upper wash and cooler underside keep the clay readable in shade.
        gain = 0.99 + y * 0.16 + 0.03 * wave * belt
        tree.colors[i] = tuple(min(1.0, c * gain) for c in tree.colors[i][:3]) + (1,)


def grove():
    profiles = [
        ("oak", "80a575", (1.73, 1.42, 0.08), 5, 0.23),
        ("maple", "ebbb58", (1.53, 1.59, 0.21), 4, -0.24),
        ("pine", "599486", (1.31, 1.94, 0.42), 6, 0.12),
    ]
    for name, crown, profile, lobes, lean in profiles:
        tree = Clay()
        f = tree.form
        f((0, 1.09, 0), (0.365, 1.46, 0.36), "99634c", 0.69, rot=(0, 0, -0.07), taper=-0.25, n=24)
        for s in (-1, 1):
            f((s * 0.356, 1.64, 0), (0.145, 0.77, 0.151), "99634c", 0.85, rot=(0, 0, -0.64 * s))
        canopy(tree, crown, profile, lobes, lean)
        for i in range(5):
            a = i * math.tau / 5
            f(
                (0.36 * math.cos(a), 0.15, 0.36 * math.sin(a)),
                (0.115, 0.31, 0.084),
                "8bb365" if i % 2 else "68975e",
                rot=(0.78 * math.sin(a), 0, -0.78 * math.cos(a)),
            )
        tree.emit(name)
        export(name)
    stone = Clay()
    stone.form((0, 0.105, 0), (0.61, 0.454, 0.55), "89919e", 0.72, rot=(0.12, 0.19, -0.14), n=20)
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
        f((0, 0.126, 0), (0.019, 0.245, 0.019), "476732", 0.7, n=8)
        for s in [-1, 1]:
            f((0.083 * s, 0.098, 0), (0.119, 0.044, 0.061), leaf, rot=(0, 0, 0.45 * s), n=10)
        for i in range(5):
            a = math.tau * i / 5
            f(
                (0.113 * math.cos(a), 0.386 + 0.08 * math.sin(a), -0.08 * math.sin(a)),
                (0.104, 0.082, 0.092),
                petals,
                n=10,
            )
        f((0, 0.438, 0.056), (0.099, 0.086, 0.09), "ffbe21" if name != "marigold" else cream, n=12)
        flower.emit(name)
        export(name)


def furniture():
    sofa = Clay()
    f = sofa.form
    f((0, 0.344, 0), (0.843, 0.167, 0.444), "bc5648", 0.37, n=24)
    f((0, 0.765, -0.345), (0.854, 0.394, 0.164), rose, 0.46, n=24)
    for s in [-1, 1]:
        f((s * 0.77, 0.584, 0), (0.122, 0.262, 0.49), rose, 0.48)
        f((s * 0.326, 0.519, 0.089), (0.338, 0.128, 0.346), "f08766", 0.42)
        f(
            (s * 0.486, 0.791, 0.001),
            (0.195, 0.198, 0.086),
            cream if s == 1 else gold,
            0.53,
            rot=(-0.24, 0, -s * 0.19),
        )
        for z in [-0.31, 0.31]:
            f((s * 0.682, 0.128, z), (0.07, 0.141, 0.07), toast, 0.65)
    sofa.emit("sofa")
    export("sofa")
    bed = Clay()
    f = bed.form
    f((0, 0.251, 0), (0.731, 0.21, 0.89), toast, 0.32, n=24)
    f((0, 0.581, -0.81), (0.736, 0.488, 0.095), toast, 0.38)
    f((0, 0.51, 0), (0.713, 0.174, 0.85), cream, 0.4)
    f((0, 0.634, 0.246), (0.735, 0.174, 0.614), gold, 0.4, n=24)
    f((0, 0.725, -0.266), (0.732, 0.117, 0.114), "ffe497", 0.53)
    f((0, 0.762, -0.564), (0.495, 0.137, 0.197), "fff7de", 0.55)
    bed.emit("bed")
    export("bed")
    table = Clay()
    f = table.form
    f((0, 0.714, 0), (0.724, 0.085, 0.551), "d78f50", 0.4, n=24)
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
    f((-0.26, 0.91, 0.07), (0.109, 0.115, 0.103), cream, 0.54)
    f((-0.26, 1.022, 0.07), (0.084, 0.009, 0.081), cocoa)
    table.emit("table")
    export("table")
    pot = Clay()
    f = pot.form
    f((0, 0.28, 0), (0.348, 0.287, 0.348), "d27850", 0.75, taper=0.18)
    f((0, 0.49, 0), (0.373, 0.078, 0.373), "ffaf6a", 0.64)
    for i in range(7):
        a = i * math.tau / 7
        f(
            (0.207 * math.cos(a), 0.86 + 0.15 * math.sin(4 * a), 0.207 * math.sin(a)),
            (0.15, 0.411, 0.145),
            [jade, leaf, "9dbd53"][i % 3],
            rot=(0.53 * math.sin(a), 0, -0.53 * math.cos(a)),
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
if __name__ == "__main__":
    companion("Inviter", True)
    companion("Invitee", False)
    grove()
    furniture()
    (OUT / "manifest.json").write_text(json.dumps(manifest, sort_keys=True))
    with zipfile.ZipFile(OUT.parent / "clay.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        for filename in ["manifest.json"] + [k + ".glb" for k in sorted(manifest)]:
            archive.write(OUT / filename, filename)
