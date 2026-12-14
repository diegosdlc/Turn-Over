extends Control
## Temporary manual two-sided rules laboratory, not production campaign UI.
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const GLYPHS = {"king":"R","queen":"D","rook":"T","bishop":"A","knight":"C","pawn":"P"}
const PROFILES = {"king":"king","queen":"queen","rook":"orthogonal","bishop":"diagonal","knight":"knight","pawn":"pawn"}

var state
var selected: Variant = null
var pending: Array = []
var cells: Array[Button] = []
var status: Label
var mission: OptionButton
var capture_button: Button
var destroy_button: Button
var message = ""

func piece(id: String,team: String,type: String,x: int,y: int,evolved: bool = false) -> Dictionary:
	return {"id":id,"team":team,"pieceType":type,"moveProfile":PROFILES[type],"evolutionProfile":"royal" if type in ["king","queen"] else type,"facing":"north" if team == "player" else "south","evolutionStage":"evolved" if evolved else "base","x":x,"y":y}

func _ready() -> void:
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,8)
	add_child(margin)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation",4)
	margin.add_child(col)
	var title = Label.new()
	title.text = "LABORATORIO DE REGLAS · GODOT M2"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var top = HBoxContainer.new()
	col.add_child(top)
	mission = OptionButton.new()
	for name in ["Destrucción","Escolta","Captura","Supervivencia"]:
		mission.add_item(name)
	mission.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission.item_selected.connect(func(_i): reset_lab())
	top.add_child(mission)
	var restart = Button.new()
	restart.text = "Reiniciar"
	restart.pressed.connect(reset_lab)
	top.add_child(restart)
	var back = Button.new()
	back.text = "Volver"
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/spike.tscn"))
	top.add_child(back)
	var center = CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(center)
	var grid = GridContainer.new()
	grid.columns = 8
	center.add_child(grid)
	for i in 64:
		var cell = Button.new()
		cell.custom_minimum_size = Vector2(42,42)
		cell.pressed.connect(press_cell.bind(i))
		grid.add_child(cell)
		cells.append(cell)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	var controls = HBoxContainer.new()
	col.add_child(controls)
	capture_button = Button.new()
	capture_button.text = "Capturar"
	capture_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capture_button.pressed.connect(choose.bind("capture"))
	controls.add_child(capture_button)
	destroy_button = Button.new()
	destroy_button.text = "Destruir"
	destroy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	destroy_button.pressed.connect(choose.bind("destroy"))
	controls.add_child(destroy_button)
	reset_lab()

func reset_lab() -> void:
	var kind = ["elimination","escort-king","capture-king","survive"][mission.selected]
	var units = [piece("p-king","player","king",3,6,true),piece("p-queen","player","queen",4,6,true),piece("p-rook","player","rook",1,5),piece("p-bishop","player","bishop",5,5,true),piece("p-knight","player","knight",6,6),piece("p-pawn","player","pawn",2,4),piece("e-king","enemy","king",4,1,true),piece("e-queen","enemy","queen",3,1,true),piece("e-rook","enemy","rook",1,2,true),piece("e-bishop","enemy","bishop",5,2),piece("e-knight","enemy","knight",6,1),piece("e-pawn","enemy","pawn",2,3,true)]
	if kind == "escort-king":
		var escort = piece("mission","player","king",2,7)
		escort["missionKing"] = true
		units.append(escort)
	state = State.new({"id":"godot-rules-lab","board":{"size":8},"rules":{"victory":kind,"targetRow":0,"surviveRounds":20,"encroachmentStartAction":10},"units":units,"boardElements":[{"x":3,"y":3,"blocking":true},{"x":4,"y":4,"blocking":true}]},123)
	selected = null
	pending = []
	message = "Juega ambos bandos. R rey · D reina · T torre · A alfil · C caballo · P peón."
	EngineRules.resolve(state)
	refresh()

func press_cell(i: int) -> void:
	if state.finished:
		return
	var x = i % 8
	var y = int(i / 8.0)
	var unit = state.active_at(x,y)
	if selected != null:
		var choices = []
		for a in Moves.legal_actions(state):
			if a.unitId == selected and a.x == x and a.y == y:
				choices.append(a)
		if choices.size() > 1:
			pending = choices
			message = "Elige capturar o destruir."
			refresh()
			return
		if choices.size() == 1:
			execute(choices[0])
			return
	pending = []
	selected = unit.id if unit != null and unit.team == state.currentTurn else null
	refresh()

func choose(kind: String) -> void:
	for a in pending:
		if a.kind == kind:
			execute(a)
			return

func execute(action: Dictionary) -> void:
	var result = EngineRules.play(state,action)
	if result == null:
		return
	selected = null
	pending = []
	message = "Acción: "+action.kind
	if result.transition.rejected:
		message += " · escudo de torre"
	if result.lifecycle.get("skippedTeam") != null:
		message += " · turno omitido: "+result.lifecycle.skippedTeam
	refresh()

func refresh() -> void:
	var available = {}
	if selected != null:
		for a in Moves.legal_actions(state):
			if a.unitId == selected:
				available[Vector2i(a.x,a.y)] = true
	for i in cells.size():
		var x = i % 8
		var y = int(i / 8.0)
		var cell = cells[i]
		var unit = state.active_at(x,y)
		var frozen = state.prisoners_at(x,y)
		var warning = state.pendingClosure != null and state.pendingClosure.x == x and state.pendingClosure.y == y
		var color = Color("#d3c4a4") if (x+y)%2 == 0 else Color("#a89a7e")
		var label = ""
		if state.blocked(x,y):
			label = "■"
			color = Color("#65605a")
		elif unit != null:
			label = GLYPHS[unit.pieceType]
			if unit.get("evolutionStage") == "evolved":
				label += "+"
			if unit.get("missionKing",false):
				label += "*"
			color = Color("#79b58d") if unit.team == "player" else Color("#d87d77")
			if unit.id == selected:
				color = Color("#f0d26c")
		if not frozen.is_empty():
			label += "·%d" % frozen.size()
		if warning:
			color = Color("#eaa54c")
		if available.has(Vector2i(x,y)):
			label += "•"
			color = Color("#c1cf6e")
		var style = StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(3)
		cell.add_theme_stylebox_override("normal",style)
		cell.add_theme_color_override("font_color",Color("#1a1713"))
		cell.text = label
		cell.tooltip_text = "%d,%d" % [x,y]
	capture_button.disabled = pending.is_empty()
	destroy_button.disabled = pending.is_empty()
	var turn = "VERDE" if state.currentTurn == "player" else "ROJO"
	if state.finished:
		turn = "FIN: "+str(state.turnResult.winner)+" · "+state.turnResult.reason
	status.text = "%s | acción %d | rondas %d\n%s" % [turn,state.combatActionsCompleted,state.roundsElapsed,message]
