extends Control
## Equipment satchel, ARK's contract ledger and the fish market.

signal requested(action: String, item_id: String)
signal closed(mode: String)

const Style := preload("res://scripts/ui/filgaia_ui.gd")
const Audio := preload("res://scripts/ui/frontier_ui_audio.gd")

class Seal extends Control:
	var kind := "satchel"
	func _draw() -> void:
		var c := size * 0.5
		var s := minf(size.x, size.y) / 48.0
		var gold := Color(0.92, 0.77, 0.45)
		var jade := Color(0.46, 0.78, 0.66)
		draw_circle(c, 22 * s, Color(0.08, 0.16, 0.13))
		draw_arc(c, 21 * s, 0, TAU, 48, gold, 1.5 * s, true)
		draw_arc(c, 17 * s, 0, TAU, 48, jade, 0.8 * s, true)
		match kind:
			"ark":
				draw_rect(Rect2(c + Vector2(-10, -10) * s, Vector2(20, 19) * s), gold, false, 2 * s)
				draw_circle(c + Vector2(0, -1) * s, 4 * s, jade)
				draw_line(c + Vector2(-8, 12) * s, c + Vector2(8, 12) * s, gold, 2 * s)
			"fish":
				var points := PackedVector2Array()
				for p in [Vector2(-12, 0), Vector2(-4, -7), Vector2(6, -5), Vector2(12, -9), Vector2(11, 8), Vector2(6, 4), Vector2(-4, 7)]:
					points.append(c + p * s)
				draw_colored_polygon(points, jade)
				draw_circle(c + Vector2(-7, -1) * s, 1.6 * s, gold)
			"rods", "reels":
				draw_line(c + Vector2(-10, 11) * s, c + Vector2(9, -12) * s, gold, 3 * s, true)
				draw_circle(c + Vector2(-4, 5) * s, 4 * s, jade)
			_:
				var points := PackedVector2Array()
				for p in [Vector2(0, -12), Vector2(10, 0), Vector2(0, 12), Vector2(-10, 0)]:
					points.append(c + p * s)
				draw_colored_polygon(points, jade)
				draw_circle(c, 3 * s, gold)

var model: Variant
var mode := ""
var category := "rods"
var selected := ""
var field_stats: Dictionary = {}
var _audio: Node
var _panel: PanelContainer
var _content: VBoxContainer
var _details: VBoxContainer
var _list: VBoxContainer
var _status: Label
var _confirm_all := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Style.create_theme()
	_audio = Audio.new()
	add_child(_audio)
	visible = false
	resized.connect(_resize_panel)

func open_menu(new_mode: String, fishing: Variant, context: Dictionary = {}) -> void:
	model = fishing
	field_stats = context
	mode = new_mode
	category = "rods"
	selected = ""
	_confirm_all = false
	visible = true
	move_to_front()
	_build()
	_audio.play("ark" if mode == "ark" else "open")

func refresh(message := "", sound := "") -> void:
	if not visible:
		return
	_build(message)
	if sound != "":
		_audio.play(sound)

func close_menu() -> void:
	if not visible:
		return
	var old_mode := mode
	visible = false
	_audio.play("close")
	closed.emit(old_mode)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_I]:
			get_viewport().set_input_as_handled()
			close_menu()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.035, 0.028, 0.64))

func _resize_panel() -> void:
	if not is_instance_valid(_panel):
		return
	var half := Vector2(minf(960, maxf(280, size.x - 32)), minf(660, maxf(240, size.y - 32))) * 0.5
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -half.x
	_panel.offset_right = half.x
	_panel.offset_top = -half.y
	_panel.offset_bottom = half.y

func _label(t: String, font_size: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.mouse_entered.connect(func() -> void: _audio.play("move"))
	b.pressed.connect(action)
	return b

func _seal(kind: String, extent := 48) -> Control:
	var icon := Seal.new()
	icon.kind = kind
	icon.custom_minimum_size = Vector2(extent, extent)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _build(message := "") -> void:
	for child in get_children():
		if child != _audio:
			remove_child(child)
			child.queue_free()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Style.panel_box())
	add_child(_panel)
	Style.decorate(_panel)
	_resize_panel()
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 8)
	_panel.add_child(_content)
	var header := HBoxContainer.new()
	_content.add_child(header)
	var kind := "ark" if mode == "ark" else ("fish" if mode == "sales" else "satchel")
	header.add_child(_seal(kind, 52))
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	var title := _label({"inventory": "Bolsa do viajante", "ark": "Arquivo de ARK", "sales": "Balcão de vendas"}.get(mode, ""), 24, Style.LIGHT_BRASS)
	Style.heading(title, 24)
	titles.add_child(title)
	titles.add_child(_label({"inventory": "EQUIPAMENTO  /  FILGAIA", "ark": "GUARDIÃO  /  CONTRATOS", "sales": "MERCADO  /  CAPTURAS"}.get(mode, ""), 13, Style.JADE))
	header.add_child(_label("%d Gella" % int(model.coins), 19, Style.LIGHT_BRASS))
	_content.add_child(HSeparator.new())
	if mode == "inventory":
		_build_inventory()
	elif mode == "ark":
		_build_ark()
	elif mode == "sales":
		_build_sales()
	_content.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	_content.add_child(footer)
	_status = _label(message if message != "" else "Esc  •  Fechar", 15, Style.JADE, true)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	if mode == "sales" and not (model.caught_bag as Array).is_empty():
		footer.add_child(_button("Confirmar venda total" if _confirm_all else "Vender tudo", func() -> void:
			if _confirm_all:
				_confirm_all = false
				requested.emit("sell_all", "")
			else:
				_confirm_all = true
				_build("Confirme para vender todas as capturas.")
		))
	footer.add_child(_button("Fechar  [Esc]", close_menu))

func _build_inventory() -> void:
	var tabs := HBoxContainer.new()
	_content.add_child(tabs)
	for entry in [["rods", "Varas"], ["lures", "Iscas"], ["reels", "Molinetes"], ["artifacts", "Artefatos"], ["supplies", "Suprimentos"], ["upgrades", "Melhorias"], ["boats", "Barcos"]]:
		var key := str(entry[0])
		var b := _button(str(entry[1]), func() -> void:
			category = key
			selected = ""
			_audio.play("move")
			_build()
		)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = key == category
		if b.disabled:
			b.add_theme_color_override("font_disabled_color", Style.LIGHT_BRASS)
			b.add_theme_stylebox_override("disabled", Style._button_box(Color(0.19, 0.27, 0.20), Style.BRASS))
		tabs.add_child(b)
	var items: Array = []
	var owned: Array = []
	var equipped := ""
	match category:
		"rods":
			items = model.rods_catalog
			owned = model.owned_rods
			equipped = str(model.equipped_rod_id)
		"lures":
			items = model.lures_catalog
			owned = model.owned_lures
			equipped = str(model.equipped_lure_id)
		"reels":
			items = model.reels_catalog
			owned = model.owned_reels
			equipped = str(model.equipped_reel_id)
		"artifacts":
			items = model.artifacts_catalog
			owned = model.owned_artifacts
			equipped = str(model.get_equipped_artifact().get("id", ""))
		"supplies":
			items = model.materials_catalog
		"upgrades":
			items = model.upgrades_catalog
		"boats":
			items = [
				{"id": "wood", "name": "Barco artesanal", "desc": "Embarcação de madeira para navegar pelo cânion."},
				{"id": "turbo", "name": "Barco turbo", "desc": "Duas turbinas para vencer a cachoeira. Monte no estaleiro."}
			]
			equipped = "turbo" if bool(field_stats.get("turbo_active", false)) else "wood"
	_build_columns()
	var visible_items: Array = []
	for raw in items:
		var item: Dictionary = raw
		var id := str(item.get("id", item.get("key", "")))
		if category in ["supplies", "upgrades", "boats"] or id in owned:
			visible_items.append(item)
	if visible_items.is_empty():
		_list.add_child(_label("Nenhum item nesta categoria.", 16, Style.JADE, true))
		_details.add_child(_label("Encontre ou compre itens na loja [G].", 18, Style.IVORY, true))
		return
	if selected == "" or not _contains_id(visible_items, selected):
		var first: Dictionary = visible_items[0]
		selected = str(first.get("id", first.get("key", "")))
	for raw in visible_items:
		var item: Dictionary = raw
		var id := str(item.get("id", item.get("key", "")))
		var prefix := "• " if id == selected else ""
		var suffix := "  [EQUIPADO]" if id == equipped else ""
		if category == "supplies":
			suffix = "  ×%d" % int((model.materials as Dictionary).get(id, 0))
		elif category == "upgrades":
			suffix = "  Nv.%d" % int((model.upgrades as Dictionary).get(id, 0))
		elif category == "boats" and id == "turbo" and not bool(field_stats.get("turbo_unlocked", false)):
			suffix = "  [BLOQUEADO]"
		var b := _button(prefix + str(item.get("name", id)) + suffix, func() -> void:
			selected = id
			_audio.play("move")
			_build()
		)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(b)
		if id == selected:
			_details.add_child(_seal(category, 58))
			_details.add_child(_label(str(item.get("name", id)), 22, Style.LIGHT_BRASS, true))
			_details.add_child(_label(str(item.get("desc", "")), 17, Style.IVORY, true))
			if category == "rods":
				_details.add_child(_label("Alcance %.1f m   ·   Slots %d" % [float(item.get("max_dist", 0)), int(item.get("artifact_slots", 0))], 16, Style.JADE, true))
				if id == "bamboo":
					_details.add_child(_label("Stylized Old Fishing Rod Low Poly · alexi.smnd · CC BY 4.0\nModelo adaptado para Wild Waters", 14, Style.IVORY, true))
			if category == "lures":
				_details.add_child(_label("Profundidade  ·  " + str(item.get("trait_badge", item.get("zone", ""))), 16, Style.JADE, true))
			if category == "supplies":
				_details.add_child(_label("Use os suprimentos na fogueira.", 15, Style.JADE, true))
			elif category == "upgrades":
				_details.add_child(_label("Nível %d / %d" % [int((model.upgrades as Dictionary).get(id, 0)), int(item.get("max", 0))], 16, Style.JADE))
				_details.add_child(_label("Melhore na loja [G].", 15, Style.JADE))
			elif category == "boats":
				var boat_action := _button("Ativo" if id == equipped else "Equipar barco", func() -> void: requested.emit("boats", id))
				boat_action.disabled = id == equipped or (id == "turbo" and not bool(field_stats.get("turbo_unlocked", false)))
				_details.add_child(boat_action)
			else:
				var caption := "Desequipar" if category == "artifacts" and id == equipped else ("Equipado" if id == equipped else "Equipar")
				var action := _button(caption, func() -> void: requested.emit(category, id))
				action.disabled = id == equipped and category != "artifacts"
				if category == "artifacts" and int(model.get_equipped_rod().get("artifact_slots", 0)) <= 0:
					action.disabled = true
					_details.add_child(_label("Equipe uma vara com espaço para artefatos.", 15, Style.JADE, true))
				_details.add_child(action)

func _contains_id(items: Array, id: String) -> bool:
	for item in items:
		var entry: Dictionary = item
		if str(entry.get("id", entry.get("key", ""))) == id:
			return true
	return false

func _build_columns() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	_content.add_child(cols)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.1
	scroll.custom_minimum_size.x = 160
	cols.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", Style.panel_box(Style.BRASS.darkened(0.4)))
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.0
	detail_panel.custom_minimum_size.x = 165
	cols.add_child(detail_panel)
	var detail_scroll := ScrollContainer.new()
	detail_panel.add_child(detail_scroll)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(_details)

func _build_ark() -> void:
	var rank: Dictionary = model.get_rank_info()
	var current: Dictionary = rank.get("cur", {})
	var next_rank: Dictionary = rank.get("next", {})
	var contract: Dictionary = model.get_current_order_def()
	var target := maxi(1, int(contract.get("target", 1)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 14)
	scroll.add_child(stack)
	stack.add_child(_label("“%s”" % str(contract.get("ark_intro", "Sistemas ancestrais operantes, viajante.")), 19, Style.IVORY, true))
	var rank_card := _card(stack)
	rank_card.add_child(_label("PATENTE  /  Nv. %d · %s" % [int(model.rank_lv), str(current.get("name", "Aprendiz"))], 20, Style.LIGHT_BRASS, true))
	rank_card.add_child(_label(str(current.get("perk", "")), 16, Style.JADE, true))
	if not next_rank.is_empty():
		var low := int(current.get("xp", 0))
		var high := maxi(low + 1, int(next_rank.get("xp", low + 1)))
		_progress(rank_card, float(int(model.xp) - low), float(high - low), "%d / %d XP" % [int(model.xp), high])
	else:
		rank_card.add_child(_label("Patente máxima alcançada", 16, Style.JADE))
	var quest := _card(stack)
	quest.add_child(_label("CONTRATO ATUAL", 14, Style.JADE))
	quest.add_child(_label(str(contract.get("title", "Contrato")), 22, Style.LIGHT_BRASS, true))
	quest.add_child(_label(str(contract.get("desc", "")), 17, Style.IVORY, true))
	_progress(quest, float(model.order_prog), float(target), "%d / %d objetivos" % [int(model.order_prog), target])
	quest.add_child(_label("Recompensa  ·  %d Gella  +  %d XP" % [int(contract.get("reward", 80)), int(contract.get("xp", 60))], 16, Style.JADE))
	var claim := _button("Resgatar recompensa" if bool(model.order_done) else "Contrato em andamento", func() -> void: requested.emit("claim", ""))
	claim.disabled = not bool(model.order_done)
	quest.add_child(claim)
	var log := _card(stack)
	log.add_child(_label("REGISTRO DE CAMPO", 14, Style.JADE))
	log.add_child(_label("Bestiário %d / %d  ·  Tábuas %d / 6  ·  Fragmentos %d / 10" % [
		(model.records as Dictionary).size(), int(model.get_species_catalog().size()),
		int(field_stats.get("planks", 0)), int(field_stats.get("fragments", 0))
	], 16, Style.IVORY, true))

func _card(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel_box(Style.BRASS.darkened(0.25)))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	return box

func _progress(parent: VBoxContainer, value: float, maximum: float, caption: String) -> void:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = maxf(1.0, maximum)
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12
	var track := Style._button_box(Style.INK, Style.BRASS.darkened(0.45))
	track.content_margin_top = 0
	track.content_margin_bottom = 0
	var fill := Style._button_box(Style.JADE, Style.BRASS)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	parent.add_child(_label(caption, 14, Style.JADE))

func _build_sales() -> void:
	var bag: Array = model.caught_bag
	var total := 0
	for item in bag:
		total += int((item as Dictionary).get("value", 0))
	_content.add_child(_label("Capturas  ·  %d / %d   |   Valor total  %d Gella" % [bag.size(), int(model.get_bucket_max()), total], 18, Style.JADE, true))
	_build_columns()
	if bag.is_empty():
		_list.add_child(_label("Balde vazio.", 18, Style.IVORY))
		_details.add_child(_seal("fish", 58))
		_details.add_child(_label("Traga suas capturas ao balcão para receber Gella.", 17, Style.IVORY, true))
		return
	if selected == "" or not selected.is_valid_int() or int(selected) >= bag.size():
		selected = "0"
	for i in range(bag.size()):
		var fish: Dictionary = bag[i]
		var index := str(i)
		var b := _button(("%s%s  ·  %d G" % ["• " if index == selected else "", str(fish.get("name", "Peixe")), int(fish.get("value", 0))]), func() -> void:
			selected = index
			_confirm_all = false
			_audio.play("move")
			_build()
		)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(b)
	if selected != "":
		var fish: Dictionary = bag[int(selected)]
		_details.add_child(_seal("fish", 58))
		_details.add_child(_label(str(fish.get("name", "Peixe")), 22, Style.LIGHT_BRASS, true))
		_details.add_child(_label("%s  ·  %s" % [str(fish.get("type", "")), str(fish.get("grade", ""))], 16, Style.JADE, true))
		_details.add_child(_label("%.0f cm   ·   %.2f kg" % [float(fish.get("length_cm", 0)), float(fish.get("weight_kg", 0))], 17, Style.IVORY, true))
		_details.add_child(_button("Vender por %d Gella" % int(fish.get("value", 0)), func() -> void: requested.emit("sell_one", selected)))
