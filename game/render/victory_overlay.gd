extends Control
## Animated print above the table. Campaign progression belongs to the controller.
signal continued

const DISPLAY = preload("res://manual/fonts/cinzel/Cinzel.ttf")
const TEXT = preload("res://manual/fonts/alegreya/Alegreya.ttf")
const INK := Color("#233f33")
const GOLD := Color("#af7838")
const PAPER := Color("#f9e9c6")
const EXTENT := Vector2(560,360)
var sheet := Control.new()
var shade := ColorRect.new()
var button := Button.new()
var title: Label
var caption: Label
var destination: Label
var motion: Tween
var ready_to_continue := false

func _ready() -> void:
	hide()
	z_index = 50
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.color = Color("#17100caa")
	add_child(sheet)
	sheet.size = EXTENT
	sheet.pivot_offset = EXTENT/2
	sheet.draw.connect(draw_print)
	resized.connect(center_sheet)
	center_sheet()
	title = line_at(62,95,67,DISPLAY,INK)
	caption = line_at(165,32,20,DISPLAY,Color("#875127"))
	destination = line_at(201,56,34,TEXT,INK)
	button.position = Vector2(147,272)
	button.size = Vector2(266,58)
	button.add_theme_font_override("font",TEXT)
	button.add_theme_font_size_override("font_size",29)
	for style in ["normal","hover","pressed","focus","disabled"]:
		var panel := StyleBoxFlat.new()
		panel.set_corner_radius_all(5)
		panel.bg_color = INK.lightened(0.13) if style == "hover" else INK
		if style == "pressed":
			panel.bg_color = INK.darkened(0.18)
		if style == "focus":
			panel.draw_center = false
			panel.border_color = Color("#efbd6c")
			panel.set_border_width_all(2)
		button.add_theme_stylebox_override(style,panel)
		button.add_theme_color_override("font_color" if style == "normal" else "font_"+style+"_color",PAPER)
	button.focus_next = NodePath(".")
	button.focus_previous = NodePath(".")
	sheet.add_child(button)
	button.pressed.connect(accept_victory)

func center_sheet() -> void:
	sheet.position = (size-EXTENT)/2

func line_at(y: float, height: float, font_size: int, font: Font, color: Color) -> Label:
	var label := Label.new()
	label.position = Vector2(28,y)
	label.size = Vector2(EXTENT.x-56,height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	sheet.add_child(label)
	return label

func draw_print() -> void:
	sheet.draw_rect(Rect2(Vector2(5,9),EXTENT),Color("#180c0644"))
	sheet.draw_rect(Rect2(Vector2.ZERO,EXTENT),PAPER)
	sheet.draw_rect(Rect2(10,10,540,340),INK,false,3)
	sheet.draw_rect(Rect2(16,16,528,328),GOLD,false,1)
	var crown := PackedVector2Array([Vector2(244,35),Vector2(264,48),Vector2(280,27),Vector2(296,48),Vector2(316,35),Vector2(308,60),Vector2(252,60)])
	sheet.draw_colored_polygon(crown,GOLD)
	sheet.draw_line(Vector2(253,65),Vector2(307,65),GOLD,4)
	for side in [-1,1]:
		var origin := Vector2(280,50)
		sheet.draw_line(origin+Vector2(side*50,0),origin+Vector2(side*183,0),GOLD,2)
		for y in [32,328]:
			var p := Vector2(280+side*248,y)
			sheet.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*7,p+Vector2.RIGHT*7,p+Vector2.DOWN*7,p+Vector2.LEFT*7]),GOLD)
		for i in 5:
			var start := Vector2(280+side*(170+i*9),142-i*12)
			sheet.draw_line(start,start+Vector2(side*10,-15),INK,2,true)
			for k in [-1,1]:
				var end := start+Vector2(side*(7+11*k),-15+7*k)
				var mid := (start+end)*0.5
				var offset := (end-start).orthogonal().normalized()*4
				sheet.draw_colored_polygon(PackedVector2Array([start,mid+offset,end,mid-offset]),INK)

func present(book, next_name: String, has_next: bool) -> void:
	title.text = book.tr_book("ui.result.victory")
	caption.text = book.tr_book("ui.result.next_level" if has_next else "ui.result.campaign_complete")
	destination.text = next_name
	var width := TEXT.get_string_size(next_name,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
	destination.add_theme_font_size_override("font_size",clampi(int(34*500/maxf(width,1)),19,34))
	destination.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.text = book.tr_book("ui.result.continue" if has_next else "ui.home.menu")
	ready_to_continue = false
	button.disabled = true
	show()
	shade.modulate.a = 0.0
	sheet.modulate.a = 0.0
	sheet.scale = Vector2.ONE*1.35
	sheet.rotation = -0.07
	motion = create_tween().set_parallel()
	motion.tween_property(shade,"modulate:a",1.0,0.28)
	motion.tween_property(sheet,"modulate:a",1.0,0.16).set_delay(0.10)
	motion.tween_property(sheet,"rotation",0.0,0.28).set_delay(0.10)
	motion.tween_property(sheet,"scale",Vector2.ONE,0.32).set_delay(0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.finished.connect(func():
		ready_to_continue = true
		button.disabled = false
		button.grab_focus()
	)

func accept_victory() -> void:
	if not ready_to_continue:
		return
	ready_to_continue = false
	button.disabled = true
	motion = create_tween().set_parallel()
	motion.tween_property(sheet,"modulate:a",0.0,0.16)
	motion.tween_property(sheet,"scale",Vector2.ONE*0.94,0.16)
	motion.tween_property(shade,"modulate:a",0.0,0.18)
	await motion.finished
	dismiss()
	continued.emit()

func dismiss() -> void:
	if motion != null and motion.is_running():
		motion.kill()
	ready_to_continue = false
	button.release_focus()
	hide()
