extends Control

signal selection_changed
signal finished(index: int)

const STORIES = {
	"green": ["Kundora", "Los archimagos comparten la luz del sol. Sus monjes vigilan las diagonales."],
	"red": ["Tolias Sol", "Las dríades del Gran Bosque confían sus caminos a los hombres árbol."],
	"yellow": ["Yg Gwol Tsung", "Los jinetes de la estepa montan grifos para saltar sobre las líneas enemigas."]
}
var selected := -1
var groups: Array[Button] = []
var confirm := Button.new()
var back := Button.new()
var motion: Tween
var locked := false

func setup(board, catalogue, factions: Array) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("20140975")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout := Control.new()
	add_child(layout)
	layout.set_anchors_preset(PRESET_CENTER)
	layout.offset_left = -480
	layout.offset_top = -320
	layout.size = Vector2(960,640)
	letter(layout,"Elige tu banda",0,20,960,52,32,Color.ANTIQUE_WHITE)
	for i in factions.size():
		var key: String = factions[i]
		var band: Array = catalogue.starting_band(key)
		var group := Button.new()
		group.flat = true
		group.size = Vector2(282,410)
		group.pivot_offset = group.size/2
		group.position = Vector2(29+i*310,90 if i == 1 else 112)
		group.pressed.connect(choose.bind(i))
		layout.add_child(group)
		groups.append(group)
		preview(group,board,band)
		var paper := Panel.new()
		paper.mouse_filter = MOUSE_FILTER_IGNORE
		paper.position = Vector2(5,195)
		paper.size = Vector2(272,215)
		var ink: Color = board.FACTION[key].darkened(0.45)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f5e6c6")
		style.border_color = ink
		style.set_border_width_all(3)
		style.border_width_top = 9
		style.shadow_size = 8
		style.shadow_offset = Vector2(3,5)
		paper.add_theme_stylebox_override("panel",style)
		group.add_child(paper)
		letter(paper,STORIES[key][0],8,15,256,38,25,ink)
		letter(paper,STORIES[key][1],14,54,244,105,17,Color("382818"))
		letter(paper,"Pieza inicial · "+band.back().name,6,162,260,40,19,ink)
	for button in [back,confirm]:
		layout.add_child(button)
		button.size = Vector2(210,52)
		button.add_theme_font_size_override("font_size",19)
	back.position = Vector2(375,568)
	back.text = "Volver"
	back.pressed.connect(cancel)
	confirm.position = Vector2(495,568)
	confirm.text = "Sellar elección"
	confirm.hide()
	confirm.pressed.connect(accept)

func preview(group: Button, board, band: Array) -> void:
	var holder := SubViewportContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.scale = Vector2.ONE*0.5
	group.add_child(holder)
	var view := SubViewport.new()
	view.size = Vector2i(564,390)
	view.transparent_bg = true
	view.own_world_3d = true
	holder.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.85
	camera.position = Vector3(0,4,5)
	camera.look_at(Vector3(0,0.42,0))
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-48,-35,0)
	var positions := [Vector3(-0.57,0,-0.56),Vector3(0.57,0,-0.56),Vector3(-0.63,0,0.7),Vector3(0.63,0,0.7)]
	var models := Node3D.new()
	view.add_child(models)
	for i in band.size():
		var piece: Node3D = board.make_piece(band[i],false,models)
		piece.position = positions[i]
		piece.rotation.y = PI
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func letter(parent: Control, value: String, x: int, y: int, w: int, h: int, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	label.add_theme_font_override("font",preload("res://manual/fonts/alegreya/Alegreya.ttf"))
	label.text = value
	label.position = Vector2(x,y)
	label.size = Vector2(w,h)
	parent.add_child(label)

func choose(index: int) -> void:
	if locked:
		return
	selected = index
	confirm.visible = index >= 0
	back.position.x = 255 if confirm.visible else 375
	selection_changed.emit()
	if motion:
		motion.kill()
	motion = create_tween().set_parallel()
	for i in groups.size():
		var active := i == index
		var faded := index >= 0 and not active
		motion.tween_property(groups[i],"scale",Vector2.ONE*(1.12 if active else 1.0),0.18)
		motion.tween_property(groups[i],"modulate:a",0.48 if faded else 1.0,0.18)

func cancel() -> void:
	if locked:
		return
	if selected >= 0:
		choose(-1)
	else:
		finished.emit(-1)

func accept() -> void:
	if locked or selected < 0:
		return
	locked = true
	confirm.hide()
	back.hide()
	var seal := Label.new()
	seal.text = "  ELEGIDA  "
	seal.add_theme_font_size_override("font_size",24)
	seal.add_theme_color_override("font_color",Color("902e1b"))
	var border := StyleBoxFlat.new()
	border.bg_color = Color("f5e6c6")
	border.border_color = Color("902e1b")
	border.set_border_width_all(3)
	seal.add_theme_stylebox_override("normal",border)
	groups[selected].add_child(seal)
	seal.position = Vector2(67,314)
	seal.rotation = -0.15
	seal.pivot_offset = seal.get_minimum_size()/2
	seal.scale = Vector2.ONE*1.6
	create_tween().tween_property(seal,"scale",Vector2.ONE,0.12)
	await get_tree().create_timer(0.28).timeout
	finished.emit(selected)
