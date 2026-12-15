extends Node3D
## Visual feedback only; the controller supplies the authoritative turn.
const RADIUS := 0.58
const HALF_HEIGHT := 0.10
const FLIP_TIME := 0.52
const SETTLE_TIME := 0.38

@onready var disc: Node3D = $Disc
@onready var player_face: MeshInstance3D = $Disc/PlayerFace
@onready var enemy_face: MeshInstance3D = $Disc/EnemyFace
var team := ""
var active := false
var confirmable := false
@onready var rim: MeshInstance3D = $Disc/Rim
var thinking := false
var motion := "rest"
var animation: Tween
var flip_angle := 0.0
var spin_phase := 0.0
var spin_elapsed := 0.0
var spin_start := Quaternion.IDENTITY
var settle_start := Quaternion.IDENTITY
var settle_target := Quaternion.IDENTITY

func _ready() -> void:
	rim.material_override = rim.material_override.duplicate()
	player_face.material_override = player_face.material_override.duplicate()
	enemy_face.material_override = enemy_face.material_override.duplicate()
	set_process(false)
	visible = false

func set_confirmable(value: bool) -> void:
	confirmable = value
	# Neutral brass highlight; faction face colors never change.
	var m: StandardMaterial3D = rim.material_override
	m.emission_enabled = value
	m.emission = Color("#d6a652")
	m.emission_energy_multiplier = 0.65

func set_colors(player: Color, enemy: Color) -> void:
	player_face.material_override.albedo_color = player
	enemy_face.material_override.albedo_color = enemy

func face_angle(value: String) -> float:
	return PI if value == "enemy" else 0.0

func update_height() -> void:
	# Keep the rim above the tabletop even when the coin stands on its edge.
	var vertical := clampf(disc.basis.y.dot(Vector3.UP),-1.0,1.0)
	disc.position.y = RADIUS * sqrt(maxf(0.0,1.0-vertical*vertical)) + HALF_HEIGHT * absf(vertical)

func apply_flip(angle: float) -> void:
	flip_angle = angle
	disc.rotation = Vector3(angle,0,0)
	update_height()

func stop_motion() -> void:
	if animation != null and animation.is_valid():
		animation.kill()
	set_process(false)
	thinking = false

func rest() -> void:
	apply_flip(face_angle(team))
	motion = "rest"

func set_turn(value: String, enabled: bool = true, reset: bool = false) -> void:
	if reset or not active or not enabled:
		stop_motion()
		team = value
		active = enabled
		visible = enabled
		rest()
		return
	if value == team:
		return
	var previous_motion := motion
	var start := flip_angle
	team = value
	stop_motion()
	if previous_motion in ["spin","settle"]:
		settle()
		return
	motion = "flip"
	animation = create_tween()
	animation.tween_method(apply_flip,start,face_angle(team),FLIP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_callback(rest)

func set_thinking(value: bool) -> void:
	# Manual enemy turns never spin; future AI explicitly starts/stops the effect.
	if value:
		if not active or team != "enemy" or thinking:
			return
		stop_motion()
		thinking = true
		motion = "spin"
		spin_phase = 0.0
		spin_elapsed = 0.0
		spin_start = disc.quaternion
		set_process(true)
	elif thinking:
		stop_motion()
		settle()

func _process(delta: float) -> void:
	if not thinking:
		return
	spin_phase = fmod(spin_phase+delta*9.0,TAU)
	spin_elapsed = minf(spin_elapsed+delta,0.24)
	var tilt := 1.25 + 0.12*sin(spin_phase*2.0)
	var spin_basis := Basis(Vector3.UP,spin_phase)*Basis(Vector3.FORWARD,tilt)
	disc.quaternion = spin_start.slerp(spin_basis.get_rotation_quaternion(),spin_elapsed/0.24)
	update_height()

func apply_settle(t: float) -> void:
	disc.quaternion = settle_start.slerp(settle_target,t)
	update_height()

func settle() -> void:
	motion = "settle"
	settle_start = disc.quaternion
	settle_target = Quaternion(Vector3.RIGHT,face_angle(team))
	animation = create_tween()
	animation.tween_method(apply_settle,0.0,1.0,SETTLE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	animation.tween_callback(rest)
