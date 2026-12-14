extends RefCounted
## M1 probe only: read the real campaign catalogue; not the production balance validator.

const PATH = "res://staged/levels.txt"
const REQUIRED = ["level_id", "name", "victory", "point_limit"]

static func read_levels() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Missing staged campaign CSV; run scripts/stage-godot-content.py")
		return rows
	var headers := file.get_csv_line()
	if not headers.is_empty():
		headers[0] = headers[0].trim_prefix("\ufeff")
	for field in REQUIRED:
		if not headers.has(field):
			push_error("Missing CSV column: " + field)
			return []
	var seen := {}
	while file.get_position() < file.get_length():
		var cells := file.get_csv_line()
		if cells.size() == 1 and cells[0].strip_edges().is_empty():
			continue
		if cells.size() != headers.size():
			push_error("Invalid campaign CSV row length")
			return []
		var row := {}
		for i in headers.size():
			row[headers[i]] = cells[i]
		var id: String = row["level_id"]
		if id.is_empty() or seen.has(id) or not String(row["point_limit"]).is_valid_int():
			push_error("Invalid or duplicate campaign ID/budget")
			return []
		seen[id] = true
		rows.append(row)
	return rows
