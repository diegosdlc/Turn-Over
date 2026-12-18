extends Node3D
## A tabletop sound control; all audio state remains owned by the notebook.
const HALF_WIDTH := 1.17
const HALF_DEPTH := 0.54
const FACE_Y := 0.335
var book: Node3D
@onready var sound_symbol: Label3D = $SoundSymbol
@onready var lights: Node3D = $Levels

func setup(notebook: Node3D) -> void:
	book = notebook
	book.music_changed.connect(update_state)
	update_state()

func update_state() -> void:
	sound_symbol.text = "♪" if book.music_enabled else "×"
	sound_symbol.modulate = Color("#e8c984") if book.music_enabled else Color("#cba8a0")
	for i in lights.get_child_count():
		var lamp := lights.get_child(i) as MeshInstance3D
		if lamp.material_override == null:
			lamp.material_override = lamp.mesh.material.duplicate()
		var mat := lamp.material_override as StandardMaterial3D
		mat.albedo_color = Color("#c9a55c") if book.music_enabled and i < book.music_level else Color("#554a3b")

func action_at(origin: Vector3,direction: Vector3) -> String:
	if not is_visible_in_tree():
		return ""
	var hit = Plane(Vector3.UP,FACE_Y).intersects_ray(to_local(origin),global_transform.basis.inverse()*direction)
	if hit == null or absf(hit.x) > HALF_WIDTH or absf(hit.z) > HALF_DEPTH:
		return ""
	if hit.x < 0.02:
		return "mute"
	return "down" if hit.x < 0.60 else "up"

func activate(action: String) -> void:
	match action:
		"mute": book.toggle_music()
		"down": book.adjust_music_level(-1)
		"up": book.adjust_music_level(1)

func action_point(action: String) -> Vector3:
	var x := -0.56 if action == "mute" else (0.32 if action == "down" else 0.89)
	return to_global(Vector3(x,FACE_Y,0.12))
