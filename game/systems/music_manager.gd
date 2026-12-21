extends Node
## Owns score playback independently of the notebook and game rules.
signal music_changed
const ROOT := "res://audio/music/"
const FALLBACK := "res://staged/music.mp3"
const MAX_LEVEL := 5
const DEFAULT_DB := -16.0
var music: AudioStreamPlayer
var music_enabled := false
var music_level := 3
var last_music_level := 3
var theme := "menu"
var has_loaded_theme := false
var source_folder := ""
var tension := 0
var outcome := ""
var encounter = null
var terminal_played := false
var graph: AudioStreamInteractive
var clips := {}
var requested_clip := -1

func _ready() -> void:
	music = AudioStreamPlayer.new()
	music.name = "Score"
	add_child(music)
	load_theme("menu")

func track(folder: String, key: String, looping: bool) -> AudioStream:
	var path := ROOT+folder+"/"+key+".ogg"
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path).duplicate() as AudioStreamOggVorbis
	if stream == null:
		return null
	stream.loop = looping
	stream.loop_offset = 0.0
	return stream

func add_clip(key: String, stream: AudioStream) -> int:
	if stream == null:
		return -1
	var index := graph.clip_count
	graph.clip_count += 1
	graph.set_clip_name(index,key)
	graph.set_clip_stream(index,stream)
	clips[key] = index
	return index

func layer_mix(base: AudioStream, layers: Array, count: int) -> AudioStream:
	if count == 0:
		return base
	var mix := AudioStreamSynchronized.new()
	mix.stream_count = count+1
	mix.set_sync_stream(0,base)
	for i in count:
		mix.set_sync_stream(i+1,layers[i])
	return mix

func load_theme(id: String) -> void:
	var previous_theme := theme
	var use_transition := has_loaded_theme and id != theme and id != "menu"
	var base := track(id,"base_loop",true)
	var folder := id
	if base == null:
		folder = "default"
		base = track(folder,"base_loop",true)
	if base == null:
		folder = "legacy"
	theme = id
	# A shared menu/first-level theme keeps its running intro or loop.
	if has_loaded_theme and previous_theme == "menu" and id != "menu" and source_folder == folder:
		return
	has_loaded_theme = true
	source_folder = folder
	music.stop()
	graph = null
	clips.clear()
	requested_clip = -1
	if base == null:
		var fallback := load(FALLBACK).duplicate() as AudioStreamMP3
		fallback.loop = true
		music.playback_type = AudioServer.PLAYBACK_TYPE_DEFAULT
		music.stream = fallback
	else:
		graph = AudioStreamInteractive.new()
		var base_index := add_clip("base",base)
		var layers := []
		for key in ["tension_01","tension_02"]:
			var stem := track(folder,key,true)
			if stem == null or absf(stem.get_length()-base.get_length()) > 0.010:
				break
			layers.append(stem)
			add_clip(key,layer_mix(base,layers,layers.size()))
		var intro := add_clip("intro",track(folder,"intro",false))
		var bridge := add_clip("transition",track(folder,"transition",false)) if use_transition else -1
		for key in ["victory","defeat","draw"]:
			add_clip(key,track(folder,key,false))
		graph.initial_clip = bridge if bridge >= 0 else (intro if intro >= 0 else base_index)
		if bridge >= 0:
			var next_clip := intro if intro >= 0 else base_index
			graph.set_clip_auto_advance(bridge,AudioStreamInteractive.AUTO_ADVANCE_ENABLED)
			graph.set_clip_auto_advance_next_clip(bridge,next_clip)
			graph.add_transition(bridge,next_clip,AudioStreamInteractive.TRANSITION_FROM_TIME_END,AudioStreamInteractive.TRANSITION_TO_TIME_START,AudioStreamInteractive.FADE_DISABLED,0.0)
		if intro >= 0:
			graph.set_clip_auto_advance(intro,AudioStreamInteractive.AUTO_ADVANCE_ENABLED)
			graph.set_clip_auto_advance_next_clip(intro,base_index)
			graph.add_transition(intro,base_index,AudioStreamInteractive.TRANSITION_FROM_TIME_END,AudioStreamInteractive.TRANSITION_TO_TIME_START,AudioStreamInteractive.FADE_DISABLED,0.0)
		for from_key in ["base","tension_01","tension_02"]:
			if not clips.has(from_key):
				continue
			for to_key in ["base","tension_01","tension_02"]:
				if clips.has(to_key) and from_key != to_key:
					graph.add_transition(clips[from_key],clips[to_key],AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE,AudioStreamInteractive.TRANSITION_TO_TIME_SAME_POSITION,AudioStreamInteractive.FADE_CROSS,0.25)
		for key in ["victory","defeat","draw"]:
			if clips.has(key):
				graph.add_transition(AudioStreamInteractive.CLIP_ANY,clips[key],AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE,AudioStreamInteractive.TRANSITION_TO_TIME_START,AudioStreamInteractive.FADE_AUTOMATIC,0.25)
		# Interactive streams require engine streaming rather than Web samples.
		music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		music.stream = graph
	if music_enabled:
		apply_music_state()

func set_menu() -> void:
	encounter = null
	tension = 0
	outcome = ""
	terminal_played = false
	load_theme("menu")

func sync(s) -> void:
	if s != encounter:
		encounter = s
		tension = 0
		outcome = ""
		terminal_played = false
		load_theme(str(s.level.get("id","default")))
	if s.pendingClosure != null:
		tension = maxi(tension,1)
	var closed := 0
	for e in s.boardElements:
		if e.get("type") == "encroachment":
			closed += 1
	if closed > 0:
		tension = maxi(tension,1 if closed < 4 else 2)
	if s.finished and s.turnResult != null and outcome.is_empty():
		var winner = s.turnResult.get("winner")
		outcome = "victory" if winner == "player" else ("defeat" if winner == "enemy" else "draw")
		# No score should continue indefinitely after a terminal state.
		if not clips.has(outcome):
			music.stop()
			terminal_played = true

func _process(_delta: float) -> void:
	if not music_enabled or graph == null or not music.playing:
		return
	var playback := music.get_stream_playback() as AudioStreamPlaybackInteractive
	if playback == null:
		return
	var current := playback.get_current_clip_index()
	if not outcome.is_empty():
		if not terminal_played and clips.has(outcome):
			terminal_played = true
			playback.switch_to_clip(clips[outcome])
		return
	if current == clips.get("intro",-1) or current == clips.get("transition",-1):
		return
	var target: int = clips.get("tension_02",clips.get("tension_01",clips.base)) if tension == 2 else (clips.get("tension_01",clips.base) if tension == 1 else clips.base)
	if current != target and requested_clip != target:
		requested_clip = target
		playback.switch_to_clip(target)

func toggle_music() -> void:
	if not music_enabled and music_level == 0:
		music_level = last_music_level
	music_enabled = not music_enabled
	apply_music_state()

func adjust_music_level(delta: int) -> void:
	music_level = clampi(music_level+delta,0,MAX_LEVEL)
	if music_level > 0:
		last_music_level = music_level
	music_enabled = music_level > 0
	apply_music_state()

func apply_music_state() -> void:
	if music_enabled:
		music.volume_db = DEFAULT_DB+linear_to_db(float(music_level)/3.0)
		music.stream_paused = false
		if not music.playing and not terminal_played:
			music.play()
	else:
		if music.playing:
			music.stream_paused = true
	music_changed.emit()
