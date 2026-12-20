extends SceneTree
const State = preload("res://core/combat_state.gd")
const Content = preload("res://content/campaign_content.gd")
const Deploy = preload("res://core/deployment.gd")
const Lab = preload("res://scenes/table_lab.tscn")

func _initialize() -> void:
	call_deferred("_run")

func equal(a: Variant,b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not equal(a[k],b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not equal(a[i],b[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return a == b
	return a == b

func check(name: String,actual: Variant,expected: Variant) -> bool:
	if equal(actual,expected):
		return true
	push_error(name + "\nactual: " + JSON.stringify(actual) + "\nexpected: " + JSON.stringify(expected))
	quit(1)
	return false


func snap(s) -> Dictionary:
	var out = s.snapshot()
	for key in ["finished","combatActionsCompleted","pendingClosure","encroachmentSeed","turnResult"]:
		out.erase(key)
	for key in ["deploymentMode","deploymentRound","deploymentTurn","deploymentCommittedIds","initialEnemyDeploymentIds","selectedId"]:
		out[key] = s.get(key)
	return out.duplicate(true)

func _run() -> void:
	var content = Content.new()
	if not content.load_all():
		quit(1)
		return
	var fixtures = JSON.parse_string(FileAccess.get_file_as_string("res://staged/deployment-parity.txt"))
	if not fixtures is Array or fixtures.is_empty():
		quit(1)
		return
	var count = 0
	for f in fixtures:
		var level = content.build(f.id,f.faction,[],f.usePreset)
		var projected = level.duplicate(true)
		projected.erase("pieceCosts")
		# Compare the legacy board contract; the Godot-specific AI configuration is tested separately.
		projected.erase("ai")
		projected.erase("difficulty")
		if not check(f.id+" level content",projected,f.level):
			return
		var s = State.new(level,123)
		if not check(f.id+" initial",snap(s),f.initial) or not check(f.id+" wave plan",Deploy.enemy_plan(s),f.plan):
			return
		for step in f.steps:
			var args = step.args
			var result = false
			match step.op:
				"place": result = Deploy.place(s,s.unit_by_id(args[0]),int(args[1]),int(args[2]))
				"reserve": result = Deploy.reserve(s,s.unit_by_id(args[0]))
				"finish_enemy": result = Deploy.finish_enemy(s)
				"advance": result = Deploy.advance(s)
				"begin": result = Deploy.begin(s)
			if not check(f.id+" "+step.op,result,step.result) or not check(f.id+" state "+step.op,snap(s),step.after):
				return
			count += 1
	var lab = Lab.instantiate()
	lab.manual_opponent = true
	# Exercise the real entry flow without touching the player's autosave.
	lab.save_path = "user://turn-over-deployment-parity-test.save"
	if FileAccess.file_exists(lab.save_path):
		DirAccess.remove_absolute(lab.save_path)
	root.add_child(lab)
	await process_frame
	if not lab.board_3d.start_menu or lab.state != null:
		push_error("Campaign must begin at the physical start menu")
		quit(1)
		return
	# The initial physical deposit must settle before the real menu accepts input.
	while lab.board_3d.start_intro_active:
		await process_frame
	lab.enter_game("new")
	while lab.board_3d.book_transition:
		await process_frame
	var picker = lab.board_3d.picker
	lab.board_3d.tap_cell(lab.board_3d.project_band(picker.cards[0]))
	while lab.board_3d.book_transition:
		await process_frame
	lab.board_3d.tap_cell(lab.board_3d.project_band(picker.confirm))
	await picker.finished
	while lab.board_3d.book_transition:
		await process_frame
	# New game opens the actual first campaign encounter, not a synthetic mode.
	if lab.state == null or lab.state.phase != "deployment" or lab.board_3d == null or not lab.board_3d.initialized or lab.board_3d.tile_materials.size() != 64:
		push_error("Manual campaign lab failed to initialize")
		quit(1)
		return
	if lab.state.level.id != "tutorial-01":
		push_error("Default campaign must start at the destruction mission")
		quit(1)
		return
	var board = lab.board_3d
	if board.reserve_positions.is_empty() or not lab.status.text.contains("Oleada") or not lab.status.text.contains("pts"):
		push_error("Manual deployment UI did not finish populating physical reserves and budget")
		quit(1)
		return
	var reference = board.piece_reference
	if not reference.visible or not reference.has_reference() or reference.card_width <= reference.card_depth:
		push_error("Missing landscape piece reference")
		quit(1)
		return
	for kind in ["pawn","bishop","knight","rook","queen","king"]:
		for stage in ["base","evolved"]:
			var surface: SubViewport = reference.face_view if stage == "base" else reference.back_view
			var label: Label = surface.get_node_or_null("Cost_"+kind)
			var expected: float = float(lab.state.level.pieceCosts[kind][stage])
			if label == null or not label.text.is_valid_float() or not is_equal_approx(label.text.to_float(),expected):
				push_error("Incorrect printed reference cost: "+kind+" "+stage)
				quit(1)
				return
	var editable_count := 0
	for u in lab.state.units:
		if not u.inReserve:
			continue
		if not board.reserve_positions.has(u.id) or not board.piece_nodes.has(u.id):
			push_error("Missing physical reserve: "+u.id)
			quit(1)
			return
		if board.piece_nodes[u.id].has_node("ReserveCost"):
			push_error("Unexpected floating reserve cost: "+u.id)
			quit(1)
			return
		if board.deployment_info[u.id].editable:
			editable_count += 1
			if u.team != lab.state.deploymentTurn or not Deploy.affordable(lab.state,u):
				push_error("Invalid editable reserve: "+u.id)
				quit(1)
				return
	if editable_count == 0:
		push_error("No eligible reserve pieces available in the opening wave")
		quit(1)
		return
	# Exercise all real deployment waves; the original ledgers stay visible
	# when combat starts and after a casualty, including a reconstructed view.
	var enemy_deploy = preload("res://core/enemy_deployment.gd")
	for round in 3:
		if not enemy_deploy.place_wave(lab.state) or not Deploy.finish_enemy(lab.state):
			push_error("Budget combat fixture: enemy deployment")
			quit(1)
			return
		if round == 0:
			var placed := false
			for unit in Deploy.roster(lab.state,"player"):
				for y in 8:
					for x in 8:
						if Deploy.place(lab.state,unit,x,y):
							placed = true
							break
					if placed:
						break
				if placed:
					break
			if not placed:
				push_error("Budget combat fixture: player placement")
				quit(1)
				return
		if round < 2 and not Deploy.advance(lab.state):
			push_error("Budget combat fixture: advance")
			quit(1)
			return
	lab.refresh()
	var before_cards: Array = []
	for card in board.budget_cards:
		before_cards.append(card.data.duplicate(true))
	if not Deploy.begin(lab.state):
		push_error("Budget combat fixture: begin")
		quit(1)
		return
	lab.refresh()
	for unit in lab.state.units:
		if unit.team == "enemy":
			unit.destroyed = true
			break
	lab.refresh()
	for i in 2:
		var card = board.budget_cards[i]
		var previous: Dictionary = before_cards[i]
		if not card.visible or card.data != previous:
			push_error("Budget card changed or disappeared in combat")
			quit(1)
			return
		card.sync(lab.state.fork())
		if card.data != previous:
			push_error("Budget card cannot reconstruct original budget in combat")
			quit(1)
			return
	# Direct mission selection starts a fresh band at that mission; victory carries it forward.
	lab.mission.select(lab.content.campaign_ids.find("tutorial-02"))
	lab.start_new()
	if lab.state.level.id != "tutorial-02" or lab.state.phase != "deployment" or not lab.carried.is_empty():
		push_error("Direct mission selection does not start the selected campaign encounter")
		quit(1)
		return
	if not board.deck.entering or board.deck.entry_pending:
		push_error("New mission starts physical message deck arrival")
		quit(1)
		return
	var expected_band: Array = preload("res://core/campaign.gd").next_band(lab.state.units,lab.state.level.id)
	lab.state.finished = true
	lab.state.turnResult = {"winner":"player","reason":"test"}
	lab.refresh()
	await create_timer(0.75).timeout
	if not lab.victory.visible or not lab.victory.ready_to_continue or lab.victory.destination.text != lab.board_3d.book.tr_book("level.tutorial_03"):
		push_error("Campaign continuation is not available after victory")
		quit(1)
		return
	var point: Vector2 = lab.victory.button.get_global_rect().get_center()
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click,true)
		await process_frame
	await create_timer(0.3).timeout
	if lab.state.level.id != content.next_campaign_level("tutorial-02") or not equal(lab.carried,expected_band) or lab.state.phase != "deployment":
		push_error("Campaign continuation did not carry the band into the next mission")
		quit(1)
		return
	DirAccess.remove_absolute(lab.save_path)
	print("PASS: %d real encounter/faction fixtures, %d deployment commands, campaign default and continuation" % [fixtures.size(),count])
	quit(0)
