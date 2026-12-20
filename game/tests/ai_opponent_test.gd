extends SceneTree
const State = preload("res://core/combat_state.gd")
const Content = preload("res://content/campaign_content.gd")
const AI = preload("res://core/ai_opponent.gd")
const Moves = preload("res://core/movement_rules.gd")
const EngineRules = preload("res://core/turn_engine.gd")
const Deploy = preload("res://core/deployment.gd")
const EnemyDeploy = preload("res://core/enemy_deployment.gd")

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool,message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	var content = Content.new()
	if not require(content.load_all(),"AI CSV load"):
		return
	if not require(content.ai_profiles.size()==5,"Five tactical profiles"):
		return
	for id in content.campaign_ids:
		var definition: Dictionary = content.build(id,"green")
		var cfg: Dictionary = definition.ai
		if not require(cfg.depth>0 and content.ai_profiles.has(cfg.profileId),"Configured level AI "+id):
			return
		if not require(AI.effective(cfg,"normal")==cfg and AI.effective(cfg,"easy").depth<=cfg.depth and AI.effective(cfg,"hard").depth>=cfg.depth,"Difficulty "+id):
			return
		var s = State.new(definition,0)
		for wave in 3:
			if not require(s.deploymentTurn == "player" and s.deploymentRound == wave+1 and not EnemyDeploy.place_wave(s),"Player opens every wave"):
				return
			if wave==0:
				var placed := false
				for u in Deploy.roster(s,"player"):
					if not u.inReserve:
						continue
					for y in Deploy.rows(s,u):
						for x in s.size():
							if Deploy.place(s,u,x,y):
								placed = true
								break
						if placed:
							break
					if placed:
						break
				if not require(placed,"Player formation "+id):
					return
			if not require(Deploy.advance(s) and s.deploymentTurn == "enemy" and s.deploymentRound == wave+1,"Player confirms wave"):
				return
			if not require(EnemyDeploy.place_wave(s) and Deploy.finish_enemy(s),"Enemy closes wave "+id+" "+str(wave)):
				return
		if not require(s.phase == "play" and s.currentTurn == "player" and s.combatActionsCompleted == 0,"Begin battle "+id):
			return
		s.currentTurn = "enemy"
		var legal: Array = Moves.legal_actions(s)
		if not require(not legal.is_empty(),"Fixture enemy has actions "+id):
			return
		var before: Dictionary = s.snapshot()
		var ai = AI.new()
		var action = await ai.choose(s,cfg,self,Callable(),48)
		if not require(legal.has(action) and s.snapshot()==before and ai.nodes<=48,"Legal bounded isolated AI "+id):
			return
		var replay = AI.new()
		var same = await replay.choose(s,cfg,self,Callable(),48)
		if not require(action==same,"Deterministic node budget "+id):
			return
		var cancel_search = AI.new()
		var cancelled = await cancel_search.choose(s,cfg,self,func():return false,48)
		if not require(cancelled==null and cancel_search.cancelled and s.snapshot()==before,"Cancelled search"):
			return
		if not require(EngineRules.play(s,action)!=null and s.combatActionsCompleted==1,"Real action application "+id):
			return
	print("PASS: AI profiles, difficulty, deployment, four objectives and isolated deterministic bounded searches")
	quit(0)
