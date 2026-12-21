extends RefCounted
const Flags = preload("res://core/flag_rules.gd")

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
		"capture-flags":
			var tally := Flags.tally(s)
			if tally.total > 0 and tally.player+tally.enemy == tally.total:
				return Flags.result(s)
			# No survivors cannot carry or recover another flag.
			if not alive(s,"player") and not alive(s,"enemy"):
				return Flags.result(s)
			return null
		"protect-neutral":
			var neutral = s.unit_by_id(s.rules().get("neutralId"))
			if neutral == null or neutral.team != "neutral":
				return {"winner":"enemy","reason":"neutral-missing"}
			if neutral.get("captured",false):
				return {"winner":"enemy","reason":"neutral-captured"}
			if neutral.get("destroyed",false):
				return {"winner":"enemy","reason":"neutral-destroyed"}
			var goal: Dictionary = neutral.get("neutralGoal",{})
			if goal.get("kind") == "reach" and neutral.x == goal.x and neutral.y == goal.y:
				return {"winner":"player","reason":"neutral-escaped"}
			if not alive(s,"player"):
				return {"winner":"enemy","reason":"elimination"}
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
