extends Control
## A short printed announcement above the table, with no confirmation button.
const DISPLAY = preload("res://manual/fonts/cinzel/Cinzel.ttf")
const TEXT = preload("res://manual/fonts/alegreya/Alegreya.ttf")
const INK := Color("#233f33")
const GOLD := Color("#af7838")
const EXTENT := Vector2(510,136)
var sheet := Control.new()
var title := Label.new()
var detail := Label.new()

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)
	sheet.size = EXTENT
	sheet.pivot_offset = EXTENT/2
	sheet.draw.connect(draw_sheet)
	for line in [title,detail]:
		sheet.add_child(line)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_color",INK)
	title.position = Vector2(18,16)
	title.size = Vector2(474,58)
	title.add_theme_font_override("font",DISPLAY)
	detail.position = Vector2(18,78)
	detail.size = Vector2(474,40)
	detail.add_theme_font_override("font",TEXT)
	detail.add_theme_font_size_override("font_size",26)
	resized.connect(fit_sheet)
	fit_sheet()

func fit_sheet() -> void:
	sheet.position = (size-EXTENT)/2
	sheet.scale = Vector2.ONE*minf(1.0,minf(size.x/(EXTENT.x+30),size.y/(EXTENT.y+30)))

func draw_sheet() -> void:
	sheet.draw_rect(Rect2(Vector2(4,6),EXTENT),Color("#170e0866"))
	sheet.draw_rect(Rect2(Vector2.ZERO,EXTENT),Color("#f9e9c6"))
	sheet.draw_rect(Rect2(6,6,498,124),INK,false,2)
	sheet.draw_rect(Rect2(10,10,490,116),GOLD,false,1)
	sheet.draw_line(Vector2(91,74),Vector2(419,74),GOLD,1.5)
	sheet.draw_colored_polygon(PackedVector2Array([Vector2(248,74),Vector2(255,67),Vector2(262,74),Vector2(255,81)]),GOLD)

func present(heading: String,subtitle: String) -> void:
	title.text = heading
	detail.text = subtitle
	var width := DISPLAY.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,36).x
	title.add_theme_font_size_override("font_size",mini(36,int(36*462/maxf(1,width))))
	fit_sheet()
	sheet.show()
	sheet.modulate.a = 0.0
	sheet.rotation = -0.035
	var motion := create_tween()
	motion.tween_property(sheet,"modulate:a",1.0,0.18)
	motion.parallel().tween_property(sheet,"rotation",0.0,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.tween_interval(1.35)
	motion.tween_property(sheet,"modulate:a",0.0,0.22)
	await motion.finished
