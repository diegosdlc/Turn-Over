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

def colored_mesh(name, verts, faces, materials, slots=None):
    import bmesh
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    for material in materials:
        mesh.materials.append(material)
    if slots:
        for poly, slot in zip(mesh.polygons, slots):
            poly.material_index = slot
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj

def pawn_hood(green, gold, lining):
    # A true hollow hood: shaped cross-sections around an open face, not a solid cone.
    # Ring points ordered from forehead around both cheeks to the chin.
    outline = [(0,.794),(.091,.758),(.128,.684),(.134,.611),(.097,.559),(0,.539),
               (-.097,.559),(-.134,.611),(-.128,.684),(-.091,.758)]
    cz = .665
    # y, horizontal scale, vertical scale, vertical offset; outer to inner.
    sections = [(-.153,.35,.47,.026),(-.111,.90,.93,.018),(-.027,1.14,1.07,.008),
                (.085,1.06,1.00,0),(.103,.86,.83,0),(.055,.81,.80,0),(-.068,.66,.70,.005)]
    verts = [(x*sx,y,cz+(z-cz)*sz+dz) for y,sx,sz,dz in sections for x,z in outline]
    n=len(outline)
    faces=[tuple(range(n))]
    slots=[0]
    for j in range(len(sections)-1):
        for i in range(n):
            k=j*n+i
            q=j*n+(i+1)%n
            faces.append((k,q,q+n,k+n))
            slots.append(0 if j<3 else 1 if j==3 else 2)
    faces.append(tuple(range((len(sections)-1)*n,len(sections)*n)))
    slots.append(2)
    return colored_mesh("Hood with gold rim and lining",verts,faces,[green,gold,lining],slots)

def pawn_mantle(green, gold, lining):
    # Open cape, narrow at shoulders and spreading along the back.
    # Ring rows are deliberately triangulated only by glTF for a faceted cloth look.
    angles = [math.radians(a) for a in range(45,316,15)]
    rows = [(.548,.089,.080),(.505,.158,.121),(.407,.201,.157),(.390,.207,.162)]
    verts = [(rx*math.sin(a),ry*math.cos(a)-.013,z-.024*(1-math.cos(a)))
             for z,rx,ry in rows for a in angles]
    n=len(angles)
    size=len(verts)
    verts += [(x*.96,y*.96,z+.003) for x,y,z in verts]
    faces=[]; slots=[]
    for j in range(len(rows)-1):
        for i in range(n-1):
            k=j*n+i
            faces.append((k,k+1,k+n+1,k+n))
            slots.append(1 if j==2 else 0)
            faces.append((k+size,k+n+size,k+n+1+size,k+1+size))
            slots.append(2)
    for j in (0,len(rows)-1):
        for i in range(n-1):
            k=j*n+i
            faces.append((k,k+size,k+1+size,k+1)); slots.append(1 if j else 0)
    for i in (0,n-1):
        for j in range(len(rows)-1):
            k=j*n+i
            faces.append((k,k+n,k+n+size,k+size)); slots.append(0)
    return colored_mesh("Open shoulder cape",verts,faces,[green,gold,lining],slots)

def pawn_leaf_emblem(material):
    # Flat decorative motifs on the front tabard, not heavy sculpted ornament.
    for name,x,z,dx,dz in [("Leaf top",0,.329,.024,.044),("Leaf left",-.022,.296,.024,.032),("Leaf right",.022,.296,.024,.032)]:
        verts=[(x,.139,z+dz),(x-dx,.139,z),(x,.139,z-dz*.55),(x+dx,.139,z)]
        colored_mesh(name,verts,[(3,2,1,0)],[material])
    box("Leaf stem",(0,.14,.275),(.008,.002,.049),material,bevel=0)

def generate_green_pawn():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    moss=mat("Olive green cloak",(.20,.34,.075))
    sage=mat("Sage shoulder cloth",(.32,.44,.10))
    gold=mat("Golden textile trim",(.86,.49,.055))
    cream=mat("Undyed woven tunic",(.81,.65,.36))
    leather=mat("Dark brown leather",(.25,.105,.034))
    wood=mat("Staff and rolled mat",(.46,.22,.07))
    skin=mat("Warm dark brown skin",(.36,.15,.058))
    shadow=mat("Hood lining and eyes",(.065,.037,.017))
    # No faction plinth or decorative base. Feet start at z=.125, on Godot's team marker.
    for x in (-.069,.069):
        box("Boot",(x,.027,.165),(.107,.145,.080),leather,bevel=.020)
        box("Leg",(x,-.005,.227),(.084,.083,.11),leather,bevel=.012)
    carved_profile("Cream under tunic",[(.244,.113,.087,0),(.30,.119,.086,0),(.48,.080,.069,0)],10,cream)
    # Continuous skirt body with separate golden hem. Open shoulder mantle over it.
    carved_profile("Green robe",[(.235,.163,.116,-.008),(.255,.160,.114,-.008),(.39,.102,.079,0),(.51,.083,.074,0)],12,moss)
    carved_profile("Robe hem",[(.235,.165,.118,-.008),(.252,.163,.116,-.008)],12,gold)
    box("Cream tabard",(0,.110,.326),(.101,.044,.197),cream,bevel=.006)
    pawn_leaf_emblem(moss)
    carved_profile("Leather belt",[(.397,.112,.100,0),(.428,.109,.098,0)],12,leather)
    box("Belt buckle",(0,.105,.412),(.063,.028,.052),gold,bevel=.007)
    box("Buckle inset",(0,.122,.412),(.037,.009,.028),leather,bevel=.003)
    # Arms, posed to hold the staff in one hand.
    box("Left sleeve",(-.145,.009,.404),(.089,.087,.152),cream,(0,-13,0),.014)
    box("Left hand",(-.163,.015,.326),(.066,.065,.066),skin,bevel=.013)
    box("Right sleeve",(.143,.018,.432),(.084,.088,.120),cream,(0,22,0),.014)
    box("Right forearm",(.167,.077,.414),(.070,.105,.069),cream,(-22,0,0),.012)
    box("Staff hand",(.207,.099,.429),(.073,.073,.070),skin,bevel=.013)
    pawn_mantle(moss,gold,shadow)
    carved_profile("Folded cowl",[(.507,.131,.103,-.002),(.528,.139,.110,-.003),(.552,.095,.082,0)],10,sage)
    # Faceted face nested inside the hood, with understated facial details.
    carved_profile("Head",[(.553,.056,.055,.033),(.580,.081,.073,.043),(.635,.092,.075,.037),
                          (.688,.077,.065,.025),(.719,.045,.045,.018)],10,skin)
    pawn_hood(moss,gold,shadow)
    for x in (-.035,.035):
        box("Eye",(x,.109,.641),(.013,.010,.020),shadow,bevel=.003)
        box("Brow",(x,.110,.664),(.033,.008,.009),shadow,bevel=.002)
    box("Nose",(0,.119,.621),(.024,.024,.026),skin,bevel=.005)
    box("Mouth",(0,.112,.592),(.030,.005,.006),shadow,bevel=.001)
    # Rear backpack and a horizontal rolled sleeping mat.
    box("Backpack",(0,-.146,.421),(.193,.125,.211),leather,bevel=.025)
    box("Pack flap",(0,-.208,.466),(.189,.035,.092),wood,bevel=.010)
    box("Pack clasp",(0,-.230,.439),(.035,.015,.048),gold,bevel=.005)
    cone("Rolled sleeping mat",(0,-.161,.545),.063,.063,.220,wood,(0,90,0),sides=12)
    for x in (-.075,.075):
        cone("Roll strap",(x,-.161,.545),.065,.065,.025,leather,(0,90,0),sides=12)
    for x in (-.112,.112):
        cone("Roll end",(x,-.161,.545),.040,.040,.006,leather,(0,90,0),sides=12)
    # Spear-like solar leaf staff; no separate stand.
    cone("Staff shaft",(.214,.100,.421),.015,.014,.590,wood,sides=8)
    cone("Staff ferrule",(.214,.100,.704),.024,.024,.036,leather,sides=8)
    carved_profile("Solar leaf tip",[(.72,.014,.014,.100),(.765,.037,.023,.100),(.831,.002,.002,.100)],4,gold).location.x=.214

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
