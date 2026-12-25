"""Render the island's clay palette into transparent, build-only UI sprites."""

import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clay

out = clay.OUT.parents[1] / "client" / "assets" / "clay_icons"
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 12
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 160
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.world = bpy.data.worlds.new("Milk")
scene.world.color = (0.47, 0.56, 0.59)
mat = clay.material.node_tree
pigment = mat.nodes.new("ShaderNodeVertexColor")
pigment.layer_name = "Pigment"
mat.links.new(pigment.outputs["Color"], clay.shader.inputs["Base Color"])
bpy.ops.object.camera_add(location=(0, -8, 1.7))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 2.36
scene.camera.rotation_euler = (-scene.camera.location).to_track_quat("-Z", "Y").to_euler()
for loc, power, width in [((-3, -4, 5), 410, 1.7), ((4, -2, 2), 145, 4), ((0, 3, 4), 310, 3)]:
    bpy.ops.object.light_add(type="AREA", location=loc)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
    light.data.energy = power
    light.data.shape = "DISK"
    light.data.size = width

milk, peach, mint, cocoa, gold, berry, sky = (
    "f6f1e7",
    "d98367",
    "7fbcb1",
    "455e5c",
    "efbd70",
    "e25351",
    "81c4dc",
)


def render(name, tilt=-0.11):
    obj = model.emit(name)
    obj.rotation_euler.y = tilt
    obj.rotation_euler.z = 0.12
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(obj, do_unlink=True)


def bar(a, b, w, color, z=0.25):
    x, y = a
    u, v = b
    f(
        ((x + u) / 2, (y + v) / 2, z),
        (math.hypot(x - u, y - v) / 2 + w, w, w),
        color,
        0.82,
        rot=(0, 0, math.atan2(v - y, u - x)),
    )


def heart(x, y, z, r):
    for s in (-1, 1):
        f(
            (x + s * r * 0.36, y, z),
            (r * 0.56, r * 0.92, r * 0.43),
            berry,
            0.86,
            rot=(0, 0, -s * 0.61),
        )


def letter(y, z):
    f((0, y, z), (0.94, 0.64, 0.21), milk, 0.38, n=32)
    for s in [-1, 1]:
        bar((s * 0.8, y + 0.43), (0, y - 0.1), 0.045, "de9862", z + 0.207)
    heart(0, y - 0.12, z + 0.247, 0.37)


for key in [
    "chat",
    "createInvitation",
    "acceptInvitation",
    "restoreHome",
    "addDevice",
    "build",
    "life",
    "close",
    "add",
    "stickers",
    "file",
    "photo",
    "save",
    "send",
    "game",
    "shikaku",
    "kings",
    "pipes",
    "atoms",
    "solo",
    "coop",
    "race",
    "countdowns",
    "mail",
    "land",
    "house",
    "decor",
    "floor",
    "wall",
    "door",
    "window",
    "sofa",
    "bed",
    "table",
    "pot",
    "art",
    "erase",
    "road",
    "dock",
    "fence",
    "undo",
    "turn",
    "kiss",
    "hug",
    "holdHands",
    "together",
]:
    model = clay.Clay()
    f = model.form
    if key in ("chat", "createInvitation", "mail"):
        letter(0, 0)
    elif key == "acceptInvitation":
        letter(0.26, -0.23)
        f((0, -0.326, 0.12), (0.99, 0.452, 0.367), mint, 0.37, n=32)
        f((0, -0.228, 0.492), (0.342, 0.084, 0.04), milk, 0.54)
    elif key == "restoreHome":
        for j in range(24):
            a = j * math.tau / 24
            f(
                (-0.42 + 0.385 * math.cos(a), 0.467 + 0.385 * math.sin(a), 0),
                (0.148, 0.148, 0.15),
                gold,
            )
        bar((-0.19, 0.18), (0.73, -0.8), 0.145, gold)
        for t in (0.35, 0.64):
            bar((t, -t), (t + 0.22, -t + 0.21), 0.119, gold)
    elif key == "addDevice":
        f((-0.16, 0, 0), (0.58, 0.94, 0.185), sky, 0.36, n=32)
        f((-0.16, 0.04, 0.17), (0.465, 0.73, 0.073), milk, 0.32, n=32)
        bar((0.32, -0.39), (0.98, -0.39), 0.117, mint, 0.36)
        bar((0.65, -0.06), (0.65, -0.72), 0.117, mint, 0.36)
    elif key in ("land", "floor", "road", "dock"):
        f((0, 0, 0), (0.92, 0.76, 0.19), mint if key in ("land", "road") else cocoa, 0.35)
        if key == "road":
            bar((-0.44, -0.65), (0.43, 0.65), 0.29, "d9985e")
        elif key == "land":
            for s in (-1, 1):
                f((s * 0.21, 0.1, 0.28), (0.23, 0.47, 0.14), "97c66f", rot=(0, 0, -s * 0.65))
        else:
            for i in range(4):
                f(
                    (0, (i - 1.5) * 0.37, 0.22),
                    (0.89, 0.166, 0.08),
                    gold if key == "floor" else "d58c62",
                    0.32,
                )
    elif key in ("house", "wall", "door", "window", "art"):
        f((0, -0.09, 0), (0.79, 0.78, 0.18), peach if key == "wall" else "bf7754", 0.3)
        if key == "house":
            for s in [-1, 1]:
                bar((s * 0.89, 0.23), (0, 0.9), 0.17, berry)
            f((0, -0.5, 0.23), (0.25, 0.37, 0.08), milk, 0.4)
        elif key == "wall":
            for y in [-0.4, 0.14]:
                bar((-0.75, y), (0.75, y), 0.05, milk)
            for i in range(3):
                bar(
                    ((i % 2) * 0.55 - 0.25, i * 0.52 - 0.84),
                    ((i % 2) * 0.55 - 0.25, i * 0.52 - 0.41),
                    0.05,
                    milk,
                )
        else:
            f((0, -0.09, 0.2), (0.63, 0.64, 0.07), mint if key == "door" else sky, 0.32)
            if key == "window":
                bar((0, -0.8), (0, 0.6), 0.07, milk, 0.32)
                bar((-0.71, -0.1), (0.71, -0.1), 0.07, milk, 0.32)
            else:
                f((0.34, 0.2 if key == "art" else -0.16, 0.31), (0.16, 0.16, 0.1), gold)
                if key == "art":
                    f((-0.15, -0.45, 0.29), (0.45, 0.22, 0.07), mint)
    elif key in ("decor", "sofa", "bed", "table", "fence"):
        for s in [-1, 1]:
            bar((s * 0.62, -0.75), (s * 0.62, 0.77 if key == "fence" else 0.03), 0.12, cocoa, 0)
        if key == "fence":
            for y in [-0.22, 0.38]:
                bar((-0.86, y), (0.86, y), 0.108, "de915b")
        else:
            f((0, -0.19, 0), (0.97, 0.21, 0.45), gold if key == "table" else peach, 0.39)
            if key == "bed":
                f((-0.63, 0.18, 0), (0.31, 0.2, 0.45), milk)
                f((0.31, 0.04, 0), (0.64, 0.27, 0.48), sky, 0.46)
            elif key != "table":
                f((0, 0.22, -0.19), (0.89, 0.45, 0.22), peach, 0.52)
                for s in [-1, 1]:
                    f(
                        (s * 0.77, 0, 0.24),
                        (0.22, 0.36, 0.32),
                        milk if key == "decor" else berry,
                        0.61,
                    )
    elif key == "pot":
        f((0, -0.45, 0), (0.57, 0.43, 0.44), peach, 0.5)
        for i in [-1, 0, 1]:
            f((i * 0.36, 0.36, 0.02), (0.24, 0.53, 0.22), mint, rot=(0, 0, -i * 0.7))
    elif key == "erase":
        for s in [-1, 1]:
            f(
                (s * 0.32, s * 0.32, 0),
                (0.45, 0.46, 0.25),
                milk if s < 0 else peach,
                0.34,
                rot=(0, 0, 0.78),
            )
    elif key in ("turn", "undo"):
        color = mint if key == "turn" else peach
        last = (0.13, -0.65)
        for i in range(16):
            a = -1.36 + i * 0.23
            pt = (0.67 * math.cos(a), 0.67 * math.sin(a))
            bar(last, pt, 0.127, color)
            last = pt
        bar(last, (-0.81, 0.52), 0.15, color)
        bar((-0.81, 0.52), (-0.73, 0.96), 0.15, color)
        bar((-0.81, 0.52), (-0.36, 0.49), 0.15, color)
    elif key in ("kiss", "hug", "holdHands", "together"):
        for s in (-1, 1):
            if key != "holdHands":
                f((s * 0.45, 0.02, 0), (0.49, 0.58, 0.42), "553736")
                f((s * 0.43, -0.12, 0.23), (0.415, 0.397, 0.26), milk)
                f((s * 0.32, -0.08, 0.49), (0.055, 0.077, 0.036), cocoa)
            if key in ("hug", "holdHands"):
                bar((s * 0.81, -0.28), (-s * 0.12, -0.55), 0.21, mint if s == 1 else peach, 0.49)
                f((-s * 0.13, -0.55, 0.58), (0.22, 0.21, 0.19), milk)
        heart(0, -0.26 if key == "kiss" else 0.56, 0.61, 0.41)
    elif key == "build":
        bar((-0.62, -0.82), (0.38, 0.48), 0.204, "b26440", 0)
        bar((-0.13, 0.841), (0.75, 0.16), 0.283, gold, 0.02)
        bar((0.65, 0.34), (0.85, 0.075), 0.205, "cf7840", 0.08)
        f((-0.56, -0.72, 0.186), (0.075, 0.075, 0.038), milk)
    elif key == "life":
        for j in range(8):
            a = j * math.tau / 8
            f(
                (0.743 * math.cos(a), 0.743 * math.sin(a), 0),
                (0.27, 0.18, 0.184),
                "e6b976",
                0.56,
                rot=(0, 0, a),
            )
        f((0, 0, 0), (0.805, 0.805, 0.273), milk)
        f((0, 0, 0.214), (0.419, 0.419, 0.105), "b16f4e")
        f((0, 0, 0.269), (0.33, 0.33, 0.083), "749d94")
    elif key in ("close", "add"):
        for j in [0, 1]:
            a = (math.pi / 4 if key == "close" else 0) + j * math.pi / 2
            f(
                (0, 0, 0),
                (0.98, 0.197, 0.17),
                peach if key == "close" else mint,
                0.77,
                rot=(0, 0, a),
            )
    elif key in ("solo", "coop", "race"):
        if key == "race":
            for x, y, color in [(-0.38, -0.16, peach), (0.38, 0.16, mint)]:
                bar((x, -0.73), (x, 0.75), 0.09, cocoa)
                f((x + 0.18, y + 0.35, 0.14), (0.3, 0.27, 0.12), color, 0.28)
            bar((-0.82, -0.76), (0.83, -0.76), 0.10, gold)
        else:
            centers = [0] if key == "solo" else [-0.42, 0.42]
            for i, x in enumerate(centers):
                color = mint if i == 0 else peach
                f((x, -0.32, 0), (0.36, 0.44, 0.25), color, 0.45)
                f((x, 0.31, 0.05), (0.35, 0.35, 0.3), milk)
                for side in [-1, 1]:
                    f((x + side * 0.115, 0.3, 0.32), (0.042, 0.058, 0.03), cocoa)
            if key == "coop":
                f((0, -0.26, 0.25), (0.2, 0.13, 0.12), gold)
    elif key in ("shikaku", "kings", "pipes", "atoms"):
        f((0, 0, 0), (0.91, 0.91, 0.17), milk, 0.32)
        if key == "shikaku":
            f((-0.41, 0.34, 0.19), (0.36, 0.48, 0.12), peach, 0.22)
            f((0.37, 0.34, 0.19), (0.36, 0.48, 0.12), mint, 0.22)
            f((0, -0.45, 0.19), (0.76, 0.28, 0.12), sky, 0.22)
        elif key == "kings":
            for x, y, color in [
                (-0.4, 0.4, sky),
                (0.4, 0.4, peach),
                (-0.4, -0.4, gold),
                (0.4, -0.4, mint),
            ]:
                f((x, y, 0.19), (0.36, 0.36, 0.1), color, 0.24)
            f((0.35, 0.32, 0.36), (0.25, 0.12, 0.08), cocoa, 0.5)
            for x in [0.17, 0.35, 0.53]:
                bar((x, 0.34), (x, 0.59 if x == 0.35 else 0.51), 0.075, cocoa, 0.37)
        elif key == "pipes":
            for a, b in [
                ((-0.65, 0.38), (0.26, 0.38)),
                ((0.26, 0.38), (0.26, -0.51)),
                ((0.26, -0.51), (0.72, -0.51)),
            ]:
                bar(a, b, 0.17, cocoa, 0.27)
                bar(a, b, 0.115, sky, 0.39)
            f((-0.65, 0.38, 0.4), (0.23, 0.23, 0.11), mint)
        else:
            for a, b in [
                ((-0.48, 0.48), (0.48, 0.48)),
                ((0.48, 0.48), (0.48, -0.48)),
                ((-0.48, -0.48), (0.48, -0.48)),
            ]:
                bar(a, b, 0.067, cocoa, 0.24)
            bar((-0.48, 0.34), (0.48, 0.34), 0.06, cocoa, 0.24)
            for x in [-0.48, 0.48]:
                for y in [-0.48, 0.48]:
                    f((x, y, 0.32), (0.244, 0.244, 0.14), sky if x == y else peach)
    elif key == "countdowns":
        # Raised calendar leaf with a clay heart, readable at toolbar size.
        f((0, -0.06, -0.07), (0.89, 0.83, 0.23), mint, 0.38, n=32)
        f((0, -0.10, 0.11), (0.84, 0.75, 0.16), milk, 0.34, n=32)
        f((0, 0.49, 0.19), (0.86, 0.23, 0.15), peach, 0.46, n=32)
        for x in (-0.46, 0.46):
            bar((x, 0.54), (x, 0.84), 0.103, cocoa, 0.32)
        heart(0, -0.23, 0.32, 0.50)
    elif key == "game":
        f((0, 0, 0), (0.79, 0.79, 0.44), peach, 0.46, n=32)
        for x, y in [(0, 0), (0.4, 0.4), (-0.4, -0.4), (-0.4, 0.4), (0.4, -0.4)]:
            f((x, y, 0.427), (0.128, 0.128, 0.055), milk)
    elif key == "stickers":
        f((0, 0, 0), (0.955, 0.955, 0.404), gold)
        for s in (-1, 1):
            f((0.325 * s, 0.173, 0.4), (0.085, 0.143, 0.05), cocoa)
            bar((0, -0.321), (0.31 * s, -0.17), 0.061, cocoa, 0.389)
    elif key in ("file", "photo"):
        f((0, 0, 0), (0.858, 0.91, 0.153), milk, 0.32, n=32)
        if key == "photo":
            f((0, 0.07, 0.154), (0.71, 0.652, 0.052), sky, 0.35)
            f((0.27, 0.32, 0.224), (0.2, 0.2, 0.051), gold)
            f((-0.159, -0.282, 0.234), (0.593, 0.315, 0.061), mint)
        else:
            for y in [-0.32, 0.018, 0.365]:
                bar((-0.47, y), (0.47, y), 0.081, peach)
    elif key == "save":
        bar((0, 0.85), (0, -0.36), 0.15, mint)
        for s in [-1, 1]:
            bar((0, -0.36), (s * 0.4, -0.06), 0.138, mint)
        bar((-0.65, -0.78), (0.65, -0.78), 0.144, mint)
    elif key == "send":
        bar((-0.745, 0.63), (0.877, 0.05), 0.189, peach)
        bar((-0.745, -0.56), (0.877, 0.05), 0.189, peach)
        bar((-0.47, 0.26), (0.625, 0.05), 0.108, peach)
        bar((-0.47, -0.21), (0.625, 0.05), 0.108, peach)
    render(key, 0 if key in ["add", "close", "send", "save"] else -0.11)


# Portraits share the exact hair, accessories and facial geometry of the avatars.
def portrait(name):
    obj = bpy.data.objects["Head"]
    obj.parent = None
    obj.location = (0, 0, -0.30)
    obj.scale = (1.61,) * 3
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    for item in list(scene.objects):
        if item.type == "MESH":
            bpy.data.objects.remove(item, do_unlink=True)


clay.export = portrait
clay.companion("Inviter", True)
clay.companion("Invitee", False)
