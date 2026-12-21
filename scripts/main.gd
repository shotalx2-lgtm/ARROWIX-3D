extends Node3D

const SAVE_PATH := "user://arrowix_save.cfg"
const CELL := 1.18
const MAX_LEVEL := 1000
const REWARD_AMOUNT := 50
const REWARDED_TEST_ID := "ca-app-pub-3940256099942544/5224354917"

var level: int = 1
var coins: int = 100
var language: String = "ar"
var arrows: Array[Dictionary] = []
var restored_arrows: Array[Dictionary] = []
var history: Array = []
var grid_size: int = 4
var rng := RandomNumberGenerator.new()
var board_root: Node3D
var camera: Camera3D
var ui_layer: CanvasLayer
var level_label: Label
var coin_label: Label
var status_label: Label
var hint_button: Button
var undo_button: Button
var next_button: Button
var reward_button: Button
var rewarded_ad: RewardedAd
var reward_load_callback := RewardedAdLoadCallback.new()
var reward_listener := OnUserEarnedRewardListener.new()
var reward_content_callback := FullScreenContentCallback.new()
var ad_ready := false
var game_completed := false
var last_daily_day := -1


func _ready() -> void:
	_load_game()
	_setup_world()
	_build_ui()
	_load_level()
	_setup_ads()
	_update_ui()


func _setup_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("07101f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7893b5")
	env.ambient_light_energy = 0.45
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -24, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.position = Vector3(0, 10, 8)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true
	add_child(camera)

	board_root = Node3D.new()
	board_root.name = "Board"
	add_child(board_root)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	ui_layer.add_child(root)

	var background := ColorRect.new()
	background.color = Color(0.025, 0.04, 0.075, 0.38)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)

	var main := VBoxContainer.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.offset_left = 22
	main.offset_right = -22
	main.offset_top = 26
	main.offset_bottom = -24
	main.add_theme_constant_override("separation", 16)
	root.add_child(main)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main.add_child(header)
	var title := Label.new()
	title.text = "ARROWIX 3D"
	title.add_theme_font_size_override("font_size", 29)
	title.add_theme_color_override("font_color", Color("d9f4ff"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var language_button := Button.new()
	language_button.text = "EN / ع"
	language_button.custom_minimum_size = Vector2(94, 48)
	language_button.pressed.connect(_toggle_language)
	header.add_child(language_button)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	main.add_child(stats)
	level_label = _make_pill("LEVEL 1", Color("153b57"))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(level_label)
	coin_label = _make_pill("◆ 100", Color("51411b"))
	coin_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(coin_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(spacer)

	status_label = Label.new()
	status_label.text = _tr("اضغط على السهم إذا كان طريقه خاليًا", "Tap an arrow when its path is clear")
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color("c8e7f5"))
	main.add_child(status_label)

	var tools := GridContainer.new()
	tools.columns = 2
	tools.add_theme_constant_override("h_separation", 10)
	tools.add_theme_constant_override("v_separation", 10)
	main.add_child(tools)

	hint_button = _make_button("تلميح · 15 ◆", Color("126a70"))
	hint_button.pressed.connect(_use_hint)
	tools.add_child(hint_button)
	undo_button = _make_button("تراجع", Color("28425d"))
	undo_button.pressed.connect(_undo)
	tools.add_child(undo_button)
	var restart_button := _make_button("إعادة المرحلة", Color("3b3e58"))
	restart_button.pressed.connect(_restart_level)
	tools.add_child(restart_button)
	reward_button = _make_button("شاهد إعلانًا +50 ◆", Color("76551c"))
	reward_button.pressed.connect(_show_rewarded_ad)
	tools.add_child(reward_button)

	next_button = _make_button("المرحلة التالية  →", Color("16875e"))
	next_button.pressed.connect(_next_level)
	next_button.visible = false
	main.add_child(next_button)

	var daily := _make_button("المكافأة اليومية", Color("29354e"))
	daily.pressed.connect(_claim_daily_reward)
	main.add_child(daily)


func _make_pill(label_text: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(0, 48)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("f2fbff"))
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_left = 14
	style.corner_radius_bottom_right = 14
	style.content_margin_left = 12
	style.content_margin_right = 12
	label.add_theme_stylebox_override("normal", style)
	return label


func _make_button(label_text: String, tint: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(0, 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("f6fcff"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = tint
	normal.corner_radius_top_left = 13
	normal.corner_radius_top_right = 13
	normal.corner_radius_bottom_left = 13
	normal.corner_radius_bottom_right = 13
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = tint.lightened(0.14)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = tint.darkened(0.16)
	button.add_theme_stylebox_override("pressed", pressed)
	return button


func _tr(arabic: String, english: String) -> String:
	return arabic if language == "ar" else english


func _toggle_language() -> void:
	language = "en" if language == "ar" else "ar"
	_save_game()
	get_tree().reload_current_scene()


func _grid_size_for_level(value: int) -> int:
	if value <= 5:
		return 4
	if value <= 15:
		return 5
	if value <= 35:
		return 6
	if value <= 75:
		return 7
	return 8


func _load_level() -> void:
	game_completed = false
	next_button.visible = false
	grid_size = _grid_size_for_level(level)
	rng.seed = int(level) * 7919 + 202601
	if not restored_arrows.is_empty():
		arrows = restored_arrows.duplicate(true)
		restored_arrows.clear()
	else:
		arrows = _generate_solvable_level(level)
	history.clear()
	_build_board()
	_update_camera()
	_update_ui()
	status_label.text = _tr("أخرج كل الأسهم من اللوحة!", "Clear every arrow from the board!")


func _generate_solvable_level(stage: int) -> Array[Dictionary]:
	var count := min(int(grid_size * grid_size * 0.58), 6 + int(stage * 0.42))
	for attempt in range(240):
		var candidate: Array[Dictionary] = []
		var used: Dictionary = {}
		while candidate.size() < count:
			var cell := Vector2i(rng.randi_range(0, grid_size - 1), rng.randi_range(0, grid_size - 1))
			if used.has(cell):
				continue
			used[cell] = true
			candidate.append({"cell": cell, "dir": rng.randi_range(0, 3)})
		if _is_solvable(candidate):
			return candidate

	# Safe fallback: upward-facing arrows clear one column at a time.
	var fallback: Array[Dictionary] = []
	var cells: Array[Vector2i] = []
	for row in range(grid_size):
		for col in range(grid_size):
			cells.append(Vector2i(col, row))
	cells.shuffle()
	for i in range(min(count, cells.size())):
		fallback.append({"cell": cells[i], "dir": 0})
	return fallback


func _is_solvable(source: Array[Dictionary]) -> bool:
	var remaining: Dictionary = {}
	for item in source:
		remaining[item.cell] = item.dir
	var limit := remaining.size() + 1
	while not remaining.is_empty() and limit > 0:
		limit -= 1
		var removed := false
		for cell in remaining.keys():
			var direction: Vector2i = _direction(int(remaining[cell]))
			var cursor: Vector2i = cell + direction
			var blocked := false
			while _inside(cursor):
				if remaining.has(cursor):
					blocked = true
					break
				cursor += direction
			if not blocked:
				remaining.erase(cell)
				removed = true
				break
		if not removed:
			return false
	return remaining.is_empty()


func _direction(dir: int) -> Vector2i:
	match dir:
		0:
			return Vector2i(0, -1)
		1:
			return Vector2i(1, 0)
		2:
			return Vector2i(0, 1)
		_:
			return Vector2i(-1, 0)


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size and cell.y < grid_size


func _build_board() -> void:
	for child in board_root.get_children():
		child.queue_free()
	var width := grid_size * CELL
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(width + 0.42, 0.18, width + 0.42)
	base.mesh = base_mesh
	base.position.y = -0.15
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("101d32")
	base_mat.metallic = 0.35
	base_mat.roughness = 0.42
	base.material_override = base_mat
	board_root.add_child(base)

	for row in range(grid_size):
		for col in range(grid_size):
			var tile := MeshInstance3D.new()
			var tile_mesh := BoxMesh.new()
			tile_mesh.size = Vector3(CELL - 0.055, 0.10, CELL - 0.055)
			tile.mesh = tile_mesh
			tile.position = _cell_world(Vector2i(col, row))
			tile.position.y = -0.025
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("192b43") if (row + col) % 2 == 0 else Color("1d334e")
			material.roughness = 0.38
			tile.material_override = material
			board_root.add_child(tile)

	for item in arrows:
		var arrow := Label3D.new()
		arrow.text = ["↑", "→", "↓", "←"][int(item.dir)]
		arrow.font_size = 132
		arrow.pixel_size = 0.006
		arrow.outline_size = 0
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow.position = _cell_world(item.cell) + Vector3(0, 0.22, 0)
		arrow.rotation.x = -PI / 2.0
		arrow.rotation.y = [0.0, -PI / 2.0, PI, PI / 2.0][int(item.dir)]
		var color := _arrow_color(int(item.dir), int(item.cell.x + item.cell.y))
		arrow.modulate = color
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color * 0.26
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		arrow.material_override = mat
		board_root.add_child(arrow)
		item["node"] = arrow


func _arrow_color(dir: int, salt: int) -> Color:
	var palette := [
		Color("65e6f2"),
		Color("ffd166"),
		Color("8de6a3"),
		Color("ff8a80"),
		Color("b7a2ff")
	]
	return palette[(dir + salt) % palette.size()]


func _cell_world(cell: Vector2i) -> Vector3:
	return Vector3(
		(float(cell.x) - (grid_size - 1) / 2.0) * CELL,
		0,
		(float(cell.y) - (grid_size - 1) / 2.0) * CELL
	)


func _update_camera() -> void:
	var board_width := grid_size * CELL
	camera.size = max(6.9, board_width + 2.7)
	camera.position = Vector3(0, 10.0 + grid_size * 0.18, 7.7 + grid_size * 0.12)
	camera.look_at(Vector3.ZERO, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_try_tap(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_try_tap(event.position)


func _try_tap(screen_position: Vector2) -> void:
	if game_completed:
		return
	var ray_from := camera.project_ray_origin(screen_position)
	var ray_dir := camera.project_ray_normal(screen_position)
	if absf(ray_dir.y) < 0.0001:
		return
	var distance := -ray_from.y / ray_dir.y
	if distance < 0:
		return
	var point := ray_from + ray_dir * distance
	var col := int(round(point.x / CELL + (grid_size - 1) / 2.0))
	var row := int(round(point.z / CELL + (grid_size - 1) / 2.0))
	var cell := Vector2i(col, row)
	if not _inside(cell):
		return
	for index in range(arrows.size()):
		if arrows[index].cell == cell:
			_try_remove_arrow(index)
			return


func _path_is_clear(cell: Vector2i, dir: int) -> bool:
	var cursor := cell + _direction(dir)
	while _inside(cursor):
		for item in arrows:
			if item.cell == cursor:
				return false
		cursor += _direction(dir)
	return true


func _try_remove_arrow(index: int) -> void:
	var item := arrows[index]
	if not _path_is_clear(item.cell, int(item.dir)):
		status_label.text = _tr(
			"السهم محجوب! أخرج الأسهم التي تعترض طريقه أولًا.",
			"Blocked! Clear the arrows in its path first."
		)
		var node: Label3D = item.node
		var original := node.position
		var tween := create_tween()
		tween.tween_property(node, "position:x", original.x + 0.10, 0.06)
		tween.tween_property(node, "position:x", original.x - 0.10, 0.06)
		tween.tween_property(node, "position:x", original.x, 0.06)
		return

	history.append(_snapshot())
	var arrow_node: Label3D = item.node
	var travel := _direction(int(item.dir))
	var target := arrow_node.position + Vector3(travel.x, 0, travel.y) * (grid_size + 3) * CELL
	arrows.remove_at(index)
	_save_game()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(arrow_node, "position", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(arrow_node, "scale", Vector3.ZERO, 0.32)
	tween.chain().tween_callback(arrow_node.queue_free)
	status_label.text = _tr("ممتاز! طريق السهم كان مفتوحًا.", "Nice! That arrow had a clear path.")
	_update_ui()
	if arrows.is_empty():
		_complete_level()


func _snapshot() -> Array:
	var data: Array = []
	for item in arrows:
		data.append({"cell": item.cell, "dir": item.dir})
	return data


func _undo() -> void:
	if history.is_empty():
		status_label.text = _tr("لا توجد حركة للتراجع عنها.", "There is no move to undo.")
		return
	var previous: Array = history.pop_back()
	arrows.clear()
	for item in previous:
		arrows.append({"cell": item.cell, "dir": item.dir})
	_save_game()
	_build_board()
	_update_ui()
	status_label.text = _tr("تم التراجع عن آخر حركة.", "Last move undone.")


func _restart_level() -> void:
	_load_level()


func _use_hint() -> void:
	if coins < 15:
		status_label.text = _tr(
			"تحتاج 15 عملة للتلميح، أو شاهد إعلان المكافأة.",
			"You need 15 coins for a hint, or watch a rewarded ad."
		)
		return
	for i in range(arrows.size()):
		if _path_is_clear(arrows[i].cell, int(arrows[i].dir)):
			coins -= 15
			_save_game()
			var node: Label3D = arrows[i].node
			var old_scale := node.scale
			var tween := create_tween()
			tween.tween_property(node, "scale", old_scale * 1.32, 0.18)
			tween.tween_property(node, "scale", old_scale, 0.18)
			status_label.text = _tr(
				"التلميح: السهم المتوهج يمكن إخراجه الآن.",
				"Hint: the glowing arrow can exit now."
			)
			_update_ui()
			return


func _complete_level() -> void:
	game_completed = true
	coins += 25 + min(level, 25)
	if level < MAX_LEVEL:
		level += 1
	_save_game()
	_update_ui()
	status_label.text = _tr(
		"أحسنت! أكملت المرحلة وحصلت على مكافأتك.",
		"Great! Level cleared and reward collected."
	)
	next_button.text = _tr("المرحلة التالية  →", "Next Level  →")
	next_button.visible = true


func _next_level() -> void:
	if level > MAX_LEVEL:
		level = MAX_LEVEL
	_load_level()


func _update_ui() -> void:
	if not is_instance_valid(level_label):
		return
	level_label.text = _tr("المرحلة %d / 1000" % level, "LEVEL %d / 1000" % level)
	coin_label.text = "◆  %d" % coins
	hint_button.text = _tr("تلميح · 15 ◆", "Hint · 15 ◆")
	undo_button.text = _tr("تراجع", "Undo")
	reward_button.text = _tr("إعلان مكافأة +50 ◆", "Reward Ad +50 ◆")
	reward_button.disabled = not ad_ready


func _claim_daily_reward() -> void:
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	if day == last_daily_day:
		status_label.text = _tr(
			"حصلت على مكافأتك اليومية بالفعل.",
			"You already claimed today's reward."
		)
		return
	last_daily_day = day
	coins += 30
	_save_game()
	_update_ui()
	status_label.text = _tr("وصلتك 30 عملة كمكافأة يومية!", "You received 30 coins as a daily reward!")


func _setup_ads() -> void:
	if OS.get_name() != "Android":
		reward_button.disabled = true
		return

	# Google's official Android test rewarded unit ID.
	reward_load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		rewarded_ad = ad
		rewarded_ad.full_screen_content_callback = reward_content_callback
		ad_ready = true
		_update_ui()

	reward_load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		ad_ready = false
		print("Rewarded ad load failed: ", error.message)
		_update_ui()

	reward_listener.on_user_earned_reward = func(_reward: RewardedItem) -> void:
		coins += REWARD_AMOUNT
		_save_game()
		_update_ui()
		status_label.text = _tr(
			"تمت إضافة 50 عملة بعد مشاهدة الإعلان.",
			"50 coins added after watching the ad."
		)

	reward_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		if rewarded_ad != null:
			rewarded_ad.destroy()
		rewarded_ad = null
		ad_ready = false
		_update_ui()
		_load_rewarded_ad()

	reward_content_callback.on_ad_failed_to_show_full_screen_content = func(_error: AdError) -> void:
		if rewarded_ad != null:
			rewarded_ad.destroy()
		rewarded_ad = null
		ad_ready = false
		_update_ui()
		_load_rewarded_ad()

	MobileAds.initialize()
	_load_rewarded_ad()


func _load_rewarded_ad() -> void:
	RewardedAdLoader.new().load(REWARDED_TEST_ID, AdRequest.new(), reward_load_callback)


func _show_rewarded_ad() -> void:
	if rewarded_ad == null:
		status_label.text = _tr(
			"إعلان المكافأة غير متاح حاليًا. حاول لاحقًا.",
			"Rewarded ad is not available right now. Try again later."
		)
		return
	rewarded_ad.show(reward_listener)
	ad_ready = false
	_update_ui()


func _save_game() -> void:
	var config := ConfigFile.new()
	config.set_value("player", "level", level)
	config.set_value("player", "coins", coins)
	config.set_value("player", "language", language)
	config.set_value("player", "last_daily_day", last_daily_day)
	var stored_board: Array[Dictionary] = []
	for item in arrows:
		var cell: Vector2i = item.cell
		stored_board.append({"x": cell.x, "y": cell.y, "dir": int(item.dir)})
	config.set_value("player", "board", stored_board)
	config.save(SAVE_PATH)


func _load_game() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	level = clampi(int(config.get_value("player", "level", 1)), 1, MAX_LEVEL)
	coins = maxi(0, int(config.get_value("player", "coins", 100)))
	language = str(config.get_value("player", "language", "ar"))
	last_daily_day = int(config.get_value("player", "last_daily_day", -1))
	var stored_board: Array = config.get_value("player", "board", [])
	for item in stored_board:
		if item is Dictionary and item.has("x") and item.has("y") and item.has("dir"):
			var cell := Vector2i(int(item.x), int(item.y))
			if _inside_for_saved_level(cell, level):
				restored_arrows.append({"cell": cell, "dir": clampi(int(item.dir), 0, 3)})


func _inside_for_saved_level(cell: Vector2i, saved_level: int) -> bool:
	var size := _grid_size_for_level(saved_level)
	return cell.x >= 0 and cell.y >= 0 and cell.x < size and cell.y < size
