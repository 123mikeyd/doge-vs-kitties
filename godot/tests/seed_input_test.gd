extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
func tap(code: Key) -> void:
	key(code,true)
	await process_frame
	key(code,false)
	await process_frame
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# Explicit inherited Rolling Island fixture; assertions below unchanged.
	game.landscape_select.select(0)
	game.seed_input.text="42"
	game.apply_map()
	game.seed_input.grab_focus()
	game.seed_input.text="12345"
	await tap(KEY_ENTER)
	check(game.sim.map_seed==12345 and game.screen=="menu","Enter in seed field applies without starting")
	check(game.seed_status.position.x+game.seed_status.size.x < game.new_button.position.x-5,"status never overlaps New seed")
	game.new_button.grab_focus()
	await tap(KEY_SPACE)
	check(game.sim.map_seed!=12345 and game.screen=="menu","ordinary Space on New seed generates safely")
	game.replay_button.grab_focus()
	game.seed_input.text="-2147483648"
	await tap(KEY_SPACE)
	check(game.sim.map_seed==-2147483648,"ordinary Replay supports signed seed boundary")
	game.seed_input.text="2147483648"
	game.seed_input.grab_focus()
	await tap(KEY_ENTER)
	check(game.sim.map_seed==-2147483648,"out of range rejected without replacing map")
	game.seed_input.text="7"
	await tap(KEY_ENTER)
	game.seed_input.release_focus()
	await tap(KEY_ENTER)
	check(game.screen=="play","ordinary Enter outside form starts selected seed")
	game.free()
	quit(1 if failures else 0)
