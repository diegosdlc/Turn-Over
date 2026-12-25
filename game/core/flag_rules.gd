extends RefCounted
## Flags are objective items, not frozen prisoners. Their state lives in units.

static func is_flag(u: Variant) -> bool:
	return u != null and u.team == "neutral" and u.pieceType == "flag"

static func transfer(s,target: Dictionary,actor: Dictionary) -> void:
	for flag in s.units:
		if not is_flag(flag) or flag.get("deliveredBy") != null:
			continue
		if flag.id == target.id or flag.get("carrierId") == target.id:
			flag["carrierId"] = actor.id
			flag["captured"] = true
			flag["capturedBy"] = actor.team

static func sync(s) -> void:
	for flag in s.units:
		if not is_flag(flag) or flag.get("deliveredBy") != null or flag.get("carrierId") == null:
			continue
		var carrier = s.unit_by_id(flag.carrierId)
		if carrier == null or not s.active(carrier):
			continue
		flag.x = carrier.x
		flag.y = carrier.y
		var zones: Array = s.rules().get("flagGoals",{}).get(carrier.team,[])
		if zones.any(func(cell): return cell.x == flag.x and cell.y == flag.y):
			flag["deliveredBy"] = carrier.team
			flag["carrierId"] = null

static func tally(s) -> Dictionary:
	var result := {"player":0,"enemy":0,"total":0}
	for flag in s.units:
		if is_flag(flag):
			result.total += 1
			var side = flag.get("deliveredBy")
			if side in ["player","enemy"]:
				result[side] += 1
	return result

static func result(s) -> Dictionary:
	var score := tally(s)
	var winner = null
	if score.player > score.enemy:
		winner = "player"
	elif score.enemy > score.player:
		winner = "enemy"
	return {"winner":winner,"reason":"flags-delivered"}
