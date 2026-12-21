extends SceneTree
const Lab = preload("res://scenes/table_lab.tscn")
const Moves = preload("res://core/movement_rules.gd")
const Rules = preload("res://core/turn_engine.gd")
const AI = preload("res://core/ai_opponent.gd")

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var lab = Lab.instantiate()
	lab.skip_start_menu = true
	lab.manual_opponent = true
	root.add_child(lab)
	await process_frame
	lab.qa_fixture = true
	lab.qa_ai_fixture = true
	lab.mission.clear()
	for label in lab.OBJECTIVE_LABELS:
		lab.mission.add_item(label)
	lab.mission.select(4)
	lab.reset_synthetic()
	var s = lab.state
	if s.rules().victory != "protect-neutral" or s.finished:
		fail("Escort fixture should start as a playable mission")
		return
	var initial = s.fork()
	initial.currentTurn = "enemy"
	if Moves.legal_actions(initial).any(func(a): return a.get("targetId") == "neutral-target"):
		fail("The neutral king is attacked before the player's first turn")
		return
	var safe := []
	var openings: Array = Moves.legal_actions(s)
	for action in openings:
		var after_player = s.fork()
		if Rules.play(after_player,action) == null or after_player.finished or after_player.currentTurn != "enemy":
			continue
		var forced_loss := false
		for enemy_action in Moves.legal_actions(after_player):
			var reply = after_player.fork()
			Rules.play(reply,enemy_action)
			if reply.finished and reply.turnResult.winner == "enemy":
				forced_loss = true
				break
		if not forced_loss:
			safe.append(action)
	if safe.size() < 3:
		fail("At least three openings must survive every legal enemy response, found %s" % JSON.stringify(safe))
		return
	var config := AI.effective(s.level.ai,"normal")
	var playable = null
	for first in safe:
		var live = s.fork()
		Rules.play(live,first)
		var original = Vector2i(live.unit_by_id("neutral-target").x,live.unit_by_id("neutral-target").y)
		var enemy_action = await AI.new().choose(live,config,self,Callable(),300)
		if enemy_action == null or Rules.play(live,enemy_action) == null or live.finished:
			continue
		var neutral = live.unit_by_id("neutral-target")
		if Vector2i(neutral.x,neutral.y) == original:
			continue
		var safe_second = []
		for second in Moves.legal_actions(live):
			var after_player = live.fork()
			if Rules.play(after_player,second) == null or after_player.finished or after_player.currentTurn != "enemy":
				continue
			var loses := false
			for enemy_reply in Moves.legal_actions(after_player):
				var simulated = after_player.fork()
				Rules.play(simulated,enemy_reply)
				if simulated.finished and simulated.turnResult.winner == "enemy":
					loses = true
					break
			if not loses:
				safe_second.append(second)
		if not safe_second.is_empty():
			playable = {"opening":first,"next":safe_second[0]}
			break
	if playable == null:
		fail("No safe continuation after actual AI replies to any opening")
		return
	var win_state = s.fork()
	Rules.play(win_state,playable.opening)
	var first_reply = await AI.new().choose(win_state,config,self,Callable(),300)
	Rules.play(win_state,first_reply)
	Rules.play(win_state,playable.next)
	for turn in 16:
		if win_state.finished:
			break
		if win_state.currentTurn == "enemy":
			var chosen = await AI.new().choose(win_state,config,self,Callable(),300)
			if chosen == null:
				break
			Rules.play(win_state,chosen)
			continue
		var candidate = null
		var best = -999999.0
		for action in Moves.legal_actions(win_state):
			var next_state = win_state.fork()
			Rules.play(next_state,action)
			if next_state.finished and next_state.turnResult.winner == "player":
				candidate = action
				break
			if next_state.finished or next_state.currentTurn != "enemy":
				continue
			var danger := false
			for enemy_reply in Moves.legal_actions(next_state):
				var simulated = next_state.fork()
				Rules.play(simulated,enemy_reply)
				if simulated.finished and simulated.turnResult.winner == "enemy":
					danger = true
					break
			if danger:
				continue
			var score: float = 100.0 if action.kind == "destroy" else 80.0 if action.kind == "capture" else 0.0
			var neutral_unit = next_state.unit_by_id("neutral-target")
			score -= float(absi(neutral_unit.x-7)+absi(neutral_unit.y))
			if score > best:
				best = score
				candidate = action
		if candidate == null:
			break
		Rules.play(win_state,candidate)
	if not win_state.finished or win_state.turnResult.winner != "player":
		fail("No complete winning escort found against the real AI in 16 actions: "+JSON.stringify(win_state.snapshot()))
		return
	print("PASS: %d safe openings and complete winning escort against the AI" % safe.size())
	lab.queue_free()
	quit(0)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
