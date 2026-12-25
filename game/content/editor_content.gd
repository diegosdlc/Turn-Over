extends "res://content/campaign_content.gd"
## Isolated one-encounter catalogue, using the same validators as campaign data.
var tables := {}
var extra := {}
var player_faction := ""
var briefing := ""

func fail(message: String) -> bool:
	error = message
	return false

func rows(table: String) -> Array:
	if tables.has(table):
		return tables[table]
	return super.rows(table)

func load_mechanics() -> bool:
	return apply_mechanics(extra)

func read_draft(raw: String) -> bool:
	if raw.length() > 131072:
		return fail("El borrador supera el tamaño permitido.")
	var draft = JSON.parse_string(raw)
	if not draft is Dictionary or draft.get("version") != 1 or not draft.get("level") is Dictionary or not draft.get("mechanics") is Dictionary or draft.get("faction") not in SPECIAL:
		return fail("Borrador no compatible.")
	player_faction = draft.faction
	if not draft.get("briefing","") is String or draft.get("briefing","").length() > 900:
		return fail("Texto de misión no válido.")
	briefing = draft.get("briefing","")
	var id = draft.level.get("level_id")
	if not id is String or id.is_empty() or not id.is_valid_filename() or id == TRAINING:
		return fail("Elige otro identificador para el nivel.")
	tables = {"levels":[draft.level],"enemy-formations":draft.get("enemies"),"obstacles":draft.get("walls"),"player-presets":draft.get("band")}
	var ids := {}
	ids[id+"-mission-king"] = true
	for table in tables:
		var list = tables[table]
		if not list is Array or list.size() > 64:
			return fail("Tabla no válida: "+table)
		for row in list:
			if not row is Dictionary or row.get("level_id") != id:
				return fail("ID incorrecto en "+table)
			for key in HEADERS[table].split(","):
				if not row.get(key) is String:
					return fail("Falta el campo "+key)
			if row.has("unit_id"):
				if ids.has(row.unit_id) or row.unit_id.begins_with("neutral-"):
					return fail("ID de pieza repetido o reservado.")
				ids[row.unit_id] = true
	if draft.level.kind != "campaign" or not draft.level.next_level_id.is_empty():
		return fail("La prueba requiere un único nivel.")
	extra = {id:draft.mechanics}
	return load_all()
