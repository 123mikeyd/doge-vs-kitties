extends SceneTree
func _initialize() -> void:
	if not ResourceLoader.exists("res://terrain.gd"):
		print("FAIL: destructible bitmap terrain missing")
		quit(1)
		return
	var t = load("res://terrain.gd").new()
	t.build()
	assert(t.solid(Vector2(640, 530)), "roof must be solid")
	assert(not t.solid(Vector2(640, 585)), "tunnel must be empty")
	assert(t.solid(Vector2(640, 640)), "tunnel floor must be solid")
	t.carve(Vector2(350, 560), 35)
	assert(not t.solid(Vector2(350, 560)), "blast opens a real hole")
	assert(t.solid(Vector2(350, 510)), "roof survives blast")
	assert(t.image.get_pixel(350, 560).a == 0, "render shares collision mask")
	print("PASS terrain: tunnel, overhang, circular destruction, shared image")
	quit(0)
