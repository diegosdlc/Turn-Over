extends Control
## Temporary manual two-sided rules laboratory, not production campaign UI.
const TableBoard = preload("res://render/table_board.gd")
var board_3d: SubViewportContainer
var zoom_out: Button
var zoom_in: Button
var zoom_label: Label
var zoom_reset: Button
var zoom_overview: Button
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const Content = preload("res://content/campaign_content.gd")
const Deploy = preload("res://core/deployment.gd")
const Campaign = preload("res://core/campaign.gd")
const LEVEL_IDS = ["tutorial-01","tutorial-02","tutorial-03","tutorial-04"]
const FACTIONS = ["green","red","yellow"]
const PROFILES = {"king":"king","queen":"queen","rook":"orthogonal","bishop":"diagonal","knight":"knight","pawn":"pawn"}

var state
var selected: Variant = null
var pending: Array = []
var status: Label
var mission: OptionButton
var capture_button: Button
var destroy_button: Button
var attack_menu: Control
var message = ""
var content = Content.new()
var content_ok = false
var mode: OptionButton
var faction: OptionButton
var deploy_hint: Label
var reserve_button: Button
var next_button: Button
var deployment_controls: HBoxContainer
var carry_label: Label
var carried: Array = []
var prior_band: Array = []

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
	title.text = "TURN OVER · MESA 3D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	content_ok = content.load_all()
	var settings = HBoxContainer.new()
	col.add_child(settings)
	mode = OptionButton.new()
	for name in ["Niveles reales (presets)","Campaña continua","Escenario libre"]:
		mode.add_item(name)
	mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(mode)
	faction = OptionButton.new()
	for name in ["Verde","Roja","Amarilla"]:
		faction.add_item(name)
	settings.add_child(faction)
	mode.item_selected.connect(func(_i): start_new())
	faction.item_selected.connect(func(_i): start_new())
	var top = HBoxContainer.new()
	col.add_child(top)
	mission = OptionButton.new()
	for name in ["Destrucción","Escolta","Captura","Supervivencia"]:
		mission.add_item(name)
	mission.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission.item_selected.connect(func(_i): start_new())
	top.add_child(mission)
	var restart = Button.new()
	restart.text = "Reiniciar"
	restart.pressed.connect(reset_lab)
	top.add_child(restart)
	deployment_controls = HBoxContainer.new()
	col.add_child(deployment_controls)
	deploy_hint = Label.new()
	deploy_hint.text = "Selecciona o arrastra una pieza"
	deploy_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deployment_controls.add_child(deploy_hint)
	reserve_button = Button.new()
	reserve_button.text = "Retirar"
	reserve_button.pressed.connect(return_reserve)
	deployment_controls.add_child(reserve_button)
	var zoom_bar := HBoxContainer.new()
	zoom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(zoom_bar)
	zoom_out = Button.new()
	zoom_out.text = "−"
	zoom_out.tooltip_text = "Alejar cámara"
	zoom_out.custom_minimum_size = Vector2(40, 36)
	zoom_bar.add_child(zoom_out)
	zoom_label = Label.new()
	zoom_label.custom_minimum_size.x = 52
	zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zoom_bar.add_child(zoom_label)
	zoom_in = Button.new()
	zoom_in.text = "+"
	zoom_in.tooltip_text = "Acercar cámara"
	zoom_in.custom_minimum_size = Vector2(40, 36)
	zoom_bar.add_child(zoom_in)
	zoom_reset = Button.new()
	zoom_reset.text = "Tablero"
	zoom_reset.tooltip_text = "Centrar cámara y restaurar zoom"
	zoom_reset.custom_minimum_size.y = 36
	zoom_bar.add_child(zoom_reset)
	zoom_overview = Button.new()
	zoom_overview.text = "Mesa"
	zoom_overview.tooltip_text = "Vista general de la mesa"
	zoom_overview.custom_minimum_size.y = 36
	zoom_bar.add_child(zoom_overview)
	board_3d = TableBoard.new()
	col.add_child(board_3d)
	zoom_out.pressed.connect(func(): board_3d.adjust_zoom(-1.0))
	zoom_in.pressed.connect(func(): board_3d.adjust_zoom(1.0))
	zoom_reset.pressed.connect(func(): board_3d.reset_view(1.0))
	zoom_overview.pressed.connect(func(): board_3d.reset_view(TableBoard.MIN_ZOOM))
	board_3d.zoom_changed.connect(update_zoom_ui)
	board_3d.camera_changed.connect(on_camera_changed)
	update_zoom_ui(1.0)
	board_3d.cell_pressed.connect(press_cell)
	board_3d.reserve_pressed.connect(select_reserve_piece)
	board_3d.deployment_drop.connect(drop_deployment_piece)
	board_3d.reserve_zone_pressed.connect(press_reserve_zone)
	board_3d.coin_pressed.connect(confirm_coin)
	board_3d.empty_table_pressed.connect(func():
		if not pending.is_empty():
			cancel_attack()
	)
	board_3d.resized.connect(on_camera_changed)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	next_button = Button.new()
	next_button.text = "Siguiente nivel"
	next_button.pressed.connect(next_level)
	col.add_child(next_button)
	carry_label = Label.new()
	carry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	carry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(carry_label)
	create_attack_menu()
	mode.select(2)
	start_new()

func create_attack_menu() -> void:
	# Two independent floating buttons. The gap stays transparent to input.
	attack_menu = Control.new()
	attack_menu.name = "AttackMenu"
	attack_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	attack_menu.z_index = 10
	add_child(attack_menu)
	attack_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capture_button = make_attack_button("Capturar","capture",Color("#327c45"))
	destroy_button = make_attack_button("Destruir","destroy",Color("#b63d39"))
	attack_menu.hide()
	board_3d.input_overlay = attack_menu

func make_attack_button(label: String,kind: String,color: Color) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(96,44)
	button.size = button.custom_minimum_size
	for visual in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color.lightened(0.10) if visual == "hover" else (color.darkened(0.16) if visual == "pressed" else color)
		style.border_color = color.darkened(0.28)
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		button.add_theme_stylebox_override(visual,style)
	for font_state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(font_state,Color.WHITE)
	button.pressed.connect(choose.bind(kind))
	attack_menu.add_child(button)
	return button

func cancel_attack() -> void:
	pending.clear()
	message = "Ataque cancelado. Selecciona un destino."
	refresh()

func on_camera_changed() -> void:
	position_attack_menu()
	call_deferred("report_table_after_layout")

func position_attack_menu() -> void:
	if attack_menu == null:
		return
	if pending.is_empty() or state == null or state.finished or state.phase != "play" or not board_3d.initialized:
		attack_menu.hide()
		return
	var action: Dictionary = pending[0]
	var index: int = int(action.y)*8+int(action.x)
	var local: Vector2 = board_3d.project_cell(index,0.40)
	var bounds: Rect2 = board_3d.get_global_rect()
	if not Rect2(Vector2.ZERO,board_3d.size).has_point(local):
		attack_menu.hide()
		return
	attack_menu.show()
	var anchor: Vector2 = bounds.position+local
	var extent: Vector2 = Vector2(96,44)
	var gap: float = clampf(board_3d.size.y / board_3d.camera.size * 0.42,14.0,32.0)
	var low: Vector2 = bounds.position+Vector2(4,4)
	var high: Vector2 = (bounds.end-extent-Vector2(4,4)).max(low)
	# Clamp the pair together, preserving their left/right order at the edge.
	var pair_width: float = extent.x*2.0+gap*2.0
	var left_x: float = clampf(anchor.x-gap-extent.x,low.x,maxf(low.x,bounds.end.x-4.0-pair_width))
	var row_y: float = clampf(anchor.y-extent.y*0.5,low.y,high.y)
	# If the figure is near the edge, move the pair below/above it to keep it clear.
	if absf(left_x+extent.x+gap-anchor.x)>gap:
		row_y = clampf(anchor.y+gap,low.y,high.y)
		if row_y < anchor.y+gap-1.0:
			row_y = clampf(anchor.y-gap-extent.y,low.y,high.y)
	capture_button.size = extent
	destroy_button.size = extent
	capture_button.global_position = Vector2(left_x,row_y)
	destroy_button.global_position = Vector2(left_x+extent.x+gap*2.0,row_y)

func update_zoom_ui(factor: float) -> void:
	zoom_label.text = "%d%%" % roundi(factor * 100.0)
	zoom_out.disabled = factor <= TableBoard.MIN_ZOOM + 0.001
	zoom_in.disabled = factor >= TableBoard.MAX_ZOOM - 0.001
	call_deferred("report_table_after_layout")

func start_new() -> void:
	carried = []
	prior_band = []
	if mode.selected == 1:
		mission.select(0)
	reset_lab()

func next_level() -> void:
	if not state.finished or state.turnResult.winner != "player" or mode.selected != 1:
		return
	var next = state.level.get("nextLevelId")
	if next == null:
		return
	carried = Campaign.next_band(state.units,state.level.id)
	prior_band = carried.duplicate(true)
	mission.select(LEVEL_IDS.find(next))
	reset_lab()

func reset_lab() -> void:
	if mode.selected == 2:
		reset_synthetic()
		return
	if not content_ok:
		status.text = "Error de CSV: "+content.error
		return
	var definition = content.build(LEVEL_IDS[mission.selected],FACTIONS[faction.selected],carried,mode.selected == 0)
	state = State.new(definition)
	selected = null
	pending = []
	message = "Despliega ambos bandos: selecciona una pieza de la mesa y una casilla, o arrástrala."
	refresh()

func reset_synthetic() -> void:
	var kind = ["elimination","escort-king","capture-king","survive"][mission.selected]
	var units = [piece("p-king","player","king",3,6,true),piece("p-queen","player","queen",4,6,true),piece("p-rook","player","rook",1,5),piece("p-bishop","player","bishop",5,5,true),piece("p-knight","player","knight",6,6),piece("p-pawn","player","pawn",2,4),piece("e-king","enemy","king",4,1,true),piece("e-queen","enemy","queen",3,1,true),piece("e-rook","enemy","rook",1,2,true),piece("e-bishop","enemy","bishop",5,2),piece("e-knight","enemy","knight",6,1),piece("e-pawn","enemy","pawn",2,3,true)]
	if kind == "escort-king":
		var escort = piece("mission","player","king",2,7)
		escort["missionKing"] = true
		units.append(escort)
	state = State.new({"id":"godot-rules-lab","board":{"size":8},"rules":{"victory":kind,"targetRow":0,"surviveRounds":20,"encroachmentStartAction":10},"units":units,"boardElements":[{"x":3,"y":3,"blocking":true},{"x":4,"y":4,"blocking":true}]},123)
	selected = null
	pending = []
	message = "Juega ambos bandos. Selecciona una pieza y una casilla."
	EngineRules.resolve(state)
	refresh()

func press_cell(i: int) -> void:
	if state.finished:
		return
	if not pending.is_empty():
		cancel_attack()
		return
	var x = i % 8
	var y = int(i / 8.0)
	var unit = state.active_at(x,y)
	if state.phase == "deployment":
		var chosen = state.unit_by_id(selected)
		if deployment_editable(chosen) and Deploy.place(state,chosen,x,y):
			message = "Pieza colocada. Puedes recolocarla hasta confirmar."
			selected = null
			state.selectedId = null
		elif deployment_editable(unit):
			selected = unit.id
			state.selectedId = selected
		else:
			message = "Casilla o pieza no disponible para esta oleada."
		refresh()
		return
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

func enemy_wave_ids() -> Array:
	return Deploy.enemy_plan(state).waves[state.deploymentRound-1]

func deployment_editable(u: Variant, wave_ids: Variant = null) -> bool:
	if state == null or state.phase != "deployment" or u == null or u.get("missionKing",false) or u.get("captured",false) or u.get("destroyed",false):
		return false
	if u.team != state.deploymentTurn or Deploy.committed(state,u):
		return false
	if u.team == "enemy":
		var ids: Array = enemy_wave_ids() if wave_ids == null else wave_ids
		if not ids.has(u.id):
			return false
	return Deploy.affordable(state,u)

func deployment_visual_info() -> Dictionary:
	var result := {}
	if state.phase != "deployment":
		return result
	var ids: Array = enemy_wave_ids() if state.deploymentTurn == "enemy" else []
	for u in state.units:
		result[u.id] = {"editable":deployment_editable(u,ids),"cost":Deploy.cost(state,u)}
	return result

func select_reserve_piece(id: String) -> void:
	var u = state.unit_by_id(id)
	if not deployment_editable(u) or not u.inReserve:
		message = "Pieza no disponible en esta oleada o sin puntos suficientes."
		refresh()
		return
	selected = null if selected == id else id
	state.selectedId = selected
	message = "Selecciona una casilla válida." if selected != null else "Selecciona una pieza."
	refresh()

func press_reserve_zone(team: String) -> void:
	var u = state.unit_by_id(selected)
	if deployment_editable(u) and not u.inReserve and u.team == team:
		return_reserve()
	elif u != null and u.inReserve and u.team == team:
		selected = null
		state.selectedId = null
		refresh()

func drop_deployment_piece(id: String,index: int,reserve_team: String) -> void:
	var u = state.unit_by_id(id)
	if not deployment_editable(u):
		return
	if index >= 0 and index < state.size()*state.size() and Deploy.place(state,u,index%8,floori(float(index)/8.0)):
		selected = null
		state.selectedId = null
		message = "Pieza colocada. Puedes recolocarla hasta confirmar."
	elif reserve_team == u.team and not u.inReserve and Deploy.reserve(state,u,true):
		selected = null
		state.selectedId = null
		message = "Pieza retirada; puntos devueltos."
	else:
		message = "Destino no válido. La pieza vuelve a su posición."
	refresh()

func return_reserve() -> void:
	if deployment_editable(state.unit_by_id(selected)) and Deploy.reserve(state,state.unit_by_id(selected),true):
		selected = null
		state.selectedId = null
		message = "Pieza retirada; puntos devueltos."
		refresh()

func enemy_wave_ready() -> bool:
	for id in enemy_wave_ids():
		var u = state.unit_by_id(id)
		if u.inReserve:
			return false
	return true

func can_confirm_wave() -> bool:
	if state == null or state.phase != "deployment" or state.finished:
		return false
	return enemy_wave_ready() if state.deploymentTurn == "enemy" else Deploy.can_finish(state)

func confirm_coin() -> void:
	if state == null or state.phase != "deployment":
		return
	if not can_confirm_wave():
		message = "Completa el despliegue o deselecciona la pieza antes de confirmar."
		refresh()
		return
	finish_wave()

func finish_wave() -> void:
	if state.phase != "deployment":
		return
	if state.deploymentTurn == "enemy":
		if not enemy_wave_ready():
			return
		Deploy.finish_enemy(state)
	elif state.deploymentRound < 3:
		if not Deploy.can_finish(state):
			return
		Deploy.advance(state)
	else:
		if not Deploy.begin(state):
			return
		EngineRules.resolve(state)
	selected = null
	state.selectedId = null
	message = "Combate: selecciona una pieza y su destino." if state.phase == "play" else "Nueva oleada."
	refresh()

func update_deployment_ui() -> void:
	var deploying = state.phase == "deployment"
	deployment_controls.visible = deploying
	var ready := can_confirm_wave()
	board_3d.set_coin_confirmable(ready)
	next_button.visible = mode.selected == 1 and state.finished and state.turnResult != null and state.turnResult.winner == "player" and state.level.get("nextLevelId") != null
	carry_label.text = ""
	if mode.selected == 1 and not prior_band.is_empty():
		var names = []
		for u in prior_band:
			names.append(u.pieceType+("+" if u.evolutionStage == "evolved" else ""))
		carry_label.text = "Banda heredada: "+", ".join(names)
	if state.finished and mode.selected == 1 and state.turnResult.winner == "player" and state.level.get("nextLevelId") == null:
		carry_label.text = "Campaña completada."
	if not deploying:
		return
	var chosen = state.unit_by_id(selected)
	reserve_button.disabled = not deployment_editable(chosen) or chosen.inReserve
	var action := "iniciar combate" if state.deploymentRound == 3 and state.deploymentTurn == "player" else "confirmar oleada"
	deploy_hint.text = "Toca la moneda para "+action if ready else "Selecciona o arrastra una pieza · moneda pendiente"

func choose(kind: String) -> void:
	for a in pending:
		if a.kind == kind:
			execute(a)
			return

func execute(action: Dictionary) -> void:
	var result = EngineRules.play(state,action)
	if result == null:
		cancel_attack()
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
	if selected != null and state.phase == "deployment":
		var chosen = state.unit_by_id(selected)
		for y in state.size():
			for x in state.size():
				if deployment_editable(chosen) and Deploy.can_place(state,chosen,x,y):
					available[Vector2i(x,y)] = true
	elif selected != null:
		for a in Moves.legal_actions(state):
			if a.unitId == selected:
				available[Vector2i(a.x,a.y)] = true
	board_3d.sync(state,selected,available,deployment_visual_info())
	position_attack_menu()
	var turn = "JUGADOR" if state.currentTurn == "player" else "RIVAL"
	if state.finished:
		turn = "FIN: "+str(state.turnResult.winner)+" · "+state.turnResult.reason
	status.text = "%s | acción %d | rondas %d\n%s" % [turn,state.combatActionsCompleted,state.roundsElapsed,message]
	if state.rules().get("victory") == "survive" and state.phase == "play":
		status.text += " · quedan %d rondas" % max(0,state.rules().get("surviveRounds",20)-state.roundsElapsed)
	if state.phase == "deployment":
		var team = state.deploymentTurn
		status.text = "Oleada %d/3 · %s · %.2f/%.2f pts esta oleada · jugador %.2f/%.2f pts total\n%s" % [state.deploymentRound,"RIVAL" if team == "enemy" else "JUGADOR",Deploy.spent(state,team,true),Deploy.quota(state,team),Deploy.spent(state,"player"),Deploy.limit(state),message]
	var selected_piece = state.unit_by_id(selected)
	if state.phase == "deployment" and selected_piece != null:
		status.text += " · %s: %.2f pts" % [selected_piece.name,Deploy.cost(state,selected_piece)]
	update_deployment_ui()
	call_deferred("report_table_after_layout")

# Read-only browser diagnostics used by smoke tests; input still goes through
# the actual canvas, selection and shared engine, never an injected action.
func report_table_after_layout() -> void:
	if not OS.has_feature("web"):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		report_table_web()

func report_table_web() -> void:
	if not OS.has_feature("web") or board_3d == null or not board_3d.initialized or state == null or board_3d.size.x <= 0 or board_3d.size.y <= 0:
		return
	var points = []
	for i in 64:
		var u = state.active_at(i%8,floori(float(i)/8.0))
		var height = 0.40 if u != null else 0.0
		var p = board_3d.get_global_rect().position+board_3d.project_cell(i,height)
		points.append([p.x,p.y])
	var viewport_size = get_viewport().get_visible_rect().size
	var overview := zoom_overview.get_global_rect().get_center()
	var reset := zoom_reset.get_global_rect().get_center()
	var bounds := board_3d.get_global_rect()
	var pan: Vector2 = board_3d.pan_offset
	var attack_points := {}
	if attack_menu.visible:
		for button in [capture_button,destroy_button]:
			var center: Vector2 = button.get_global_rect().get_center()
			attack_points[button.text] = [center.x,center.y]
	var data = {"attack_menu":attack_menu.visible,"attack_points":attack_points,"board_rect":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],"pan":[pan.x,pan.y],"zoom":board_3d.zoom_factor,"zoom_overview":[overview.x,overview.y],"zoom_reset":[reset.x,reset.y],"ready":true,"width":viewport_size.x,"height":viewport_size.y,"points":points,"selected":selected,"actions":state.combatActionsCompleted,"turn":state.currentTurn,"phase":state.phase,"pieces":board_3d.piece_nodes.size()}
	var reserves := {}
	for id in board_3d.reserve_positions:
		var point: Vector2 = bounds.position+board_3d.project_reserve(id)
		reserves[id] = {"point":[point.x,point.y],"editable":board_3d.deployment_info.get(id,{}).get("editable",false)}
	data["reserves"] = reserves
	var coin_point: Vector2 = bounds.position+board_3d.project_coin()
	data["coin"] = {"point":[coin_point.x,coin_point.y],"confirmable":board_3d.turn_coin.confirmable,"motion":board_3d.turn_coin.motion}
	data["deployment_turn"] = state.deploymentTurn
	data["deployment_round"] = state.deploymentRound
	JavaScriptBridge.eval("window.turnOverTableLab = "+JSON.stringify(data),true)
