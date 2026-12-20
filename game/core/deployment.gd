extends RefCounted
## Manual deployment rules. Enemy waves are a point partition, not an AI decision.
const Moves = preload("res://core/movement_rules.gd")

static func alternating(s) -> bool:
	return s.phase == "deployment" and s.deploymentMode == "alternating"

static func roster(s,team: String) -> Array:
	return s.units.filter(func(u): return u.team == team and not u.captured and not u.destroyed)

static func placed(s,team: String) -> Array:
	return roster(s,team).filter(func(u): return s.active(u))

static func cost(s,u: Dictionary) -> float:
	if u.get("missionKing",false):
		return 0.0
	return float(s.level.pieceCosts[u.pieceType]["evolved" if u.evolutionStage == "evolved" else "base"])

static func committed(s,u: Dictionary) -> bool:
	return s.deploymentCommittedIds.has(u.id)

static func search_waves(pieces: Array,quota: float,waves: Array,spent: Array,index: int) -> bool:
	if index == pieces.size():
		return pieces.size() < 3 or waves.all(func(w): return not w.is_empty())
	var empty = waves.filter(func(w): return w.is_empty()).size()
	if empty > pieces.size()-index:
		return false
	var p = pieces[index]
	var tried = {}
	for round in 3:
		if spent[round]+p.cost > quota or tried.has(spent[round]):
			continue
		tried[spent[round]] = true
		waves[round].append(p.id)
		spent[round] += p.cost
		if search_waves(pieces,quota,waves,spent,index+1):
			return true
		spent[round] -= p.cost
		waves[round].pop_back()
	return false

static func enemy_plan(s) -> Dictionary:
	var pieces = []
	var total = 0.0
	var largest = 0.0
	for u in roster(s,"enemy"):
		if s.initialEnemyDeploymentIds.has(u.id):
			continue
		var c = cost(s,u)
		pieces.append({"id":u.id,"cost":c})
		total += c
		largest = max(largest,c)
	pieces.sort_custom(func(a,b): return a.cost > b.cost or (a.cost == b.cost and a.id.naturalnocasecmp_to(b.id)<0))
	if pieces.is_empty():
		return {"quota":0,"waves":[[],[],[]]}
	var quota = max(ceil(total/3.0),largest)
	while quota <= total:
		var waves = [[],[],[]]
		if search_waves(pieces,quota,waves,[0.0,0.0,0.0],0):
			return {"quota":quota,"waves":waves}
		quota += 1
	return {"quota":total,"waves":[[],[],[]]}

static func limit(s) -> float:
	var value = s.level.get("deployment",{}).get("pointLimit")
	return float(value) if value != null and value > 0 else INF

static func quota(s,team: String) -> float:
	if not alternating(s):
		return INF
	return float(enemy_plan(s).quota) if team == "enemy" else limit(s)/3.0

static func spent(s,team: String,round_only: bool=false) -> float:
	var sum = 0.0
	for u in placed(s,team):
		if not round_only or not committed(s,u):
			sum += cost(s,u)
	return sum

static func affordable(s,u: Dictionary) -> bool:
	if not u.inReserve:
		return true
	var c = cost(s,u)
	if u.team == s.level.deployment.get("team","player") and spent(s,u.team)+c > limit(s):
		return false
	return not alternating(s) or spent(s,u.team,true)+c <= quota(s,u.team)

static func rows(s,u: Dictionary) -> Array:
	var base: Array = s.level.deployment.get("rows",[]).duplicate()
	if u.team == "enemy" and alternating(s):
		base = s.level.deployment.get("enemyRows",base.map(func(y):return s.size()-1-y)).duplicate()
	if Moves.evolved(u,"knight"):
		for i in 4:
			var y = i if u.team == "enemy" else s.size()-1-i
			if not base.has(y):
				base.append(y)
	return base

static func valid_cell(s,u: Dictionary,x: int,y: int) -> bool:
	if not s.inside(x,y) or not rows(s,u).has(y) or s.blocked(x,y):
		return false
	var occupied = s.active_at(x,y)
	return occupied == null or occupied.id == u.id

static func can_place(s,u: Variant,x: int,y: int) -> bool:
	if s.phase != "deployment" or u == null or u.get("missionKing",false):
		return false
	if alternating(s):
		if u.team != s.deploymentTurn or committed(s,u):
			return false
	elif u.team != s.level.deployment.get("team","player"):
		return false
	return affordable(s,u) and valid_cell(s,u,x,y)

static func place(s,u: Variant,x: int,y: int) -> bool:
	if not can_place(s,u,x,y):
		return false
	u.merge({"inReserve":false,"x":x,"y":y},true)
	return true

static func reserve(s,u: Variant,manual_enemy: bool=false) -> bool:
	if s.phase != "deployment" or u == null or u.get("missionKing",false):
		return false
	if u.team != s.level.deployment.get("team","player") and not (manual_enemy and u.team == "enemy"):
		return false
	if alternating(s) and (u.team != s.deploymentTurn or committed(s,u)):
		return false
	u.merge({"inReserve":true,"x":null,"y":null},true)
	if s.selectedId == u.id:
		s.selectedId = null
	return true

static func record_wave(s,team: String) -> void:
	# On an older save the opponent may already have paid for this wave.
	if alternating(s) and s.deploymentWaveSpent[team][s.deploymentRound-1] == null:
		s.deploymentWaveSpent[team][s.deploymentRound-1] = spent(s,team,true)

# Live wave points include refunds; completed waves are frozen at confirmation.
static func wave_spent(s,team: String,round: int) -> Variant:
	var saved = s.deploymentWaveSpent[team][round-1]
	if saved != null:
		return saved
	if s.phase == "deployment" and round == s.deploymentRound and team == s.deploymentTurn:
		return spent(s,team,true)
	if round > s.deploymentRound or (round == s.deploymentRound and s.deploymentTurn == "player" and team == "enemy"):
		return 0.0
	return null

static func team_budget(s,team: String) -> float:
	if team == "player":
		return limit(s)
	var total := 0.0
	for u in roster(s,team):
		total += cost(s,u)
	return total

static func initial_enemy_points(s) -> float:
	var total := 0.0
	for id in s.initialEnemyDeploymentIds:
		var unit = s.unit_by_id(id)
		if unit != null:
			total += cost(s,unit)
	return total

static func commit_wave(s,team: String) -> void:
	record_wave(s,team)
	for u in placed(s,team):
		if not committed(s,u):
			s.deploymentCommittedIds.append(u.id)

static func enemy_ready(s) -> bool:
	if not alternating(s) or s.deploymentTurn != "enemy":
		return false
	for id in enemy_plan(s).waves[s.deploymentRound-1]:
		if s.unit_by_id(id).inReserve:
			return false
	return true

static func finish_enemy(s) -> bool:
	if not enemy_ready(s):
		return false
	if s.deploymentRound == 3:
		return begin(s)
	commit_wave(s,"enemy")
	s.deploymentRound += 1
	s.deploymentTurn = "player"
	s.selectedId = null
	return true

static func advance(s) -> bool:
	if not can_finish(s):
		return false
	commit_wave(s,"player")
	s.deploymentTurn = "enemy"
	s.selectedId = null
	return true

# The player must commit a valid lineup before the last enemy wave exists.
static func player_ready(s) -> bool:
	var team = s.level.deployment.get("team","player")
	var own = placed(s,team)
	if not own.any(func(u):return not u.get("missionKing",false)) or spent(s,team)>limit(s):
		return false
	var seen = {}
	for u in own:
		if u.x == null or u.y == null or not valid_cell(s,u,int(u.x),int(u.y)):
			return false
		var pos = Vector2i(u.x,u.y)
		if seen.has(pos):
			return false
		seen[pos] = true
	return true

static func complete(s) -> bool:
	if not player_ready(s):
		return false
	if alternating(s):
		if s.deploymentRound != 3 or s.deploymentTurn != "enemy":
			return false
		for u in roster(s,"enemy"):
			if u.inReserve or u.x == null or u.y == null or not valid_cell(s,u,int(u.x),int(u.y)):
				return false
	return true

static func can_finish(s) -> bool:
	var selected = s.unit_by_id(s.selectedId)
	return alternating(s) and s.deploymentTurn == "player" and (selected == null or not selected.inReserve) and (s.deploymentRound < 3 or player_ready(s))

static func begin(s) -> bool:
	var selected = s.unit_by_id(s.selectedId)
	if s.phase != "deployment" or (selected != null and selected.inReserve) or not complete(s):
		return false
	if alternating(s):
		commit_wave(s,"enemy")
	s.deploymentTurn = "player"
	s.phase = "play"
	s.currentTurn = "player"
	s.roundsElapsed = 0
	s.selectedId = null
	s.refresh_team_evolution(true)
	return true
