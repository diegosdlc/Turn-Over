extends Node3D
## Physical notebook: all ink is rendered into a 2D viewport on the page mesh.
const W := 1280
const H := 840
const PAPER := Color("#ebd8b0")
const INK := Color("#49392c")
const SECTIONS := ["rules","options","mission"]
const MENU_COIN_RADIUS := 0.56
const MENU_COIN_Z := 2.93
const MENU_COIN_Y := 0.075
const ManualPage = preload("res://render/manual_page.gd")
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
signal language_changed
signal music_changed
signal content_changed
signal difficulty_changed(value: String)
const DIFFICULTIES = ["easy","normal","hard"]
var difficulty := "normal"
var reading_tabs: Node3D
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
var spare_surface: SubViewport
var spare_canvas: Control
var turn_under_left: MeshInstance3D
var turn_under_right: MeshInstance3D
var turn_front: MeshInstance3D
var turn_back: MeshInstance3D
const PAGE_FLIP_DURATION := 0.62
var music: AudioStreamPlayer
const MUSIC_MAX_LEVEL := 5
const MUSIC_DEFAULT_LEVEL := 3
const MUSIC_DEFAULT_DB := -16.0
var music_enabled := false
var music_level := MUSIC_DEFAULT_LEVEL
var last_music_level := MUSIC_DEFAULT_LEVEL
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
	surface = make_paper_viewport()
	canvas = surface.get_child(0) as Control
	spare_surface = make_paper_viewport()
	spare_canvas = spare_surface.get_child(0) as Control
	sheet.material_override = page_ink(surface.get_texture())
	# Stationary left/right pages show a mixed spread only during a leaf turn.
	turn_under_left = make_page_mesh(self,"TurnUnderLeft",Vector3(-1.3,0.245,0),false)
	turn_under_right = make_page_mesh(self,"TurnUnderRight",Vector3(1.3,0.245,0),false)
	# Opposite UV orientation on the back keeps the text upright after the leaf flips.
	turn_front = make_page_mesh(turn_leaf,"InkFront",Vector3(1.3,0.008,0),false)
	turn_back = make_page_mesh(turn_leaf,"InkBack",Vector3(1.3,-0.008,0),true)
	sheet.hide()
	left_base.hide()
	hide_turn_pages()
	music = AudioStreamPlayer.new()
	music.stream = load("res://staged/music.mp3")
	music.volume_db = MUSIC_DEFAULT_DB
	music.finished.connect(func():
		if music_enabled:
			music.play()
	)
	add_child(music)

func make_paper_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(W,H)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var content := Control.new()
	content.size = Vector2(W,H)
	viewport.add_child(content)
	return viewport

func page_ink(texture: Texture2D,side: int = -1) -> StandardMaterial3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_texture = texture
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	if side >= 0:
		ink.uv1_scale = Vector3(520.0/W,1.0,1.0)
		ink.uv1_offset = Vector3(side*520.0/W,0.0,0.0)
	return ink

func make_page_mesh(parent: Node3D,node_name: String,at: Vector3,back: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6,4.2)
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	# Quad UVs run from left to right and top to bottom on both settled pages.
	node.transform = Transform3D(Basis(Vector3.LEFT if back else Vector3.RIGHT,Vector3.FORWARD,Vector3.DOWN if back else Vector3.UP),at)
	return node

func hide_turn_pages() -> void:
	turn_under_left.hide()
	turn_under_right.hide()
	turn_leaf.hide()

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

func set_difficulty(value: String) -> void:
	if DIFFICULTIES.has(value):
		difficulty = value
		if opened and section == "options" and not busy:
			redraw()

func set_state(value) -> void:
	state = value
	if opened and section == "mission" and not busy:
		redraw()

func set_open(value: bool) -> void:
	opened = value
	if is_instance_valid(reading_tabs):
		reading_tabs.visible = opened
	if start_menu:
		menu_tabs.visible = not opened
	if motion != null and motion.is_valid():
		motion.kill()
	busy = true
	hide_turn_pages()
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
	)

func page_count() -> int:
	return ManualPage.SPREADS + RULE_PAGES.size() if section == "rules" else (2 if section == "options" else 1)

func select_section(value: String) -> void:
	if value not in SECTIONS or busy or (start_menu and value == "mission"):
		return
	section = value
	page = 0
	redraw()
	content_changed.emit()

func change_page(direction: int) -> void:
	var next := clampi(page+direction,0,page_count()-1)
	if not opened or busy or next == page:
		return
	busy = true
	var forward := next > page
	var old_page := page
	var old_surface := surface
	var old_canvas := canvas
	# Keep the old spread alive while the spare viewport draws the new one.
	surface = spare_surface
	canvas = spare_canvas
	spare_surface = old_surface
	spare_canvas = old_canvas
	page = next
	redraw()
	page = old_page
	var old_texture := old_surface.get_texture()
	var new_texture := surface.get_texture()
	turn_under_left.material_override = page_ink(old_texture if forward else new_texture,0)
	turn_under_right.material_override = page_ink(new_texture if forward else old_texture,1)
	turn_front.material_override = page_ink(old_texture if forward else new_texture,1)
	turn_back.material_override = page_ink(new_texture if forward else old_texture,0)
	turn_leaf.rotation.z = 0.0 if forward else PI
	# Allow the spare viewport to render before revealing it; the old sheet stays put.
	await get_tree().process_frame
	await get_tree().process_frame
	sheet.hide()
	turn_under_left.show()
	turn_under_right.show()
	turn_leaf.show()
	motion = create_tween()
	motion.tween_property(turn_leaf,"rotation:z",PI if forward else 0.0,PAGE_FLIP_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await motion.finished
	page = next
	sheet.material_override = page_ink(surface.get_texture())
	hide_turn_pages()
	sheet.show()
	busy = false
	content_changed.emit()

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
	if is_instance_valid(reading_tabs):
		remove_child(reading_tabs)
		reading_tabs.queue_free()
	reading_tabs = Node3D.new()
	reading_tabs.name = "ReadingBookmarks"
	reading_tabs.visible = opened
	add_child(reading_tabs)
	var illustrated := section == "rules" and page < ManualPage.SPREADS
	var density := ManualPage.DENSITY if illustrated else 1
	surface.size = Vector2i(W,H)*density
	canvas.scale = Vector2.ONE*density
	if illustrated:
		for side in 2:
			var leaf := ManualPage.new()
			canvas.add_child(leaf)
			leaf.compose(self,page*2+side)
	else:
		rect_at(Vector2.ZERO,Vector2(520,H),PAPER.darkened(0.035))
		rect_at(Vector2(520,0),Vector2(520,H),PAPER)
	rect_at(Vector2(515,0),Vector2(10,H),Color("#a88a60"))
	for i in 3:
		var key: String = SECTIONS[i]
		var color: Color = [Color("#dca78d"),Color("#c8c79c"),Color("#ddbc74")][i]
		if key == section:
			color = color.lightened(0.18)
		var enabled := not start_menu or key != "mission"
		if not enabled:
			color = Color("#a49b88")
		var area := Rect2(1040,70+i*145,238,122)
		if enabled:
			targets[key] = area
		var center := area.get_center()
		var at := Vector3(center.x*0.005-2.6,0.275,center.y*0.005-2.1)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(area.size.x*0.005,0.055,area.size.y*0.005)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		mesh.material = mat
		var tab := MeshInstance3D.new()
		tab.mesh = mesh
		tab.position = at
		reading_tabs.add_child(tab)
		menu_label(reading_tabs,at+Vector3.UP*0.031,tr_book("book.tab."+key),INK,0.0035,26)
	if illustrated:
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	label_at("TURN OVER",Vector2(40,40),Vector2(440,75),44,true)
	label_at(tr_book("book.tab."+section),Vector2(40,145),Vector2(440,90),35,true)
	rect_at(Vector2(62,245),Vector2(395,3),INK.lightened(0.3))
	if section == "rules":
		var entry: Array = RULE_PAGES[page-ManualPage.SPREADS]
		label_at(tr_book(entry[0]),Vector2(62,285),Vector2(395,300),34,true)
		label_at(tr_book(entry[0]),Vector2(555,50),Vector2(450,90),39)
		label_at(plain(entry[1]),Vector2(555,145),Vector2(450,590),27)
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
			label_at(tr_book("ui.settings.difficulty"),Vector2(555,300),Vector2(450,70),38)
			label_at(tr_book("ai.difficulty."+difficulty),Vector2(555,385),Vector2(450,86),32,true)
			targets["difficulty"] = Rect2(555,385,450,86)
			label_at(tr_book("ai.difficulty.hint"),Vector2(555,495),Vector2(450,210),25)
		else:
			label_at(tr_book("book.music"),Vector2(555,75),Vector2(450,70),38)
			label_at(tr_book("book.on" if music_enabled else "book.off"),Vector2(555,160),Vector2(450,86),32,true)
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
			language_changed.emit()
			redraw()
		elif id == "difficulty":
			difficulty = DIFFICULTIES[(DIFFICULTIES.find(difficulty)+1)%DIFFICULTIES.size()]
			difficulty_changed.emit(difficulty)
			redraw()
		elif id == "music":
			toggle_music()
		return
	if point.x < 520:
		change_page(-1)
	elif point.x < 1040:
		change_page(1)


# One audio controller for the physical speaker and notebook settings.
func toggle_music() -> void:
	if not music_enabled and music_level == 0:
		music_level = last_music_level
	music_enabled = not music_enabled
	apply_music_state()

func adjust_music_level(delta: int) -> void:
	music_level = clampi(music_level+delta,0,MUSIC_MAX_LEVEL)
	if music_level > 0:
		last_music_level = music_level
	music_enabled = music_level > 0
	apply_music_state()

func apply_music_state() -> void:
	if music_enabled:
		music.volume_db = MUSIC_DEFAULT_DB+linear_to_db(float(music_level)/MUSIC_DEFAULT_LEVEL)
		music.stream_paused = false
		if not music.playing:
			music.play()
	else:
		# Pause rather than restart the track when the speaker is unmuted.
		if music.playing:
			music.stream_paused = true
	if opened and section == "options" and page == 1 and not busy:
		redraw()
	music_changed.emit()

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

func menu_disc(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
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
	return node

func menu_coin_position(index: int) -> Vector3:
	return Vector3(0.73+1.23*index,MENU_COIN_Y,MENU_COIN_Z)

func set_start_menu(active: bool, loadable: bool = false) -> void:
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
	title.position = title_original_position
	title.scale = title_original_scale
	section = "rules"
	page = 0
	menu_coins = Node3D.new()
	menu_coins.name = "StartCoins"
	add_child(menu_coins)
	for i in 2:
		var id: String = ["new","load"][i]
		var coin := Node3D.new()
		coin.name = "Coin_"+id
		coin.position = menu_coin_position(i)
		menu_coins.add_child(coin)
		var enabled := i == 0 or loadable
		var rim := Color("#b88a43") if enabled else Color("#81786b")
		var face := Color("#dfb76a") if enabled else Color("#a59b88")
		menu_disc(coin,Vector3.ZERO,MENU_COIN_RADIUS,0.13,rim)
		menu_disc(coin,Vector3.UP*0.075,0.47,0.035,face)
		menu_labels[id] = menu_label(coin,Vector3.UP*0.103,"",INK,0.009,27)
	menu_tabs = Node3D.new()
	menu_tabs.name = "StartBookmarks"
	add_child(menu_tabs)
	for i in 3:
		var id: String = SECTIONS[i]
		var at := Vector3(3.12,0.20,-1.35+0.70*i)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.16,0.035,0.48)
		var material := StandardMaterial3D.new()
		material.albedo_color = [Color("#dca78d"),Color("#c8c79c"),Color("#a49b88")][i]
		mesh.material = material
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = at
		menu_tabs.add_child(node)
		menu_labels[id] = menu_label(menu_tabs,at+Vector3.UP*0.028,"",INK,0.0045,24)
	update_menu_labels()

func update_menu_labels() -> void:
	if not start_menu:
		return
	menu_labels["new"].text = tr_book("book.start.new").replace(" ","\n")
	menu_labels["load"].text = tr_book("book.start.load").replace(" ","\n")
	for id in SECTIONS:
		menu_labels[id].text = tr_book("book.start."+id)

func menu_point(id: String) -> Vector3:
	if id == "new" or id == "load":
		return to_global(menu_coin_position(0 if id == "new" else 1)+Vector3.UP*0.103)
	return to_global(Vector3(3.12,0.23,-1.35+0.70*SECTIONS.find(id)))

func menu_hit(origin: Vector3, direction: Vector3) -> String:
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var hit = Plane(Vector3.UP,MENU_COIN_Y+0.103).intersects_ray(local_origin,local_direction)
	if hit != null:
		for i in 2:
			var center := menu_coin_position(i)
			if Vector2(hit.x-center.x,hit.z-center.z).length() <= MENU_COIN_RADIUS:
				return "new" if i == 0 else ("load" if menu_loadable else "")
	hit = Plane(Vector3.UP,0.23).intersects_ray(local_origin,local_direction)
	if hit != null:
		for i in 3:
			if Rect2(2.72,-1.59+0.70*i,0.98,0.48).has_point(Vector2(hit.x,hit.z)):
				return SECTIONS[i]
	return ""
