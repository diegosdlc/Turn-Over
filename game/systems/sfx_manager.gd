extends Node
## Optional numbered WAV/OGG variants per event. No missing-resource errors.
const ROOT := "res://audio/sfx/"
const EVENTS := ["menu_coin","faction_select","book_open","book_close","page_turn","card_open","card_close","card_turn","piece_select","piece_place","piece_remove","invalid","piece_move","capture","destroy","release","evolution","shield","royal_swap","coin_turn","round_counter","trap_warning","trap_activate","obstacle_destroy","deployment_start","combat_start","victory","defeat","draw","level_transition","speaker"]
var catalogue := {}
var players: Array[AudioStreamPlayer] = []
var enabled := true
var cursor := 0
var unlocked := false

func _ready() -> void:
	for event in EVENTS:
		var variants := []
		for i in range(0,6):
			for ext in ["wav","ogg"]:
				var path: String = ROOT+event+("" if i == 0 else "_%02d" % i)+"."+ext
				if ResourceLoader.exists(path):
					variants.append(load(path))
		catalogue[event] = variants
	for i in 8:
		var player := AudioStreamPlayer.new()
		player.volume_db = -12.0
		add_child(player)
		players.append(player)

func play_event(event: String) -> void:
	var variants: Array = catalogue.get(event,[])
	if not enabled or not unlocked or variants.is_empty():
		return
	var player := players[cursor]
	cursor = (cursor+1)%players.size()
	player.stream = variants.pick_random()
	player.pitch_scale = randf_range(0.96,1.04)
	player.play()

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.pressed:
		unlocked = true

var last_encounter = null
var last_snapshot := {}

func observe(s, selected: Variant) -> void:
	var units := {}
	for u in s.units:
		units[u.id] = [u.x,u.y,u.get("inReserve",false),u.get("captured",false),u.get("destroyed",false),u.get("evolutionStage")]
	var phase: String = s.phase
	var side: String = s.deploymentTurn if phase == "deployment" else s.currentTurn
	var warnings := ""
	if s.pendingClosure != null:
		warnings = str(s.pendingClosure)
	var walls := 0
	for e in s.boardElements:
		if e.get("type") == "encroachment":
			walls += 1
	var snap := {"units":units,"selected":selected,"phase":phase,"side":side,"warning":warnings,"walls":walls,"finished":s.finished,"rounds":s.roundsElapsed,"wave":s.deploymentRound}
	if last_encounter != s:
		if last_encounter != null:
			play_event("level_transition")
		last_encounter = s
		last_snapshot = snap
		if not s.finished and s.combatActionsCompleted == 0:
			play_event("deployment_start" if phase == "deployment" else "combat_start")
		return
	var before := last_snapshot
	last_snapshot = snap
	if phase != before.phase:
		play_event("combat_start")
	if side != before.side or snap.wave != before.wave:
		play_event("coin_turn")
	if selected != null and selected != before.selected:
		play_event("piece_select")
	if warnings != "" and warnings != before.warning:
		play_event("trap_warning")
	if walls > before.walls:
		play_event("trap_activate")
	if snap.rounds != before.rounds and s.rules().get("victory") == "survive":
		play_event("round_counter")
	for id in units:
		if not before.units.has(id):
			continue
		var previous: Array = before.units[id]
		var current: Array = units[id]
		if current[4] and not previous[4]:
			play_event("destroy")
		elif current[3] and not previous[3]:
			play_event("capture")
		elif not current[3] and previous[3]:
			play_event("release")
		elif phase == "deployment" and current[2] != previous[2]:
			play_event("piece_remove" if current[2] else "piece_place")
		elif current[0] != previous[0] or current[1] != previous[1]:
			play_event("piece_place" if phase == "deployment" else "piece_move")
		if current[5] == "evolved" and previous[5] != current[5]:
			play_event("evolution")
	if s.finished and not before.finished and s.turnResult != null:
		var winner = s.turnResult.get("winner")
		play_event("victory" if winner == "player" else ("defeat" if winner == "enemy" else "draw"))
