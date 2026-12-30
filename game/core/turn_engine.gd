extends RefCounted
const Powers = preload("res://core/faction_powers.gd")
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const Victory = preload("res://core/victory.gd")
const Arena = preload("res://core/arena.gd")
const Neutral = preload("res://core/neutral_ai.gd")
const Flags = preload("res://core/flag_rules.gd")

static func release_prisoner(s,x: int,y: int,team: String) -> void:
	for p in s.prisoners_at(x,y):
		if p.team == team:
			p.captured = false
			p.capturedBy = null
			break

static func face(s,u: Dictionary,from: Vector2i,to: Vector2i) -> void:
	var projection = s.level.get("board",{}).get("projection",{})
	var dx: float = (to.x-from.x) * projection.get("xAxis",{}).get("y",1)
	var dy: float = (to.y-from.y) * projection.get("yAxis",{}).get("y",1)
	if abs(dx+dy) > max(abs(dx),abs(dy))*0.02:
		u["facing"] = "north" if dx+dy < 0 else "south"

static func move_to(s,u: Dictionary,from: Vector2i,to: Vector2i) -> void:
	u.x = to.x
	u.y = to.y
	if u.get("evolutionProfile") == "pawn" and u.get("evolutionStage") != "evolved" and to.y == (0 if u.team == "player" else s.size()-1):
		u.evolutionStage = "evolved"
		u.evolutionState = State.initial_evolution(u)
	face(s,u,from,to)

static func shield(s,u: Dictionary,target: Dictionary) -> bool:
	if not Moves.evolved(target,"rook") or not target.get("evolutionState") is Dictionary or target.evolutionState.get("shieldCharges",0) < 1:
		return false
	target.evolutionState.shieldCharges -= 1
	var from = Vector2i(u.x,u.y)
	var pos = Vector2i(target.x,target.y)
	var diff = pos-from
	var to = pos + Vector2i(signi(diff.x),signi(diff.y))
	if s.inside(to.x,to.y) and not s.blocked(to.x,to.y):
		var blocked = false
		for p in s.units:
			if (State.physical(p) or (p.get("captured",false) and not p.get("destroyed",false))) and p.x == to.x and p.y == to.y:
				blocked = true
				break
		if not blocked:
			release_prisoner(s,from.x,from.y,u.team)
			move_to(s,u,from,to)
	return true

static func apply_action(s,action: Variant) -> Variant:
	if s.finished or s.phase != "play" or not action is Dictionary:
		return null
	var valid = null
	for a in Moves.legal_actions(s):
		if a.unitId == action.get("unitId") and a.kind == action.get("kind") and a.x == action.get("x") and a.y == action.get("y") and a.get("targetId") == action.get("targetId"):
			valid = a
			break
	if valid == null:
		return null
	if s.currentTurn == "player":
		Powers.before_player_action(s)
	var u = s.unit_by_id(valid.unitId)
	var target = s.unit_by_id(valid.get("targetId"))
	var origin = Vector2i(u.x,u.y)
	var dest = Vector2i(valid.x,valid.y)
	var rejected = false
	if valid.kind == "royal-swap":
		u.x = dest.x
		u.y = dest.y
		target.x = origin.x
		target.y = origin.y
		face(s,u,origin,dest)
		face(s,target,dest,origin)
		s.teamEvolution[u.team].royalSwapCharges -= 1
	elif valid.kind in ["capture","destroy"] and shield(s,u,target):
		rejected = true
	else:
		release_prisoner(s,origin.x,origin.y,u.team)
		if valid.kind in ["capture","destroy"]:
			target.captured = valid.kind == "capture"
			target.destroyed = not target.captured
			target.capturedBy = u.team if target.captured else null
			target.x = dest.x if target.captured else null
			target.y = dest.y if target.captured else null
			Flags.transfer(s,target,u)
		if valid.kind == "destroy-obstacle":
			s.boardElements.erase(s.destructible_at(dest.x,dest.y))
		move_to(s,u,origin,dest)
	Flags.sync(s)
	if u.team == "enemy":
		s.roundsElapsed += 1
	s.combatActionsCompleted += 1
	return {"action":valid,"from":{"x":origin.x,"y":origin.y},"to":{"x":u.x,"y":u.y},"rejected":rejected}

static func terminal(s,result: Dictionary,skipped: Variant = null) -> Dictionary:
	s.turnResult = result
	s.finished = true
	Powers.terminal(s)
	return {"status":"finished","result":result,"skippedTeam":skipped}

static func resolve(s) -> Dictionary:
	if s.finished or s.phase != "play":
		return {"status":"inactive"}
	var result = Victory.result(s)
	if result != null:
		return terminal(s,result)
	var count = Moves.legal_actions(s).size()
	if count > 0:
		return {"status":"ready","skippedTeam":null,"legalCount":count}
	var skipped = s.currentTurn
	if skipped == "player":
		# A skipped turn must not leave an older turn available to rewind.
		s.undo_checkpoint = null
		s.undo_candidate = null
	s.selectedId = null
	if skipped == "enemy" and s.rules().get("victory") in ["survive","protect-neutral","capture-flags"]:
		s.roundsElapsed += 1
	if skipped == "enemy":
		Neutral.advance(s)
	s.change_turn()
	result = Victory.result(s)
	if result != null:
		return terminal(s,result,skipped)
	count = Moves.legal_actions(s).size()
	if count > 0:
		return {"status":"ready","skippedTeam":skipped,"legalCount":count}
	if s.rules().get("victory") == "capture-flags":
		return terminal(s,Flags.result(s),skipped)
	return terminal(s,{"winner":null,"reason":"no-legal-actions"},skipped)

static func complete(s) -> Dictionary:
	if s.finished or s.phase != "play":
		return {"status":"inactive"}
	s.selectedId = null
	var result = Victory.result(s)
	if result != null:
		return terminal(s,result)
	var closure = Arena.apply(s)
	result = Victory.result(s)
	if result != null:
		return terminal(s,result)
	if closure.status == "trapped" or closure.get("noNextCandidate",false):
		if s.rules().get("victory") == "capture-flags":
			return terminal(s,Flags.result(s))
		return terminal(s,{"winner":"enemy","reason":"encroachment"})
	if s.currentTurn == "enemy":
		Neutral.advance(s)
		result = Victory.result(s)
		if result != null:
			return terminal(s,result)
	s.change_turn()
	return resolve(s)

static func play(s,action: Variant) -> Variant:
	var transition = apply_action(s,action)
	if transition == null:
		return null
	return {"transition":transition,"lifecycle":complete(s)}

static func activate_power(s,x: int=-1,y: int=-1) -> bool:
	if not Powers.activate(s,x,y):
		return false
	# A free terrain placement can leave no ordinary move; use the existing resolver.
	if s.power.faction == "red":
		resolve(s)
	return true
