extends SceneTree
func _initialize() -> void:
	var s = load("res://simulation.gd").new()
	s.configure_landscape(7,0,4)
	for i in range(60): s.tick(1.0/60.0)
	s.next_turn()
	s.next_turn()
	if s.active!=1:
		print("FAIL: Coral must rotate from Pip to Moss, got ",s.active)
		quit(1)
		return
	print("PASS living member rotation")
	s.reset()
	var rng := RandomNumberGenerator.new()
	rng.seed=8742
	var shots: int = 0
	while s.state!="over" and shots<180:
		for i in range(90): s.tick(1.0/60.0)
		if s.state=="over": break
		var u: Dictionary = s.units[s.active]
		var target: Dictionary = {}
		for enemy in s.units:
			if enemy.team!=u.team and enemy.hp>0:
				target=enemy
				break
		if target.is_empty(): break
		u.face=1 if target.pos.x>u.pos.x else -1
		var distance: float = absf(target.pos.x-u.pos.x)
		var speed: float = sqrt(distance*330)
		var power: float = clampf((speed-160)/480+rng.randf_range(-0.12,0.12),0.05,1)
		s.fire("bazooka" if shots%3 else "grenade",45,power,3)
		shots+=1
		for step in range(1800):
			s.tick(1.0/60.0)
			if s.state!="settling": break
		if s.state=="settling":
			print("FAIL: consequences failed to settle after shot ",shots)
			quit(1)
			return
	if s.state!="over":
		print("FAIL: match did not end within bounded shots")
		quit(1)
		return
	print("PASS complete unmodified-spawn match: ",shots," actual shots; ",s.winner)
	s.reset()
	assert(s.units.all(func(u): return u.hp==100))
	print("PASS full match reset")
	quit(0)