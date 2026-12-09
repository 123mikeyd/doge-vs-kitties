extends Node2D
const Simulation = preload("res://simulation.gd")
var sim = Simulation.new()
var screen: String = "menu"
var angle: float = 45.0
var weapon: String = "bazooka"
var fuse: float = 3.0
var power: float = 0.0
var charging: bool = false
var held: Dictionary = {}
var texture: ImageTexture
var revision: int = -1
var elapsed: float = 0.0
var font: Font = ThemeDB.fallback_font
var capture_requested: bool = false
var last_active: int = 0
const INK := Color("203c4a")
const PAPER := Color("f9eed4")
var map_controls: Control
var seed_input: LineEdit
var landscape_select: OptionButton
var biome_select: OptionButton
var replay_button: Button
var new_button: Button
var seed_status: Label
var seed_rng := RandomNumberGenerator.new()
func setup_map_controls() -> void:
	map_controls = Control.new()
	map_controls.name = "MapControls"
	add_child(map_controls)
	landscape_select = OptionButton.new()
	landscape_select.name = "Landscape"
	landscape_select.position = Vector2(140,610)
	landscape_select.size = Vector2(220,38)
	for landscape_name in sim.terrain.LANDSCAPES: landscape_select.add_item(landscape_name)
	landscape_select.select(sim.map_landscape)
	map_controls.add_child(landscape_select)
	seed_input = LineEdit.new()
	seed_input.name = "Seed"
	seed_input.position = Vector2(610,610)
	seed_input.size = Vector2(180,38)
	seed_input.text = str(sim.map_seed)
	seed_input.placeholder_text = "Integer seed"
	seed_input.max_length = 11
	map_controls.add_child(seed_input)
	seed_input.text_submitted.connect(func(_text: String): apply_map())
	biome_select = OptionButton.new()
	biome_select.position = Vector2(370,610)
	biome_select.size = Vector2(230,38)
	for biome_name in sim.terrain.BIOMES: biome_select.add_item(biome_name)
	biome_select.add_item("Authored original (v001)")
	map_controls.add_child(biome_select)
	landscape_select.item_selected.connect(func(_index: int):
		if biome_select.selected==4: biome_select.select(0)
	)
	replay_button = Button.new()
	replay_button.text = "Generate"
	replay_button.position = Vector2(800,610)
	replay_button.size = Vector2(150,38)
	replay_button.pressed.connect(apply_map)
	map_controls.add_child(replay_button)
	new_button = Button.new()
	new_button.text = "New seed"
	new_button.position = Vector2(970,610)
	new_button.size = Vector2(170,38)
	new_button.pressed.connect(new_seed)
	map_controls.add_child(new_button)
	seed_status = Label.new()
	seed_status.position = Vector2(140,658)
	seed_status.text = "Choose landscape, biome and seed, then Generate."
	seed_status.add_theme_font_size_override("font_size",16)
	map_controls.add_child(seed_status)
	# Explicit keyboard order matches the simple left-to-right form.
	var order: Array = [landscape_select,biome_select,seed_input,replay_button,new_button]
	for i in range(order.size()):
		order[i].focus_next = order[i].get_path_to(order[(i+1)%order.size()])
		order[i].focus_previous = order[i].get_path_to(order[(i+order.size()-1)%order.size()])
func apply_map() -> bool:
	if not seed_input.text.is_valid_int() or int(seed_input.text) < -2147483648 or int(seed_input.text) > 2147483647:
		seed_status.text = "Enter an integer: -2147483648 to 2147483647."
		return false
	# Keep v002 biome shortcut for existing regression callers.
	if biome_select.selected==4: landscape_select.select(3)
	sim.configure_landscape(int(seed_input.text), mini(biome_select.selected,3), landscape_select.selected)
	seed_input.text=str(sim.map_seed)
	seed_status.text = sim.generation_note if not sim.generation_note.is_empty() else "Ready. Generate replays this seed; Start begins the match."
	held.clear()
	return true
func new_seed() -> void:
	var previous: int = sim.map_seed
	var next: int = seed_rng.randi_range(0,2147483647)
	if next == previous: next = (next+1)%2147483647
	seed_input.text = str(next)
	if biome_select.selected==4: biome_select.select(0)
	if landscape_select.selected==3: landscape_select.select(0)
	apply_map()
func _ready() -> void:
	seed_rng.randomize()
	sim.configure_landscape(7,0,4)
	setup_map_controls()
	texture = ImageTexture.create_from_image(sim.terrain.image)
	if "--capture" in OS.get_cmdline_user_args(): call_deferred("capture_demo")
func begin() -> void:
	if screen=="menu" and not apply_map(): return
	map_controls.hide()
	screen="play"
	held.clear()
	charging=false
func restart() -> void:
	sim.reset()
	map_controls.show()
	seed_input.text = str(sim.map_seed)
	biome_select.select(sim.map_biome)
	landscape_select.select(sim.map_landscape)
	screen="menu"
	charging=false
	power=0
	angle=45
	weapon="bazooka"
	held.clear()
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = get_global_mouse_position()
		if screen=="menu" and Rect2(440,432,400,62).has_point(p): begin()
		elif screen=="pause" and Rect2(440,432,400,62).has_point(p): begin()
	if not event is InputEventKey or event.echo: return
	if screen=="menu" and get_viewport().gui_get_focus_owner() != null: return
	var key: int = event.keycode
	held[key]=event.pressed
	if key==KEY_F12 and event.pressed: save_capture()
	if key==KEY_ENTER and event.pressed and screen=="menu": begin()
	elif key==KEY_ESCAPE and event.pressed:
		if screen=="play":
			screen="pause"
			charging=false
			power=0
			held.clear()
		elif screen=="pause": begin()
	elif key==KEY_R and event.pressed and (screen=="pause" or sim.state=="over"): restart()
	elif screen=="play" and sim.state=="aim":
		if event.pressed:
			if key==KEY_J: sim.jump()
			if key==KEY_1: weapon="bazooka"
			if key==KEY_2: weapon="grenade"
			if key==KEY_Q: fuse=clampf(fuse-1,1,5)
			if key==KEY_E: fuse=clampf(fuse+1,1,5)
			if key==KEY_SPACE:
				charging=true
				power=0.08
		elif key==KEY_SPACE and charging:
			sim.fire(weapon,angle,power,fuse)
			charging=false
func down(key: int) -> float: return 1.0 if held.get(key,false) else 0.0
func _physics_process(dt: float) -> void:
	elapsed += dt
	if screen=="play":
		if sim.state=="aim":
			var direction: float = maxf(down(KEY_D),down(KEY_RIGHT))-maxf(down(KEY_A),down(KEY_LEFT))
			if not charging: sim.walk(direction,dt)
			angle=clampf(angle+(maxf(down(KEY_W),down(KEY_UP))-maxf(down(KEY_S),down(KEY_DOWN)))*55*dt, -20,85)
			if charging: power=minf(1,power+dt/1.5)
		sim.tick(dt)
		if sim.active!=last_active:
			last_active=sim.active
			angle=45
			power=0
			charging=false
			held.clear()
	if revision!=sim.terrain.revision:
		texture.update(sim.terrain.image)
		revision=sim.terrain.revision
	queue_redraw()
func label_at(p: Vector2, text: String, size: int=18, color: Color=PAPER) -> void:
	draw_string(font,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
func panel(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color=color
	style.corner_radius_top_left=14
	style.corner_radius_top_right=14
	style.corner_radius_bottom_left=14
	style.corner_radius_bottom_right=14
	draw_style_box(style,rect)
func creature(u: Dictionary, index: int) -> void:
	if u.hp<=0: return
	var p: Vector2 = u.pos
	var color: Color = sim.teams[u.team].color
	paint_oval(p+Vector2(0,10),Vector2(15,4),Color(0.1,0.19,0.22,0.18))
	# Original bean-shaped TEMP creatures. Their feet align with the mask collider.
	draw_circle(p+Vector2(-7,-12),6,INK)
	draw_circle(p+Vector2(7,-12),6,INK)
	draw_circle(p+Vector2(-7,-12),3.5,color)
	draw_circle(p+Vector2(7,-12),3.5,color)
	draw_circle(p,13,INK)
	draw_circle(p,11,color)
	draw_circle(p+Vector2(-4,-3),3,PAPER)
	draw_circle(p+Vector2(5,-3),3,PAPER)
	draw_circle(p+Vector2(-4+u.face,-3),1.5,INK)
	draw_circle(p+Vector2(5+u.face,-3),1.5,INK)
	draw_arc(p+Vector2(1,2),4,0.15,2.9,12,INK,1.5,true)
	draw_line(p+Vector2(-8,10),p+Vector2(-3,10),INK,3,true)
	draw_line(p+Vector2(4,10),p+Vector2(9,10),INK,3,true)
	panel(Rect2(p+Vector2(-32,-47),Vector2(64,21)),INK)
	label_at(p+Vector2(-25,-32),str(u.name)+" "+str(u.hp),13,color)
	if index==sim.active and sim.state!="over":
		draw_colored_polygon(PackedVector2Array([p+Vector2(-6,-59),p+Vector2(6,-59),p+Vector2(0,-51)]),PAPER)
		if sim.state=="aim":
			var direction := Vector2(cos(deg_to_rad(angle))*u.face,-sin(deg_to_rad(angle)))
			draw_line(p+direction*12,p+direction*30,INK,8,true)
			draw_line(p+direction*12,p+direction*29,Color("e6c988"),4,true)
			for n in range(4): draw_circle(p+direction*(42+n*11),2,Color(1,0.97,0.82,0.8-n*0.15))
func paint_oval(p: Vector2, size: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for n in range(32): points.append(p+Vector2(cos(n*TAU/32),sin(n*TAU/32))*size)
	draw_colored_polygon(points,color)
func _draw() -> void:
	draw_rect(Rect2(0,0,1280,800),Color("b7d9d5"))
	for n in range(12):
		draw_rect(Rect2(0,150+n*44,1280,44),Color("b7d9d5").lerp(Color("e4dfb9"),n/12.0))
	draw_circle(Vector2(1030,211),60,Color("f9edc3"))
	# Quiet distant islands and clouds are decorative, never collidable.
	for n in range(5):
		var cx: float = 110+n*274
		paint_oval(Vector2(cx,235+(n%2)*35),Vector2(65,12),Color("dfece0"))
		draw_colored_polygon(PackedVector2Array([Vector2(cx-180,620),Vector2(cx-40,420+n%2*40),Vector2(cx+20,435),Vector2(cx+170,620)]),Color("94b9af"))
	draw_texture(texture,Vector2.ZERO)
	# Static sparse island plants, only on surviving terrain.
	for x in range(125,1170,63):
		var y: int = sim.terrain.surface(x)
		if sim.map_landscape!=4 and sim.terrain.biome==0 and sim.terrain.solid(Vector2(x,y+2)):
			draw_line(Vector2(x,y),Vector2(x-5,y-12),Color("466f55"),2,true)
			draw_line(Vector2(x,y),Vector2(x+6,y-9),Color("466f55"),2,true)
	for i in range(sim.units.size()): creature(sim.units[i],i)
	for p in sim.projectiles:
		if p.trail.size()>1:
			for n in range(1,p.trail.size()): draw_line(p.trail[n-1],p.trail[n],Color(1,0.96,0.8,float(n)/p.trail.size()*0.5),2,true)
		draw_circle(p.pos,6,INK)
		draw_circle(p.pos,4,Color("c9ce7b") if p.weapon=="grenade" else Color("edba75"))
		if p.weapon=="grenade": label_at(p.pos+Vector2(10,-8),"%.1f"%maxf(0,p.fuse),16,INK)
	for effect in sim.effects:
		var alpha: float = effect.life/0.6
		draw_arc(effect.pos,effect.radius*(1-alpha*0.6),0,TAU,48,Color(0.98,0.77,0.42,alpha),4,true)
		for n in range(9):
			var v := Vector2(cos(n*2.4),sin(n*2.4))
			draw_circle(effect.pos+v*effect.radius*(1-alpha),3*alpha,Color(0.7,0.47,0.3,alpha))
	draw_rect(Rect2(0,721,1280,79),Color("487f90"))
	for x in range(0,1280,28):
		draw_arc(Vector2(x,720),14,0.1,PI-0.1,12,Color("b7e1d5"),2,true)
	for x in range(20,1280,140): draw_line(Vector2(x,741),Vector2(x+56,741),Color("679caa"),2)
	draw_hud()
	label_at(Vector2(460,152), "AUTHORED ORIGINAL" if sim.authored_map else "%s / %d / %s / GEN %d"%[sim.terrain.LANDSCAPES[sim.map_landscape],sim.map_seed,sim.terrain.BIOMES[sim.map_biome],6 if sim.map_landscape==4 else (2 if sim.map_landscape<2 else 1)],15,INK)
	if screen=="menu": draw_overlay("POCKET ARCHIPELAGO", "A small island. Six little rivals. One last team.", "ENTER  /  CLICK TO START")
	elif screen=="pause": draw_overlay("TAKE A BREATHER", "Match frozen.  R returns to a fresh title screen.", "ESC  /  CLICK TO RESUME")
	elif sim.state=="over": draw_overlay(sim.winner.to_upper(), "The island remembers every shot.", "R  /  NEW MATCH")
func draw_hud() -> void:
	panel(Rect2(22,20,1236,104),INK)
	label_at(Vector2(44,48),"POCKET ARCHIPELAGO",22)
	label_at(Vector2(44,70),"AI ARTILLERY  /  NOISE ISLAND v006",12,Color("b7d9d5"))
	label_at(Vector2(44,99),"TEMPORARY ORIGINAL TEST CREATURES",12,Color("e2bf8d"))
	for team in range(2):
		var x: float = 415+team*235
		var health: int = 0
		var alive: int = 0
		for u in sim.units:
			if u.team==team:
				health+=u.hp
				if u.hp>0: alive+=1
		label_at(Vector2(x,49),str(sim.teams[team].name)+"  "+str(alive)+" / 3",19,sim.teams[team].color)
		draw_rect(Rect2(x,61,186,9),Color("395462"))
		draw_rect(Rect2(x,61,186*health/300.0,9),sim.teams[team].color)
		label_at(Vector2(x,96),str(health)+" TEAM HEALTH",13)
	label_at(Vector2(937,49),"WIND  %s  %02d"%[">>" if sim.wind>0 else "<<",absf(sim.wind)],19)
	label_at(Vector2(937,75),"TURN %02d  |  %02ds"%[sim.round_number,maxf(0,sim.turn_time)],18)
	label_at(Vector2(937,99),"LOCAL HOT-SEAT",12,Color("b7d9d5"))
	panel(Rect2(22,139,405,72),Color(0.125,0.235,0.29,0.94))
	var u: Dictionary = sim.units[sim.active]
	var status: String = str(sim.teams[u.team].name)+" / "+str(u.name)+"  -  YOUR TURN"
	if sim.state=="settling": status="SHOT AWAY  /  WAITING FOR SETTLING"
	if sim.state=="over": status=sim.winner
	label_at(Vector2(38,164),status,16,sim.teams[u.team].color)
	label_at(Vector2(38,192),weapon.to_upper()+"   %02d deg   FUSE %ds"%[angle,fuse],17)
	if charging:
		panel(Rect2(449,145,370,57),INK)
		label_at(Vector2(467,168),"POWER  %d%%  /  RELEASE SPACE"%int(power*100),16)
		draw_rect(Rect2(467,179,333*power,8),Color("edc37f"))
	panel(Rect2(22,756,1236,32),INK)
	label_at(Vector2(36,777),"A/D or LEFT/RIGHT walk    J jump    W/S or UP/DOWN aim    HOLD SPACE fire    1/2 weapon    Q/E fuse    ESC pause    F12 photo",15)
func draw_overlay(title: String, subtitle: String, action: String) -> void:
	if screen=="menu":
		panel(Rect2(120,578,1040,115),INK)
		label_at(Vector2(140,601),"LANDSCAPE",14)
		label_at(Vector2(370,601),"BIOME",14)
		label_at(Vector2(610,601),"SEED",14)
	draw_rect(Rect2(0,125,1280,625),Color(0.1,0.2,0.25,0.36))
	panel(Rect2(310,266,660,306),INK)
	label_at(Vector2(352,313),"ORIGINAL HOT-SEAT ARTILLERY  /  TEMP ART",14,Color("e2bf8d"))
	label_at(Vector2(352,363),title,32)
	label_at(Vector2(352,397),subtitle,18,Color("b7d9d5"))
	panel(Rect2(440,432,400,62),Color("ead29a"))
	label_at(Vector2(467,470),action,21,INK)
	label_at(Vector2(352,528),"40-second turns. Friendly fire. Water is fatal.",18)
	label_at(Vector2(352,551),"Hold longer to throw farther. Every crater is real.",16,Color("b7d9d5"))
func save_capture() -> void:
	await RenderingServer.frame_post_draw
	var path: String = ProjectSettings.globalize_path("res://evidence/capture.png")
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE "+path)
func capture_demo() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/menu.png"))
	begin()
	for i in range(70): await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/gameplay.png"))
	screen="pause"
	await RenderingServer.frame_post_draw
	print("PASS real renderer captured menu and gameplay; safe exit")
	get_tree().quit()
