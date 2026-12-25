extends RefCounted
## Deterministic, non-combat movement. One king-like step per neutral per round.
const Moves = preload("res://core/movement_rules.gd")

static func empty(s,p: Vector2i) -> bool:
	return s.inside(p.x,p.y) and not s.blocked(p.x,p.y) and s.active_at(p.x,p.y) == null and s.prisoners_at(p.x,p.y).is_empty()

static func route(s, origin: Vector2i, goal: Dictionary) -> Vector2i:
	if preload("res://core/neutral_zone.gd").contains(goal,origin.x,origin.y):
		return origin
	var queue := [origin]
	var first := {origin:origin}
	var cursor := 0
	while cursor < queue.size():
		var p: Vector2i = queue[cursor]
		cursor += 1
		for d in Moves.ALL:
			var next: Vector2i = p+d
			if first.has(next) or not empty(s,next):
				continue
			first[next] = next if p == origin else first[p]
			if preload("res://core/neutral_zone.gd").contains(goal,next.x,next.y):
				return first[next]
			queue.append(next)
	return origin

static func safety(s,p: Vector2i,team: String) -> float:
	var nearest := INF
	for u in s.units:
		if u.team == team and s.active(u):
			nearest = minf(nearest,maxi(absi(p.x-int(u.x)),absi(p.y-int(u.y))))
	return nearest

static func advance(s) -> void:
	for u in s.units:
		if u.team != "neutral" or u.pieceType != "king" or not s.active(u):
			continue
		var origin := Vector2i(u.x,u.y)
		var dest := origin
		var goal: Dictionary = u.get("neutralGoal",{})
		match goal.get("kind"):
			"reach":
				dest = route(s,origin,goal)
			"flee":
				var best := safety(s,origin,goal.team)
				for d in Moves.ALL:
					var next: Vector2i = origin+d
					if empty(s,next):
						var score := safety(s,next,goal.team)
						if score > best:
							best = score
							dest = next
		if dest != origin:
			u.x = dest.x
			u.y = dest.y
			if dest.y != origin.y:
				u.facing = "north" if dest.y < origin.y else "south"
