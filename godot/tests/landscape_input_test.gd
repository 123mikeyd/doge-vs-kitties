extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func tap(code: Key) -> void:
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=pressed
		Input.parse_input_event(e)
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
	if game.get_node_or_null("MapControls/Landscape")==null:
		check(false,"Landscape selector missing")
		game.free()
		quit(1)
		return
	check(game.sim.map_landscape==0,"default improved Rolling Island")
	game.landscape_select.grab_focus()
	await tap(KEY_SPACE)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	check(game.landscape_select.selected==1,"keyboard selects Twin Peaks")
	await tap(KEY_TAB)
	check(root.gui_get_focus_owner()==game.biome_select,"Landscape -> Biome focus")
	await tap(KEY_TAB)
	check(root.gui_get_focus_owner()==game.seed_input,"Biome -> Seed focus")
	game.seed_input.text="-2147483648"
	await tap(KEY_ENTER)
	check(game.sim.map_landscape==1 and game.sim.map_seed==-2147483648 and game.screen=="menu","Enter generates chosen landscape safely")
	var bytes: PackedByteArray = game.sim.terrain.image.get_data()
	game.seed_input.release_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ESCAPE)
	await tap(KEY_R)
	check(game.screen=="menu" and game.landscape_select.selected==1 and bytes==game.sim.terrain.image.get_data(),"ordinary pause/reset retains landscape and seed")
	for mode in [2,3]:
		game.landscape_select.select(mode)
		game.biome_select.select(0)
		game.replay_button.grab_focus()
		await tap(KEY_SPACE)
		var reference = load("res://terrain.gd").new()
		if mode==2: reference.build_seeded(-2147483648,0)
		else: reference.build()
		check(game.sim.terrain.image.get_data()==reference.image.get_data(),"selectable exact legacy/authored %s"%mode)
	# The retained authored shortcut must not override a later Landscape choice.
	game.biome_select.select(4)
	game.apply_map()
	game.landscape_select.grab_focus()
	await tap(KEY_SPACE)
	await tap(KEY_UP)
	await tap(KEY_UP)
	await tap(KEY_UP)
	await tap(KEY_ENTER)
	game.replay_button.grab_focus()
	await tap(KEY_SPACE)
	check(game.sim.map_landscape==0 and game.biome_select.selected<4,"landscape choice supersedes authored biome shortcut")
	game.free()
	quit(1 if failures else 0)
