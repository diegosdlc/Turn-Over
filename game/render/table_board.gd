extends SubViewportContainer
## Presentation only: one logical cell = one world-space square; no gameplay rules here.
signal cell_pressed(index: int)
signal empty_table_pressed
signal zoom_changed(factor: float)
signal camera_changed

const MIN_ZOOM := 0.30
const MAX_ZOOM := 1.25
const ZOOM_STEP := 0.15
const DRAG_THRESHOLD := 8.0
const PAN_LIMIT := Vector2(13.8, 11.5)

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
var pan_offset := Vector2.ZERO
var authored_camera_position := Vector3.ZERO
var mouse_button := 0
var mouse_origin := Vector2.ZERO
var mouse_previous := Vector2.ZERO
var mouse_dragged := false
var touches: Dictionary = {}
var input_overlay: Control
var touch_origin := Vector2.ZERO
var touch_dragged := false
var touch_multi := false
var piece_nodes: Dictionary = {}
var signatures: Dictionary = {}
var tweens: Dictionary = {}
var obstacles: Node3D
var tokens: Node3D
var turn_coin: Node3D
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
	authored_camera_position = camera.position
	pieces = world.get_node("Pieces")
	obstacles = world.get_node("Obstacles")
	tokens = world.get_node("Tokens")
	turn_coin = world.get_node("TurnCoin")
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
	camera_changed.emit()

func adjust_zoom(direction: float) -> void:
	set_zoom_factor(zoom_factor + ZOOM_STEP * direction)

func set_pan_offset(offset: Vector2) -> void:
	var next := offset.clamp(-PAN_LIMIT,PAN_LIMIT)
	if next.is_equal_approx(pan_offset):
		return
	pan_offset = next
	camera.position = authored_camera_position + Vector3(next.x,0,next.y)
	camera_changed.emit()

func reset_view(factor: float = 1.0) -> void:
	set_pan_offset(Vector2.ZERO)
	set_zoom_factor(factor)

func ground_at(local: Vector2) -> Variant:
	if not initialized or size.x <= 0 or size.y <= 0:
		return null
	var uv := local / size * Vector2(view.size)
	return Plane(Vector3.UP,SURFACE).intersects_ray(camera.project_ray_origin(uv),camera.project_ray_normal(uv))

func pan_between(previous: Vector2,current: Vector2) -> void:
	var a = ground_at(previous)
	var b = ground_at(current)
	if a != null and b != null:
		set_pan_offset(pan_offset+Vector2(a.x-b.x,a.z-b.z))

func pinch_between(previous_a: Vector2,previous_b: Vector2,current_a: Vector2,current_b: Vector2) -> void:
	var old_distance := previous_a.distance_to(previous_b)
	var new_distance := current_a.distance_to(current_b)
	if old_distance < 1.0 or new_distance < 1.0:
		return
	var before = ground_at((previous_a+previous_b)*0.5)
	set_zoom_factor(zoom_factor*new_distance/old_distance)
	var after = ground_at((current_a+current_b)*0.5)
	if before != null and after != null:
		set_pan_offset(pan_offset+Vector2(before.x-after.x,before.z-after.z))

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

# Resolve team identity from encounter data, not from fixed player/enemy colors.
func coin_color(s,side: String) -> Color:
	var faction_id: String = str(s.level.get("teams",{}).get(side,""))
	if not FACTION.has(faction_id):
		for u in s.units:
			if u.team == side and FACTION.has(u.get("faction","")):
				faction_id = u.faction
				break
	return FACTION.get(faction_id,FACTION["green"] if side == "player" else FACTION["red"])

# Future AI controller calls this on search start/end, including cancellation.
func set_ai_thinking(value: bool) -> void:
	if turn_coin == null:
		return
	var can_spin: bool = last_state != null and last_state.phase == "play" and not last_state.finished and last_state.currentTurn == "enemy"
	turn_coin.set_thinking(value and can_spin)

func sync(s,selected: Variant,available: Dictionary) -> void:
	var reset: bool = s != last_state
	last_state = s
	last_selected = selected
	last_available = available.duplicate()
	if not initialized:
		return
	turn_coin.set_colors(coin_color(s,"player"),coin_color(s,"enemy"))
	var side: String = s.deploymentTurn if s.phase == "deployment" else s.currentTurn
	turn_coin.set_turn(side,not s.finished,reset)
	if s.phase != "play":
		turn_coin.set_thinking(false)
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

func tap_cell(local: Vector2) -> void:
	if not Rect2(Vector2.ZERO,size).has_point(local) or is_animating():
		return
	var index = pick(local)
	if index >= 0:
		cell_pressed.emit(index)
	else:
		empty_table_pressed.emit()

# Read raw touch before Control's mouse emulation. Track gestures even when a
# finger leaves the board; UI buttons outside the board retain mouse emulation.
func _input(event: InputEvent) -> void:
	if not initialized or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# Initial touch over an overlay belongs to the GUI, not the table.
		if event is InputEventScreenTouch and event.pressed and touches.is_empty() and is_instance_valid(input_overlay) and input_overlay.is_visible_in_tree():
			for child in input_overlay.get_children():
				if child is Control and child.is_visible_in_tree():
					var overlay_local: Vector2 = child.get_global_transform_with_canvas().affine_inverse()*event.position
					if Rect2(Vector2.ZERO,child.size).has_point(overlay_local):
						return
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
		if handle_touch(event,local):
			get_viewport().set_input_as_handled()

func handle_touch(event: InputEvent,local: Vector2) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if touches.is_empty():
				if not Rect2(Vector2.ZERO,size).has_point(local):
					return false
				touch_origin = local
				touch_dragged = false
				touch_multi = false
			touches[event.index] = local
			if touches.size() > 1:
				touch_multi = true
				touch_dragged = true
			return true
		if not touches.has(event.index):
			return false
		var should_tap: bool = touches.size()==1 and not touch_dragged and not touch_multi and not event.canceled
		touches.erase(event.index)
		if should_tap and local.distance_to(touch_origin) < DRAG_THRESHOLD:
			tap_cell(local)
		return true
	if event is InputEventScreenDrag and touches.has(event.index):
		var previous: Vector2 = touches[event.index]
		if touches.size() == 1:
			if not touch_dragged and local.distance_to(touch_origin) >= DRAG_THRESHOLD:
				touch_dragged = true
				previous = touch_origin
			if touch_dragged:
				pan_between(previous,local)
			touches[event.index] = local
		else:
			var ids := touches.keys()
			var old_a: Vector2 = touches[ids[0]]
			var old_b: Vector2 = touches[ids[1]]
			touches[event.index] = local
			if event.index == ids[0] or event.index == ids[1]:
				pinch_between(old_a,old_b,touches[ids[0]],touches[ids[1]])
		return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		touches.clear()
		mouse_button = 0

func on_gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			adjust_zoom(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			accept_event()
			return
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				if mouse_button == 0:
					mouse_button = event.button_index
					mouse_origin = event.position
					mouse_previous = event.position
					mouse_dragged = mouse_button != MOUSE_BUTTON_LEFT
			elif mouse_button == event.button_index:
				if not mouse_dragged and event.position.distance_to(mouse_origin) < DRAG_THRESHOLD:
					tap_cell(event.position)
				mouse_button = 0
			accept_event()
			return
	if event is InputEventMouseMotion and mouse_button != 0:
		if not mouse_dragged and event.position.distance_to(mouse_origin) >= DRAG_THRESHOLD:
			mouse_dragged = true
			mouse_previous = mouse_origin
		if mouse_dragged:
			pan_between(mouse_previous,event.position)
			mouse_previous = event.position
		accept_event()
