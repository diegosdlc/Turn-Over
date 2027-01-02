extends RefCounted
## Pure encounter state for deployment and combat.
const Powers = preload("res://core/faction_powers.gd")
const MASK = 0xffffffff
var level: Dictionary
var units: Array = []
var boardElements: Array = []
var teamEvolution: Dictionary = {}
var currentTurn = "player"
var phase = "play"
var finished = false
var roundsElapsed = 0
var combatActionsCompleted = 0
var pendingClosure: Variant = null
var encroachmentSeed: int = 0
var matchSeed: int = 0
var turnResult: Variant = null
var selectedId: Variant = null
var powers_enabled := true
var power: Dictionary = {}
var undo_checkpoint: Variant = null
var undo_candidate: Variant = null
var record_power_history := true
# Presentation progress is saved separately from deterministic combat snapshots.
var training_read: Array = []
var deploymentMode = "classic"
var deploymentRound = 1
var deploymentTurn = "player"
var deploymentCommittedIds: Array = []
var initialEnemyDeploymentIds: Array = []
# Null denotes an uncommitted wave (or unknown historical data in an old save).
var deploymentWaveSpent := {"player":[null,null,null],"enemy":[null,null,null]}

func _init(definition: Dictionary = {}, seed: int = -1) -> void:
	level = definition.duplicate(true)
	matchSeed = seed if seed >= 0 else hash_seed(str(level.get("id", "")))
	reset()

static func hash_seed(value: String) -> int:
	var h: int = 2166136261
	for code in value.length():
		var cp := value.unicode_at(code)
		if cp > 0xffff:
			cp = 0xd800 + ((cp - 0x10000) >> 10)
		h = ((h ^ cp) * 16777619) & MASK
	return h

func reset() -> void:
	training_read.clear()
	power = Powers.initial(level)
	undo_checkpoint = null
	undo_candidate = null
	units = level.get("units", []).duplicate(true)
	boardElements = level.get("boardElements", []).duplicate(true)
	currentTurn = "player"
	phase = "deployment" if level.get("deployment") != null else "play"
	finished = false
	roundsElapsed = 0
	combatActionsCompleted = 0
	pendingClosure = null
	encroachmentSeed = matchSeed
	turnResult = null
	for u in units:
		u["evolutionStage"] = null if not u.get("evolutionProfile") else ("evolved" if u.get("evolutionStage") == "evolved" else "base")
		u["evolutionState"] = initial_evolution(u)
		u["inReserve"] = false
		u["captured"] = false
		u["destroyed"] = false
		u["capturedBy"] = null
		u["recruitedBy"] = null
		if u.team == "neutral" and u.pieceType == "flag":
			u["carrierId"] = null
			u["deliveredBy"] = null
	selectedId = null
	deploymentMode = level.get("deployment",{}).get("mode","classic")
	deploymentRound = 1
	deploymentTurn = "player"
	deploymentCommittedIds = []
	initialEnemyDeploymentIds = []
	deploymentWaveSpent = {"player":[null,null,null],"enemy":[null,null,null]}
	if phase == "deployment":
		var d = level.deployment
		var team = d.get("team","player")
		var budgeted = d.get("pointLimit") != null or deploymentMode == "alternating"
		for u in units:
			if u.team == team:
				if u.get("missionKing",false):
					deploymentCommittedIds.append(u.id)
				else:
					u.merge({"x":null,"y":null,"inReserve":budgeted},true)
		if deploymentMode == "alternating":
			var enemies = units.filter(func(u):return u.team=="enemy")
			var fixed = enemies.filter(func(u):return d.get("initialEnemyPieceTypes",["king"]).has(u.pieceType))
			if fixed.is_empty() and not enemies.is_empty():
				fixed = [enemies[0]]
			for u in fixed:
				initialEnemyDeploymentIds.append(u.id)
				deploymentCommittedIds.append(u.id)
			for u in enemies:
				if not initialEnemyDeploymentIds.has(u.id):
					u.merge({"x":null,"y":null,"inReserve":true},true)
	refresh_team_evolution(false)

func refresh_team_evolution(active_only: bool) -> void:
	teamEvolution = {}
	for team in ["player", "enemy"]:
		var king = false
		var queen = false
		for u in units:
			if u.team == team and u.evolutionStage == "evolved" and (active(u) if active_only else not u.inReserve):
				king = king or u.pieceType == "king"
				queen = queen or u.pieceType == "queen"
		teamEvolution[team] = {"royalSwapCharges": 1 if king and queen else 0}

static func initial_evolution(u: Dictionary) -> Variant:
	if u.get("evolutionStage") != "evolved":
		return null
	var defaults = {"shieldCharges": 1} if u.get("evolutionProfile") == "rook" else {}
	var extra = u.get("evolutionState")
	if extra is Dictionary:
		defaults.merge(extra.duplicate(true), true)
	return defaults

func size() -> int:
	return int(level.get("board", {}).get("size", 8))

func rules() -> Dictionary:
	return level.get("rules", {})

static func physical(u: Variant) -> bool:
	return u != null and not u.get("captured", false) and not u.get("destroyed", false) and not u.get("inReserve", false)

func mission_king() -> Variant:
	for u in units:
		if u.team == "player" and u.get("missionKing", false):
			return u
	return null

func active(u: Variant) -> bool:
	if not physical(u):
		return false
	if phase == "deployment" or finished:
		return true
	var victory = rules().get("victory", "elimination")
	if victory == "escort-king":
		var king = mission_king()
		if king != null:
			if not physical(king):
				king = null
		else:
			for p in units:
				if physical(p) and p.team == "player" and p.pieceType == "king":
					king = p
					break
		if king == null and u.team == "player":
			return false
		if king != null and king.y == rules().get("targetRow", 0) and u.team == "enemy":
			return false
	if victory == "survive" and roundsElapsed >= max(1, int(rules().get("surviveRounds", 1))) and u.team == "enemy":
		return false
	return true

func unit_by_id(id: Variant) -> Variant:
	for u in units:
		if u.id == id:
			return u
	return null

func active_at(x: int, y: int) -> Variant:
	for u in units:
		if active(u) and u.x == x and u.y == y:
			return u
	return null

func prisoners_at(x: int, y: int) -> Array:
	var result = []
	for u in units:
		if u.pieceType != "flag" and u.get("captured", false) and not u.get("destroyed", false) and u.x == x and u.y == y:
			result.append(u)
	return result

func blocked(x: int, y: int) -> bool:
	for e in boardElements:
		if e.get("blocking", false) and e.x == x and e.y == y:
			return true
	return false

func destructible_at(x: int, y: int) -> Variant:
	for e in boardElements:
		if e.get("blocking",false) and e.get("destructible",false) and e.get("type") != "encroachment" and e.x == x and e.y == y:
			return e
	return null

func inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < size() and y < size()

func snapshot() -> Dictionary:
	return {"units": units.duplicate(true), "boardElements": boardElements.duplicate(true), "teamEvolution": teamEvolution.duplicate(true), "currentTurn": currentTurn, "phase": phase, "finished": finished, "roundsElapsed": roundsElapsed, "combatActionsCompleted": combatActionsCompleted, "pendingClosure": pendingClosure.duplicate(true) if pendingClosure is Dictionary else null, "encroachmentSeed": encroachmentSeed, "turnResult": turnResult.duplicate(true) if turnResult is Dictionary else null}

func restore(data: Dictionary) -> void:
	var copy = data.duplicate(true)
	for key in copy:
		set(key, copy[key])
	# JSON numbers arrive as floats. The arena seed must stay an integer.
	encroachmentSeed = int(encroachmentSeed)

func fork():
	var other = get_script().new(level, matchSeed)
	other.restore(snapshot())
	other.power = power.duplicate(true)
	other.powers_enabled = powers_enabled
	other.record_power_history = false
	other.selectedId = selectedId
	other.deploymentMode = deploymentMode
	other.deploymentRound = deploymentRound
	other.deploymentTurn = deploymentTurn
	other.deploymentCommittedIds = deploymentCommittedIds.duplicate()
	other.initialEnemyDeploymentIds = initialEnemyDeploymentIds.duplicate()
	other.deploymentWaveSpent = deploymentWaveSpent.duplicate(true)
	return other

func change_turn() -> void:
	if currentTurn == "player":
		Powers.own_turn_ended(self)
	currentTurn = "enemy" if currentTurn == "player" else "player"
