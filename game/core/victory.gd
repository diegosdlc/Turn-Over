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
		"protect-neutral", "capture-neutral":
			var neutral = s.unit_by_id(s.rules().get("neutralId"))
			if neutral == null or neutral.team != "neutral":
				return {"winner":"enemy","reason":"neutral-missing"}
			if neutral.get("captured",false):
				var success: bool = type == "capture-neutral" and neutral.capturedBy == "player"
				return {"winner":"player" if success else "enemy","reason":"neutral-captured"}
			if neutral.get("destroyed",false):
				return {"winner":"enemy","reason":"neutral-destroyed"}
			var goal: Dictionary = neutral.get("neutralGoal",{})
			if goal.get("kind") == "reach" and neutral.x == goal.x and neutral.y == goal.y:
				return {"winner":"player" if type == "protect-neutral" else "enemy","reason":"neutral-escaped"}
			if not alive(s,"player"):
				return {"winner":"enemy","reason":"elimination"}
			if type == "protect-neutral" and goal.get("kind") == "flee" and s.roundsElapsed >= int(s.rules().get("surviveRounds",1)):
				return {"winner":"player","reason":"neutral-protected"}
			return null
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
