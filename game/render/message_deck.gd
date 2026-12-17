extends Node3D
## A real two-sided card travels from the physical stack to the camera.
signal open_changed(active: bool)
const INK := Color("#49392c")
const PAPER := Color("#ebd8b0")
const RED := Color("#994b3c")
const WIDTH := 1.25
const DEPTH := 1.7
const THICKNESS := 0.035
const FACE_SIZE := Vector2(640,870)
const TRAVEL := 0.42
const HOME := Vector3(0.048,0.162,0)
var cards: Array = []
var substitutions: Dictionary = {}
var index := 0
var book: Node3D
var board: SubViewportContainer
var card_model: Node3D
var home_transform: Transform3D
var face_view: SubViewport
var back_view: SubViewport
var heading: Label
var body: Label
var counter: Label
var previous: Label
var following: Label
var dismiss: Label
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
	for i in 4:
		var layer := paper_box(Vector3(WIDTH,THICKNESS,DEPTH),PAPER.darkened(0.20-0.025*i))
		layer.position = Vector3(0.012*i,0.018+0.036*i,0)
		layer.rotation_degrees.y = float(i-2)*1.5
		add_child(layer)
	card_model = Node3D.new()
	card_model.name = "PhysicalCard"
	add_child(card_model)
	card_model.position = HOME
	card_model.rotation_degrees.x = -90
	home_transform = card_model.transform
	card_model.add_child(paper_box(Vector3(WIDTH,DEPTH,THICKNESS),PAPER.darkened(0.12)))
	face_view = make_face()
	back_view = make_face()
	make_quad(face_view,false)
	make_quad(back_view,true)
	build_front()
	build_back()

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
	surface.size = Vector2i(FACE_SIZE)
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(surface)
	return surface

func make_quad(surface: SubViewport,reverse: bool) -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(WIDTH,DEPTH)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = surface.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var face := MeshInstance3D.new()
	face.name = "Back" if reverse else "Front"
	face.mesh = mesh
	face.material_override = material
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card_model.add_child(face)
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
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if center else VERTICAL_ALIGNMENT_TOP
	surface.add_child(label)
	return label

func border(surface: SubViewport) -> void:
	rect(surface,Vector2.ZERO,FACE_SIZE,PAPER)
	rect(surface,Vector2(18,18),Vector2(604,834),INK)
	rect(surface,Vector2(23,23),Vector2(594,824),PAPER)

func build_front() -> void:
	border(face_view)
	heading = label_at(face_view,Vector2(43,38),Vector2(554,112),38)
	rect(face_view,Vector2(64,160),Vector2(512,4),RED)
	body = label_at(face_view,Vector2(51,184),Vector2(538,490),30,false)
	counter = label_at(face_view,Vector2(200,678),Vector2(240,48),25)
	hint = label_at(face_view,Vector2(30,725),Vector2(580,48),24)
	rect(face_view,Vector2(36,780),Vector2(568,3),RED)
	previous = label_at(face_view,Vector2(30,790),Vector2(190,54),27)
	dismiss = label_at(face_view,Vector2(220,790),Vector2(200,54),27)
	following = label_at(face_view,Vector2(420,790),Vector2(190,54),27)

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

func set_cards(value: Array,params: Dictionary = {}) -> void:
	reset_card()
	cards = value.duplicate(true)
	substitutions = params.duplicate(true)
	index = 0
	visible = not cards.is_empty()
	redraw()

func clear_cards() -> void:
	set_cards([])

func is_open() -> bool:
	return opened

func hit(origin: Vector3,direction: Vector3) -> bool:
	if not visible or cards.is_empty():
		return false
	var local_origin := to_local(origin)
	var local_direction := global_transform.basis.inverse()*direction
	var point = Plane(Vector3.UP,0.185).intersects_ray(local_origin,local_direction)
	return point != null and absf(point.x) <= WIDTH*0.5+0.08 and absf(point.z) <= DEPTH*0.5+0.08

func reading_transform() -> Transform3D:
	var camera: Camera3D = board.camera
	var aspect := float(board.view.size.x)/maxf(1.0,float(board.view.size.y))
	var span: float = camera.size
	var factor := minf(8.0,minf(span*0.78/DEPTH,span*aspect*0.82/WIDTH))
	var distance := maxf(7.5,factor*DEPTH*0.65+1.0)
	var rotation_basis := camera.global_transform.basis*Basis.from_euler(Vector3(pitch,yaw,0))
	return Transform3D(rotation_basis.scaled(Vector3.ONE*factor),camera.global_position-camera.global_transform.basis.z*distance)

func _process(_delta: float) -> void:
	if opened and not travelling:
		card_model.global_transform = reading_transform()

func open_card() -> void:
	if opened or not visible or cards.is_empty():
		return
	opened = true
	travelling = true
	yaw = 0.0
	pitch = 0.0
	redraw()
	open_changed.emit(true)
	var start := card_model.global_transform
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(func(weight: float): card_model.global_transform = start.interpolate_with(reading_transform(),weight),0.0,1.0,TRAVEL)
	motion.finished.connect(func(): travelling = false)

func close_card() -> void:
	if not opened or travelling:
		return
	travelling = true
	cancel_pointer()
	var start := card_model.global_transform
	var target := global_transform*home_transform
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(func(weight: float): card_model.global_transform = start.interpolate_with(target,weight),0.0,1.0,TRAVEL)
	motion.finished.connect(reset_card)

func reset_card() -> void:
	if motion != null and motion.is_running():
		motion.kill()
	var was_open := opened
	opened = false
	travelling = false
	cancel_pointer()
	card_model.transform = home_transform
	if was_open:
		open_changed.emit(false)

func change_card(direction: int) -> void:
	if not opened or travelling or cards.is_empty():
		return
	index = clampi(index+direction,0,cards.size()-1)
	yaw = 0.0
	pitch = 0.0
	redraw()

func face_point(local: Vector2) -> Variant:
	if board.size.x <= 0 or board.size.y <= 0:
		return null
	var uv := local/board.size*Vector2(board.view.size)
	var camera: Camera3D = board.camera
	var inverse := card_model.global_transform.affine_inverse()
	var origin := inverse*camera.project_ray_origin(uv)
	var direction := inverse.basis*camera.project_ray_normal(uv)
	var point = Plane(Vector3(0,0,1),0).intersects_ray(origin,direction)
	if point == null or absf(point.x)>WIDTH*0.5 or absf(point.y)>DEPTH*0.5:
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
	elif point.y < -DEPTH*0.39:
		if point.x < -WIDTH*0.17:
			change_card(-1)
		elif point.x > WIDTH*0.17:
			change_card(1)
		else:
			close_card()

func redraw() -> void:
	if not is_instance_valid(book) or cards.is_empty():
		return
	var card: Dictionary = cards[index]
	heading.text = book.tr_book(card.title)
	var copy: String = book.plain(card.body)
	for key in substitutions:
		copy = copy.replace("{"+str(key)+"}",str(substitutions[key]))
	body.text = copy
	counter.text = "%d / %d" % [index+1,cards.size()]
	previous.text = "‹ "+book.tr_book("deck.previous") if index>0 else "—"
	following.text = book.tr_book("deck.next")+" ›" if index<cards.size()-1 else "—"
	dismiss.text = book.tr_book("deck.close")
	hint.text = book.tr_book("deck.rotate")
	back_title.text = "TURN\nOVER"
	back_hint.text = book.tr_book("deck.flip")
	face_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	back_view.render_target_update_mode = SubViewport.UPDATE_ONCE
