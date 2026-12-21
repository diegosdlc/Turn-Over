extends SceneTree
const Content = preload("res://content/campaign_content.gd")
const Campaign = preload("res://core/campaign.gd")
const State = preload("res://core/combat_state.gd")
const Session = preload("res://systems/session_store.gd")
const Lab = preload("res://scenes/table_lab.tscn")

class FixtureContent extends Content:
	var tables: Dictionary = {}
	func rows(table: String) -> Array:
		return tables[table].duplicate(true)
	func fail(message: String) -> bool:
		error = message
		return false

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

# Orthographic zoom and pan preserve separation along the projected edge normal.
func clear_of_board(board) -> bool:
	var rim: MeshInstance3D = board.world.get_node("Board/BottomCard")
	var edge := rim.get_aabb().end
	var camera: Camera3D = board.camera
	var start := camera.unproject_position(rim.to_global(Vector3(-edge.x,rim.get_aabb().position.y,edge.z)))
	var end := camera.unproject_position(rim.to_global(Vector3(edge.x,rim.get_aabb().position.y,edge.z)))
	var outward := (start-end).orthogonal().normalized()
	for part in board.survival_counter.find_children("*","MeshInstance3D",true,false):
		var bounds: AABB = part.get_aabb()
		for i in 8:
			var point := camera.unproject_position(part.to_global(bounds.get_endpoint(i)))
			if (point-start).dot(outward) <= 0.0:
				return false
	return true

func _run() -> void:
	var base := Content.new()
	if not require(base.load_all(), "Canonical campaign catalogue"):
		return
	var initial := base.campaign_ids[0]
	var terminal: String = base.campaign_ids.back()
	var extra := "qa-catalogue-extension"
	var fixture := FixtureContent.new()
	for table in ["levels","pieces","ai-profiles","enemy-formations","obstacles","player-presets"]:
		fixture.tables[table] = base.rows(table)
	# Append a level using only content rows, deliberately shuffle the catalogue.
	for row in fixture.tables.levels:
		if row.level_id == terminal:
			var clone: Dictionary = row.duplicate(true)
			clone.level_id = extra
			clone.name = "QA extension"
			clone.name_key = ""
			row.next_level_id = extra
			fixture.tables.levels.push_front(clone)
			break
	fixture.tables.levels.reverse()
	for table in ["enemy-formations","obstacles","player-presets"]:
		var copied := []
		for row in fixture.tables[table]:
			if row.level_id == terminal:
				var clone: Dictionary = row.duplicate(true)
				clone.level_id = extra
				copied.append(clone)
		fixture.tables[table].append_array(copied)
	if not require(fixture.load_all(), "Extended campaign: "+fixture.error):
		return
	var expected := base.campaign_ids.duplicate()
	expected.append(extra)
	if not require(fixture.campaign_ids == expected and fixture.campaign_ids[0] == initial, "Order follows links, not CSV rows"):
		return
	if not require(fixture.next_campaign_level(terminal) == extra and fixture.next_campaign_level(extra) == null, "Terminal extension"):
		return
	var built := fixture.build(extra,"green")
	if not require(built.id == extra and built.name == "QA extension" and not built.units.is_empty() and built.ai.depth > 0, "New level builds from configuration alone"):
		return
	var one := {"solo":{"kind":"campaign","next_level_id":""}}
	if not require(Campaign.topology(one).order == ["solo"], "Single-level campaign"):
		return
	for invalid in [
		{},
		{"a":{"kind":"campaign","next_level_id":"missing"}},
		{"a":{"kind":"campaign","next_level_id":"a"}},
		{"a":{"kind":"campaign","next_level_id":""},"b":{"kind":"campaign","next_level_id":""}},
		{"a":{"kind":"campaign","next_level_id":""},"b":{"kind":"campaign","next_level_id":"c"},"c":{"kind":"campaign","next_level_id":"b"}},
		{"a":{"kind":"campaign","next_level_id":"c"},"b":{"kind":"campaign","next_level_id":"c"},"c":{"kind":"campaign","next_level_id":""}},
		{"a":{"kind":"campaign","next_level_id":"b"},"b":{"kind":"lab","next_level_id":""}}
	]:
		if not require(Campaign.topology(invalid).has("error"), "Reject invalid campaign graph: "+str(invalid)):
			return
	# An old completed save has no nextLevelId. Load it after extending the campaign.
	var saved_state = State.new(base.build(terminal,"green",[],false),123)
	saved_state.finished = true
	saved_state.turnResult = {"winner":"player","reason":"test"}
	var path := "user://turn-over-catalogue-test.save"
	if not require(Session.write(saved_state,[],[],0,path), "Write isolated old save"):
		return
	var lab = Lab.instantiate()
	lab.manual_opponent = true
	lab.save_path = path
	lab.content = fixture
	root.add_child(lab)
	await process_frame
	while lab.board_3d.start_intro_active:
		await process_frame
	if not require(lab.mission.item_count == expected.size() and lab.mission.get_item_text(expected.size()-1) == "QA extension", "Dynamic level picker"):
		return
	lab.enter_game("load")
	while lab.board_3d.book_transition:
		await process_frame
	await create_timer(0.75).timeout
	if not require(lab.state != null and lab.state.level.id == terminal and lab.state.finished and lab.victory.visible and lab.victory.destination.text == "QA extension", "Old completed save discovers new successor"):
		return
	var band: Array = Campaign.next_band(lab.state.units,terminal)
	lab.victory.button.pressed.emit()
	await create_timer(0.3).timeout
	if not require(lab.state.level.id == extra and lab.state.phase == "deployment" and lab.carried == band, "Progress into added level carries band"):
		return
	if not require(lab.board_3d.deck.pending_cards.size() > 0 and not str(lab.board_3d.deck.cards[0].es).begins_with("deck."), "New mission receives translated objective briefing"):
		return
	if not require(lab.phase_notice.visible, "Deployment notice also appears in added missions"):
		return
	while lab.phase_notice.visible:
		await process_frame
	var counter = lab.board_3d.survival_counter
	if not require(not counter.visible and not lab.victory.visible, "No countdown during deployment"):
		return
	var match_level = lab.content.build(extra,"green",[],false)
	match_level.erase("deployment")
	match_level.rules.victory = "survive"
	match_level.rules.surviveRounds = 20
	match_level.units = [lab.piece("p","player","king",2,6),lab.piece("e","enemy","king",6,1)]
	match_level.boardElements = []
	lab.state = State.new(match_level,123)
	lab.refresh()
	if not require(counter.visible and counter.remaining == 20 and counter.digits.size() == 2, "Physical 20-round counter"):
		return
	var axle: Vector3 = counter.digits[0].global_basis.x.normalized()
	if not require(axle.is_equal_approx(Vector3.RIGHT) and clear_of_board(lab.board_3d), "Counter follows player edge without covering the rim"):
		return
	var moves = preload("res://core/movement_rules.gd")
	lab.execute(moves.legal_actions(lab.state).front())
	if not require(counter.remaining == 20, "Player action does not count a full round"):
		return
	lab.execute(moves.legal_actions(lab.state).front())
	if not require(counter.remaining == 19 and counter.rolling(), "Enemy action starts the 20 to 19 roll"):
		return
	await create_timer(0.45).timeout
	if not require(counter.digits[0].get_child(0).get_child(1).text == "1" and counter.digits[1].get_child(0).get_child(1).text == "9", "Both drums settle"):
		return
	var saved := Session.read(path)
	lab.state = State.new(saved.level,saved.match_seed)
	lab.state.restore(saved.snapshot)
	lab.refresh()
	if not require(counter.remaining == 19 and not counter.rolling(), "Resuming a save restores the display without rolling"):
		return
	lab.state.roundsElapsed = 19
	lab.refresh()
	lab.execute(moves.legal_actions(lab.state).front())
	lab.execute(moves.legal_actions(lab.state).front())
	if not require(lab.state.finished and counter.remaining == 0 and not lab.victory.visible, "Victory waits for last drum"):
		return
	await create_timer(1.0).timeout
	if not require(lab.victory.visible and lab.victory.ready_to_continue and lab.victory.button.text == "Menú principal", "Final victory offers the menu"):
		return
	lab.victory.button.pressed.emit()
	await create_timer(1.0).timeout
	while lab.board_3d.book_transition:
		await process_frame
	if not require(lab.board_3d.start_menu and lab.state == null and not counter.visible, "Close completed campaign"):
		return
	DirAccess.remove_absolute(path)
	print("PASS: victory, counter, dynamic catalogue, invalid graph rejection, old save continuation and new level")
	quit(0)
