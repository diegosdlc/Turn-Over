extends Node3D
## Printed landscape deployment ledger. Only the pencil marks are handwritten.
const Content = preload("res://content/campaign_content.gd")
const Deploy = preload("res://core/deployment.gd")
const State = preload("res://core/combat_state.gd")
const FACE := Vector2(960,640)
const PAPER := Color("#ebd8b0")
const INK := Color("#49392c")
const GREEN := Color("#526b37")
const RED := Color("#994b3c")
@export_enum("player","enemy") var team: String = "player"
var surface: SubViewport
var canvas: Control
var book: Node3D
var state
var data: Dictionary = {}
var signature := ""
var mission_budget := 0.0
var wave_quota := 0.0
var initial_points := 0.0
var marks: Array[int] = [0,0,0]
var drawn: Array[float] = [0.0,0.0,0.0]
var strokes: Array = [[],[],[]]
var ink_tween: Tween
const STROKE_SECONDS := 0.13

func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(3.0,0.035,2.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = PAPER
	var base := MeshInstance3D.new()
	base.mesh = box
	base.material_override = material
	base.position.y = 0.018
	add_child(base)
	surface = SubViewport.new()
	surface.size = Vector2i(FACE)
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(surface)
	canvas = Control.new()
	canvas.size = FACE
	surface.add_child(canvas)
	var quad := QuadMesh.new()
	quad.size = Vector2(3.0,2.0)
	var print_material := StandardMaterial3D.new()
	print_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	print_material.albedo_texture = surface.get_texture()
	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = print_material
	face.rotation_degrees.x = -90
	face.position.y = 0.037
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)

func setup(notebook: Node3D) -> void:
	book = notebook
	book.language_changed.connect(func(): signature = ""; sync(state))

func has_deployment() -> bool:
	return state != null and state.deploymentMode == "alternating" and state.level.get("deployment") is Dictionary

func sync(value) -> void:
	var new_state: bool = state != value
	state = value
	if new_state and ink_tween != null and ink_tween.is_running():
		ink_tween.kill()
	if not has_deployment():
		hide()
		data.clear()
		signature = ""
		marks = [0,0,0]
		drawn = [0.0,0.0,0.0]
		if ink_tween != null and ink_tween.is_running():
			ink_tween.kill()
		return
	var waves: Array = []
	for round in range(1,4):
		waves.append(Deploy.wave_spent(state,team,round))
	# Derive immutable mission limits from the initial encounter, not from
	# surviving or evolved combat pieces. This also works for combat saves.
	if new_state or data.is_empty():
		var initial = State.new(state.level,state.matchSeed)
		mission_budget = Deploy.team_budget(initial,team)
		wave_quota = Deploy.quota(initial,team)
		initial_points = Deploy.initial_enemy_points(initial) if team == "enemy" else 0.0
	if not is_finite(mission_budget) or not is_finite(wave_quota):
		hide()
		return
	data = {"training":state.level.id == Content.TRAINING,"mission":str(state.level.get("id","")).get_slice("-",1).to_int(),"budget":mission_budget,"quota":wave_quota,"waves":waves,"initial":initial_points,"language":book.language}
	var key := JSON.stringify(data)
	if signature != key or new_state:
		signature = key
		if ink_tween != null and ink_tween.is_running():
			ink_tween.kill()
		for i in 3:
			var points = waves[i]
			marks[i] = -1 if points == null else roundi(float(points))
			if new_state or marks[i] < drawn[i]:
				drawn[i] = float(maxi(0,marks[i]))
		redraw()
		animate_ink()

func panel(at: Vector2,extent: Vector2,fill: Color,stroke: Color,border: int=0,radius: int=0) -> void:
	var control := Panel.new()
	control.position = at
	control.size = extent
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = stroke
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	control.add_theme_stylebox_override("panel",style)
	canvas.add_child(control)

func label(value: String,at: Vector2,extent: Vector2,font_size: int,color: Color=INK) -> void:
	var node := Label.new()
	node.position = at
	node.size = extent
	node.text = value
	node.clip_text = true
	node.clip_contents = true
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	canvas.add_child(node)

func line(a: Vector2,b: Vector2,color: Color,width: float) -> Line2D:
	var stroke := Line2D.new()
	stroke.points = PackedVector2Array([a,b])
	stroke.default_color = color
	stroke.width = width
	stroke.antialiased = true
	stroke.begin_cap_mode = Line2D.LINE_CAP_ROUND
	stroke.end_cap_mode = Line2D.LINE_CAP_ROUND
	canvas.add_child(stroke)
	return stroke

func number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value,roundf(value)) else "%.2f" % value

func tally(at: Vector2,extent: Vector2,count: int,round_index: int) -> void:
	# Four near-vertical pencil strokes and a diagonal fifth. Scale groups
	# to the available rectangle, so even larger future budgets remain bounded.
	if count <= 0:
		return
	var groups := ceili(float(maxi(count,ceili(float(data.quota))))/5.0)
	var columns := mini(groups,3)
	var rows := ceili(float(groups)/float(columns))
	var cell := Vector2(extent.x/columns,extent.y/rows)
	var scale_factor := minf(1.0,minf(cell.x/75.0,cell.y/66.0))
	for group in groups:
		var base := at+Vector2(float(group%columns)*cell.x+cell.x*0.5,float(floori(float(group)/columns))*cell.y+cell.y*0.5)
		var n := mini(5,count-group*5)
		for i in clampi(n,0,4):
			var x := (float(i)-1.5)*12.0
			add_ink(round_index,base+Vector2(x+4,-24+(i%3))*scale_factor,base+Vector2(x-4,24+(i%2))*scale_factor,4.0*scale_factor)
		if n == 5:
			add_ink(round_index,base+Vector2(-30,13)*scale_factor,base+Vector2(29,-14)*scale_factor,4.5*scale_factor)

func add_ink(round_index: int,a: Vector2,b: Vector2,width: float) -> void:
	var stroke := line(a,b,INK,width)
	strokes[round_index].append({"node":stroke,"a":a,"b":b})

func update_ink(value: float,round_index: int) -> void:
	drawn[round_index] = value
	for i in strokes[round_index].size():
		var entry: Dictionary = strokes[round_index][i]
		var stroke: Line2D = entry.node
		var fraction := clampf(value-float(i),0.0,1.0)
		var a: Vector2 = entry.a
		var b: Vector2 = entry.b
		stroke.visible = fraction > 0.0
		stroke.set_point_position(1,a.lerp(b,fraction))
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE

func animate_ink() -> void:
	for i in 3:
		update_ink(drawn[i],i)
	var active := false
	for i in 3:
		if float(marks[i]) > drawn[i]:
			active = true
	if not active:
		return
	ink_tween = create_tween().set_parallel(true)
	for i in 3:
		var target := float(marks[i])
		if target > drawn[i]:
			ink_tween.tween_method(update_ink.bind(i),drawn[i],target,(target-drawn[i])*STROKE_SECONDS)

func redraw() -> void:
	paint_face()
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE

func paint_face() -> void:
	strokes = [[],[],[]]
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	var accent := GREEN if team == "player" else RED
	panel(Vector2.ZERO,FACE,PAPER,PAPER)
	panel(Vector2(12,12),FACE-Vector2(24,24),PAPER,accent,7,30)
	label(book.tr_book("deck.training") if data.get("training",false) else book.tr_book("budget.mission").replace("{n}",str(data.mission)),Vector2(100,24),Vector2(760,67),54,accent)
	line(Vector2(220,100),Vector2(740,100),accent,5)
	label(book.tr_book("budget.title"),Vector2(100,111),Vector2(760,42),35)
	label(number(data.budget),Vector2(100,152),Vector2(760,88),76)
	if data.initial > 0:
		label(book.tr_book("budget.initial").replace("{n}",number(data.initial)),Vector2(100,237),Vector2(760,35),24)
	for i in 3:
		var x := 38.0+float(i)*296.0
		if i > 0:
			line(Vector2(x-7,289),Vector2(x-7,596),accent,3)
		label(book.tr_book("budget.round").replace("{n}",str(i+1)),Vector2(x,286),Vector2(272,52),36)
		line(Vector2(x+25,343),Vector2(x+247,343),accent,4)
		label(book.tr_book("budget.max").replace("{n}",number(data.quota)),Vector2(x,353),Vector2(272,54),33)
		panel(Vector2(x,425),Vector2(272,162),PAPER,accent,3,18)
		var points = data.waves[i]
		marks[i] = -1 if points == null else roundi(float(points))
		if points == null:
			# Historical per-wave allocation is absent in pre-ledger saves.
			label("—",Vector2(x+10,435),Vector2(252,140),36)
		else:
			tally(Vector2(x+12,437),Vector2(248,138),marks[i],i)
