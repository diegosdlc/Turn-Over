extends "res://render/message_deck.gd"
## Permanent, two-sided landscape reference. It shares the mission card's
## physical pickup, ray picking, drag rotation and return animation.
const PIECE_TYPES := ["pawn","bishop","knight","rook","queen","king"]
var costs: Dictionary = {}
var state
var cost_signature := ""

func _ready() -> void:
	card_width = 2.6
	card_depth = 1.7
	face_size = Vector2(960,628)
	face_view = make_face()
	back_view = make_face()
	var model := create_card({})
	ordered_cards.append(model)
	pending_cards.append(model)
	layout_piles()
	hide()

func has_reference() -> bool:
	return state != null and not costs.is_empty()

func sync(value) -> void:
	state = value
	if value == null:
		reset_card()
		costs.clear()
		cost_signature = ""
		hide()
		return
	costs = value.level.get("pieceCosts",{}).duplicate(true)
	var next := JSON.stringify(costs)
	if next != cost_signature:
		cost_signature = next
		redraw()

func pile_transform(_pile: String,_level: int) -> Transform3D:
	# The normal-cost face remains visible on the table.
	return Transform3D(Basis.from_euler(Vector3(-PI*0.5,0,0)),Vector3.UP*THICKNESS*0.5)

func layout_piles() -> void:
	if ordered_cards.is_empty():
		return
	var model := ordered_cards[0]
	if opened and model == card_model:
		return
	model.transform = pile_transform("pending",0)
	model.get_node("Front").show()

func finish_read(_next: Node3D = null) -> void:
	reset_card()

func pointer_up(id: int,local: Vector2,cancelled: bool = false) -> void:
	if pointer_id != id:
		return
	var tap := not pointer_dragged and not cancelled and local.distance_to(pointer_origin)<6.0
	cancel_pointer()
	if not tap or travelling:
		return
	if face_point(local) == null:
		close_card()
	else:
		yaw = 0.0 if cos(yaw)<0.0 else PI
		pitch = 0.0

func cost_text(value: Variant) -> String:
	if value == null:
		return "—"
	var amount := float(value)
	return str(roundi(amount)) if is_equal_approx(amount,roundf(amount)) else "%.2f" % amount

func draw_face(surface: SubViewport,stage: String) -> void:
	for child in surface.get_children():
		surface.remove_child(child)
		child.queue_free()
	rect(surface,Vector2.ZERO,face_size,PAPER)
	rect(surface,Vector2(12,12),face_size-Vector2(24,24),INK)
	rect(surface,Vector2(17,17),face_size-Vector2(34,34),PAPER)
	var accent := RED if stage == "evolved" else INK
	var title := label_at(surface,Vector2(36,26),Vector2(888,65),45)
	title.add_theme_color_override("font_color",accent)
	fit_label(title,book.tr_book("reference."+stage),45,28)
	rect(surface,Vector2(42,95),Vector2(876,3),accent)
	var subtitle := label_at(surface,Vector2(36,106),Vector2(888,36),27)
	subtitle.text = book.tr_book("reference.points")
	for i in PIECE_TYPES.size():
		var kind: String = PIECE_TYPES[i]
		var column := i%3
		var row := floori(float(i)/3.0)
		var x := 42.0+float(column)*296.0
		var y := 153.0+float(row)*176.0
		var name_label := label_at(surface,Vector2(x,y),Vector2(284,55),35)
		var suffix := "+" if stage == "evolved" else ""
		fit_label(name_label,book.tr_book("ui.unit."+kind)+suffix,35,24)
		var number := label_at(surface,Vector2(x,y+54),Vector2(284,100),68)
		number.name = "Cost_"+kind
		number.add_theme_color_override("font_color",accent)
		fit_label(number,cost_text(costs.get(kind,{}).get(stage)),68,30)
	rect(surface,Vector2(42,508),Vector2(876,3),accent)
	var exception := label_at(surface,Vector2(36,520),Vector2(888,35),25)
	exception.text = book.tr_book("reference.mission_king")
	var hint_label := label_at(surface,Vector2(36,562),Vector2(888,35),24)
	hint_label.text = book.tr_book("reference.flip")
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE

func redraw() -> void:
	if not is_instance_valid(book):
		return
	draw_face(face_view,"base")
	draw_face(back_view,"evolved")
