extends Control

signal card_built(card: Control)

const PLACEHOLDER_COLOR := Color(0.036, 0.048, 0.048, 0.42)

var columns: int = 3
var h_separation: float = 14.0
var v_separation: float = 14.0
var height_scale: float = 1.0

var _records: Array[Dictionary] = []
var _row_bottoms := PackedFloat64Array()
var _pending_count := 0


func configure(column_count: int, horizontal_gap: float, vertical_gap: float = 14.0) -> void:
	columns = maxi(1, column_count)
	h_separation = horizontal_gap
	v_separation = vertical_gap
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta("desktop_columns", columns)
	resized.connect(_on_resized)


func add_entry(node_name: String, builder: Callable, card_height: float) -> void:
	var base_height := maxf(card_height, 1.0)
	_records.append({
		"name": node_name,
		"builder": builder,
		"base_height": base_height,
		"card": null,
	})
	_pending_count += 1
	var index := _records.size() - 1
	@warning_ignore("integer_division")
	var row := index / columns
	var bottom := _row_top(row) + base_height * height_scale
	if index % columns == 0:
		_row_bottoms.append(bottom)
	else:
		_row_bottoms[row] = maxf(_row_bottoms[row], bottom)
	custom_minimum_size.y = _row_bottoms[row]
	queue_redraw()


func pending_count() -> int:
	return _pending_count


func materialize_visible(viewport: Rect2, lookahead: float, limit: int) -> int:
	if size.x < 2.0 or _pending_count == 0 or limit <= 0:
		return 0
	var top := viewport.position.y - lookahead - global_position.y
	var bottom := viewport.end.y + lookahead - global_position.y
	var first_row := _row_bottoms.bsearch(top)
	var built := 0
	for row in range(first_row, _row_bottoms.size()):
		if _row_top(row) > bottom:
			break
		var first := row * columns
		for index in range(first, mini(first + columns, _records.size())):
			if _materialize_card(index):
				built += 1
			if built >= limit:
				queue_redraw()
				return built
	if built > 0:
		queue_redraw()
	return built


func materialize_all() -> void:
	if size.x < 2.0:
		return
	for index in _records.size():
		_materialize_card(index)
	queue_redraw()


func _materialize_card(index: int) -> bool:
	var record := _records[index]
	if is_instance_valid(record["card"] as Control):
		return false
	var builder: Callable = record["builder"]
	if not builder.is_valid():
		return false
	var card := builder.call() as Control
	if card == null:
		return false
	var rect := _cell_rect(index)
	card.position = rect.position
	card.size = rect.size
	card.custom_minimum_size = Vector2(0.0, rect.size.y)
	add_child(card)
	record["card"] = card
	_pending_count -= 1
	card_built.emit(card)
	return true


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
	_recalculate_rows()
	_layout_cards()
	queue_redraw()


func _recalculate_rows() -> void:
	_row_bottoms.clear()
	for first in range(0, _records.size(), columns):
		var height := 0.0
		for index in range(first, mini(first + columns, _records.size())):
			height = maxf(height, float(_records[index]["base_height"]))
		_row_bottoms.append(_row_top(_row_bottoms.size()) + height * height_scale)
	custom_minimum_size.y = _row_bottoms[-1] if not _row_bottoms.is_empty() else 0.0


func _row_top(row_index: int) -> float:
	return _row_bottoms[row_index - 1] + v_separation if row_index > 0 else 0.0


func _cell_rect(index: int) -> Rect2:
	@warning_ignore("integer_division")
	var row_index := index / columns
	var column_index := index % columns
	var width := maxf(1.0, (size.x - h_separation * float(columns - 1)) / float(columns))
	var top := _row_top(row_index)
	return Rect2(
		float(column_index) * (width + h_separation),
		top,
		width,
		_row_bottoms[row_index] - top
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
