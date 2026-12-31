@tool
extends RefCounted
## Perfil único usado pela malha, navegação, pesca e prévia do editor.

const WorldLayout := preload("res://scripts/world_layout.gd")
const OasisLandscape := preload("res://scripts/oasis_landscape.gd")

static func height(x: float, z: float) -> float:
	var local := WorldLayout.world_to_lake(Vector2(x, z))
	var lx := local.x
	var lz := local.y
	# Planalto leste do acampamento (x >= 4.2) -> encosta suave até o leito médio (-2.35m)
	var bank_t := clampf((x - 1.5) / 3.4, 0.0, 1.0)
	var shore := smoothstep(0.0, 1.0, bank_t)
	var h := lerpf(-2.35, 1.32, shore)

	# Fossa profunda oeste (profundidade ~4.8m - 5.1m) + poço do Golem (~4.5m)
	var abyss := exp(-pow((lx + 25.5) / 6.8, 2.0) - pow((lz + 1.5) / 10.5, 2.0))
	var golem_pool := exp(-pow((lx + 18.8) / 4.2, 2.0) - pow((lz + 15.8) / 4.2, 2.0))
	var central_trough := exp(-pow((lx + 11.5) / 5.5, 2.0) - pow((lz + 2.0) / 8.5, 2.0))
	h -= abyss * 2.55 + golem_pool * 2.20 + central_trough * 0.95

	# Banco raso perto do pilar leste (-4.4, 0.2) e elevação ao redor da Ilhota Lunar (-19.5, 2.6)
	var shoal := exp(-pow((lx + 4.4) / 3.0, 2.0) - pow((lz - 0.2) / 3.5, 2.0))
	var islet_shelf := exp(-pow((x + 43.0) / 4.0, 2.0) - pow((z + 22.0) / 4.0, 2.0))
	var rapids_shelf := exp(-pow((lx + 6.5) / 5.5, 2.0) - pow((lz + 14.5) / 4.5, 2.0))
	h += shoal * 1.30 + islet_shelf * 2.15 + rapids_shelf * 1.15

	# Micro-relevo orgânico fora e dentro d'água
	h += sin(x * 0.38 + z * 0.25) * 0.09 + cos(x * 0.72 - z * 0.61) * 0.04
	var camp_h := 1.32 + sin(x * 0.25 + z * 0.3) * 0.04
	h = lerpf(h, camp_h, smoothstep(4.4, 6.0, x))
	h = OasisLandscape.bed_shelves(x, z, h)
	return clampf(OasisLandscape.shore_height(x, z, h) + WorldLayout.distant_relief(x, z), -5.4, 5.0)
