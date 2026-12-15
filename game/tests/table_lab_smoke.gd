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
	var table: Node3D = board.world.get_node("Table")
	var props: Node3D = board.world.get_node("TableProps")
	if not table.scale.is_equal_approx(Vector3(2.0,1.0,2.0)) or props.get_child_count()!=4:
		fail("Expanded editable table and prop markers")
		return
	var normal_size: float = board.camera.size
	board.set_zoom_factor(0.7)
	if not is_equal_approx(board.camera.size,normal_size/0.7) or board.pick(board.project_cell(54,0.40)) != 54:
		fail("Zoom projection and picking")
		return
	board.set_zoom_factor(0.01)
	if not is_equal_approx(board.zoom_factor,0.3) or not lab.zoom_out.disabled:
		fail("Minimum zoom clamp")
		return
	board.set_zoom_factor(10.0)
	if not is_equal_approx(board.zoom_factor,1.25) or not lab.zoom_in.disabled:
		fail("Maximum zoom clamp")
		return
	lab.zoom_reset.pressed.emit()
	if not is_equal_approx(board.camera.size,normal_size):
		fail("Board zoom reset")
		return
	var middle: Vector2 = board.size*0.5
	var initial_camera: Vector3 = board.camera.position
	board.pan_between(middle,middle+Vector2(45,0))
	if board.pan_offset.length()<0.1 or board.camera.position.is_equal_approx(initial_camera):
		fail("Camera lateral pan")
		return
	if board.pick(board.project_cell(54,0.40)) != 54:
		fail("Picking after pan")
		return
	board.set_pan_offset(Vector2(100,100))
	if not board.pan_offset.is_equal_approx(Vector2(13.8,11.5)):
		fail("Pan bounds")
		return
	lab.zoom_reset.pressed.emit()
	if not board.pan_offset.is_zero_approx() or not board.camera.position.is_equal_approx(initial_camera):
		fail("Center camera reset")
		return
	# Raw touch state machine: a pinch changes the camera, never the selection.
	var first := InputEventScreenTouch.new()
	first.index = 0
	first.pressed = true
	var second := InputEventScreenTouch.new()
	second.index = 1
	second.pressed = true
	board.handle_touch(first,middle-Vector2(40,0))
	board.handle_touch(second,middle+Vector2(40,0))
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	board.handle_touch(drag,middle+Vector2(55,0))
	if board.zoom_factor<=1.0:
		fail("Pinch zoom")
		return
	second.pressed = false
	first.pressed = false
	board.handle_touch(second,middle+Vector2(55,0))
	board.handle_touch(first,middle-Vector2(40,0))
	if lab.selected != null or lab.state.combatActionsCompleted != 0 or not board.touches.is_empty():
		fail("Pinch generated a game action")
		return
	lab.zoom_reset.pressed.emit()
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
	if lab.attack_menu.visible:
		fail("Attack menu visible during ordinary movement")
		return
	board.cell_pressed.emit(17)
	board.cell_pressed.emit(41)
	if not lab.attack_menu.visible or lab.pending.size()!=2 or lab.state.combatActionsCompleted!=1:
		fail("Attack must wait for confirmation")
		return
	var before: Vector2 = lab.capture_button.global_position
	if lab.attack_menu.get_child_count()!=2 or lab.capture_button.global_position.x>=lab.destroy_button.global_position.x:
		fail("Two independent left/right attack buttons")
		return
	board.pan_between(middle,middle+Vector2(20,0))
	if lab.capture_button.global_position.is_equal_approx(before):
		fail("Attack menu follows the target when the camera moves")
		return
	lab.zoom_reset.pressed.emit()
	board.cell_pressed.emit(17)
	if lab.attack_menu.visible or not lab.pending.is_empty() or lab.selected!="e-rook" or lab.state.combatActionsCompleted!=1:
		fail("Cancel attack without consuming turn")
		return
	board.cell_pressed.emit(41)
	lab.capture_button.pressed.emit()
	if lab.attack_menu.visible or not lab.pending.is_empty() or not lab.state.unit_by_id("p-rook").captured or lab.state.combatActionsCompleted!=2:
		fail("Contextual capture")
		return
	lab.reset_lab()
	board.cell_pressed.emit(54)
	board.cell_pressed.emit(39)
	board.cell_pressed.emit(17)
	board.cell_pressed.emit(41)
	lab.destroy_button.pressed.emit()
	if lab.attack_menu.visible or not lab.state.unit_by_id("p-rook").destroyed or lab.state.combatActionsCompleted!=2:
		fail("Contextual destroy")
		return
	await create_timer(0.30).timeout
	print("PASS: 3D navigation, ordinary move, contextual attack, cancel, capture and destroy")
	quit(0)

func fail(message: String) -> void:
	push_error(message)
	quit(1)
