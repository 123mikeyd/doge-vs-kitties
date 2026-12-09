extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func _initialize() -> void:
	var Simulation = load("res://simulation.gd")
	var sim = Simulation.new()
	seed(8844)
	var expected: int = randi()
	seed(8844)
	sim.configure_map(99,3,false)
	check(randi()==expected,"map RNG does not consume global/game RNG")
	var routes_ok: bool = true
	for value in [0,1,2,7,42,99,12345,2147483647,-2147483648,-1,-9876]:
		sim.configure_map(value,0,false)
		for x in range(190,1080):
			if absi(sim.terrain.surface(x+1)-sim.terrain.surface(x))>4: routes_ok=false
		# Actual walking across adjacent spawn pads using unchanged physics.
		for i in range(60): sim.tick(1.0/60)
		for i in range(240):
			sim.walk(1,1.0/60)
			sim.tick(1.0/60)
		if sim.units[0].pos.x < 520 or sim.units[0].hp != 100: routes_ok=false
	check(routes_ok,"corpus routes: walk between spawn pads without damage")
	var damage: Array = []
	var removed: Array = []
	for b in range(4):
		sim.configure_map(42,b,false)
		sim.units[0].pos=Vector2(300,620)
		sim.explode(Vector2(300,650),76)
		damage.append([sim.units[0].hp,sim.units[0].vel])
		var count: int = 0
		for x in range(250,351):
			for y in range(610,691):
				if not sim.terrain.solid(Vector2(x,y)): count+=1
		removed.append(count)
	check(damage[0]==damage[1] and damage[1]==damage[2] and damage[2]==damage[3],"biome resistance never changes character damage or knockback")
	check(removed[0]>removed[2] and removed[2]>removed[1] and removed[1]>removed[3],"measured soil > ice > sandstone > basalt excavation")
	print("Excavated sample cells by biome: ",removed)
	quit(1 if failures else 0)
