extends Node3D
## Reusable localized message queue. The tabletop prop opens a readable card.
signal open_changed(active: bool)
const INK := Color("#49392c")
const PAPER := Color("#ebd8b0")
const WIDTH := 1.25
const DEPTH := 1.7
var cards: Array = []
var substitutions: Dictionary = {}
var index := 0
var book: Node3D
var board: SubViewportContainer
var overlay: CenterContainer
var panel: PanelContainer
var heading: Label
var body: Label
var counter: Label
var previous: Button
var following: Button
var dismiss: Button
var stack_label: Label3D
var scroll: ScrollContainer

func _ready() -> void:
	for i in 5:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(WIDTH,0.035,DEPTH)
		var material := StandardMaterial3D.new()
		material.albedo_color = PAPER.darkened(0.10+0.025*(4-i))
		material.roughness = 1.0
		var layer := MeshInstance3D.new()
		layer.mesh = mesh
		layer.material_override = material
		layer.position = Vector3(0.012*i,0.018+0.036*i,0)
		layer.rotation_degrees.y = float(i-2)*1.5
		add_child(layer)
	stack_label = Label3D.new()
	stack_label.position = Vector3(0.05,0.185,0)
	stack_label.rotation_degrees.x = -90
	stack_label.font_size = 34
	stack_label.pixel_size = 0.008
	stack_label.modulate = INK
	add_child(stack_label)

func setup(owner_board: SubViewportContainer, notebook: Node3D) -> void:
	board = owner_board
	book = notebook
	overlay = CenterContainer.new()
	overlay.name = "MessageCardReader"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	board.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel",style)
	overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	heading = ink_label(24)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(heading)
	var line := HSeparator.new()
	column.add_child(line)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	body = ink_label(18)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	counter = ink_label(14)
	column.add_child(counter)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	previous = Button.new()
	following = Button.new()
	dismiss = Button.new()
	for button in [previous,dismiss,following]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 42
		buttons.add_child(button)
	previous.pressed.connect(func(): change_card(-1))
	following.pressed.connect(func(): change_card(1))
	dismiss.pressed.connect(close_card)
	board.resized.connect(fit_reader)
	book.language_changed.connect(redraw)
	overlay.hide()

func ink_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color",INK)
	label.add_theme_font_size_override("font_size",font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func fit_reader() -> void:
	panel.custom_minimum_size = Vector2(minf(420.0,maxf(0.0,board.size.x-16.0)),minf(350.0,maxf(0.0,board.size.y-16.0)))

func set_cards(value: Array, params: Dictionary = {}) -> void:
	close_card()
	cards = value.duplicate(true)
	substitutions = params.duplicate(true)
	index = 0
	visible = not cards.is_empty()
	redraw()

func clear_cards() -> void:
	set_cards([])

func is_open() -> bool:
	return is_instance_valid(overlay) and overlay.visible

func hit(origin: Vector3,direction: Vector3) -> bool:
	if not visible or cards.is_empty():
		return false
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var point = Plane(Vector3.UP,0.185).intersects_ray(local_origin,local_direction)
	return point != null and absf(point.x) <= WIDTH*0.5+0.08 and absf(point.z) <= DEPTH*0.5+0.08

func open_card() -> void:
	if not visible or cards.is_empty():
		return
	fit_reader()
	redraw()
	if not overlay.visible:
		overlay.show()
		open_changed.emit(true)

func close_card() -> void:
	if is_instance_valid(overlay) and overlay.visible:
		overlay.hide()
		open_changed.emit(false)

func change_card(direction: int) -> void:
	if cards.is_empty():
		return
	index = clampi(index+direction,0,cards.size()-1)
	redraw()

func redraw() -> void:
	if not is_instance_valid(book):
		return
	stack_label.text = "%s\n%d" % [book.tr_book("deck.title"),cards.size()]
	if cards.is_empty():
		return
	var card: Dictionary = cards[index]
	heading.text = book.tr_book(card.title)
	var copy: String = book.plain(card.body)
	for key in substitutions:
		copy = copy.replace("{"+str(key)+"}",str(substitutions[key]))
	body.text = copy
	counter.text = "%d / %d" % [index+1,cards.size()]
	previous.text = book.tr_book("deck.previous")
	following.text = book.tr_book("deck.next")
	dismiss.text = book.tr_book("deck.close")
	previous.disabled = index == 0
	following.disabled = index == cards.size()-1
	scroll.scroll_vertical = 0
