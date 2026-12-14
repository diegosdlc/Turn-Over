extends RefCounted

static func alive(s, team: String) -> bool:
	for u in s.units:
		if u.team == team and s.active(u):
			return true
	return false

static func king(s, team: String) -> Variant:
	for u in s.units:
		if u.team == team and u.pieceType == "king" and s.active(u):
			return u
	return null

static func protected_king(s) -> Variant:
	var mission = s.mission_king()
	if mission != null:
		return mission if s.active(mission) else null
	return king(s,"player")

static func eliminated(s) -> Variant:
	if not alive(s,"player"):
		return {"winner":"enemy","reason":"elimination"}
	if not alive(s,"enemy"):
		return {"winner":"player","reason":"elimination"}
	return null

static func result(s) -> Variant:
	var type = s.rules().get("victory","elimination")
	match type:
		"capture-king":
			if king(s,"enemy") == null:
				return {"winner":"player","reason":"king-captured"}
			return eliminated(s)
		"escort-king":
			var escort = protected_king(s)
			if escort == null:
				return {"winner":"enemy","reason":"king-captured"}
			if escort.y == s.rules().get("targetRow",0):
				return {"winner":"player","reason":"king-escaped"}
			if not alive(s,"enemy"):
				return {"winner":"player","reason":"elimination"}
			return null
		"survive":
			if s.mission_king() != null and protected_king(s) == null:
				return {"winner":"enemy","reason":"king-captured"}
			if not alive(s,"player"):
				return {"winner":"enemy","reason":"elimination"}
			if s.roundsElapsed >= max(1,int(s.rules().get("surviveRounds",1))):
				return {"winner":"player","reason":"survived"}
			if not alive(s,"enemy"):
				return {"winner":"player","reason":"elimination"}
			return null
	return eliminated(s)
