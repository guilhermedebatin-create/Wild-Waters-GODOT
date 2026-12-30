extends RefCounted
class_name WatercolorTex

# Gera texturas seamless de papel prensado a frio e lavagem úmida em C++ (FastNoiseLite) em < 15ms.

static func create_paper_texture(size := 256) -> ImageTexture:
	var fn := FastNoiseLite.new()
	fn.seed = 4021
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 4
	fn.frequency = 0.085
	var img := fn.get_seamless_image(size, size)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func create_wash_texture(size := 256) -> ImageTexture:
	var fn := FastNoiseLite.new()
	fn.seed = 8837
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.fractal_octaves = 5
	fn.frequency = 0.022
	var img := fn.get_seamless_image(size, size)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
