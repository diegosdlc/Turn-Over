extends SceneTree
const Lab = preload("res://scenes/table_lab.tscn")
const Deploy = preload("res://core/deployment.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var menu = Lab.instantiate()
	menu.manual_opponent = true
	menu.save_path = "user://turn-over-start-menu-test.save"
	menu.preferences_path = "user://turn-over-preferences-test.cfg"
	if FileAccess.file_exists(menu.preferences_path):
		DirAccess.remove_absolute(menu.preferences_path)
	if FileAccess.file_exists(menu.save_path):
		DirAccess.remove_absolute(menu.save_path)
	root.add_child(menu)
	await process_frame
	await process_frame
	var menu_board = menu.board_3d
	if not menu_board.start_menu or menu.state != null or menu_board.book.menu_loadable or menu_board.camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		fail("Initial physical menu without save")
		return
	# The intro owns input; the book enters before the coins become visible.
	if not menu_board.start_intro_active or not menu_board.book_transition or menu_board.book.menu_coins.visible:
		fail("Start intro blocks interaction and stages the book first")
		return
	menu_board.tap_cell(menu_board.project_menu("new"))
	menu_board.tap_cell(menu_board.project_menu("rules"))
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	if menu.state != null or menu_board.book_focused or menu_board.audio.music_enabled:
		fail("Start intro rejects menu actions")
		return
	await create_timer(2.5).timeout
	if menu_board.start_intro_active or menu_board.book_transition or not menu_board.book.global_transform.is_equal_approx(menu_board.book_home) or not menu_board.book.menu_coins.visible:
		fail("Start intro settles the book and both coins")
		return
	for i in 2:
		var coin: Node3D = menu_board.book.menu_coins.get_child(i)
		var target: Vector3 = menu_board.book.menu_coin_position(i)
		if not coin.position.is_equal_approx(target) or not coin.rotation.is_zero_approx() or target.z-0.56 <= 2.19 or not is_equal_approx(target.y,0.075):
			fail("Menu coin rests on the table beyond the closed cover")
			return
	if not menu_board.camera.rotation_degrees.is_equal_approx(Vector3(-65,0,0)):
		fail("Start menu restores the original camera pitch")
		return
	var bookmarks: Array = menu_board.book.reading_tabs.get_children()
	if bookmarks.size() != 6 or not menu_board.book.reading_tabs.is_visible_in_tree():
		fail("Closed book keeps all three physical bookmarks and labels")
		return
	# Verify the extremities of the closed book, bookmarks and coin row stay framed.
	var initial_window: Vector2i = root.size
	for dimensions in [Vector2i(1280,720),Vector2i(640,960),Vector2i(390,844)]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		for point in [Vector3(-0.05,0.04,-2.19),Vector3(2.73,0.315,2.19),Vector3(3.70,0.23,-1.59),Vector3(3.70,0.23,0.29),Vector3(0.17,0.075,3.49),Vector3(2.52,0.075,3.49)]:
			var projected: Vector2 = menu_board.camera.unproject_position(menu_board.book.to_global(point))
			if not Rect2(Vector2.ZERO,Vector2(menu_board.view.size)).has_point(projected):
				fail("Start menu framing across aspect ratios")
				return
		if not speaker_framed(menu_board):
			fail("Speaker stays fully framed in the start menu")
			return
	root.size = initial_window
	await process_frame
	await process_frame
	await process_frame
	menu_board.tap_cell(menu_board.project_menu("mission"))
	menu_board.tap_cell(menu_board.project_menu("load"))
	if menu_board.book_focused or menu.state != null:
		fail("Mission and unavailable load are locked")
		return
	# Speaker is a fixed table prop, not part of the animated notebook or board.
	var speaker_home: Vector3 = menu_board.speaker.global_position
	if menu_board.speaker.get_parent() == menu_board.book or menu_board.speaker.position.z+menu_board.speaker.HALF_DEPTH >= -2.19:
		fail("Speaker sits separately above the notebook")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	if not menu_board.audio.music_enabled or not menu_board.audio.music.playing or menu_board.audio.music_level != 3 or not menu_board.speaker.sound_mark.visible or menu_board.speaker.mute_mark.visible:
		fail("Speaker unmutes the shared music controller")
		return
	menu_board.tap_cell(menu_board.project_speaker("up"))
	if menu_board.audio.music_level != 4 or menu_board.audio.music.volume_db <= -16.0:
		fail("Speaker raises actual music volume")
		return
	menu_board.tap_cell(menu_board.project_speaker("down"))
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	if menu_board.audio.music_enabled or not menu_board.audio.music.stream_paused or menu_board.audio.music_level != 3 or not menu_board.speaker.mute_mark.visible or menu_board.speaker.sound_mark.visible or menu_board.book_focused or menu.state != null:
		fail("Mute preserves volume and does not activate the menu")
		return
	# A tap on the leather cover itself opens basic rules.
	var cover_center: Vector3 = menu_board.book.to_global(Vector3(1.34,0.32,0))
	var cover_point: Vector2 = menu_board.camera.unproject_position(cover_center)/Vector2(menu_board.view.size)*menu_board.size
	menu_board.tap_cell(cover_point)
	await create_timer(0.65).timeout
	if not menu_board.book_focused or menu_board.book.section != "rules" or not menu_board.book.targets.has("rules") or not menu_board.book.targets.has("options") or menu_board.book.targets.has("mission"):
		fail("Basic rules available in start notebook")
		return
	if not manual_fits(menu_board.book,0):
		fail("Blank left page and localized contents on the right")
		return
	# Zoom the open start-menu book around the pointer, not the table.
	var reading_position: Vector3 = menu_board.camera.position
	var reading_span: float = menu_board.camera.size
	var reading_fov: float = menu_board.camera.fov
	var reading_anchor: Vector2 = menu_board.size*0.5+Vector2(45,0)
	var anchor_before: Vector3 = menu_board.book_plane_at(reading_anchor)
	menu_board.update_book_view(1.45,reading_anchor,reading_anchor)
	var anchor_after: Vector3 = menu_board.book_plane_at(reading_anchor)
	if not is_equal_approx(menu_board.book_zoom_factor,1.45) or not is_equal_approx(menu_board.camera.size,reading_span/1.45) or menu_board.camera.fov >= reading_fov or not anchor_before.is_equal_approx(anchor_after) or not is_equal_approx(menu_board.zoom_factor,1.0) or not menu_board.pan_offset.is_zero_approx():
		fail("Anchored reading zoom leaves board camera state unchanged")
		return
	var prior_book_pan: Vector2 = menu_board.book_pan_offset
	menu_board.pan_between(reading_anchor,reading_anchor+Vector2(80,30))
	if menu_board.book_pan_offset.is_equal_approx(prior_book_pan) or menu_board.book.page != 0:
		fail("Panning the magnified book does not turn a page")
		return
	menu_board.update_book_view(50.0,reading_anchor,reading_anchor)
	if not is_equal_approx(menu_board.book_zoom_factor,4.0):
		fail("Reading zoom upper limit")
		return
	root.size = Vector2i(390,844)
	await process_frame
	await process_frame
	await process_frame
	if not is_equal_approx(menu_board.book_zoom_factor,4.0) or not is_equal_approx(menu_board.camera.size,menu_board.reading_size()):
		fail("Portrait resize preserves book magnification")
		return
	if not all_book_corners_reachable(menu_board):
		fail("All manual page corners are reachable at 400% in portrait")
		return
	root.size = initial_window
	await process_frame
	await process_frame
	await process_frame
	if not all_book_corners_reachable(menu_board):
		fail("All manual page corners are reachable at 400% in landscape")
		return
	menu_board.update_book_view(0.1,reading_anchor,reading_anchor)
	if not is_equal_approx(menu_board.book_zoom_factor,1.0) or not menu_board.book_pan_offset.is_zero_approx() or not menu_board.camera.position.is_equal_approx(reading_position) or not is_equal_approx(menu_board.camera.fov,reading_fov):
		fail("Reading zoom-out restores full spread")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	if not menu_board.book_focused or not menu_board.audio.music_enabled or menu_board.audio.music.stream_paused or not menu_board.speaker.global_position.is_equal_approx(speaker_home):
		fail("Speaker works in reading view without closing the notebook")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	var first_ink: Texture2D = menu_board.book.surface.get_texture()
	menu_board.book.change_page(1)
	await create_timer(0.20).timeout
	if not menu_board.book.reading_tabs.is_visible_in_tree() or menu_board.book.reading_tabs.get_children() != bookmarks:
		fail("Turning a page keeps the original bookmark meshes and labels")
		return
	var second_ink: Texture2D = menu_board.book.surface.get_texture()
	if not menu_board.book.busy or not menu_board.book.turn_leaf.visible or menu_board.book.sheet.visible or first_ink == second_ink or menu_board.book.page != 0:
		fail("Forward turn preserves the previous spread until the leaf lands")
		return
	if menu_board.book.turn_front.material_override.albedo_texture != first_ink or menu_board.book.turn_back.material_override.albedo_texture != second_ink or menu_board.book.turn_under_right.material_override.albedo_texture != second_ink or menu_board.book.turn_under_left.material_override.albedo_texture != first_ink:
		fail("Forward turn uses the old front, new back and mixed spread")
		return
	menu_board.update_book_view(1.6,reading_anchor,reading_anchor)
	if not is_equal_approx(menu_board.book_zoom_factor,1.0):
		fail("Reading zoom is blocked while a page turns")
		return
	menu_board.toggle_book()
	if not menu_board.book_focused:
		fail("Cannot close notebook mid-turn")
		return
	await create_timer(0.65).timeout
	if menu_board.book.page != 1 or menu_board.book.busy or menu_board.book.turn_leaf.visible or not menu_board.book.sheet.visible or menu_board.book.sheet.material_override.albedo_texture != second_ink:
		fail("Basic rules pagination in start notebook")
		return
	if not manual_fits(menu_board.book,1):
		fail("Localized mission and deployment spread")
		return
	menu_board.book.change_page(-1)
	await create_timer(0.20).timeout
	if not menu_board.book.busy or menu_board.book.turn_front.material_override.albedo_texture != first_ink or menu_board.book.turn_back.material_override.albedo_texture != second_ink or menu_board.book.turn_under_left.material_override.albedo_texture != first_ink or menu_board.book.turn_under_right.material_override.albedo_texture != second_ink:
		fail("Backward turn uses the reversed leaf and incoming left page")
		return
	await create_timer(0.65).timeout
	if menu_board.book.page != 0 or menu_board.book.busy:
		fail("Backward turn settles the preceding spread")
		return
	menu_board.toggle_book()
	await create_timer(0.65).timeout
	menu_board.tap_cell(menu_board.project_menu("options"))
	await create_timer(0.65).timeout
	if not menu_board.book_focused or menu_board.book.section != "options" or not menu_board.book.targets.has("rules") or menu_board.book.targets.has("mission"):
		fail("Start notebook options remain available")
		return
	if not menu_board.book.targets.has("faction_powers") or not menu.faction_powers_enabled:
		fail("Settings exposes the enabled-by-default faction powers option")
		return
	menu_board.tap_cell(book_point(menu_board,menu_board.book.targets["faction_powers"].get_center()))
	if menu.faction_powers_enabled or menu_board.book.faction_powers_enabled or menu.Preferences.powers_enabled(menu.preferences_path):
		fail("Physical settings toggle persists disabled preference")
		return
	if not menu_board.book.targets.has("credits"):
		fail("Settings exposes a credits link")
		return
	menu_board.tap_cell(book_point(menu_board,Vector2(259,660)))
	await create_timer(0.75).timeout
	if menu_board.book.targets.has("music") or menu_board.book.page != 1:
		fail("Settings credits replace notebook music control")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	for i in 3:
		menu_board.tap_cell(menu_board.project_speaker("down"))
	if menu_board.audio.music_enabled or menu_board.audio.music_level != 0:
		fail("Speaker volume is clamped at zero and mutes")
		return
	menu_board.tap_cell(menu_board.project_speaker("up"))
	if not menu_board.audio.music_enabled or menu_board.audio.music_level != 1 or not menu_board.book_focused:
		fail("Raising volume from zero restores music without closing options")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	menu_board.toggle_book()
	await create_timer(0.65).timeout
	menu_board.tap_cell(menu_board.project_menu("new"))
	if not menu_board.book_transition or menu.state != null:
		fail("New campaigns travel to the bands before starting")
		return
	await wait_transition(menu_board)
	var picker = menu_board.picker
	if picker == null or picker.groups.size() != 3 or picker.get_parent() != menu_board.world.get_node("TableProps/Far") or not menu_board.book.visible:
		fail("Bands share the table with the book")
		return
	var overview_position: Vector3 = menu_board.camera.position
	for dimensions in [Vector2i(1280,720),Vector2i(390,844),initial_window]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		for card in picker.cards:
			for corner in [Vector3(-1.64,0.04,-1),Vector3(1.64,0.04,-1),Vector3(-1.64,0.04,1),Vector3(1.64,0.04,1)]:
				var pos: Vector2 = menu_board.camera.unproject_position(card.to_global(corner))
				if not Rect2(Vector2.ZERO,Vector2(menu_board.view.size)).has_point(pos):
					fail("Physical cards stay in frame at "+str(dimensions))
					return
	for i in 3:
		menu_board.tap_cell(menu_board.project_band(picker.cards[i]))
		await wait_transition(menu_board)
		if picker.selected != i or not picker.confirm.visible or menu_board.camera.position.is_equal_approx(overview_position):
			fail("Camera focuses the tapped card")
			return
		menu_board.tap_cell(menu_board.project_band(picker.back))
		await wait_transition(menu_board)
		if picker.selected != -1 or not menu_board.camera.position.is_equal_approx(overview_position):
			fail("Back restores the full lineup")
			return
	menu_board.tap_cell(menu_board.project_band(picker.back))
	await wait_transition(menu_board)
	if menu_board.picker != null or menu.state != null or not menu_board.camera.position.is_equal_approx(menu_board.book_camera_position(false)):
		fail("Cancel returns to the intact menu")
		return
	menu_board.tap_cell(menu_board.project_menu("new"))
	await wait_transition(menu_board)
	picker = menu_board.picker
	menu_board.tap_cell(menu_board.project_band(picker.cards[0]))
	await wait_transition(menu_board)
	var band_position: Vector3 = menu_board.camera.position
	menu_board.tap_cell(menu_board.project_band(picker.confirm))
	await picker.finished
	await create_timer(0.20).timeout
	if not menu_board.camera.position.is_equal_approx(band_position):
		fail("Confirmation cannot snap back to the book")
		return
	if not menu_board.book_transition or not menu_board.book.menu_coins.visible or menu_board.return_available or menu_board.book.menu_coins.get_child(0).position.is_equal_approx(menu_board.book.menu_coin_position(0)):
		fail("Start coins exit before the return coin enters")
		return
	# Check the actual projected geometry in the last rendered frames. A
	# picker removed in view used to pass the final-state-only assertion.
	var cleared_frame := false
	var moved_frame := false
	var initial_group: Vector3 = picker.groups[0].global_position
	while menu_board.picker != null:
		if not picker.is_visible_in_tree():
			fail("Band collection was hidden during the camera move")
			return
		if not picker.groups[0].global_position.is_equal_approx(initial_group):
			moved_frame = true
			cleared_frame = bands_above_view(menu_board,picker)
		await process_frame
	if not moved_frame or not cleared_frame:
		fail("Miniatures, cards and coins must leave the shot before cleanup")
		return
	await wait_transition(menu_board)
	if menu_board.picker != null or menu_board.start_menu or menu_board.book_transition or menu.state == null or menu.state.phase != "deployment" or menu_board.book.start_menu:
		fail("New game camera transition")
		return
	if menu_board.budget_cards.size() != 2 or not menu_board.budget_cards[0].visible or not menu_board.budget_cards[1].visible:
		fail("Two physical budget cards visible in deployment")
		return
	var deck = menu_board.deck
	if not menu.phase_notice.visible or deck.is_open():
		fail("Opening notice and lesson cannot overlap")
		return
	while menu.phase_notice.visible:
		await process_frame
	if not deck.is_open() or deck.cards.size() != 1 or deck.cards[0].lesson != "area" or deck.can_navigate(1):
		fail("Training opens only the first lesson on arrival")
		return
	await create_timer(0.55).timeout
	deck.close_card()
	await create_timer(0.55).timeout
	if menu.state.training_read != ["area"] or deck.read_cards.size() != 1:
		fail("First lesson goes into the review pile")
		return
	var player_budget = menu_board.budget_cards[1]
	if player_budget.data.budget != Deploy.limit(menu.state) or player_budget.data.quota != Deploy.quota(menu.state,"player"):
		fail("Budget card uses authoritative limits")
		return
	# Focus the physical budget card and restore the exact board camera.
	var budget_before: Vector3 = menu_board.camera.position
	var budget_zoom: float = menu_board.camera.size
	var budget_point: Vector2 = menu_board.camera.unproject_position(player_budget.global_position+Vector3.UP*0.037)/Vector2(menu_board.view.size)*menu_board.size
	menu_board.tap_cell(budget_point)
	await wait_transition(menu_board)
	if menu_board.focused_budget != player_budget or not menu_board.camera.rotation_degrees.is_equal_approx(Vector3(-90,0,0)):
		fail("Budget card focuses via table picking")
		return
	menu_board.tap_cell(Vector2(1,1))
	await wait_transition(menu_board)
	if menu_board.focused_budget != null or not menu_board.camera.position.is_equal_approx(budget_before) or not is_equal_approx(menu_board.camera.size,budget_zoom):
		fail("Budget focus restores board camera")
		return
	var reference = menu_board.piece_reference
	var reference_model: Node3D = reference.ordered_cards[0]
	var reference_home: Transform3D = reference_model.global_transform
	var reference_point: Vector2 = menu_board.camera.unproject_position(reference_model.global_position)/Vector2(menu_board.view.size)*menu_board.size
	if menu.state.powers_enabled:
		fail("New encounter inherits disabled global preference")
		return
	menu.change_faction_powers(true)
	if not menu.state.powers_enabled or not menu.Preferences.powers_enabled(menu.preferences_path):
		fail("Re-enabled preference applies to the current encounter and persists")
		return
	DirAccess.remove_absolute(menu.preferences_path)
	var reference_state: Dictionary = menu.state.snapshot()
	menu_board.tap_cell(reference_point)
	if not reference.is_open() or not menu_board.card_is_open() or not reference.travelling:
		fail("Physical reference opens through table picking")
		return
	await create_timer(0.55).timeout
	var reference_center: Vector2 = menu_board.camera.unproject_position(reference_model.global_position)/Vector2(menu_board.view.size)*menu_board.size
	reference.pointer_down(-1,reference_center)
	reference.pointer_up(-1,reference_center)
	await process_frame
	if not is_equal_approx(absf(reference.yaw),PI):
		fail("Reference flips to promoted face")
		return
	reference.close_card()
	await create_timer(0.55).timeout
	if reference.is_open() or not reference_model.global_transform.is_equal_approx(reference_home) or menu.state.snapshot() != reference_state:
		fail("Reference returns to its original position without changing game state")
		return
	# Separate multi-card fixture exercises both piles and navigation without
	# exposing future training lessons in a real match.
	var messages := []
	for i in 5:
		messages.append({"title":"ui.welcome.eyebrow","body":"deck.welcome.tutorial_01"})
	deck.set_cards(messages)
	deck.play_entry()
	await deck.entry_motion.finished
	if deck.entering or deck.entry_pending or deck.get_children().any(func(child): return child is Label3D):
		fail("Deck arrival settles without floating pile labels")
		return
	var deck_point: Vector2 = menu_board.camera.unproject_position(deck.to_global(Vector3(0,0.185,0)))/Vector2(menu_board.view.size)*menu_board.size
	if not deck.visible or deck.cards.size() != 5 or not menu_board.deck_at(deck_point):
		fail("Physical tutorial deck is present and pickable")
		return
	var first_card: Node3D = deck.pending_cards[0]
	var resting: Transform3D = first_card.global_transform
	menu_board.tap_cell(deck_point)
	if not deck.is_open() or not deck.travelling or deck.card_model != first_card or deck.heading.text != "Objetivo de la misión":
		fail("Tutorial welcome card opens")
		return
	var before_card: Dictionary = menu.state.snapshot()
	# Simulate a pending enemy wave to check that the reader blocks the AI.
	menu.state.deploymentTurn = "enemy"
	menu.manual_opponent = false
	if not menu.automatic_enemy_turn() or menu.can_run_ai():
		fail("Open message blocks automatic enemy turn")
		return
	await process_frame
	menu.manual_opponent = true
	menu.state.deploymentTurn = "player"
	await create_timer(0.55).timeout
	if deck.travelling or deck.card_model.global_transform.is_equal_approx(resting) or not deck.card_model.global_transform.is_equal_approx(deck.reading_transform()):
		fail("Physical card travels to the camera")
		return
	if deck.can_navigate(-1) or not deck.can_navigate(1):
		fail("First card has only forward navigation")
		return
	# Navigation must be drawn as visible, contrasting vector geometry inside
	# the printed border, independently of platform font/glyph support.
	for button in [deck.previous,deck.following]:
		var icon = button.get_node("ArrowIcon")
		if not button.visible or not icon.visible or icon.polygon.size() != 7 or button.color.a != 1.0 or icon.color.a != 1.0 or not Rect2(Vector2(23,23),Vector2(594,824)).encloses(Rect2(button.position,button.size)):
			fail("Printed navigation artwork is missing or outside the card")
			return
	if deck.previous.color == deck.following.color or deck.following.color == deck.following.get_node("ArrowIcon").color:
		fail("Navigation buttons need distinct disabled and contrasting enabled styles")
		return
	var center: Vector2 = menu_board.camera.unproject_position(deck.card_model.global_position)/Vector2(menu_board.view.size)*menu_board.size
	var before_rotation: Basis = deck.card_model.global_transform.basis
	deck.pointer_down(-1,center)
	deck.pointer_move(-1,center+Vector2(260,30))
	deck.pointer_up(-1,center+Vector2(260,30))
	if deck.card_model.global_transform.basis.is_equal_approx(before_rotation) or not deck.is_open():
		fail("Dragging rotates the physical card without dismissing it")
		return
	menu_board.tap_cell(menu_board.project_cell(54))
	if menu.state.snapshot() != before_card or deck.pending_cards.size() != 5:
		fail("Reading tutorial does not change encounter")
		return
	deck.close_card()
	if not deck.is_open() or not deck.travelling:
		fail("Card return retains input lock")
		return
	await create_timer(0.55).timeout
	if deck.is_open() or deck.read_cards.size() != 1 or deck.read_cards[0] != first_card or deck.pending_cards.size() != 4 or first_card.global_transform.is_equal_approx(resting):
		fail("Read card moves to a separate physical pile")
		return
	var read_point: Vector2 = menu_board.camera.unproject_position(first_card.global_position)/Vector2(menu_board.view.size)*menu_board.size
	if menu_board.deck_pile_at(read_point) != "read":
		fail("Read pile is independently pickable")
		return
	menu_board.tap_cell(read_point)
	await create_timer(0.55).timeout
	if deck.card_model != first_card:
		fail("Read pile retrieves the same card")
		return
	deck.close_card()
	await create_timer(0.55).timeout
	var next_card: Node3D = deck.pending_cards[0]
	deck.open_card()
	await create_timer(0.55).timeout
	if deck.card_model != next_card or next_card == first_card:
		fail("Next message is a distinct physical card")
		return
	deck.close_card()
	await create_timer(0.55).timeout
	# Printed arrows draw distinct adjacent models without dismissing the reader.
	var third: Node3D = deck.pending_cards[0]
	deck.open_card()
	await create_timer(0.55).timeout
	var prev_point: Vector2 = menu_board.camera.unproject_position(third.to_global(Vector3(-deck.card_width*0.25,-deck.card_depth*0.425,0)))/Vector2(menu_board.view.size)*menu_board.size
	deck.pointer_down(-1,prev_point)
	deck.pointer_up(-1,prev_point)
	if not deck.is_open() or not deck.travelling:
		fail("Previous arrow starts physical card exchange")
		return
	await create_timer(0.95).timeout
	if not deck.is_open() or deck.travelling or deck.card_model != next_card or deck.read_cards.size() != 3:
		fail("Previous arrow retrieves preceding read card and keeps reader open")
		return
	var forward_point: Vector2 = menu_board.camera.unproject_position(next_card.to_global(Vector3(deck.card_width*0.25,-deck.card_depth*0.425,0)))/Vector2(menu_board.view.size)*menu_board.size
	deck.pointer_down(-1,forward_point)
	deck.pointer_up(-1,forward_point)
	await create_timer(0.95).timeout
	if deck.card_model != third or deck.travelling or menu.state.snapshot() != before_card:
		fail("Next arrow returns to adjacent physical card without game input")
		return
	var outside := Vector2(1,1)
	deck.pointer_down(-1,outside)
	deck.pointer_up(-1,outside)
	await create_timer(0.55).timeout
	if deck.is_open() or deck.read_cards.size() != 3 or deck.pending_cards.size() != 2:
		fail("Tap outside dismisses the card into the read pile")
		return
	for data in deck.cards:
		for language in ["es","en"]:
			if not deck.text_fits(data[language],deck.BODY_AREA,deck.body.get_theme_font("font"),deck.BODY_MAX):
				fail("Authored tutorial card must fit at full font size")
				return
	# Every authored tutorial/mission message must fit at full size in both languages.
	for key in ["deck.welcome.tutorial_01","deck.welcome.tutorial_02","deck.welcome.tutorial_03","deck.welcome.tutorial_04","deck.tutorial.budget","deck.tutorial.area","deck.tutorial.movement","deck.tutorial.capture","deck.tutorial.obstacles"]:
		for language in ["es","en"]:
			var copy: String = deck.localized(key,language,true).replace("{row}","8").replace("{rounds}","999").replace("{quota}","7")
			if copy.length()>140 or not deck.text_fits(copy,deck.BODY_AREA,deck.body.get_theme_font("font"),deck.BODY_MAX):
				fail("Authored card must be concise and fit at full font size: "+key)
				return
	var long_copy: String = "Texto de prueba para comprobar que la carta conserva todo el contenido. ".repeat(40).strip_edges()
	var parts: Array[String] = deck.split_body(long_copy)
	if parts.size() < 2 or " ".join(parts) != long_copy:
		fail("Long content splits into complete physical cards without loss")
		return
	for part in parts:
		if not deck.text_fits(part,deck.BODY_AREA,deck.body.get_theme_font("font"),deck.BODY_MIN):
			fail("Split content remains within the card frame")
			return
	var path: String = menu.save_path
	# Change the deployment before returning; verify the exact state survives.
	var return_fixture_placed := false
	for id in menu_board.reserve_positions:
		if not menu_board.deployment_info[id].editable:
			continue
		var unit = menu.state.unit_by_id(id)
		for y in 8:
			for x in 8:
				if Deploy.place(menu.state,unit,x,y):
					return_fixture_placed = true
					break
			if return_fixture_placed:
				break
		if return_fixture_placed:
			break
	if not return_fixture_placed:
		fail("Return menu deployment fixture")
		return
	# The two-pile navigation fixture above stands in for already-read lessons.
	menu.state.training_read.append("budget")
	menu.refresh()
	var active_budget = menu_board.budget_cards[0 if menu.state.deploymentTurn == "enemy" else 1]
	if active_budget.marks[menu.state.deploymentRound-1] != roundi(Deploy.spent(menu.state,menu.state.deploymentTurn,true)):
		fail("Budget tally follows live placed points")
		return
	var wave_index: int = menu.state.deploymentRound-1
	if active_budget.drawn[wave_index] >= float(active_budget.marks[wave_index]):
		fail("New tally starts with progressive drawing")
		return
	await create_timer(float(active_budget.marks[wave_index])*active_budget.STROKE_SECONDS+0.15).timeout
	if not is_equal_approx(active_budget.drawn[wave_index],float(active_budget.marks[wave_index])):
		fail("New tally animation reaches authoritative cost")
		return
	await create_timer(0.5).timeout
	var expected: Dictionary = menu.state.snapshot()
	var committed: Array = menu.state.deploymentCommittedIds.duplicate()
	var return_anchor_position: Vector3 = menu_board.return_anchor.global_position
	if menu_board.return_anchor.get_parent() == menu_board.book or menu_board.book.to_local(return_anchor_position).z <= 2.72:
		fail("Return coin is independent of the notebook and outside its pages")
		return
	menu_board.set_zoom_factor(0.3)
	if not menu_board.return_available or menu_board.return_enabled():
		fail("Return coin is present but disabled outside the reading view")
		return
	var speaker_touch: Vector2 = menu_board.project_speaker("mute")
	var press := InputEventScreenTouch.new()
	press.index = 9
	press.pressed = true
	press.position = speaker_touch
	menu_board.handle_touch(press,speaker_touch)
	press.pressed = false
	menu_board.handle_touch(press,speaker_touch)
	if not menu_board.audio.music_enabled or menu.state.snapshot() != expected or menu_board.book_focused:
		fail("Speaker touch works in overview without changing the campaign")
		return
	menu_board.tap_cell(menu_board.project_speaker("mute"))
	menu_board.tap_cell(menu_board.project_return_coin())
	menu.return_to_menu()
	if menu_board.start_menu or menu_board.book_transition or menu.state == null or menu.state.snapshot() != expected:
		fail("Closed-cover return coin cannot leave the campaign")
		return
	var pending_top: Node3D = deck.pending_cards[0]
	var read_top: Node3D = deck.read_cards[0]
	var pending_home: Transform3D = pending_top.global_transform
	var read_home: Transform3D = read_top.global_transform
	menu_board.toggle_book()
	while menu_board.book_transition:
		if not pending_top.is_visible_in_tree() or not read_top.is_visible_in_tree() or not menu_board.book.reading_tabs.is_visible_in_tree():
			fail("Deck and bookmarks remain visible throughout book focus")
			return
		await process_frame
	if deck.entering or not pending_top.global_transform.is_equal_approx(pending_home) or not read_top.global_transform.is_equal_approx(read_home) or menu_board.book.reading_tabs.get_children() != bookmarks:
		fail("Reading preserves the two piles and all bookmark instances")
		return
	if not menu_board.return_enabled() or not menu_board.return_anchor.global_position.is_equal_approx(return_anchor_position) or menu_board.camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		fail("Return coin enables only in the reading view")
		return
	if not menu_board.camera.rotation_degrees.is_equal_approx(Vector3(-65,0,0)):
		fail("Reading view shares the original menu camera pitch")
		return
	# The open pages, physical bookmarks and the return coin must fit together.
	for dimensions in [Vector2i(1280,720),Vector2i(640,960),Vector2i(390,844)]:
		root.size = dimensions
		await process_frame
		await process_frame
		await process_frame
		for point in [Vector3(-2.73,0.245,-2.19),Vector3(-2.73,0.245,2.19),Vector3(3.79,0.30,-1.75),Vector3(3.79,0.30,2.1),Vector3(1.34,0.075,3.48)]:
			var projected: Vector2 = menu_board.camera.unproject_position(menu_board.book.to_global(point))
			if not Rect2(Vector2.ZERO,Vector2(menu_board.view.size)).has_point(projected):
				fail("Reading view and return coin framing across aspect ratios")
				return
		if not speaker_framed(menu_board):
			fail("Speaker stays fully framed in the reading view")
			return
	root.size = initial_window
	await process_frame
	await process_frame
	await process_frame
	menu_board.tap_cell(menu_board.project_return_coin())
	# Wait for HUD layout and the first motion frame even at low frame rates.
	while menu_board.book_transition and menu_board.return_anchor.global_position.is_equal_approx(return_anchor_position):
		await process_frame
	if not is_instance_valid(pending_top) or not pending_top.is_visible_in_tree() or pending_top.global_transform.is_equal_approx(pending_home):
		fail("Leaving the campaign moves the piles out before clearing them")
		return
	if not menu_board.book_transition or not menu_board.return_available or menu_board.return_anchor.global_position.is_equal_approx(return_anchor_position):
		fail("Return coin animates out before the start menu")
		return
	await wait_transition(menu_board)
	if not menu_board.start_menu or menu_board.book_transition or menu.state != null or not menu_board.book.menu_loadable or menu_board.return_available or not menu_board.book.menu_coins.visible:
		fail("Return through open notebook restores both start coins")
		return
	if not deck.cards.is_empty() or menu_board.book.reading_tabs.get_children() != bookmarks:
		fail("Returning to the main menu clears cards but keeps the original tabs")
		return
	menu_board.tap_cell(menu_board.project_menu("load"))
	await wait_transition(menu_board)
	if menu.state == null or deck.is_open() or deck.read_cards.size() != 2 or menu.state.training_read != ["area","budget"] or menu.state.snapshot() != expected or menu.state.deploymentCommittedIds != committed or not menu_board.return_available or menu_board.return_enabled():
		fail("Resume exact deployment after returning")
		return
	menu_board.toggle_book()
	await wait_transition(menu_board)
	if not menu_board.return_enabled() or not menu_board.return_anchor.global_position.is_equal_approx(return_anchor_position):
		fail("Return coin remains stationary in perspective reading view")
		return
	menu_board.tap_cell(menu_board.project_return_coin())
	await wait_transition(menu_board)
	if not menu_board.start_menu or menu_board.book_transition or menu_board.book_focused or menu_board.book.opened or menu.state != null:
		fail("Return coin on open notebook")
		return
	menu.queue_free()
	await process_frame
	var resumed = Lab.instantiate()
	resumed.manual_opponent = true
	resumed.save_path = path
	root.add_child(resumed)
	await process_frame
	await process_frame
	if not resumed.board_3d.book.menu_loadable:
		fail("Saved game available")
		return
	await create_timer(2.5).timeout
	resumed.board_3d.tap_cell(resumed.board_3d.project_menu("load"))
	await wait_transition(resumed.board_3d)
	if resumed.state == null or resumed.state.snapshot() != expected or resumed.board_3d.start_menu or resumed.board_3d.book_transition:
		fail("Load restores campaign and transitions")
		return
	resumed.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	var lab = Lab.instantiate()
	lab.skip_start_menu = true
	root.add_child(lab)
	lab.reset_synthetic()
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
	var coin = board.turn_coin
	if coin == null or not coin.visible or coin.team != "player" or coin.motion != "rest":
		fail("Initial turn coin")
		return
	lab.state.level["teams"] = {"player":"yellow","enemy":"green"}
	lab.refresh()
	if not coin.player_face.material_override.albedo_color.is_equal_approx(board.FACTION["yellow"]) or not coin.enemy_face.material_override.albedo_color.is_equal_approx(board.FACTION["green"]):
		fail("Dynamic faction coin colors")
		return
	lab.state.level.erase("teams")
	lab.refresh()
	board.set_ai_thinking(true)
	if coin.thinking:
		fail("AI spin incorrectly allowed on player turn")
		return
	var normal_size: float = board.camera.size
	board.set_zoom_factor(0.7)
	if not is_equal_approx(board.camera.size,normal_size/0.7) or board.pick(board.project_cell(54,0.40)) != 54:
		fail("Zoom projection and picking")
		return
	board.set_zoom_factor(0.01)
	if not is_equal_approx(board.zoom_factor,0.3):
		fail("Minimum zoom clamp")
		return
	board.set_zoom_factor(10.0)
	if not is_equal_approx(board.zoom_factor,1.25):
		fail("Maximum zoom clamp")
		return
	board.reset_view(1.0)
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
	board.reset_view(1.0)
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
	board.reset_view(1.0)
	# Exercise the physical book through projected page coordinates, not game actions.
	var book = board.book
	if book == null or book.scene_file_path != "res://render/table_book.tscn" or book.tr_book("book.tab.rules") != "REGLAS BÁSICAS":
		fail("Authored notebook and staged locale")
		return
	board.set_pan_offset(Vector2(-1,1))
	board.set_zoom_factor(0.8)
	var before_book_position: Vector3 = board.camera.position
	var before_book_size: float = board.camera.size
	board.toggle_book()
	await create_timer(0.65).timeout
	if not board.book_focused or not book.opened or book.busy or book.page_count() < 2 or board.camera.projection != Camera3D.PROJECTION_PERSPECTIVE or book.reading_tabs.get_child_count() != 6:
		fail("Notebook opens and focuses")
		return
	# Raw multi-touch in a campaign magnifies the book, never the board.
	var page_center: Vector2 = book_point(board,Vector2(640,420))
	first.pressed = true
	second.pressed = true
	board.handle_touch(first,page_center-Vector2(40,0))
	board.handle_touch(second,page_center+Vector2(40,0))
	board.handle_touch(drag,page_center+Vector2(65,0))
	second.pressed = false
	first.pressed = false
	board.handle_touch(second,page_center+Vector2(65,0))
	board.handle_touch(first,page_center-Vector2(40,0))
	if board.book_zoom_factor <= 1.0 or not board.book_focused or book.page != 0 or lab.selected != null or not board.touches.is_empty() or not is_equal_approx(board.zoom_factor,0.8) or not board.pan_offset.is_equal_approx(Vector2(-1,1)):
		fail("Book pinch is isolated from gameplay, page selection and board zoom")
		return
	board.update_book_view(1.3,page_center,page_center)
	board.tap_cell(book_point(board,Vector2(850,600)))
	await create_timer(0.85).timeout
	if book.page != 1 or not is_equal_approx(board.book_zoom_factor,1.3):
		fail("Notebook page navigation preserves reading zoom")
		return
	board.update_book_view(1.0,page_center,page_center)
	board.tap_cell(book_point(board,Vector2(250,600)))
	await create_timer(0.85).timeout
	if book.page != 0:
		fail("Notebook previous page")
		return
	board.tap_cell(book_point(board,Vector2(1159,421)))
	if book.section != "mission" or book.page != 0:
		fail("Notebook mission bookmark")
		return
	board.tap_cell(book_point(board,Vector2(1159,276)))
	if book.section != "options":
		fail("Notebook options bookmark")
		return
	board.tap_cell(book_point(board,Vector2(780,203)))
	if book.language != "en" or book.tr_book("book.tab.rules") != "BASIC RULES":
		fail("Notebook language control")
		return
	book.select_section("rules")
	if not manual_fits(book,0):
		fail("English cover after language change")
		return
	book.change_page(1)
	await create_timer(0.85).timeout
	if not manual_fits(book,1):
		fail("English notes and example cards after language change")
		return
	book.change_page(1)
	await create_timer(0.85).timeout
	if book.page != 2 or not book.canvas.find_children("*","TextureRect",false,false).is_empty():
		fail("Original rule reference follows illustrated pages")
		return
	board.update_book_view(1.15,page_center,page_center)
	board.tap_cell(book_point(board,Vector2(640,-65)))
	await create_timer(0.65).timeout
	if not is_equal_approx(board.book_zoom_factor,1.0) or not board.book_pan_offset.is_zero_approx():
		fail("Closing the book resets its magnification")
		return
	if board.book_focused or book.opened or board.camera.projection != Camera3D.PROJECTION_ORTHOGONAL or not board.camera.position.is_equal_approx(before_book_position) or not is_equal_approx(board.camera.size,before_book_size) or lab.state.combatActionsCompleted != 0 or lab.selected != null:
		fail("Notebook close restores camera without game action")
		return
	board.reset_view(1.0)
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
	if coin.team != "enemy" or coin.motion != "flip":
		fail("Animated turn change")
		return
	await create_timer(0.62).timeout
	if coin.motion != "rest" or not is_equal_approx(coin.flip_angle,PI) or coin.thinking:
		fail("Manual rival turn settles without spinning")
		return
	board.set_ai_thinking(true)
	await create_timer(0.10).timeout
	if not coin.thinking or coin.motion != "spin":
		fail("AI thinking animation")
		return
	board.set_ai_thinking(false)
	await create_timer(0.48).timeout
	if coin.thinking or coin.motion != "rest" or not is_equal_approx(coin.flip_angle,PI):
		fail("AI cancellation settles to authoritative face")
		return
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
	board.reset_view(1.0)
	board.cell_pressed.emit(17)
	if lab.attack_menu.visible or not lab.pending.is_empty() or lab.selected!="e-rook" or lab.state.combatActionsCompleted!=1:
		fail("Cancel attack without consuming turn")
		return
	board.cell_pressed.emit(41)
	lab.capture_button.pressed.emit()
	if lab.attack_menu.visible or not lab.pending.is_empty() or not lab.state.unit_by_id("p-rook").captured or lab.state.combatActionsCompleted!=2:
		fail("Contextual capture")
		return
	if board.tokens.get_child_count()!=1:
		fail("Captured piece has one physical miniature")
		return
	var prisoner: Node3D = board.tokens.get_child(0)
	if prisoner.scene_file_path != "res://render/pieces/rook.tscn" or prisoner.get_meta("prisoner_id") != "p-rook" or not prisoner.scale.is_equal_approx(Vector3.ONE*0.30) or board.piece_nodes.has("p-rook"):
		fail("Capture preserves the original piece model at miniature scale")
		return
	var captured_cell: Vector2i = prisoner.get_meta("prisoner_cell")
	var cell_center: Vector3 = board.cell_position(captured_cell.x,captured_cell.y)
	# Exercise multiple prisoners on the same square without changing the engine.
	var captured_state = lab.state.fork()
	for id in ["p-bishop","p-pawn","e-knight","e-queen"]:
		var unit = captured_state.unit_by_id(id)
		unit.captured = true
		unit.x = captured_cell.x
		unit.y = captured_cell.y
	board.sync(captured_state,null,{})
	if board.tokens.get_child_count()!=5:
		fail("Multiple prisoners are displayed individually")
		return
	var positions: Array[Vector3] = []
	for child in board.tokens.get_children():
		var marker: Node3D = child
		var offset := marker.position-cell_center
		if absf(offset.x)>0.44 or absf(offset.z)>0.44 or maxf(absf(offset.x),absf(offset.z))<0.37 or not is_zero_approx(offset.y):
			fail("Prisoner miniatures must stay around the square perimeter")
			return
		for other in positions:
			if marker.position.distance_to(other)<0.13:
				fail("Prisoner miniatures overlap")
				return
		positions.append(marker.position)
	var released = captured_state.unit_by_id("p-bishop")
	released.captured = false
	released.x = 0
	released.y = 7
	captured_state.unit_by_id("p-pawn").destroyed = true
	board.sync(captured_state,null,{})
	if board.tokens.get_child_count()!=3 or not board.piece_nodes.has("p-bishop"):
		fail("Released or destroyed prisoners no longer display miniatures")
		return
	lab.reset_synthetic()
	if board.tokens.get_child_count()!=0:
		fail("Reset clears prisoner miniatures")
		return
	if coin.team != "player" or coin.motion != "rest" or coin.thinking:
		fail("Coin resets with encounter")
		return
	board.cell_pressed.emit(54)
	board.cell_pressed.emit(39)
	board.cell_pressed.emit(17)
	board.cell_pressed.emit(41)
	lab.destroy_button.pressed.emit()
	if lab.attack_menu.visible or not lab.state.unit_by_id("p-rook").destroyed or lab.state.combatActionsCompleted!=2:
		fail("Contextual destroy")
		return
	if board.tokens.get_child_count()!=0:
		fail("Destroyed pieces do not leave prisoner miniatures")
		return
	await create_timer(0.30).timeout
	if not lab.content_ok:
		fail("CSV content for physical deployment")
		return
	lab.mission.select(lab.content.campaign_ids.find("tutorial-01"))
	lab.start_new()
	while lab.phase_notice.visible:
		await process_frame
	if lab.state.phase != "deployment" or board.reserve_positions.is_empty() or board.zoom_factor != 0.70:
		fail("Physical reserves and initial deployment framing")
		return
	var coin_point: Vector2 = board.project_coin()
	if not Rect2(Vector2.ZERO,board.size).has_point(coin_point) or not board.coin_at(coin_point):
		fail("Turn coin is visible and pickable during deployment")
		return
	if not coin.confirmable or lab.state.deploymentTurn != "player" or lab.state.deploymentRound != 1:
		fail("Player opens deployment")
		return
	board.tap_cell(coin_point)
	await create_timer(0.62).timeout
	if coin.confirmable or lab.state.deploymentTurn != "enemy" or lab.state.deploymentRound != 1:
		fail("Player confirms before enemy deployment in the same round")
		return
	board.tap_cell(board.project_coin())
	if lab.state.deploymentTurn != "enemy":
		fail("Premature coin tap bypassed deployment rules")
		return
	var available_id := ""
	for id in board.reserve_positions:
		if board.deployment_info[id].editable:
			available_id = str(id)
			break
	if available_id.is_empty():
		fail("Editable enemy wave reserve")
		return
	var u = lab.state.unit_by_id(available_id)
	var origin: Vector3 = board.reserve_positions[available_id]
	var point: Vector2 = board.project_reserve(available_id)
	if board.deployment_piece_at(point) != available_id or not Rect2(Vector2.ZERO,board.size).has_point(point):
		fail("Reserve is visible and pickable")
		return
	board.tap_cell(point)
	if lab.selected != available_id or lab.state.selectedId != available_id or not u.inReserve:
		fail("Reserve tap selects without spending")
		return
	var cell := -1
	for y in 8:
		for x in 8:
			if Deploy.can_place(lab.state,u,x,y):
				cell = y*8+x
				break
		if cell >= 0:
			break
	if cell < 0:
		fail("Legal reserve placement")
		return
	board.cell_pressed.emit(cell)
	if u.inReserve or board.reserve_positions.has(available_id) or lab.selected != null:
		fail("Tap deployment uses authoritative state")
		return
	await create_timer(0.50).timeout
	if board.piece_nodes[available_id].position.distance_to(board.cell_position(u.x,u.y))>0.01:
		fail("Reserve to board animation settles")
		return
	# Return with a real touch drag, then deploy again through the same gesture path.
	var from: Vector2 = board.project_cell(cell,0.40)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	board.handle_touch(touch,from)
	var motion := InputEventScreenDrag.new()
	motion.index = 0
	var return_point: Vector2 = board.camera.unproject_position(origin)/Vector2(board.view.size)*board.size
	board.handle_touch(motion,return_point)
	touch.pressed = false
	board.handle_touch(touch,return_point)
	if not u.inReserve or not board.reserve_positions.has(available_id):
		fail("Drag back to reserve restores state")
		return
	await create_timer(0.50).timeout
	if board.piece_nodes[available_id].position.distance_to(origin)>0.01:
		fail("Stable reserve slot after withdrawal")
		return
	var dest: Vector2 = board.project_cell(cell)
	touch.pressed = true
	board.handle_touch(touch,point)
	board.handle_touch(motion,dest)
	touch.pressed = false
	board.handle_touch(touch,dest)
	if u.inReserve or board.reserve_positions.has(available_id):
		fail("Touch drag from reserve to board")
		return
	await create_timer(0.50).timeout
	# Other team's reserve cannot be selected or placed in this wave.
	for id in board.reserve_positions:
		if lab.state.unit_by_id(id).team != lab.state.deploymentTurn:
			board.reserve_pressed.emit(id)
			if lab.selected == id:
				fail("Wrong team reserve selected")
				return
			break
	# Finish all required pieces in the current enemy wave, then confirm by touch.
	for id in lab.enemy_wave_ids():
		var remaining = lab.state.unit_by_id(id)
		if not remaining.inReserve:
			continue
		var placed := false
		for y in 8:
			for x in 8:
				if Deploy.place(lab.state,remaining,x,y):
					placed = true
					break
			if placed:
				break
		if not placed:
			fail("Cannot complete opening enemy wave fixture")
			return
	lab.refresh()
	await create_timer(0.50).timeout
	if not coin.confirmable:
		fail("Complete enemy wave does not enable coin")
		return
	coin_point = board.project_coin()
	touch.pressed = true
	board.handle_touch(touch,coin_point)
	touch.pressed = false
	board.handle_touch(touch,coin_point)
	if lab.state.deploymentTurn != "player" or lab.state.deploymentRound != 2 or coin.team != "player" or coin.motion != "flip":
		fail("Coin touch confirms enemy wave and flips")
		return
	# A second tap during the flip cannot immediately skip the next wave.
	board.tap_cell(board.project_coin())
	if lab.state.deploymentTurn != "player" or lab.state.deploymentRound != 2:
		fail("Coin accepted second confirmation during flip")
		return
	await create_timer(0.62).timeout
	board.tap_cell(board.project_coin())
	if lab.state.deploymentTurn != "enemy" or lab.state.deploymentRound != 2 or coin.team != "enemy":
		fail("Coin tap confirms player wave")
		return
	lab.reset_synthetic()
	await process_frame
	var combat_turn: String = lab.state.currentTurn
	board.tap_cell(board.project_coin())
	if lab.state.currentTurn != combat_turn or lab.state.combatActionsCompleted != 0 or coin.confirmable:
		fail("Coin must not skip combat turn")
		return
	print("PASS: 3D navigation, physical deployment, coin confirmation, touch and combat isolation")
	quit(0)

# Simulate bounded, repeatable drags to visit the four corners of the spread.
# This checks the actual perspective projection at maximum zoom, not just its limits.
func all_book_corners_reachable(board) -> bool:
	var canvas_size: Vector2 = board.size
	var center := canvas_size*0.5
	var bounds := Rect2(Vector2.ZERO,canvas_size)
	for pixel in [Vector2(0,0),Vector2(1040,0),Vector2(1040,840),Vector2(0,840)]:
		for step in 16:
			var point := book_point(board,pixel)
			if point.distance_to(center) < minf(canvas_size.x,canvas_size.y)*0.20:
				break
			board.pan_between(center,center+(center-point).limit_length(minf(canvas_size.x,canvas_size.y)*0.32))
		if not bounds.has_point(book_point(board,pixel)):
			return false
	return board.book.page == 0 and is_equal_approx(board.book_zoom_factor,4.0)

func manual_fits(book, spread: int) -> bool:
	var pages := ["Blank","Contents"] if spread == 0 else ["Missions","Deployment"]
	for side in 2:
		var leaf: TextureRect = book.canvas.get_node_or_null(pages[side])
		if leaf == null or leaf.texture == null or leaf.position.x != 520*side:
			return false
		if (leaf.get_child_count() == 0) != (leaf.name == "Blank"):
			return false
		for block in leaf.get_children():
			if block is RichTextLabel:
				var key := "manual."+str(block.name)
				if block.text == key or block.text != book.tr_book(key):
					return false
				if block.get_content_width() > block.size.x or block.get_content_height() > block.size.y:
					return false
	if spread == 1:
		for team in ["player","enemy"]:
			var example = book.canvas.get_node("Deployment/"+team)
			var title: String = book.tr_book("budget.mission").replace("{n}","1")
			if not example.get_children().any(func(node): return node is Label and node.text == title):
				return false
	return true

func speaker_framed(board) -> bool:
	for x in [-board.speaker.HALF_WIDTH,board.speaker.HALF_WIDTH]:
		for z in [-board.speaker.HALF_DEPTH,board.speaker.HALF_DEPTH]:
			var point: Vector3 = board.speaker.to_global(Vector3(x,board.speaker.FACE_Y,z))
			if not Rect2(Vector2.ZERO,Vector2(board.view.size)).has_point(board.camera.unproject_position(point)):
				return false
	return true

func bands_above_view(board, picker) -> bool:
	for item in picker.groups+[picker.back,picker.confirm]:
		var radius := 1.8 if item in picker.groups else 0.53
		# The front corners at table height bound all raised models above.
		for x in [-radius,radius]:
			var corner: Vector3 = item.to_global(Vector3(x,0,radius))
			if board.camera.unproject_position(corner).y >= 0:
				return false
	return true

func wait_transition(board) -> void:
	while board.book_transition:
		await process_frame

func book_point(board, pixel: Vector2) -> Vector2:
	var point: Vector3 = board.book.to_global(Vector3(pixel.x/1280.0*6.4-2.6,0.245,pixel.y/840.0*4.2-2.1))
	return board.camera.unproject_position(point)/Vector2(board.view.size)*board.size

func fail(message: String) -> void:
	push_error(message)
	quit(1)
