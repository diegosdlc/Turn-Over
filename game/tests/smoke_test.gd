extends SceneTree

const Levels = preload("res://content/spike_levels.gd")
const Store = preload("res://systems/spike_store.gd")
const Scene = preload("res://scenes/spike.tscn")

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
	var scene = Scene.instantiate()
	root.add_child(scene)
	await process_frame
	if scene.cells.size() != 64 or scene.audio.stream == null:
		_fail("Scene grid and audio")
		return
	scene.cells[5].pressed.emit()
	if scene.selected_cell != 5 or not scene.cells[5].button_pressed or not scene.storage_ok:
		_fail("Button signal, selection, storage")
		return
	scene.queue_free()
	await process_frame
	var reopened = Scene.instantiate()
	root.add_child(reopened)
	await process_frame
	if reopened.selected_cell != 5:
		_fail("Scene restores isolated spike selection")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.PATH))
	print("PASS: real CSV, grid, input signal, audio resource, storage")
	quit(0)

func _fail(message: String) -> void:
	push_error("FAIL: " + message)
	quit(1)
