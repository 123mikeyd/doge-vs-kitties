extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var sim = load("res://simulation.gd").new()
	if not sim.has_method("configure_map"):
		check(false,"seeded simulation configuration missing")
		quit(1)
		return
	for b in range(4):
		for s in [0,1,7,42,99,-1,2147483647]:
			sim.configure_map(s,b,false)
			var bytes: PackedByteArray = sim.terrain.image.get_data()
			for i in range(120): sim.tick(1.0/60)
			for u in sim.units:
				check(u.hp==100 and u.grounded and not sim.blocked(u.pos),"safe settled spawn %s/%s"%[s,b])
			sim.explode(Vector2(300,650),76)
			sim.reset()
			check(bytes == sim.terrain.image.get_data() and sim.wind==18 and sim.turn_time==40,"reset same seed clean rules")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# Explicit inherited Rolling Island fixture; assertions below unchanged.
	game.landscape_select.select(0)
	game.seed_input.text="42"
	game.apply_map()
	if game.get_node_or_null("MapControls/Seed") == null:
		check(false,"seed menu controls missing")
		game.free()
		quit(1)
		return
	check(game.screen=="menu" and not game.sim.authored_map,"seeded safe title default")
	game.seed_input.text="98765"
	game.biome_select.select(3)
	game.replay_button.pressed.emit()
	check(game.sim.map_seed==98765 and game.sim.map_biome==3 and game.screen=="menu","seed input replay button")
	var bytes: PackedByteArray = game.sim.terrain.image.get_data()
	game.sim.explode(Vector2(300,650),76)
	game.restart()
	check(bytes==game.sim.terrain.image.get_data(),"R restart uses current seed")
	game.new_button.pressed.emit()
	check(game.sim.map_seed!=98765 and game.screen=="menu","new seed stays safe")
	game.seed_input.text="oops"
	game.begin()
	check(game.screen=="menu","invalid input cannot launch")
	game.seed_input.text="42"
	game.biome_select.select(4)
	game.replay_button.pressed.emit()
	check(game.sim.authored_map and game.sim.terrain.solid(Vector2(640,530)),"authored regression preset selectable")
	game.begin()
	check(game.screen=="play" and not game.map_controls.visible,"start hides seed controls")
	game.free()
	print("Seed integration failures=",failures)
	quit(1 if failures else 0)
