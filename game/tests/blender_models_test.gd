extends SceneTree

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var board = load("res://render/table_board.gd").new()
	var holder := Node3D.new()
	root.add_child(holder)
	for model in [["green","knight"],["red","knight"],["yellow","knight"],["green","pawn"]]:
		var faction: String = model[0]
		var kind: String = model[1]
		var piece: Node3D = board.make_piece({"pieceType":kind,"team":"player","faction":faction,"evolutionStage":"evolved","missionKing":true}, true, holder)
		if not piece.has_node("FactionModel") or not piece.has_node("TeamBase") or not piece.get_node("EvolutionRing").visible or not piece.get_node("MissionRing").visible:
			push_error("Blender piece integration failed: " + faction + "/" + kind)
			board.free()
			quit(1)
			return
	var fallback: Node3D = board.make_piece({"pieceType":"rook","team":"enemy","faction":"red"}, false, holder)
	if fallback.has_node("FactionModel") or not fallback.has_node("Body"):
		push_error("Native fallback not preserved")
		board.free()
		quit(1)
		return
	var red_pawn: Node3D = board.make_piece({"pieceType":"pawn","team":"enemy","faction":"red"}, false, holder)
	if red_pawn.has_node("FactionModel") or not red_pawn.has_node("Head"):
		push_error("Non-green pawn fallback not preserved")
		board.free()
		quit(1)
		return
	board.free()
	print("Blender models integration PASS")
	quit(0)
