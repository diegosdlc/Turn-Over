extends SceneTree
const State = preload("res://core/combat_state.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const Campaign = preload("res://core/campaign.gd")

func _initialize() -> void:
	call_deferred("_run")

# JSON parser produces floats; compare numerically rather than by storage type.
func equal(a: Variant,b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not equal(a[k],b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not equal(a[i],b[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return a == b
	return a == b

func check(name: String,actual: Variant,expected: Variant) -> bool:
	if equal(actual,expected):
		return true
	push_error(name + "\nactual: " + JSON.stringify(actual) + "\nexpected: " + JSON.stringify(expected))
	quit(1)
	return false

func _run() -> void:
	var fixtures = JSON.parse_string(FileAccess.get_file_as_string("res://staged/combat-parity.txt"))
	if not fixtures is Array or fixtures.is_empty():
		push_error("Missing JS-generated parity fixtures")
		quit(1)
		return
	var steps = 0
	for f in fixtures:
		var s = State.new(f.level,int(f.seed))
		s.restore(f.initial)
		if not check(f.name+" initial legal",Moves.legal_actions(s),f.initialLegal):
			return
		var before = s.snapshot()
		if not check(f.name+" invalid action",EngineRules.apply_action(s,{"unitId":"invalid","kind":"move","x":99,"y":99}),null) or not check(f.name+" invalid no mutation",s.snapshot(),before):
			return
		for step in f.sequence:
			if step.get("resolve",false):
				if not check(f.name+" resolve",EngineRules.resolve(s),step.result):
					return
			else:
				if not check(f.name+" legal",Moves.legal_actions(s),step.legal):
					return
				var fork = s.fork()
				var result = EngineRules.play(fork,step.action)
				if result == null or not check(f.name+" clone transition",result.transition,step.transition) or not check(f.name+" clone lifecycle",result.lifecycle,step.lifecycle) or not check(f.name+" clone state",fork.snapshot(),step.after):
					quit(1)
					return
				var actual = EngineRules.play(s,step.action)
				if actual == null or not check(f.name+" transition",actual.transition,step.transition) or not check(f.name+" lifecycle",actual.lifecycle,step.lifecycle):
					quit(1)
					return
			if not check(f.name+" state",s.snapshot(),step.after):
				return
			steps += 1
		if not check(f.name+" final legal",Moves.legal_actions(s),f.finalLegal) or not check(f.name+" campaign",Campaign.next_band(s.units,f.level.id),f.campaign):
			return
	print("PASS: %d JS/Godot reference fixtures, %d transitions" % [fixtures.size(),steps])
	quit(0)
