extends SceneTree
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const Rules = preload("res://core/turn_engine.gd")
const Powers = preload("res://core/faction_powers.gd")
const Session = preload("res://systems/session_store.gd")
const Table = preload("res://render/table_board.gd")
var failures := 0

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func unit(id: String,team: String,x: int,y: int,profile: String="king") -> Dictionary:
	return {"id":id,"team":team,"faction":"red","pieceType":"rook" if profile == "orthogonal" else "king","moveProfile":profile,"facing":"north","name":id,"x":x,"y":y}

func scenario(faction: String):
	return State.new({"id":"power-test","board":{"size":8},"teams":{"player":faction,"enemy":faction},"rules":{"victory":"elimination"},"units":[unit("p","player",0,3,"orthogonal"),unit("ally","player",1,3),unit("e","enemy",7,7),unit("e2","enemy",5,3),unit("n","neutral",4,3)],"boardElements":[{"id":"wall","type":"encroachment","x":2,"y":3,"blocking":true},{"id":"rubble","x":3,"y":3,"blocking":true,"destructible":true}]},234)

func action(id: String,x: int,y: int,kind: String="move",target: String="") -> Dictionary:
	var a := {"unitId":id,"kind":kind,"x":x,"y":y}
	if not target.is_empty():
		a.targetId = target
	return a

func test_yellow() -> void:
	var s = scenario("yellow")
	var move := action("p",6,3)
	check(not Moves.legal_actions(s).has(move),"Ally blocks before activation")
	check(Rules.activate_power(s) and s.combatActionsCompleted == 0 and s.currentTurn == "player" and s.power.remaining == 2,"Free activation for yellow")
	check(Moves.legal_actions(s).has(move) and Moves.legal_actions(s).has(action("p",5,3,"capture","e2")),"Fly over ally, permanent closure, rubble, neutral, enemy")
	check(not Moves.legal_actions(s).has(action("p",2,3)) and not Moves.legal_actions(s).has(action("p",1,3)) and Moves.legal_actions(s).has(action("p",3,3,"destroy-obstacle")),"No illegal landing; ordinary destroy still valid")
	var trial = s.fork()
	check(trial.power == s.power and Rules.play(trial,move) != null and s.unit_by_id("p").x == 0 and trial.power.remaining == 1,"Simulation respects flyover without altering original")
	check(Rules.play(s,move) != null and s.power.remaining == 1,"Own turn decrements")
	check(s.boardElements.size() == 2 and not s.unit_by_id("e2").captured,"Intermediate entities unaffected")
	check(not Rules.activate_power(s),"Enemy cannot use player power")
	check(Rules.play(s,action("e",6,7)) != null and s.power.remaining == 1,"Enemy turn leaves duration unchanged")
	check(Rules.play(s,action("p",0,3)) != null and s.power.remaining == 0,"Second own turn expires")
	check(Rules.play(s,action("e",7,7)) != null and not Moves.legal_actions(s).has(move),"Normal blocking restored")
	s.reset()
	check(s.power.charges == 1 and s.power.remaining == 0,"Encounter reset")
	s.level.factionPowers = {"yellow":{"charges":2,"duration":3}}
	s.reset()
	check(Rules.activate_power(s) and s.power.remaining == 3 and not Rules.activate_power(s),"Configurable duration, no stacking")
	s.level.factionPowers.yellow.enabled = false
	s.reset()
	check(s.power.faction == "" and not Rules.activate_power(s),"Per-encounter power disable")

func test_red() -> void:
	var s = scenario("red")
	s.level.rules.flagGoals = {"player":[{"x":4,"y":5}],"enemy":[{"x":7,"y":0}]}
	s.unit_by_id("n").neutralGoal = {"kind":"reach","x":4,"y":4}
	s.pendingClosure = {"x":6,"y":2,"forAction":99}
	for coord in [Vector2i(-1,0),Vector2i(1,3),Vector2i(2,3),Vector2i(4,4),Vector2i(4,5),Vector2i(6,2)]:
		check(not Rules.activate_power(s,coord.x,coord.y) and s.power.charges == 3,"Reject occupied/functional cell without charge "+str(coord))
	check(Rules.activate_power(s,0,4) and s.destructible_at(0,4) != null and s.power.charges == 2 and s.combatActionsCompleted == 0 and s.currentTurn == "player","Free destructible creation")
	check(not Rules.activate_power(s,1,4),"Only one placement per own turn")
	check(Rules.play(s,action("p",0,4,"destroy-obstacle")) != null and not s.blocked(0,4) and s.power.charges == 2,"Destroy does not refund")
	check(Rules.play(s,action("e",6,7)) != null and Rules.activate_power(s,1,4),"Next round allows a second obstacle")
	check(Rules.play(s,action("p",0,5)) != null and Rules.play(s,action("e",7,7)) != null and Rules.activate_power(s,1,5),"Third obstacle")
	check(s.power.charges == 0 and not Powers.available(s),"Total charge limit")
	var protected = scenario("red")
	protected.level.deployment = {"rows":[6,7],"mode":"alternating","enemyRows":[0,1]}
	check(not Powers.can_place(protected,0,6) and not Powers.can_place(protected,0,1),"Configured deployment zones protected")

func test_green() -> void:
	var s = scenario("green")
	s.boardElements.clear()
	s.unit_by_id("ally").x = 1
	s.unit_by_id("ally").y = 4
	s.unit_by_id("n").neutralGoal = {"kind":"reach","x":5,"y":4}
	check(not Rules.activate_power(s),"No rewind before first turn")
	var before: Dictionary = s.snapshot()
	check(Rules.play(s,action("p",0,5)) != null and not Powers.available(s),"Enemy phase cannot rewind")
	check(Rules.play(s,action("e",6,7)) != null and Powers.available(s),"Completed round allows rewind")
	check(s.fork().undo_checkpoint == null,"AI forks exclude history")
	var path := "user://turn-over-power-test.save"
	check(Session.write(s,[],[],0,path),"Save with checkpoint")
	var data := Session.read(path)
	check(not data.is_empty(),"Read new version")
	if not data.is_empty():
		var restored = State.new(data.level,data.match_seed)
		restored.restore(data.snapshot)
		Session.restore_power(restored,data)
		check(restored.power == s.power and restored.undo_checkpoint == s.undo_checkpoint,"Save preserves power and exact checkpoint")
		check(Rules.activate_power(restored) and restored.snapshot() == before and restored.power.charges == 1,"Restore exact round after reload")
		# Reject a corrupted checkpoint even if the outer save is valid.
		var damaged := data.duplicate(true)
		damaged.undo.currentTurn = "enemy"
		var corrupt := FileAccess.open(path,FileAccess.WRITE)
		corrupt.store_var(damaged,false)
		corrupt.close()
		check(Session.read(path).is_empty(),"Reject invalid checkpoint")
		# Legacy v1 data has no historical checkpoint.
		data.version = 1
		data.erase("power")
		data.erase("undo")
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_var(data,false)
		file.close()
		var old := Session.read(path)
		check(not old.is_empty() and old.undo == null and old.power.charges == 2,"Legacy save migration")
	DirAccess.remove_absolute(path)
	check(Rules.activate_power(s) and s.snapshot() == before and s.power.charges == 1,"Exact rollback including neutral movement, counters and RNG")
	check(not Rules.activate_power(s),"No chained rollback")
	check(Rules.play(s,action("p",0,4)) != null and Rules.play(s,action("e",6,7)) != null and Rules.activate_power(s),"Second use requires new own round")
	check(s.power.charges == 0,"Charges not restored")
	var terminal = scenario("green")
	terminal.units = [unit("p","player",0,0,"orthogonal"),unit("e","enemy",1,0)]
	check(Rules.play(terminal,action("p",1,0,"destroy","e")) != null and terminal.finished and not Rules.activate_power(terminal) and terminal.undo_checkpoint == null,"Terminal result irreversible")

func test_preference() -> void:
	var yellow = scenario("yellow")
	Powers.set_enabled(yellow,false)
	check(not Rules.activate_power(yellow) and yellow.power.charges == 1 and not yellow.fork().powers_enabled,"Disabled command and simulation respect preference")
	Powers.set_enabled(yellow,true)
	check(Rules.activate_power(yellow),"Re-enabled yellow can spend its remaining charge")
	Powers.set_enabled(yellow,false)
	check(yellow.power.remaining == 0 and not Moves.legal_actions(yellow).has(action("p",6,3)),"Disabling cancels flight and restores blocking")
	Powers.set_enabled(yellow,true)
	check(not Rules.activate_power(yellow) and yellow.power.charges == 0,"Toggling cannot refund flight")
	var red = scenario("red")
	check(Rules.activate_power(red,0,4),"Create obstacle before disabling")
	Powers.set_enabled(red,false)
	check(red.blocked(0,4) and red.power.charges == 2 and not Rules.activate_power(red,1,4),"Disabling preserves terrain and charges")
	Powers.set_enabled(red,true)
	check(not Rules.activate_power(red,1,4),"Toggling does not reset the once-per-turn limit")
	var green = scenario("green")
	check(Rules.play(green,action("p",0,4)) != null and Rules.play(green,action("e",6,7)) != null and Powers.available(green),"Completed green turn")
	Powers.set_enabled(green,false)
	check(green.undo_checkpoint == null and green.power.charges == 2,"Discard prior rewind without spending charge")
	check(Rules.play(green,action("p",0,5)) != null and Rules.play(green,action("e",7,7)) != null,"Ordinary play remains available")
	Powers.set_enabled(green,true)
	check(not Powers.available(green),"Disabled turns cannot be rewound")
	var level = scenario("red").level
	level["factionPower"] = {"enabled":false}
	var restricted = State.new(level)
	Powers.set_enabled(restricted,true)
	check(not Powers.available(restricted),"Global preference cannot override encounter restriction")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	test_yellow()
	test_red()
	test_green()
	test_preference()
	var table := Table.new()
	root.add_child(table)
	table.size = Vector2(960,640)
	await process_frame
	var yellow = scenario("yellow")
	table.sync(yellow,null,{})
	check(table.power_slots.size() == 1 and table.power_at(table.project_power()) == 0,"Wing token physical pick")
	var tapped := [false]
	table.power_pressed.connect(func(): tapped[0] = true)
	table.tap_cell(table.project_power())
	check(tapped[0],"Token tap routes to power signal")
	Rules.activate_power(yellow)
	table.sync(yellow,null,{})
	check(table.piece_nodes["p"].has_node("FlightVisual") and not table.piece_nodes["e"].has_node("FlightVisual"),"Only controlled pieces levitate")
	Powers.set_enabled(yellow,false)
	table.sync(yellow,null,{})
	check(not table.power_root.visible and table.power_at(table.project_power()) == -1,"Disabled power token hidden and unpickable")
	check(not table.piece_nodes["p"].has_node("FlightVisual") and table.piece_nodes["p"].has_node("EvolutionRing"),"Wings removed and authored nodes restored")
	var red = scenario("red")
	table.sync(red,null,{})
	check(table.power_slots.size() == 3,"Three physical obstacle charges")
	var drop := [-2]
	table.power_drop.connect(func(index): drop[0] = index)
	table.begin_piece_drag(table.project_power())
	check(table.drag_piece_id == "@power","Obstacle uses deployment drag path")
	table.preview_piece_drag(table.project_cell(27))
	table.finish_piece_drag(table.project_cell(27))
	check(drop[0] == 27 and not is_instance_valid(table.power_drag_node),"Physical drag yields board destination")
	var green = scenario("green")
	table.sync(green,null,{})
	check(table.power_labels.size() == 2 and table.power_labels[0].text == "2" and table.power_labels[1].text == "2","Hourglass labels on both bases")
	table.animate_hourglass()
	await create_timer(0.7).timeout
	check(is_equal_approx(table.hourglass.rotation.z,PI),"Hourglass turns")
	for dimensions in [Vector2(1280,720),Vector2(640,960),Vector2(390,844)]:
		table.size = dimensions
		await process_frame
		await process_frame
		check(Rect2(Vector2.ZERO,table.size).has_point(table.project_power()),"Faction power framed: "+str(dimensions))
	table.queue_free()
	await process_frame
	print("Faction power failures: ",failures)
	quit(1 if failures else 0)
