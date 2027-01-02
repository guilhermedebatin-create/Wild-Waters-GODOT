extends RefCounted
class_name FilgaiaCatalog

const ARTESANAL := preload("res://scenes/rods/vara_artesanal.tscn")
const ESPORTIVA := preload("res://scenes/rods/vara_esportiva.tscn")

# Catálogo oficial de Wild Waters • Filgaia (portado de prototype/data.js)
# Contém 27 espécies, 4 varas, 7 iscas, artefato Bobina Voltaica e 4 técnicas.

static func get_rods() -> Array[Dictionary]:
	return [
		{
			"id": "bamboo",
			"name": "Vara Artesanal",
			"short": "Artesanal",
			"prefab": ARTESANAL,
			"price": 0,
			"artifact_slots": 0,
			"max_dist": 8.0,
			"tension_mult": 1.0,
			"reel_mult": 1.0,
			"tol": 0.14,
			"tint": Color(0.92, 0.76, 0.42),
			"desc": "Madeira flexível para pescar perto do píer."
		},
		{
			"id": "filgaia",
			"name": "Vara Esportiva Filgaia",
			"prefab": ESPORTIVA,
			"short": "Filgaia",
			"price": 240,
			"artifact_slots": 1,
			"max_dist": 11.5,
			"tension_mult": 0.85,
			"reel_mult": 1.15,
			"tol": 0.15,
			"tint": Color(0.45, 0.78, 0.95),
			"desc": "Haste mais firme, recolhimento 15% mais rápido e espaço para a Bobina Voltaica."
		},
		{
			"id": "steam",
			"prefab": ESPORTIVA,
			"name": "Vara Reforçada a Vapor",
			"short": "Vapor",
			"price": 650,
			"artifact_slots": 2,
			"max_dist": 16.0,
			"tension_mult": 0.72,
			"reel_mult": 1.30,
			"tol": 0.16,
			"tint": Color(0.95, 0.45, 0.25),
			"desc": "Alcança águas fundas e ruínas (16m) • 2 slots • -28% tensão."
		},
		{
			"id": "rune",
			"prefab": ESPORTIVA,
			"name": "Vara Ancestral das Runas",
			"short": "Runas",
			"price": 1650,
			"artifact_slots": 3,
			"max_dist": 22.0,
			"tension_mult": 0.58,
			"reel_mult": 1.45,
			"tol": 0.18,
			"tint": Color(0.22, 0.98, 0.92),
			"desc": "Relíquia de Filgaia (22m) • 3 slots • Alcança os lendários."
		},
	]

static func get_reels() -> Array[Dictionary]:
	return [
		{"id": "classic", "name": "Carretel clássico", "price": 0, "retrieve": 1.0, "drag": 1.0, "desc": "Resposta equilibrada."},
		{"id": "drag", "name": "Molinete de freio", "price": 280, "retrieve": 0.90, "drag": 0.78, "desc": "Recolhe devagar e reduz a tensão."},
		{"id": "speed", "name": "Molinete veloz", "price": 620, "retrieve": 1.18, "drag": 1.12, "desc": "Recolhe rápido, com maior tensão."},
		{"id": "ether", "name": "Molinete de éter", "price": 1200, "retrieve": 1.10, "drag": 0.88, "desc": "Recolhimento rápido com freio suave."},
	]

static func get_lures() -> Array[Dictionary]:
	return [
		{
			"id": "popper",
			"name": "Popper Flutuante",
			"short": "Popper",
			"zone": "Superfície",
			"price": 0,
			"min_y": -0.55,
			"max_y": 0.05,
			"bonus_styles": ["TWITCHING", "PULO_DUPLO"],
			"attract_mult": 1.08,
			"trait": "SURFACE_SPLASH",
			"trait_badge": "Superfície (0m - 0.6m)",
			"tint": Color(1.0, 0.42, 0.35),
			"desc": "Boia na superfície e espirra forte com Twitch (A/D) ou Pulo (W)."
		},
		{
			"id": "minnow",
			"name": "Minnow Meia-Água",
			"short": "Minnow",
			"zone": "Meia-Água",
			"price": 0,
			"min_y": -1.55,
			"max_y": -0.25,
			"bonus_styles": ["ONDA_TRIPLA", "TWITCHING"],
			"attract_mult": 1.05,
			"trait": "MID_SWIM",
			"trait_badge": "Meia-Água (0.3m - 1.6m)",
			"tint": Color(0.42, 0.92, 1.0),
			"desc": "Mergulha em arco na meia-água; ideal p/ Onda Tripla e Twitch."
		},
		{
			"id": "jigger",
			"name": "Jigger de Fundo",
			"short": "Jigger",
			"zone": "Fundo",
			"price": 320,
			"min_y": -3.20,
			"max_y": -0.95,
			"bonus_styles": ["QUEDA_FUNDO", "ONDA_TRIPLA"],
			"attract_mult": 1.12,
			"trait": "BOTTOM_HOP",
			"trait_badge": "Fundo (1.0m - 3.2m)",
			"tint": Color(1.0, 0.68, 0.25),
			"desc": "Afunda rápido até o leito p/ Bagre, Cascudo e Pirarucu."
		},
		{
			"id": "rune",
			"name": "Colher Rúnica Ancestral",
			"short": "Rúnica",
			"zone": "Todas",
			"price": 950,
			"min_y": -4.60,
			"max_y": 0.05,
			"bonus_styles": ["TWITCHING", "ONDA_TRIPLA", "PULO_DUPLO", "QUEDA_FUNDO"],
			"attract_mult": 1.25,
			"trait": "ALL_DEPTHS",
			"trait_badge": "Todas Profundidades",
			"tint": Color(0.25, 1.0, 0.92),
			"desc": "Relíquia luminosa que atrai qualquer espécie em toda profundidade."
		},
		{
			"id": "silk_veil",
			"name": "Isca Sutil de Seda",
			"short": "Seda",
			"zone": "Meia-Água / Fundo",
			"price": 460,
			"min_y": -3.00,
			"max_y": -0.50,
			"bonus_styles": ["ONDA_TRIPLA", "QUEDA_FUNDO"],
			"attract_mult": 1.15,
			"trait": "CALM_CAUTIOUS",
			"trait_badge": "Acalma Cautelosos",
			"tint": Color(0.92, 0.90, 1.0),
			"desc": "Fitas de seda translúcida que acalmam espécies cautelosas (-25% tensão)."
		},
		{
			"id": "bright_rapids",
			"name": "Isca Correnteza Brilhante",
			"short": "Correnteza",
			"zone": "Superfície / Meia-Água",
			"price": 540,
			"min_y": -1.50,
			"max_y": 0.05,
			"bonus_styles": ["TWITCHING", "PULO_DUPLO"],
			"attract_mult": 1.20,
			"trait": "TRIGGER_PREDATOR",
			"trait_badge": "Ataque Rápido",
			"tint": Color(0.42, 0.96, 1.0),
			"desc": "Lâmina prismática giratória que provoca ataque veloz de predadores."
		},
		{
			"id": "bronze_bell",
			"name": "Isca Sino de Bronze",
			"short": "Sino Bronze",
			"zone": "Fundo / Abismo",
			"price": 720,
			"min_y": -4.60,
			"max_y": -1.10,
			"bonus_styles": ["QUEDA_FUNDO", "ONDA_TRIPLA"],
			"attract_mult": 1.24,
			"trait": "DEEP_VIBRATION",
			"trait_badge": "Vibração Abissal",
			"tint": Color(0.95, 0.72, 0.30),
			"desc": "Ressonador de bronze antigo que atrai colossos e peixes abissais."
		},
	]

static func get_artifacts() -> Array[Dictionary]:
	return [
		{
			"id": "voltaic_coil",
			"name": "Bobina Voltaica",
			"short": "Choque",
			"price": 180,
			"cooldown": 14.0,
			"stun_dur": 3.5,
			"tension_drop": 28.0,
			"sinc_bonus": 16.0,
			"line_tint": Color(0.35, 0.98, 1.0),
			"desc": "Ative com [V] na batalha (requer Vara com slot >= 1): dispara choque na linha, atordoa o peixe por 3.5s e reduz tensão em 28%."
		}
	]

static func get_upgrades() -> Array[Dictionary]:
	return [
		{
			"key": "bucket",
			"name": "Balde Reforçado",
			"max": 4,
			"prices": [180, 420, 820, 1450],
			"caps": [5, 8, 12, 16, 20],
			"desc": "Aumenta o limite de peixes na sacola (5 -> 8 -> 12 -> 16 -> 20)."
		},
		{
			"key": "reel",
			"name": "Carretilha a Vapor",
			"max": 4,
			"prices": [220, 480, 920, 1600],
			"desc": "+15% velocidade de recolhimento na briga por nível."
		},
		{
			"key": "line",
			"name": "Linha Trançada Rúnica",
			"max": 4,
			"prices": [240, 540, 1020, 1750],
			"desc": "-12% tensão acumulada & +0.15s janela de reação por nível."
		},
		{
			"key": "lure",
			"name": "Isca Luminescente",
			"max": 3,
			"prices": [280, 640, 1200],
			"desc": "+32% raio de atração & velocidade de mordida por nível."
		},
		{
			"key": "value",
			"name": "Conservador Térmico",
			"max": 3,
			"prices": [260, 600, 1150],
			"desc": "+20% Gella na venda dos peixes por nível."
		},
		{
			"key": "sonar",
			"name": "Sonar de Filgaia",
			"max": 1,
			"prices": [2000],
			"desc": "Amplia o Radar Sonar para toda a bacia (34m) e destaca o cardume ideal."
		},
	]

static func get_ranks() -> Array[Dictionary]:
	return [
		{"lv": 1, "xp": 0,    "name": "Aprendiz do Cânion",   "short": "Aprendiz",    "coins": 0,   "perk": "Explore o cânion e acumule XP a cada captura."},
		{"lv": 2, "xp": 250,  "name": "Rastreador do Rio",    "short": "Rastreador",  "coins": 50,  "perk": "Sonar liberado + 10% raio de atração."},
		{"lv": 3, "xp": 700,  "name": "Caçador de Fronteira", "short": "Caçador",     "coins": 80,  "perk": "+10% valor de venda & -10% desconto na loja."},
		{"lv": 4, "xp": 1500, "name": "Mestre das Técnicas",  "short": "Tático",      "coins": 120, "perk": "+15% recolhimento & janela verde de ritmo +0.08s."},
		{"lv": 5, "xp": 2800, "name": "Guardião de Filgaia",  "short": "Guardião",    "coins": 180, "perk": "+20% chance de Troféu 👑 & Grande ★."},
		{"lv": 6, "xp": 4500, "name": "Lenda ARMS das Águas", "short": "Mestre ARMS", "coins": 300, "perk": "Patente Máxima: +25% recolhimento, +20% venda & -15% loja!"},
	]

static func get_story_contracts() -> Array[Dictionary]:
	return [
		{
			"id": "c1_canal", "cap": 1, "title": "Batismo no Cânion",
			"desc": "Capture 5 peixes quaisquer para calibrar o radar do ARK.",
			"target": 5, "reward": 110, "xp": 80,
			"ark_intro": "Sistemas calibrando! Traga 5 capturas desta bacia para calibrar meus sensores de cardume."
		},
		{
			"id": "c2_tecnica", "cap": 2, "title": "O Ritmo das Águas",
			"desc": "Pesque 4 Carpas de Latão Forjado ou Bagres-Cobre de Canal.",
			"target": 4, "reward": 180, "xp": 120,
			"ark_intro": "O canal central e o fundo rochoso guardam Carpas de Latão e Bagres-Cobre. Use iscas médias ou de fundo!"
		},
		{
			"id": "c3_noite", "cap": 3, "title": "Turno Noturno",
			"desc": "Descanse na Fogueira/Casa até a Noite e capture 4 peixes à Noite.",
			"target": 4, "reward": 220, "xp": 150,
			"ark_intro": "Mude o turno para Noite na Fogueira ou Casa ([T] também ajusta o relógio) e registre 4 capturas noturnas!"
		},
		{
			"id": "c4_grande", "cap": 4, "title": "Escamas de Campeão",
			"desc": "Capture 2 espécimes Grande ★ ou Troféu 👑.",
			"target": 2, "reward": 280, "xp": 190,
			"ark_intro": "Agora busque exemplares grandes (Grande ★ ou Troféu 👑)! Use as técnicas W/A/S/D no SINC verde."
		},
		{
			"id": "c5_golem", "cap": 5, "title": "Segredo da Cachoeira",
			"desc": "Navegue até a plataforma noroeste e acione a alavanca do Golem.",
			"target": 1, "reward": 360, "xp": 240,
			"ark_intro": "Há uma alavanca ancestral perto do canal noroeste. Acione-a de barco para despertar o Golem adormecido!"
		},
		{
			"id": "c6_guardiao", "cap": 6, "title": "Desafio das Profundezas",
			"desc": "Capture 2 espécies ÚNICAS ou LENDÁRIAS (ex.: Guardião Abissal, Lúcio de Meria).",
			"target": 2, "reward": 650, "xp": 400,
			"ark_intro": "Com o Golem desperto e iscas profundas, desafie 2 espécies ÚNICAS ou LENDÁRIAS do cânion!"
		},
		{
			"id": "c7_sonar", "cap": 7, "title": "Ressonância do Cânion",
			"desc": "Capture 1 Riscafio Solar (Amanhecer/Corredeira) e 1 Cascudo Campanário (Fundo).",
			"target": 2, "reward": 420, "xp": 280,
			"ark_intro": "Meu sonar detectou ecos antigos! Traga 1 Riscafio Solar e 1 Cascudo Campanário para calibrar o ressonador."
		},
		{
			"id": "c8_vidralume", "cap": 8, "title": "Reflexos da Cachoeira",
			"desc": "Capture 1 Lúcio de Vidralume nas águas centrais.",
			"target": 1, "reward": 520, "xp": 340,
			"ark_intro": "Sonar calibrado! Reflexos prismáticos brilham na bacia — capture 1 Lúcio de Vidralume!"
		},
		{
			"id": "c9_ambar", "cap": 9, "title": "Pistas do Cartógrafo",
			"desc": "Fale com Vesper no acampamento e capture 1 Coroa de Âmbar (Entardecer / Éter).",
			"target": 2, "reward": 680, "xp": 450,
			"ark_intro": "Converse com o cartógrafo Vesper no acampamento e capture a lendária Coroa de Âmbar no Entardecer ou Chuva de Éter!"
		},
	]

static func get_order_pool() -> Array[Dictionary]:
	return [
		{"id": "any_3",     "title": "Abastecer a Forja",      "desc": "Capture 3 peixes quaisquer",                         "target": 3, "reward": 65,  "xp": 55},
		{"id": "grade_big", "title": "Espécime de Qualidade",  "desc": "Capture 1 peixe Grande ★ ou Troféu 👑",              "target": 1, "reward": 95,  "xp": 70},
		{"id": "catfish_1", "title": "Peixe de Fundo",         "desc": "Capture 1 Bagre-Cobre de Canal",                     "target": 1, "reward": 110, "xp": 75},
		{"id": "carp_1",    "title": "Escamas de Latão",       "desc": "Capture 1 Carpa de Latão Forjado",                   "target": 1, "reward": 105, "xp": 70},
		{"id": "night_2",   "title": "Pesca Noturna",          "desc": "Capture 2 peixes durante a Noite",                   "target": 2, "reward": 130, "xp": 85},
		{"id": "imag_1",    "title": "Criatura de Filgaia",    "desc": "Capture 1 espécie ÚNICA ou LENDÁRIA",                "target": 1, "reward": 165, "xp": 100},
		{"id": "bass_2",    "title": "Predadores do Canal",    "desc": "Capture 2 Robalos-Ferro ou Dourados Áureos",         "target": 2, "reward": 120, "xp": 75},
	]

static func get_ark_materials() -> Array[Dictionary]:
	return [
		{"id": "coffee_beans",   "name": "Grãos Torrados de Filgaia", "price": 60,  "desc": "Grãos aromáticos. Cozinhe na Fogueira com Truta Cobre-Íris."},
		{"id": "frontier_herbs", "name": "Ervas da Fronteira",        "price": 110, "desc": "Temperos do deserto. Cozinhe na Fogueira com Bagre-Cobre de Canal."},
		{"id": "ether_salt",     "name": "Sal Cristalino de Éter",    "price": 220, "desc": "Cristal das ruínas. Cozinhe na Fogueira com Carpa de Latão Forjado."},
	]

static func get_campfire_recipes() -> Array[Dictionary]:
	return [
		{
			"id": "canyon_roast", "name": "Assado Aromático do Cânion",
			"fish_id": "trout", "fish_name": "Truta Cobre-Íris",
			"mat_id": "coffee_beans", "mat_name": "Grãos Torrados de Filgaia",
			"desc": "Amplia a janela de reação/SINC (+0.35s) até o próximo descanso."
		},
		{
			"id": "frontier_stew", "name": "Ensopado de Fronteira",
			"fish_id": "catfish", "fish_name": "Bagre-Cobre de Canal",
			"mat_id": "frontier_herbs", "mat_name": "Ervas da Fronteira",
			"desc": "-20% tensão da linha na batalha até o próximo descanso."
		},
		{
			"id": "ether_broth", "name": "Caldo Real de Éter",
			"fish_id": "carp", "fish_name": "Carpa de Latão Forjado",
			"mat_id": "ether_salt", "mat_name": "Sal Cristalino de Éter",
			"desc": "Atrai Únicos/Lendários com força máxima e invoca Chuva de Éter!"
		},
	]

static func get_bestiary_milestones() -> Array[Dictionary]:
	return [
		{"id": "sp_3",  "kind": "species",  "req": 3,  "title": "Catalogador",    "coins": 90,   "xp": 50},
		{"id": "sp_6",  "kind": "species",  "req": 6,  "title": "Ictiologista",   "coins": 180,  "xp": 95},
		{"id": "sp_9",  "kind": "species",  "req": 9,  "title": "Explorador",     "coins": 300,  "xp": 150},
		{"id": "sp_12", "kind": "species",  "req": 12, "title": "Enciclopédia",   "coins": 600,  "xp": 280},
		{"id": "sp_15", "kind": "species",  "req": 15, "title": "Mestre Filgaia", "coins": 900,  "xp": 400},
		{"id": "sp_21", "kind": "species",  "req": 21, "title": "Soberano ARMS",  "coins": 1500, "xp": 650},
		{"id": "tr_4",  "kind": "trophies", "req": 4,  "title": "4 Troféus 👑",   "coins": 260,  "xp": 140},
	]

static func get_techniques() -> Array[Dictionary]:
	return [
		{"key": "TWITCHING", "name": "Twitching", "short": "TWITCH", "keys": ["A", "D"], "mode": "ALT", "req_dirs": ["A", "D"], "combo": "A -> D (ou D -> A)", "desc": "Toques laterais rápidos"},
		{"key": "PULO_DUPLO", "name": "Pulo Duplo", "short": "PULO DUPLO", "keys": ["W", "W"], "mode": "EXACT", "req_dirs": ["W", "W"], "combo": "W -> W", "desc": "Salto na superfície"},
		{"key": "QUEDA_FUNDO", "name": "Queda Fundo", "short": "QUEDA FUNDO", "keys": ["S", "S"], "mode": "EXACT", "req_dirs": ["S", "S"], "combo": "S -> S", "desc": "Afundamento rápido"},
		{"key": "ONDA_TRIPLA", "name": "Onda Tripla", "short": "ONDA TRIPLA", "keys": ["A", "S", "D"], "mode": "EXACT", "req_dirs": ["A", "S", "D"], "combo": "A -> S -> D", "desc": "Cadência completa"},
	]

static func get_behavior_profile(sp: Dictionary) -> Dictionary:
	var sid: String = str(sp.get("id", ""))
	var stype: String = str(sp.get("type", "COMUM"))
	var profile: String = "NIBBLER"
	if stype == "LENDÁRIO" or sid in ["coroa_de_ambar", "rune_eel", "pirarucu", "ether_manta", "abyss_lantern", "automato_escamado"]:
		profile = "APEX"
	elif sid in ["riscafio", "trout", "bass", "dorado", "lucio_vidralume"]:
		profile = "AGGRESSIVE"
	elif sid in ["cascudo_campanario", "carp", "catfish", "raia_veu_cinzento", "sand_trout", "bronze_nautilus", "prisma_caverna", "carapaca_valvula"]:
		profile = "CAUTIOUS"

	if profile == "AGGRESSIVE":
		return {
			"profile": "AGGRESSIVE",
			"approach_mult": 1.48,
			"observe_min": 0.22,
			"observe_max": 0.48,
			"nibbles_min": 0,
			"nibbles_max": 1,
			"fake_min": 0,
			"fake_max": 0,
			"spook_early": "BACKOFF",
			"backoff_sec": 0.65,
		}
	elif profile == "CAUTIOUS":
		return {
			"profile": "CAUTIOUS",
			"approach_mult": 0.74,
			"observe_min": 1.05,
			"observe_max": 1.75,
			"nibbles_min": 1,
			"nibbles_max": 2,
			"fake_min": 1,
			"fake_max": 1,
			"spook_early": "FLEE",
			"backoff_sec": 1.15,
		}
	elif profile == "APEX":
		return {
			"profile": "APEX",
			"approach_mult": 0.94,
			"observe_min": 1.25,
			"observe_max": 2.15,
			"nibbles_min": 1,
			"nibbles_max": 2,
			"fake_min": 1,
			"fake_max": 2,
			"spook_early": "FLEE",
			"backoff_sec": 1.30,
		}
	return {
		"profile": "NIBBLER",
		"approach_mult": 1.05,
		"observe_min": 0.38,
		"observe_max": 0.72,
		"nibbles_min": 2,
		"nibbles_max": 3,
		"fake_min": 0,
		"fake_max": 1,
		"spook_early": "BACKOFF",
		"backoff_sec": 0.85,
	}

static func get_species() -> Array[Dictionary]:
	return [
		# 6 COMUNS
		{
			"id": "lambari", "name": "Lambari de Prata-Cânion", "type": "COMUM", "tier": "EASY",
			"val": 25, "min_cm": 10, "max_cm": 20, "min_kg": 0.05, "max_kg": 0.28,
			"tint": Color(0.85, 0.92, 1.0), "scale": 0.62, "y": -0.32, "speed": 0.85, "power": 0.85,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "BOTH", "can_fight_jump": false,
			"tech_order": ["TWITCHING"], "keys": ["A", "D"],
			"zone_hint": "Superfície • Corredeira • 1 técnica",
			"lore": "Cardumes velozes cujas escamas espelhadas cintilam sob a correnteza solar do cânion."
		},
		{
			"id": "riscafio", "name": "Riscafio Solar", "type": "COMUM", "tier": "EASY",
			"val": 32, "min_cm": 14, "max_cm": 29, "min_kg": 0.08, "max_kg": 0.35,
			"tint": Color(0.28, 0.88, 0.92), "scale": 0.68, "y": -0.26, "speed": 1.05, "power": 0.88,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "DAY", "can_fight_jump": false,
			"tech_order": ["PULO_DUPLO"], "keys": ["W"],
			"zone_hint": "Superfície • Dia • 1 técnica",
			"lore": "Nadador veloz em forma de lâmina cuja crista cobre-laranja brilha ao nascer do sol."
		},
		{
			"id": "trout", "name": "Truta Cobre-Íris", "type": "COMUM", "tier": "EASY",
			"val": 45, "min_cm": 25, "max_cm": 52, "min_kg": 0.40, "max_kg": 2.10,
			"tint": Color(0.95, 0.68, 0.75), "scale": 0.82, "y": -0.45, "speed": 0.88, "power": 1.0,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "BOTH", "can_fight_jump": true,
			"tech_order": ["PULO_DUPLO"], "keys": ["W", "D"],
			"zone_hint": "Superfície • Corredeira • 1 técnica",
			"lore": "Ágil nadadora de águas frias com opérculos acobreados que salta contra a cascata."
		},
		{
			"id": "cascudo_campanario", "name": "Cascudo Campanário", "type": "COMUM", "tier": "EASY",
			"val": 62, "min_cm": 24, "max_cm": 47, "min_kg": 0.30, "max_kg": 1.50,
			"tint": Color(0.72, 0.58, 0.44), "scale": 0.92, "y": -1.25, "speed": 0.62, "power": 1.08,
			"body_shape": "chunky", "hab": "ROCKY", "time": "BOTH", "can_fight_jump": false,
			"tech_order": ["QUEDA_FUNDO"], "keys": ["S"],
			"zone_hint": "Fundo Rochoso • 1 técnica",
			"lore": "Seu nome vem do som oco de sino produzido quando suas placas dorsais de bronze raspam nas pedras."
		},
		{
			"id": "tilapia", "name": "Tilápia de Arenito", "type": "COMUM", "tier": "EASY",
			"val": 55, "min_cm": 22, "max_cm": 46, "min_kg": 0.45, "max_kg": 2.30,
			"tint": Color(0.75, 0.82, 0.62), "scale": 0.86, "y": -0.72, "speed": 0.75, "power": 1.0,
			"body_shape": "chunky", "hab": "SHALLOWS", "time": "DAY", "can_fight_jump": false,
			"tech_order": ["ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Meia-Água • Dia • 1 técnica",
			"lore": "De crista dorsal serrilhada e listras cor de arenito, camufla-se entre os paredões ao meio-dia."
		},
		{
			"id": "bass", "name": "Robalo-Ferro do Cânion", "type": "COMUM", "tier": "EASY",
			"val": 75, "min_cm": 30, "max_cm": 64, "min_kg": 0.75, "max_kg": 4.20,
			"tint": Color(0.48, 0.88, 0.45), "scale": 0.98, "y": -0.92, "speed": 0.92, "power": 1.1,
			"body_shape": "chunky", "hab": "ROCKY", "time": "DAY", "can_fight_jump": true,
			"tech_order": ["TWITCHING"], "keys": ["A", "D"],
			"zone_hint": "Meia-Água • Dia • 1 técnica",
			"lore": "Predador territorial com placas de ferro esverdeado no crânio que estala a mandíbula ao atacar."
		},

		# 5 RAROS
		{
			"id": "carp", "name": "Carpa de Latão Forjado", "type": "RARO", "tier": "MEDIUM",
			"val": 110, "min_cm": 40, "max_cm": 84, "min_kg": 1.40, "max_kg": 7.80,
			"tint": Color(1.0, 0.82, 0.28), "scale": 1.08, "y": -1.48, "speed": 0.80, "power": 1.25,
			"body_shape": "chunky", "hab": "OPEN", "time": "BOTH", "can_fight_jump": false,
			"tech_order": ["TWITCHING", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Meia-Água • Lagoa Central • 2 técnicas",
			"lore": "Suas escamas em fileiras de latão polido lembram moedas antigas forjadas nas fundições de Filgaia."
		},
		{
			"id": "lucio_vidralume", "name": "Lúcio de Vidralume", "type": "RARO", "tier": "MEDIUM",
			"val": 185, "min_cm": 45, "max_cm": 88, "min_kg": 1.50, "max_kg": 6.50,
			"tint": Color(0.72, 0.86, 1.0), "scale": 1.24, "y": -1.18, "speed": 1.18, "power": 1.45,
			"body_shape": "sleek", "hab": "OPEN", "time": "BOTH", "can_fight_jump": true,
			"tech_order": ["TWITCHING", "PULO_DUPLO"], "keys": ["W", "A", "D"],
			"zone_hint": "Meia-Água • Lagoa Central • 2 técnicas",
			"lore": "Predador esguio de placas laterais vítreas cujos reflexos prismáticos cintilam antes mesmo de surgir."
		},
		{
			"id": "catfish", "name": "Bagre-Cobre de Canal", "type": "RARO", "tier": "MEDIUM",
			"val": 125, "min_cm": 52, "max_cm": 112, "min_kg": 2.80, "max_kg": 14.50,
			"tint": Color(0.78, 0.62, 0.46), "scale": 1.28, "y": -2.25, "speed": 0.62, "power": 1.35,
			"body_shape": "catfish", "hab": "ROCKY", "time": "BOTH", "can_fight_jump": false,
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Fundo Rochoso • 2 técnicas",
			"lore": "Crânio largo blindado em placas de cobre escovado e quatro longos barbilhões que vasculham o leito."
		},
		{
			"id": "raia_veu_cinzento", "name": "Raia do Véu Cinzento", "type": "RARO", "tier": "HARD",
			"val": 220, "min_cm": 65, "max_cm": 125, "min_kg": 2.00, "max_kg": 11.00,
			"tint": Color(0.78, 0.88, 0.96), "scale": 1.38, "y": -2.55, "speed": 0.78, "power": 1.62,
			"body_shape": "ray", "hab": "ABYSS", "time": "BOTH", "can_fight_jump": false,
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Fundo • Abismo Oeste • 2 técnicas",
			"lore": "Plana em silêncio com asas esfumaçadas e esporão de ferro sobre as ruínas submersas."
		},
		{
			"id": "dorado", "name": "Dourado Áureo de Filgaia", "type": "RARO", "tier": "HARD",
			"val": 240, "min_cm": 58, "max_cm": 118, "min_kg": 3.60, "max_kg": 18.50,
			"tint": Color(1.0, 0.78, 0.18), "scale": 1.35, "y": -1.35, "speed": 1.15, "power": 1.65,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "DAY", "can_fight_jump": true,
			"tech_order": ["TWITCHING", "PULO_DUPLO", "ONDA_TRIPLA"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Meia-Água • Dia • 3 técnicas",
			"lore": "Rei dourado das corredeiras de crista solar e mandíbula potente que golpeia sob a luz do dia."
		},

		# 7 ÚNICOS
		{
			"id": "sand_trout", "name": "Truta Relíquia de Arenito", "type": "ÚNICO", "tier": "MEDIUM",
			"val": 195, "min_cm": 34, "max_cm": 68, "min_kg": 1.00, "max_kg": 4.80,
			"tint": Color(1.0, 0.65, 0.30), "scale": 1.12, "y": -1.65, "speed": 1.05, "power": 1.45,
			"body_shape": "chunky", "hab": "SHALLOWS", "time": "DAY", "can_fight_jump": true, "special_move": "ARMOR_BRACE",
			"tech_order": ["TWITCHING", "QUEDA_FUNDO", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Único • Dia • 3 técnicas",
			"lore": "Esculpida em placas escalonadas de arenito e juntas de latão como uma relíquia viva do deserto."
		},
		{
			"id": "coroa_de_ambar", "name": "Coroa de Âmbar", "type": "ÚNICO", "tier": "HARD",
			"val": 410, "min_cm": 80, "max_cm": 150, "min_kg": 5.00, "max_kg": 24.00,
			"tint": Color(1.0, 0.82, 0.35), "scale": 1.52, "y": -2.75, "speed": 1.10, "power": 1.86,
			"body_shape": "legendary", "hab": "ABYSS", "time": "BOTH", "can_fight_jump": true, "special_move": "ETHER_GLIDE",
			"tech_order": ["PULO_DUPLO", "ONDA_TRIPLA", "QUEDA_FUNDO"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Único • Ruínas / Abismo • 3 técnicas",
			"lore": "Sua coroa de cinco pontas em âmbar luminoso reflete a luz de eras antigas de Filgaia."
		},
		{
			"id": "rune_eel", "name": "Enguia-Runa", "type": "ÚNICO", "tier": "HARD",
			"val": 310, "min_cm": 84, "max_cm": 158, "min_kg": 4.20, "max_kg": 18.00,
			"tint": Color(0.22, 0.98, 0.92), "scale": 1.42, "y": -2.45, "speed": 1.20, "power": 1.75,
			"body_shape": "eel", "hab": "ROCKY", "time": "NIGHT", "can_fight_jump": true, "special_move": "RUNIC_SHOCK",
			"tech_order": ["PULO_DUPLO", "TWITCHING", "QUEDA_FUNDO"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Único • Noite • 3 técnicas",
			"lore": "Serpenteia entre as pedras à noite emitindo pulsos elétricos pelos glifos rúnicos do flanco."
		},
		{
			"id": "pirarucu", "name": "Pirarucu Couraçado", "type": "ÚNICO", "tier": "HARD",
			"val": 420, "min_cm": 105, "max_cm": 198, "min_kg": 12.00, "max_kg": 54.00,
			"tint": Color(0.92, 0.38, 0.32), "scale": 1.65, "y": -3.20, "speed": 0.95, "power": 1.85,
			"body_shape": "legendary", "hab": "OPEN", "time": "NIGHT", "can_fight_jump": true, "special_move": "ARMOR_BRACE",
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA", "PULO_DUPLO"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Único • Fundo Noite • 3 técnicas",
			"lore": "Colosso de cabeça blindada em aço rebitado e placas dorsais carmesim que guarda o canal noturno."
		},
		{
			"id": "ether_manta", "name": "Arraia de Éter", "type": "ÚNICO", "tier": "HARD",
			"val": 280, "min_cm": 74, "max_cm": 145, "min_kg": 6.50, "max_kg": 28.00,
			"tint": Color(0.32, 0.84, 1.0), "scale": 1.42, "y": -2.15, "speed": 1.05, "power": 1.68,
			"body_shape": "ray", "hab": "OPEN", "time": "BOTH", "can_fight_jump": true, "special_move": "ETHER_GLIDE",
			"tech_order": ["PULO_DUPLO", "ONDA_TRIPLA", "TWITCHING"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Único • Meia-Água • 3 técnicas",
			"lore": "Planadora azul-celeste cujo brasão dorsal pulsa em sintonia com o fluxo mágico da água."
		},
		{
			"id": "bronze_nautilus", "name": "Náutilo de Bronze", "type": "ÚNICO", "tier": "HARD",
			"val": 340, "min_cm": 44, "max_cm": 90, "min_kg": 5.00, "max_kg": 21.50,
			"tint": Color(0.92, 0.68, 0.32), "scale": 1.18, "y": -2.95, "speed": 0.72, "power": 1.72,
			"body_shape": "chunky", "hab": "ROCKY", "time": "BOTH", "can_fight_jump": false, "special_move": "ARMOR_BRACE",
			"tech_order": ["QUEDA_FUNDO", "TWITCHING", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Único • Fundo Rochoso • 3 técnicas",
			"lore": "Concha espiralada em bronze oxidado que move uma engrenagem orgânica viva sob o visor."
		},
		{
			"id": "abyss_lantern", "name": "Peixe-Lanterna Abissal", "type": "ÚNICO", "tier": "HARD",
			"val": 390, "min_cm": 65, "max_cm": 128, "min_kg": 7.20, "max_kg": 31.00,
			"tint": Color(0.58, 0.48, 1.0), "scale": 1.36, "y": -3.45, "speed": 0.88, "power": 1.80,
			"body_shape": "chunky", "hab": "ABYSS", "time": "NIGHT", "can_fight_jump": true, "special_move": "RUNIC_SHOCK",
			"tech_order": ["ONDA_TRIPLA", "QUEDA_FUNDO", "PULO_DUPLO"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Único • Fundo Noite • 3 técnicas",
			"lore": "Atrai presas com seu fanal rúnico pendente diante de uma mandíbula repleta de presas luminosas."
		},

		# 3 LENDÁRIOS DO MUNDO 1
		{
			"id": "leviathan", "name": "Lúcio Guardião de Meria", "type": "LENDÁRIO", "tier": "HARD",
			"val": 560, "min_cm": 140, "max_cm": 248, "min_kg": 18.00, "max_kg": 68.00,
			"tint": Color(1.0, 0.86, 0.28), "scale": 1.75, "y": -3.65, "speed": 1.30, "power": 2.0,
			"body_shape": "legendary", "hab": "ABYSS", "time": "BOTH", "zone": "ruins_abyss", "can_fight_jump": true, "special_move": "DOUBLE_JUMP",
			"tech_order": ["PULO_DUPLO", "TWITCHING", "ONDA_TRIPLA", "QUEDA_FUNDO"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Lendário • Abismo das Ruínas • 4 técnicas",
			"lore": "Soberano solar das antigas muralhas de Meria, coroado por sete espinhos áureos e placas douradas."
		},
		{
			"id": "stone_guardian", "name": "Guardião Abissal de Pedra", "type": "LENDÁRIO", "tier": "HARD",
			"val": 720, "min_cm": 165, "max_cm": 285, "min_kg": 26.00, "max_kg": 96.00,
			"tint": Color(0.35, 0.96, 0.88), "scale": 1.85, "y": -3.95, "speed": 1.25, "power": 2.15,
			"body_shape": "legendary", "hab": "ABYSS", "time": "BOTH", "zone": "golem_pool", "golem_only": true, "can_fight_jump": true, "special_move": "HEAVY_DIVE",
			"tech_order": ["QUEDA_FUNDO", "PULO_DUPLO", "TWITCHING", "ONDA_TRIPLA"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Lendário • Golem Desperto • 4 técnicas",
			"lore": "Peixe-Golem moldado em rocha viva e bronze com núcleo turquesa exposto junto à cachoeira."
		},
		{
			"id": "soberano_sino_afogado", "name": "Soberano do Sino Afogado", "type": "LENDÁRIO", "tier": "HARD",
			"val": 850, "min_cm": 180, "max_cm": 320, "min_kg": 40.00, "max_kg": 160.00,
			"tint": Color(0.42, 0.82, 1.0), "scale": 2.02, "y": -4.15, "speed": 1.16, "power": 2.28,
			"body_shape": "legendary", "hab": "ABYSS", "time": "BOTH", "zone": "ruins_abyss", "can_fight_jump": true, "special_move": "HEAVY_DIVE",
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA", "PULO_DUPLO", "TWITCHING"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Lendário • Abismo / Sino (1.1) • 4 técnicas",
			"lore": "Seu elmo em sino de bronze e badalos ressoam pelas profundezas como os antigos sinos afogados."
		},

		# 6 ESPÉCIES DA GRUTA CELESTIAL (MUNDO 2 — presentes no Bestiário completo das 27 espécies)
		{
			"id": "prisma_caverna", "name": "Prisma de Caverna", "type": "RARO", "tier": "MEDIUM",
			"val": 260, "min_cm": 32, "max_cm": 58, "min_kg": 1.10, "max_kg": 4.60,
			"tint": Color(0.48, 0.86, 1.0), "scale": 1.02, "y": -1.62, "speed": 0.96, "power": 1.42,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": true,
			"tech_order": ["ONDA_TRIPLA", "TWITCHING"], "keys": ["A", "S", "D"],
			"zone_hint": "Raro • Gruta Celestial (Área 2.0)",
			"lore": "Corpo facetado em quartzo ciano-violeta cujo núcleo luminoso refrata os cristais da gruta."
		},
		{
			"id": "automato_escamado", "name": "Autômato Escamado", "type": "ÚNICO", "tier": "HARD",
			"val": 460, "min_cm": 62, "max_cm": 98, "min_kg": 7.50, "max_kg": 24.50,
			"tint": Color(0.84, 0.62, 0.34), "scale": 1.34, "y": -2.95, "speed": 0.86, "power": 1.78,
			"body_shape": "legendary", "hab": "ROCKY", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": false, "special_move": "ARMOR_BRACE",
			"tech_order": ["QUEDA_FUNDO", "TWITCHING", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Único • Gruta Celestial (Área 2.0)",
			"lore": "Chassi mecânico de bronze rebitado com pistões laterais e visor ciano da fábrica submersa."
		},
		{
			"id": "rebitado_usina", "name": "Rebitado da Usina", "type": "COMUM", "tier": "EASY",
			"val": 95, "min_cm": 19, "max_cm": 39, "min_kg": 0.32, "max_kg": 1.95,
			"tint": Color(0.62, 0.68, 0.58), "scale": 0.92, "y": -1.05, "speed": 0.82, "power": 1.08,
			"body_shape": "chunky", "hab": "ROCKY", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": false,
			"tech_order": ["TWITCHING"], "keys": ["A", "D"],
			"zone_hint": "Comum • Gruta Celestial (Área 2.0)",
			"lore": "Peixe encouraçado de chapas oliva rebitadas em costelas que patrulha os dutos da usina."
		},
		{
			"id": "lascazul", "name": "Lascazul", "type": "COMUM", "tier": "EASY",
			"val": 105, "min_cm": 16, "max_cm": 33, "min_kg": 0.18, "max_kg": 1.15,
			"tint": Color(0.24, 0.88, 1.0), "scale": 0.88, "y": -0.82, "speed": 1.14, "power": 1.05,
			"body_shape": "sleek", "hab": "SHALLOWS", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": true,
			"tech_order": ["TWITCHING"], "keys": ["A", "D"],
			"zone_hint": "Comum • Gruta Celestial (Área 2.0)",
			"lore": "Corpo esguio facetado com cristais ciano brotando do dorso que tilintam ao vibrar."
		},
		{
			"id": "carapaca_valvula", "name": "Carapaça-Válvula", "type": "RARO", "tier": "MEDIUM",
			"val": 295, "min_cm": 40, "max_cm": 74, "min_kg": 2.30, "max_kg": 10.80,
			"tint": Color(0.44, 0.68, 0.58), "scale": 1.18, "y": -1.95, "speed": 0.78, "power": 1.54,
			"body_shape": "chunky", "hab": "ROCKY", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": false, "special_move": "ARMOR_BRACE",
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA"], "keys": ["A", "S", "D"],
			"zone_hint": "Raro • Gruta Celestial (Área 2.0)",
			"lore": "Carapaça pesada de liga metálica com três válvulas dorsais que sibilam vapor sob a ponte."
		},
		{
			"id": "leviata_fenda", "name": "Leviatã da Fenda", "type": "LENDÁRIO", "tier": "HARD",
			"val": 980, "min_cm": 198, "max_cm": 348, "min_kg": 52.00, "max_kg": 195.00,
			"tint": Color(0.30, 0.92, 0.96), "scale": 2.08, "y": -4.35, "speed": 1.22, "power": 2.36,
			"body_shape": "legendary", "hab": "ABYSS", "time": "BOTH", "biome_only": "celestial_grotto", "can_fight_jump": true, "special_move": "HEAVY_DIVE",
			"tech_order": ["QUEDA_FUNDO", "ONDA_TRIPLA", "PULO_DUPLO", "TWITCHING"], "keys": ["W", "A", "S", "D"],
			"zone_hint": "Lendário • Gruta Celestial (Área 2.0)",
			"lore": "Titã de aço oxidado, turbinas dorsais giratórias e veios de éter ciano que guarda o redemoinho."
		},
	]

static func find_by_id(list: Array[Dictionary], id: String) -> Dictionary:
	for item in list:
		if str(item.get("id", "")) == id:
			return item
	return list[0] if not list.is_empty() else {}
