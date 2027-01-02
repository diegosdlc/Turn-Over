extends SceneTree

const Editor = preload("res://content/editor_content.gd")
const State = preload("res://core/combat_state.gd")
const Neutral = preload("res://core/neutral_ai.gd")
const Victory = preload("res://core/victory.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var content = Editor.new()
	var level = content.rows("levels").filter(func(row): return row.level_id == "tutorial-01")[0]
	var enemies = content.rows("enemy-formations").filter(func(row): return row.level_id == level.level_id)
	var band = content.rows("player-presets").filter(func(row): return row.level_id == level.level_id)
	for row in enemies+band+[level]:
		row.level_id = "editor-test"
	level.next_level_id = ""
	level.name_key = ""
	var goal = {"kind":"reach","cells":[{"x":5,"y":0},{"x":4,"y":2}]}
	var king = {"pieceType":"king","id":"neutral-1","x":4,"y":3,"goal":goal}
	var mechanics = {"victory":"protect-neutral","neutrals":[king],"neutralId":"neutral-1","factionPowers":{"yellow":{"charges":2,"duration":3}}}
	var draft = {"version":1,"level":level,"faction":"yellow","briefing":"Prueba","enemies":enemies,"band":band,"walls":[],"mechanics":mechanics}
	if not content.read_draft(JSON.stringify(draft)):
		push_error(content.error)
		quit(1)
		return
	check(content.campaign_ids == ["editor-test"] and content.briefing == "Prueba","Isolated draft")
	var state = State.new(content.build("editor-test",content.player_faction))
	check(state.phase == "deployment" and state.unit_by_id("player-special").pieceType == "knight","Player preset and faction")
	check(state.power.charges == 2 and state.power.duration == 3,"Per-faction editor power override")
	Neutral.advance(state)
	check(state.unit_by_id("neutral-1").y == 2 and Victory.result(state).reason == "neutral-escaped","Reach any free cell of a multi-square goal")
	goal.cells.append({"x":4,"y":2})
	check(not content.read_draft(JSON.stringify(draft)),"Reject repeated target")
	goal.cells.clear()
	check(not content.read_draft(JSON.stringify(draft)),"Reject empty goal")
	draft.mechanics = {"victory":"capture-flags","neutrals":[{"id":"neutral-2","pieceType":"flag","x":2,"y":3}],"flagGoals":{"player":[{"x":1,"y":7}],"enemy":[{"x":7,"y":0}]}}
	check(content.read_draft(JSON.stringify(draft)),"Flag draft")
	state = State.new(content.build("editor-test",content.player_faction))
	check(state.rules().flagGoals.enemy[0].x == 7 and state.rules().flagGoals.player[0].x == 1,"Separate delivery zones")
	draft.mechanics.flagGoals.enemy.clear()
	check(not content.read_draft(JSON.stringify(draft)),"Reject missing rival zone")
	level.next_level_id = "tutorial-01"
	check(not content.read_draft(JSON.stringify(draft)),"Reject campaign links")
	if not failures:
		print("PASS: isolated editor, faction, zones and validation")
	quit(1 if failures else 0)
