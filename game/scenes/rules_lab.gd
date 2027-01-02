extends Control
## Campaign controller. Manual two-sided input is restricted to QA fixtures.
const TableBoard = preload("res://render/table_board.gd")
var board_3d: SubViewportContainer
var notebook_button: Button
const Powers = preload("res://core/faction_powers.gd")
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const Content = preload("res://content/campaign_content.gd")
const Deploy = preload("res://core/deployment.gd")
const Campaign = preload("res://core/campaign.gd")
const Session = preload("res://systems/session_store.gd")
const Preferences = preload("res://systems/player_preferences.gd")
const AI = preload("res://core/ai_opponent.gd")
const EnemyDeploy = preload("res://core/enemy_deployment.gd")
@export var skip_start_menu := false
@export var manual_opponent := false
var ai_busy := false
var ai_generation := 0
var ai_difficulty := "normal"
var ai_failed_state = null
var save_path := Session.PATH
var preferences_path := Preferences.PATH
var faction_powers_enabled := true
var editor_mode := false
var qa_fixture := false
var qa_ai_fixture := false
var hud: Array[Control] = []
var menu_save: Dictionary = {}
const SYNTHETIC_VICTORIES = ["elimination","escort-king","capture-king","survive","protect-neutral","capture-flags"]
const OBJECTIVE_LABELS = ["Destrucción","Escolta","Captura","Supervivencia","Escoltar rey neutral","Capturar banderas"]
const FACTIONS = ["green","red","yellow"]
const PROFILES = {"king":"king","queen":"queen","rook":"orthogonal","bishop":"diagonal","knight":"knight","pawn":"pawn"}

var state
var selected: Variant = null
var placing_power := false
var pending: Array = []
var status: Label
var mission: OptionButton
var capture_button: Button
var destroy_button: Button
var attack_menu: Control
var message = ""
var content = Content.new()
var content_ok = false
var faction: OptionButton
var phase_notice := preload("res://render/phase_notice.gd").new()
var victory := preload("res://render/victory_overlay.gd").new()
var victory_state = null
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
	editor_mode = OS.has_feature("web") and JavaScriptBridge.eval("window.turnOverEditor === true",true)
	if editor_mode:
		content = preload("res://content/editor_content.gd").new()
		var raw = JavaScriptBridge.eval("window.turnOverDraft || ''",true)
		content_ok = content.read_draft(raw)
	else:
		content_ok = content.load_all()
	var settings = HBoxContainer.new()
	col.add_child(settings)
	faction = OptionButton.new()
	for name in ["Verde","Roja","Amarilla"]:
		faction.add_item(name)
	settings.add_child(faction)
	faction.item_selected.connect(func(_i): start_new())
	var top = HBoxContainer.new()
	col.add_child(top)
	mission = OptionButton.new()
	# Campaign items follow validated links, not CSV row order or objective type.
	# A dedicated path keeps the playable lab separate from the campaign.
	var in_lab: bool = bool(JavaScriptBridge.eval("['lab','index.html'].includes(window.location.pathname.split('/').filter(Boolean).slice(-1)[0]) && window.location.pathname.split('/').filter(Boolean).slice(-2).includes('lab')")) if OS.has_feature("web") else false
	var qa = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('qa')") if OS.has_feature("web") else null
	qa_ai_fixture = editor_mode or in_lab or qa == "ai"
	qa_fixture = qa_ai_fixture or qa == "synthetic"
	# Synthetic test fixtures may choose a starting faction without automating the selector.
	if qa == "synthetic":
		var test_faction = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('faction')")
		if test_faction in FACTIONS:
			faction.select(FACTIONS.find(test_faction))
	faction.visible = skip_start_menu or qa_fixture
	if qa_fixture and not editor_mode:
		for label in OBJECTIVE_LABELS:
			mission.add_item(label)
	else:
		for id in content.campaign_ids:
			mission.add_item(content.levels[id].name)
	if in_lab:
		mission.select(4) # Start with the newly authored neutral-king scenario.
	mission.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission.item_selected.connect(func(_i): start_new())
	top.add_child(mission)
	var restart = Button.new()
	restart.text = "Reiniciar"
	restart.pressed.connect(reset_lab)
	top.add_child(restart)
	notebook_button = Button.new()
	notebook_button.text = "Libro"
	notebook_button.custom_minimum_size = Vector2(90,36)
	settings.add_child(notebook_button)
	board_3d = TableBoard.new()
	col.add_child(board_3d)
	board_3d.book.difficulty_changed.connect(change_difficulty)
	faction_powers_enabled = Preferences.powers_enabled(preferences_path)
	board_3d.book.faction_powers_enabled = faction_powers_enabled
	board_3d.book.faction_powers_changed.connect(change_faction_powers)
	board_3d.book.language_changed.connect(func():
		if state != null and board_3d.survival_counter.visible:
			refresh()
	)
	board_3d.deck.lesson_read.connect(func(key: String):
		if state != null and state.level.id == Content.TRAINING and not state.training_read.has(key):
			state.training_read.append(key)
			save_progress()
	)
	board_3d.deck.open_changed.connect(func(active):
		notebook_button.disabled = active
		faction.disabled = active
		mission.disabled = active
		restart.disabled = active
		position_attack_menu()
		call_deferred("report_table_after_layout")
	)
	board_3d.budget_focus_changed.connect(func(active):
		notebook_button.disabled = active
		faction.disabled = active
		mission.disabled = active
		restart.disabled = active
		position_attack_menu()
	)
	board_3d.camera_changed.connect(on_camera_changed)
	notebook_button.pressed.connect(func(): board_3d.toggle_book())
	board_3d.book_focus_changed.connect(func(active):
		notebook_button.disabled = active
		faction.disabled = active
		mission.disabled = active
		restart.disabled = active
		if active and not pending.is_empty():
			cancel_attack()
		position_attack_menu()
	)
	board_3d.cell_pressed.connect(press_cell)
	board_3d.power_pressed.connect(press_power)
	board_3d.power_drop.connect(place_power)
	board_3d.power_drag_started.connect(func():
		if power_input_ready() and state.power.faction == "red":
			placing_power = true
			selected = null
			state.selectedId = null
			refresh()
	)
	board_3d.reserve_pressed.connect(select_reserve_piece)
	board_3d.deployment_drop.connect(drop_deployment_piece)
	board_3d.reserve_zone_pressed.connect(press_reserve_zone)
	board_3d.coin_pressed.connect(confirm_coin)
	board_3d.start_menu_pressed.connect(enter_game)
	board_3d.return_menu_pressed.connect(return_to_menu)
	board_3d.empty_table_pressed.connect(func():
		if placing_power:
			placing_power = false
			refresh()
		if not pending.is_empty():
			cancel_attack()
	)
	board_3d.resized.connect(on_camera_changed)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	carry_label = Label.new()
	carry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	carry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(carry_label)
	create_attack_menu()
	add_child(phase_notice)
	add_child(victory)
	victory.continued.connect(continue_victory)
	# Synthetic combat remains an explicit QA fixture, not a game mode.
	hud.assign([settings,top,status,carry_label])
	if editor_mode:
		settings.hide()
		top.hide()
		if not content_ok:
			status.text = content.error
			JavaScriptBridge.eval("window.turnOverEditorError = "+JSON.stringify(content.error),true)
			return
		faction.select(FACTIONS.find(content.player_faction))
		start_new()
	elif qa in ["survival","survival-deployment"] and content_ok:
		save_path = "user://turn-over-survival-qa.save"
		start_survival_fixture(qa == "survival")
	elif qa_fixture:
		reset_synthetic()
	elif skip_start_menu:
		start_new()
	else:
		for control in hud:
			control.hide()
		menu_save = Session.read(save_path)
		if not menu_save.is_empty() and not content.is_campaign_level(menu_save.level.id):
			menu_save = {}
		board_3d.show_start_menu(not menu_save.is_empty())
		call_deferred("report_table_after_layout")

# Only isolate the save and starting position. Both entry points use the
# campaign opponent, including after a restart or a mission change.
func start_survival_fixture(last_round: bool) -> void:
	board_3d.set_return_available(true)
	for id in content.campaign_ids:
		if content.levels[id].victory != "survive":
			continue
		mission.select(content.campaign_ids.find(id))
		if not last_round:
			start_new()
			return
		var level: Dictionary = content.build(id,FACTIONS[0])
		level.erase("deployment")
		level.boardElements = []
		level.units = [piece("p-king","player","king",2,6),piece("e-king","enemy","king",6,1)]
		state = State.new(level,123)
		state.roundsElapsed = int(state.rules().surviveRounds)-1
		refresh()
		return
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
	if board_3d.card_is_open() or is_instance_valid(board_3d.focused_budget) or board_3d.book_focused or board_3d.book_transition or pending.is_empty() or state == null or state.finished or state.phase != "play" or not board_3d.initialized:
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
	capture_button.visible = pending.any(func(a): return a.kind == "capture")
	destroy_button.visible = pending.any(func(a): return a.kind in ["destroy","destroy-obstacle"])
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
	destroy_button.global_position = Vector2(left_x+extent.x+gap*2.0,row_y) if capture_button.visible else Vector2(clampf(anchor.x+gap,low.x,high.x),row_y)

func enter_game(action: String) -> void:
	if board_3d.picker != null:
		return
	if not board_3d.start_menu or board_3d.book_transition or board_3d.book_focused or not content_ok:
		return
	if action == "load" and menu_save.is_empty():
		return
	if action not in ["new","load"]:
		return
	board_3d.sfx.play_event("menu_coin")
	if action == "new":
		board_3d.open_bands(content,FACTIONS)
		var choice: int = await board_3d.picker.finished
		if choice < 0:
			board_3d.return_from_bands()
			return
		board_3d.sfx.play_event("faction_select")
		faction.select(choice)
	for control in hud:
		control.show()
	if action == "load":
		var saved := menu_save
		invalidate_ai()
		var saved_level: Dictionary = saved.level.duplicate(true)
		# Preserve the encounter snapshot, but resolve progression from the current catalogue.
		saved_level["nextLevelId"] = content.next_campaign_level(saved_level.id)
		# Pre-AI save files retain their complete original board, but acquire the canonical AI config.
		if not saved_level.has("ai"):
			saved_level["ai"] = content.ai_config(saved_level.id)
		ai_difficulty = str(saved_level.get("difficulty","normal"))
		if not AI.DIFFICULTIES.has(ai_difficulty):
			ai_difficulty = "normal"
		saved_level["difficulty"] = ai_difficulty
		board_3d.book.set_difficulty(ai_difficulty)
		state = State.new(saved_level,saved.match_seed)
		state.restore(saved.snapshot)
		Session.restore_power(state,saved)
		state.training_read = saved.get("training_read",[]).duplicate()
		state.deploymentMode = saved.deployment.mode
		state.deploymentRound = saved.deployment.round
		state.deploymentTurn = saved.deployment.turn
		# Older saves opened each wave with the rival. Keep any placements
		# already paid for and let the player finish the current round.
		if state.phase == "deployment" and not saved_level.deployment.has("firstTeam"):
			state.deploymentTurn = "player"
			state.level.deployment["firstTeam"] = "player"
		state.deploymentCommittedIds = saved.deployment.committed
		state.initialEnemyDeploymentIds = saved.deployment.initial_enemy
		state.deploymentWaveSpent = saved.deployment.get("wave_spent",{"player":[null,null,null],"enemy":[null,null,null]}).duplicate(true)
		state.selectedId = null
		carried = saved.carried
		prior_band = saved.prior_band
		mission.select(content.campaign_ids.find(saved.level.id))
		faction.select(saved.faction)
		selected = null
		pending = []
		message = ""
		prepare_tutorial_deck()
		refresh()
	else:
		mission.select(0)
		start_new()
	await board_3d.leave_start_menu(state.phase == "deployment")
	if action == "load":
		show_contextual_lesson()

func return_to_menu() -> void:
	if board_3d.start_menu or not board_3d.return_enabled() or state == null or qa_fixture or skip_start_menu:
		return
	# Persist the authoritative state before leaving; do not abandon it on failure.
	if not Session.write(state,carried,prior_band,faction.selected,save_path):
		status.text += " · "+board_3d.book.tr_book("book.start.save_error")
		return
	var saved := Session.read(save_path)
	if saved.is_empty():
		status.text += " · "+board_3d.book.tr_book("book.start.save_error")
		return
	menu_save = saved
	selected = null
	pending.clear()
	state.selectedId = null
	message = ""
	attack_menu.hide()
	invalidate_ai()
	state = null
	victory_state = null
	for control in hud:
		control.hide()
	board_3d.audio.set_menu()
	board_3d.return_to_start_menu(true)

func start_new() -> void:
	carried = []
	prior_band = []
	reset_lab()

func update_victory() -> void:
	if editor_mode or victory_state == state:
		return
	if victory_state != null:
		victory.dismiss()
		board_3d.set_process_input(not phase_notice.visible)
		victory_state = null
	if not state.finished or state.turnResult == null or state.turnResult.winner != "player" or not content.is_campaign_level(state.level.id):
		return
	var won = state
	victory_state = won
	# Loading a won save can start a camera move immediately after refresh.
	await get_tree().process_frame
	while state == won and (board_3d.book_transition or board_3d.is_animating() or board_3d.book_focused or board_3d.card_is_open() or is_instance_valid(board_3d.focused_budget) or board_3d.survival_counter.rolling()):
		await get_tree().process_frame
	if state != won or board_3d.start_menu:
		return
	var next = content.next_campaign_level(won.level.id)
	var row: Dictionary = content.levels[next if next != null else won.level.id]
	var book = board_3d.book
	var display_name: String = book.tr_book(row.name_key) if book.texts.has(row.name_key) else row.name
	# Touch gestures are otherwise intercepted by the table before GUI input.
	board_3d.set_process_input(false)
	board_3d.touches.clear()
	board_3d.mouse_button = 0
	board_3d.clear_piece_drag()
	var focus = get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	victory.present(book,display_name,next != null)
	await victory.motion.finished
	report_table_web()

func continue_victory() -> void:
	board_3d.set_process_input(true)
	if state == null or state != victory_state:
		return
	if content.next_campaign_level(state.level.id) != null:
		next_level()
	elif not skip_start_menu and not qa_fixture:
		# Use the normal return path so the completed campaign remains saved.
		await board_3d.toggle_book()
		return_to_menu()

func next_level() -> void:
	if state == null or not state.finished or state.turnResult == null or state.turnResult.winner != "player" or not content.is_campaign_level(state.level.get("id")):
		return
	var next = content.next_campaign_level(state.level.get("id"))
	if next == null:
		return
	# Sparring does not cost, promote or recruit campaign pieces.
	carried = [] if state.level.id == Content.TRAINING else Campaign.next_band(state.units,state.level.id)
	prior_band = carried.duplicate(true)
	mission.select(content.campaign_ids.find(next))
	reset_lab()

func reset_lab() -> void:
	if not content_ok:
		status.text = "Error de CSV: "+content.error
		return
	if qa_fixture and not editor_mode:
		reset_synthetic()
		return
	if mission.selected < 0 or mission.selected >= content.campaign_ids.size():
		return
	var definition = content.build(content.campaign_ids[mission.selected],FACTIONS[faction.selected],carried,editor_mode)
	invalidate_ai()
	definition["difficulty"] = ai_difficulty
	state = State.new(definition)
	prepare_tutorial_deck()
	selected = null
	pending = []
	message = ""
	announce_phase()
	refresh()

func announce_phase() -> void:
	var encounter = state
	phase_notice.sheet.hide()
	phase_notice.show()
	board_3d.set_process_input(false)
	board_3d.touches.clear()
	board_3d.mouse_button = 0
	board_3d.clear_piece_drag()
	var focus = get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()
	# Wait for the camera, the last piece and the coin to settle first.
	await get_tree().process_frame
	while state == encounter and (board_3d.start_menu or board_3d.book_transition or board_3d.is_animating() or board_3d.turn_coin.motion != "rest" or board_3d.deck.entering):
		await get_tree().process_frame
	if state != encounter:
		return
	var book = board_3d.book
	var deploy: bool = state.phase == "deployment"
	var title: String = book.tr_book("manual.deployment" if deploy else "ui.phase.play")
	var detail: String = book.tr_book("ui.phase.deploy_first" if deploy else "ui.turn."+state.currentTurn)
	call_deferred("report_table_after_layout")
	await phase_notice.present(title,detail)
	if state != encounter:
		return
	phase_notice.hide()
	board_3d.set_process_input(true)
	show_contextual_lesson()
	call_deferred("report_table_after_layout")

const LESSON_TITLES := {
	"area":"deck.training",
	"budget":"notebook.rules.deploy.title",
	"movement":"notebook.rules.movement.title",
	"capture":"notebook.rules.capture.title",
	"obstacles":"deck.obstacles"
}

func lesson(key: String) -> Dictionary:
	return {"title":LESSON_TITLES[key],"body":"deck.tutorial."+key,"lesson":key}

func next_lesson() -> String:
	if state.finished or state.level.id != Content.TRAINING:
		return ""
	if state.phase == "deployment":
		if not state.training_read.has("area"):
			return "area"
		if not state.training_read.has("budget") and not Deploy.placed(state,"player").is_empty():
			return "budget"
	elif not state.training_read.has("movement"):
		return "movement"
	elif state.pendingClosure != null and not state.training_read.has("obstacles"):
		return "obstacles"
	elif state.currentTurn == "player" and not pending.is_empty() and not state.training_read.has("capture"):
		return "capture"
	return ""

func prepare_tutorial_deck() -> void:
	var id: String = state.level.id
	var deck = board_3d.deck
	var rules: Dictionary = state.rules()
	if id == Content.TRAINING:
		var cards := []
		for key in state.training_read:
			if LESSON_TITLES.has(key):
				cards.append(lesson(key))
		var read_count := cards.size()
		var key := next_lesson()
		if not key.is_empty():
			cards.append(lesson(key))
		deck.set_cards(cards,{"quota":str(int(Deploy.quota(state,"player")))},read_count)
	else:
		var welcome_key = "deck.welcome."+id.replace("-","_")
		if not board_3d.book.texts.has(welcome_key):
			welcome_key = "deck.objective."+str(rules.victory)
		if editor_mode and not content.briefing.is_empty():
			welcome_key = "editor.custom"
			board_3d.book.texts[welcome_key] = {"es":content.briefing,"en":content.briefing}
		deck.set_cards([{"title":"ui.welcome.eyebrow","body":welcome_key}],{"row":str(int(rules.get("targetRow",0))+1),"rounds":str(rules.get("surviveRounds",20))})
	deck.visible = not board_3d.start_menu and not deck.cards.is_empty()
	if deck.visible:
		deck.play_entry()

func show_contextual_lesson() -> void:
	var deck = board_3d.deck
	if phase_notice.visible or board_3d.start_menu or board_3d.card_is_open() or deck.entering or deck.entry_pending:
		return
	var key := next_lesson()
	if key.is_empty():
		return
	if deck.pending_cards.is_empty():
		deck.add_message(lesson(key))
		deck.layout_piles()
	deck.open_card()

func reset_synthetic() -> void:
	phase_notice.hide()
	board_3d.set_process_input(true)
	board_3d.deck.clear_cards()
	var kind = SYNTHETIC_VICTORIES[mission.selected]
	var units = [piece("p-king","player","king",3,6,true),piece("p-queen","player","queen",4,6,true),piece("p-rook","player","rook",1,5),piece("p-bishop","player","bishop",5,5,true),piece("p-knight","player","knight",6,6),piece("p-pawn","player","pawn",2,4),piece("e-king","enemy","king",4,1,true),piece("e-queen","enemy","queen",3,1,true),piece("e-rook","enemy","rook",1,2,true),piece("e-bishop","enemy","bishop",5,2),piece("e-knight","enemy","knight",6,1),piece("e-pawn","enemy","pawn",2,3,true)]
	if kind == "escort-king":
		var escort = piece("mission","player","king",2,7)
		escort["missionKing"] = true
		units.append(escort)
	if kind == "protect-neutral":
		# A focused escort puzzle: the rival bishop is a threat to manage,
		# but the initial position does not force an immediate loss.
		units = units.filter(func(u): return u.team == "player" or u.id in ["e-king","e-bishop"])
		for rival in units:
			if rival.id == "e-king":
				rival.x = 0
				rival.y = 0
		var neutral = piece("neutral-target","neutral","king",3,5)
		neutral.merge({"faction":"neutral","evolutionProfile":null,"evolutionStage":null,"neutralGoal":{"kind":"reach","x":7,"y":0}},true)
		units.append(neutral)
	elif kind == "capture-flags":
		for f in [Vector2i(1,3),Vector2i(3,4),Vector2i(6,4)]:
			units.append({"id":"flag-%d-%d" % [f.x,f.y],"team":"neutral","faction":"neutral","pieceType":"flag","moveProfile":"none","facing":"north","x":f.x,"y":f.y})
	for u in units:
		if u.team == "player":
			u["faction"] = FACTIONS[faction.selected]
		elif u.team == "enemy":
			u["faction"] = "red"
	invalidate_ai()
	state = State.new({"id":"godot-rules-lab","teams":{"player":FACTIONS[faction.selected],"enemy":"red"},"board":{"size":8},"rules":{"victory":kind,"targetRow":0,"surviveRounds":20,"encroachmentStartAction":null if kind in ["protect-neutral","capture-flags"] else 10,"neutralId":"neutral-target","flagGoals":{"player":[{"x":0,"y":7},{"x":1,"y":7}],"enemy":[{"x":6,"y":0},{"x":7,"y":0}]} if kind == "capture-flags" else {}},"units":units,"boardElements":[{"x":3,"y":3,"blocking":true},{"x":4,"y":4,"blocking":true,"destructible":kind in ["protect-neutral","capture-flags"]}]},123)
	selected = null
	pending = []
	message = ""
	if qa_ai_fixture:
		# This is a QA fixture; use a campaign profile with the same objective.
		for id in content.campaign_ids:
			if content.levels[id].victory == kind:
				state.level["ai"] = content.ai_config(id)
				break
		if not state.level.has("ai") and not content.campaign_ids.is_empty():
			state.level["ai"] = content.ai_config(content.campaign_ids[0])
	EngineRules.resolve(state)
	refresh()

func press_cell(i: int) -> void:
	if state == null or state.finished or automatic_enemy_turn():
		return
	if not pending.is_empty():
		cancel_attack()
		return
	var x = i % 8
	var y = int(i / 8.0)
	if placing_power:
		place_power(i)
		return
	var unit = state.active_at(x,y)
	if state.phase == "deployment":
		var chosen = state.unit_by_id(selected)
		if deployment_editable(chosen) and Deploy.place(state,chosen,x,y):
			message = ""
			selected = null
			state.selectedId = null
		elif deployment_editable(unit):
			selected = unit.id
			state.selectedId = selected
		else:
			board_3d.sfx.play_event("invalid")
			message = "Casilla o pieza no disponible para esta oleada."
		refresh()
		return
	if selected != null:
		var choices = []
		for a in Moves.legal_actions(state):
			if a.unitId == selected and a.x == x and a.y == y:
				choices.append(a)
		if choices.size() > 1 or (choices.size() == 1 and choices[0].kind in ["destroy-obstacle","capture"]):
			pending = choices
			message = "Elige capturar o destruir." if choices.size() > 1 else ("Capturar bandera." if choices[0].kind == "capture" else "Destruir obstáculo.")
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
	if u.team != state.deploymentTurn or Deploy.committed(state,u) or (u.team == "enemy" and auto_enabled()):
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
		if u.team == "neutral":
			continue
		result[u.id] = {"editable":deployment_editable(u,ids),"cost":Deploy.cost(state,u)}
	return result

func select_reserve_piece(id: String) -> void:
	if state == null or automatic_enemy_turn():
		return
	var u = state.unit_by_id(id)
	if not deployment_editable(u) or not u.inReserve:
		message = "Pieza no disponible en esta oleada o sin puntos suficientes."
		refresh()
		return
	selected = null if selected == id else id
	state.selectedId = selected
	message = ""
	refresh()

func press_reserve_zone(team: String) -> void:
	if state == null or automatic_enemy_turn():
		return
	var u = state.unit_by_id(selected)
	if deployment_editable(u) and not u.inReserve and u.team == team:
		return_reserve()
	elif u != null and u.inReserve and u.team == team:
		selected = null
		state.selectedId = null
		refresh()

func drop_deployment_piece(id: String,index: int,reserve_team: String) -> void:
	if state == null or automatic_enemy_turn():
		return
	var u = state.unit_by_id(id)
	if not deployment_editable(u):
		return
	if index >= 0 and index < state.size()*state.size() and Deploy.place(state,u,index%8,floori(float(index)/8.0)):
		selected = null
		state.selectedId = null
		message = ""
	elif reserve_team == u.team and not u.inReserve and Deploy.reserve(state,u,true):
		selected = null
		state.selectedId = null
		message = ""
	else:
		board_3d.sfx.play_event("invalid")
		message = "Destino no válido. La pieza vuelve a su posición."
	refresh()

func return_reserve() -> void:
	if state == null or automatic_enemy_turn():
		return
	if deployment_editable(state.unit_by_id(selected)) and Deploy.reserve(state,state.unit_by_id(selected),true):
		selected = null
		state.selectedId = null
		message = ""
		refresh()

func can_confirm_wave() -> bool:
	if state == null or state.phase != "deployment" or state.finished or automatic_enemy_turn():
		return false
	return Deploy.enemy_ready(state) if state.deploymentTurn == "enemy" else Deploy.can_finish(state)

func confirm_coin() -> void:
	if phase_notice.visible or board_3d.card_is_open() or state == null or state.phase != "deployment" or automatic_enemy_turn():
		return
	if not can_confirm_wave():
		message = "Completa el despliegue o deselecciona la pieza antes de confirmar."
		refresh()
		return
	finish_wave()

func finish_wave() -> bool:
	var accepted: bool = Deploy.finish_enemy(state) if state.deploymentTurn == "enemy" else Deploy.advance(state)
	if not accepted:
		return false
	selected = null
	state.selectedId = null
	message = ""
	if state.phase == "play":
		EngineRules.resolve(state)
		if not state.finished:
			announce_phase()
	refresh()
	return true

func update_deployment_ui() -> void:
	board_3d.set_coin_confirmable(can_confirm_wave())
	update_victory()
	carry_label.text = ""
	if not prior_band.is_empty():
		var names = []
		for u in prior_band:
			names.append(u.pieceType+("+" if u.evolutionStage == "evolved" else ""))
		carry_label.text = "Banda heredada: "+", ".join(names)
	if not editor_mode and state.finished and state.turnResult != null and state.turnResult.winner == "player" and content.is_campaign_level(state.level.id) and content.next_campaign_level(state.level.id) == null:
		carry_label.text = board_3d.book.tr_book("ui.result.campaign_complete")

func choose(kind: String) -> void:
	if board_3d.card_is_open() or is_instance_valid(board_3d.focused_budget) or automatic_enemy_turn():
		return
	for a in pending:
		if a.kind == kind or (kind == "destroy" and a.kind == "destroy-obstacle"):
			execute(a)
			return

func auto_enabled() -> bool:
	return not manual_opponent and (not qa_fixture or qa_ai_fixture) and not skip_start_menu and state != null and state.level.has("ai")

func automatic_enemy_turn() -> bool:
	if not auto_enabled() or state.finished:
		return false
	return state.deploymentTurn == "enemy" if state.phase == "deployment" else state.currentTurn == "enemy"

func invalidate_ai() -> void:
	ai_generation += 1
	ai_failed_state = null
	if is_instance_valid(board_3d):
		board_3d.set_ai_thinking(false)

func change_difficulty(value: String) -> void:
	if not AI.DIFFICULTIES.has(value):
		return
	ai_difficulty = value
	invalidate_ai()
	if state != null:
		state.level["difficulty"] = value
		refresh()

func change_faction_powers(enabled: bool) -> void:
	if faction_powers_enabled == enabled:
		return
	faction_powers_enabled = enabled
	board_3d.book.faction_powers_enabled = enabled
	Preferences.save_powers(enabled,preferences_path)
	invalidate_ai()
	if state != null:
		placing_power = false
		board_3d.clear_piece_drag()
		pending.clear()
		selected = null
		state.selectedId = null
		refresh()

func can_run_ai() -> bool:
	return not phase_notice.visible and automatic_enemy_turn() and state != ai_failed_state and board_3d.initialized and not board_3d.start_menu and not board_3d.book_focused and not board_3d.book_transition and not is_instance_valid(board_3d.focused_budget) and not board_3d.card_is_open() and not board_3d.is_animating() and board_3d.turn_coin.motion == "rest"

func _process(_delta: float) -> void:
	if not ai_busy and can_run_ai():
		run_enemy_turn()

func run_enemy_turn() -> void:
	ai_busy = true
	var current = state
	var ticket := ai_generation
	var action_count: int = current.combatActionsCompleted
	var wave: int = current.deploymentRound
	var phase: String = current.phase
	var still_valid := func():
		return is_inside_tree() and state == current and ai_generation == ticket and automatic_enemy_turn() and current.phase == phase and current.combatActionsCompleted == action_count and current.deploymentRound == wave and not board_3d.start_menu and not board_3d.book_focused and not board_3d.book_transition and not is_instance_valid(board_3d.focused_budget) and not board_3d.card_is_open()
	if phase == "deployment":
		# Placement uses the same quota and legal cells as manual deployment.
		ai_busy = false
		if not EnemyDeploy.place_wave(current) or not finish_wave():
			ai_failed_state = current
			message = "No se pudo completar el despliegue rival."
			refresh()
		return
	# Resolve immobility using the engine before asking the search for an action.
	var resolution: Dictionary = EngineRules.resolve(current)
	if resolution.status != "ready" or current.currentTurn != "enemy":
		ai_busy = false
		refresh()
		return
	var cfg := AI.effective(current.level.ai,ai_difficulty)
	board_3d.set_ai_thinking(true)
	status.text += " · "+board_3d.book.tr_book("ai.thinking")
	call_deferred("report_table_after_layout")
	var started := Time.get_ticks_msec()
	var search = AI.new()
	var action = await search.choose(current,cfg,get_tree(),still_valid)
	var left := int(cfg.get("thinkDelayMs",0)) - (Time.get_ticks_msec()-started)
	# Delay is a minimum total thinking time, not an extra delay after a slow search.
	while left > 0 and still_valid.call():
		await get_tree().process_frame
		left = int(cfg.get("thinkDelayMs",0))-(Time.get_ticks_msec()-started)
	var accept: bool = still_valid.call()
	ai_busy = false
	board_3d.set_ai_thinking(false)
	if not accept:
		if state != null and not board_3d.start_menu:
			refresh()
		return
	if action == null or not Moves.legal_actions(current).has(action):
		# A cancelled/failed computation can never invent a move.
		var legal := Moves.legal_actions(current)
		if legal.is_empty():
			EngineRules.resolve(current)
			refresh()
			return
		action = legal[0]
	execute(action)

func execute(action: Dictionary) -> void:
	var result = EngineRules.play(state,action)
	if result == null:
		board_3d.sfx.play_event("invalid")
		cancel_attack()
		return
	if action.kind == "destroy-obstacle":
		board_3d.sfx.play_event("obstacle_destroy")
	if action.kind == "royal-swap":
		board_3d.sfx.play_event("royal_swap")
	selected = null
	pending = []
	message = "Acción: "+action.kind
	if result.transition.rejected:
		board_3d.sfx.play_event("shield")
		message += " · escudo de torre"
	if result.lifecycle.get("skippedTeam") != null:
		message += " · turno omitido: "+result.lifecycle.skippedTeam
	refresh()

func refresh() -> void:
	var cancel_flight: bool = not faction_powers_enabled and state.power.remaining > 0
	Powers.set_enabled(state,faction_powers_enabled)
	if cancel_flight and state.currentTurn == "player":
		# Removing flyover can leave the player without a legal movement.
		EngineRules.resolve(state)
	if state != board_3d.last_state or not Powers.available(state) or state.power.faction != "red":
		placing_power = false
	board_3d.power_selecting = placing_power
	var available = {}
	if placing_power:
		for y in state.size():
			for x in state.size():
				if Powers.can_place(state,x,y):
					available[Vector2i(x,y)] = true
	if not placing_power and selected != null and state.phase == "deployment":
		var chosen = state.unit_by_id(selected)
		for y in state.size():
			for x in state.size():
				if deployment_editable(chosen) and Deploy.can_place(state,chosen,x,y):
					available[Vector2i(x,y)] = true
	elif not placing_power and selected != null:
		for a in Moves.legal_actions(state):
			if a.unitId == selected:
				available[Vector2i(a.x,a.y)] = true
	board_3d.sync(state,selected,available,deployment_visual_info())
	show_contextual_lesson()
	position_attack_menu()
	var turn = "JUGADOR" if state.currentTurn == "player" else "RIVAL"
	if state.finished:
		turn = board_3d.book.tr_book("ui.result.victory") if state.turnResult.winner == "player" else "FIN: "+str(state.turnResult.winner)+" · "+state.turnResult.reason
	status.text = "%s | acción %d" % [turn,state.combatActionsCompleted]
	if board_3d.survival_counter.visible:
		status.text += " | %s %d" % [board_3d.book.tr_book("ui.survival.remaining"),board_3d.survival_counter.remaining]
	else:
		status.text += " | rondas %d" % state.roundsElapsed
	if state.phase == "deployment":
		var team = state.deploymentTurn
		status.text = "Oleada %d/3 · %s · %.2f/%.2f pts esta oleada · jugador %.2f/%.2f pts total" % [state.deploymentRound,"RIVAL" if team == "enemy" else "JUGADOR",Deploy.spent(state,team,true),Deploy.quota(state,team),Deploy.spent(state,"player"),Deploy.limit(state)]
	var selected_piece = state.unit_by_id(selected)
	if state.phase == "deployment" and selected_piece != null:
		status.text += " · %s: %.2f pts" % [selected_piece.name,Deploy.cost(state,selected_piece)]
	if state.rules().get("victory") == "capture-flags":
		var tally := preload("res://core/flag_rules.gd").tally(state)
		status.text += " | Banderas: %d - %d / %d" % [tally.player,tally.enemy,tally.total]
	if not message.is_empty():
		status.text += "\n"+message
	update_deployment_ui()
	save_progress()
	call_deferred("report_table_after_layout")

func save_progress() -> void:
	if not qa_fixture and not skip_start_menu and content.is_campaign_level(state.level.get("id")):
		if not Session.write(state,carried,prior_band,faction.selected,save_path):
			status.text += " · "+board_3d.book.tr_book("book.start.save_error")

# Read-only browser diagnostics used by smoke tests; input still goes through
# the actual canvas, selection and shared engine, never an injected action.
func report_table_after_layout() -> void:
	if not OS.has_feature("web"):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	# Publish the final clickable positions once deployment animations settle.
	while is_inside_tree() and state != null and state.phase == "deployment" and (board_3d.turn_coin.motion in ["flip","settle"] or board_3d.is_animating() or board_3d.deck.travelling):
		await get_tree().process_frame
	if is_inside_tree():
		report_table_web()

func speaker_diagnostics() -> Dictionary:
	var points := {}
	for action in ["mute","down","up"]:
		var point: Vector2 = board_3d.get_global_rect().position+board_3d.project_speaker(action)
		points[action] = [point.x,point.y]
	return {"points":points,"enabled":board_3d.audio.music_enabled,"level":board_3d.audio.music_level}

func report_table_web() -> void:
	if not OS.has_feature("web") or board_3d == null or not board_3d.initialized or board_3d.size.x <= 0 or board_3d.size.y <= 0:
		return
	if board_3d.book_transition:
		return
	if board_3d.start_menu:
		var menu_points := {}
		for id in ["new","load","options","rules","mission"]:
			var point: Vector2 = board_3d.get_global_rect().position+board_3d.project_menu(id)
			menu_points[id] = [point.x,point.y]
		var dimensions := get_viewport().get_visible_rect().size
		var menu_data := {"ready":true,"start_menu":true,"width":dimensions.x,"height":dimensions.y,"menu_points":menu_points,"load_enabled":not menu_save.is_empty(),"options_open":board_3d.book_focused}
		var picker: Node3D = board_3d.picker
		if picker != null:
			menu_data["choosing"] = true
			menu_data["chosen"] = picker.selected
			var targets := {"back":picker.back,"confirm":picker.confirm}
			for i in FACTIONS.size():
				targets[FACTIONS[i]] = picker.cards[i]
			for key in targets:
				if targets[key].visible:
					var center: Vector2 = board_3d.get_global_rect().position+board_3d.project_band(targets[key])
					menu_data[key] = [center.x,center.y]
		menu_data["speaker"] = speaker_diagnostics()
		menu_data["book_zoom"] = board_3d.book_zoom_factor
		menu_data["book_pan"] = [board_3d.book_pan_offset.x,board_3d.book_pan_offset.y]
		menu_data["book_open"] = board_3d.book_focused
		menu_data["book_section"] = board_3d.book.section
		menu_data["book_page"] = board_3d.book.page
		var cover_center: Vector3 = board_3d.book.to_global(Vector3(1.34,0.32,0))
		var cover_point: Vector2 = board_3d.get_global_rect().position+board_3d.camera.unproject_position(cover_center)/Vector2(board_3d.view.size)*board_3d.size
		menu_data["book_cover_point"] = [cover_point.x,cover_point.y]
		if board_3d.book_focused:
			var next_page: Vector3 = board_3d.book.to_global(Vector3(1.35,0.245,1.4))
			var next_point: Vector2 = board_3d.get_global_rect().position+board_3d.camera.unproject_position(next_page)/Vector2(board_3d.view.size)*board_3d.size
			menu_data["book_next_point"] = [next_point.x,next_point.y]
			var outside: Vector3 = board_3d.book.to_global(Vector3(0,0.245,-3.0))
			var close: Vector2 = board_3d.get_global_rect().position+board_3d.camera.unproject_position(outside)/Vector2(board_3d.view.size)*board_3d.size
			menu_data["book_close_point"] = [close.x,close.y]
		JavaScriptBridge.eval("window.turnOverTableLab = "+JSON.stringify(menu_data),true)
		return
	if state == null:
		return
	var points = []
	for i in 64:
		var u = state.active_at(i%8,floori(float(i)/8.0))
		var height = 0.40 if u != null else 0.0
		var p = board_3d.get_global_rect().position+board_3d.project_cell(i,height)
		points.append([p.x,p.y])
	var viewport_size = get_viewport().get_visible_rect().size
	var bounds := board_3d.get_global_rect()
	var pan: Vector2 = board_3d.pan_offset
	var attack_points := {}
	if attack_menu.visible:
		for button in [capture_button,destroy_button]:
			if not button.visible:
				continue
			var center: Vector2 = button.get_global_rect().get_center()
			attack_points[button.text] = [center.x,center.y]
	var data = {"attack_menu":attack_menu.visible,"attack_points":attack_points,"board_rect":[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y],"pan":[pan.x,pan.y],"zoom":board_3d.zoom_factor,"ready":true,"width":viewport_size.x,"height":viewport_size.y,"points":points,"selected":selected,"actions":state.combatActionsCompleted,"turn":state.currentTurn,"phase":state.phase,"pieces":board_3d.piece_nodes.size()}
	var reserves := {}
	for id in board_3d.reserve_positions:
		var point: Vector2 = bounds.position+board_3d.project_reserve(id)
		reserves[id] = {"point":[point.x,point.y],"editable":board_3d.deployment_info.get(id,{}).get("editable",false)}
	data["book_zoom"] = board_3d.book_zoom_factor
	data["book_pan"] = [board_3d.book_pan_offset.x,board_3d.book_pan_offset.y]
	data["speaker"] = speaker_diagnostics()
	data["reserves"] = reserves
	var power_points := []
	if board_3d.power_root.visible:
		for i in board_3d.power_slots.size():
			var point: Vector2 = bounds.position+board_3d.project_power(i)
			power_points.append([point.x,point.y])
	data["power"] = {"enabled":state.powers_enabled,"faction":state.power.faction,"charges":state.power.charges,"remaining":state.power.remaining,"available":Powers.available(state),"selecting":placing_power,"points":power_points,"wings":board_3d.piece_nodes.values().filter(func(node): return node.has_node("FlightVisual")).size()}
	var coin_point: Vector2 = bounds.position+board_3d.project_coin()
	data["coin"] = {"point":[coin_point.x,coin_point.y],"confirmable":board_3d.turn_coin.confirmable,"motion":board_3d.turn_coin.motion}
	if board_3d.return_available:
		var return_point: Vector2 = bounds.position+board_3d.project_return_coin()
		data["return_coin"] = [return_point.x,return_point.y]
		data["book_open"] = board_3d.book_focused
		data["return_enabled"] = board_3d.return_enabled()
		var cover_center: Vector3 = board_3d.book.to_global(Vector3(1.34,0.32,0))
		var cover_point: Vector2 = bounds.position+board_3d.camera.unproject_position(cover_center)/Vector2(board_3d.view.size)*board_3d.size
		data["book_cover_point"] = [cover_point.x,cover_point.y]
	data["lab_options"] = Array(OBJECTIVE_LABELS) if qa_fixture else []
	if editor_mode:
		data["editor"] = true
		data["editor_neutrals"] = state.units.filter(func(u): return u.team == "neutral").size()
	data["objective"] = state.rules().get("victory","")
	data["level_id"] = state.level.get("id","")
	data["phase_notice"] = state.phase if phase_notice.visible and phase_notice.sheet.visible else ""
	var deck = board_3d.deck
	data["lesson"] = deck.card_model.get_meta("message").lesson if deck.is_open() else ""
	if board_3d.survival_counter.visible:
		data["rounds_remaining"] = board_3d.survival_counter.remaining
	if victory.visible and victory.ready_to_continue:
		var action := victory.button.get_global_rect().get_center()
		data["victory_action"] = [action.x,action.y]
	data["deployment_turn"] = state.deploymentTurn
	data["deployment_round"] = state.deploymentRound
	data["ai_enabled"] = auto_enabled()
	data["ai_busy"] = ai_busy
	data["difficulty"] = ai_difficulty
	JavaScriptBridge.eval("window.turnOverTableLab = "+JSON.stringify(data),true)

func power_input_ready() -> bool:
	return state != null and Powers.available(state) and not phase_notice.visible and not ai_busy and not board_3d.start_menu and not board_3d.book_focused and not board_3d.book_transition and not board_3d.card_is_open() and not is_instance_valid(board_3d.focused_budget) and not board_3d.is_animating() and pending.is_empty()

func press_power() -> void:
	if not power_input_ready():
		return
	if state.power.faction == "red":
		placing_power = not placing_power
		selected = null
		state.selectedId = null
		refresh()
		return
	var kind: String = state.power.faction
	if EngineRules.activate_power(state):
		invalidate_ai()
		selected = null
		pending.clear()
		message = ""
		if kind == "green":
			board_3d.animate_hourglass()
		refresh()

func place_power(index: int) -> void:
	if not power_input_ready() or state.power.faction != "red":
		return
	var valid := index >= 0 and EngineRules.activate_power(state,index%8,floori(float(index)/8.0))
	placing_power = false
	selected = null
	state.selectedId = null
	if not valid:
		board_3d.sfx.play_event("invalid")
	refresh()
