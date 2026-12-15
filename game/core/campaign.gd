extends RefCounted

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
		if u.get("missionKing",false) or u.get("destroyed",false):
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
