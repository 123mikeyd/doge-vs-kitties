extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	if not ResourceLoader.exists("res://simulation.gd"):
		print("FAIL: playable movement simulation missing")
		quit(1)
		return
	var s = load("res://simulation.gd").new()
	s.reset()
	check(s.units.size() == 6, "two teams / three members")
	for i in range(180): s.tick(1.0/60.0)
	var u: Dictionary = s.units[0]
	check(u.grounded, "spawn settles on bitmap")
	var x: float = u.pos.x
	s.walk(1.0, 0.25)
	check(u.pos.x > x, "walking follows terrain")
	s.jump()
	check(u.vel.y < 0, "jump has upward velocity")
	for i in range(180): s.tick(1.0/60.0)
	check(u.grounded, "jump lands")
	u.pos = Vector2(40, 725)
	s.tick(1.0/60.0)
	check(u.hp == 0, "water eliminates")
	s.reset()
	for i in range(180): s.tick(1.0/60.0)
	u = s.units[0]
	u.pos.y -= 200
	u.grounded = false
	for i in range(180): s.tick(1.0/60.0)
	check(u.hp < 100 and u.hp > 0, "long fall damages but does not kill")
	quit(1 if failures else 0)
