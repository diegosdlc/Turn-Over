extends SubViewportContainer
## Presentation only: one logical cell = one world-space square; no gameplay rules here.
signal cell_pressed(index: int)
signal power_pressed
signal power_drop(index: int)
signal power_drag_started
signal reserve_pressed(id: String)
signal deployment_drop(id: String,index: int,reserve_team: String)
signal reserve_zone_pressed(team: String)
signal coin_pressed
signal empty_table_pressed
signal zoom_changed(factor: float)
signal camera_changed
signal book_focus_changed(active: bool)
signal budget_focus_changed(active: bool)
signal start_menu_pressed(action: String)
signal return_menu_pressed

const Powers = preload("res://core/faction_powers.gd")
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
const MIRROR_LIGHT := 0.43
const FACTION = {"green":Color("#728c5c"),"red":Color("#b06151"),"yellow":Color("#cba44e")}
const TEAM = {"player":Color("#314c37"),"enemy":Color("#783e39")}
var view: SubViewport
var world: Node3D
var camera: Camera3D
var book: Node3D
var speaker: Node3D
var audio: Node
var sfx: Node
var deck: Node3D
var piece_reference: Node3D
var budget_cards: Array[Node3D] = []
var focused_budget: Node3D
var book_home: Transform3D
var start_intro_active := false
var start_intro_tween: Tween
var start_menu := false
var picker: Node3D
var book_focused := false
var authored_camera_rotation := Vector3.ZERO
var book_transition := false
var book_camera_tween: Tween
var saved_camera_position := Vector3.ZERO
var saved_camera_rotation := Vector3.ZERO
var saved_camera_size := 0.0
# Book views use real perspective; transitions retain a matched orthographic
# framing so gameplay zoom/pan can be restored without changing its projection.
const BOOK_ROTATION := Vector3(-65,0,0)
const BOOK_DISTANCE := 10.5
const BOARD_LENS_DISTANCE := 85.0
const BOOK_MIN_ZOOM := 1.0
const BOOK_MAX_ZOOM := 4.0
# Multiplicative wheel steps remain fine-grained at 100% and responsive at 400%.
const BOOK_ZOOM_STEP := 1.15
const BOOK_PAN_LIMIT := Vector2(4.0,3.8)
var book_zoom_factor := BOOK_MIN_ZOOM
var book_pan_offset := Vector2.ZERO
const RETURN_RADIUS := 0.53
var return_available := false
var return_anchor: Node3D
var return_label: Label3D
var return_home := Vector3.ZERO
var return_rim: MeshInstance3D
var return_face: MeshInstance3D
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
var reserve_motion: Tween
var departing: Array[Node3D] = []
var counter_home: Vector3
var obstacles: Node3D
var tokens: Node3D
var turn_coin: Node3D
var survival_counter: Node3D
var obstacle_signature = ""
var token_signature = ""
var pick_cells: Dictionary = {}
var materials: Dictionary = {}
var initialized = false
var last_state = null
var last_selected = null
var last_available: Dictionary = {}
var deployment_info: Dictionary = {}
var reserve_positions: Dictionary = {}
var power_root: Node3D
var power_slots: Array[Node3D] = []
var power_labels: Array[Label3D] = []
var power_visual_key := ""
var power_selecting := false
var power_drag_node: Node3D
var power_drag_highlight := false
var hourglass: Node3D
var hourglass_motion: Tween
var drag_piece_id: String = ""
var drag_piece_origin := Vector3.ZERO
const RESERVE_SURFACE := -0.275
const RESERVE_START := 5.2
const RESERVE_COLUMNS := 8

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
	extend_far_edge(world.get_node("Table"))
	camera = world.get_node("Camera3D")
	book = world.get_node("TableProps/Left/Notebook")
	book_home = book.global_transform
	speaker = world.get_node("TableProps/Left/Speaker")
	audio = preload("res://systems/music_manager.gd").new()
	sfx = preload("res://systems/sfx_manager.gd").new()
	add_child(audio)
	add_child(sfx)
	speaker.setup(audio)
	audio.music_changed.connect(func(): camera_changed.emit())
	book.sound_requested.connect(sfx.play_event)
	deck = world.get_node("TableProps/Left/MessageDeck")
	deck.setup(self,book)
	deck.open_changed.connect(func(active): sfx.play_event("card_open" if active else "card_close"))
	piece_reference = preload("res://render/piece_reference.gd").new()
	piece_reference.name = "PieceReference"
	world.get_node("TableProps/Right").add_child(piece_reference)
	piece_reference.position = Vector3(-4.3,0,5.15)
	piece_reference.setup(self,book)
	piece_reference.open_changed.connect(func(active): budget_focus_changed.emit(active))
	for name in ["EnemyBudget","PlayerBudget"]:
		var card: Node3D = world.get_node("TableProps/Right/"+name)
		card.setup(book)
		budget_cards.append(card)
	return_anchor = world.get_node("TableProps/Left/MenuReturnAnchor")
	return_home = return_anchor.position
	return_rim = book.menu_disc(return_anchor,Vector3.ZERO,RETURN_RADIUS,0.13,Color("#81786b"))
	return_face = book.menu_disc(return_anchor,Vector3.UP*0.075,0.44,0.035,Color("#a59b88"))
	return_label = book.menu_label(return_anchor,Vector3.UP*0.103,"",Color("#49392c"),0.008,28)
	book.language_changed.connect(update_return_label)
	book.content_changed.connect(func(): camera_changed.emit())
	update_return_label()
	return_anchor.hide()
	authored_camera_size = camera.size
	authored_camera_position = camera.position
	authored_camera_rotation = camera.rotation_degrees
	pieces = world.get_node("Pieces")
	obstacles = world.get_node("Obstacles")
	tokens = world.get_node("Tokens")
	turn_coin = world.get_node("TurnCoin")
	power_root = Node3D.new()
	power_root.name = "FactionPower"
	world.add_child(power_root)
	power_root.position = Vector3(4.95,-0.275,-0.85)
	power_root.hide()
	survival_counter = world.get_node("Board/SurvivalCounter")
	survival_counter.setup(book)
	counter_home = survival_counter.position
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
		sync(last_state,last_selected,last_available,deployment_info)

func fit_camera() -> void:
	if camera == null or view == null or view.size.y <= 0:
		return
	var aspect = float(view.size.x)/float(view.size.y)
	if book_transition and not start_intro_active:
		return
	if is_instance_valid(focused_budget):
		camera.position = budget_camera_position(focused_budget)
		camera.rotation_degrees = Vector3(-90,0,0)
		camera.size = budget_camera_size()
		return
	if picker != null:
		var frame := band_frame(picker.selected)
		aim_at_table(frame.center,frame.pitch,frame.span)
		return
	if book_focused or start_menu:
		apply_book_camera(book_focused)
		return
	camera.size = max(authored_camera_size,authored_camera_size*(12.8/10.3)/max(aspect,0.1))/zoom_factor

func set_zoom_factor(factor: float) -> void:
	if start_menu or book_focused or book_transition or is_instance_valid(focused_budget) or card_is_open():
		return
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
	if start_menu or book_focused or book_transition or is_instance_valid(focused_budget) or card_is_open():
		return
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
	if book_focused:
		update_book_view(book_zoom_factor,previous,current)
		return
	var a = ground_at(previous)
	var b = ground_at(current)
	if a != null and b != null:
		set_pan_offset(pan_offset+Vector2(a.x-b.x,a.z-b.z))

func pinch_between(previous_a: Vector2,previous_b: Vector2,current_a: Vector2,current_b: Vector2) -> void:
	var old_distance := previous_a.distance_to(previous_b)
	var new_distance := current_a.distance_to(current_b)
	if old_distance < 1.0 or new_distance < 1.0:
		return
	if book_focused:
		update_book_view(book_zoom_factor*new_distance/old_distance,(previous_a+previous_b)*0.5,(current_a+current_b)*0.5)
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

func flag_model(parent: Node3D, color: Color = Color("#a5a9ae")) -> Node3D:
	var flag := Node3D.new()
	parent.add_child(flag)
	box(flag,Vector3(0.30,0.07,0.28),Vector3(0,0.035,0),Color("#55585c"))
	box(flag,Vector3(0.045,0.71,0.045),Vector3(-0.09,0.38,0),Color("#66696c"))
	box(flag,Vector3(0.32,0.25,0.035),Vector3(0.06,0.59,0),color)
	return flag

func make_piece(u: Dictionary, dimmed: bool = false, parent: Node3D = null, lighter: bool = false) -> Node3D:
	if u.pieceType == "flag":
		return flag_model(pieces if parent == null else parent)
	var root: Node3D = PIECE_SCENES[u.pieceType].instantiate()
	if parent == null:
		parent = pieces
	parent.add_child(root)
	var rim: Color = TEAM.get(u.team,Color("#4f4a40"))
	var color: Color = FACTION.get(u.get("faction", "green" if u.team=="player" else "red"),rim.lightened(0.25))
	if lighter:
		color = color.lightened(MIRROR_LIGHT)
	if u.team == "neutral":
		rim = Color("#55585c")
		color = Color("#a5a9ae")
	var palette = {"rim":rim,"body":color,"pale":color.lightened(0.19),"dark":color.darkened(0.18)}
	if dimmed:
		for role in palette:
			palette[role] = palette[role].lerp(Color("#514d45"),0.62)
	apply_piece_palette(root,palette)
	# Imported art replaces only the faction geometry, not team/status rings.
	var faction_id: String = str(u.get("faction", "green" if u.team == "player" else "red"))
	var model_path := "res://assets/models/generated/%s_%s.glb" % [faction_id, u.pieceType]
	if u.team != "neutral" and FACTION.has(faction_id) and ResourceLoader.exists(model_path, "PackedScene"):
		var imported := load(model_path) as PackedScene
		if imported != null:
			for child in root.get_children():
				if child.name not in ["Contact", "TeamBase", "EvolutionRing", "MissionRing"]:
					root.remove_child(child)
					child.queue_free()
			var model := imported.instantiate() as Node3D
			model.name = "FactionModel"
			root.add_child(model)
			configure_faction_model(model, dimmed, lighter)
	root.get_node("EvolutionRing").visible = u.get("evolutionStage") == "evolved"
	root.get_node("MissionRing").visible = u.get("missionKing",false)
	return root

# The same authored pieces are reused as non-interactive prisoner miniatures.
# Four corners first; larger groups form a single line around the perimeter.
func prisoner_scale(count: int) -> float:
	if count <= 4:
		return 0.30
	return minf(0.18,3.32/(float(count)*0.82))

func prisoner_offset(index: int,count: int) -> Vector3:
	if count <= 4:
		var corners := [Vector2(0.38,0.38),Vector2(-0.38,0.38),Vector2(-0.38,-0.38),Vector2(0.38,-0.38)]
		var corner: Vector2 = corners[index]
		return Vector3(corner.x,0,corner.y)
	var edge := 0.43
	var perimeter := float(index)*4.0/float(count)
	var side := floori(perimeter)
	var along := lerpf(edge,-edge,perimeter-float(side))
	match side:
		0: return Vector3(along,0,edge)
		1: return Vector3(-edge,0,along)
		2: return Vector3(-along,0,-edge)
		_: return Vector3(edge,0,-along)

func sync_prisoners(s,reset: bool,mirror_match: bool) -> void:
	var frozen: Array = []
	var by_cell := {}
	for u in s.units:
		if not u.get("captured",false) or u.get("destroyed",false) or u.x == null or u.y == null or (u.pieceType == "flag" and u.get("deliveredBy") == null):
			continue
		frozen.append([u.id,u.x,u.y,u.team,u.pieceType,u.get("faction"),u.get("evolutionStage"),u.get("missionKing",false),u.get("facing","north")])
		var coord := Vector2i(u.x,u.y)
		if not by_cell.has(coord):
			by_cell[coord] = []
		by_cell[coord].append(u)
	var frozen_key := JSON.stringify([mirror_match,frozen])
	if not reset and frozen_key == token_signature:
		return
	token_signature = frozen_key
	clear_nodes(tokens)
	for coord in by_cell:
		var prisoners: Array = by_cell[coord]
		for i in prisoners.size():
			var u: Dictionary = prisoners[i]
			var model := flag_model(tokens,faction_color(s,u.deliveredBy)) if u.pieceType == "flag" else make_piece(u,false,tokens,mirror_match and u.team == "player")
			model.set_meta("prisoner_id",u.id)
			model.set_meta("prisoner_cell",coord)
			model.position = cell_position(coord.x,coord.y)+prisoner_offset(i,prisoners.size())
			model.scale = Vector3.ONE*prisoner_scale(prisoners.size())
			model.rotation.y = PI if u.get("facing","north") == "south" else 0.0

func apply_piece_palette(node: Node, palette: Dictionary) -> void:
	if node is MeshInstance3D and node.has_meta("tint_role"):
		var role = str(node.get_meta("tint_role"))
		if palette.has(role) and node.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = node.material_override.duplicate()
			m.albedo_color = palette[role]
			node.material_override = m
	for child in node.get_children():
		apply_piece_palette(child,palette)

func configure_faction_model(node: Node, dimmed: bool, lighter: bool) -> void:
	if node is MeshInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if (dimmed or lighter) and node.mesh != null:
			for i in node.mesh.get_surface_count():
				var original := node.get_active_material(i) as StandardMaterial3D
				if original != null:
					var local := original.duplicate() as StandardMaterial3D
					if lighter:
						local.albedo_color = local.albedo_color.lightened(MIRROR_LIGHT)
					if dimmed:
						local.albedo_color = local.albedo_color.lerp(Color("#514d45"), 0.62)
					node.set_surface_override_material(i, local)
	for child in node.get_children():
		configure_faction_model(child, dimmed, lighter)

func clear_nodes(parent: Node3D) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

# Resolve team identity from encounter data, not from fixed player/enemy colors.
func faction_color(s,side: String) -> Color:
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

func sync(s,selected: Variant,available: Dictionary, info: Dictionary = {}) -> void:
	var reset: bool = s != last_state
	audio.sync(s)
	sfx.observe(s,selected)
	last_state = s
	last_selected = selected
	last_available = available.duplicate()
	deployment_info = info.duplicate(true)
	if not initialized:
		return
	if reset:
		power_visual_key = ""
		if hourglass_motion != null and hourglass_motion.is_valid():
			hourglass_motion.kill()
		finish_reserve_exit()
		clear_piece_drag()
		for id in piece_nodes.keys():
			remove_piece(id)
		reserve_positions.clear()
		reset_view(0.70 if s.phase == "deployment" else 1.0)
	book.set_state(s)
	sync_power(s)
	survival_counter.sync(s,reset)
	piece_reference.sync(s)
	for card in budget_cards:
		card.sync(s)
	update_budget_visibility()
	var player_color := faction_color(s,"player")
	var enemy_color := faction_color(s,"enemy")
	var mirror_match := player_color == enemy_color
	turn_coin.set_colors(player_color.lightened(MIRROR_LIGHT) if mirror_match else player_color,enemy_color)
	var side: String = s.deploymentTurn if s.phase == "deployment" else s.currentTurn
	turn_coin.set_turn(side,not s.finished,reset)
	if s.phase != "play":
		turn_coin.set_thinking(false)
	for y in 8:
		for x in 8:
			var color = base_color(x,y)
			if s.rules().get("victory") == "escort-king" and y == s.rules().get("targetRow",0):
				color = color.lerp(Color("#e1c66c"),0.45)
			for neutral in s.units:
				var goal: Dictionary = neutral.get("neutralGoal",{})
				if neutral.team == "neutral" and s.active(neutral) and preload("res://core/neutral_zone.gd").contains(goal,x,y):
					color = color.lerp(Color("#aeb6bd"),0.60)
			for goal_team in ["player","enemy"]:
				var zones: Array = s.rules().get("flagGoals",{}).get(goal_team,[])
				if zones.any(func(cell): return cell.x == x and cell.y == y):
					color = color.lerp(faction_color(s,goal_team).lightened(0.30),0.60)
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
			if e.get("destructible",false) and e.get("type") != "encroachment":
				# Separate rubble blocks rather than a solid slab.
				box(obstacles,Vector3(0.27,0.18,0.42),p+Vector3(-0.18,0.38,0.02),color.lightened(0.18),Vector3(0,-18,0))
				box(obstacles,Vector3(0.22,0.13,0.30),p+Vector3(0.17,0.35,-0.05),color.darkened(0.12),Vector3(0,20,0))
			else:
				box(obstacles,Vector3(0.53,0.12,0.49),p+Vector3(-0.04,0.35,0.03),color.lightened(0.10),Vector3(0,-12,0))
	sync_prisoners(s,reset,mirror_match)
	var previous_reserves := reserve_positions.duplicate()
	reserve_positions.clear()
	var slots := {}
	var counts := {"player":0,"enemy":0}
	if s.phase == "deployment":
		# Stable slots for the full band, including pieces already on the grid.
		for u in s.units:
			if u.team == "neutral" or u.get("missionKing",false):
				continue
			var slot: int = counts[u.team]
			counts[u.team] = slot+1
			var direction: float = 1.0 if u.team == "player" else -1.0
			slots[u.id] = Vector3(float(slot%RESERVE_COLUMNS)-3.5,RESERVE_SURFACE,direction*(RESERVE_START+floori(float(slot)/RESERVE_COLUMNS)*1.05))
	var present = {}
	pick_cells.clear()
	for u in s.units:
		var in_reserve: bool = s.phase == "deployment" and u.get("inReserve",false) and slots.has(u.id) and not u.get("captured",false) and not u.get("destroyed",false)
		if not in_reserve and (not s.active(u) or u.x == null or u.y == null):
			continue
		present[u.id] = true
		var dest: Vector3
		if in_reserve:
			dest = slots[u.id]
			reserve_positions[u.id] = dest
		else:
			dest = cell_position(u.x,u.y)
		var entry: Dictionary = deployment_info.get(u.id,{})
		var dimmed: bool = in_reserve and not entry.get("editable",false)
		var lighter: bool = mirror_match and u.team == "player"
		var carried_flags: Array = s.units.filter(func(f): return f.pieceType == "flag" and f.get("carrierId") == u.id)
		var signature = str([u.pieceType,u.team,u.get("faction"),u.get("evolutionStage"),u.get("missionKing",false),dimmed,lighter,carried_flags.map(func(f):return f.id)])
		var node: Node3D = piece_nodes.get(u.id)
		if node == null or signatures.get(u.id) != signature:
			var start = dest
			if node != null:
				start = node.position
				remove_piece(u.id)
			node = make_piece(u,dimmed,null,lighter)
			for i in carried_flags.size():
				var flag := flag_model(node)
				flag.name = "CarriedFlag%d" % i
				flag.scale = Vector3.ONE*0.68
				flag.position = Vector3(-0.32+float(i%3)*0.25,0.32,-0.27-float(i/3)*0.10)
			node.position = start
			piece_nodes[u.id] = node
			signatures[u.id] = signature
		sync_wings(node,Powers.flying(s,u) and not in_reserve)
		node.rotation.y = PI if u.get("facing","north") == "south" else 0.0
		node.scale = Vector3.ONE*(1.12 if in_reserve and u.id == selected else 1.0)
		if node.position.distance_to(dest)>0.001:
			if tweens.has(u.id) and tweens[u.id].is_valid():
				tweens[u.id].kill()
			var tween = create_tween()
			if in_reserve != previous_reserves.has(u.id):
				# Lift above the board edge, travel, then settle on the new surface.
				var lift: float = maxf(node.position.y,dest.y)+0.55
				tween.tween_property(node,"position",Vector3(node.position.x,lift,node.position.z),0.10).set_trans(Tween.TRANS_SINE)
				tween.tween_property(node,"position",Vector3(dest.x,lift,dest.z),0.20).set_trans(Tween.TRANS_SINE)
				tween.tween_property(node,"position",dest,0.10).set_trans(Tween.TRANS_SINE)
			else:
				tween.tween_property(node,"position",dest,0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tweens[u.id] = tween
		if not in_reserve:
			pick_cells[Vector2i(u.x,u.y)] = dest
	# Only the deployment-to-play transition has previous reserve slots.
	# Final AI placements are already present and keep their landing tweens.
	var entering_play: bool = s.phase == "play" and not previous_reserves.is_empty()
	for id in piece_nodes.keys():
		if not present.has(id):
			remove_piece(id,entering_play and previous_reserves.has(id))
	if entering_play:
		withdraw_reserves()

func remove_piece(id: Variant, withdraw: bool = false) -> void:
	if tweens.has(id):
		if tweens[id].is_valid():
			tweens[id].kill()
		tweens.erase(id)
	var node: Node3D = piece_nodes.get(id)
	if node != null:
		if withdraw:
			departing.append(node)
		else:
			pieces.remove_child(node)
			node.queue_free()
	piece_nodes.erase(id)
	signatures.erase(id)

# Slide down the table, clear of the board. The camera is orthographic
# during play, so pan and aspect determine which screen edge we cross first.
func offscreen_z(point: Vector3) -> float:
	var local := camera.to_local(point)
	var half_height := camera.size*0.5
	var half_width := half_height*view.size.x/view.size.y
	var left := (local.x+half_width+1.0)/-camera.basis.x.z
	var bottom := (local.y+half_height+2.0)/-camera.basis.y.z
	return point.z+maxf(0.0,minf(left,bottom))

func withdraw_reserves() -> void:
	if departing.is_empty() and not survival_counter.visible:
		return
	reserve_motion = create_tween().set_parallel()
	# Keep multiple rows in formation so pieces cannot overtake one another.
	var travel := 0.0
	for node in departing:
		travel = maxf(travel,offscreen_z(node.global_position)-node.global_position.z)
	for node in departing:
		var delay := (node.position.x+3.5)*0.024
		reserve_motion.tween_property(node,"position:z",node.position.z+travel,0.52).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if survival_counter.visible:
		# Bring in the counter only after the last reserve has cleared its spot.
		survival_counter.position.z = offscreen_z(counter_home)
		reserve_motion.chain().tween_property(survival_counter,"position",counter_home,0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reserve_motion.finished.connect(finish_reserve_exit)

func finish_reserve_exit() -> void:
	if reserve_motion != null and reserve_motion.is_running():
		reserve_motion.kill()
	for node in departing:
		node.queue_free()
	departing.clear()
	survival_counter.position = counter_home

func is_animating() -> bool:
	if hourglass_motion != null and hourglass_motion.is_running():
		return true
	if reserve_motion != null and reserve_motion.is_running():
		return true
	for tween in tweens.values():
		if tween.is_valid() and tween.is_running():
			return true
	return false

func pick(local: Vector2,dropping: bool = false) -> int:
	if not initialized or size.x<=0 or size.y<=0:
		return -1
	var uv = local/size*Vector2(view.size)
	var origin = camera.project_ray_origin(uv)
	var direction = camera.project_ray_normal(uv)
	# During placement a tall figure in front can cover the center of a
	# highlighted square. Resolve the intended destination on the board plane.
	var ground = Plane(Vector3.UP,SURFACE).intersects_ray(origin,direction)
	var tile := -1
	if ground != null:
		var cell := Vector2i(floori(ground.x+4.0),floori(ground.z+4.0))
		if Rect2i(0,0,8,8).has_point(cell):
			tile = cell.y*8+cell.x
			if last_state != null and (last_state.phase == "deployment" or power_selecting or (dropping and last_state.power.faction == "red" and last_state.phase == "play")) and (dropping or last_available.has(cell)):
				return tile
	# Outside placement the visible figure keeps priority.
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
	return hit_index if hit_index >= 0 else tile

func project_cell(index: int,height: float=0.0) -> Vector2:
	var p = cell_position(index%8,floori(float(index)/8.0))+Vector3.UP*height
	return camera.unproject_position(p)/Vector2(view.size)*size

func deployment_piece_at(local: Vector2) -> String:
	if last_state == null or last_state.phase != "deployment" or not initialized or size.x<=0 or size.y<=0:
		return ""
	var uv: Vector2 = local/size*Vector2(view.size)
	var origin: Vector3 = camera.project_ray_origin(uv)
	var direction: Vector3 = camera.project_ray_normal(uv)
	var nearest := INF
	var result := ""
	for id in piece_nodes:
		var node: Node3D = piece_nodes[id]
		var p := node.position
		var hit = AABB(p+Vector3(-0.31,0,-0.31),Vector3(0.62,1.08,0.62)).intersects_ray(origin,direction)
		if hit != null:
			var distance := origin.distance_squared_to(hit)
			if distance < nearest:
				nearest = distance
				result = str(id)
	return result

func reserve_zone_at(local: Vector2) -> String:
	if last_state == null or last_state.phase != "deployment" or size.x<=0 or size.y<=0:
		return ""
	var uv: Vector2 = local/size*Vector2(view.size)
	var p = Plane(Vector3.UP,RESERVE_SURFACE).intersects_ray(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
	if p == null or absf(p.x)>4.3 or absf(p.z)<4.65 or absf(p.z)>11.5:
		return ""
	return "player" if p.z>0 else "enemy"

func project_reserve(id: String) -> Vector2:
	var p: Vector3 = reserve_positions[id]
	return camera.unproject_position(p+Vector3.UP*0.40)/Vector2(view.size)*size

func begin_piece_drag(local: Vector2) -> void:
	clear_piece_drag()
	if start_menu or book_focused or book_transition or is_instance_valid(focused_budget) or card_is_open():
		return
	if is_animating() or coin_at(local) or deck_at(local) or is_instance_valid(budget_at(local)):
		return
	if last_state != null and last_state.power.faction == "red" and Powers.available(last_state):
		var slot := power_at(local)
		if slot >= 0:
			power_drag_node = power_slots[slot]
			drag_piece_id = "@power"
			drag_piece_origin = power_drag_node.position
			power_drag_highlight = false
			return
	var id := deployment_piece_at(local)
	if id.is_empty() or not deployment_info.get(id,{}).get("editable",false):
		return
	drag_piece_id = id
	drag_piece_origin = piece_nodes[id].position

func preview_piece_drag(local: Vector2) -> void:
	if drag_piece_id == "@power" and is_instance_valid(power_drag_node):
		if not power_drag_highlight:
			power_drag_highlight = true
			power_drag_started.emit()
		var p = ground_at(local)
		if p != null:
			power_drag_node.global_position = Vector3(p.x,SURFACE+0.35,p.z)
		return
	if drag_piece_id.is_empty() or not piece_nodes.has(drag_piece_id):
		return
	var p = ground_at(local)
	if p != null:
		var node: Node3D = piece_nodes[drag_piece_id]
		node.position = Vector3(p.x,SURFACE+0.65,p.z)

func clear_piece_drag() -> void:
	if is_instance_valid(power_drag_node):
		power_drag_node.position = drag_piece_origin
	power_drag_node = null
	power_drag_highlight = false
	if not drag_piece_id.is_empty() and piece_nodes.has(drag_piece_id):
		var node: Node3D = piece_nodes[drag_piece_id]
		node.position = drag_piece_origin
	drag_piece_id = ""

func finish_piece_drag(local: Vector2) -> void:
	var id := drag_piece_id
	clear_piece_drag()
	if id == "@power":
		var target := pick(local,true) if Rect2(Vector2.ZERO,size).has_point(local) else -1
		power_drop.emit(target)
		return
	if id.is_empty() or not Rect2(Vector2.ZERO,size).has_point(local):
		return
	var index := pick(local,true)
	deployment_drop.emit(id,index,reserve_zone_at(local) if index < 0 else "")

func set_coin_confirmable(value: bool) -> void:
	if is_instance_valid(turn_coin):
		turn_coin.set_confirmable(value)

func project_coin() -> Vector2:
	return camera.unproject_position(turn_coin.disc.global_position)/Vector2(view.size)*size

func coin_at(local: Vector2) -> bool:
	if not initialized or not is_instance_valid(turn_coin) or not turn_coin.visible or size.x<=0 or size.y<=0:
		return false
	# Ray against the flat face with a small touch tolerance, in world units.
	var uv: Vector2 = local/size*Vector2(view.size)
	var center: Vector3 = turn_coin.disc.global_position
	var hit = Plane(Vector3.UP,center.y).intersects_ray(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
	return hit != null and Vector2(hit.x-center.x,hit.z-center.z).length() <= turn_coin.RADIUS+0.15

# The reading camera has its own zoom and page-plane pan. Never modify table
# zoom/pan while a book is open, including wheel, touch and trackpad gestures.
func book_plane_at(local: Vector2) -> Variant:
	if not initialized or size.x <= 0 or size.y <= 0:
		return null
	var uv := local/size*Vector2(view.size)
	var plane := Plane(book_home.basis.y.normalized(),book_home*Vector3(0,0.245,0))
	var hit = plane.intersects_ray(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
	return null if hit == null else book_home.affine_inverse()*hit

func update_book_view(factor: float,previous_anchor: Vector2,current_anchor: Vector2) -> void:
	if not initialized or not book_focused or book_transition or book.busy or card_is_open():
		return
	var next := clampf(factor,BOOK_MIN_ZOOM,BOOK_MAX_ZOOM)
	if is_equal_approx(next,book_zoom_factor) and (is_equal_approx(next,BOOK_MIN_ZOOM) or previous_anchor.is_equal_approx(current_anchor)):
		return
	var before = book_plane_at(previous_anchor)
	book_zoom_factor = next
	if is_equal_approx(next,BOOK_MIN_ZOOM):
		book_pan_offset = Vector2.ZERO
	else:
		# Adjust the focal point so the page under the cursor/fingers stays there.
		apply_book_camera(true)
		var after = book_plane_at(current_anchor)
		if before != null and after != null:
			book_pan_offset += Vector2(before.x-after.x,before.z-after.z)
		# Bounds grow with magnification; at the original scale no panning is needed.
		var limit := BOOK_PAN_LIMIT*(1.0-1.0/book_zoom_factor)
		book_pan_offset = book_pan_offset.clamp(-limit,limit)
	apply_book_camera(true)
	camera_changed.emit()

func reset_book_view() -> void:
	book_zoom_factor = BOOK_MIN_ZOOM
	book_pan_offset = Vector2.ZERO

func reading_size() -> float:
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	return maxf(7.2,8.4/maxf(0.1,aspect))/book_zoom_factor

func book_camera_center(reading: bool) -> Vector3:
	return book_home * (Vector3(0.6+book_pan_offset.x,0.245,0.35+book_pan_offset.y) if reading else Vector3(1.65,0.29,0.75))

func book_camera_position(reading: bool) -> Vector3:
	var basis := Basis.from_euler(BOOK_ROTATION*PI/180.0)
	return book_camera_center(reading)+basis.z*BOOK_DISTANCE

func apply_book_camera(reading: bool) -> void:
	var span := reading_size() if reading else cover_size()
	camera.position = book_camera_position(reading)
	camera.rotation_degrees = BOOK_ROTATION
	camera.size = span
	camera.fov = rad_to_deg(2.0*atan(span/(2.0*BOOK_DISTANCE)))
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE

func begin_camera_transition() -> void:
	# Match the perspective's central plane before blending back to the board.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL

# Interpolate the look-at point and the lens together, so the deck and tabs
# do not jump when passing between board and reading projections.
func travel_book_camera(target_position: Vector3, target_rotation: Vector3, target_span: float, to_board: bool, seconds: float) -> void:
	var from_board := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	var board_distance := authored_camera_position.length()
	var from_center := camera.position-camera.basis.z*(board_distance if from_board else BOOK_DISTANCE)
	var target_axis := Basis.from_euler(target_rotation*PI/180.0).z
	var to_center := target_position-target_axis*(board_distance if to_board else BOOK_DISTANCE)
	var from_rotation := camera.rotation_degrees
	var from_span := camera.size
	var start_distance := BOARD_LENS_DISTANCE if from_board else BOOK_DISTANCE
	var end_distance := BOARD_LENS_DISTANCE if to_board else BOOK_DISTANCE
	book_camera_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	book_camera_tween.tween_method(func(t: float):
		var distance := 1.0/lerpf(1.0/start_distance,1.0/end_distance,t)
		var span := lerpf(from_span,target_span,t)
		camera.rotation_degrees = from_rotation.lerp(target_rotation,t)
		camera.position = from_center.lerp(to_center,t)+camera.basis.z*distance
		camera.size = span
		camera.fov = rad_to_deg(2.0*atan(span/(2.0*distance)))
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	,0.0,1.0,seconds)
	if to_board:
		book_camera_tween.finished.connect(func():
			camera.position = target_position
			camera.rotation_degrees = target_rotation
			camera.size = target_span
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		)

func toggle_book() -> void:
	if not initialized or book_transition or book.busy or picker != null or card_is_open() or is_instance_valid(focused_budget):
		return
	clear_piece_drag()
	book_transition = true
	if not book_focused:
		saved_camera_position = camera.position
		saved_camera_rotation = camera.rotation_degrees
		saved_camera_size = camera.size
	reset_book_view()
	book_focused = not book_focused
	book.set_open(book_focused)
	if book_focused or start_menu:
		travel_book_camera(book_camera_position(book_focused),BOOK_ROTATION,reading_size() if book_focused else cover_size(),false,0.55)
	else:
		travel_book_camera(saved_camera_position,saved_camera_rotation,saved_camera_size,true,0.55)
	update_return_style()
	# Reading changes input ownership, not the physical piles on the table.
	book_focus_changed.emit(book_focused)
	await book_camera_tween.finished
	book_transition = false
	update_return_style()
	fit_camera()
	camera_changed.emit()

func budget_at(local: Vector2) -> Node3D:
	if not initialized or not Rect2(Vector2.ZERO,size).has_point(local):
		return null
	var uv := local/size*Vector2(view.size)
	for card in budget_cards:
		if not card.visible:
			continue
		var point = Plane(Vector3.UP,card.global_position.y+0.037).intersects_ray(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
		if point != null:
			var p: Vector3 = card.to_local(point)
			if absf(p.x) <= 1.5 and absf(p.z) <= 1.0:
				return card
	return null

func budget_camera_size() -> float:
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	return maxf(2.7,3.8/maxf(0.1,aspect))

func budget_camera_position(card: Node3D) -> Vector3:
	return card.global_position+Vector3.UP*8.0

func toggle_budget_focus(card: Node3D = null) -> void:
	if not initialized or start_menu or book_focused or book_transition or card_is_open():
		return
	var closing := is_instance_valid(focused_budget)
	if not closing and (not is_instance_valid(card) or not card.visible):
		return
	clear_piece_drag()
	book_transition = true
	begin_camera_transition()
	book_camera_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if closing:
		book_camera_tween.tween_property(camera,"position",saved_camera_position,0.48)
		book_camera_tween.tween_property(camera,"rotation_degrees",saved_camera_rotation,0.48)
		book_camera_tween.tween_property(camera,"size",saved_camera_size,0.48)
	else:
		saved_camera_position = camera.position
		saved_camera_rotation = camera.rotation_degrees
		saved_camera_size = camera.size
		focused_budget = card
		budget_focus_changed.emit(true)
		book_camera_tween.tween_property(camera,"position",budget_camera_position(card),0.48)
		book_camera_tween.tween_property(camera,"rotation_degrees",Vector3(-90,0,0),0.48)
		book_camera_tween.tween_property(camera,"size",budget_camera_size(),0.48)
	book_camera_tween.finished.connect(func():
		book_transition = false
		if closing:
			focused_budget = null
			budget_focus_changed.emit(false)
		fit_camera()
		camera_changed.emit()
	)

func update_budget_visibility() -> void:
	piece_reference.visible = not start_menu and piece_reference.has_reference()
	for card in budget_cards:
		card.visible = not start_menu and card.has_deployment()

func clear_budget_cards() -> void:
	piece_reference.sync(null)
	for card in budget_cards:
		card.sync(null)

func deck_pile_at(local: Vector2) -> String:
	if not initialized or book_focused or book_transition or not deck.visible or size.x <= 0 or size.y <= 0:
		return ""
	var uv := local/size*Vector2(view.size)
	return deck.stack_at(camera.project_ray_origin(uv),camera.project_ray_normal(uv))

func card_is_open() -> bool:
	return (is_instance_valid(deck) and deck.is_open()) or (is_instance_valid(piece_reference) and piece_reference.is_open())

func active_card() -> Node3D:
	return piece_reference if is_instance_valid(piece_reference) and piece_reference.is_open() else deck

func reference_at(local: Vector2) -> bool:
	if not initialized or not piece_reference.visible or size.x <= 0 or size.y <= 0:
		return false
	var uv := local/size*Vector2(view.size)
	return piece_reference.hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv))

func deck_at(local: Vector2) -> bool:
	return reference_at(local) or not deck_pile_at(local).is_empty()

func tap_cell(local: Vector2) -> void:
	if card_is_open():
		return
	if book_transition or (book_focused and book.busy):
		return
	if is_instance_valid(focused_budget):
		if budget_at(local) != focused_budget:
			toggle_budget_focus()
		return
	if Rect2(Vector2.ZERO,size).has_point(local) and initialized:
		var uv := local/size*Vector2(view.size)
		if picker != null:
			picker.tap(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
			return
		var speaker_action: String = speaker.action_at(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
		if not speaker_action.is_empty():
			sfx.play_event("speaker")
			speaker.activate(speaker_action)
			return
		if start_menu and not book_focused:
			var action: String = book.menu_hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
			if action in ["rules","options"]:
				book.select_section(action)
				toggle_book()
			elif action in ["new","load"]:
				start_menu_pressed.emit(action)
			elif action.is_empty() and book.hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv)) != null:
				book.select_section("rules")
				toggle_book()
			return
		if not start_menu and return_coin_hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv)):
			if return_enabled():
				return_menu_pressed.emit()
			return
		if not book_focused:
			var bookmark: String = book.bookmark_hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
			if not bookmark.is_empty():
				book.select_section(bookmark)
				toggle_book()
				return
		var point = book.hit(camera.project_ray_origin(uv),camera.project_ray_normal(uv))
		if book_focused:
			if point == null:
				toggle_book()
			else:
				book.activate(point)
			return
		if point != null:
			toggle_book()
			return
		if not start_menu and reference_at(local):
			piece_reference.open_card()
			return
		var budget := budget_at(local)
		if is_instance_valid(budget):
			toggle_budget_focus(budget)
			return
		var pile := deck_pile_at(local)
		if not start_menu and not pile.is_empty():
			deck.open_card(pile)
			return
	if start_menu or not Rect2(Vector2.ZERO,size).has_point(local) or is_animating():
		return
	if power_at(local) >= 0:
		power_pressed.emit()
		return
	if coin_at(local):
		# Never pass a combat turn manually, nor queue a confirmation during a flip.
		if last_state != null and last_state.phase == "deployment" and turn_coin.motion == "rest":
			coin_pressed.emit()
		return
	var id := deployment_piece_at(local)
	if reserve_positions.has(id):
		reserve_pressed.emit(id)
		return
	var index = pick(local)
	if index >= 0:
		cell_pressed.emit(index)
	else:
		var team := reserve_zone_at(local)
		if not team.is_empty():
			reserve_zone_pressed.emit(team)
		else:
			empty_table_pressed.emit()

# Read raw touch before Control's mouse emulation. Track gestures even when a
# finger leaves the board; UI buttons outside the board retain mouse emulation.
func _input(event: InputEvent) -> void:
	if not initialized or not is_visible_in_tree():
		return
	if card_is_open():
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag else Vector2.ZERO
		if event is InputEventScreenTouch:
			if event.pressed:
				active_card().pointer_down(event.index,local)
			else:
				active_card().pointer_up(event.index,local,event.canceled)
		elif event is InputEventScreenDrag:
			active_card().pointer_move(event.index,local)
		elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				active_card().pointer_down(-1,local)
			else:
				active_card().pointer_up(-1,local)
		elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
			active_card().pointer_move(-1,local)
		if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventKey:
			get_viewport().set_input_as_handled()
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
				begin_piece_drag(local)
			touches[event.index] = local
			if touches.size() > 1:
				clear_piece_drag()
				touch_multi = true
				touch_dragged = true
			return true
		if not touches.has(event.index):
			return false
		var should_tap: bool = touches.size()==1 and not touch_dragged and not touch_multi and not event.canceled
		touches.erase(event.index)
		if touches.is_empty():
			if not event.canceled and not touch_multi and touch_dragged and not drag_piece_id.is_empty():
				finish_piece_drag(local)
			else:
				clear_piece_drag()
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
				if not drag_piece_id.is_empty():
					preview_piece_drag(local)
				else:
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
		clear_piece_drag()
		mouse_button = 0
		if is_instance_valid(deck):
			deck.cancel_pointer()
		if is_instance_valid(piece_reference):
			piece_reference.cancel_pointer()

func on_gui_input(event: InputEvent) -> void:
	if card_is_open():
		accept_event()
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	if event is InputEventMagnifyGesture and book_focused:
		update_book_view(book_zoom_factor*event.factor,event.position,event.position)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
			if book_focused:
				update_book_view(book_zoom_factor*pow(BOOK_ZOOM_STEP,direction),event.position,event.position)
			else:
				adjust_zoom(direction)
			accept_event()
			return
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				if mouse_button == 0:
					mouse_button = event.button_index
					mouse_origin = event.position
					mouse_previous = event.position
					mouse_dragged = mouse_button != MOUSE_BUTTON_LEFT
					if mouse_button == MOUSE_BUTTON_LEFT:
						begin_piece_drag(event.position)
			elif mouse_button == event.button_index:
				if mouse_dragged and not drag_piece_id.is_empty():
					finish_piece_drag(event.position)
				else:
					clear_piece_drag()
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
			if not drag_piece_id.is_empty():
				preview_piece_drag(event.position)
			else:
				pan_between(mouse_previous,event.position)
			mouse_previous = event.position
		accept_event()


func cover_size() -> float:
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	return maxf(6.7,4.9/maxf(0.1,aspect))

func offscreen_distance() -> float:
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	return maxf(4.5,camera.size*aspect*0.5+3.0)

# The coin meshes travel in world space above the table; their labels move with them.
func animate_start_coins(entering: bool) -> void:
	var offset := Vector3(offscreen_distance(),0.95,0)
	var tilt := Vector3(0.18,0.0,-0.23)
	var tween := create_tween().set_parallel(true)
	for i in 2:
		var coin := book.menu_coins.get_child(i) as Node3D
		var home: Vector3 = book.menu_coin_position(i)
		if entering:
			coin.position = home+offset
			coin.rotation = tilt
		var delay := 0.12*i
		var duration := 0.54 if entering else 0.44
		tween.tween_property(coin,"position",home if entering else home+offset,duration).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if entering else Tween.EASE_IN)
		tween.tween_property(coin,"rotation",Vector3.ZERO if entering else tilt,duration).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	book.menu_coins.show()
	await tween.finished
	if not entering:
		book.menu_coins.hide()

func animate_return_coin(entering: bool) -> void:
	var offset := Vector3(offscreen_distance(),0.95,0)
	var tilt := Vector3(0.18,0.0,-0.23)
	if entering:
		return_anchor.position = return_home+offset
		return_anchor.rotation = tilt
		set_return_available(true)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(return_anchor,"position",return_home if entering else return_home+offset,0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if entering else Tween.EASE_IN)
	tween.tween_property(return_anchor,"rotation",Vector3.ZERO if entering else tilt,0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	if not entering:
		set_return_available(false)
		return_anchor.position = return_home
		return_anchor.rotation = Vector3.ZERO

func show_start_menu(loadable: bool) -> void:
	start_menu = true
	book_transition = true
	start_intro_active = true
	book.set_start_menu(true,loadable)
	book.hide()
	book.menu_coins.hide()
	apply_book_camera(false)
	# Defer until the canvas has its real size, with no flash of the settled props.
	await get_tree().process_frame
	await get_tree().process_frame
	fit_camera()
	var offscreen := offscreen_distance()
	var home := book.position
	var home_rotation := book.rotation
	book.position = home+Vector3(-offscreen,1.45,0)
	book.rotation = home_rotation+Vector3(0.08,-0.12,0.10)
	book.show()
	start_intro_tween = create_tween().set_parallel(true)
	start_intro_tween.tween_property(book,"position",home+Vector3.UP*0.30,0.68).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	start_intro_tween.tween_property(book,"rotation",home_rotation,0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	start_intro_tween.chain().tween_property(book,"position",home,0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await start_intro_tween.finished
	await animate_start_coins(true)
	start_intro_active = false
	book_transition = false
	fit_camera()
	camera_changed.emit()

# The far planks belong to the table, not to the temporary band models.
func extend_far_edge(table: Node3D) -> void:
	for child in table.get_children():
		if child.name.begins_with("Plank_"):
			var plank := child.duplicate() as MeshInstance3D
			plank.position.z -= plank.mesh.size.z
			table.add_child(plank)

func open_bands(catalogue, factions: Array) -> void:
	picker = preload("res://render/faction_picker.gd").new()
	world.get_node("TableProps/Far").add_child(picker)
	picker.position = Vector3(-4.25,0.008,0.89)
	picker.setup(self,catalogue,factions)
	picker.focus_requested.connect(move_to_bands)
	move_to_bands(-1, BandTravel.ENTER)

func band_frame(index: int) -> Dictionary:
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	var focus := index >= 0
	var x: float = picker.home(index).x if focus else 0.0
	return {
		"center":picker.to_global(Vector3(x,0.15,0.12)),
		"pitch":-55.0 if focus else -53.0,
		"span":maxf(5.9,4.35/aspect) if focus else maxf(5.95,12.25/aspect)
	}

# Interpolate the point on the table that the camera is looking at.
# Changing the pitch around that point keeps the tabletop in frame.
func aim_at_table(center: Vector3, pitch: float, span: float) -> void:
	camera.rotation_degrees = Vector3(pitch,0,0)
	camera.position = center+camera.basis.z*BOOK_DISTANCE
	camera.size = span
	camera.fov = rad_to_deg(2.0*atan(span/(2.0*BOOK_DISTANCE)))
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE

enum BandTravel { ENTER, FOCUS, RETURN }

func move_to_bands(index: int, travel := BandTravel.FOCUS) -> void:
	if book_transition:
		return
	book_transition = true
	var duration := 0.52 if travel == BandTravel.FOCUS else 1.05
	var target := band_frame(index)
	if travel == BandTravel.RETURN:
		target = {"center":book_camera_center(false),"pitch":BOOK_ROTATION.x,"span":cover_size()}
	var center := camera.position-camera.basis.z*BOOK_DISTANCE
	var pitch := camera.rotation_degrees.x
	var span := camera.size
	book_camera_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if travel == BandTravel.FOCUS:
		picker.focus(index,book_camera_tween,duration)
	elif travel == BandTravel.RETURN:
		picker.withdraw(book_camera_tween,target.center,BOOK_ROTATION,target.span,BOOK_DISTANCE,duration)
	book_camera_tween.tween_method(func(t: float):
		aim_at_table(center.lerp(target.center,t),lerpf(pitch,target.pitch,t),lerpf(span,target.span,t))
	,0.0,1.0,duration)
	await book_camera_tween.finished
	if travel == BandTravel.RETURN:
		remove_bands()
	book_transition = false
	fit_camera()
	camera_changed.emit()

func return_from_bands() -> void:
	move_to_bands(-1,BandTravel.RETURN)

func remove_bands() -> void:
	picker.hide()
	picker.queue_free()
	picker = null

func project_band(item: Node3D) -> Vector2:
	return camera.unproject_position(picker.point(item))/Vector2(view.size)*size

func leave_start_menu(deployment: bool) -> void:
	if not start_menu or book_transition:
		return
	book_transition = true
	# Preserve the current viewpoint as the gameplay HUD settles.
	await get_tree().process_frame
	await get_tree().process_frame
	if picker == null:
		apply_book_camera(false)
	await animate_start_coins(false)
	book.set_start_menu(false)
	start_menu = false
	if last_state != null:
		sync_power(last_state)
	deck.visible = not deck.cards.is_empty()
	update_budget_visibility()
	if picker == null:
		await animate_return_coin(true)
	else:
		animate_return_coin(true)

	zoom_factor = 0.70 if deployment else 1.0
	pan_offset = Vector2.ZERO
	var aspect := float(view.size.x)/maxf(1.0,float(view.size.y))
	var target_size := maxf(authored_camera_size,authored_camera_size*(12.8/10.3)/maxf(aspect,0.1))/zoom_factor
	var duration := 1.2 if picker != null else 0.95
	travel_book_camera(authored_camera_position,authored_camera_rotation,target_size,true,duration)
	if picker != null:
		var axis := Basis.from_euler(authored_camera_rotation*PI/180.0).z
		var end_center := authored_camera_position-axis*authored_camera_position.length()
		picker.withdraw(book_camera_tween,end_center,authored_camera_rotation,target_size,BOARD_LENS_DISTANCE,duration*0.82)
	await book_camera_tween.finished
	if picker != null:
		remove_bands()
	deck.play_entry()
	if deck.entering:
		await deck.entry_motion.finished
	book_transition = false
	update_return_style()
	fit_camera()
	camera_changed.emit()

func project_speaker(action: String) -> Vector2:
	return camera.unproject_position(speaker.action_point(action))/Vector2(view.size)*size

func project_menu(id: String) -> Vector2:
	return camera.unproject_position(book.menu_point(id))/Vector2(view.size)*size


func update_return_label() -> void:
	return_label.text = book.tr_book("book.return.coin").replace("\\n","\n")

func set_return_available(value: bool) -> void:
	return_available = value
	return_anchor.visible = value
	update_return_style()

func return_enabled() -> bool:
	return return_available and not start_menu and book_focused and not book_transition and not book.busy

func update_return_style() -> void:
	var enabled := return_enabled()
	(return_rim.mesh.material as StandardMaterial3D).albedo_color = Color("#b88a43") if enabled else Color("#81786b")
	(return_face.mesh.material as StandardMaterial3D).albedo_color = Color("#dfb76a") if enabled else Color("#a59b88")

func project_return_coin() -> Vector2:
	return camera.unproject_position(return_anchor.to_global(Vector3.UP*0.103))/Vector2(view.size)*size

func return_coin_hit(origin: Vector3,direction: Vector3) -> bool:
	if not return_available or not return_anchor.visible:
		return false
	var center := return_anchor.to_global(Vector3.UP*0.103)
	var hit = Plane(Vector3.UP,center.y).intersects_ray(origin,direction)
	return hit != null and Vector2(hit.x-center.x,hit.z-center.z).length() <= RETURN_RADIUS

func return_to_start_menu(loadable: bool) -> void:
	if start_menu or book_transition or not book_focused or book.busy:
		return
	clear_piece_drag()
	book_transition = true
	# The return coin departs from the reading view before the cover closes.
	await get_tree().process_frame
	await get_tree().process_frame
	apply_book_camera(true)
	# Only leaving the campaign clears the piles. Slide them past the near
	# edge of the reading view alongside the departing return coin.
	var deck_home: Vector3 = deck.position
	if deck.visible:
		var departure := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		departure.tween_property(deck,"position:z",deck_home.z+reading_size()+deck.card_depth,0.48)
	await animate_return_coin(false)
	deck.clear_cards()
	survival_counter.clear()
	power_root.hide()
	deck.position = deck_home
	clear_budget_cards()
	start_menu = true
	book_focused = false
	reset_book_view()
	book.set_open(false)
	book.set_state(null)
	book_focus_changed.emit(false)
	travel_book_camera(book_camera_position(false),BOOK_ROTATION,cover_size(),false,0.95)
	await book_camera_tween.finished
	apply_book_camera(false)
	book.set_start_menu(true,loadable)
	await animate_start_coins(true)
	book_transition = false
	fit_camera()
	camera_changed.emit()

# Physical faction props, separate from the rule state. The same ray picking
# and drag path support desktop and touch without an overlay button.
func power_label(parent: Node3D, at: Vector3, value: String) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = value
	label.font_size = 64
	label.pixel_size = 0.0065
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.modulate = Color("#fff4d4")
	label.outline_modulate = Color("#433822")
	label.outline_size = 10
	parent.add_child(label)
	return label

func make_wings(parent: Node3D, at: Vector3, size_factor: float, color: Color, flat: bool=false) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = at
	root.set_meta("faction_wings",true)
	root.scale = Vector3.ONE*size_factor
	if flat:
		root.rotation.x = -PI/2
	for side in [-1,1]:
		for i in 4:
			var feather := box(root,Vector3(0.13,0.46-0.045*i,0.07),Vector3(side*(0.14+0.11*i),0.11+0.05*i,0),color.lightened(float(i)*0.035),Vector3(0,0,-side*(36+9*i)))
			feather.name = "Feather%d_%d" % [side,i]
	return root

func sync_wings(node: Node3D, active: bool) -> void:
	var holder := node.get_node_or_null("FlightVisual") as Node3D
	if active and holder == null:
		var contents := node.get_children()
		holder = Node3D.new()
		holder.name = "FlightVisual"
		node.add_child(holder)
		for child in contents:
			if child is Node3D and child.name != "Contact":
				child.reparent(holder,false)
		make_wings(holder,Vector3(0,0.48,0.18),0.85,Color("#e9d39a"))
		var lift := node.create_tween().set_loops()
		lift.tween_property(holder,"position:y",0.30,0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		lift.tween_property(holder,"position:y",0.22,0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		node.set_meta("flight_tween",lift)
	elif not active and holder != null:
		var lift: Tween = node.get_meta("flight_tween",null)
		if lift != null:
			lift.kill()
			node.remove_meta("flight_tween")
		for child in holder.get_children():
			# Wings are the only un-authored, unnamed Node3D branch.
			if child.has_meta("faction_wings"):
				continue
			child.reparent(node,false)
		node.remove_child(holder)
		holder.queue_free()

func make_power_slot(at: Vector3) -> Node3D:
	var slot := Node3D.new()
	power_root.add_child(slot)
	slot.position = at
	power_slots.append(slot)
	return slot

func sync_power(s) -> void:
	if power_root == null:
		return
	var kind: String = s.power.faction
	power_root.visible = not start_menu and s.powers_enabled and s.phase == "play" and kind != ""
	if not power_root.visible:
		return
	var key := kind + (":"+str(s.power.charges) if kind == "red" else "")
	if key != power_visual_key:
		if hourglass_motion != null and hourglass_motion.is_valid():
			hourglass_motion.kill()
		hourglass = null
		power_visual_key = key
		clear_nodes(power_root)
		power_slots.clear()
		power_labels.clear()
		if kind == "green":
			var slot := make_power_slot(Vector3.ZERO)
			hourglass = Node3D.new()
			hourglass.position.y = 0.59
			slot.add_child(hourglass)
			for side in [-1,1]:
				cylinder(hourglass,0.32,0.32,0.14,Vector3(0,side*0.49,0),Color("#657f50"),16)
				cylinder(hourglass,0.24 if side < 0 else 0.035,0.035 if side < 0 else 0.24,0.42,Vector3(0,side*0.23,0),Color("#d5b66b"),16)
				power_labels.append(power_label(hourglass,Vector3(0.06,side*0.49,0.32),""))
			for x in [-0.25,0.25]:
				for z in [-0.19,0.19]:
					cylinder(hourglass,0.027,0.027,0.93,Vector3(x,0,z),Color("#5b513d"),8)
		elif kind == "yellow":
			var slot := make_power_slot(Vector3.ZERO)
			cylinder(slot,0.47,0.47,0.13,Vector3(0,0.07,0),Color("#806337"),24)
			cylinder(slot,0.40,0.40,0.055,Vector3(0,0.16,0),Color("#cba44e"),24)
			make_wings(slot,Vector3(0,0.21,-0.10),0.56,Color("#fff2c2"),true)
			power_labels.append(power_label(slot,Vector3(0,0.24,0.29),""))
		elif kind == "red":
			for i in int(s.power.charges):
				var slot := make_power_slot(Vector3(0.80*(i%3),0.45*floori(float(i)/3.0),0))
				var color := Color("#8d826c")
				box(slot,Vector3(0.72,0.31,0.66),Vector3(0,0.16,0),color,Vector3(0,9,0))
				box(slot,Vector3(0.27,0.18,0.42),Vector3(-0.15,0.38,0.02),color.lightened(0.18),Vector3(0,-18,0))
				box(slot,Vector3(0.22,0.13,0.30),Vector3(0.14,0.35,-0.05),color.darkened(0.12),Vector3(0,20,0))
	for label in power_labels:
		label.text = str(s.power.charges)
		if kind == "yellow" and s.power.remaining > 0:
			label.text = "%d · %d" % [s.power.charges,s.power.remaining]
		label.modulate = Color("#fff4d4") if Powers.available(s) or s.power.remaining > 0 else Color("#aaa59a")

func animate_hourglass() -> void:
	if not is_instance_valid(hourglass):
		return
	if hourglass_motion != null and hourglass_motion.is_valid():
		hourglass_motion.kill()
	hourglass_motion = create_tween()
	hourglass_motion.tween_property(hourglass,"rotation:z",hourglass.rotation.z+PI,0.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func power_at(local: Vector2) -> int:
	if not is_instance_valid(power_root) or not power_root.visible or size.x<=0 or size.y<=0:
		return -1
	var uv := local/size*Vector2(view.size)
	var origin := camera.project_ray_origin(uv)
	var direction := camera.project_ray_normal(uv)
	for i in range(power_slots.size()-1,-1,-1):
		var p := power_slots[i].global_position
		var height := 1.18 if last_state.power.faction == "green" else 0.62
		if AABB(p+Vector3(-0.34,0,-0.34),Vector3(0.68,height,0.68)).intersects_ray(origin,direction) != null:
			return i
	return -1

func project_power(index: int=0) -> Vector2:
	if index >= power_slots.size():
		return Vector2.ZERO
	var p := power_slots[index].global_position+Vector3.UP*(0.59 if last_state.power.faction == "green" else 0.25)
	return camera.unproject_position(p)/Vector2(view.size)*size
