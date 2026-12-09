extends SceneTree
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ",label)
		failures+=1
func alignment(t) -> bool:
	for y in range(800):
		for x in range(1280):
			if t.solid(Vector2(x,y)) != (t.materials[y*1280+x]>0): return false
	return true
func _initialize() -> void:
	var s=load("res://simulation.gd").new()
	var records=[]
	for biome in range(4):
		for requested in [0,1,7,42,99,2026,-1,-2147483648,2147483647]:
			s.configure_landscape(requested,biome,4)
			var actual: int=s.map_seed
			var positions=[]
			for u in s.units: positions.append(u.pos)
			check(positions.size()==6,"six sites")
			for i in range(6):
				for j in range(i): check(absf(positions[i].x-positions[j].x)>=112,"spacing")
				check(s.local_site_safe(positions[i]),"actual walk/jump both directions")
			s.reset()
			var before: PackedByteArray=s.terrain.image.get_data()
			var gen=load("res://density.gd").new()
			gen.generate(actual)
			check(before==gen.terrain_image(biome).get_data(),"exact selected generator image, no flattened sites")
			check(alignment(s.terrain),"initial full alpha/material agreement")
			for frame in range(120): s.tick(1.0/60)
			for u in s.units: check(u.hp==100 and u.grounded and not s.blocked(u.pos),"settled safe spawn")
			# Actual downward bazooka trajectory meets terrain before water; actors excluded.
			var p={"pos":positions[2]+Vector2(40,-110),"vel":Vector2(0,180),"weapon":"bazooka","fuse":3.0,"age":0.0,"bounces":0,"owner":-1,"trail":[]}
			s.units.clear()
			for frame in range(180):
				if s.projectile_step(p,1.0/60): break
			check(not s.effects.is_empty(),"land blocks bazooka and explodes")
			check(before!=s.terrain.image.get_data(),"impact excavates land")
			check(alignment(s.terrain),"blast alpha/material agreement")
			s.reset()
			check(s.map_seed==actual and s.terrain.image.get_data()==before,"actual seed reset deterministic")
			records.append({"requested":requested,"actual":actual,"biome":biome,"positions":str(positions)})
			print("PASS case requested=",requested," actual=",actual," biome=",biome)
	var f=FileAccess.open("res://evidence/density_corpus.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(records,"  "))
	print("Density corpus cases=",records.size()," failures=",failures)
	quit(1 if failures else 0)
