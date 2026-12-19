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
scene.world.color = (0.52, 0.46, 0.42)
mat = clay.material.node_tree
pigment = mat.nodes.new("ShaderNodeVertexColor")
pigment.layer_name = "Pigment"
mat.links.new(pigment.outputs["Color"], clay.shader.inputs["Base Color"])
bpy.ops.object.camera_add(location=(0, -8, 1.7))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 2.36
scene.camera.rotation_euler = (-scene.camera.location).to_track_quat("-Z", "Y").to_euler()
for loc, power, width in [((-3, -4, 5), 480, 4), ((4, -2, 2), 145, 4), ((0, 3, 4), 310, 3)]:
    bpy.ops.object.light_add(type="AREA", location=loc)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
    light.data.energy = power
    light.data.shape = "DISK"
    light.data.size = width

milk, peach, mint, cocoa, gold, berry, sky = (
    "fff0cc",
    "ff9163",
    "66baa1",
    "793f32",
    "ffc253",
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
    "mail",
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
    obj.location = (0, 0, -0.16)
    obj.scale = (1.93,) * 3
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    for item in list(scene.objects):
        if item.type == "MESH":
            bpy.data.objects.remove(item, do_unlink=True)


clay.export = portrait
clay.companion("Inviter", True)
clay.companion("Invitee", False)
