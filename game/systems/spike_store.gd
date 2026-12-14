extends RefCounted
## Test-only storage. Never reads or writes production session/progression.
const PATH = "user://turn-over-migration-spike-v1.json"

static func load_cell(path: String = PATH) -> int:
	if not FileAccess.file_exists(path):
		return -1
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	var value: Variant = JSON.parse_string(file.get_as_text())
	if not value is Dictionary or value.get("version") != 1:
		return -1
	var cell: Variant = value.get("cell")
	if not (cell is int or cell is float):
		return -1
	if cell < 0 or cell >= 64 or cell != floor(cell):
		return -1
	return int(cell)

static func save_cell(cell: int, path: String = PATH) -> bool:
	if cell < 0 or cell >= 64:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 1, "cell": cell}))
	file.flush()
	return file.get_error() == OK
