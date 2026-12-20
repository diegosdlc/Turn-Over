extends Node3D
## A real two-sided card travels from the physical stack to the camera.
signal open_changed(active: bool)
signal lesson_read(key: String)
const INK := Color("#49392c")
const PAPER := Color("#ebd8b0")
const RED := Color("#994b3c")
var card_width := 1.25
var card_depth := 1.7
const THICKNESS := 0.035
var face_size := Vector2(640,870)
const TRAVEL := 0.42
const READ_OFFSET := Vector3(0,0,2.0)
const BODY_AREA := Vector2(538,520)
const BODY_MIN := 26
const BODY_MAX := 34
var cards: Array = []
var substitutions: Dictionary = {}
var ordered_cards: Array[Node3D] = []
var pending_cards: Array[Node3D] = []
var read_cards: Array[Node3D] = []
var source_pile := ""
var entry_motion: Tween
var entering := false
var entry_pending := false
const ENTRY_SECONDS := 0.46
const ENTRY_STAGGER := 0.055
var book: Node3D
var board: SubViewportContainer
var card_model: Node3D
var face_view: SubViewport
var back_view: SubViewport
var heading: Label
var body: Label
var previous: ColorRect
var following: ColorRect
var hint: Label
var back_title: Label
var back_hint: Label
var opened := false
var travelling := false
var motion: Tween
var yaw := 0.0
var pitch := 0.0
var pointer_id := -2
var pointer_origin := Vector2.ZERO
var pointer_previous := Vector2.ZERO
var pointer_dragged := false
var pointer_on_card := false

func _ready() -> void:
	face_view = make_face()
	back_view = make_face()
	build_front()
	build_back()

func create_card(data: Dictionary) -> Node3D:
	var model := Node3D.new()
	model.name = "PhysicalCard"
	model.set_meta("message",data)
	add_child(model)
	model.add_child(paper_box(Vector3(card_width,card_depth,THICKNESS),PAPER.darkened(0.12)))
	make_quad(model,face_view,false)
	make_quad(model,back_view,true)
	model.get_node("Front").hide()
	return model

func paper_box(dimensions: Vector3,color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func make_face() -> SubViewport:
	var surface := SubViewport.new()
	surface.size = Vector2i(face_size)
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	return surface

func make_quad(model: Node3D,surface: SubViewport,reverse: bool) -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(card_width,card_depth)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = surface.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var face := MeshInstance3D.new()
	face.name = "Back" if reverse else "Front"
	face.mesh = mesh
	face.material_override = material
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(face)
	face.position.z = (-1.0 if reverse else 1.0)*(THICKNESS*0.5+0.001)
	if reverse:
		face.rotation_degrees.y = 180

func rect(surface: SubViewport,at: Vector2,extent: Vector2,color: Color) -> void:
	var shape := ColorRect.new()
	shape.position = at
	shape.size = extent
	shape.color = color
	surface.add_child(shape)

func label_at(surface: SubViewport,at: Vector2,extent: Vector2,font_size: int,center: bool = true) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.clip_contents = true
	label.add_theme_constant_override("line_spacing",3)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if center else VERTICAL_ALIGNMENT_TOP
	surface.add_child(label)
	return label

func border(surface: SubViewport) -> void:
	rect(surface,Vector2.ZERO,face_size,PAPER)
	rect(surface,Vector2(18,18),Vector2(604,834),INK)
	rect(surface,Vector2(23,23),Vector2(594,824),PAPER)

func build_front() -> void:
	border(face_view)
	heading = label_at(face_view,Vector2(43,38),Vector2(554,112),38)
	rect(face_view,Vector2(64,160),Vector2(512,4),RED)
	body = label_at(face_view,Vector2(51,184),BODY_AREA,BODY_MAX,false)
	hint = label_at(face_view,Vector2(43,725),Vector2(554,48),24)
	rect(face_view,Vector2(36,780),Vector2(568,3),RED)
	previous = make_arrow(Vector2(43,787),-1)
	following = make_arrow(Vector2(367,787),1)

# Draw the navigation artwork as geometry, not a font-dependent Unicode glyph.
# The colored background is also the exact ray-picked hit rectangle.
func make_arrow(at: Vector2,direction: int) -> ColorRect:
	var button := ColorRect.new()
	button.position = at
	button.size = Vector2(230,56)
	button.color = RED
	face_view.add_child(button)
	var icon := Polygon2D.new()
	icon.name = "ArrowIcon"
	icon.position = button.size*0.5
	var points := PackedVector2Array([Vector2(-30,-7),Vector2(4,-7),Vector2(4,-20),Vector2(34,0),Vector2(4,20),Vector2(4,7),Vector2(-30,7)])
	if direction < 0:
		for i in points.size():
			points[i].x *= -1
	icon.polygon = points
	icon.color = PAPER
	button.add_child(icon)
	return button

func update_arrow(button: ColorRect,enabled: bool) -> void:
	button.color = RED if enabled else Color("#c4b38f")
	var icon: Polygon2D = button.get_node("ArrowIcon")
	icon.color = Color("#fff3d4") if enabled else INK

func build_back() -> void:
	border(back_view)
	rect(back_view,Vector2(55,55),Vector2(530,760),RED)
	rect(back_view,Vector2(67,67),Vector2(506,736),PAPER.darkened(0.06))
	back_title = label_at(back_view,Vector2(95,245),Vector2(450,200),56)
	back_hint = label_at(back_view,Vector2(95,600),Vector2(450,110),29)

func setup(owner_board: SubViewportContainer,notebook: Node3D) -> void:
	board = owner_board
	book = notebook
	book.language_changed.connect(redraw)

# Measure shaped, wrapped text with the same font and spacing as its actual label.
func text_fits(value: String,area: Vector2,font: Font,font_size: int) -> bool:
	var paragraph := TextParagraph.new()
	paragraph.width = area.x-8.0
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(value,font,font_size)
	var height := 0.0
	for i in paragraph.get_line_count():
		var extent := paragraph.get_line_size(i)
		if extent.x > area.x-4.0:
			return false
		height += extent.y+3.0
	return height <= area.y-8.0

func fit_label(label: Label,value: String,maximum: int,minimum: int=12) -> bool:
	var font := label.get_theme_font("font")
	var chosen := maximum
	while chosen > minimum and not text_fits(value,label.size,font,chosen):
		chosen -= 1
	label.add_theme_font_size_override("font_size",chosen)
	label.text = value
	return text_fits(value,label.size,font,chosen)

func localized(key: String,language: String,plain_text: bool=false) -> String:
	var value: String = str(book.texts.get(key,{}).get(language,key))
	if plain_text:
		var regex := RegEx.new()
		regex.compile("<[^>]+>")
		value = regex.sub(value.replace("</p>","\n\n").replace("<li>","• ").replace("</li>","\n"),"",true).strip_edges()
	for key_param in substitutions:
		value = value.replace("{"+str(key_param)+"}",str(substitutions[key_param]))
	return value

# Oversized content becomes additional physical cards, never clipped microprint.
func split_body(value: String) -> Array[String]:
	var result: Array[String] = []
	var remaining := value.strip_edges()
	var font := body.get_theme_font("font")
	while not remaining.is_empty():
		if text_fits(remaining,BODY_AREA,font,BODY_MIN):
			result.append(remaining)
			break
		var low := 1
		var high := remaining.length()
		while low < high:
			var middle := floori(float(low+high+1)*0.5)
			if text_fits(remaining.left(middle),BODY_AREA,font,BODY_MIN):
				low = middle
			else:
				high = middle-1
		var length := low
		var prefix := remaining.left(length)
		var boundary := maxi(prefix.rfind(" "),prefix.rfind("\n"))
		if boundary > 0:
			length = boundary
		result.append(remaining.left(length).strip_edges())
		remaining = remaining.substr(length).strip_edges()
	if result.is_empty():
		result.append("")
	return result

# Keep physical card identity stable when switching languages. If one translation
# needs more cards, split the other translation's largest chunks to match.
func balance_parts(parts: Array[String],count: int) -> Array[String]:
	while parts.size() < count:
		var longest := 0
		for i in parts.size():
			if parts[i].length() > parts[longest].length():
				longest = i
		var value := parts[longest]
		if value.length() < 2:
			parts.append("")
			continue
		var middle := floori(float(value.length())*0.5)
		var boundary := value.rfind(" ",middle)
		if boundary > 0:
			middle = boundary
		parts[longest] = value.left(middle).strip_edges()
		parts.insert(longest+1,value.substr(middle).strip_edges())
	return parts

func set_cards(value: Array,params: Dictionary = {},already_read: int = 0) -> void:
	cancel_entry()
	reset_card()
	for model in pending_cards+read_cards:
		remove_child(model)
		model.queue_free()
	pending_cards.clear()
	read_cards.clear()
	ordered_cards.clear()
	cards.clear()
	substitutions = params.duplicate(true)
	for i in value.size():
		add_message(value[i],i < already_read)
	visible = not cards.is_empty()
	layout_piles()
	redraw()
	entry_pending = not cards.is_empty()
	# Stage the new pile invisibly until the gameplay camera is ready.
	for model in ordered_cards:
		model.hide()

# Append without changing the order or identity of the cards already on the table.
func add_message(source: Dictionary,was_read: bool = false) -> void:
	var es := split_body(localized(source.body,"es",true))
	var en := split_body(localized(source.body,"en",true))
	var count := maxi(es.size(),en.size())
	es = balance_parts(es,count)
	en = balance_parts(en,count)
	for i in count:
		var data := {"title":source.title,"es":es[i],"en":en[i],"lesson":source.get("lesson","")}
		cards.append(data)
		var model := create_card(data)
		ordered_cards.append(model)
		if was_read:
			read_cards.push_front(model)
		else:
			pending_cards.append(model)

func cancel_entry() -> void:
	if entry_motion != null and entry_motion.is_running():
		entry_motion.kill()
	entering = false
	entry_pending = false
	for model in ordered_cards:
		model.show()

func play_entry() -> void:
	if not entry_pending or not visible or cards.is_empty():
		return
	entry_pending = false
	entering = true
	entry_motion = create_tween().set_parallel(true)
	# Bottom card lands first. Each subsequent card slides in from the left
	# and settles onto the physical stack with a small rotation.
	for i in ordered_cards.size():
		var model := ordered_cards[ordered_cards.size()-1-i]
		var target := model.transform
		var departure := target
		departure.origin += Vector3(-3.4,1.3,0.65)
		departure.basis = Basis(Vector3.UP,0.28+float(i%3)*0.07)*target.basis
		model.transform = departure
		model.show()
		entry_motion.tween_property(model,"transform",target,ENTRY_SECONDS).set_delay(float(i)*ENTRY_STAGGER).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entry_motion.finished.connect(func():
		entering = false
		layout_piles()
		if not pending_cards.is_empty() and not pending_cards[0].get_meta("message").lesson.is_empty():
			open_card()
	)

func clear_cards() -> void:
	set_cards([])

func is_open() -> bool:
	return opened

func pile_transform(pile: String,level: int) -> Transform3D:
	var offset := READ_OFFSET if pile == "read" else Vector3.ZERO
	var at := offset+Vector3(0.012*level,THICKNESS*0.5+THICKNESS*level,0)
	# Face down on the table; the common back is visible, the message is revealed on draw.
	return Transform3D(Basis.from_euler(Vector3(PI*0.5,0,0)),at)

func layout_piles() -> void:
	if entering:
		return
	for pile in ["pending","read"]:
		var items: Array[Node3D] = pending_cards if pile == "pending" else read_cards
		var level := 0
		for i in range(items.size()-1,-1,-1):
			var model := items[i]
			if opened and model == card_model:
				continue
			model.transform = pile_transform(pile,level)
			model.get_node("Front").hide()
			level += 1

func stack_at(origin: Vector3,direction: Vector3) -> String:
	if not visible or opened or entering or entry_pending:
		return ""
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	for pile in ["pending","read"]:
		var items: Array[Node3D] = pending_cards if pile == "pending" else read_cards
		if items.is_empty():
			continue
		var offset := READ_OFFSET if pile == "read" else Vector3.ZERO
		var point = Plane(Vector3.UP,THICKNESS*items.size()).intersects_ray(local_origin,local_direction)
		if point != null and absf(point.x-offset.x-0.012*(items.size()-1)) <= card_width*0.5+0.08 and absf(point.z-offset.z) <= card_depth*0.5+0.08:
			return pile
	return ""

func hit(origin: Vector3,direction: Vector3) -> bool:
	return not stack_at(origin,direction).is_empty()

func reading_transform() -> Transform3D:
	var camera: Camera3D = board.camera
	var aspect := float(board.view.size.x)/maxf(1.0,float(board.view.size.y))
	var span: float = camera.size
	var factor := minf(8.0,minf(span*0.78/card_depth,span*aspect*0.82/card_width))
	var distance := maxf(7.5,factor*card_depth*0.65+1.0)
	var rotation_basis := camera.global_transform.basis*Basis.from_euler(Vector3(pitch,yaw,0))
	return Transform3D(rotation_basis.scaled(Vector3.ONE*factor),camera.global_position-camera.global_transform.basis.z*distance)

func _process(_delta: float) -> void:
	if opened and not travelling:
		card_model.global_transform = reading_transform()

func open_card(pile: String = "pending") -> void:
	if opened or not visible or entering or entry_pending:
		return
	var items: Array[Node3D] = pending_cards if pile == "pending" else read_cards
	if items.is_empty():
		return
	opened = true
	draw_card(items[0])
	open_changed.emit(true)

func draw_card(model: Node3D) -> void:
	card_model = model
	source_pile = "pending" if pending_cards.has(model) else "read"
	travelling = true
	yaw = 0.0
	pitch = 0.0
	redraw()
	card_model.get_node("Front").show()
	var start := card_model.global_transform
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(func(weight: float): card_model.global_transform = start.interpolate_with(reading_transform(),weight),0.0,1.0,TRAVEL)
	motion.finished.connect(func(): travelling = false)

func can_navigate(direction: int) -> bool:
	var current := ordered_cards.find(card_model)
	return current >= 0 and current+direction >= 0 and current+direction < ordered_cards.size()

func navigate(direction: int) -> void:
	if not opened or travelling or not can_navigate(direction):
		return
	var next := ordered_cards[ordered_cards.find(card_model)+direction]
	return_to_read(next)

func close_card() -> void:
	if not opened or travelling:
		return
	return_to_read()

func return_to_read(next: Node3D = null) -> void:
	travelling = true
	cancel_pointer()
	var start := card_model.global_transform
	var target := global_transform*pile_transform("read",read_cards.size() if source_pile == "pending" else 0)
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(func(weight: float): card_model.global_transform = start.interpolate_with(target,weight),0.0,1.0,TRAVEL)
	motion.finished.connect(finish_read.bind(next))

func finish_read(next: Node3D = null) -> void:
	if source_pile == "pending":
		pending_cards.erase(card_model)
		read_cards.push_front(card_model)
		var key: String = card_model.get_meta("message").lesson
		if not key.is_empty():
			lesson_read.emit(key)
	else:
		read_cards.erase(card_model)
		read_cards.push_back(card_model)
	card_model.get_node("Front").hide()
	if is_instance_valid(next):
		# Keep the encounter locked during both flights. Settle the old
		# model before drawing the next one from its actual physical pile.
		card_model = null
		layout_piles()
		draw_card(next)
	else:
		reset_card()

func reset_card() -> void:
	if motion != null and motion.is_running():
		motion.kill()
	var was_open := opened
	opened = false
	travelling = false
	cancel_pointer()
	if is_instance_valid(card_model):
		card_model.get_node("Front").hide()
	card_model = null
	source_pile = ""
	if is_instance_valid(book):
		layout_piles()
	if was_open:
		open_changed.emit(false)

func face_point(local: Vector2) -> Variant:
	if board.size.x <= 0 or board.size.y <= 0:
		return null
	var uv := local/board.size*Vector2(board.view.size)
	var camera: Camera3D = board.camera
	var inverse := card_model.global_transform.affine_inverse()
	var origin := inverse*camera.project_ray_origin(uv)
	var direction := inverse.basis*camera.project_ray_normal(uv)
	var point = Plane(Vector3(0,0,1),0).intersects_ray(origin,direction)
	if point == null or absf(point.x)>card_width*0.5 or absf(point.y)>card_depth*0.5:
		return null
	return point

func cancel_pointer() -> void:
	pointer_id = -2
	pointer_dragged = false
	pointer_on_card = false

func pointer_down(id: int,local: Vector2) -> void:
	if travelling or pointer_id != -2:
		return
	pointer_id = id
	pointer_origin = local
	pointer_previous = local
	pointer_dragged = false
	pointer_on_card = face_point(local) != null

func pointer_move(id: int,local: Vector2) -> void:
	if travelling or pointer_id != id:
		return
	if local.distance_to(pointer_origin)>6.0:
		pointer_dragged = true
	if pointer_dragged and pointer_on_card:
		var delta := local-pointer_previous
		yaw = wrapf(yaw+delta.x*0.012,-PI,PI)
		pitch = clampf(pitch+delta.y*0.012,-1.15,1.15)
		card_model.global_transform = reading_transform()
	pointer_previous = local

func pointer_up(id: int,local: Vector2,cancelled: bool = false) -> void:
	if pointer_id != id:
		return
	var tap := not pointer_dragged and not cancelled and local.distance_to(pointer_origin)<6.0
	cancel_pointer()
	if not tap or travelling:
		return
	var point = face_point(local)
	if point == null:
		close_card()
	elif card_model.global_transform.basis.z.dot(board.camera.global_transform.basis.z)<0:
		yaw = 0.0
		pitch = 0.0
	else:
		var face_uv := Vector2((point.x/card_width+0.5)*face_size.x,(0.5-point.y/card_depth)*face_size.y)
		if Rect2(previous.position,previous.size).has_point(face_uv):
			navigate(-1)
		elif Rect2(following.position,following.size).has_point(face_uv):
			navigate(1)

func redraw() -> void:
	if not is_instance_valid(book):
		return
	layout_piles()
	fit_label(back_title,"TURN\nOVER",56)
	fit_label(back_hint,book.tr_book("deck.flip"),29)
	if is_instance_valid(card_model):
		var card: Dictionary = card_model.get_meta("message")
		fit_label(heading,book.tr_book(card.title),38)
		fit_label(body,str(card.get(book.language,card.es)),BODY_MAX,BODY_MIN)
		update_arrow(previous,can_navigate(-1))
		update_arrow(following,can_navigate(1))
		fit_label(hint,book.tr_book("deck.rotate" if card.lesson.is_empty() else "deck.dismiss"),24)
	face_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	back_view.render_target_update_mode = SubViewport.UPDATE_ONCE
