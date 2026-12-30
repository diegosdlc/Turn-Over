extends RefCounted
const Moves = preload("res://core/movement_rules.gd")
const Victory = preload("res://core/victory.gd")
const State = preload("res://core/combat_state.gd")
const MASK = 0xffffffff

static func on_board(u: Dictionary) -> bool:
	return not u.get("inReserve",false) and not u.get("destroyed",false) and u.x != null and u.y != null

static func has_action(s, team: String) -> bool:
	var original = s.currentTurn
	s.currentTurn = team
	var found = not Moves.legal_actions(s).is_empty()
	s.currentTurn = original
	return found

static func connected(s) -> bool:
	var active_units = []
	var players = []
	var enemies = []
	for u in s.units:
		if on_board(u) and not u.get("captured",false):
			active_units.append(u)
			if u.team == "player":
				players.append(u)
			elif u.team == "enemy":
				enemies.append(u)
	if players.is_empty() or enemies.is_empty():
		return false
	var origin = Vector2i(players[0].x,players[0].y)
	var queue = [origin]
	var visited = {origin:true}
	var index = 0
	while index < queue.size():
		var p = queue[index]
		index += 1
		for d in Moves.ALL:
			var next: Vector2i = p + d
			if s.inside(next.x,next.y) and not s.blocked(next.x,next.y) and not visited.has(next):
				visited[next] = true
				queue.append(next)
	for u in active_units:
		if not visited.has(Vector2i(u.x,u.y)):
			return false
	if s.rules().get("victory") == "escort-king":
		var mission = null
		for u in players:
			if u.get("missionKing",false):
				mission = u
				break
		if mission == null:
			for u in players:
				if u.pieceType == "king":
					mission = u
					break
		if mission == null:
			return false
		for p in queue:
			if p.y == s.rules().get("targetRow",0):
				return true
		return false
	return true

static func destroy_at(s,x: int,y: int) -> Array:
	var ids = []
	for u in s.units:
		if on_board(u) and u.x == x and u.y == y:
			ids.append(u.id)
			u.merge({"destroyed":true,"captured":false,"capturedBy":null,"recruitedBy":null,"inReserve":false,"x":null,"y":null},true)
	return ids

static func can_close(s,x: int,y: int) -> bool:
	if not s.inside(x,y):
		return false
	for u in s.units:
		if u.team == "neutral" and preload("res://core/neutral_zone.gd").contains(u.get("neutralGoal",{}),x,y):
			return false
		if u.team == "neutral" and u.pieceType == "flag" and u.x == x and u.y == y:
			return false
	for side in ["player","enemy"]:
		for cell in s.rules().get("flagGoals",{}).get(side,[]):
			if cell.x == x and cell.y == y:
				return false
	for e in s.boardElements:
		if e.x == x and e.y == y:
			return false
	# Clone rather than mutate the live state during the probe.
	var probe = s.fork()
	probe.boardElements.append({"id":"encroachment-probe","type":"encroachment","blocking":true,"x":x,"y":y})
	destroy_at(probe,x,y)
	# Permanent topology cannot depend upon a temporary movement power.
	probe.power.remaining = 0
	return Victory.result(probe) != null or (connected(probe) and has_action(probe,"player") and has_action(probe,"enemy"))

static func candidates(s) -> Array:
	var occupied = {}
	for u in s.units:
		if on_board(u):
			occupied[Vector2i(u.x,u.y)] = true
	var cells = []
	for y in s.size():
		for x in s.size():
			if not occupied.has(Vector2i(x,y)) and can_close(s,x,y):
				cells.append({"x":x,"y":y})
	return cells

static func next_seed(seed: int) -> int:
	var v = seed & MASK
	if v == 0:
		v = 0x9e3779b9
	v = (v ^ (v << 13)) & MASK
	v = (v ^ (v >> 17)) & MASK
	v = (v ^ (v << 5)) & MASK
	return v

static func announce(s) -> Dictionary:
	if not has_action(s,"player") or not has_action(s,"enemy"):
		s.pendingClosure = null
		return {"status":"deferred"}
	var cells = candidates(s)
	if cells.is_empty():
		s.pendingClosure = null
		return {"status":"trapped"}
	s.encroachmentSeed = next_seed(s.encroachmentSeed)
	s.pendingClosure = cells[s.encroachmentSeed % cells.size()].duplicate()
	s.pendingClosure["forAction"] = s.combatActionsCompleted + 1
	return {"status":"warning","warning":s.pendingClosure}

static func apply(s) -> Dictionary:
	var start = s.rules().get("encroachmentStartAction")
	if start == null or s.phase != "play" or s.finished or (s.combatActionsCompleted < start - 1 and s.pendingClosure == null):
		return {"status":"inactive"}
	var warning = s.pendingClosure
	if warning == null or warning.forAction != s.combatActionsCompleted:
		if warning != null and warning.forAction > s.combatActionsCompleted:
			return {"status":"warning","warning":warning}
		return announce(s)
	if not can_close(s,warning.x,warning.y):
		return announce(s)
	var ids = destroy_at(s,warning.x,warning.y)
	var element = {"id":"encroachment-%d" % s.combatActionsCompleted,"type":"encroachment","blocking":true,"name":"Casilla cerrada","i18nNameKey":"ui.encroachment.blocked","className":"encroachment-blocker","x":warning.x,"y":warning.y,"scale":0.65,"insetX":0.21,"insetY":0.18,"yOffset":-0.05,"fallbackGlyph":"×"}
	s.boardElements.append(element)
	s.pendingClosure = null
	var out = {"status":"blocked","element":element,"destroyedUnitIds":ids}
	if Victory.result(s) != null:
		return out
	var next = announce(s)
	out["nextWarning"] = next.get("warning")
	if next.status == "trapped":
		out["noNextCandidate"] = true
	return out
