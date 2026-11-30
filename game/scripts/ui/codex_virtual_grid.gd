extends Control

signal card_built(card: Control)

const PLACEHOLDER_COLOR := Color(0.036, 0.048, 0.048, 0.42)

var columns: int = 3
var h_separation: float = 14.0
var v_separation: float = 14.0
var height_scale: float = 1.0

var _records: Array[Dictionary] = []
var _row_heights: Array[float] = []
var _total_height := 0.0


func configure(column_count: int, horizontal_gap: float, vertical_gap: float = 14.0) -> void:
	columns = maxi(1, column_count)
	h_separation = horizontal_gap
	v_separation = vertical_gap
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta("desktop_columns", columns)
	resized.connect(_on_resized)


func add_entry(node_name: String, builder: Callable, card_height: float) -> void:
	_records.append({
		"name": node_name,
		"builder": builder,
		"base_height": maxf(card_height, 1.0),
		"height": maxf(card_height, 1.0) * height_scale,
		"card": null,
	})
	_recalculate_rows()
	queue_redraw()


func pending_count() -> int:
	var count := 0
	for record in _records:
		if not is_instance_valid(record.get("card") as Control):
			count += 1
	return count


func materialize_visible(viewport: Rect2, lookahead: float, limit: int) -> int:
	if size.x < 2.0 or _records.is_empty() or limit <= 0:
		return 0
	var top := viewport.position.y - lookahead
	var bottom := viewport.end.y + lookahead
	var built := 0
	for index in _records.size():
		if built >= limit:
			break
		var record := _records[index]
		if is_instance_valid(record.get("card") as Control):
			continue
		var rect := _cell_rect(index)
		var global_top := global_position.y + rect.position.y
		if global_top + rect.size.y < top or global_top > bottom:
			continue
		var builder := record.get("builder") as Callable
		if not builder.is_valid():
			continue
		var card := builder.call() as Control
		if card == null:
			continue
		card.position = rect.position
		card.size = rect.size
		card.custom_minimum_size = Vector2(0.0, rect.size.y)
		add_child(card)
		record["card"] = card
		card_built.emit(card)
		built += 1
	if built > 0:
		queue_redraw()
	return built


func materialize_all() -> void:
	if size.x < 2.0:
		return
	for index in _records.size():
		var record := _records[index]
		if is_instance_valid(record.get("card") as Control):
			continue
		var builder := record.get("builder") as Callable
		if not builder.is_valid():
			continue
		var rect := _cell_rect(index)
		var card := builder.call() as Control
		if card == null:
			continue
		card.position = rect.position
		card.size = rect.size
		card.custom_minimum_size = Vector2(0.0, rect.size.y)
		add_child(card)
		record["card"] = card
		card_built.emit(card)
	queue_redraw()


func set_columns(value: int) -> void:
	var next_columns := maxi(1, value)
	if next_columns == columns:
		return
	columns = next_columns
	_recalculate_rows()
	_layout_cards()
	queue_redraw()


func set_height_scale(value: float) -> void:
	var next_scale := maxf(0.05, value)
	if is_equal_approx(next_scale, height_scale):
		return
	height_scale = next_scale
	for index in _records.size():
		var record := _records[index]
		record["height"] = float(record.get("base_height", 1.0)) * height_scale
		_records[index] = record
	_recalculate_rows()
	_layout_cards()
	queue_redraw()


func _recalculate_rows() -> void:
	_row_heights.clear()
	var row_count := ceili(float(_records.size()) / float(columns))
	for row_index in row_count:
		var height := 0.0
		for column_index in columns:
			var item_index := row_index * columns + column_index
			if item_index >= _records.size():
				break
			height = maxf(height, float(_records[item_index].get("height", 1.0)))
		_row_heights.append(height)
	_total_height = 0.0
	for height in _row_heights:
		_total_height += height
	if not _row_heights.is_empty():
		_total_height += v_separation * float(_row_heights.size() - 1)
	custom_minimum_size = Vector2(0.0, _total_height)


func _row_top(row_index: int) -> float:
	var top := 0.0
	for index in row_index:
		top += _row_heights[index] + v_separation
	return top


func _cell_rect(index: int) -> Rect2:
	var row_index := floori(float(index) / float(columns))
	var column_index := index % columns
	var width := maxf(1.0, (size.x - h_separation * float(columns - 1)) / float(columns))
	var height := _row_heights[row_index] if row_index < _row_heights.size() else 1.0
	return Rect2(
		float(column_index) * (width + h_separation),
		_row_top(row_index),
		width,
		height
	)


func _layout_cards() -> void:
	for index in _records.size():
		var card := _records[index].get("card") as Control
		if not is_instance_valid(card):
			continue
		var rect := _cell_rect(index)
		card.position = rect.position
		card.size = rect.size
		card.custom_minimum_size = Vector2(0.0, rect.size.y)


func _draw() -> void:
	if custom_minimum_size.y <= 0.0:
		return
	for index in _records.size():
		if is_instance_valid(_records[index].get("card") as Control):
			continue
		draw_rect(_cell_rect(index), PLACEHOLDER_COLOR)


func _on_resized() -> void:
	_layout_cards()
	queue_redraw()
