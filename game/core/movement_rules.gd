extends RefCounted
## Canonical action order intentionally matches src/core/rules.js.
const Powers = preload("res://core/faction_powers.gd")
const ORTHO = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
const DIAG = [Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]
const ALL = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1), Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]
const KNIGHT = [Vector2i(1,2), Vector2i(2,1), Vector2i(2,-1), Vector2i(1,-2), Vector2i(-1,-2), Vector2i(-2,-1), Vector2i(-2,1), Vector2i(-1,2)]

static func evolved(u: Dictionary, profile: String) -> bool:
	return u.get("evolutionStage") == "evolved" and u.get("evolutionProfile") == profile

static func square(s, u: Dictionary, x: int, y: int) -> Variant:
	if s.blocked(x,y):
		if u.team != "neutral" and s.destructible_at(x,y) != null:
			return {"x":x,"y":y,"kind":"destroy-obstacle"}
		return null
	var target = s.active_at(x,y)
	if target != null:
		return {"x":x,"y":y,"kind":"capture"} if target.team != u.team else null
	var frozen: Array = s.prisoners_at(x,y)
	if frozen.is_empty():
		return {"x":x,"y":y,"kind":"move"}
	for p in frozen:
		if p.team == u.team:
			return {"x":x,"y":y,"kind":"move-frozen"}
	return null

static func lines(s, u: Dictionary, directions: Array, bounce: bool = false) -> Array:
	var moves = []
	var fly := Powers.flying(s,u)
	var seen = {}
	var last: int = s.size() - 1
	for d in directions:
		var x: int = int(u.x)
		var y: int = int(u.y)
		var dx: int = d.x
		var dy: int = d.y
		var bounced = false
		while true:
			x += dx
			y += dy
			if not s.inside(x,y):
				break
			var op = square(s,u,x,y)
			if op != null:
				var k = "%s:%d,%d" % [op.kind,x,y]
				if not bounce or not seen.has(k):
					moves.append(op)
					seen[k] = true
			if not fly and (s.blocked(x,y) or s.active_at(x,y) != null):
				break
			if bounce:
				var vertical = x == 0 or x == last
				var horizontal = y == 0 or y == last
				if vertical or horizontal:
					if bounced or (vertical and horizontal):
						break
					if vertical:
						dx *= -1
					if horizontal:
						dy *= -1
					bounced = true
	return moves

static func steps(s, u: Dictionary, offsets: Array) -> Array:
	var moves = []
	for d in offsets:
		var x: int = int(u.x) + d.x
		var y: int = int(u.y) + d.y
		if s.inside(x,y):
			var op = square(s,u,x,y)
			if op != null:
				moves.append(op)
	return moves

static func pawn(s, u: Dictionary) -> Array:
	var moves = []
	var forward = -1 if u.team == "player" else 1
	var dirs = [-1,1] if evolved(u,"pawn") else [forward]
	for dy in dirs:
		var x: int = int(u.x)
		var y: int = int(u.y) + dy
		if s.inside(x,y) and not s.blocked(x,y) and s.active_at(x,y) == null:
			var op = square(s,u,x,y)
			if op != null:
				moves.append(op)
		for dx in [-1,1]:
			var nx: int = x + dx
			if s.inside(nx,y) and s.destructible_at(nx,y) != null:
				moves.append({"x":nx,"y":y,"kind":"destroy-obstacle"})
			elif s.inside(nx,y) and not s.blocked(nx,y):
				var target = s.active_at(nx,y)
				if target != null and target.team != u.team:
					moves.append({"x":nx,"y":y,"kind":"capture"})
	return moves

static func options(s, u: Variant) -> Array:
	if u == null or not s.active(u) or u.team == "neutral" or u.team != s.currentTurn:
		return []
	var profile = u.get("moveProfile")
	if evolved(u,"pawn"):
		profile = "pawn"
	elif evolved(u,"bishop"):
		profile = "evolved-bishop"
	var moves: Array = []
	match profile:
		"orthogonal": moves = lines(s,u,ORTHO)
		"diagonal": moves = lines(s,u,DIAG)
		"evolved-bishop": moves = lines(s,u,DIAG,true)
		"queen": moves = lines(s,u,ALL)
		"king": moves = steps(s,u,ALL)
		"knight": moves = steps(s,u,KNIGHT)
		"pawn": moves = pawn(s,u)
	if evolved(u,"royal") and u.pieceType in ["king","queen"] and s.teamEvolution.get(u.team,{}).get("royalSwapCharges",0) > 0:
		var partner = "queen" if u.pieceType == "king" else "king"
		for p in s.units:
			if s.active(p) and p.team == u.team and p.pieceType == partner and evolved(p,"royal"):
				moves.append({"x":p.x,"y":p.y,"kind":"royal-swap","targetId":p.id})
				break
	return moves

static func legal_actions(s) -> Array:
	var actions = []
	for u in s.units:
		for op in options(s,u):
			var action = {"unitId":u.id,"kind":"move","x":op.x,"y":op.y}
			if op.kind == "royal-swap":
				action.kind = op.kind
				action["targetId"] = op.targetId
				actions.append(action)
			elif op.kind == "destroy-obstacle":
				action.kind = op.kind
				actions.append(action)
			elif op.kind == "capture":
				var target = s.active_at(op.x,op.y)
				if target == null:
					continue
				action.kind = "capture"
				action["targetId"] = target.id
				actions.append(action)
				if target.team == "neutral" and target.pieceType == "flag":
					continue
				var destroy = action.duplicate()
				destroy.kind = "destroy"
				actions.append(destroy)
			else:
				actions.append(action)
	return actions
