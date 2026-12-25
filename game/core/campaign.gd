extends RefCounted

## A campaign is a single connected chain, independent of CSV row order.
## Return an error rather than accepting dangling links, cycles or islands.
static func topology(levels: Dictionary) -> Dictionary:
	var incoming := {}
	for id in levels:
		if levels[id].kind == "campaign":
			incoming[id] = 0
	if incoming.is_empty():
		return {"error":"La campaña necesita al menos un nivel"}
	for id in incoming:
		var next: String = levels[id].next_level_id
		if next.is_empty():
			continue
		if not incoming.has(next):
			return {"error":"Siguiente nivel inválido: "+id+" → "+next}
		incoming[next] += 1
		if incoming[next] > 1:
			return {"error":"Varios predecesores para "+next}
	var roots := []
	for id in incoming:
		if incoming[id] == 0:
			roots.append(id)
	if roots.size() != 1:
		return {"error":"La campaña debe tener un único nivel inicial (sin ciclos ni islas)"}
	var order: Array[String] = []
	var visited := {}
	var current: String = roots[0]
	while not current.is_empty():
		if visited.has(current):
			return {"error":"Ciclo en campaña: "+current}
		visited[current] = true
		order.append(current)
		current = levels[current].next_level_id
	if order.size() != incoming.size():
		return {"error":"Niveles de campaña desconectados o cíclicos"}
	return {"order":order}

static func carry(u: Dictionary) -> Dictionary:
	var out = u.duplicate(true)
	out.merge({"captured":false,"destroyed":false,"capturedBy":null},true)
	out.erase("evolutionState")
	out.erase("inReserve")
	return out

static func next_band(units: Array, level_id: String) -> Array:
	var survivors = []
	var reserves = []
	var recruits = []
	for u in units:
		if u.team == "neutral" or u.get("missionKing",false) or u.get("destroyed",false):
			continue
		if u.get("captured",false):
			if u.get("capturedBy") == "player":
				var recruit = carry(u)
				recruit.id = "player-recruit-%s-%s" % [level_id,u.id]
				recruit.team = "player"
				recruit["recruitedBy"] = "player"
				recruits.append(recruit)
		elif u.team == "player":
			if u.get("inReserve",false):
				reserves.append(carry(u))
			else:
				survivors.append(carry(u))
	var king = false
	var queen = false
	for u in survivors:
		king = king or u.pieceType == "king"
		queen = queen or u.pieceType == "queen"
	for u in survivors:
		if u.get("evolutionProfile") and (u.evolutionProfile != "royal" or (king and queen)):
			u["evolutionStage"] = "evolved"
			u["evolutionState"] = {"shieldCharges":1} if u.evolutionProfile == "rook" else {}
	return survivors + reserves + recruits
