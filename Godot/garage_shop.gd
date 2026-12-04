extends RefCounted

const Catalog = preload("res://garage_tuning.gd")
var game
var ui
var panel: PanelContainer
var title: Label
var status: Label
var wallet: Label
var plate: LineEdit
var items: Dictionary[String, OptionButton] = {}

func build(controller) -> void:
	ui = controller
	game = ui.game
	panel = PanelContainer.new()
	panel.name = "GarageShop"
	panel.add_theme_stylebox_override("panel", ui._style(Color("#050913ce"), Color.TRANSPARENT, 0, 0))
	game.layout.add_child(panel)
	ui._full(panel)
	var stage: Control = ui._control()
	panel.add_child(stage)
	var sheet: PanelContainer = ui._panel(ui.PANEL, ui.EDGE, 1, 8, 25, 18)
	stage.add_child(sheet)
	ui._pin(sheet, Control.PRESET_CENTER, Rect2(-365, -270, 730, 540))
	var stack: VBoxContainer = ui._column(10)
	sheet.add_child(stack)
	title = ui._label("", 38, ui.WHITE, true)
	stack.add_child(title)
	wallet = ui._label("", 18, ui.COOL)
	stack.add_child(wallet)
	var columns: HBoxContainer = ui._row(20)
	stack.add_child(columns)
	for group in [["engine", "gearbox", "brakes", "tires"], ["rims", "wing", "tint", "neon"]]:
		var column: VBoxContainer = ui._column(5)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(column)
		for part: String in group:
			column.add_child(ui._label(Catalog.PARTS[part][0], 17, ui.COOL))
			var item := OptionButton.new()
			item.name = part
			item.add_theme_font_override("font", game.label_font)
			item.add_theme_font_size_override("font_size", 18)
			item.custom_minimum_size = Vector2(290, 43)
			column.add_child(item)
			items[part] = item
			item.item_selected.connect(_choose.bind(part))
	var plate_row: HBoxContainer = ui._row(8)
	stack.add_child(plate_row)
	plate_row.add_child(ui._label("PLAQUE JAPONAISE", 18, ui.WHITE))
	plate = LineEdit.new()
	plate.max_length = 8
	plate.placeholder_text = "12-34"
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.custom_minimum_size.y = 42
	plate.add_theme_font_size_override("font_size", 20)
	plate_row.add_child(plate)
	plate_row.add_child(ui._button("APPLIQUER", _apply_plate, 17, 42))
	status = ui._label("", 18, ui.AMBER)
	stack.add_child(status)
	var back: Button = ui._button("RETOUR", panel.hide, 19, 42)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	stack.add_child(back)
	panel.hide()

func editing_text() -> bool:
	return panel.visible and plate.has_focus()

func open() -> void:
	status.text = ""
	refresh()
	panel.show()

func refresh() -> void:
	var code: String = game.CAR_DATA[game.selected].code
	var mastery: int = game.progression.mastery_points(code)
	var setup: Dictionary = game.tuning.loadout(code)
	title.text = "ATELIER  /  " + game.CAR_DATA[game.selected].label
	wallet.text = "%d CR   ·   NIVEAU %d   ·   %d MAÎTRISE   ·   PERFORMANCE EN INFINI" % [
		game.progression.summary().credits, game.progression.pilot_level(), mastery]
	plate.text = setup.plate
	for part in items:
		var item := items[part]
		var options: Array = Catalog.PARTS[part][1]
		item.clear()
		for level in options.size():
			var owned: int = setup[part + "_owned"]
			var cost: int = game.tuning.eligible_price(part,level,code,game.progression)
			var available: bool = game.tuning.is_available(part,level,code,game.progression)
			var suffix := " · acquis" if level<=owned else (" · gratuit" if cost==0 else " · %d CR"%cost)
			if not available:
				suffix=" · niv. %d requis"%(10 if part=="neon" else 20) if part in ["rims","neon"] and not game.progression.unlocked(part,level,code) else " · palier précédent"
			item.add_item(options[level]+suffix)
			item.set_item_disabled(level,not available)
		item.select(setup[part])

func _choose(level: int, part: String) -> void:
	var error: Error = game.equip_part(part, level)
	status.text = "Équipé." if error == OK else ("Crédits insuffisants." if error == ERR_UNAVAILABLE else "Sauvegarde impossible.")
	refresh()

func _apply_plate() -> void:
	var error: Error = game.change_plate(plate.text)
	status.text = "Plaque enregistrée." if error == OK else "Sauvegarde impossible."
	refresh()

