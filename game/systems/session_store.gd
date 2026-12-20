extends RefCounted
## Local campaign autosave with lossless Variant types.
const PATH := "user://turn-over-campaign-v1.save"
const VERSION := 1

static func write(state, carried: Array, prior_band: Array, faction: int, path: String = PATH) -> bool:
	var data := {
		"version":VERSION,
		"level":state.level,
		"match_seed":state.matchSeed,
		"snapshot":state.snapshot(),
		"training_read":state.training_read,
		"deployment":{"mode":state.deploymentMode,"round":state.deploymentRound,"turn":state.deploymentTurn,"committed":state.deploymentCommittedIds,"initial_enemy":state.initialEnemyDeploymentIds,"wave_spent":state.deploymentWaveSpent},
		"carried":carried,"prior_band":prior_band,"faction":faction
	}
	var temporary := path+".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(data,false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	return DirAccess.rename_absolute(temporary,path) == OK

static func read(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() < 4:
		return {}
	var data = file.get_var(false)
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	if not data.get("level") is Dictionary or not data.level.get("id") is String or not data.get("snapshot") is Dictionary or not data.get("deployment") is Dictionary:
		return {}
	if not data.get("match_seed") is int or not data.get("faction") is int or data.faction < 0 or data.faction > 2:
		return {}
	if not data.get("carried") is Array or not data.get("prior_band") is Array:
		return {}
	if not data.get("training_read",[]) is Array:
		return {}
	var s: Dictionary = data.snapshot
	var required := {"units":TYPE_ARRAY,"boardElements":TYPE_ARRAY,"teamEvolution":TYPE_DICTIONARY,"currentTurn":TYPE_STRING,"phase":TYPE_STRING,"finished":TYPE_BOOL,"roundsElapsed":TYPE_INT,"combatActionsCompleted":TYPE_INT,"encroachmentSeed":TYPE_INT}
	for key in required:
		if typeof(s.get(key)) != required[key]:
			return {}
	if s.phase not in ["deployment","play"] or s.currentTurn not in ["player","enemy"]:
		return {}
	for key in ["pendingClosure","turnResult"]:
		if not s.has(key) or (s[key] != null and not s[key] is Dictionary):
			return {}
	if s.size() != required.size()+2:
		return {}
	var d: Dictionary = data.deployment
	if not d.get("mode") is String or not d.get("round") is int or d.round < 1 or d.round > 3 or d.get("turn") not in ["player","enemy"] or not d.get("committed") is Array or not d.get("initial_enemy") is Array:
		return {}
	if d.has("wave_spent"):
		if not d.wave_spent is Dictionary:
			return {}
		for team in ["player","enemy"]:
			var waves = d.wave_spent.get(team)
			if not waves is Array or waves.size() != 3:
				return {}
			for value in waves:
				if value != null and (not (value is int or value is float) or value < 0 or not is_finite(float(value))):
					return {}
	return data
