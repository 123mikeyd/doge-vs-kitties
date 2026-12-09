extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL "+label)
		failures += 1
func _initialize() -> void:
	var t = load("res://terrain.gd").new()
	if not t.has_method("material_at"):
		print("FAIL real material IDs missing")
		quit(1)
		return
	var colors: Dictionary = {}
	for b in range(4):
		t.build_seeded(42,b)
		colors[t.image.get_pixel(300,650)] = true
		check(t.material_at(Vector2(300,650)) == 2+b*2, "biome deep material ID")
		check(t.material_at(Vector2(210,t.surface(210))) == 1+b*2, "biome surface ID")
		var center := Vector2(300,650)
		t.carve(center,30)
		check(not t.solid(center), "all materials destructible")
		check(t.solid(center+Vector2(29,0)), "resistant edge survives")
		check(not t.solid(center+Vector2(23,0)), "modest resistance only")
		for x in range(0,1280,9):
			for y in range(0,800,9):
				check((t.material_at(Vector2(x,y))>0)==t.solid(Vector2(x,y)), "material and alpha consistency after blast")
	check(colors.size()==4, "distinct palettes")
	t.build()
	check(t.surface(300)==int(460+sin(300*0.009)*43+cos(300*0.021)*14), "authored resets surface cache")
	t.carve(Vector2(300,650),30)
	check(not t.solid(Vector2(329,650)), "authored original blast radius unchanged")
	print("Materials: 4 biomes; failures=",failures)
	quit(1 if failures else 0)
