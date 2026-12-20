class_name VfxTextures
extends RefCounted

## Procedural VFX texture cache (soft glow, elongated spark, wispy smoke, 4-point starburst).
## Ensures ZERO reliance on Godot's default white circle texture while staying 100% WebGL-safe.

static var _soft_glow: Texture2D = null
static var _spark: Texture2D = null
static var _smoke: Texture2D = null
static var _starburst: Texture2D = null
static var _dissolve_noise: Texture2D = null


static func get_soft_glow() -> Texture2D:
	if _soft_glow != null:
		return _soft_glow
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.add_point(0.28, Color(1.0, 1.0, 1.0, 0.72))
	grad.add_point(0.62, Color(1.0, 1.0, 1.0, 0.18))
	grad.set_color(grad.get_point_count() - 1, Color(1.0, 1.0, 1.0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 128
	gt.height = 128
	_soft_glow = gt
	return _soft_glow


static func get_spark() -> Texture2D:
	if _spark != null:
		return _spark
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(64):
			var nx: float = (float(x) / 63.0) * 2.0 - 1.0
			var ny: float = (float(y) / 15.0) * 2.0 - 1.0
			# Sharp diamond needle spark streak
			var ax: float = 1.0 - absf(nx)
			var ay: float = 1.0 - absf(ny)
			var v: float = pow(clampf(ax, 0.0, 1.0), 1.35) * pow(clampf(ay, 0.0, 1.0), 2.1)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(v * 1.4, 0.0, 1.0)))
	_spark = ImageTexture.create_from_image(img)
	return _spark


static func get_smoke() -> Texture2D:
	if _smoke != null:
		return _smoke
	var size: int = 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 4207
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) / float(size - 1)) * 2.0 - 1.0
			var dy: float = (float(y) / float(size - 1)) * 2.0 - 1.0
			var r: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - r, 0.0, 1.0)
			falloff = falloff * falloff
			var n: float = clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.55, 0.0, 1.0)
			var a: float = falloff * n
			img.set_pixel(x, y, Color(0.92, 0.92, 0.96, a))
	_smoke = ImageTexture.create_from_image(img)
	return _smoke


static func get_starburst() -> Texture2D:
	if _starburst != null:
		return _starburst
	var size: int = 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) / float(size - 1)) * 2.0 - 1.0
			var dy: float = (float(y) / float(size - 1)) * 2.0 - 1.0
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = pow(clampf(1.0 - r * 1.4, 0.0, 1.0), 2.4)
			# Crisp 4-point cross flare + subtle diagonal rays
			var spike_h: float = pow(clampf(1.0 - absf(dy) * 7.5, 0.0, 1.0), 2.0) * pow(clampf(1.0 - absf(dx), 0.0, 1.0), 1.4)
			var spike_v: float = pow(clampf(1.0 - absf(dx) * 7.5, 0.0, 1.0), 2.0) * pow(clampf(1.0 - absf(dy), 0.0, 1.0), 1.4)
			var rx: float = (dx + dy) * 0.7071
			var ry: float = (dx - dy) * 0.7071
			var diag: float = (pow(clampf(1.0 - absf(ry) * 10.0, 0.0, 1.0), 2.0) * pow(clampf(1.0 - absf(rx) * 1.4, 0.0, 1.0), 1.6)
				+ pow(clampf(1.0 - absf(rx) * 10.0, 0.0, 1.0), 2.0) * pow(clampf(1.0 - absf(ry) * 1.4, 0.0, 1.0), 1.6)) * 0.55
			var a: float = clampf(core + spike_h + spike_v + diag, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_starburst = ImageTexture.create_from_image(img)
	return _starburst


static func get_dissolve_noise() -> Texture2D:
	if _dissolve_noise != null:
		return _dissolve_noise
	var nt := NoiseTexture2D.new()
	nt.width = 128
	nt.height = 128
	var fn := FastNoiseLite.new()
	fn.seed = 1337
	fn.frequency = 0.06
	fn.fractal_octaves = 3
	nt.noise = fn
	_dissolve_noise = nt
	return _dissolve_noise
