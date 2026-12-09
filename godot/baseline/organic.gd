extends RefCounted
# Original bounded constructive generator. No gameplay or spawn claims.
const VERSION := "organic-0.4.0"
const W := 640
const H := 400
const WIDTH := 1280
const HEIGHT := 800
const WATER := 721
var mask := PackedByteArray()
var map_seed: int
var recipe: int
var lobes: Array[Vector4] = []
var cuts: Array[Vector4] = []
func ellipse(p: Vector2, e: Vector4) -> float:
	return ((p-Vector2(e.x,e.y))/Vector2(e.z,e.w)).length()-1.0
func generate(value: int) -> void:
	map_seed = value
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	var noise := FastNoiseLite.new()
	noise.seed = value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 2
	noise.fractal_gain = 0.25
	mask.resize(W*H)
	mask.fill(0)
	lobes.clear()
	cuts.clear()
	recipe = rng.randi_range(0,3)
	var count: int = rng.randi_range(3,5)
	var left: float = rng.randf_range(110,155)
	var right: float = rng.randf_range(490,535)
	lobes.append(Vector4(320,rng.randf_range(303,320),rng.randf_range(241,270),rng.randf_range(48,66)))
	for i in range(count):
		var x: float = lerpf(left,right,float(i)/(count-1)) + rng.randf_range(-18,18)
		var y: float = rng.randf_range(207,282)
		lobes.append(Vector4(x,y,rng.randf_range(70,108),rng.randf_range(74,112)))
	if recipe == 0 or recipe == 2:
		# Open underside arch; broad feet are retained by the connected-component gate.
		cuts.append(Vector4(rng.randf_range(245,390),370,rng.randf_range(90,132),rng.randf_range(93,132)))
	if recipe == 1 or recipe == 2:
		cuts.append(Vector4(92,rng.randf_range(268,295),rng.randf_range(132,190),rng.randf_range(30,42)))
	if recipe == 3:
		cuts.append(Vector4(545,rng.randf_range(264,297),rng.randf_range(150,210),rng.randf_range(36,52)))
		cuts.append(Vector4(rng.randf_range(200,275),378,rng.randf_range(64,87),rng.randf_range(65,87)))
	for y in range(70,376):
		for x in range(25,615):
			var p := Vector2(x,y)
			var d: float = 1000.0
			for e in lobes:
				var next: float = ellipse(p,e)*minf(e.z,e.w)
				# Smooth union rounds seams without fine noisy projections.
				var h: float = maxf(14.0-absf(d-next),0.0)/14.0
				d = minf(d,next)-h*h*3.5
			if d + noise.get_noise_2d(x,y)*7.0 > 0: continue
			var removed := false
			for e in cuts:
				if ellipse(p,e)*minf(e.z,e.w) + noise.get_noise_2d(x+500,y)*3.0 < 0:
					removed = true
					break
			if not removed: mask[y*W+x]=1
	regularize()
	cleanup()

func morph(value: int, radius: int) -> void:
	# Two-pass Manhattan distance transform: bounded O(W*H), no unbounded retries.
	var distance := PackedInt32Array()
	distance.resize(W*H)
	for i in range(mask.size()): distance[i]=0 if mask[i]==value else 10000
	for y in range(H):
		for x in range(W):
			var i: int=y*W+x
			if x>0: distance[i]=mini(distance[i],distance[i-1]+1)
			if y>0: distance[i]=mini(distance[i],distance[i-W]+1)
	for y in range(H-1,-1,-1):
		for x in range(W-1,-1,-1):
			var i: int=y*W+x
			if x<W-1: distance[i]=mini(distance[i],distance[i+1]+1)
			if y<H-1: distance[i]=mini(distance[i],distance[i+W]+1)
	for i in range(mask.size()):
		if distance[i]<=radius: mask[i]=value

func regularize() -> void:
	morph(0,5)
	morph(1,5)
	morph(1,8)
	morph(0,8)

func component(start: int, value: int, seen: PackedByteArray) -> PackedInt32Array:
	var queue := PackedInt32Array([start])
	seen[start]=1
	var head := 0
	while head<queue.size():
		var i: int = queue[head]
		head+=1
		for j in [i-1,i+1,i-W,i+W]:
			if j<0 or j>=W*H or (absi(j-i)==1 and int(j/W)!=int(i/W)): continue
			if seen[j]==0 and mask[j]==value:
				seen[j]=1
				queue.append(j)
	return queue

func cleanup() -> void:
	var seen := PackedByteArray()
	seen.resize(W*H)
	var largest := PackedInt32Array()
	for i in range(mask.size()):
		if mask[i]==1 and seen[i]==0:
			var group := component(i,1,seen)
			if group.size()>largest.size(): largest=group
	mask.fill(0)
	for i in largest: mask[i]=1
	# Every remaining air cell must connect to the exterior, not an enclosed pocket.
	seen.fill(0)
	component(0,0,seen)
	for i in range(mask.size()):
		if mask[i]==0 and seen[i]==0: mask[i]=1

func solid(p: Vector2) -> bool:
	if p.x<0 or p.y<0 or p.x>=WIDTH or p.y>=HEIGHT: return false
	return mask[int(p.y/2)*W+int(p.x/2)]==1

const PALETTES = [
	[Color("9dd678"),Color("496955"),Color("b58964"),Color("75544b")],
	[Color("f4d79a"),Color("ba8651"),Color("cb9b69"),Color("8c5c50")],
	[Color("ecf5ef"),Color("7fb7bb"),Color("84a5b7"),Color("526a8d")],
	[Color("d8a48c"),Color("69566e"),Color("817085"),Color("4f475f")]]
func terrain_image(biome: int) -> Image:
	var image := Image.create(W,H,false,Image.FORMAT_RGBA8)
	var palette: Array = PALETTES[clampi(biome,0,3)]
	for y in range(H):
		for x in range(W):
			if mask[y*W+x]==0: continue
			var depth := 0
			for above in range(1,10):
				if y-above<0 or mask[(y-above)*W+x]==0: break
				depth+=1
			var color: Color
			if depth<3: color=palette[0]
			elif depth<7: color=palette[1]
			else:
				var band: float = (sin(y*0.115+sin(x*0.012)*1.7)+1.0)*0.5
				color=palette[2].lerp(palette[3],0.25+band*0.35)
				if (x*17+y*31)%113<2: color=color.lightened(0.07)
			image.set_pixel(x,y,color)
	image.resize(WIDTH,HEIGHT,Image.INTERPOLATE_NEAREST)
	return image
