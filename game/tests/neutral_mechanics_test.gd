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
	var capture = scenario("capture-neutral")
	capture.boardElements.clear()
	check(Rules.play(capture,{"unitId":"p","kind":"capture","targetId":"n","x":3,"y":3}) != null and capture.turnResult.winner == "player","Capture neutral wins")
	check(Campaign.next_band(capture.units,"test").size() == 1,"Neutral prisoners never become recruits")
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
	var configured := {"neutrals":[{"id":"neutral-guide","pieceType":"pawn","x":2,"y":3,"goal":{"kind":"flee","team":"enemy"}}],"victory":"protect-neutral","neutralId":"neutral-guide","surviveRounds":3}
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
	print("Neutral mechanics failures: ",failures)
	quit(1 if failures else 0)
