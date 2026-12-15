extends SubViewportContainer
## Presentation only: one logical cell = one world-space square; no gameplay rules here.
signal cell_pressed(index: int)
signal zoom_changed(factor: float)

const MIN_ZOOM := 0.40
const MAX_ZOOM := 1.25
const ZOOM_STEP := 0.15

const SURFACE = 0.18
const CELL = 1.0
const TABLE_WORLD = preload("res://render/table_world.tscn")
const PIECE_SCENES = {
	"pawn": preload("res://render/pieces/pawn.tscn"),
	"rook": preload("res://render/pieces/rook.tscn"),
	"bishop": preload("res://render/pieces/bishop.tscn"),
	"knight": preload("res://render/pieces/knight.tscn"),
	"queen": preload("res://render/pieces/queen.tscn"),
	"king": preload("res://render/pieces/king.tscn")
}
const FACTION = {"green":Color("#728c5c"),"red":Color("#b06151"),"yellow":Color("#cba44e")}
const TEAM = {"player":Color("#314c37"),"enemy":Color("#783e39")}
var view: SubViewport
var world: Node3D
var camera: Camera3D
var tile_materials: Array[StandardMaterial3D] = []
var tile_base_colors: Array[Color] = []
var pieces: Node3D
var authored_camera_size: float = 10.3
var zoom_factor: float = 1.0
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
	world = TABLE_WORLD.instantiate()
	view.add_child(world)
	camera = world.get_node("Camera3D")
	authored_camera_size = camera.size
	pieces = world.get_node("Pieces")
	obstacles = world.get_node("Obstacles")
	tokens = world.get_node("Tokens")
	# Preserve the artist-authored base material and isolate runtime highlights.
	for i in 64:
		var tile: MeshInstance3D = world.get_node("Board/Cells/Cell_%02d" % i)
		var m: StandardMaterial3D = tile.material_override.duplicate()
		tile.material_override = m
		tile_materials.append(m)
		tile_base_colors.append(m.albedo_color)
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
	camera.size = max(authored_camera_size,authored_camera_size*(12.8/10.3)/max(aspect,0.1))/zoom_factor

func set_zoom_factor(factor: float) -> void:
	var next := clampf(factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(next, zoom_factor):
		return
	zoom_factor = next
	fit_camera()
	zoom_changed.emit(zoom_factor)

func adjust_zoom(direction: float) -> void:
	set_zoom_factor(zoom_factor + ZOOM_STEP * direction)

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

func base_color(x: int,y: int) -> Color:
	return tile_base_colors[y*8+x]

func make_piece(u: Dictionary) -> Node3D:
	var root: Node3D = PIECE_SCENES[u.pieceType].instantiate()
	pieces.add_child(root)
	var rim: Color = TEAM.get(u.team,Color("#4f4a40"))
	var color: Color = FACTION.get(u.get("faction", "green" if u.team=="player" else "red"),rim.lightened(0.25))
	var palette = {"rim":rim,"body":color,"pale":color.lightened(0.19),"dark":color.darkened(0.18)}
	apply_piece_palette(root,palette)
	root.get_node("EvolutionRing").visible = u.get("evolutionStage") == "evolved"
	root.get_node("MissionRing").visible = u.get("missionKing",false)
	return root

func apply_piece_palette(node: Node, palette: Dictionary) -> void:
	if node is MeshInstance3D and node.has_meta("tint_role"):
		var role = str(node.get_meta("tint_role"))
		if palette.has(role) and node.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = node.material_override.duplicate()
			m.albedo_color = palette[role]
			node.material_override = m
	for child in node.get_children():
		apply_piece_palette(child,palette)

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
		pieces.remove_child(node)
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
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			accept_event()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_animating():
			accept_event()
			return
		var index = pick(event.position)
		if index>=0:
			cell_pressed.emit(index)
			accept_event()
