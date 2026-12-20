class_name TextureGenerator
extends RefCounted

static var _cache: Dictionary = {}


static func get_rock_textures() -> Dictionary:
	return _get_or_build("rock", _build_rock_textures)


static func get_bark_textures() -> Dictionary:
	return _get_or_build("bark", _build_bark_textures)


static func get_foliage_textures() -> Dictionary:
	return _get_or_build("foliage", _build_foliage_textures)


static func get_cloth_textures() -> Dictionary:
	return _get_or_build("cloth", _build_cloth_textures)


static func get_leather_textures() -> Dictionary:
	return _get_or_build("leather", _build_leather_textures)


static func get_fur_normal() -> ImageTexture:
	var data := _get_or_build("fur", _build_fur_textures)
	return data["normal"]


static func _get_or_build(key: String, builder: Callable) -> Dictionary:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


static func _make_normal_from_height(height_img: Image, strength: float) -> ImageTexture:
	var normal_img := height_img.duplicate() as Image
	normal_img.bump_map_to_normal_map(strength)
	return ImageTexture.create_from_image(normal_img)


static func _make_albedo_from_noise(height_img: Image, dark_col: Color, light_col: Color, contrast: float = 1.0) -> ImageTexture:
	var w := height_img.get_width()
	var h := height_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var v := height_img.get_pixel(x, y).r
			var t := clampf((v - 0.5) * contrast + 0.5, 0.0, 1.0)
			out.set_pixel(x, y, dark_col.lerp(light_col, t))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


static func _build_rock_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 1041
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 0.032
	var img := n.get_seamless_image(256, 256)
	var albedo := _make_albedo_from_noise(img, Color(0.56, 0.55, 0.54), Color(1.0, 0.99, 0.96), 1.35)
	var normal := _make_normal_from_height(img, 3.2)
	return {"albedo": albedo, "normal": normal}


static func _build_bark_textures() -> Dictionary:
	var size := 256
	var n := FastNoiseLite.new()
	n.seed = 2089
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.frequency = 0.055
	var base := n.get_seamless_image(size, size)

	# Elongate noise vertically into authentic furrowed tree bark ridges
	var bark := Image.create(size, size, false, Image.FORMAT_L8)
	for y in range(size):
		for x in range(size):
			var sample_y := int(y / 3.0) % size
			var v := base.get_pixel(x, sample_y).r
			var furrow := sin(float(x) * 0.42 + v * 5.2) * 0.5 + 0.5
			var h_val := clampf(v * 0.52 + furrow * 0.48, 0.0, 1.0)
			bark.set_pixel(x, y, Color(h_val, h_val, h_val))

	var albedo := _make_albedo_from_noise(bark, Color(0.54, 0.48, 0.42), Color(1.0, 0.96, 0.92), 1.4)
	var normal := _make_normal_from_height(bark, 4.2)
	return {"albedo": albedo, "normal": normal}


static func _build_foliage_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 3191
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	n.frequency = 0.095
	var img := n.get_seamless_image(256, 256)
	var albedo := _make_albedo_from_noise(img, Color(0.68, 0.72, 0.64), Color(1.0, 1.0, 0.96), 1.25)
	var normal := _make_normal_from_height(img, 2.4)
	return {"albedo": albedo, "normal": normal}


static func _build_cloth_textures() -> Dictionary:
	var size := 128
	var weave := Image.create(size, size, false, Image.FORMAT_L8)
	for y in range(size):
		for x in range(size):
			var warp := sin(float(x) * 1.57079) * 0.5 + 0.5
			var weft := sin(float(y) * 1.57079) * 0.5 + 0.5
			var checker := ((x >> 1) + (y >> 1)) & 1
			var v := (warp * 0.65 + weft * 0.35) if checker == 0 else (weft * 0.65 + warp * 0.35)
			v = clampf(0.28 + v * 0.58, 0.0, 1.0)
			weave.set_pixel(x, y, Color(v, v, v))

	var albedo := _make_albedo_from_noise(weave, Color(0.84, 0.84, 0.84), Color(1.0, 1.0, 1.0), 1.1)
	var normal := _make_normal_from_height(weave, 1.8)
	return {"albedo": albedo, "normal": normal}


static func _build_leather_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 4451
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	n.frequency = 0.14
	var img := n.get_seamless_image(128, 128)
	var albedo := _make_albedo_from_noise(img, Color(0.76, 0.72, 0.68), Color(1.0, 0.98, 0.94), 1.2)
	var normal := _make_normal_from_height(img, 2.2)
	return {"albedo": albedo, "normal": normal}


static func _build_fur_textures() -> Dictionary:
	var size := 128
	var n := FastNoiseLite.new()
	n.seed = 5563
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	n.frequency = 0.16
	var base := n.get_seamless_image(size, size)

	var fur := Image.create(size, size, false, Image.FORMAT_L8)
	for y in range(size):
		for x in range(size):
			var sy := int(y / 2.2) % size
			var v := base.get_pixel(x, sy).r
			fur.set_pixel(x, y, Color(v, v, v))

	var normal := _make_normal_from_height(fur, 1.8)
	return {"normal": normal}
