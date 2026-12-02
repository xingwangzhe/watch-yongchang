extends Node

# Browser CI reads the active controls and still drives every transition through input.
var _remaining := 0.0


func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining > 0.0:
		return
	_remaining = 0.12
	var scene := get_tree().current_scene
	if scene == null:
		return
	var buttons: Array[Dictionary] = []
	for child in get_tree().root.find_children("*", "Button", true, false):
		var button := child as Button
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var rect := button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
		var center := rect.get_center()
		buttons.append({"id": str(button.name), "text": button.text, "x": center.x, "y": center.y})
	var size := get_viewport().get_visible_rect().size
	var state := {"scene": scene.scene_file_path.get_file(), "buttons": buttons, "size": [size.x, size.y]}
	if state["scene"] == "prologue.tscn":
		var pos: Vector2 = scene.get("_player_pos")
		state["position"] = [pos.x, pos.y]
		state["patrol"] = scene.get("_patrol_steps")
		state["done"] = scene.get("_done")
	elif state["scene"] == "run.tscn":
		var player: Dictionary = scene.get("player")
		var pos: Vector2 = player.get("pos", Vector2.ZERO)
		state["position"] = [pos.x, pos.y]
	JavaScriptBridge.eval("window.__watchFlow = %s;" % JSON.stringify(state), true)
