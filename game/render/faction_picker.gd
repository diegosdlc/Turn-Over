extends Node3D
## A temporary collection on the table. The board owns the camera and input.
signal focus_requested(index: int)
signal finished(index: int)

const NAMES = {"green":"Kundora","red":"Tolias Sol","yellow":"Yg Gwol Tsung"}
const INKS = {"green":Color("#375638"),"red":Color("#913f2d"),"yellow":Color("#865314")}
const PAPER := Color("#f4e3bf")
const INK := Color("#40291d")
const PRINT = preload("res://manual/fonts/alegreya/Alegreya.ttf")
const PEN = preload("res://manual/fonts/caveat/Caveat.ttf")
const CARD := Vector2(3.28,2.0)
const STEP := 3.65
const COIN_Z := 2.46
var selected := -1
var groups: Array[Node3D] = []
var cards: Array[Node3D] = []
var back: Node3D
var confirm: Node3D
var note: Node3D
var locked := false
var book: Node3D

func setup(board, catalogue, factions: Array) -> void:
	book = board.book
	for i in factions.size():
		var key: String = factions[i]
		var band: Array = catalogue.starting_band(key)
		var group := Node3D.new()
		group.name = NAMES[key]
		add_child(group)
		groups.append(group)
		group.position = home(i)
		group.rotation.y = (1-i)*0.065
		# Royal pair behind, with the pawn and signature piece in front.
		var slots := [Vector3(-0.49,0,-1.92),Vector3(0.49,0,-1.92),Vector3(-1.06,0,-0.98),Vector3(0.98,0,-0.98)]
		for j in band.size():
			var piece: Node3D = board.make_piece(band[j],false,group)
			piece.position = slots[j]
			piece.rotation.y = PI
			piece.scale = Vector3.ONE*1.17
			book.menu_disc(group,piece.position+Vector3(0.05,0.008,0.04),0.44,0.006,Color("#4b3023"))
		var card := Node3D.new()
		group.add_child(card)
		card.position = Vector3(0,0.012,0.67)
		cards.append(card)
		print_card(card,key,band.back().pieceType)
	back = coin(book.tr_book("book.bands.back"),Color("#e5c597"))
	confirm = coin(book.tr_book("ui.deployment.select"),Color("#edba61"))
	confirm.scale = Vector3.ONE*0.01
	confirm.hide()
	back.position = Vector3(-1.95,0.08,COIN_Z)
	note = Node3D.new()
	add_child(note)
	note.position = Vector3(0.36,0.02,COIN_Z)
	note.rotation.y = 0.045
	paper(note,Vector2(3.08,0.73))
	var heading: Label3D = book.menu_label(note,Vector3.UP*0.053,book.tr_book("book.bands.title"),INK,0.005,84)
	heading.font = PEN

# Slide each formation beyond the top edge of the destination view. A fixed
# world offset can leave the rightmost band in view on portrait screens.
func withdraw(motion: Tween, center: Vector3, rotation: Vector3, span: float, distance: float, duration: float) -> void:
	var basis := Basis.from_euler(rotation*PI/180.0)
	var top := basis.y+basis.z*(span*0.5/distance)
	var away := Vector3(-basis.z.x,0,-basis.z.z).normalized()
	for item in groups+[back,confirm,note]:
		if not item.visible:
			continue
		# The whole footprint must clear the edge, including the front of the card.
		var margin := 3.0 if item in groups else 1.8
		var travel := maxf(0.0,(span*0.5+margin-top.dot(item.global_position-center))/top.dot(away))
		var delay := 0.14 if item in [back,confirm,note] else (0.09 if selected >= 0 and item == groups[selected] else 0.0)
		motion.tween_property(item,"position",item.position+away*travel,duration-delay).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func home(index: int) -> Vector3:
	return Vector3((index-1)*STEP,0,-0.22 if index == 1 else 0)

func coin(value: String, tint: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	book.menu_disc(root,Vector3.ZERO,0.52,0.13,Color("#9e6d34"))
	book.menu_disc(root,Vector3.UP*0.075,0.45,0.035,tint)
	book.menu_label(root,Vector3.UP*0.103,value,INK,0.007,30)
	return root

func paper(parent: Node3D, size: Vector2) -> void:
	for shadow in [true,false]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(size.x,0.012 if shadow else 0.035,size.y)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#4b3023") if shadow else PAPER
		var sheet := MeshInstance3D.new()
		sheet.mesh = mesh
		sheet.material_override = material
		sheet.position = Vector3(0.038,0,0.046) if shadow else Vector3.UP*0.018
		parent.add_child(sheet)

func print_card(card: Node3D, key: String, special: String) -> void:
	paper(card,CARD)
	var surface := SubViewport.new()
	surface.size = Vector2i(492,300)
	surface.disable_3d = true
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	card.add_child(surface)
	var page := Panel.new()
	page.size = Vector2(surface.size)*2.0
	page.scale = Vector2.ONE*0.5
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INKS[key]
	style.set_border_width_all(7)
	style.border_width_top = 25
	page.add_theme_stylebox_override("panel",style)
	surface.add_child(page)
	line(page,177,INKS[key])
	line(page,442,INKS[key])
	letter(page,NAMES[key],28,145,111,INKS[key])
	letter(page,book.tr_book("book.bands."+key),182,250,59,INK)
	var piece: String = book.tr_book("ui.unit."+special)
	letter(page,book.tr_book("book.bands.piece")+"  ·  "+piece,448,135,81,INKS[key],PEN)
	var quad := QuadMesh.new()
	quad.size = CARD
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_texture = surface.get_texture()
	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = ink
	face.rotation_degrees.x = -90
	face.position.y = 0.04
	card.add_child(face)

func line(page: Control, y: int, color: Color) -> void:
	var rule := ColorRect.new()
	rule.position = Vector2(62,y)
	rule.size = Vector2(860,4)
	rule.color = color
	page.add_child(rule)

func letter(page: Control, value: String, y: int, h: int, font_size: int, ink: Color, font: Font = PRINT) -> void:
	var label := Label.new()
	label.position = Vector2(40,y)
	label.size = Vector2(904,h)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	label.text = value
	page.add_child(label)

func focus(index: int, motion: Tween, duration: float) -> void:
	selected = index
	var x := home(index).x if index >= 0 else 0.0
	if index >= 0:
		confirm.position = Vector3(x+0.68,0.08,COIN_Z)
		confirm.show()
	else:
		note.show()
	motion.tween_property(note,"position:z",COIN_Z+2.6 if index >= 0 else COIN_Z,duration)
	motion.tween_property(confirm,"scale",Vector3.ONE if index >= 0 else Vector3.ONE*0.01,duration*0.55).set_delay(duration*0.4 if index >= 0 else 0.0)
	motion.finished.connect(func():
		note.visible = selected < 0
		confirm.visible = selected >= 0
	)
	motion.tween_property(back,"position:x",x-0.68 if index >= 0 else -1.95,duration)
	for i in groups.size():
		var point := home(i)
		if index >= 0 and index != i:
			point.x += signi(i-index)*5.0
		motion.tween_property(groups[i],"position",point,duration)
		motion.tween_property(groups[i],"rotation:y",0.0 if i == index else (1-i)*0.065,duration)
		motion.tween_property(cards[i],"rotation:x",0.26 if i == index else 0.0,duration)
		motion.tween_property(cards[i],"position:y",0.29 if i == index else 0.012,duration)

func point(node: Node3D) -> Vector3:
	return node.to_global(Vector3.UP*(0.103 if node == back or node == confirm else 0.04))

func tap(origin: Vector3, direction: Vector3) -> void:
	if locked:
		return
	for token in [back,confirm]:
		var center := point(token)
		var hit = Plane(Vector3.UP,center.y).intersects_ray(origin,direction)
		if token.visible and hit != null and center.distance_to(hit) <= 0.59:
			if token == confirm:
				accept()
			elif selected >= 0:
				focus_requested.emit(-1)
			else:
				finished.emit(-1)
			return
	var plane_hit = Plane(Vector3.UP,global_position.y).intersects_ray(origin,direction)
	if plane_hit == null:
		return
	for i in groups.size():
		var local := groups[i].to_local(plane_hit)
		if absf(local.x) < 1.74 and local.z >= -3.65 and local.z < 1.76:
			if selected < 0:
				focus_requested.emit(i)
			return
	if selected >= 0:
		focus_requested.emit(-1)

func accept() -> void:
	locked = true
	var seal := Node3D.new()
	cards[selected].add_child(seal)
	seal.position = Vector3(1.38,0.11,0.79)
	book.menu_disc(seal,Vector3.ZERO,0.29,0.11,Color("#902f20"))
	book.menu_disc(seal,Vector3.UP*0.058,0.23,0.022,Color("#b34129"))
	# Raised wax and gold inlay avoid fallback glyphs in the Web renderer.
	book.menu_disc(seal,Vector3.UP*0.075,0.085,0.018,Color("#efba62"))
	for i in 8:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.0)
		book.menu_disc(seal,ray*0.15+Vector3.UP*0.075,0.024,0.018,Color("#efba62"))
	var press := create_tween()
	press.tween_property(seal,"position:y",0.11,0.19).from(0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	press.tween_interval(0.22)
	await press.finished
	finished.emit(selected)
