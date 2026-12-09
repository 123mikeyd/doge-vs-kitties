extends SceneTree
var failures: int = 0
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures += 1
func _initialize() -> void:
	var sim = load("res://simulation.gd").new()
	if not sim.has_method("configure_landscape"):
		check(false,"new landscape configuration missing")
		quit(1)
		return
	var shapes: Array = []
	for landscape in range(2):
		var signatures: Array = []
		for b in range(4):
			for s in [-2147483648,-9876,-1,0,1,7,42,99,12345,2147483647]:
				seed(8844)
				var expected: int = randi()
				seed(8844)
				sim.configure_landscape(s,b,landscape)
				check(randi()==expected,"local RNG %s/%s/%s"%[landscape,b,s])
				var bytes: PackedByteArray = sim.terrain.image.get_data()
				var signature: int = hash(bytes)
				if b==0: signatures.append(signature)
				var safe: bool = true
				for u in sim.units:
					if sim.blocked(u.pos): safe=false
				for i in range(90): sim.tick(1.0/60)
				for u in sim.units:
					if u.hp!=100 or not u.grounded or sim.blocked(u.pos) or u.pos.y>sim.WATER-100: safe=false
				check(safe,"supported clear spawn corpus %s/%s/%s"%[landscape,b,s])
				# Traverse the complete central route in BOTH directions with actual physics.
				for direction in [1,-1]:
					sim.active=0 if direction==1 else 3
					var u: Dictionary = sim.units[sim.active]
					var destination: float = sim.units[3].pos.x if direction==1 else sim.units[0].pos.x
					for i in range(720):
						sim.walk(direction,1.0/60)
						for member in sim.units: sim.move_unit(member,1.0/60)
						if (u.pos.x-destination)*direction>=-3: break
					check((u.pos.x-destination)*direction>=-3 and u.hp==100,"bidirectional route %s/%s/%s dir %s"%[landscape,b,s,direction])
					# Restore the starting positions for the reverse independent traversal.
					sim.reset()
					for i in range(60): sim.tick(1.0/60)
				if landscape==1:
					check(sim.terrain.surface(640)-mini(sim.terrain.surface(340),sim.terrain.surface(940))>=80,"Twin Peaks meaningful valley")
				sim.explode(Vector2(640,sim.terrain.surface(640)+25),76)
				var consistent: bool = true
				for x in range(570,711,3):
					for y in range(290,650,3):
						if sim.terrain.solid(Vector2(x,y)) != (sim.terrain.material_at(Vector2(x,y))!=0): consistent=false
				check(consistent,"crater material/render agreement")
				sim.reset()
				check(bytes==sim.terrain.image.get_data() and sim.wind==18 and sim.turn_time==40,"repeatable reset")
		check(signatures.size()==10 and signatures.count(signatures[0])==1,"seed shape variation")
		shapes.append(signatures)
	check(shapes[0]!=shapes[1],"landscapes differ beyond palette")
	print("Landscape failures=",failures)
	quit(1 if failures else 0)
