extends SceneTree
const Lab = preload("res://scenes/table_lab.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var lab = Lab.instantiate()
	root.add_child(lab)
	await process_frame
	await process_frame
	var board = lab.board_3d
	if board == null or not board.initialized or board.tile_materials.size()!=64 or board.piece_nodes.size()!=12 or lab.state.phase!="play":
		fail("3D lab initialization")
		return
	if board.world.scene_file_path != "res://render/table_world.tscn" or board.world.get_node("Board/Cells").get_child_count() != 64:
		fail("authored world scene contract")
		return
	if board.tile_materials[0] == board.tile_materials[2] or board.tile_base_colors.size() != 64:
		fail("independent tile materials")
		return
	for node in board.piece_nodes.values():
		if not node.scene_file_path.begins_with("res://render/pieces/") or node.get_parent() != board.pieces:
			fail("authored reusable piece scene contract")
			return
	# Existing synthetic player knight at (6,6), legal destination (7,4).
	var source = 54
	var destination = 39
	if board.pick(board.project_cell(source,0.40)) != source:
		fail("3D source picking")
		return
	board.cell_pressed.emit(source)
	if lab.selected != "p-knight":
		fail("3D selection routed to shared controller")
		return
	if board.pick(board.project_cell(destination)) != destination:
		fail("3D destination picking")
		return
	board.cell_pressed.emit(destination)
	var knight = lab.state.unit_by_id("p-knight")
	if lab.state.combatActionsCompleted!=1 or knight.x!=7 or knight.y!=4 or lab.state.currentTurn!="enemy":
		fail("3D movement through authoritative engine")
		return
	await create_timer(0.30).timeout
	if board.piece_nodes["p-knight"].position.distance_to(board.cell_position(7,4))>0.01:
		fail("3D movement visual position")
		return
	print("PASS: 3D table, 64 tiles, 12 figures, orthographic picking and shared engine movement")
	quit(0)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
