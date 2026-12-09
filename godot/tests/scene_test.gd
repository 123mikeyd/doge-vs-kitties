extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
func frames(count: int) -> void:
	for i in range(count): await physics_frame
func _initialize() -> void: call_deferred("run")
func run() -> void:
	if not ResourceLoader.exists("res://main.tscn"):
		print("FAIL: playable main scene missing")
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check(game.screen=="menu", "launch safely on menu")
	key(KEY_ENTER,true)
	await frames(2)
	key(KEY_ENTER,false)
	await frames(60)
	check(game.screen=="play", "ordinary Enter starts match")
	var x: float = game.sim.units[0].pos.x
	key(KEY_D,true)
	await frames(20)
	key(KEY_D,false)
	check(game.sim.units[0].pos.x>x+10, "ordinary D walks")
	key(KEY_J,true)
	await frames(3)
	key(KEY_J,false)
	check(game.sim.units[0].vel.y<0, "ordinary J jumps")
	await frames(65)
	key(KEY_UP,true)
	await frames(10)
	key(KEY_UP,false)
	check(game.angle>45, "ordinary Up aims")
	key(KEY_2,true)
	await frames(2)
	key(KEY_2,false)
	check(game.weapon=="grenade", "ordinary 2 selects grenade")
	key(KEY_SPACE,true)
	await frames(25)
	check(game.power>0.1, "ordinary hold charges")
	key(KEY_SPACE,false)
	await frames(2)
	check(game.sim.state=="settling" and game.sim.projectiles.size()==1, "ordinary release fires")
	key(KEY_ESCAPE,true)
	await frames(2)
	key(KEY_ESCAPE,false)
	var pos: Vector2 = game.sim.projectiles[0].pos
	await frames(10)
	check(game.screen=="pause" and game.sim.projectiles[0].pos==pos, "pause freezes projectile")
	key(KEY_ESCAPE,true)
	await frames(2)
	key(KEY_ESCAPE,false)
	await frames(360)
	check(game.sim.active==3, "input-fired grenade hands off after settling")
	# Controlled near-end fixture; ordinary tick resolves match, ordinary R resets.
	for u in game.sim.units:
		if u.team==1: u.pos=Vector2(20,730)
	game.sim.state="settling"
	await frames(90)
	check(game.sim.state=="over", "scene water eliminations resolve victory")
	key(KEY_R,true)
	await frames(3)
	key(KEY_R,false)
	check(game.screen=="menu" and game.sim.units[3].hp==100, "ordinary R restores clean safe menu")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
