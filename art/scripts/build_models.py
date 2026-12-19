"""Generate editable low-poly faction pieces, or export manual overrides.
Blender Z up, +Y forward (Godot -Z); origin at board surface.
"""
from pathlib import Path
import math
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "art/generated"
OVERRIDES = ROOT / "art/blender/overrides"
MODELS = ROOT / "game/assets/models/generated"
for p in (SOURCES, MODELS):
    p.mkdir(parents=True, exist_ok=True)

def mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Roughness"].default_value = .88
    return m

def finish(name, material):
    o = bpy.context.object
    o.name = name
    o.data.materials.append(material)
    return o

def box(name, pos, size, material, rotation=(0,0,0), bevel=.015):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = finish(name, material)
    o.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler = tuple(math.radians(v) for v in rotation)
    if bevel:
        mod = o.modifiers.new("Carved edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def cone(name, pos, r1, r2, depth, material, rotation=(0,0,0), sides=8):
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r1, radius2=r2,
        depth=depth, location=pos, rotation=tuple(math.radians(v) for v in rotation))
    return finish(name, material)

def generate(faction):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    colors = {
        "green": ((.20,.34,.15),(.47,.62,.31),(.28,.17,.08)),
        "red": ((.47,.10,.08),(.76,.27,.15),(.19,.13,.11)),
        "yellow": ((.61,.39,.09),(.90,.68,.22),(.26,.20,.12)),
    }
    body, accent, dark = [mat(n,c) for n,c in zip(("Body","Accent","Dark"),colors[faction])]
    cone("Faction plinth", (0,0,.17), .26,.22,.10,body,sides=12)
    box("Neck", (0,-.015,.40),(.22,.25,.40),body,(-18,0,0),.035)
    box("Head", (0,.10,.65),(.25,.36,.19),accent,(15,0,0),.035)
    box("Muzzle", (0,.22,.59),(.19,.12,.12),dark,(15,0,0),.02)
    for x in (-.08,.08):
        cone("Ear", (x,.015,.80),.042,.012,.14,body,(-12,0,0),sides=5)
        box("Eye",(x*1.52,.12,.68),(.015,.033,.026),dark,bevel=.004)
    if faction == "green":
        for i in range(3):
            cone("Leaf crest", (0,-.14+i*.018,.48+i*.09),.072,0,.16,accent,(-35,0,0),sides=4)
    elif faction == "red":
        box("Helmet",(0,.06,.73),(.30,.23,.095),dark,bevel=.025)
        cone("Crest",(0,.075,.86),.045,0,.12,accent,sides=4)
        for x in (-.145,.145):
            box("Cheek plate",(x,.025,.59),(.045,.18,.20),dark,bevel=.012)
    else:
        box("Crown band",(0,.055,.76),(.28,.20,.055),dark,bevel=.01)
        for x in (-.09,0,.09):
            cone("Crown point",(x,.055,.84),.038,0,.11,accent,sides=4)
        cone("Collar",(0,0,.32),.18,.15,.07,accent,sides=12)

def carved_profile(name, rings, sides, material):
    """Faceted closed solid, each ring is (z, x radius, y radius, y center)."""
    verts = [(rx*math.cos(2*math.pi*i/sides), cy+ry*math.sin(2*math.pi*i/sides), z)
             for z,rx,ry,cy in rings for i in range(sides)]
    faces = [tuple(reversed(range(sides)))]
    for j in range(len(rings)-1):
        for i in range(sides):
            k = j*sides+i
            n = j*sides+(i+1)%sides
            faces.append((k,n,n+sides,k+sides))
    faces.append(tuple(range((len(rings)-1)*sides,len(rings)*sides)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    return obj

def leaf_shield(material, ridge_material):
    # Thick leaf silhouette, narrow pointed foot and convex central rib.
    outline = [(-.115,.42),(-.13,.53),(-.085,.60),(0,.62),(.085,.60),(.13,.53),(.115,.42),(0,.30)]
    vertices = [(x,.145,z) for x,z in outline] + [(x,.185,z) for x,z in outline] + [(0,.224,.49)]
    n = len(outline)
    faces = [tuple(range(n))]
    for i in range(n):
        j = (i+1)%n
        faces.append((i,i+n,j+n,j))
        faces.append((i+n,2*n,j+n))
    mesh = bpy.data.meshes.new("Leaf shield")
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    obj = bpy.data.objects.new("Leaf shield",mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    box("Raised leaf vein",(0,.227,.485),(.018,.014,.19),ridge_material,bevel=.004)
    for sign in (-1,1):
        box("Leaf branch",(sign*.044,.207,.505),(.013,.012,.09),ridge_material,(0,sign*48,0),.003)

def generate_green_pawn():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    moss = mat("Moss green cloak",(.18,.34,.15))
    sage = mat("Sage carved hood",(.32,.49,.21))
    wood = mat("Warm exposed wood",(.49,.29,.12))
    pale = mat("Honey wood face",(.70,.47,.23))
    shade = mat("Dark carved recess",(.095,.12,.065))
    leaf = mat("Leaf shield",(.29,.46,.17))
    rib = mat("Pale leaf vein",(.66,.62,.30))
    cone("Faction plinth",(0,0,.17),.26,.21,.10,moss,sides=12)
    carved_profile("Cloak",[(.21,.17,.13,0),(.30,.16,.12,0),(.43,.115,.10,0),(.50,.09,.08,0)],10,moss)
    carved_profile("Hood",[(.46,.092,.084,-.01),(.52,.143,.117,-.01),(.62,.136,.112,-.015),(.70,.078,.073,-.03),(.735,.024,.026,-.055)],12,sage)
    # Front face is inset visually by the darker surrounding hood opening.
    box("Hood shadow",(0,.097,.585),(.17,.057,.15),shade,bevel=.028)
    box("Face",(0,.125,.578),(.122,.055,.107),pale,bevel=.02)
    for x in (-.033,.033):
        box("Eye",(x,.154,.594),(.018,.008,.014),shade,bevel=.003)
    box("Nose",(0,.161,.574),(.022,.02,.025),wood,bevel=.004)
    # The rear is distinct at board distance: folded cloak and hood tail.
    carved_profile("Back cloak fold",[(.235,.09,.025,-.116),(.36,.075,.025,-.12),(.48,.04,.018,-.095)],6,sage)
    box("Hood tail",(0,-.106,.565),(.078,.06,.17),moss,(-18,0,0),.012)
    leaf_shield(leaf,rib)
    # Short wooden staff on the figure's right; contained within its own cell.
    cone("Staff shaft",(.195,.015,.43),.022,.022,.43,wood,(0,-7,0),sides=8)
    cone("Staff leaf tip",(.17,.015,.675),.048,0,.13,sage,(0,-7,0),sides=4)
    box("Staff hand",(.17,.028,.43),(.075,.07,.07),pale,bevel=.013)

def validate():
    deps = bpy.context.evaluated_depsgraph_get()
    meshes = [o.evaluated_get(deps) for o in bpy.context.scene.objects if o.type == "MESH"]
    assert meshes, "No mesh objects"
    points = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    assert all(abs(p.x) <= .34 and abs(p.y) <= .34 and .10 <= p.z <= 1.08 for p in points), "Model outside piece envelope (common base reserved)"
    triangles = 0
    for o in meshes:
        mesh = o.to_mesh()
        mesh.calc_loop_triangles()
        triangles += len(mesh.loop_triangles)
        o.to_mesh_clear()
    assert triangles <= 5000, f"Triangle budget exceeded: {triangles}"
    print(f"Mesh triangles: {triangles}")

for asset in ("green_knight","red_knight","yellow_knight","green_pawn"):
    source = OVERRIDES / f"{asset}.blend"
    if source.is_file():
        bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False)
    elif asset == "green_pawn":
        generate_green_pawn()
    else:
        generate(asset.split("_")[0])
    bpy.context.view_layer.update()
    validate()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES / f"{asset}.blend"))
    bpy.ops.export_scene.gltf(filepath=str(MODELS / f"{asset}.glb"), export_format="GLB",
                              export_yup=True, export_animations=False, export_cameras=False, export_lights=False)
    assert (MODELS / f"{asset}.glb").stat().st_size <= 1024*1024
