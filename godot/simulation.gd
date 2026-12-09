extends RefCounted
const Terrain = preload("res://terrain.gd")
const WATER: float = 721.0
var terrain = Terrain.new()
var teams: Array = [{"name":"CORAL", "color":Color("f48779")}, {"name":"TIDAL", "color":Color("78c7ef")}]
var units: Array = []
var active: int = 0
var state: String = "aim"
var turn_time: float = 40.0
var projectiles: Array = []
var effects: Array = []
var wind: float = 0.0
var round_number: int = 1
var winner: String = ""
var settled_time: float = 0.0
var member_cursor: Array[int] = [0, 0]
var last_team: int = 0
# Map generation owns its local RNG. Match wind remains the approved turn formula.
var map_seed: int = 42
var map_biome: int = 0
var authored_map: bool = true
var map_landscape: int = 3
func configure_landscape(seed_value: int, biome_value: int, landscape: int = 0) -> void:
	map_seed = seed_value
	map_biome = clampi(biome_value,0,3)
	map_landscape = clampi(landscape,0,4)
	authored_map = map_landscape==3
	reset()
func configure_map(seed_value: int, biome_value: int, authored: bool = false) -> void:
	map_seed = seed_value
	map_biome = biome_value
	authored_map = authored
	map_landscape = 3 if authored else 2
	reset()
var density_spawns: Array[Vector2] = []
var generation_note := ""
func local_site_safe(p: Vector2) -> bool:
	# Exercise the actual unchanged movement implementation, never a proxy collider.
	for direction in [-1,1]:
		units=[{"pos":p,"vel":Vector2.ZERO,"hp":100,"grounded":false,"grace":0.0,"face":direction}]
		active=0
		state="aim"
		var u: Dictionary=units[0]
		for frame in range(45): move_unit(u,1.0/60)
		if not u.grounded or u.hp!=100 or blocked(u.pos): return false
		var start: Vector2=u.pos
		for frame in range(24):
			walk(direction,1.0/60)
			move_unit(u,1.0/60)
		if absf(u.pos.x-start.x)<24 or u.hp!=100: return false
		jump()
		var peak: float=u.pos.y
		for frame in range(120):
			move_unit(u,1.0/60)
			peak=minf(peak,u.pos.y)
		if not u.grounded or u.hp!=100 or blocked(u.pos) or u.pos.y>=680 or peak>start.y-18: return false
	return true
func prepare_density() -> void:
	var requested: int=map_seed
	generation_note=""
	for attempt in range(17):
		# Bounded deterministic retry; final known candidate is explicit, never hidden.
		var actual: int = ((requested+attempt+2147483648)%4294967296)-2147483648 if attempt<16 else 7
		terrain.build_density(actual,map_biome)
		density_spawns.clear()
		for p in terrain.density_sites():
			if not density_spawns.is_empty() and p.x-density_spawns[-1].x<112: continue
			if local_site_safe(p): density_spawns.append(p)
			if density_spawns.size()==6: break
		if density_spawns.size()==6:
			map_seed=actual
			if actual!=requested: generation_note="Requested %d; safe-site retry uses actual seed %d"%[requested,actual]
			# Left three versus right three, facing inward.
			density_spawns=[density_spawns[0],density_spawns[1],density_spawns[2],density_spawns[5],density_spawns[4],density_spawns[3]]
			return
	assert(false,"Noise Island safe fallback failed")
func reset() -> void:
	generation_note=""
	if map_landscape==4: prepare_density()
	elif authored_map: terrain.build()
	elif map_landscape==2: terrain.build_seeded(map_seed, map_biome)
	else: terrain.build_landscape(map_seed,map_biome,map_landscape)
	units.clear()
	for team in range(2):
		for member in range(3):
			var x: float = [210, 360, 505, 1060, 915, 770][team*3+member]
			if map_landscape<2: x = terrain.spawn_x(team*3+member)
			units.append({"team":team, "name":["Pip", "Moss", "Bean"][member], "pos":Vector2(x, terrain.spawn_y(int(x)) if map_landscape<2 else terrain.surface(int(x))-14), "vel":Vector2.ZERO, "hp":100, "grounded":false, "grace":0.0, "face":1 if team == 0 else -1})
	if map_landscape==4:
		for i in range(6): units[i].pos=density_spawns[i]
	active = 0
	state = "aim"
	turn_time = 40.0
	projectiles.clear()
	effects.clear()
	winner = ""
	round_number = 1
	member_cursor = [1,0]
	last_team = 0
	wind = 18.0
	settled_time = 0.0
func blocked(p: Vector2) -> bool:
	for offset in [Vector2(-7,-7), Vector2(7,-7), Vector2(-7,7),Vector2(7,7), Vector2(0,9),Vector2(0,-10)]:
		if terrain.solid(p + offset): return true
	return false
func walk(direction: float, dt: float) -> void:
	if state != "aim" or units[active].hp <= 0: return
	var u: Dictionary = units[active]
	if direction == 0: return
	u.face = 1 if direction > 0 else -1
	var distance: float = direction * 85.0 * dt
	var steps: int = maxi(1, int(ceil(absf(distance))))
	for i in range(steps):
		var p: Vector2 = u.pos + Vector2(distance/steps,0)
		if not blocked(p): u.pos = p
		elif u.grounded:
			for rise in range(1,5):
				if not blocked(p-Vector2(0,rise)):
					u.pos = p-Vector2(0,rise)
					break
func jump() -> void:
	if state == "aim" and (units[active].grounded or units[active].grace > 0) and units[active].hp > 0:
		units[active].grace = 0
		units[active].vel = Vector2(units[active].face * 50.0,-245)
		units[active].grounded = false
func move_unit(u: Dictionary, dt: float) -> void:
	if u.hp <= 0: return
	var velocity: Vector2 = u.vel
	velocity.y += 470.0 * dt
	var delta: Vector2 = velocity * dt
	var steps: int = maxi(1,int(ceil(delta.length()/2.0)))
	u.grounded = false
	for i in range(steps):
		var px: Vector2 = u.pos + Vector2(delta.x / steps,0)
		if not blocked(px): u.pos = px
		else: velocity.x = 0
		var py: Vector2 = u.pos + Vector2(0,delta.y / steps)
		if not blocked(py): u.pos = py
		else:
			if velocity.y > 0:
				u.grounded = true
				if velocity.y > 330: u.hp = maxi(0, u.hp-int((velocity.y-330)*0.16))
			velocity.y = 0
	u.grace = 0.14 if u.grounded else maxf(0,u.grace-dt)
	if u.grounded: velocity.x = move_toward(velocity.x,0,500*dt)
	u.vel = velocity
	if u.pos.y >= WATER or u.pos.x < -25 or u.pos.x > 1305: u.hp = 0
func fire(weapon: String, angle: float, power: float, fuse: float) -> void:
	if state != "aim" or units[active].hp <= 0: return
	var u: Dictionary = units[active]
	var direction := Vector2(cos(deg_to_rad(angle))*u.face,-sin(deg_to_rad(angle)))
	var speed: float = lerpf(160,640,clampf(power,0,1))
	projectiles.append({"pos":u.pos + direction*20, "vel":direction*speed, "weapon":weapon, "fuse":fuse, "age":0.0, "bounces":0, "owner":active, "trail":[]})
	state = "settling"
	settled_time = 0
func explode(p: Vector2, radius: float) -> void:
	terrain.carve(p, radius * 0.72)
	effects.append({"pos":p,"radius":radius,"life":0.6})
	for u in units:
		if u.hp <= 0: continue
		var distance: float = u.pos.distance_to(p)
		if distance < radius:
			var strength: float = 1.0 - distance/radius
			u.hp = maxi(0,u.hp-int(ceil(65*strength)))
			var away: Vector2 = (u.pos-p).normalized()
			u.vel += away*(220*strength) + Vector2(0,-130*strength)
			u.grounded = false
func projectile_step(p: Dictionary, dt: float) -> bool:
	p.age += dt
	p.fuse -= dt
	p.vel.y += 330*dt
	if p.weapon=="bazooka": p.vel.x += wind*dt
	var delta: Vector2 = p.vel*dt
	var steps: int = maxi(1,int(ceil(delta.length()/2)))
	for i in range(steps):
		var next: Vector2 = p.pos + delta/steps
		var hit: bool = terrain.solid(next)
		if p.weapon=="bazooka":
			for idx in range(units.size()):
				if units[idx].hp>0 and (idx!=p.owner or p.age>0.3) and units[idx].pos.distance_to(next)<12: hit=true
		if hit:
			if p.weapon=="bazooka":
				explode(next,76)
				return true
			var normal := Vector2.ZERO
			for offset in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				if not terrain.solid(next+offset*4): normal += offset
			if normal.length()<0.1: normal = -p.vel.normalized()
			p.vel = p.vel.bounce(normal.normalized()) * 0.58
			p.bounces += 1
			break
		p.pos = next
	if p.weapon=="grenade" and p.fuse<=0:
		explode(p.pos,85)
		return true
	p.trail.append(p.pos)
	if p.trail.size()>28: p.trail.pop_front()
	return p.pos.y>WATER or p.pos.x < -200 or p.pos.x>1480 or p.age>14
func next_turn() -> void:
	var living: Array[int] = []
	for team in range(teams.size()):
		for u in units:
			if u.team==team and u.hp>0:
				living.append(team)
				break
	if living.size()<=1:
		state="over"
		winner="Draw" if living.is_empty() else str(teams[living[0]].name)+" wins"
		return
	last_team = (last_team+1)%teams.size()
	var candidates: Array[int] = []
	for idx in range(units.size()):
		if units[idx].team==last_team and units[idx].hp>0: candidates.append(idx)
	active = candidates[member_cursor[last_team]%candidates.size()]
	member_cursor[last_team] += 1
	state="aim"
	turn_time=40.0
	round_number += 1
	wind = sin(round_number*2.37)*32.0
func tick(dt: float) -> void:
	if state=="over": return
	for u in units: move_unit(u,dt)
	for idx in range(projectiles.size()-1,-1,-1):
		if projectile_step(projectiles[idx],dt): projectiles.remove_at(idx)
	for idx in range(effects.size()-1,-1,-1):
		effects[idx].life -= dt
		if effects[idx].life<=0: effects.remove_at(idx)
	if state=="aim":
		turn_time -= dt
		if turn_time<=0 or units[active].hp<=0:
			state="settling"
			settled_time=0
	if state=="settling":
		var calm: bool = projectiles.is_empty()
		for u in units:
			if u.hp>0 and (not u.grounded or u.vel.length()>2): calm=false
		settled_time = settled_time+dt if calm else 0.0
		if settled_time>=0.85: next_turn()
