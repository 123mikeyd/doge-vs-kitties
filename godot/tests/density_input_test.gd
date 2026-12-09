extends SceneTree
var failures := 0
func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func tap(code: Key) -> void:
	for pressed in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=pressed
		Input.parse_input_event(e)
		await process_frame
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.sim.map_landscape==4 and game.landscape_select.selected==4 and game.sim.map_seed==7,"Noise Island default")
	game.seed_input.grab_focus()
	game.seed_input.text="42"
	await tap(KEY_ENTER)
	check(game.screen=="menu" and game.sim.map_seed==44 and game.seed_input.text=="44" and "42" in game.seed_status.text and "44" in game.seed_status.text,"honest retry actual seed displayed via ordinary Enter")
	var bytes: PackedByteArray=game.sim.terrain.image.get_data()
	game.replay_button.grab_focus()
	await tap(KEY_SPACE)
	check(game.sim.terrain.image.get_data()==bytes and game.sim.map_seed==44,"ordinary Generate replays actual seed")
	game.seed_input.text="42"
	await tap(KEY_SPACE)
	game.landscape_select.select(0)
	game.seed_input.text="42"
	await tap(KEY_SPACE)
	check(game.sim.generation_note.is_empty(),"legacy selection clears retry note")
	game.landscape_select.grab_focus()
	await tap(KEY_SPACE)
	for i in range(4): await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	game.seed_input.grab_focus()
	game.seed_input.text="7"
	await tap(KEY_ENTER)
	check(game.sim.map_landscape==4,"keyboard selects Noise Island")
	game.seed_input.release_focus()
	await tap(KEY_ENTER)
	check(game.screen=="play","ordinary start Noise Island")
	await tap(KEY_ESCAPE)
	await tap(KEY_R)
	check(game.screen=="menu" and game.sim.map_seed==7 and game.sim.map_landscape==4,"ordinary pause reset retains Noise Island")
	game.free()
	quit(1 if failures else 0)
