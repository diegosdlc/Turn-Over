extends SubViewportContainer
## Presentation only: one logical cell = one world-space square; no gameplay rules here.
signal cell_pressed(index: int)

const SURFACE = 0.18
const CELL = 1.0
const LIGHT_CARD = Color("#d8c6a3")
const DARK_CARD = Color("#ad9671")
const WOOD = Color("#79553c")
const FACTION = {"green":Color("#728c5c"),"red":Color("#b06151"),"yellow":Color("#cba44e")}
const TEAM = {"player":Color("#314c37"),"enemy":Color("#783e39")}
var view: SubViewport
var world: Node3D
var camera: Camera3D
var tile_materials: Array[StandardMaterial3D] = []
var piece_nodes: Dictionary = {}
var signatures: Dictionary = {}
var tweens: Dictionary = {}
var obstacles: Node3D
var tokens: Node3D
var obstacle_signature = ""
var token_signature = ""
var pick_cells: Dictionary = {}
var materials: Dictionary = {}
var initialized = false
var last_state = null
var last_selected = null
var last_available: Dictionary = {}

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(260,240)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(640,420)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	world = Node3D.new()
	view.add_child(world)
	var environment = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#483328")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f0e2c6")
	env.ambient_light_energy = 0.65
	environment.environment = env
	world.add_child(environment)
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55,-35,0)
	key.light_color = Color("#fff1d5")
	key.light_energy = 0.85
	key.shadow_enabled = false
	world.add_child(key)
	camera = Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(12,15,12)
	camera.look_at(Vector3(0,0.12,0),Vector3.UP)
	camera.current = true
	build_table()
	obstacles = Node3D.new()
	world.add_child(obstacles)
	tokens = Node3D.new()
	world.add_child(tokens)
	resized.connect(fit_camera)
	view.size_changed.connect(fit_camera)
	gui_input.connect(on_gui_input)
	initialized = true
	fit_camera()
	if last_state != null:
		sync(last_state,last_selected,last_available)

func fit_camera() -> void:
	if camera == null or view == null or view.size.y <= 0:
		return
	var aspect = float(view.size.x)/float(view.size.y)
	camera.size = max(10.3,12.8/max(aspect,0.1))

func material(color: Color) -> StandardMaterial3D:
	var key = color.to_html()
	if materials.has(key):
		return materials[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	materials[key] = m
	return m

func shape(parent: Node3D,mesh: Mesh,pos: Vector3,color: Color,rotation_degrees_value: Vector3=Vector3.ZERO) -> MeshInstance3D:
	var instance = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(color)
	instance.position = pos
	instance.rotation_degrees = rotation_degrees_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func box(parent: Node3D,dimensions: Vector3,pos: Vector3,color: Color,rotation_degrees_value: Vector3=Vector3.ZERO) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = dimensions
	return shape(parent,mesh,pos,color,rotation_degrees_value)

func cylinder(parent: Node3D,bottom: float,top: float,height: float,pos: Vector3,color: Color,sides: int=12,rotation_degrees_value: Vector3=Vector3.ZERO) -> MeshInstance3D:
	var mesh = CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return shape(parent,mesh,pos,color,rotation_degrees_value)

func ball(parent: Node3D,radius: float,pos: Vector3,color: Color,scale_value: Vector3=Vector3.ONE) -> MeshInstance3D:
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius*2
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance = shape(parent,mesh,pos,color)
	instance.scale = scale_value
	return instance

func cell_position(x: int,y: int) -> Vector3:
	return Vector3(float(x)-3.5,SURFACE,float(y)-3.5)

func build_table() -> void:
	# Planks, layered card stock and pencil-like grid gaps. No external textures.
	box(world,Vector3(14.8,0.35,12.5),Vector3(0,-0.53,0),WOOD.darkened(0.25))
	for i in 10:
		var tint = WOOD.lightened(0.045*sin(float(i)*2.1))
		box(world,Vector3(1.47,0.09,12.5),Vector3(-6.62+float(i)*1.47,-0.32,0),tint)
		for j in 3:
			var grain_x = -6.62+float(i)*1.47+0.38*sin(float(i*7+j*3))
			box(world,Vector3(0.014,0.004,2.4+0.5*j),Vector3(grain_x,-0.273,-3.0+2.7*j),tint.darkened(0.09))
	box(world,Vector3(8.65,0.20,8.65),Vector3(0,-0.11,0),Color("#583d2b"))
	box(world,Vector3(8.38,0.12,8.38),Vector3(0,0.035,0),Color("#baa27b"))
	box(world,Vector3(8.13,0.075,8.13),Vector3(0,0.11,0),Color("#756148"))
	for y in 8:
		for x in 8:
			var p = cell_position(x,y)
			var color = base_color(x,y)
			var tile = box(world,Vector3(0.975,0.033,0.975),Vector3(p.x,SURFACE-0.017,p.z),color)
			var m = StandardMaterial3D.new()
			m.albedo_color = color
			m.roughness = 1.0
			tile.material_override = m
			tile_materials.append(m)
	# Small irregular paper strips along the frame evoke a hand-made board.
	for i in 8:
		var edge = Color("#d0b58a").darkened(0.035*float(i%3))
		box(world,Vector3(0.9,0.025,0.095),Vector3(float(i)-3.5,0.15,-4.12),edge)
		box(world,Vector3(0.095,0.025,0.9),Vector3(4.12,0.15,float(i)-3.5),edge)

func base_color(x: int,y: int) -> Color:
	var base = LIGHT_CARD if (x+y)%2==0 else DARK_CARD
	return base.darkened(0.018*float((x*13+y*7)%4))

func make_piece(u: Dictionary) -> Node3D:
	var root = Node3D.new()
	world.add_child(root)
	var rim: Color = TEAM.get(u.team,Color("#4f4a40"))
	var color: Color = FACTION.get(u.get("faction", "green" if u.team=="player" else "red"),rim.lightened(0.25))
	var pale = color.lightened(0.19)
	var dark = color.darkened(0.18)
	# Opaque contact patch instead of costly real-time shadows.
	cylinder(root,0.35,0.35,0.012,Vector3(0,0.013,0),Color("#69523b"),12)
	cylinder(root,0.30,0.28,0.10,Vector3(0,0.075,0),rim)
	cylinder(root,0.27,0.21,0.10,Vector3(0,0.17,0),color)
	match u.pieceType:
		"pawn":
			cylinder(root,0.18,0.105,0.28,Vector3(0,0.35,0),color)
			ball(root,0.14,Vector3(0,0.56,0),pale)
		"rook":
			cylinder(root,0.21,0.18,0.42,Vector3(0,0.42,0),color,8)
			cylinder(root,0.235,0.235,0.12,Vector3(0,0.67,0),dark,8)
			for i in 4:
				var a = float(i)*PI/2.0
				box(root,Vector3(0.125,0.13,0.125),Vector3(cos(a)*0.16,0.78,sin(a)*0.16),pale)
		"bishop":
			cylinder(root,0.19,0.10,0.38,Vector3(0,0.40,0),color)
			cylinder(root,0.15,0.15,0.055,Vector3(0,0.61,0),dark)
			ball(root,0.15,Vector3(0,0.77,0),pale,Vector3(0.9,1.35,0.9))
			box(root,Vector3(0.028,0.16,0.025),Vector3(0.015,0.81,0.137),dark,Vector3(0,0,-28))
		"knight":
			box(root,Vector3(0.25,0.40,0.28),Vector3(0,0.40,0.025),color,Vector3(-18,0,0))
			box(root,Vector3(0.23,0.20,0.43),Vector3(0,0.65,-0.105),pale,Vector3(24,0,0))
			for x in [-0.08,0.08]:
				box(root,Vector3(0.065,0.14,0.065),Vector3(x,0.80,0.03),dark,Vector3(-12,0,0))
				ball(root,0.032,Vector3(x*1.52,0.69,-0.16),rim)
		"queen":
			cylinder(root,0.20,0.11,0.45,Vector3(0,0.44,0),color)
			cylinder(root,0.13,0.23,0.18,Vector3(0,0.76,0),pale)
			for i in 5:
				var a = TAU*float(i)/5.0
				ball(root,0.055,Vector3(0.19*cos(a),0.90,0.19*sin(a)),dark)
			ball(root,0.075,Vector3(0,0.90,0),pale)
		"king":
			cylinder(root,0.21,0.12,0.45,Vector3(0,0.44,0),color)
			cylinder(root,0.15,0.20,0.16,Vector3(0,0.75,0),pale,8)
			box(root,Vector3(0.10,0.24,0.09),Vector3(0,0.91,0),dark)
			box(root,Vector3(0.26,0.075,0.09),Vector3(0,0.94,0),dark)
	if u.get("evolutionStage") == "evolved":
		cylinder(root,0.29,0.29,0.045,Vector3(0,0.13,0),Color("#e4c078"))
	if u.get("missionKing",false):
		cylinder(root,0.32,0.32,0.04,Vector3(0,0.09,0),Color("#f0e6b2"))
	return root

func clear_nodes(parent: Node3D) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func sync(s,selected: Variant,available: Dictionary) -> void:
	last_state = s
	last_selected = selected
	last_available = available.duplicate()
	if not initialized:
		return
	for y in 8:
		for x in 8:
			var color = base_color(x,y)
			if s.rules().get("victory") == "escort-king" and y == s.rules().get("targetRow",0):
				color = color.lerp(Color("#e1c66c"),0.45)
			if available.has(Vector2i(x,y)):
				color = Color("#9cb96e")
			var u = s.active_at(x,y)
			if u != null and u.id == selected:
				color = Color("#f0d26c")
			if s.pendingClosure != null and s.pendingClosure.x == x and s.pendingClosure.y == y:
				color = Color("#e69c48")
			tile_materials[y*8+x].albedo_color = color
	var wall_key = JSON.stringify(s.boardElements)
	if wall_key != obstacle_signature:
		obstacle_signature = wall_key
		clear_nodes(obstacles)
		for e in s.boardElements:
			if not e.get("blocking",false):
				continue
			var p = cell_position(e.x,e.y)
			var color = Color("#696359") if e.get("type") == "encroachment" else Color("#8d826c")
			box(obstacles,Vector3(0.72,0.31,0.66),p+Vector3(0,0.16,0),color,Vector3(0,9,0))
			box(obstacles,Vector3(0.53,0.12,0.49),p+Vector3(-0.04,0.35,0.03),color.lightened(0.10),Vector3(0,-12,0))
	var frozen = []
	for u in s.units:
		if u.get("captured",false) and not u.get("destroyed",false) and u.x != null and u.y != null:
			frozen.append([u.id,u.x,u.y,u.team])
	var frozen_key = JSON.stringify(frozen)
	if frozen_key != token_signature:
		token_signature = frozen_key
		clear_nodes(tokens)
		var stack = {}
		for entry in frozen:
			var coord = Vector2i(entry[1],entry[2])
			var n = int(stack.get(coord,0))
			stack[coord] = n+1
			var p = cell_position(coord.x,coord.y)+Vector3(-0.30,0.055+0.065*n,0.30)
			cylinder(tokens,0.14,0.14,0.06,p,TEAM[entry[3]].lightened(0.38),8)
	var present = {}
	pick_cells.clear()
	for u in s.units:
		if not s.active(u) or u.x == null or u.y == null:
			continue
		present[u.id] = true
		var dest = cell_position(u.x,u.y)
		var signature = str([u.pieceType,u.team,u.get("faction"),u.get("evolutionStage"),u.get("missionKing",false)])
		var node: Node3D = piece_nodes.get(u.id)
		if node == null or signatures.get(u.id) != signature:
			var start = dest
			if node != null:
				start = node.position
				remove_piece(u.id)
			node = make_piece(u)
			node.position = start
			piece_nodes[u.id] = node
			signatures[u.id] = signature
		node.rotation.y = PI if u.get("facing","north") == "south" else 0.0
		if node.position.distance_to(dest)>0.001:
			if tweens.has(u.id) and tweens[u.id].is_valid():
				tweens[u.id].kill()
			var tween = create_tween()
			tween.tween_property(node,"position",dest,0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tweens[u.id] = tween
		pick_cells[Vector2i(u.x,u.y)] = dest
	for id in piece_nodes.keys():
		if not present.has(id):
			remove_piece(id)

func remove_piece(id: Variant) -> void:
	if tweens.has(id):
		if tweens[id].is_valid():
			tweens[id].kill()
		tweens.erase(id)
	var node: Node3D = piece_nodes.get(id)
	if node != null:
		world.remove_child(node)
		node.queue_free()
	piece_nodes.erase(id)
	signatures.erase(id)

func is_animating() -> bool:
	for tween in tweens.values():
		if tween.is_valid() and tween.is_running():
			return true
	return false

func pick(local: Vector2) -> int:
	if not initialized or size.x<=0 or size.y<=0:
		return -1
	var uv = local/size*Vector2(view.size)
	var origin = camera.project_ray_origin(uv)
	var direction = camera.project_ray_normal(uv)
	# Prefer visible figure volume; otherwise project onto the board surface.
	var nearest = INF
	var hit_index = -1
	for coord in pick_cells:
		var p: Vector3 = pick_cells[coord]
		var bounds = AABB(p+Vector3(-0.27,0,-0.27),Vector3(0.54,1.02,0.54))
		var hit = bounds.intersects_ray(origin,direction)
		if hit != null:
			var distance = origin.distance_squared_to(hit)
			if distance < nearest:
				nearest = distance
				hit_index = coord.y*8+coord.x
	if hit_index>=0:
		return hit_index
	var ground = Plane(Vector3.UP,SURFACE).intersects_ray(origin,direction)
	if ground == null:
		return -1
	var x = floori(ground.x+4.0)
	var y = floori(ground.z+4.0)
	return y*8+x if x>=0 and x<8 and y>=0 and y<8 else -1

func project_cell(index: int,height: float=0.0) -> Vector2:
	var p = cell_position(index%8,floori(float(index)/8.0))+Vector3.UP*height
	return camera.unproject_position(p)/Vector2(view.size)*size

func on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_animating():
			accept_event()
			return
		var index = pick(event.position)
		if index>=0:
			cell_pressed.emit(index)
			accept_event()
