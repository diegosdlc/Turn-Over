extends SceneTree
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const Rules = preload("res://core/turn_engine.gd")
const Neutral = preload("res://core/neutral_ai.gd")
const Victory = preload("res://core/victory.gd")
const Campaign = preload("res://core/campaign.gd")
const Content = preload("res://content/campaign_content.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func unit(id: String, team: String, x: int, y: int, profile: String = "king") -> Dictionary:
	return {"id":id,"team":team,"pieceType":"rook" if profile == "orthogonal" else "pawn" if profile == "pawn" else "king","moveProfile":profile,"x":x,"y":y,"facing":"north"}

func scenario(victory: String = "elimination"):
	var n := unit("n","neutral",3,3)
	n.neutralGoal = {"kind":"reach","x":5,"y":3}
	return State.new({"board":{"size":8},"rules":{"victory":victory,"neutralId":"n"},"units":[unit("p","player",0,3,"orthogonal"),unit("e","enemy",7,7),n],"boardElements":[{"id":"rubble","x":2,"y":3,"blocking":true,"destructible":true},{"id":"wall","x":4,"y":3,"blocking":true}]})

func _initialize() -> void:
	var s = scenario()
	var options := Moves.legal_actions(s).filter(func(a): return a.unitId == "p" and a.y == 3)
	check(options.size() == 2 and options.has({"unitId":"p","kind":"destroy-obstacle","x":2,"y":3}),"Only destroy and stop at rubble")
	var before: Dictionary = s.snapshot()
	check(Rules.apply_action(s,{"unitId":"p","kind":"capture","x":2,"y":3}) == null and s.snapshot() == before,"Invalid obstacle capture is atomic")
	var a := {"unitId":"p","kind":"destroy-obstacle","x":2,"y":3}
	var trial = s.fork()
	check(Rules.play(trial,a) != null and trial.boardElements.size() == 1 and s.boardElements.size() == 2,"Simulation removes rubble only in clone")
	check(Rules.play(s,a) != null and s.unit_by_id("p").x == 2 and not s.blocked(2,3) and s.blocked(4,3),"Destroy moves actor and preserves permanent wall")
	check(s.unit_by_id("n").x == 3 and s.currentTurn == "enemy","No neutral movement after player")
	check(Rules.play(s,{"unitId":"e","kind":"move","x":6,"y":7}) != null and s.currentTurn == "player" and s.combatActionsCompleted == 2 and s.roundsElapsed == 1,"Neutral round adds no faction action")
	check(s.unit_by_id("n").x == 4 and s.unit_by_id("n").y != 3,"Neutral routes around wall")
	s.currentTurn = "neutral"
	check(Moves.legal_actions(s).is_empty(),"No neutral attack or manual action")
	var flee = scenario()
	var n = flee.unit_by_id("n")
	n.neutralGoal = {"kind":"flee","team":"player"}
	Neutral.advance(flee)
	check(n.x == 3 and n.y == 3 or n.x > 3,"Flee increases distance when safe; never attacks")
	var protect = scenario("protect-neutral")
	protect.boardElements.clear()
	protect.unit_by_id("n").neutralGoal = {"kind":"reach","x":4,"y":3}
	protect.currentTurn = "enemy"
	check(Rules.play(protect,{"unitId":"e","kind":"move","x":6,"y":7}) != null and protect.turnResult.winner == "player","Protect neutral reaches destination")
	var lost = scenario("protect-neutral")
	lost.boardElements.clear()
	check(Rules.play(lost,{"unitId":"p","kind":"destroy","targetId":"n","x":3,"y":3}) != null and lost.turnResult.winner == "enemy","Destroy protected neutral loses")
	var pawn = scenario()
	pawn.units[0].merge({"x":3,"y":4,"moveProfile":"pawn","pieceType":"pawn"},true)
	check(Moves.legal_actions(pawn).has({"unitId":"p","kind":"destroy-obstacle","x":2,"y":3}),"Pawn destroys diagonally")
	var content = Content.new()
	check(content.load_all(),"Additive mechanics catalogue loads")
	var level_id = content.campaign_ids[0]
	var configured := {"neutrals":[{"id":"neutral-guide","pieceType":"king","x":2,"y":3,"goal":{"kind":"reach","x":7,"y":0}}],"victory":"protect-neutral","neutralId":"neutral-guide"}
	# A validated catalogue entry is assembled into a deployable encounter.
	var open_cell := false
	for y in range(2,6):
		for x in 8:
			if not content.has_cell(content.walls[level_id],x,y):
				configured.neutrals[0].x = x
				configured.neutrals[0].y = y
				open_cell = true
				break
		if open_cell:
			break
	check(open_cell and content.apply_mechanics({level_id:configured}),"Neutral catalogue validates")
	var level: Dictionary = content.build(level_id,"green")
	var deployed = State.new(level)
	check(deployed.unit_by_id("neutral-guide") != null and deployed.active(deployed.unit_by_id("neutral-guide")) and level.rules.victory == "protect-neutral","Neutral is deployed and mission configurable")
	var flag_config := {"neutrals":[{"id":"neutral-banner","pieceType":"flag","x":configured.neutrals[0].x,"y":configured.neutrals[0].y}],"victory":"capture-flags","flagGoals":{"player":[{"x":0,"y":7}],"enemy":[{"x":7,"y":0}]}}
	check(content.apply_mechanics({level_id:flag_config}),"Flag catalogue validates")
	var flag_level: Dictionary = content.build(level_id,"green")
	var flag_deployed = State.new(flag_level)
	check(flag_deployed.active(flag_deployed.unit_by_id("neutral-banner")) and flag_level.rules.flagGoals.player.size() == 1,"Flag deploys with configurable goals")
	test_flags()
	test_elimination()
	print("Neutral mechanics failures: ",failures)
	quit(1 if failures else 0)

func flag(id: String,x: int,y: int) -> Dictionary:
	return {"id":id,"team":"neutral","pieceType":"flag","moveProfile":"none","x":x,"y":y,"facing":"north"}

func flag_game():
	return State.new({"board":{"size":8},"rules":{"victory":"capture-flags","flagGoals":{"player":[{"x":0,"y":7}],"enemy":[{"x":7,"y":0}]}},"units":[unit("p","player",0,3,"orthogonal"),unit("e","enemy",3,0,"orthogonal"),flag("a",3,3),flag("b",4,4),flag("c",6,6)]})

func test_flags() -> void:
	var s = flag_game()
	# After the carrier falls, a blocked survivor keeps the match alive.
	s.units.append(unit("blocked","player",0,0))
	s.boardElements = [{"x":0,"y":1,"blocking":true},{"x":1,"y":0,"blocking":true},{"x":1,"y":1,"blocking":true}]
	var first := {"unitId":"p","kind":"capture","targetId":"a","x":3,"y":3}
	check(Moves.legal_actions(s).has(first) and not Moves.legal_actions(s).has({"unitId":"p","kind":"destroy","targetId":"a","x":3,"y":3}),"Flag capture only")
	check(Rules.play(s,first) != null and s.unit_by_id("a").carrierId == "p" and not s.finished,"Capture carries, no points yet")
	check(s.prisoners_at(3,3).is_empty(),"Flags aren't frozen prisoners")
	var clone = s.fork()
	check(Rules.play(clone,{"unitId":"e","kind":"destroy","targetId":"p","x":3,"y":3}) != null and clone.unit_by_id("a").carrierId == "e" and s.unit_by_id("a").carrierId == "p","Destroy transfers only on clone")
	var reply = Rules.play(s,{"unitId":"e","kind":"capture","targetId":"p","x":3,"y":3})
	check(reply != null and s.unit_by_id("a").carrierId == "e","Capture transfers flag")
	check(not s.finished and reply.lifecycle.skippedTeam == "player","Blocked survivor skips a turn without losing")
	check(Rules.play(s,{"unitId":"e","kind":"move","x":7,"y":3}) != null and s.unit_by_id("a").x == 7,"Flag follows movement even after player turn skipped")
	check(Rules.play(s,{"unitId":"e","kind":"move","x":7,"y":0}) != null and s.unit_by_id("a").deliveredBy == "enemy" and s.unit_by_id("a").carrierId == null,"Delivery fixes flag")
	check(Rules.play(s,{"unitId":"e","kind":"move","x":7,"y":1}) != null and s.unit_by_id("a").y == 0 and s.active_at(7,0) == null,"Delivered flag remains fixed and non-blocking")
	var f = s.unit_by_id("b")
	Neutral.advance(s)
	check(f.x == 4 and f.y == 4,"Free flags never move")
	check(Victory.result(s) == null,"One delivered flag does not end three-flag mission")
	f.deliveredBy = "player"
	f.captured = true
	s.unit_by_id("c").deliveredBy = "enemy"
	s.unit_by_id("c").captured = true
	check(Victory.result(s).winner == "enemy","Most delivered flags wins")
	var band = Campaign.next_band(s.units,"test")
	check(band.size() == 1 and band[0].id == "blocked","Only the blocked survivor carries over, never flags")
	var tie = flag_game()
	tie.units.pop_back()
	tie.unit_by_id("a").deliveredBy = "player"
	tie.unit_by_id("b").deliveredBy = "enemy"
	check(Victory.result(tie).winner == null,"Equal flag score draws")

func test_elimination() -> void:
	for mode in ["protect-neutral","capture-flags"]:
		for side in ["player","enemy"]:
			for kind in ["capture","destroy"]:
				var s = flag_game() if mode == "capture-flags" else scenario(mode)
				s.boardElements.clear()
				s.currentTurn = side
				var attacker = s.unit_by_id("p" if side == "player" else "e")
				var target = s.unit_by_id("e" if side == "player" else "p")
				attacker.merge({"x":0,"y":2},true)
				target.merge({"x":1,"y":2},true)
				if mode == "capture-flags":
					# The eliminated side leads on points, even after the last delivery.
					for id in ["a","b"]:
						s.unit_by_id(id).merge({"captured":true,"deliveredBy":target.team},true)
					s.unit_by_id("c").merge({"captured":true,"carrierId":target.id,"x":1,"y":2},true)
					if kind == "capture":
						s.rules().flagGoals[side] = [{"x":1,"y":2}]
				var result = Rules.play(s,{"unitId":attacker.id,"kind":kind,"targetId":target.id,"x":1,"y":2})
				var label = "%s %s %s" % [mode,side,kind]
				check(result != null and s.finished and s.turnResult == {"winner":side,"reason":"elimination"},label+" wins immediately")
				check(result != null and result.lifecycle.skippedTeam == null and s.currentTurn == side,label+" ends before changing turns")
				if mode == "capture-flags" and kind == "capture":
					check(s.unit_by_id("c").deliveredBy == side,label+" also delivered the last flag")
				if mode == "protect-neutral":
					var n = s.unit_by_id("n")
					check(n.x == 3 and n.y == 3,label+" ends before neutral movement")
