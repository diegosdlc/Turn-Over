extends Node3D
## Physical notebook: all ink is rendered into a 2D viewport on the page mesh.
const W := 1280
const H := 840
const PAPER := Color("#ebd8b0")
const INK := Color("#49392c")
const SECTIONS := ["rules","options","mission"]
const RULE_PAGES := [
	["notebook.rules.movement.title","notebook.rules.movement.body"],
	["notebook.rules.deploy.title","notebook.rules.deploy.budget"],
	["notebook.rules.deploy.title","notebook.rules.deploy.area"],
	["notebook.rules.capture.title","notebook.rules.capture.body"],
	["notebook.rules.traps.title","book.traps.body"],
	["notebook.rules.promotion.title","book.promotion.body"]
]
var start_menu := false
var menu_loadable := false
var menu_coins: Node3D
var menu_tabs: Node3D
var menu_labels: Dictionary = {}
var return_available := false
var return_coin: Node3D
var return_label: Label3D
const RETURN_RADIUS := 0.53
const RETURN_CLOSED := Vector3(1.34,0.385,1.30)
const RETURN_OPEN := Vector3(-1.30,0.31,1.50)
var title_original_position := Vector3.ZERO
var title_original_scale := Vector3.ONE
var opened := false
var busy := false
var section := "rules"
var page := 0
var language := "es"
var state
var texts := {}
var targets := {}
var surface: SubViewport
var canvas: Control
var music: AudioStreamPlayer
var motion: Tween
@onready var cover: Node3D = $Cover
@onready var left_base: Node3D = $LeftBase
@onready var sheet: MeshInstance3D = $Sheet
@onready var turn_leaf: Node3D = $TurnLeaf

func _ready() -> void:
	apply_cover_art()
	var title: Node3D = $Cover/Title
	title_original_position = title.position
	title_original_scale = title.scale
	read_texts()
	surface = SubViewport.new()
	surface.size = Vector2i(W,H)
	surface.transparent_bg = true
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(surface)
	canvas = Control.new()
	canvas.size = Vector2(W,H)
	surface.add_child(canvas)
	var ink_material := StandardMaterial3D.new()
	ink_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink_material.albedo_texture = surface.get_texture()
	ink_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sheet.material_override = ink_material
	sheet.hide()
	left_base.hide()
	turn_leaf.hide()
	music = AudioStreamPlayer.new()
	music.stream = load("res://staged/music.mp3")
	music.volume_db = -16.0
	music.finished.connect(func(): music.play())
	add_child(music)

func apply_cover_art() -> void:
	var source: Texture2D = preload("res://staged/book-title.webp")
	var image: Image = source.get_image()
	if image == null or image.is_empty():
		return
	var bounds: Rect2i = image.get_used_rect()
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return
	var art := ImageTexture.create_from_image(image.get_region(bounds))
	var ratio := float(bounds.size.x)/float(bounds.size.y)
	var width := minf(2.42,3.8*ratio)
	var quad := QuadMesh.new()
	quad.size = Vector2(width,width/ratio)
	var material := StandardMaterial3D.new()
	material.albedo_texture = art
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	quad.material = material
	var title: MeshInstance3D = $Cover/Title
	title.mesh = quad

func read_texts() -> void:
	var file := FileAccess.open("res://staged/texts.txt",FileAccess.READ)
	if file == null:
		return
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() >= 4 and not row[0].is_empty():
			texts[row[0]] = {"es":row[2],"en":row[3]}

func tr_book(key: String) -> String:
	return str(texts.get(key,{}).get(language,key))

func plain(key: String) -> String:
	var value := tr_book(key)
	var regex := RegEx.new()
	regex.compile("<[^>]+>")
	value = value.replace("</p>","\n\n").replace("<li>","• ").replace("</li>","\n")
	return regex.sub(value,"",true).strip_edges()

func set_state(value) -> void:
	state = value
	if opened and section == "mission" and not busy:
		redraw()

func set_open(value: bool) -> void:
	opened = value
	if is_instance_valid(return_coin):
		return_coin.hide()
	if start_menu:
		menu_coins.visible = not opened
		menu_tabs.visible = not opened
	if motion != null and motion.is_valid():
		motion.kill()
	busy = true
	turn_leaf.hide()
	cover.show()
	if opened:
		left_base.show()
		redraw()
		sheet.show()
	else:
		sheet.hide()
	motion = create_tween()
	motion.tween_property(cover,"rotation:z",PI if opened else 0.0,0.42).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(func():
		busy = false
		if opened:
			cover.hide()
		else:
			left_base.hide()
		update_return_coin()
	)

func page_count() -> int:
	return RULE_PAGES.size() if section == "rules" else (2 if section == "options" else 1)

func select_section(value: String) -> void:
	if value not in SECTIONS or busy or (start_menu and value != "options"):
		return
	section = value
	page = 0
	redraw()

func change_page(direction: int) -> void:
	var next := clampi(page+direction,0,page_count()-1)
	if busy or next == page:
		return
	busy = true
	turn_leaf.rotation.z = 0.0 if direction > 0 else PI
	turn_leaf.show()
	motion = create_tween()
	motion.tween_property(turn_leaf,"rotation:z",PI/2.0,0.18)
	motion.tween_callback(func():
		page = next
		redraw()
	)
	motion.tween_property(turn_leaf,"rotation:z",PI if direction > 0 else 0.0,0.18)
	motion.tween_callback(func():
		turn_leaf.hide()
		busy = false
	)

func rect_at(pos: Vector2, dimensions: Vector2, color: Color) -> void:
	var rect := ColorRect.new()
	rect.position = pos
	rect.size = dimensions
	rect.color = color
	canvas.add_child(rect)

func label_at(value: String,pos: Vector2,dimensions: Vector2,font_size: int=30,center: bool=false) -> void:
	var label := Label.new()
	label.position = pos
	label.size = dimensions
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	canvas.add_child(label)

func action(id: String,value: String,area: Rect2,color: Color,enabled: bool=true,font_size: int=27) -> void:
	rect_at(area.position,area.size,color)
	label_at(value,area.position+Vector2(7,3),area.size-Vector2(14,6),font_size,true)
	if enabled:
		targets[id] = area

func redraw() -> void:
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	targets.clear()
	rect_at(Vector2.ZERO,Vector2(520,H),PAPER.darkened(0.035))
	rect_at(Vector2(520,0),Vector2(520,H),PAPER)
	rect_at(Vector2(515,0),Vector2(10,H),Color("#a88a60"))
	for i in 3:
		var key: String = SECTIONS[i]
		var color: Color = [Color("#dca78d"),Color("#c8c79c"),Color("#ddbc74")][i]
		if key == section:
			color = color.lightened(0.18)
		var enabled := not start_menu or key == "options"
		if not enabled:
			color = Color("#a49b88")
		action(key,tr_book("book.tab."+key),Rect2(1040,70+i*145,238,122),color,enabled,27)
	label_at("TURN OVER",Vector2(40,40),Vector2(440,75),44,true)
	label_at(tr_book("book.tab."+section),Vector2(40,145),Vector2(440,90),35,true)
	rect_at(Vector2(62,245),Vector2(395,3),INK.lightened(0.3))
	if section == "rules":
		label_at(tr_book(RULE_PAGES[page][0]),Vector2(62,285),Vector2(395,300),34,true)
		label_at(tr_book(RULE_PAGES[page][0]),Vector2(555,50),Vector2(450,90),39)
		label_at(plain(RULE_PAGES[page][1]),Vector2(555,145),Vector2(450,590),27)
	elif section == "mission":
		label_at(tr_book("book.mission.hint"),Vector2(62,285),Vector2(395,300),33)
		var rules: Dictionary = state.rules() if state != null else {}
		var kind: String = str(rules.get("victory","elimination"))
		var key: String = str({"elimination":"mission.elimination","escort-king":"mission.escort_king","capture-king":"mission.capture_king","survive":"mission.survive_band"}.get(kind,"mission.elimination"))
		label_at(tr_book("book.goal."+kind),Vector2(555,50),Vector2(450,90),39)
		var body := plain(key).replace("{row}",str(int(rules.get("targetRow",0))+1)).replace("{rounds}",str(rules.get("surviveRounds",20)))
		if state != null and kind == "survive":
			body += "\n\n"+tr_book("book.remaining").replace("{rounds}",str(maxi(0,int(rules.get("surviveRounds",20))-int(state.roundsElapsed))))
		label_at(body,Vector2(555,150),Vector2(450,590),30)
	else:
		label_at(tr_book("book.options.hint"),Vector2(62,285),Vector2(395,300),32)
		if page == 0:
			label_at(tr_book("ui.settings.language"),Vector2(555,75),Vector2(450,70),38)
			label_at(tr_book("ui.language."+language),Vector2(555,160),Vector2(450,86),32,true)
			targets["language"] = Rect2(555,160,450,86)
		else:
			label_at(tr_book("book.music"),Vector2(555,75),Vector2(450,70),38)
			label_at(tr_book("book.on" if music.playing else "book.off"),Vector2(555,160),Vector2(450,86),32,true)
			targets["music"] = Rect2(555,160,450,86)
			label_at(tr_book("book.options.note"),Vector2(555,500),Vector2(450,180),27)
	label_at("%d / %d" % [page+1,page_count()],Vector2(655,750),Vector2(250,65),28,true)
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE

# Convert a world ray into physical page UVs; no screen overlay or physics colliders.
func hit(origin: Vector3,direction: Vector3) -> Variant:
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var point = Plane(Vector3.UP,0.245 if opened else 0.29).intersects_ray(local_origin,local_direction)
	if point == null:
		return null
	if not opened:
		return Vector2.ZERO if point.x >= -0.15 and point.x <= 2.8 and absf(point.z)<=2.2 else null
	var uv := Vector2((point.x+2.6)/6.4,(point.z+2.1)/4.2)
	return uv*Vector2(W,H) if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv) else null

# Physical page surfaces turn leaves; only bookmarks and setting text are interactive.
func activate(point: Vector2) -> void:
	if busy:
		return
	for id in targets:
		if not targets[id].has_point(point):
			continue
		if id in SECTIONS:
			select_section(id)
		elif id == "language":
			language = "en" if language == "es" else "es"
			update_menu_labels()
			redraw()
		elif id == "music":
			if music.playing:
				music.stop()
			else:
				music.play()
			redraw()
		return
	if point.x < 520:
		change_page(-1)
	elif point.x < 1040:
		change_page(1)


func menu_label(parent: Node3D, at: Vector3, value: String, ink: Color, pixel: float, font: int) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.rotation_degrees = Vector3(-90,0,0)
	label.text = value
	label.modulate = ink
	label.pixel_size = pixel
	label.font_size = font
	label.outline_size = 0
	parent.add_child(label)
	return label

func menu_disc(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.65
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)

func set_start_menu(active: bool, loadable: bool = false) -> void:
	if active:
		set_return_available(false)
	start_menu = active
	menu_loadable = loadable
	var title: Node3D = $Cover/Title
	if not active:
		title.position = title_original_position
		title.scale = title_original_scale
		if is_instance_valid(menu_coins):
			menu_coins.hide()
			menu_coins.queue_free()
		if is_instance_valid(menu_tabs):
			menu_tabs.hide()
			menu_tabs.queue_free()
		menu_labels.clear()
		section = "rules"
		page = 0
		return
	title.position = title_original_position + Vector3(0,0,-0.83)
	title.scale = title_original_scale * 0.53
	section = "options"
	page = 0
	menu_coins = Node3D.new()
	menu_coins.name = "StartCoins"
	add_child(menu_coins)
	for i in 2:
		var id: String = ["new","load"][i]
		var at := Vector3(0.73+1.23*i,0.385,1.12)
		var enabled := i == 0 or loadable
		var rim := Color("#b88a43") if enabled else Color("#81786b")
		var face := Color("#dfb76a") if enabled else Color("#a59b88")
		menu_disc(menu_coins,at,0.56,0.13,rim)
		menu_disc(menu_coins,at+Vector3.UP*0.075,0.47,0.035,face)
		menu_labels[id] = menu_label(menu_coins,at+Vector3.UP*0.103,"",INK,0.009,27)
	menu_tabs = Node3D.new()
	menu_tabs.name = "StartBookmarks"
	add_child(menu_tabs)
	for i in 3:
		var id: String = SECTIONS[i]
		var at := Vector3(3.12,0.20,-1.35+0.70*i)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.16,0.035,0.48)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#c8c79c") if id == "options" else Color("#a49b88")
		mesh.material = material
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = at
		menu_tabs.add_child(node)
		menu_labels[id] = menu_label(menu_tabs,at+Vector3.UP*0.028,"",INK,0.0045,24)
	update_menu_labels()

func update_menu_labels() -> void:
	if is_instance_valid(return_label):
		return_label.text = tr_book("book.return.coin").replace("\\n","\n")
	if not start_menu:
		return
	menu_labels["new"].text = tr_book("book.start.new").replace(" ","\n")
	menu_labels["load"].text = tr_book("book.start.load").replace(" ","\n")
	for id in SECTIONS:
		menu_labels[id].text = tr_book("book.start."+id)

func menu_point(id: String) -> Vector3:
	if id == "new" or id == "load":
		return to_global(Vector3(0.73 if id == "new" else 1.96,0.49,1.12))
	return to_global(Vector3(3.12,0.23,-1.35+0.70*SECTIONS.find(id)))

func menu_hit(origin: Vector3, direction: Vector3) -> String:
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var hit = Plane(Vector3.UP,0.48).intersects_ray(local_origin,local_direction)
	if hit != null:
		for i in 2:
			if Vector2(hit.x-(0.73+1.23*i),hit.z-1.12).length() <= 0.56:
				return "new" if i == 0 else ("load" if menu_loadable else "")
	hit = Plane(Vector3.UP,0.23).intersects_ray(local_origin,local_direction)
	if hit != null and Rect2(2.72,-0.89,0.98,0.48).has_point(Vector2(hit.x,hit.z)):
		return "options"
	return ""


# The same physical return coin stays accessible on the closed cover and on
# the unused bottom of the left page while reading.
func set_return_available(value: bool) -> void:
	return_available = value
	if value and not is_instance_valid(return_coin):
		return_coin = Node3D.new()
		return_coin.name = "ReturnCoin"
		add_child(return_coin)
		menu_disc(return_coin,Vector3.ZERO,RETURN_RADIUS,0.13,Color("#b88a43"))
		menu_disc(return_coin,Vector3.UP*0.075,0.44,0.035,Color("#dfb76a"))
		return_label = menu_label(return_coin,Vector3.UP*0.103,tr_book("book.return.coin").replace("\\n","\n"),INK,0.008,28)
	if not start_menu:
		var title: Node3D = $Cover/Title
		title.position = title_original_position + (Vector3(0,0,-0.65) if value else Vector3.ZERO)
		title.scale = title_original_scale * (0.62 if value else 1.0)
	update_return_coin()

func update_return_coin() -> void:
	if not is_instance_valid(return_coin):
		return
	return_coin.position = RETURN_OPEN if opened else RETURN_CLOSED
	return_coin.visible = return_available and not start_menu and not busy

func return_point() -> Vector3:
	return to_global((RETURN_OPEN if opened else RETURN_CLOSED)+Vector3.UP*0.10)

func return_hit(origin: Vector3,direction: Vector3) -> bool:
	if not return_available or start_menu or busy or not is_instance_valid(return_coin) or not return_coin.visible:
		return false
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var center := return_coin.position+Vector3.UP*0.10
	var hit = Plane(Vector3.UP,center.y).intersects_ray(local_origin,local_direction)
	return hit != null and Vector2(hit.x-center.x,hit.z-center.z).length() <= RETURN_RADIUS
