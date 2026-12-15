extends SceneTree

const Levels = preload("res://content/spike_levels.gd")
const Store = preload("res://systems/spike_store.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var rows := Levels.read_levels()
	if rows.size() != 4 or rows[0]["level_id"] != "tutorial-01" or rows[3]["victory"] != "survive":
		_fail("Canonical CSV campaign")
		return
	var path := "user://turn-over-migration-spike-test.json"
	if not Store.save_cell(17, path) or Store.load_cell(path) != 17 or Store.save_cell(64, path):
		_fail("Isolated storage round-trip")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if ProjectSettings.get_setting("application/run/main_scene") != "res://scenes/table_lab.tscn":
		_fail("3D main scene")
		return
	if not load("res://staged/music.mp3") is AudioStream:
		_fail("Staged audio resource")
		return
	print("PASS: real CSV, isolated storage, audio resource and 3D entrypoint")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
