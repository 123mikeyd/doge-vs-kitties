extends RefCounted
const WIDTH: int = 1280
const HEIGHT: int = 800
var image: Image
var revision: int = 0
const GENERATOR_VERSION: int = 1
var heights := PackedInt32Array()
var map_seed: int = 0
var biome: int = 0
var materials := PackedByteArray()
const BIOMES = ["Grass / soil", "Desert / sandstone", "Snow / ice", "Volcanic / basalt"]
const TOP_COLORS = [Color("b1d67b"), Color("efd08a"), Color("eef4ef"), Color("bd9183")]
const DEEP_COLORS = [Color("986f54"), Color("bd8853"), Color("6f9da8"), Color("66586b")]
func material_at(p: Vector2) -> int:
	var x: int = int(floor(p.x))
	var y: int = int(floor(p.y))
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT: return 0
	return materials[y*WIDTH+x]
func index_materials(seeded: bool) -> void:
	materials.resize(WIDTH*HEIGHT)
	materials.fill(0)
	for x in range(WIDTH):
		for y in range(HEIGHT):
			if image.get_pixel(x,y).a < 0.5: continue
			var top_layer: bool = y < surface(x)+18
			materials[y*WIDTH+x] = (1+biome*2 if top_layer else 2+biome*2) if seeded else 1
			if seeded:
				var c: Color = TOP_COLORS[biome] if top_layer else DEEP_COLORS[biome]
				if not top_layer and (y % 37 < 2 or (x*13+y*7)%101<4): c = c.lightened(0.09)
				image.set_pixel(x,y,c)
func resistance(id: int) -> float:
	return 1.0 if id % 2 == 1 or id == 0 else [1.08,1.12,1.10,1.16][int(id/2)-1]
func build_seeded(seed_value: int, biome_value: int = 0) -> void:
	map_seed = seed_value
	biome = clampi(biome_value, 0, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = rng.randf_range(-PI, PI)
	var phase2: float = rng.randf_range(-PI, PI)
	var amplitude: float = rng.randf_range(25, 55)
	heights.resize(WIDTH)
	for x in range(WIDTH):
		heights[x] = int(449 + sin(x * 0.008 + phase) * amplitude + cos(x * 0.017 + phase2) * 17)
	# Wide deterministic landing pads, with smooth approaches; no retry RNG.
	for center in [210,360,505,1060,915,770]:
		var top: int = heights[center]
		for x in range(center-40,center+41):
			heights[x] = int(lerpf(top, heights[x], clampf((absf(x-center)-24)/16.0,0,1)))
	image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	for x in range(85,1195):
		for y in range(heights[x],735):
			if y > 660 + minf(x-85,1195-x)*0.7: continue
			image.set_pixel(x,y,Color("b1d67b") if y < heights[x]+7 else Color("986f54"))
	var tunnel_y: int = rng.randi_range(566,589)
	var tunnel_start: int = rng.randi_range(420,540)
	for x in range(tunnel_start,1196):
		var cy: int = tunnel_y + int(sin((x-tunnel_start)*0.009)*7)
		for y in range(cy-24,cy+25):
			if x > tunnel_start+24 or Vector2(x-tunnel_start-24,y-cy).length()<24:
				image.set_pixel(x,y,Color.TRANSPARENT)
	index_materials(true)
	revision += 1
# v2 landscape generator; build_seeded above is the untouched v002/gen1 path.
const LANDSCAPES = ["Rolling Island", "Twin Peaks", "Legacy v002", "Authored original", "Noise Island"]
const LANDSCAPE_VERSION: int = 2
var island_left: int = 85
var island_right: int = 1195
func build_landscape(seed_value: int, biome_value: int, landscape: int) -> void:
	map_seed = seed_value
	biome = clampi(biome_value,0,3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	island_left = rng.randi_range(75,130)
	island_right = rng.randi_range(1150,1210)
	var width: float = island_right-island_left
	var knots: Array[Vector2] = []
	if landscape==1:
		knots = [Vector2(0,rng.randf_range(510,550)), Vector2(rng.randf_range(0.23,0.27),rng.randf_range(320,365)), Vector2(rng.randf_range(0.49,0.51),rng.randf_range(485,525)), Vector2(rng.randf_range(0.73,0.77),rng.randf_range(320,365)), Vector2(1,rng.randf_range(510,550))]
	else:
		# A broad asymmetric crown, low shoulder and long rolling approaches.
		var crown: float = rng.randf_range(0.35,0.65)
		knots = [Vector2(0,rng.randf_range(510,550)), Vector2(crown,rng.randf_range(325,390)), Vector2(1,rng.randf_range(485,550))]
	heights.resize(WIDTH)
	var segment: int = 0
	for x in range(WIDTH):
		var t: float = clampf((x-island_left)/width,0,1)
		while segment<knots.size()-2 and t>knots[segment+1].x: segment+=1
		var a: Vector2 = knots[segment]
		var b: Vector2 = knots[segment+1]
		var u: float = clampf((t-a.x)/(b.x-a.x),0,1)
		heights[x] = roundi(lerpf(a.y,b.y,u*u*(3-2*u)))
	image = Image.create(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8)
	for x in range(island_left,island_right):
		for y in range(heights[x],735):
			if y>660+minf(x-island_left,island_right-x)*0.7: continue
			image.set_pixel(x,y,TOP_COLORS[biome])
	# One broad side-entry tunnel, not a cave network; direction/depth/length vary.
	var from_left: bool = rng.randi_range(0,1)==0
	var tunnel_y: int = rng.randi_range(602,630)
	var tunnel_length: int = rng.randi_range(330,620)
	var opening: int = island_left if from_left else island_right-1
	var sign_x: int = 1 if from_left else -1
	for step in range(tunnel_length):
		var x: int = opening+step*sign_x
		var half_height: int = mini(25,roundi(sqrt(maxf(0,625-pow(maxi(0,step-(tunnel_length-26)),2)))))
		for y in range(tunnel_y-half_height,tunnel_y+half_height+1): image.set_pixel(x,y,Color.TRANSPARENT)
	index_materials(true)
	revision+=1
const DENSITY_VERSION := "density-v005 / spawn-v006.1"
func build_density(value: int, palette: int) -> void:
	var generator = preload("res://density.gd").new()
	generator.generate(value)
	map_seed=value
	biome=clampi(palette,0,3)
	image=generator.terrain_image(biome)
	heights.clear()
	materials.resize(WIDTH*HEIGHT)
	materials.fill(0)
	# Per-column contiguous solid-run depth, not a heightfield fill.
	for x in range(WIDTH):
		var depth := 0
		for y in range(HEIGHT):
			if not solid(Vector2(x,y)):
				depth=0
				continue
			materials[y*WIDTH+x]=1+biome*2 if depth<18 else 2+biome*2
			depth+=1
	revision+=1
func density_sites() -> Array[Vector2]:
	var sites: Array[Vector2] = []
	for x in range(100,1180,8):
		var y := 650
		for dx in range(-10,11,2):
			var top := 180
			while top<650 and not solid(Vector2(x+dx,top)): top+=1
			y=mini(y,top)
		if y>=650: continue
		var good := true
		# Conservative upper-surface sites: open sky, wide support, deep land.
		for dx in range(-10,11,2):
			for dy in range(-60,-1,4):
				if solid(Vector2(x+dx,y+dy)): good=false
			for dy in [24,32,40,48]:
				if not solid(Vector2(x+dx,y+dy)): good=false
		if good: sites.append(Vector2(x,y-14))
	return sites
func spawn_x(index: int) -> float:
	return roundf(lerpf(island_left,island_right,[0.12,0.28,0.42,0.88,0.72,0.58][index]))
func spawn_y(x: int) -> float:
	var top: int = HEIGHT
	for sample in range(x-10,x+11): top=mini(top,surface(sample))
	return top-14
func surface(x: int) -> int:
	if not heights.is_empty(): return heights[clampi(x,0,WIDTH-1)]
	return int(460.0 + sin(float(x) * 0.009) * 43.0 + cos(float(x) * 0.021) * 14.0)
func build() -> void:
	heights.clear()
	biome = 0
	image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	for x in range(85, 1195):
		var top: int = surface(x)
		for y in range(top, 735):
			var edge: float = minf(float(x - 85), float(1195 - x))
			if y > 660 + edge * 0.7: continue
			var color := Color("986f54")
			if y < top + 7: color = Color("b1d67b")
			elif y < top + 19: color = Color("597b58")
			elif (x * 13 + y * 7) % 101 < 4: color = Color("b68b67")
			elif y % 38 < 2: color = Color("89634f")
			image.set_pixel(x, y, color)
	# A broad walkable tunnel beneath a surviving roof; open on right.
	for x in range(500, 1196):
		for y in range(556, 616):
			if x > 560 or Vector2(x - 560, y - 586).length() < 30:
				image.set_pixel(x, y, Color.TRANSPARENT)
	index_materials(false)
	revision += 1
func solid(p: Vector2) -> bool:
	var x: int = int(floor(p.x))
	var y: int = int(floor(p.y))
	return x >= 0 and x < WIDTH and y >= 0 and y < HEIGHT and image.get_pixel(x, y).a > 0.5
func carve(p: Vector2, radius: float) -> void:
	for y in range(maxi(0, int(p.y-radius)), mini(HEIGHT, int(p.y+radius)+1)):
		for x in range(maxi(0, int(p.x-radius)), mini(WIDTH, int(p.x+radius)+1)):
			var effective: float = radius / resistance(materials[y*WIDTH+x])
			if Vector2(x,y).distance_squared_to(p) <= effective*effective:
				image.set_pixel(x,y,Color.TRANSPARENT)
				materials[y*WIDTH+x] = 0
	revision += 1
