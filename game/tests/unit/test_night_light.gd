extends GutTest

## 灯火圆盘契约：光源贴边时渐变纹理不得被地图边界裁剪、拉伸或漂移。
## 立即模式没有可查询的绘制结果，因此同时校验纯几何函数、纹理像素与源码约定。

const RENDERER_SOURCE := "res://scripts/actors/map_renderer.gd"


func test_glow_rect_keeps_player_as_center_at_every_map_edge() -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(2048.0, 1536.0))
	var positions := [
		bounds.size * 0.5,
		Vector2.ZERO,
		Vector2(bounds.size.x, 0.0),
		Vector2(0.0, bounds.size.y),
		bounds.size,
		Vector2(-180.0, -120.0),
		Vector2(bounds.size.x + 180.0, bounds.size.y + 120.0),
	]
	var radius := 232.0
	var reference := MapRenderer.NightLayer.glow_rect(positions[0], radius)
	for center in positions:
		var glow := MapRenderer.NightLayer.glow_rect(center, radius)
		assert_almost_eq(glow.get_center().x, center.x, 0.001, "glow x must stay centered on the player")
		assert_almost_eq(glow.get_center().y, center.y, 0.001, "glow y must stay centered on the player")
		assert_eq(glow.size, reference.size, "glow size must never change with map bounds")
		assert_almost_eq(glow.size.x / radius, MapRenderer.NightLayer.GLOW_TEXTURE_SCALE * 2.0, 0.001)


func test_dark_fill_rects_cover_the_map_without_covering_the_glow_center() -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(2048.0, 1536.0))
	for center in [bounds.size * 0.5, Vector2.ZERO, bounds.size, Vector2(-100.0, 700.0)]:
		var glow := MapRenderer.NightLayer.glow_rect(center, 232.0)
		var fills := MapRenderer.NightLayer.dark_fill_rects(bounds, glow)
		assert_gte(fills.size(), 2, "edge cases still need dark fill around the disc")
		for rect in fills:
			assert_gt(rect.size.x, 0.0)
			assert_gt(rect.size.y, 0.0)
			assert_false(rect.has_point(center), "dark fill must not darken the disc center")
			# 补块与光盘内部不相交：补块四角至少有一条边在光盘外。
			assert_true(
				rect.position.x <= glow.position.x or rect.end.x >= glow.end.x
				or rect.position.y <= glow.position.y or rect.end.y >= glow.end.y,
				"dark rect must stay outside the gradient disc"
			)


func test_gradient_is_a_radial_disc_with_transparent_center_and_opaque_edge() -> void:
	var layer := MapRenderer.NightLayer.new()
	add_child_autofree(layer)
	layer.configure(Rect2(Vector2.ZERO, Vector2(1024.0, 768.0)), Color("#0a1526"), 0.74)
	var texture := layer.get("_gradient") as ImageTexture
	assert_not_null(texture, "night layer must build a procedural gradient")
	if texture == null:
		return
	var image := texture.get_image()
	var size := image.get_size()
	assert_eq(size.x, size.y)
	var center_alpha := image.get_pixel(int(size.x * 0.5), int(size.y * 0.5)).a
	var edge_alpha := image.get_pixel(1, 1).a
	assert_almost_eq(center_alpha, 0.0, 0.02, "disc center must be fully lit")
	assert_almost_eq(edge_alpha, 1.0, 0.02, "disc corner must be fully dark to avoid a square seam")


func test_night_draw_never_intersects_the_glow_with_map_bounds() -> void:
	var file := FileAccess.open(RENDERER_SOURCE, FileAccess.READ)
	if file == null:
		fail_test("map_renderer.gd must be readable")
		return
	var text := file.get_as_text()
	file.close()
	var start := text.find("func _draw() -> void:", text.find("class NightLayer"))
	assert_gt(start, 0)
	if start < 0:
		return
	var end := text.find("\n\nvar layout:", start)
	if end < 0:
		end = text.length()
	var body := text.substr(start, end - start)
	assert_false(body.contains("intersection("), "clipping the glow rect shifts its center at map edges")
	assert_true(body.contains("glow_rect("), "night draw must use the unclipped radial disc")
	assert_true(body.contains("dark_fill_rects("), "only dark fill may be clipped to map bounds")
