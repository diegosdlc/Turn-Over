extends Node3D
## A mechanical countdown resting beside the player’s deployment edge. Only the rules advance time.
const FONT = preload("res://manual/fonts/alegreya/Alegreya.ttf")
const INK := Color("#172a26")
const BRASS := Color("#d6a253")
const CREAM := Color("#fff1c8")
const WOOD := Color("#614233")
const PITCH := 0.63
const RADIUS := 0.335
const ROLL_TIME := 0.32
var remaining := -1
var digits: Array[Node3D] = []
var caption: Label3D
var assembly := Node3D.new()
var motion: Tween
var book: Node3D

func setup(notebook: Node3D) -> void:
	book = notebook
	book.language_changed.connect(translate_label)
	add_child(assembly)
	hide()

func translate_label() -> void:
	if is_instance_valid(caption):
		caption.text = book.tr_book("ui.survival.remaining")

func block(parent: Node3D, at: Vector3, extent: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.65
	mesh.material = finish
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)

func lettering(parent: Node3D, at: Vector3, value: String, pixel: float, color: Color) -> Label3D:
	var text := Label3D.new()
	text.font = FONT
	text.font_size = 96
	text.pixel_size = pixel
	text.modulate = color
	text.outline_size = 0
	text.text = value
	text.position = at
	parent.add_child(text)
	return text

func build(count: int) -> void:
	for part in assembly.get_children():
		assembly.remove_child(part)
		part.queue_free()
	digits.clear()
	assembly.scale = Vector3.ONE*minf(1.0,3.0/count)
	var width := count*PITCH+0.52
	var half := width*0.5
	# The plinth sits flat on the table. Tilt only the housing about the
	# drum axle so the readout follows the player's back rank at every zoom.
	block(assembly,Vector3(0.04,0.008,0.045),Vector3(width+0.21,0.016,1.63),Color("#482c20"))
	block(assembly,Vector3(0,0.085,0),Vector3(width+0.14,0.17,1.58),WOOD)
	block(assembly,Vector3(0,0.36,-0.29),Vector3(width-0.16,0.42,0.86),Color("#492f21"))
	var housing := Node3D.new()
	housing.position.y = 0.77
	housing.rotation_degrees.x = -63
	assembly.add_child(housing)
	block(housing,Vector3.ZERO,Vector3(width,1.31,0.68),WOOD)
	block(housing,Vector3(0,0.12,0.36),Vector3(width-0.18,0.86,0.08),BRASS)
	block(housing,Vector3(0,0.12,0.411),Vector3(width-0.25,0.75,0.04),INK)
	for side in [-1,1]:
		block(housing,Vector3(side*(half-0.065),0,0),Vector3(0.13,1.32,0.72),BRASS)
		var pin := CylinderMesh.new()
		pin.top_radius = 0.20
		pin.bottom_radius = 0.20
		pin.height = 0.16
		pin.radial_segments = 12
		var hardware := MeshInstance3D.new()
		hardware.mesh = pin
		hardware.rotation.z = PI/2
		hardware.position = Vector3(side*(half+0.08),0.12,0.12)
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("#93602f")
		hardware.material_override = metal
		housing.add_child(hardware)
		block(housing,Vector3(side*(half+0.165),0.12,0.12),Vector3(0.024,0.06,0.25),BRASS)
	caption = lettering(housing,Vector3(0,-0.47,0.355),"",0.0023,CREAM)
	translate_label()
	for index in count:
		var wheel := Node3D.new()
		wheel.position = Vector3((index-(count-1)*0.5)*PITCH,0.12,0.12)
		housing.add_child(wheel)
		# Two adjacent faces of a quarter-turn drum. The outgoing digit is
		# reused as the next face once the axle settles.
		for face_index in 2:
			var face := Node3D.new()
			wheel.add_child(face)
			face.rotation.x = face_index*PI/2
			block(face,Vector3(0,0,RADIUS),Vector3(PITCH-0.04,2*RADIUS,0.025),INK.lightened(0.08))
			lettering(face,Vector3(0,-0.005,RADIUS+0.022),"0",0.0082,CREAM)
		digits.append(wheel)

func set_digit(wheel: Node3D, index: int, value: String) -> void:
	var label := wheel.get_child(index).get_child(1) as Label3D
	label.text = value

func settle() -> void:
	var text := str(remaining).pad_zeros(digits.size())
	for i in digits.size():
		var wheel := digits[i]
		wheel.rotation.x = 0.0
		wheel.get_child(1).hide()
		set_digit(wheel,0,text[i])

func rolling() -> bool:
	return motion != null and motion.is_running()

func clear() -> void:
	if rolling():
		motion.kill()
	remaining = -1
	hide()

func sync(state, reset: bool) -> void:
	if state.phase != "play" or state.rules().get("victory") != "survive":
		clear()
		return
	var total := maxi(1,int(state.rules().get("surviveRounds",1)))
	var value := maxi(0,total-int(state.roundsElapsed))
	if not reset and remaining == value:
		return
	if rolling():
		motion.kill()
		settle()
	var count := maxi(2,str(total).length())
	var roll := not reset and remaining == value+1 and digits.size() == count
	if digits.size() != count:
		build(count)
	var previous := str(remaining).pad_zeros(count)
	remaining = value
	show()
	if not roll:
		settle()
		return
	var text := str(remaining).pad_zeros(count)
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in count:
		if previous[i] == text[i]:
			continue
		var wheel := digits[i]
		set_digit(wheel,1,text[i])
		wheel.get_child(1).show()
		motion.tween_property(wheel,"rotation:x",-PI/2,ROLL_TIME)
	motion.finished.connect(settle)
