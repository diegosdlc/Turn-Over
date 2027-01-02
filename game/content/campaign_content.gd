extends RefCounted
## Canonical staged CSVs; no duplicate editable balance.
const Campaign = preload("res://core/campaign.gd")
const TRAINING := "tutorial-00"
const SPECIAL = {"green":"bishop","red":"rook","yellow":"knight"}
const PIECES = {"king":["Rey","♚","king","royal"],"queen":["Reina","♛","queen","royal"],"bishop":["Alfil","♝","diagonal","bishop"],"knight":["Caballo","♞","knight","knight"],"rook":["Torre","♜","orthogonal","rook"],"pawn":["Peón","♟","pawn","pawn"]}
const HEADERS = {"pieces":"piece_type,base,evolved","levels":"level_id,kind,name,name_key,victory,next_level_id,point_limit,target_row,survive_rounds,ai_depth,ai_randomness,ai_think_delay_ms,mission_king_x,mission_king_y,encroachment_start_action,ai_aggression,ai_profile","enemy-formations":"level_id,unit_id,piece_type,faction,facing,evolution_stage,x,y","obstacles":"level_id,obstacle_id,x,y,type,blocking,asset,scale,y_offset","player-presets":"level_id,unit_id,piece_type,faction,facing,evolution_stage"}
const AI_HEADER = "profile_id,material,captured,mobility,space,objective,prisoner_safety,rescue_potential,pursuit,threat,king_safety,survival_target,own_force,destroy_bonus,center_control,development,quiet_king"
var ai_profiles: Dictionary = {}
var costs: Dictionary = {}
var levels: Dictionary = {}
var enemies: Dictionary = {}
var walls: Dictionary = {}
var presets: Dictionary = {}
var mechanics: Dictionary = {}
var error = ""
var campaign_ids: Array[String] = []

func fail(message: String) -> bool:
	error = message
	push_error(message)
	return false

func rows(table: String) -> Array:
	var f = FileAccess.open("res://staged/"+table+".txt",FileAccess.READ)
	if f == null:
		fail("CSV no disponible: "+table)
		return []
	var header = f.get_csv_line()
	if not header.is_empty():
		header[0] = header[0].trim_prefix("\ufeff")
	if ",".join(header) != (AI_HEADER if table == "ai-profiles" else HEADERS[table]):
		fail("Cabecera incorrecta: "+table)
		return []
	var result = []
	while f.get_position() < f.get_length():
		var cells = f.get_csv_line()
		if cells.size() == 1 and cells[0].strip_edges().is_empty():
			continue
		if cells.size() != header.size():
			fail("Fila incorrecta: "+table)
			return []
		var row = {}
		for i in header.size():
			row[header[i]] = cells[i].strip_edges()
		result.append(row)
	return result

func integer(value: String,low: int,high: int = 2147483647) -> bool:
	return value.is_valid_int() and int(value) >= low and int(value) <= high

func decimal(value: String,low: float,high: float = INF) -> bool:
	return value.is_valid_float() and is_finite(float(value)) and float(value) >= low and float(value) <= high

func coord(r: Dictionary) -> bool:
	return integer(r.x,0,7) and integer(r.y,0,7)

func has_cell(items: Array,x: int,y: int) -> bool:
	for item in items:
		if item.x == x and item.y == y:
			return true
	return false

func has_id(items: Array,id: String) -> bool:
	for item in items:
		if item.id == id:
			return true
	return false

func load_all() -> bool:
	error = ""
	costs.clear()
	ai_profiles.clear()
	levels.clear()
	campaign_ids.clear()
	enemies.clear()
	walls.clear()
	presets.clear()
	for r in rows("pieces"):
		if not PIECES.has(r.piece_type) or costs.has(r.piece_type) or not decimal(r.base,0) or not decimal(r.evolved,0) or float(r.evolved) <= float(r.base):
			return fail("Coste inválido: "+r.piece_type)
		costs[r.piece_type] = {"base":float(r.base),"evolved":float(r.evolved)}
	if not error.is_empty() or costs.size() != PIECES.size():
		return fail("Catálogo de costes incompleto")
	for profile in rows("ai-profiles"):
		var id: String = profile.profile_id
		if id.is_empty() or ai_profiles.has(id):
			return fail("Perfil IA duplicado o vacío: "+id)
		var weights := {}
		for key in profile:
			if key == "profile_id":
				continue
			if not decimal(profile[key],0,2000):
				return fail("Peso IA inválido: "+id+"/"+key)
			weights[key] = float(profile[key])
		ai_profiles[id] = weights
	if not error.is_empty() or ai_profiles.is_empty():
		return fail("Catálogo de perfiles IA incompleto")
	for r in rows("levels"):
		if r.level_id.is_empty() or levels.has(r.level_id) or r.kind not in ["campaign","lab"] or r.victory not in ["elimination","escort-king","capture-king","survive"] or not integer(r.point_limit,3) or int(r.point_limit)%3 != 0:
			return fail("Nivel inválido: "+r.level_id)
		if (not r.target_row.is_empty() and not integer(r.target_row,0,7)) or (r.victory == "escort-king" and r.target_row.is_empty()) or (not r.survive_rounds.is_empty() and not integer(r.survive_rounds,1)) or (r.victory == "survive" and r.survive_rounds.is_empty()) or (not r.encroachment_start_action.is_empty() and not integer(r.encroachment_start_action,1)):
			return fail("Objetivo inválido: "+r.level_id)
		var mission = r.kind == "campaign" and r.victory == "escort-king"
		if mission:
			if not integer(r.mission_king_x,0,7) or not integer(r.mission_king_y,6,7):
				return fail("Rey de misión inválido: "+r.level_id)
		elif not r.mission_king_x.is_empty() or not r.mission_king_y.is_empty():
			return fail("Rey de misión inesperado")
		if not integer(r.ai_depth,1,20) or not decimal(r.ai_randomness,0,1) or not integer(r.ai_think_delay_ms,0,10000) or not decimal(r.ai_aggression,0,5) or not ai_profiles.has(r.ai_profile):
			return fail("Configuración IA inválida: "+r.level_id)
		levels[r.level_id] = r
		if r.kind == "campaign":
			enemies[r.level_id] = []
			walls[r.level_id] = []
			presets[r.level_id] = []
	if not error.is_empty():
		return false
	var topology := Campaign.topology(levels)
	if topology.has("error"):
		return fail(topology.error)
	for r in rows("enemy-formations"):
		if not enemies.has(r.level_id) or not PIECES.has(r.piece_type) or (r.faction != "player" and not SPECIAL.has(r.faction)) or r.facing not in ["north","south"] or r.evolution_stage not in ["base","evolved"] or r.unit_id.is_empty() or not coord(r) or int(r.y)>1:
			return fail("Formación rival inválida")
		var roster = enemies[r.level_id]
		if has_id(roster,r.unit_id) or has_cell(roster,int(r.x),int(r.y)):
			return fail("Formación rival duplicada")
		roster.append(piece(r.unit_id,"enemy",r.piece_type,r.faction,r.facing,r.evolution_stage,int(r.x),int(r.y)))
	if not error.is_empty():
		return false
	for id in enemies:
		var king = false
		for u in enemies[id]:
			king = king or u.pieceType == "king"
		if not king:
			return fail("Falta rey rival: "+id)
	for r in rows("obstacles"):
		if not walls.has(r.level_id) or r.obstacle_id.is_empty() or r.type.is_empty() or r.blocking not in ["true","false"] or not coord(r) or (not r.scale.is_empty() and not decimal(r.scale,0.01)) or (not r.y_offset.is_empty() and not decimal(r.y_offset,-10,10)):
			return fail("Obstáculo inválido")
		var x = int(r.x)
		var y = int(r.y)
		var items = walls[r.level_id]
		if has_id(items,r.obstacle_id) or has_cell(items,x,y) or (r.blocking == "true" and has_cell(enemies[r.level_id],x,y)):
			return fail("Obstáculo solapado")
		items.append({"id":r.obstacle_id,"type":r.type,"name":"Obstáculo","i18nNameKey":"ui.unit.obstacle","x":x,"y":y,"blocking":r.blocking=="true","asset":null if r.asset.is_empty() else r.asset,"className":"tutorial-blocker","scale":1.0 if r.scale.is_empty() else float(r.scale),"yOffset":0.0 if r.y_offset.is_empty() else float(r.y_offset)})
	if not error.is_empty():
		return false
	for id in enemies:
		var r = levels[id]
		if not r.mission_king_x.is_empty():
			for item in walls[id]:
				if item.blocking and item.x == int(r.mission_king_x) and item.y == int(r.mission_king_y):
					return fail("Rey de misión solapado")
	for r in rows("player-presets"):
		if not presets.has(r.level_id) or r.unit_id.is_empty() or (not PIECES.has(r.piece_type) and r.piece_type != "special") or (r.faction != "player" and not SPECIAL.has(r.faction)) or (r.piece_type == "special" and r.faction != "player") or r.facing not in ["north","south"] or r.evolution_stage not in ["base","evolved"]:
			return fail("Reserva de prueba inválida")
		for prev in presets[r.level_id]:
			if prev.unit_id == r.unit_id:
				return fail("Reserva de prueba duplicada")
		presets[r.level_id].append(r)
	if not error.is_empty():
		return false
	for id in presets:
		var affordable = 0
		for r in presets[id]:
			var type = "bishop" if r.piece_type == "special" else r.piece_type
			if costs[type][r.evolution_stage] <= float(levels[id].point_limit)/3.0:
				affordable += 1
		if affordable < 3:
			return fail("Reserva de prueba insuficiente: "+id)
	campaign_ids.assign(topology.order)
	return load_mechanics()

# Separate additive catalogue keeps the existing shared CSV schema unchanged.
func load_mechanics() -> bool:
	return apply_mechanics(JSON.parse_string(FileAccess.get_file_as_string("res://staged/level-mechanics.txt")))

func apply_mechanics(data: Variant) -> bool:
	if not data is Dictionary:
		return fail("Catálogo de mecánicas inválido")
	mechanics = {}
	for id in data:
		var config = data[id]
		if not is_campaign_level(id) or not config is Dictionary:
			return fail("Mecánicas de nivel inválidas: "+id)
		var powers = config.get("factionPowers",{})
		if not powers is Dictionary:
			return fail("Poderes de facción inválidos")
		for faction in powers:
			var power = powers[faction]
			if not SPECIAL.has(faction) or not power is Dictionary:
				return fail("Configuración de poder inválida")
			for key in power:
				if key == "enabled":
					if not power[key] is bool:
						return fail("Activación de poder inválida")
				elif key in ["charges","duration"]:
					var value = power[key]
					if not (value is int or value is float) or value != int(value) or value < (0 if key == "charges" else 1) or value > 10:
						return fail("Límite de poder inválido")
				else:
					return fail("Parámetro de poder desconocido")
		var obstacles = config.get("destructibleObstacles",[])
		var neutrals = config.get("neutrals",[])
		if not obstacles is Array or not neutrals is Array:
			return fail("Listas de mecánicas inválidas")
		for obstacle_id in obstacles:
			if not walls[id].any(func(e): return e.id == obstacle_id and e.blocking and e.type != "encroachment"):
				return fail("Obstáculo destruible inválido: "+str(obstacle_id))
		var roster := []
		for n in neutrals:
			if not n is Dictionary or not n.get("id") is String or not n.id.begins_with("neutral-") or has_id(roster,n.id) or has_id(enemies[id],n.id) or n.get("pieceType") not in ["king","flag"]:
				return fail("Pieza neutral inválida")
			if not valid_square(n) or int(n.y) < 2 or int(n.y) > 5 or has_cell(roster,int(n.x),int(n.y)) or has_cell(walls[id],int(n.x),int(n.y)):
				return fail("Posición neutral inválida")
			if n.pieceType == "flag":
				roster.append({"id":n.id,"team":"neutral","faction":"neutral","pieceType":"flag","name":"Bandera","moveProfile":"none","facing":"north","x":int(n.x),"y":int(n.y)})
				continue
			var goal = n.get("goal")
			if not goal is Dictionary or goal.get("kind") not in ["reach","flee"]:
				return fail("Objetivo neutral inválido")
			if goal.kind == "reach":
				var destinations = goal.get("cells",[goal])
				if not destinations is Array or destinations.is_empty() or destinations.size() > 64:
					return fail("Zona neutral inválida")
				var seen := {}
				for cell in destinations:
					if not cell is Dictionary or not valid_square(cell) or walls[id].any(func(e): return e.blocking and e.x == cell.x and e.y == cell.y):
						return fail("Destino neutral inválido")
					var pos := Vector2i(cell.x,cell.y)
					if seen.has(pos):
						return fail("Destino neutral repetido")
					seen[pos] = true
			elif goal.get("team") not in ["player","enemy"]:
				return fail("Bando de huida inválido")
			var u := piece(n.id,"neutral",n.pieceType,"neutral","north","base",int(n.x),int(n.y))
			u.merge({"evolutionProfile":null,"evolutionStage":null,"neutralGoal":goal},true)
			roster.append(u)
		var objective = config.get("victory")
		var target = config.get("neutralId")
		var zones = config.get("flagGoals",{})
		if objective != null and (objective not in ["protect-neutral","capture-flags"] or levels[id].victory != "elimination"):
			return fail("Misión neutral inválida")
		if objective == "protect-neutral":
			var matches := roster.filter(func(u): return u.id == target and u.pieceType == "king")
			if matches.size() != 1 or matches[0].neutralGoal.kind != "reach":
				return fail("La escolta requiere un rey neutral y un destino")
		if objective == "capture-flags":
			if not roster.any(func(u): return u.pieceType == "flag") or not zones is Dictionary:
				return fail("La misión requiere banderas y zonas")
			for side in ["player","enemy"]:
				var cells = zones.get(side)
				if not cells is Array or cells.is_empty():
					return fail("Falta zona de entrega: "+side)
				for cell in cells:
					if not cell is Dictionary or not valid_square(cell) or walls[id].any(func(e): return e.blocking and e.x == cell.x and e.y == cell.y):
						return fail("Zona de entrega inválida")
		mechanics[id] = {"units":roster,"obstacles":obstacles,"victory":objective,"neutralId":target,"flagGoals":zones,"factionPowers":powers.duplicate(true)}
	return true

func valid_square(value: Dictionary) -> bool:
	for axis in ["x","y"]:
		var coordinate = value.get(axis)
		if not (coordinate is float or coordinate is int) or coordinate != int(coordinate) or coordinate < 0 or coordinate > 7:
			return false
	return true

## Membership and progression are resolved by stable ID, never by row/index.
func is_campaign_level(id: Variant) -> bool:
	return id is String and campaign_ids.has(id)

func next_campaign_level(id: Variant) -> Variant:
	if not is_campaign_level(id):
		return null
	var next: String = levels[id].next_level_id
	return null if next.is_empty() else next

static func piece(id: String,team: String,type: String,faction: String,facing: String,stage: String,x: int=0,y: int=7) -> Dictionary:
	var p = PIECES[type]
	return {"id":id,"team":team,"faction":faction,"facing":facing,"name":p[0],"pieceType":type,"fallbackGlyph":p[1],"moveProfile":p[2],"evolutionProfile":p[3],"evolutionStage":stage,"x":x,"y":y}

func starting_band(faction: String, evolved: bool=false) -> Array:
	var result = []
	var positions = {"king":Vector2i(2,7),"queen":Vector2i(3,7),"pawn":Vector2i(3,6)}
	for type in ["king","queen","pawn",SPECIAL[faction]]:
		var pos = positions.get(type,Vector2i(0,7))
		result.append(piece("player-"+type,"player",type,faction,"north","evolved" if evolved else "base",pos.x,pos.y))
	return result

func preset_band(id: String,faction: String) -> Array:
	var result = []
	for r in presets[id]:
		var type = SPECIAL[faction] if r.piece_type == "special" else r.piece_type
		result.append(piece(r.unit_id,"player",type,faction if r.faction == "player" else r.faction,r.facing,r.evolution_stage))
	return result

func ai_config(id: String) -> Dictionary:
	if not levels.has(id):
		return {}
	var r: Dictionary = levels[id]
	return {"depth":int(r.ai_depth),"randomness":float(r.ai_randomness),"thinkDelayMs":int(r.ai_think_delay_ms),"aggression":float(r.ai_aggression),"profileId":r.ai_profile,"profile":ai_profiles[r.ai_profile].duplicate(true),"searchBudgetMs":4000}

func build(id: String,faction: String,carried: Array=[],use_preset: bool=true) -> Dictionary:
	if not is_campaign_level(id) or not SPECIAL.has(faction):
		return {}
	var r = levels[id]
	var band = []
	if not carried.is_empty():
		for u in carried:
			band.append(piece(u.id,"player",u.pieceType,u.get("faction",faction),u.get("facing","north"),u.get("evolutionStage","base"),int(u.x) if u.get("x") != null else 0,int(u.y) if u.get("y") != null else 7))
	elif use_preset:
		band = preset_band(id,faction)
	else:
		band = starting_band(faction,id != campaign_ids[0] and id != next_campaign_level(TRAINING))
	if not r.mission_king_x.is_empty():
		var mission = piece(id+"-mission-king","player","king",faction,"north","base",int(r.mission_king_x),int(r.mission_king_y))
		mission.merge({"missionKing":true,"evolutionProfile":null,"evolutionStage":null},true)
		band.append(mission)
	var rivals: Array = enemies[id].duplicate(true)
	for rival in rivals:
		if rival.faction == "player":
			rival.faction = faction
	band.append_array(rivals)
	var rules = {"victory":r.victory,"captureChoice":true,"encroachmentStartAction":null if r.encroachment_start_action.is_empty() else int(r.encroachment_start_action)}
	if not r.target_row.is_empty():
		rules["targetRow"] = int(r.target_row)
	if not r.survive_rounds.is_empty():
		rules["surviveRounds"] = int(r.survive_rounds)
	var elements: Array = walls[id].duplicate(true)
	var extra: Dictionary = mechanics.get(id,{})
	band.append_array(extra.get("units",[]).duplicate(true))
	for element in elements:
		if element.id in extra.get("obstacles",[]):
			element["destructible"] = true
	if extra.get("victory") != null:
		rules["victory"] = extra.victory
		rules["neutralId"] = extra.neutralId
		if extra.victory == "capture-flags":
			rules["flagGoals"] = extra.flagGoals.duplicate(true)
	var definition := {"id":id,"name":r.name,"nameKey":null if r.name_key.is_empty() else r.name_key,"nextLevelId":null if r.next_level_id.is_empty() else r.next_level_id,"board":{"size":8,"artwork":"./assets/boards/Tablero (20260812071431).webp","projection":{"width":940,"height":580,"origin":{"x":466,"y":44},"xAxis":{"x":53.75,"y":31.5},"yAxis":{"x":-53.625,"y":31.375}},"artworkFrame":{"width":"163.404255%","height":"171.724138%","left":"-26.595745%","top":"-51.724138%"}},"teams":{"player":faction,"enemy":rivals[0].faction},"deployment":{"team":"player","mode":"alternating","firstTeam":"player","rounds":3,"initialEnemyPieceTypes":["king"],"rows":[6,7],"enemyRows":[0,1],"pointLimit":int(r.point_limit)},"rules":rules,"units":band,"boardElements":elements,"pieceCosts":costs.duplicate(true),"ai":ai_config(id),"difficulty":"normal"}
	if not extra.get("factionPowers",{}).is_empty():
		definition["factionPowers"] = extra.factionPowers.duplicate(true)
	return definition
