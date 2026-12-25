extends RefCounted
## Pure enemy decision search. The live state is never mutated.
const State = preload("res://core/combat_state.gd")
const Flags = preload("res://core/flag_rules.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const Victory = preload("res://core/victory.gd")
const VALUES = {"pawn":100,"knight":320,"bishop":320,"rook":500,"queen":900,"king":1000}
const DEFAULT = {"material":1.0,"captured":0.65,"mobility":2.0,"space":4.0,"objective":1.0,"prisoner_safety":0.8,"rescue_potential":0.55,"pursuit":0.0,"threat":0.0,"king_safety":0.0,"survival_target":1350.0,"own_force":95.0,"destroy_bonus":140.0,"center_control":0.0,"development":0.0,"quiet_king":0.0}
const DIFFICULTIES = ["easy","normal","hard"]
var profile: Dictionary = {}
var config: Dictionary = {}
var nodes := 0
var completed_depth := 0
var best_score := -INF
var stopped := false
var cancelled := false
var node_limit := 0
var deadline := 0
var slice_started := 0
var tree: SceneTree
var valid: Callable

static func effective(base: Dictionary, difficulty: String) -> Dictionary:
	var result := base.duplicate(true)
	var depth := int(base.get("depth",2))
	var randomness := float(base.get("randomness",0.08))
	match difficulty:
		"easy":
			depth = maxi(1,depth-2)
			randomness = minf(1.0,randomness+0.12)
		"hard":
			depth = mini(20,depth+2)
			randomness *= 0.5
	result["depth"] = depth
	result["randomness"] = randomness
	return result

func weight(key: String) -> float:
	return float(profile.get(key,DEFAULT[key]))

static func value(unit: Variant) -> float:
	return float(VALUES.get(unit.pieceType,250)) if unit != null else 250.0

static func distance(a: Dictionary,b: Dictionary) -> float:
	return maxf(absf(float(a.x)-float(b.x)),absf(float(a.y)-float(b.y)))

static func active_team(s,team: String) -> Array:
	return s.units.filter(func(u): return u.team == team and s.active(u))

# Cache options using the authoritative rule generator for both sides.
static func all_options(s) -> Dictionary:
	var prior: String = s.currentTurn
	var result := {}
	for team in ["player","enemy"]:
		s.currentTurn = team
		for u in active_team(s,team):
			result[u.id] = Moves.options(s,u)
	s.currentTurn = prior
	return result

static func reachable(s,options: Dictionary,team: String,x: int,y: int,kind: String) -> bool:
	for u in active_team(s,team):
		for op in options.get(u.id,[]):
			if op.x == x and op.y == y and op.kind == kind:
				return true
	return false

static func threats(s,options: Dictionary,team: String) -> int:
	var found := {}
	for u in active_team(s,team):
		for op in options.get(u.id,[]):
			if op.kind == "capture":
				var target = s.active_at(op.x,op.y)
				if target != null and target.team != team:
					found[target.id] = true
	return found.size()

static func proximity(own: Array,targets: Array) -> float:
	if own.is_empty() or targets.is_empty():
		return 0.0
	var total := 0.0
	for target in targets:
		var nearest := INF
		for u in own:
			nearest = minf(nearest,distance(u,target))
		total -= nearest
	return total

func position(s,options: Dictionary,team: String) -> float:
	var middle := (float(s.size())-1.0)/2.0
	var occupied := 0
	var advanced := 0.0
	var controlled := {}
	for u in active_team(s,team):
		if u.pieceType == "king":
			continue
		if absf(u.x-middle)<=0.5 and absf(u.y-middle)<=0.5:
			occupied += 1
		var progress := float(u.y) if team == "enemy" else float(s.size()-1-u.y)
		advanced += clampf(progress-1.0,0.0,maxf(0.0,middle-1.0))
		for op in options.get(u.id,[]):
			if op.kind != "royal-swap" and absf(op.x-middle)<=0.5 and absf(op.y-middle)<=0.5:
				controlled[Vector2i(op.x,op.y)] = true
	return weight("center_control")*(controlled.size()+2*occupied)+weight("development")*advanced

static func space(s,team: String) -> int:
	var total := 0
	for u in active_team(s,team):
		for dy in [-1,0,1]:
			for dx in [-1,0,1]:
				if dx == 0 and dy == 0:
					continue
				var x: int = int(u.x)+dx
				var y: int = int(u.y)+dy
				if s.inside(x,y) and not s.blocked(x,y):
					total += 1
	return total

func evaluate(s,result: Variant) -> float:
	if result != null:
		return 0.0 if result.winner == null else (100000.0 if result.winner == "enemy" else -100000.0)
	var options := all_options(s)
	var enemy := active_team(s,"enemy")
	var player := active_team(s,"player")
	var rules: Dictionary = s.rules()
	var objective: String = rules.get("victory","elimination")
	var aggression := float(config.get("aggression",1.0))
	var total := 0.0
	if objective == "survive" and aggression > 0.0:
		var rounds := maxf(1.0,float(rules.get("surviveRounds",1)))
		var urgency := aggression*(1.0+0.65*clampf(float(s.roundsElapsed)/rounds,0.0,1.0))
		total = -weight("survival_target")*urgency*player.size()+weight("pursuit")*urgency*proximity(enemy,player)
		for u in s.units:
			if u.team == "player" and not u.inReserve:
				if u.destroyed:
					total += weight("destroy_bonus")*urgency
				elif u.captured:
					total += 25.0*urgency
		for u in enemy:
			total += weight("own_force")+value(u)*0.12
		return total+threats(s,options,"enemy")*weight("threat")*urgency
	for u in s.units:
		if u.team == "neutral":
			continue
		var sign := 1.0 if u.team == "enemy" else -1.0
		if s.active(u):
			total += sign*value(u)*weight("material")
			total += sign*options.get(u.id,[]).size()*weight("mobility")
		elif u.captured and not u.destroyed:
			total -= sign*value(u)*weight("captured")
			if u.x == null or u.y == null:
				continue
			if reachable(s,options,u.team,u.x,u.y,"move-frozen"):
				total += sign*value(u)*weight("rescue_potential")
			var captor = s.active_at(u.x,u.y)
			if captor != null and captor.team == u.capturedBy and reachable(s,options,u.team,u.x,u.y,"capture"):
				total += sign*(value(u)+value(captor)*0.5)*weight("prisoner_safety")
	match objective:
		"capture-flags":
			var tally := Flags.tally(s)
			total += 5000.0*(tally.enemy-tally.player)*weight("objective")
			for flag in s.units:
				if flag.team != "neutral" or flag.pieceType != "flag" or flag.get("deliveredBy") != null:
					continue
				var carrier = s.unit_by_id(flag.get("carrierId"))
				if carrier == null:
					total += 120.0*(proximity(enemy,[flag])-proximity(player,[flag]))*weight("objective")
				else:
					var sign_flag := 1.0 if carrier.team == "enemy" else -1.0
					var distance_to_goal := 8.0
					for goal in s.rules().get("flagGoals",{}).get(carrier.team,[]):
						distance_to_goal = minf(distance_to_goal,maxf(absf(carrier.x-goal.x),absf(carrier.y-goal.y)))
					total += sign_flag*(1200.0-100.0*distance_to_goal)*weight("objective")
					if carrier.team == "player":
						total += 150.0*proximity(enemy,[carrier])*weight("objective")
		"protect-neutral":
			var neutral = s.unit_by_id(rules.get("neutralId"))
			if neutral != null and s.active(neutral):
				# Both missions reward the opponent for intercepting the target.
				total += 500.0*proximity(enemy,[neutral])*weight("objective")
		"capture-king":
			total += (1800.0 if Victory.king(s,"enemy") != null else -50000.0)*weight("objective")
		"escort-king":
			var king = Victory.protected_king(s)
			total += (50000.0 if king == null else absf(float(king.y)-float(rules.get("targetRow",0)))*500.0)*weight("objective")
		"survive":
			total += maxf(0.0,float(rules.get("surviveRounds",1))-float(s.roundsElapsed))*80.0*weight("objective")
	total += proximity(enemy,player)*weight("pursuit")
	total += (threats(s,options,"enemy")-threats(s,options,"player"))*weight("threat")
	var own_king = Victory.king(s,"enemy")
	if own_king != null and reachable(s,options,"player",own_king.x,own_king.y,"capture"):
		total -= weight("king_safety")
	total += position(s,options,"enemy")-position(s,options,"player")
	if rules.get("encroachmentStartAction") != null:
		var approaching := minf(1.0,float(s.combatActionsCompleted)/maxf(1.0,float(rules.encroachmentStartAction)))
		total += (space(s,"enemy")-space(s,"player"))*weight("space")*approaching
	return total

func order(s,actions: Array,root: bool = false) -> Array:
	var entries := []
	var safe_kings := {}
	if root and weight("quiet_king")>0:
		var options := all_options(s)
		for u in active_team(s,s.currentTurn):
			var warning = s.pendingClosure
			if u.pieceType == "king" and not (warning != null and warning.x == u.x and warning.y == u.y) and not reachable(s,options,"player" if s.currentTurn == "enemy" else "enemy",u.x,u.y,"capture"):
				safe_kings[u.id] = true
	for i in actions.size():
		var a: Dictionary = actions[i]
		var priority := 0.0
		if a.kind in ["capture","destroy"]:
			var target = s.unit_by_id(a.get("targetId"))
			priority = (10000.0 if target != null and target.get("missionKing",false) else value(target))*10.0-value(s.unit_by_id(a.unitId))+(1.0 if a.kind == "destroy" else 0.0)
		elif a.kind == "move" and safe_kings.has(a.unitId):
			priority = -1.0
		entries.append({"action":a,"priority":priority,"index":i})
	entries.sort_custom(func(a,b): return a.priority>b.priority or (a.priority==b.priority and a.index<b.index))
	return entries.map(func(item):return item.action)

func checkpoint() -> bool:
	if valid.is_valid() and not valid.call():
		cancelled = true
		return false
	if node_limit > 0 and nodes >= node_limit or node_limit == 0 and Time.get_ticks_usec() >= deadline:
		stopped = true
		return false
	if Time.get_ticks_usec()-slice_started >= 4000:
		await tree.process_frame
		slice_started = Time.get_ticks_usec()
		if valid.is_valid() and not valid.call():
			cancelled = true
			return false
		if node_limit == 0 and Time.get_ticks_usec() >= deadline:
			stopped = true
			return false
	return true

func minimax(s,depth: int,alpha: float,beta: float) -> float:
	if not (await checkpoint()):
		return 0.0
	nodes += 1
	var result = s.turnResult if s.turnResult != null else Victory.result(s)
	if result != null or depth <= 0:
		return evaluate(s,result)
	var actions := order(s,Moves.legal_actions(s))
	if actions.is_empty():
		return evaluate(s,result)
	var maximizing: bool = s.currentTurn == "enemy"
	var best := -INF if maximizing else INF
	for action in actions:
		if not (await checkpoint()):
			return 0.0
		var next = s.fork()
		if EngineRules.play(next,action) == null:
			continue
		var score: float = await minimax(next,depth-1,alpha,beta)
		if stopped or cancelled:
			return 0.0
		if maximizing:
			best = maxf(best,score)
			alpha = maxf(alpha,best)
		else:
			best = minf(best,score)
			beta = minf(beta,best)
		if beta <= alpha:
			break
	return best

static func decision_random(s) -> float:
	var stream := State.hash_seed(JSON.stringify([s.matchSeed,"ai"]))
	var seed := State.hash_seed(JSON.stringify([stream,s.currentTurn,s.combatActionsCompleted,s.roundsElapsed]))
	var cursor := (seed+0x6d2b79f5)&0xffffffff
	var t := ((cursor^(cursor>>15))*(cursor|1))&0xffffffff
	t = (t^((t+(((t^(t>>7))*(t|61))&0xffffffff))&0xffffffff))&0xffffffff
	return float((t^(t>>14))&0xffffffff)/4294967296.0

func choose(live,settings: Dictionary,scene_tree: SceneTree,still_valid: Callable = Callable(),budget_nodes: int = 0) -> Variant:
	tree = scene_tree
	valid = still_valid
	config = settings.duplicate(true)
	profile = config.get("profile",{})
	nodes = 0
	completed_depth = 0
	best_score = -INF
	cancelled = false
	stopped = false
	node_limit = maxi(0,budget_nodes)
	slice_started = Time.get_ticks_usec()
	deadline = slice_started+int(config.get("searchBudgetMs",4000))*1000
	if valid.is_valid() and not valid.call():
		cancelled = true
		return null
	if live.finished or live.phase != "play" or live.currentTurn != "enemy" or Victory.result(live) != null:
		return null
	var root = live.fork()
	var actions := order(root,Moves.legal_actions(root),true)
	if actions.is_empty():
		return null
	var fallback: Dictionary = actions[0]
	var completed := []
	var partial := []
	var randomness := float(config.get("randomness",0.0))
	for depth in range(1,int(config.get("depth",2))+1):
		partial = []
		var iteration_best := -INF
		for i in actions.size():
			if not (await checkpoint()):
				break
			var action: Dictionary = actions[i]
			var next = root.fork()
			if EngineRules.play(next,action) == null:
				continue
			# Legacy root pruning: fail-low scores are bounds, never exact candidates.
			var alpha := -INF
			if depth>1 and is_finite(iteration_best):
				var tolerance := 0.0 if randomness==0.0 else absf(iteration_best*randomness+8.0)
				alpha = iteration_best-tolerance-0.0000001
			var score: float = await minimax(next,depth-1,alpha,INF)
			if stopped or cancelled:
				break
			var exact := score>alpha or alpha==-INF
			partial.append({"action":action,"score":score,"index":i,"exact":exact})
			if exact:
				iteration_best = maxf(iteration_best,score)
		if cancelled:
			return null
		partial.sort_custom(func(a,b):return a.score>b.score or (a.score==b.score and a.index<b.index))
		if stopped:
			break
		if partial.is_empty():
			break
		completed = partial.filter(func(item):return item.exact)
		completed_depth = depth
		actions = partial.map(func(item):return item.action)
	var scored := completed if not completed.is_empty() else partial.filter(func(item):return item.exact)
	if scored.is_empty():
		return fallback
	best_score = float(scored[0].score)
	var margin := 0.0 if randomness == 0.0 else absf(best_score*randomness+8.0)
	var candidates := scored.filter(func(item):return item.score>=best_score-margin and (best_score!=100000.0 or item.score==100000.0) and (best_score==-100000.0 or item.score!=-100000.0))
	if weight("quiet_king")>0 and candidates.size()>1 and absf(best_score)<100000.0:
		var options := all_options(root)
		var alternatives := candidates.filter(func(item):
			var u = root.unit_by_id(item.action.unitId)
			var warning = root.pendingClosure
			var quiet: bool = item.action.kind=="move" and u.pieceType=="king" and not (warning!=null and warning.x==u.x and warning.y==u.y) and not reachable(root,options,"player",u.x,u.y,"capture")
			return not quiet and item.score>=best_score-weight("quiet_king"))
		if not alternatives.is_empty():
			candidates = alternatives
	var index := 0 if randomness==0.0 else mini(candidates.size()-1,floori(decision_random(root)*candidates.size()))
	return candidates[index].action
