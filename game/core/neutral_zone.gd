extends RefCounted
## Existing single-cell reach actions remain valid in levels and old saves.
static func contains(goal: Dictionary,x: int,y: int) -> bool:
	if goal.get("kind") != "reach":
		return false
	if not goal.has("cells"):
		return goal.x == x and goal.y == y
	for cell in goal.cells:
		if cell.x == x and cell.y == y:
			return true
	return false
