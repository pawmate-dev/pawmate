"""Render the island's clay palette into transparent, build-only UI sprites."""
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import clay

out = clay.OUT.parents[1] / "client" / "assets" / "clay_icons"
out.mkdir(parents=True, exist_ok=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 160
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.world = bpy.data.worlds.new("Milk")
scene.world.color = (.52,.46,.42)
mat = clay.material.node_tree
pigment = mat.nodes.new("ShaderNodeVertexColor")
pigment.layer_name = "Pigment"
mat.links.new(pigment.outputs["Color"], clay.shader.inputs["Base Color"])
bpy.ops.object.camera_add(location=(0,-8,1.7))
scene.camera = bpy.context.object
scene.camera.data.type = 'ORTHO'
scene.camera.data.ortho_scale = 2.36
scene.camera.rotation_euler = (-scene.camera.location).to_track_quat('-Z','Y').to_euler()
for loc, power, width in [((-3,-4,5), 480,4), ((4,-2,2),145,4), ((0,3,4),310,3)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat('-Z','Y').to_euler()
    light.data.energy = power
    light.data.shape = 'DISK'
    light.data.size = width

milk, peach, mint, cocoa, gold, berry, sky = "fff0cc","ff9163","66baa1","793f32","ffc253","e25351","81c4dc"


def render(name, tilt=-.11):
    obj = model.emit(name)
    obj.rotation_euler.y = tilt
    obj.rotation_euler.z = .12
    scene.render.filepath = str(out / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(obj,do_unlink=True)


def bar(a,b,w,color,z=.25):
    x,y=a
    u,v=b
    f(((x+u)/2,(y+v)/2,z),(math.hypot(x-u,y-v)/2+w,w,w),color,.82,rot=(0,0,math.atan2(v-y,u-x)))


def heart(x,y,z,r):
    for s in (-1,1):
        f((x+s*r*.36,y,z),(r*.56,r*.92,r*.43),berry,.86,rot=(0,0,-s*.61))


def letter(y,z):
    f((0,y,z),(.94,.64,.21),milk,.38,n=32)
    for s in [-1,1]:
        bar((s*.8,y+.43),(0,y-.1),.045,"de9862",z+.207)
    heart(0,y-.12,z+.247,.37)


for key in ["chat","createInvitation","acceptInvitation","restoreHome","addDevice","build","life","close","add","stickers","file","photo","save","send","game","mail"]:
    model = clay.Clay()
    f = model.form
    if key in ("chat","createInvitation","mail"):
        letter(0,0)
    elif key=="acceptInvitation":
        letter(.26,-.23)
        f((0,-.326,.12),(.99,.452,.367),mint,.37,n=32)
        f((0,-.228,.492),(.342,.084,.04),milk,.54)
    elif key=="restoreHome":
        for j in range(24):
            a=j*math.tau/24
            f((-.42+.385*math.cos(a),.467+.385*math.sin(a),0),(.148,.148,.15),gold)
        bar((-.19,.18),(.73,-.8),.145,gold)
        for t in (.35,.64):
            bar((t,-t), (t+.22,-t+.21),.119,gold)
    elif key=="addDevice":
        f((-.16,0,0),(.58,.94,.185),sky,.36,n=32)
        f((-.16,.04,.17),(.465,.73,.073),milk,.32,n=32)
        bar((.32,-.39),(.98,-.39),.117,mint,.36)
        bar((.65,-.06),(.65,-.72),.117,mint,.36)
    elif key=="build":
        bar((-.62,-.82),(.38,.48),.204,"b26440",0)
        bar((-.13,.841),(.75,.16),.283,gold,.02)
        bar((.65,.34),(.85,.075),.205,"cf7840",.08)
        f((-.56,-.72,.186),(.075,.075,.038),milk)
    elif key=="life":
        for j in range(8):
            a=j*math.tau/8
            f((.743*math.cos(a),.743*math.sin(a),0),(.27,.18,.184),"e6b976",.56,rot=(0,0,a))
        f((0,0,0),(.805,.805,.273),milk)
        f((0,0,.214),(.419,.419,.105),"b16f4e")
        f((0,0,.269),(.33,.33,.083),"749d94")
    elif key in ("close","add"):
        for j in [0,1]:
            a=(math.pi/4 if key=="close" else 0)+j*math.pi/2
            f((0,0,0),(.98,.197,.17),peach if key=="close" else mint,.77,rot=(0,0,a))
    elif key=="game":
        f((0,0,0),(.79,.79,.44),peach,.46,n=32)
        for x,y in [(0,0),(.4,.4),(-.4,-.4),(-.4,.4),(.4,-.4)]:
            f((x,y,.427),(.128,.128,.055),milk)
    elif key=="stickers":
        f((0,0,0),(.955,.955,.404),gold)
        for s in (-1,1):
            f((.325*s,.173,.4),(.085,.143,.05),cocoa)
            bar((0,-.321),(.31*s,-.17),.061,cocoa,.389)
    elif key in ("file","photo"):
        f((0,0,0),(.858,.91,.153),milk,.32,n=32)
        if key=="photo":
            f((0,.07,.154),(.71,.652,.052),sky,.35)
            f((.27,.32,.224),(.2,.2,.051),gold)
            f((-.159,-.282,.234),(.593,.315,.061),mint)
        else:
            for y in [-.32,.018,.365]:
                bar((-.47,y),(.47,y),.081,peach)
    elif key=="save":
        bar((0,.85),(0,-.36),.15,mint)
        for s in [-1,1]:
            bar((0,-.36),(s*.4,-.06),.138,mint)
        bar((-.65,-.78),(.65,-.78),.144,mint)
    elif key=="send":
        bar((-.745,.63),(.877,.05),.189,peach)
        bar((-.745,-.56),(.877,.05),.189,peach)
        bar((-.47,.26),(.625,.05),.108,peach)
        bar((-.47,-.21),(.625,.05),.108,peach)
    render(key,0 if key in ["add","close","send","save"] else -.11)

# Portraits share the exact hair, accessories and facial geometry of the avatars.
def portrait(name):
    obj = bpy.data.objects["Head"]
    obj.parent=None
    obj.location=(0,0,-.16)
    obj.scale=(1.93,)*3
    scene.render.filepath=str(out/(name+".png"))
    bpy.ops.render.render(write_still=True)
    for item in list(scene.objects):
        if item.type=="MESH":
            bpy.data.objects.remove(item,do_unlink=True)


clay.export=portrait
clay.companion("Inviter", True)
clay.companion("Invitee", False)
