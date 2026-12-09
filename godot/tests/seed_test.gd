extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL " + label)
		failures += 1
func _initialize() -> void:
	var t = load("res://terrain.gd").new()
	if not t.has_method("build_seeded"):
		print("FAIL seeded terrain API missing")
		quit(1)
		return
	var hashes: Dictionary = {}
	for seed_value in [0, 1, 2, 7, 42, 99, 12345, 2147483647, -1, -9876]:
		t.build_seeded(seed_value, 0)
		var bytes: PackedByteArray = t.image.get_data()
		var signature: int = hash(bytes)
		hashes[signature] = true
		t.carve(Vector2(640,640), 50)
		t.build_seeded(seed_value, 0)
		check(bytes == t.image.get_data(), "same seed restores identical terrain")
		for x in [210,360,505,1060,915,770]:
			var top: int = t.surface(x)
			check(top < 650, "water clearance")
			for dx in range(-20,21):
				check(t.solid(Vector2(x+dx,top+3)), "supported pad")
				check(not t.solid(Vector2(x+dx,top-28)), "headroom")
		var roof_air_floor: bool = false
		for y in range(500,690):
			if t.solid(Vector2(900,y-30)) and not t.solid(Vector2(900,y)) and t.solid(Vector2(900,y+60)):
				roof_air_floor = true
		check(roof_air_floor, "true tunnel with roof and floor")
		for x in range(0,1280,11):
			for y in range(0,800,11):
				check(t.solid(Vector2(x,y)) == (t.image.get_pixel(x,y).a > 0.5), "render collision agreement")
	check(hashes.size()==10, "corpus maps vary")
	print("Seed corpus: 10 seeds; failures=",failures)
	quit(1 if failures else 0)
