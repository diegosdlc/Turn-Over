extends SceneTree
const State = preload("res://core/combat_state.gd")
const Content = preload("res://content/campaign_content.gd")
const Deploy = preload("res://core/deployment.gd")
const Session = preload("res://systems/session_store.gd")
const EnemyDeploy = preload("res://core/enemy_deployment.gd")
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

func dismiss_lesson(deck,key: String) -> bool:
	if not deck.is_open() or deck.card_model.get_meta("message").lesson != key or deck.can_navigate(1):
		push_error("Expected only the current lesson: "+key)
		quit(1)
		return false
	while deck.travelling:
		await process_frame
	deck.close_card()
	while deck.travelling:
		await process_frame
	return true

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
	if lab.state.level.id != "tutorial-00":
		push_error("Default campaign must start in training")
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
	if not lab.phase_notice.visible or board.deck.is_open() or lab.state.deploymentTurn != "player":
		push_error("Deployment notice precedes training")
		quit(1)
		return
	while lab.phase_notice.visible:
		await process_frame
	if lab.phase_notice.title.text != board.book.tr_book("manual.deployment"):
		push_error("Missing deployment heading")
		quit(1)
		return
	if not await dismiss_lesson(board.deck,"area"):
		return
	# Exercise all real deployment waves; the original ledgers stay visible
	# when combat starts and after a casualty, including a reconstructed view.
	var enemy_deploy = preload("res://core/enemy_deployment.gd")
	var before_cards: Array = []
	for round in 3:
		if lab.state.deploymentTurn != "player" or lab.state.deploymentRound != round+1:
			push_error("Player must open every wave")
			quit(1)
			return
		if round == 0:
			lab.drop_deployment_piece("player-queen",50,"")
			if not await dismiss_lesson(board.deck,"budget"):
				return
		elif round == 1:
			lab.select_reserve_piece("player-king")
			lab.press_cell(63)
			if board.deck.is_open() or lab.state.unit_by_id("player-king").inReserve:
				push_error("Second placement must not repeat the lesson")
				quit(1)
				return
			while board.is_animating():
				await process_frame
			lab.select_reserve_piece("player-pawn")
			var behind_king: Vector2 = board.project_cell(54)
			if board.pick(behind_king,true) != 54:
				push_error("Dropping behind a tall piece must reach the board")
				quit(1)
				return
			board.tap_cell(behind_king)
			if lab.state.active_at(6,6) != lab.state.unit_by_id("player-pawn"):
				push_error("Tapping a highlighted deployment tile must take priority over the adjacent king")
				quit(1)
				return
		lab.confirm_coin()
		if lab.state.deploymentTurn != "enemy" or lab.state.deploymentRound != round+1 or not enemy_deploy.place_wave(lab.state):
			push_error("Rival must close this wave")
			quit(1)
			return
		lab.refresh()
		if round == 2:
			for card in board.budget_cards:
				before_cards.append(card.data.duplicate(true))
		lab.confirm_coin()
	if not check("Training also withdraws the remaining reserve",board.departing.size(),1):
		return
	if lab.state.phase != "play" or lab.state.currentTurn != "player" or not lab.phase_notice.visible or board.deck.is_open():
		push_error("Final enemy wave must trigger play notice before movement")
		quit(1)
		return
	while lab.phase_notice.visible:
		await process_frame
	if lab.phase_notice.title.text != board.book.tr_book("ui.phase.play") or lab.phase_notice.detail.text != board.book.tr_book("ui.turn.player"):
		push_error("Missing play phase or player turn")
		quit(1)
		return
	if not await dismiss_lesson(board.deck,"movement"):
		return
	lab.press_cell(50)
	lab.press_cell(10)
	if lab.attack_menu.visible or lab.state.combatActionsCompleted != 0 or not await dismiss_lesson(board.deck,"capture"):
		push_error("Capture lesson must precede the choice")
		quit(1)
		return
	if not lab.attack_menu.visible:
		push_error("Closing the lesson must restore the attack choice")
		quit(1)
		return
	lab.choose("capture")
	lab.press_cell(14)
	lab.press_cell(22)
	if lab.state.pendingClosure == null or not lab.state.boardElements.is_empty() or not await dismiss_lesson(board.deck,"obstacles"):
		push_error("Obstacle lesson must appear at the warning, before closure")
		quit(1)
		return
	lab.press_cell(10)
	lab.press_cell(12)
	lab.choose("destroy")
	if lab.state.boardElements.size() != 1 or board.deck.is_open() or board.deck.read_cards.size() != 5 or not lab.state.unit_by_id("enemy-pawn-a").captured:
		push_error("Closure, capture and lessons resolve exactly once")
		quit(1)
		return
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
	# Practice results, including the prisoner, never change the initial band.
	lab.state.finished = true
	lab.state.turnResult = {"winner":"player","reason":"test"}
	lab.refresh()
	while not lab.victory.ready_to_continue:
		await process_frame
	lab.victory.button.pressed.emit()
	await create_timer(0.3).timeout
	if not lab.phase_notice.visible or board.is_processing_input():
		push_error("A new mission must block touches until the deployment notice clears")
		quit(1)
		return
	if lab.state.level.id != "tutorial-01" or not lab.carried.is_empty() or Deploy.roster(lab.state,"player").size() != 4 or board.deck.cards.size() != 1 or board.deck.cards[0].lesson != "":
		push_error("Training must lead to a fresh Destruction mission with only its briefing")
		quit(1)
		return
	while lab.phase_notice.visible:
		await process_frame
	for faction in lab.FACTIONS:
		for id in ["tutorial-00","tutorial-01","tutorial-02"]:
			var encounter = State.new(content.build(id,faction,[],false))
			var same: bool = encounter.level.teams.enemy == faction
			if id == "tutorial-00" and not encounter.units.all(func(u): return u.faction == faction):
				push_error("Both training bands must use the chosen faction")
				quit(1)
				return
			Deploy.place(encounter,encounter.unit_by_id("player-king"),0,7)
			board.sync(encounter,null,{})
			var player: Color = board.FACTION[faction]
			var enemy: Color = board.FACTION[encounter.level.teams.enemy]
			var expected: Color = player.lightened(board.MIRROR_LIGHT) if same else player
			var player_body = board.piece_nodes["player-king"].get_node("Body").material_override
			var enemy_body = board.piece_nodes["enemy-king"].get_node("Body").material_override
			if not (player_body.albedo_color.is_equal_approx(expected)
					and enemy_body.albedo_color.is_equal_approx(enemy)
					and board.turn_coin.player_face.material_override.albedo_color.is_equal_approx(expected)
					and board.turn_coin.enemy_face.material_override.albedo_color.is_equal_approx(enemy)):
				push_error("Unexpected piece or coin color for "+faction+" in "+id)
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
	while lab.phase_notice.visible:
		await process_frame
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
	# Resume an opponent-first save in which the first enemy wave was paid.
	var old = State.new(content.build("tutorial-01","green",[],false))
	old.level.deployment.erase("firstTeam")
	old.deploymentTurn = "enemy"
	if not EnemyDeploy.place_wave(old):
		push_error("Could not prepare original enemy deployment")
		quit(1)
		return
	Deploy.commit_wave(old,"enemy")
	old.deploymentTurn = "player"
	var cost = old.deploymentWaveSpent.enemy[0]
	var locked = old.deploymentCommittedIds.duplicate()
	if not Session.write(old,[],[],0,lab.save_path):
		push_error("Could not save legacy wave")
		quit(1)
		return
	var resumed = Lab.instantiate()
	resumed.save_path = lab.save_path
	lab.queue_free()
	root.add_child(resumed)
	while resumed.board_3d.start_intro_active:
		await process_frame
	await resumed.enter_game("load")
	if resumed.phase_notice.visible or resumed.state.deploymentTurn != "player" or resumed.state.deploymentCommittedIds != locked:
		push_error("Incorrect legacy wave restoration")
		quit(1)
		return
	resumed.confirm_coin()
	while resumed.state.deploymentTurn == "enemy" and resumed.ai_failed_state == null:
		await process_frame
	if resumed.state.deploymentRound != 2 or resumed.state.deploymentCommittedIds != locked or resumed.state.deploymentWaveSpent.enemy[0] != cost:
		push_error("Restored enemy wave was replayed or charged twice")
		quit(1)
		return
	# Restarting the final-round preview used to leave both sides manual.
	resumed.start_survival_fixture(true)
	resumed.reset_lab()
	if not check("Survival restart keeps automatic opponent",resumed.auto_enabled(),true):
		return
	while resumed.phase_notice.visible:
		await process_frame
	resumed.drop_deployment_piece("player-queen",50,"")
	var table = resumed.board_3d
	for wave in 3:
		while table.is_animating() or table.turn_coin.motion != "rest":
			await process_frame
		if not check("Player opens survival wave",resumed.state.deploymentRound,wave+1):
			return
		resumed.confirm_coin()
		while resumed.state.deploymentTurn == "enemy" and resumed.ai_failed_state == null:
			await process_frame
	if not check("Automatic survival deployment",resumed.state.phase,"play"):
		return
	if not check("All rivals deployed",Deploy.placed(resumed.state,"enemy").size(),Deploy.roster(resumed.state,"enemy").size()):
		return
	if not check("Reserves leave picking immediately",table.reserve_positions.is_empty() and not table.piece_nodes.has("player-king"),true):
		return
	if not check("Three unused pieces still on table",table.departing.size(),3):
		return
	var moving: Node3D = table.departing.front()
	var start_z := moving.position.z
	resumed.refresh()
	await create_timer(0.30).timeout
	if not check("Reserves move before notice and before counter arrives",is_instance_valid(moving) and moving.position.z > start_z and not resumed.phase_notice.sheet.visible and table.survival_counter.position.z > table.counter_home.z,true):
		return
	while resumed.phase_notice.visible:
		await process_frame
	if not check("Clean combat table",not is_instance_valid(moving) and table.departing.is_empty() and table.survival_counter.position.is_equal_approx(table.counter_home) and not table.is_animating(),true):
		return
	DirAccess.remove_absolute(resumed.save_path)
	print("PASS: %d real encounter/faction fixtures, %d deployment commands, campaign default and continuation" % [fixtures.size(),count])
	quit(0)
