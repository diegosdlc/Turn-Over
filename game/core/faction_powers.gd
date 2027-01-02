extends RefCounted
## Pure, player-only encounter commands. No scene nodes or recursive history.
const Zone = preload("res://core/neutral_zone.gd")
const DEFAULTS = {"green":2,"red":3,"yellow":1}

static func initial(level: Dictionary) -> Dictionary:
	var faction: String = level.get("teams",{}).get("player","")
	var configs: Dictionary = level.get("factionPowers",{})
	var config: Dictionary = configs.get(faction,level.get("factionPower",{}))
	if not DEFAULTS.has(faction) or not config.get("enabled",true):
		return {"faction":"","charges":0,"duration":0,"remaining":0,"placed":false}
	return {"faction":faction,"charges":maxi(0,int(config.get("charges",DEFAULTS[faction]))),"duration":maxi(1,int(config.get("duration",2))),"remaining":0,"placed":false}

# The global preference never replenishes charges or removes placed terrain.
static func set_enabled(s, enabled: bool) -> void:
	s.powers_enabled = enabled
	if not enabled:
		s.power.remaining = 0
		s.undo_checkpoint = null
		s.undo_candidate = null

static func available(s) -> bool:
	if s == null or not s.powers_enabled or s.phase != "play" or s.finished or s.currentTurn != "player" or s.power.charges <= 0:
		return false
	match s.power.faction:
		"yellow": return s.power.remaining == 0
		"red": return not s.power.placed
		"green": return s.undo_checkpoint != null and s.undo_candidate == null
	return false

static func flying(s,u: Dictionary) -> bool:
	return s.powers_enabled and s.phase == "play" and not s.finished and u.team == "player" and s.power.faction == "yellow" and s.power.remaining > 0

static func can_place(s,x: int,y: int) -> bool:
	if not available(s) or s.power.faction != "red" or not s.inside(x,y):
		return false
	if s.pendingClosure != null and s.pendingClosure.x == x and s.pendingClosure.y == y:
		return false
	for u in s.units:
		if not u.get("destroyed",false) and not u.get("inReserve",false) and u.x == x and u.y == y:
			return false
		if u.team == "neutral" and Zone.contains(u.get("neutralGoal",{}),x,y):
			return false
	for e in s.boardElements:
		if e.x == x and e.y == y:
			return false
	var rules: Dictionary = s.rules()
	if rules.get("victory") == "escort-king" and y == rules.get("targetRow",0):
		return false
	for side in ["player","enemy"]:
		for cell in rules.get("flagGoals",{}).get(side,[]):
			if cell.x == x and cell.y == y:
				return false
	var deployment: Dictionary = s.level.get("deployment",{})
	var rows: Array = deployment.get("rows",[])
	var enemy_rows: Array = deployment.get("enemyRows",rows.map(func(row): return s.size()-1-row)) if deployment.get("mode") == "alternating" else []
	if rows.has(y) or enemy_rows.has(y):
		return false
	for cell in rules.get("protectedCells",[]):
		if cell.x == x and cell.y == y:
			return false
	return true

static func activate(s,x: int=-1,y: int=-1) -> bool:
	if not available(s):
		return false
	match s.power.faction:
		"yellow":
			s.power.remaining = s.power.duration
		"red":
			if not can_place(s,x,y):
				return false
			# Charges decrease monotonically; IDs cannot be reused after destruction.
			var id := "tolias-power-%d" % s.power.charges
			while s.boardElements.any(func(e): return e.get("id") == id):
				id += "-created"
			s.boardElements.append({"id":id,"type":"faction-obstacle","blocking":true,"destructible":true,"x":x,"y":y})
			s.power.placed = true
		"green":
			var checkpoint: Dictionary = s.undo_checkpoint
			s.restore(checkpoint)
			s.undo_checkpoint = null
			s.selectedId = null
		_: return false
	s.power.charges -= 1
	return true

static func before_player_action(s) -> void:
	if s.powers_enabled and s.record_power_history and s.power.faction == "green" and s.power.charges > 0:
		# Captured before the only ordinary action of the turn, after validation.
		s.undo_candidate = s.snapshot()
		s.undo_checkpoint = null

static func own_turn_ended(s) -> void:
	if s.undo_candidate != null:
		s.undo_checkpoint = s.undo_candidate
		s.undo_candidate = null
	if s.power.remaining > 0:
		s.power.remaining -= 1
	s.power.placed = false

static func terminal(s) -> void:
	s.undo_checkpoint = null
	s.undo_candidate = null
	s.power.remaining = 0
	s.power.placed = false
