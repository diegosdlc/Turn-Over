extends SceneTree
const Manager = preload("res://systems/music_manager.gd")
const Sfx = preload("res://systems/sfx_manager.gd")
const State = preload("res://core/combat_state.gd")

class FixtureMusic extends Manager:
	func track(folder: String, key: String, looping: bool) -> AudioStream:
		if folder == "missing" or folder == "default":
			return null
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 8000
		var samples := PackedByteArray()
		samples.resize(16000 if looping else 4000)
		wave.data = samples
		if looping:
			wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wave.loop_end = samples.size()/2
		return wave

func _initialize() -> void:
	call_deferred("_run")

func require(condition: bool, label: String) -> bool:
	if not condition:
		push_error(label)
		quit(1)
	return condition

func check_default_score() -> bool:
	var score := Manager.new()
	var base := score.track("default","base_loop",true)
	var ok := require(base != null and base.get_length() > 0.0,"default score has a base loop")
	if ok:
		for key in ["tension_01","tension_02"]:
			var layer := score.track("default",key,true)
			ok = require(layer != null and is_equal_approx(layer.get_length(),base.get_length()),key+" matches base duration") and ok
		for key in ["intro","victory","defeat","draw"]:
			var cue := score.track("default",key,false)
			ok = require(cue != null and cue.get_length() > 0.0,key+" is available") and ok
	score.free()
	return ok

func _run() -> void:
	if not check_default_score():
		return
	var manager := FixtureMusic.new()
	root.add_child(manager)
	var sfx := Sfx.new()
	root.add_child(sfx)
	var state := State.new({"id":"fixture","rules":{"victory":"elimination"},"units":[]})
	manager.sync(state)
	var graph := manager.graph
	if not require(graph != null and graph.get_clip_auto_advance_next_clip(manager.clips.intro) == manager.clips.base,"intro advances to looping base") or not require(graph.get_clip_stream(manager.clips.tension_02).stream_count == 3,"two aligned stems plus base") or not require(graph.get_transition_to_time(manager.clips.base,manager.clips.tension_01) == AudioStreamInteractive.TRANSITION_TO_TIME_SAME_POSITION,"tension preserves loop position"):
		return
	manager.toggle_music()
	if not require(manager.music_enabled and manager.music.playing,"speaker starts score"):
		return
	await create_timer(0.65).timeout
	var playback := manager.music.get_stream_playback() as AudioStreamPlaybackInteractive
	if not require(playback != null and playback.get_current_clip_index() == manager.clips.base,"intro plays into base"):
		return
	state.pendingClosure = {"x":0,"y":0}
	manager.sync(state)
	if not require(manager.tension == 1,"first actual warning raises tension"):
		return
	await create_timer(0.65).timeout
	if not require(playback.get_current_clip_index() == manager.clips.tension_01,"playback enters first tension mix"):
		return
	for i in 4:
		state.boardElements.append({"type":"encroachment","x":i,"y":1})
	manager.sync(state)
	if not require(manager.tension == 2,"four collapses raise tension again"):
		return
	await create_timer(0.65).timeout
	if not require(playback.get_current_clip_index() == manager.clips.tension_02,"playback enters second tension mix"):
		return
	state.finished = true
	state.turnResult = {"winner":"player"}
	manager.sync(state)
	manager.sync(state)
	if not require(manager.outcome == "victory","terminal outcome queued once"):
		return
	await create_timer(0.1).timeout
	if not require(manager.terminal_played,"terminal cue was dispatched"):
		return
	manager.music.stop()
	playback = null
	manager.toggle_music()
	var next := State.new({"id":"fixture-2","rules":{},"units":[]})
	manager.sync(next)
	if not require(manager.tension == 0 and manager.outcome == "" and not manager.terminal_played,"new encounter resets audio state"):
		return
	var missing := State.new({"id":"missing","rules":{},"units":[]})
	manager.sync(missing)
	if not require(manager.graph == null and manager.music.stream is AudioStreamMP3,"missing music falls back safely"):
		return
	sfx.observe(state,null)
	sfx.play_event("missing_event")
	sfx.observe(next,null)
	if not require(sfx.catalogue.has("trap_warning") and sfx.players.size() == 8,"SFX catalogue and pool"):
		return
	manager.music.stop()
	manager.queue_free()
	sfx.queue_free()
	await create_timer(0.2).timeout
	print("PASS: audio managers, transitions, layers, fallback, event state")
	quit()
