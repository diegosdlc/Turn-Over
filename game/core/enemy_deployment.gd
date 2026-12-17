extends RefCounted
## Deterministic opponent deployment, ported from the legacy DeploymentAI.
const Deploy = preload("res://core/deployment.gd")
const PRIORITY = {"king":0,"queen":4,"rook":3,"bishop":3,"knight":3,"pawn":2}

static func priority(s,u: Dictionary) -> int:
	return int(PRIORITY.get(u.pieceType,1))+(2 if s.rules().get("victory")=="escort-king" and u.pieceType=="knight" else 0)

static func cell_score(s,u: Dictionary,x: int,y: int) -> float:
	var size: int = s.size()
	var objective: String = s.rules().get("victory","elimination")
	var centrality := float(size)-absf(float(x)-(float(size)-1.0)/2.0)
	var behind := (size-y)*1.6 if u.pieceType=="king" else y*0.7
	var player_distance := float(size)
	var spread := INF
	var king = null
	for p in Deploy.placed(s,"player"):
		player_distance = minf(player_distance,absf(float(p.x-x))+absf(float(p.y-y)))
	for e in Deploy.placed(s,"enemy"):
		spread = minf(spread,absf(float(e.x-x))+absf(float(e.y-y)))
		if e.pieceType=="king" and king==null:
			king = e
	var cover := -absf(float(king.x-x))*0.3 if king!=null and u.pieceType!="king" else 0.0
	return centrality+behind+(y*1.5 if objective=="escort-king" else 0.0)-(player_distance if objective=="survive" else 0.0)+minf(spread,3.0)*0.3+cover-(maxf(0.0,5.0-player_distance)*0.7 if u.pieceType=="king" else 0.0)

static func place_wave(s) -> bool:
	if not Deploy.alternating(s) or s.deploymentTurn!="enemy":
		return false
	var ids: Array = Deploy.enemy_plan(s).waves[s.deploymentRound-1]
	var remaining := []
	for id in ids:
		var u = s.unit_by_id(id)
		if u==null:
			return false
		if u.inReserve:
			remaining.append(u)
	remaining.sort_custom(func(a,b):return priority(s,a)>priority(s,b) or (priority(s,a)==priority(s,b) and ids.find(a.id)<ids.find(b.id)))
	for u in remaining:
		var placed := false
		for original in s.level.units:
			if original.id==u.id and original.team=="enemy":
				placed = Deploy.place(s,u,int(original.x),int(original.y))
				break
		if placed:
			continue
		var best := -INF
		var cell := Vector2i(-1,-1)
		for y in s.size():
			for x in s.size():
				if Deploy.can_place(s,u,x,y):
					var score := cell_score(s,u,x,y)
					if score>best:
						best = score
						cell = Vector2i(x,y)
		if cell.x<0 or not Deploy.place(s,u,cell.x,cell.y):
			return false
	return true
