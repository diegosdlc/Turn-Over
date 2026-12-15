extends Control
## Technical probe, not the migrated rules engine or final art.

const Levels = preload("res://content/spike_levels.gd")
const Store = preload("res://systems/spike_store.gd")

var levels: Array[Dictionary] = []
var selected_cell := -1
var cells: Array[Button] = []
var status: Label
var audio: AudioStreamPlayer
var music_button: Button
var storage_ok := false
var table_button: Button

func _ready() -> void:
	levels = Levels.read_levels()
	selected_cell = Store.load_cell()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	var title := Label.new()
	title.text = "TURN OVER / GODOT — M1"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var info := Label.new()
	info.text = "Prueba técnica · %d niveles CSV · laboratorio de reglas disponible" % levels.size()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(info)
	var level_menu := OptionButton.new()
	for row in levels:
		level_menu.add_item("%s — %s pts" % [row["name"], row["point_limit"]])
	column.add_child(level_menu)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(center)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	center.add_child(grid)
	for index in 64:
		var button := Button.new()
		button.custom_minimum_size = Vector2(44, 44)
		button.text = ""
		button.tooltip_text = "Casilla %d, %d" % [index % 8 + 1, index / 8 + 1]
		button.toggle_mode = true
		button.pressed.connect(select_cell.bind(index))
		grid.add_child(button)
		cells.append(button)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	music_button = Button.new()
	music_button.text = "Reproducir música"
	music_button.pressed.connect(_toggle_music)
	column.add_child(music_button)
	var lab_button := Button.new()
	lab_button.text = "Probar motor de reglas"
	lab_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/rules_lab.tscn"))
	column.add_child(lab_button)
	table_button = Button.new()
	table_button.text = "Probar mesa 3D"
	table_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/table_lab.tscn"))
	column.add_child(table_button)
	audio = AudioStreamPlayer.new()
	audio.stream = load("res://staged/music.mp3") as AudioStream
	audio.volume_db = -15.0
	add_child(audio)
	_refresh()
	call_deferred("_report_after_layout")
	table_button.item_rect_changed.connect(func(): call_deferred("_report_after_layout"))

func select_cell(index: int) -> void:
	if index < 0 or index >= cells.size():
		return
	selected_cell = index
	storage_ok = Store.save_cell(index)
	_refresh()
	_report_web()

func _refresh() -> void:
	for i in cells.size():
		cells[i].set_pressed_no_signal(i == selected_cell)
		cells[i].text = "X" if i == selected_cell else ""
	var restored := "sin selección" if selected_cell < 0 else "casilla %d" % selected_cell
	status.text = "Selección: " + restored
	if storage_ok:
		status.text += " · escritura local OK (recarga por verificar)"

func _toggle_music() -> void:
	if audio.stream == null:
		music_button.text = "Audio no disponible"
		return
	if audio.playing:
		audio.stop()
		music_button.text = "Reproducir música"
	else:
		audio.play()
		music_button.text = "Detener música"
	_report_web()

func _report_after_layout() -> void:
	if not OS.has_feature("web"):
		return
	# Containers queue their layout; a deferred call alone can precede the
	# final sort after entering the tree or after the Web canvas resizes.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		_report_web()

func _report_web() -> void:
	if OS.has_feature("web"):
		var state := {"ready": true, "levels": levels.size(), "selected": selected_cell, "write_ok": storage_ok, "audio_loaded": audio.stream != null, "audio_playing": audio.playing}
		var r := table_button.get_global_rect()
		if r.size.x <= 0 or r.size.y <= 0:
			return
		var v := get_viewport().get_visible_rect().size
		state["table_button"] = [r.get_center().x,r.get_center().y]
		state["width"] = v.x
		state["height"] = v.y
		state["table_button_rect"] = [r.position.x,r.position.y,r.size.x,r.size.y]
		JavaScriptBridge.eval("window.turnOverMigrationSpike = " + JSON.stringify(state), true)
