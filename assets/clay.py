"""Run with tools/client assets. Author in metres, Y up, +Z facing the camera.

Each named GLB is a replaceable prop. One painted mesh per moving part keeps
the draw count independent of the number of details sculpted into the clay.
"""
import hashlib
import json
import math
from pathlib import Path
import zipfile

import bpy
from mathutils import Euler, Vector

OUT = Path(__file__).resolve().parents[1] / "build" / "clay"
OUT.mkdir(parents=True, exist_ok=True)
manifest = {}
cream, cocoa, toast, leaf, jade = "fff1cf", "41242b", "b36b49", "729341", "397868"
rose, gold, blue, ink = "e46959", "ffb532", "468c9d", "301d2b"


def linear(code):
    return tuple(((int(code[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (1,)


def xyz(p):
    return p[0], -p[2], p[1]


def signed(x, power):
    return math.copysign(abs(x) ** power, x)


class Clay:
    """Round superellipsoids with hand-shaped taper and shared smooth normals."""

    def __init__(self):
        self.points, self.faces, self.colors = [], [], []

    def form(self, center, radius, tint, power=1., rot=(0, 0, 0), n=16, taper=0.):
        base = len(self.points)
        matrix = Euler(rot).to_matrix()
        rings = n // 2
        for row in range(rings + 1):
            lat = math.pi * (row / rings - .5)
            y = signed(math.sin(lat), power)
            span = signed(math.cos(lat), power) * (1 + y * taper)
            pole = row in (0, rings)
            for col in range(1 if pole else n):
                angle = math.tau * col / n
                local = Vector((0 if pole else span * radius[0] * signed(math.cos(angle), power),
                                y * radius[1],
                                0 if pole else span * radius[2] * signed(math.sin(angle), power)))
                self.points.append(xyz(Vector(center) + matrix @ local))
                self.colors.append(linear(tint))
        for i in range(n):
            j = (i + 1) % n
            a = base + 1
            self.faces.append((base, a+i, a+j))
            for _ in range(rings - 2):
                self.faces.append((a+i, a+n+i, a+n+j, a+j))
                a += n
            self.faces.append((a+i, a+n, a+j))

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
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
                              export_animations=False, export_vertex_color="ACTIVE")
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
    f((0,.59,0),(.264,.306,.205),cloth,.76,taper=-.15,n=24)
    f((0,.38,0),(.235,.10,.177),boots,.72)
    f((0,.81,0),(.255,.078,.216),cream,.78)
    f((0,.69,.204),(.05,.052,.022),gold)
    f((0,.52,.193),(.14,.069,.026),boots,.65)
    root = body.emit(name)
    head = Clay()
    f = head.form
    f((0,.068,.065),(.401,.377,.355),skin,.87,n=32)
    f((0,.148,-.103),(.488,.477,.433),hair,.79,n=32)
    f((0,.356,.085),(.47,.28,.36),hair,.84,n=32)
    for s in (-1,1):
        f((s*.396,.065,.06),(.074,.095,.064),skin)
        f((s*.144,.068,.409),(.026,.061,.019),ink,n=16)
        f((s*.23,.006,.37),(.055,.026,.017),"ed8e7b",rot=(0,s*.5,0))
        f((s*.384,.144,.22),(.082,.211,.109),hair,.85,rot=(0,0,-s*.17))
        if bob:
            f((s*.364,.003,-.147),(.16,.32,.328),hair,.86,rot=(0,0,s*.2),n=24)
        else:
            f((s*.23,.333,.309),(.175,.139,.136),hair,.85,rot=(0,0,s*.32))
    f((-.119,.346,.326),(.282,.134,.129),hair,.86,rot=(0,0,.23),n=24)
    f((.18,.332,.319),(.184,.112,.13),hair,.9,rot=(0,0,-.38))
    if bob:
        for i in range(5):
            a = math.tau*i/5
            f((.325+.059*math.cos(a),.426+.055*math.sin(a),.329),(.049,.051,.046),"ff9180",n=12)
        f((.325,.426,.37),(.042,.042,.038),gold)
        f((.401,.472,.267),(.047,.109,.041),leaf,rot=(0,0,-.71))
    else:
        f((0,.621,0),(.036,.096,.036),jade)
        for s in (-1,1):
            f((s*.085,.711,.01),(.113,.046,.069),leaf if s==1 else jade,rot=(0,0,s*.45))
    head.emit("Head",(0,1,0),root)
    for s, side in [(-1,"L"),(1,"R")]:
        arm = Clay()
        arm.form((s*.026,-.076,0),(.101,.139,.116),cloth,.82,rot=(0,0,.26*s))
        arm.form((s*.058,-.228,.01),(.066,.143,.066),skin)
        arm.form((s*.058,-.33,.028),(.084,.09,.087),skin)
        arm.emit("Arm"+side,(s*.265,.757,0),root)
        leg = Clay()
        leg.form((0,-.119,0),(.074,.158,.073),skin)
        leg.form((0,-.228,0),(.088,.079,.082),cream,.72)
        leg.form((0,-.307,.034),(.114,.091,.158),boots,.76)
        leg.emit("Leg"+side,(s*.134,.397,0),root)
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
        belt = max(0., 1 - y * y)
        wave = math.sin(lobes * a + y * 1.8) + .52 * math.cos(3 * a - y)
        radius = width * (1 - taper * y) * (1 + .083 * belt * wave)
        lift = .13 * belt * math.sin(3 * a + .6)
        tree.points[i] = xyz((x * radius + lean * (y + .6),
                              3 + height * y + lift, z * radius * .91))
        # A pale upper wash and cooler underside keep the clay readable in shade.
        gain = .99 + y * .16 + .03 * wave * belt
        tree.colors[i] = tuple(min(1., c * gain) for c in tree.colors[i][:3]) + (1,)


def grove():
    profiles = [
        ("oak", "80a575", (1.73, 1.42, .08), 5, .23),
        ("maple", "ebbb58", (1.53, 1.59, .21), 4, -.24),
        ("pine", "599486", (1.31, 1.94, .42), 6, .12),
    ]
    for name, crown, profile, lobes, lean in profiles:
        tree = Clay()
        f = tree.form
        f((0, 1.09, 0), (.365, 1.46, .36), "99634c", .69,
          rot=(0, 0, -.07), taper=-.25, n=24)
        for s in (-1, 1):
            f((s*.356, 1.64, 0), (.145,.77,.151), "99634c", .85, rot=(0,0,-.64*s))
        canopy(tree, crown, profile, lobes, lean)
        for i in range(5):
            a = i * math.tau / 5
            f((.36*math.cos(a), .15, .36*math.sin(a)), (.115,.31,.084),
              "8bb365" if i % 2 else "68975e", rot=(.78*math.sin(a),0,-.78*math.cos(a)))
        tree.emit(name)
        export(name)
    stone = Clay()
    stone.form((0,.105,0),(.61,.454,.55),"89919e",.72,rot=(.12,.19,-.14),n=20)
    stone.emit("stone")
    export("stone")
    for name, petals in [("daisy","fff9e7"),("marigold","ffaf22"),("poppy","f56950"),("aster","9986de")]:
        flower = Clay()
        f = flower.form
        f((0,.126,0),(.019,.245,.019),"476732",.7,n=8)
        for s in [-1,1]:
            f((.083*s,.098,0),(.119,.044,.061),leaf,rot=(0,0,.45*s),n=10)
        for i in range(5):
            a = math.tau*i/5
            f((.113*math.cos(a),.386+.08*math.sin(a),-.08*math.sin(a)),(.104,.082,.092),petals,n=10)
        f((0,.438,.056),(.099,.086,.09),"ffbe21" if name!="marigold" else cream,n=12)
        flower.emit(name)
        export(name)


def furniture():
    sofa = Clay()
    f = sofa.form
    f((0,.344,0),(.843,.167,.444),"bc5648",.37,n=24)
    f((0,.765,-.345),(.854,.394,.164),rose,.46,n=24)
    for s in [-1,1]:
        f((s*.77,.584,0),(.122,.262,.49),rose,.48)
        f((s*.326,.519,.089),(.338,.128,.346),"f08766",.42)
        f((s*.486,.791,.001),(.195,.198,.086),cream if s==1 else gold,.53,rot=(-.24,0,-s*.19))
        for z in [-.31,.31]:
            f((s*.682,.128,z),(.07,.141,.07),toast,.65)
    sofa.emit("sofa")
    export("sofa")
    bed = Clay()
    f = bed.form
    f((0,.251,0),(.731,.21,.89),toast,.32,n=24)
    f((0,.581,-.81),(.736,.488,.095),toast,.38)
    f((0,.51,0),(.713,.174,.85),cream,.4)
    f((0,.634,.246),(.735,.174,.614),gold,.4,n=24)
    f((0,.725,-.266),(.732,.117,.114),"ffe497",.53)
    f((0,.762,-.564),(.495,.137,.197),"fff7de",.55)
    bed.emit("bed")
    export("bed")
    table = Clay()
    f = table.form
    f((0,.714,0),(.724,.085,.551),"d78f50",.4,n=24)
    for s in [-1,1]:
        for t in [-1,1]:
            f((.504*s,.352,.346*t),(.078,.357,.078),toast,.54,rot=(0,0,s*.11))
    f((.24,.843,.05),(.235,.048,.161),jade,.32,rot=(0,.18,0))
    f((-.26,.91,.07),(.109,.115,.103),cream,.54)
    f((-.26,1.022,.07),(.084,.009,.081),cocoa)
    table.emit("table")
    export("table")
    pot = Clay()
    f = pot.form
    f((0,.28,0),(.348,.287,.348),"d27850",.75,taper=.18)
    f((0,.49,0),(.373,.078,.373),"ffaf6a",.64)
    for i in range(7):
        a = i*math.tau/7
        f((.207*math.cos(a),.86+.15*math.sin(4*a),.207*math.sin(a)),(.15,.411,.145),
          [jade,leaf,"9dbd53"][i%3],rot=(.53*math.sin(a),0,-.53*math.cos(a)))
    pot.emit("pot")
    export("pot")
    art = Clay()
    f = art.form
    f((0,0,0),(.59,.453,.058),toast,.32)
    f((0,0,.024),(.516,.385,.052),cream,.32)
    f((.17,.102,.081),(.173,.173,.022),rose)
    f((-.11,-.189,.081),(.361,.117,.027),jade)
    art.emit("art")
    export("art")


bpy.ops.wm.read_factory_settings(use_empty=True)
material = bpy.data.materials.new("Matte clay")
material.use_nodes = True
shader = material.node_tree.nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value = .94
shader.inputs["Specular IOR Level"].default_value = .04
if __name__ == "__main__":
    companion("Inviter", True)
    companion("Invitee", False)
    grove()
    furniture()
    (OUT / "manifest.json").write_text(json.dumps(manifest, sort_keys=True))
    with zipfile.ZipFile(OUT.parent / "clay.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        for filename in ["manifest.json"] + [k + ".glb" for k in sorted(manifest)]:
            archive.write(OUT / filename, filename)
