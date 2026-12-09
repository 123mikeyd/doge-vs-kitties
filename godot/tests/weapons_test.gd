extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1
func _initialize() -> void:
	var s = load("res://simulation.gd").new()
	if not s.has_method("fire"):
		print("FAIL: charged weapon / settling match slice missing")
		quit(1)
		return
	s.reset()
	for i in range(60): s.tick(1.0/60.0)
	s.fire("bazooka", 45.0, 1.0, 3.0)
	check(s.projectiles.size()==1 and s.state=="settling", "shot commits turn")
	var p: Dictionary = s.projectiles[0]
	var vx: float = p.vel.x
	s.tick(1.0/60.0)
	check(p.vel.x > vx, "wind accelerates bazooka")
	check(s.active==0, "turn waits for projectile")
	for i in range(1800):
		s.tick(1.0/60.0)
		if s.state=="aim": break
	check(s.active==3 and s.state=="aim", "settled turn changes team")
	s.reset()
	for i in range(60): s.tick(1.0/60.0)
	var u: Dictionary = s.units[0]
	var old_hp: int = u.hp
	s.explode(u.pos+Vector2(25,0),65.0)
	check(u.hp < old_hp and u.vel.length()>0, "radial damage and knockback")
	check(not s.terrain.solid(u.pos+Vector2(25,15)), "blast destroys bitmap")
	s.reset()
	s.fire("grenade", 20.0, 0.2, 3.0)
	p = s.projectiles[0]
	p.pos = Vector2(350, s.terrain.surface(350)-8)
	p.vel = Vector2(0,120)
	for i in range(15): s.tick(1.0/60.0)
	check(p.bounces>0 and s.projectiles.size()==1, "grenade bounces before fuse")
	for i in range(200): s.tick(1.0/60.0)
	check(s.projectiles.is_empty(), "grenade fuse detonates")
	s.reset()
	for u2 in s.units:
		if u2.team==1: u2.hp=0
	s.state="settling"
	for i in range(120): s.tick(1.0/60.0)
	check(s.state=="over" and s.winner=="CORAL wins", "last team wins")
	s.reset()
	for u2 in s.units: u2.hp=0
	s.state="settling"
	for i in range(120): s.tick(1.0/60.0)
	check(s.state=="over" and s.winner=="Draw", "simultaneous elimination draws")
	s.reset()
	check(s.units[0].hp==100 and s.state=="aim" and s.projectiles.is_empty(), "restart clears match")
	s.turn_time=0.01
	s.tick(0.02)
	check(s.state=="settling", "turn timeout waits for settling")
	quit(1 if failures else 0)
