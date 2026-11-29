extends ColorRect

const Progress = preload("res://driver_progress.gd")
const ICE := Color("#82f3ef")
const DIM := Color("#a6b5c7")
var game
var ui
var headline: Label
var stats: Label
var totals: Label
var level_text: Label
var notice: Label
var bar: ProgressBar
var rows: GridContainer
var replay: Button
var scroll: ScrollContainer
var receipt := {}
var clock := 0.0
var duration := 0.0
var last_level := 1
var chime := AudioStreamPlayer.new()

func build(controller) -> void:
	ui = controller
	game = ui.game
	name = "PostRace"
	color = Color("#050914dd")
	ui._full(self)
	var center := CenterContainer.new()
	add_child(center)
	ui._full(center)
	var card: PanelContainer = ui._panel(Color("#101825"), Color("#45646c"), 1, 12, 26, 18)
	center.add_child(card)
	var stack: VBoxContainer = ui._column(6)
	card.add_child(stack)
	headline = ui._label("", 35, ui.WHITE, true)
	stack.add_child(headline)
	var columns: HBoxContainer = ui._row(28)
	stack.add_child(columns)
	var left: VBoxContainer = ui._column(10)
	columns.add_child(left)
	left.add_child(ui._label("TÉLÉMÉTRIE", 17, ICE))
	stats = ui._label("", 20, ui.WHITE)
	left.add_child(stats)
	var right: VBoxContainer = ui._column(4)
	columns.add_child(right)
	right.add_child(ui._label("DÉTAIL DES GAINS", 17, ICE))
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(410, 210)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	rows = GridContainer.new()
	rows.columns = 3
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("h_separation", 12)
	scroll.add_child(rows)
	totals = ui._label("", 28, ICE)
	stack.add_child(totals)
	level_text = ui._label("", 19, ui.WHITE)
	stack.add_child(level_text)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 10
	bar.show_percentage = false
	bar.add_theme_stylebox_override("fill", ui._style(ICE, ICE, 0, 4))
	stack.add_child(bar)
	notice = ui._label("", 18, Color("#ffca80"))
	stack.add_child(notice)
	var actions: HBoxContainer = ui._row(10)
	stack.add_child(actions)
	replay = ui._button("REJOUER", game._replay_summary, 22, 50, true)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(replay)
	actions.add_child(ui._button("GARAGE / LOBBY", func() -> void:
		game._show_menu()
		if game.state == "menu":
			ui._show_page(1), 19, 50))
	add_child(chime)
	chime.volume_db = -22
	hide()
	set_process(false)

func present(title: String, data: Dictionary, chrono: float) -> void:
	receipt = data
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	replay.text = "REJOUER"
	headline.text = title
	notice.text = ""
	scroll.scroll_vertical = 0
	show()
	if data.is_empty():
		stats.text = "Sauvegarde en attente."
		totals.text = "Réessaie après avoir libéré la sauvegarde."
		level_text.text = ""
		bar.value = 0
		set_process(false)
		return
	if data.record:
		headline.text += "   ·   NOUVEAU RECORD"
	stats.text = "%.2f km parcourus\n%.0f km/h de pointe\n%.0f km/h de moyenne\n%d frôlements  ·  combo ×%d\nTemps de conduite   %s" % [
		data.distance / 1000.0, data.peak, data.average, data.near, data.combo, game._time(data.seconds)]
	if chrono >= 0:
		stats.text += "\nChrono avec pénalités   " + game._time(chrono)
	_cell("Performance", DIM, false)
	_cell("CR", ICE, true)
	_cell("XP", ICE, true)
	for row in data.rows:
		_cell(row.label, ui.WHITE, false)
		_cell("+%d" % row.cash, DIM, true)
		_cell("+%d" % row.xp, DIM, true)
	last_level = Progress.level_at(data.start_xp)
	duration = minf(5.5, 1.35 + (Progress.level_at(data.end_xp) - last_level) * 0.55)
	clock = 0
	_draw_progress(0.0)
	set_process(true)

func _cell(value: String, tint: Color, right: bool) -> void:
	var label: Label = ui._label(value, 17, tint)
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(label)

func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	clock += delta
	_draw_progress(minf(1, clock / duration))
	if clock >= duration:
		set_process(false)

func _draw_progress(fraction: float) -> void:
	var xp := roundi(int(receipt.xp) * fraction)
	var total := int(receipt.start_xp) + xp
	var level := Progress.level_at(total)
	var local := total - Progress.level_start(level)
	bar.max_value = Progress.xp_for_next_level(level)
	bar.value = local
	level_text.text = "NIV. %d     %d / %d XP     ·     Encore %d XP" % [level, local, int(bar.max_value), int(bar.max_value) - local]
	totals.text = "+%d CR     /     +%d XP" % [roundi(int(receipt.cash) * fraction), xp]
	if level > last_level:
		last_level = level
		notice.text = "NIVEAU %d ATTEINT     +%d CR de prime cumulée" % [level, (level - Progress.level_at(receipt.start_xp)) * Progress.LEVEL_BONUS]
		if game.sound_enabled:
			if not chime.stream:
				chime.stream = _level_chime()
			chime.play()

func _level_chime() -> AudioStreamWAV:
	var tone := AudioStreamWAV.new()
	tone.mix_rate = 22050
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(8820)
	for i in range(4410):
		var t := float(i) / tone.mix_rate
		var envelope := minf(1, t * 180) * exp(-19 * t)
		var wave := sin(TAU * 660 * t) + 0.45 * sin(TAU * 990 * t)
		samples.encode_s16(i * 2, roundi(12000 * wave * envelope))
	tone.data = samples
	return tone
