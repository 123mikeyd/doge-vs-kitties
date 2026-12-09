extends "res://baseline/organic.gd"
# True 2D scalar density, not an outline displacement or heightfield.
func generate(value: int) -> void:
	map_seed=value
	var field := FastNoiseLite.new()
	# Decorrelate signed boundary seeds before FastNoiseLite's internal folding.
	field.seed=value if value>=0 and value<1073741824 else (str(value)+":density-v005").sha256_text().substr(0,8).hex_to_int() & 0x7fffffff
	field.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.frequency=0.010
	field.fractal_type=FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves=2
	field.fractal_gain=0.22
	mask.resize(W*H)
	mask.fill(0)
	for y in range(65,386):
		for x in range(25,615):
			var ground := (float(y)-240.0)/180.0
			var side := pow(absf(float(x)-320.0)/285.0,6)*1.4
			var bottom := maxf((float(y)-345.0)/40.0,0.0)*1.4
			var density := field.get_noise_2d(x,y)*1.4+ground-side-bottom
			if density> -0.12: mask[y*W+x]=1
	regularize()
	cleanup()
