extends RefCounted

const Session = preload("res://lan_session.gd")

var dialog: Control
var open_button: Button
var host_button: Button
var start_button: Button
var leave_button: Button
var race_leave_button: Button
var garage_button: Button
var status: Label
var room_name: LineEdit
var host_code: LineEdit
var join_code: LineEdit
var directory: LineEdit
var mode: OptionButton
var private_room: CheckButton
var online: CheckButton
var create_form: Control
var online_form: Control
var direct_form: Control
var direct_button: Button
var direct_ip: LineEdit
var direct_code: LineEdit
var host_port: SpinBox
var join_port: SpinBox
var address_row: Control
var address_label: Label
var copy_local: Button
var copy_public: Button
var lookup: Button
var hide_ip: CheckButton
var join_form: Control
var refresh_button: Button
var create_button: Button
var _list: VBoxContainer
var _empty: Label
var _network_status: Label
var _pending := {}
var _rows := {}
var _ui
var _state := "idle"
var _count_expires := 0


func build_entry(ui, stage: Control) -> void:
	var card: PanelContainer = ui.lobby_card(12, 9)
	card.name = "MultiplayerLan"
	stage.add_child(card)
	ui._pin(card, Control.PRESET_BOTTOM_RIGHT, Rect2(-255, -123, 228, 105))
	var stack: VBoxContainer = ui._column(2)
	card.add_child(stack)
	stack.add_child(ui._label("MULTIJOUEUR", 22, ui.WHITE))
	stack.add_child(ui._label("Réseau local · En ligne", 16, ui.MUTE))
	open_button = ui._button("SERVEURS   →", open, 17, 32)
	ui.lobby._surface(open_button)
	open_button.name = "OpenServers"
	stack.add_child(open_button)


func build_dialog(ui) -> void:
	_ui = ui
	dialog = PanelContainer.new()
	dialog.name = "ServerBrowser"
	dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	dialog.add_theme_stylebox_override("panel", ui._style(Color("#050812df"), Color.TRANSPARENT, 0, 0))
	ui.game.layout.add_child(dialog)
	ui._full(dialog)
	var stage: Control = ui._control()
	dialog.add_child(stage)
	var panel: PanelContainer = ui._panel(Color("#101722"), ui.SHOWROOM_EDGE, 1, 9, 22, 16)
	stage.add_child(panel)
	panel.set_anchor_and_offset(SIDE_RIGHT, 0.88, 0)
	panel.set_anchor_and_offset(SIDE_BOTTOM, 0.92, 0)
	panel.set_anchor_and_offset(SIDE_LEFT, 0.12, 0)
	panel.set_anchor_and_offset(SIDE_TOP, 0.08, 0)
	var stack: VBoxContainer = ui._column(8)
	panel.add_child(stack)
	var header: HBoxContainer = ui._row(8)
	stack.add_child(header)
	header.add_child(ui._label("SERVEURS", 43, ui.WHITE, true))
	header.add_child(ui._stretch())
	refresh_button = ui._button("ACTUALISER", func() -> void: _ui.game.server_browser.refresh(), 18, 42)
	header.add_child(refresh_button)
	header.add_child(ui._button("FERMER", close, 18, 42))
	var actions: HBoxContainer = ui._row(8)
	stack.add_child(actions)
	create_button = ui._button("HÉBERGER", func() -> void: _toggle_form(create_form), 20, 43, true)
	actions.add_child(create_button)
	direct_button = ui._button("REJOINDRE PAR IP", func() -> void: _toggle_form(direct_form), 18, 43)
	actions.add_child(direct_button)
	actions.add_child(ui._button("ANNUAIRE EN LIGNE", func() -> void: _toggle_form(online_form), 18, 43))
	actions.add_child(ui._stretch())
	_network_status = ui._label("", 17, ui.MUTE)
	_network_status.clip_text = true
	_network_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_network_status)
	_build_forms(stack)
	_build_addresses(stack)
	var columns: HBoxContainer = ui._row(10)
	stack.add_child(columns)
	var name_heading: Label = ui._label("SALON", 17, ui.MUTE)
	name_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(name_heading)
	for heading in [["MODE", 165], ["JOUEURS", 70], ["PING", 55], ["", 150]]:
		var label: Label = ui._label(heading[0], 17, ui.MUTE)
		label.custom_minimum_size.x = heading[1]
		columns.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 65
	stack.add_child(scroll)
	_list = ui._column(5)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_empty = ui._label("Recherche de salons sur le réseau local…", 21, ui.MUTE)
	_empty.custom_minimum_size.y = 46
	_list.add_child(_empty)
	status = ui._label("", 19, ui.MUTE)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(status)
	var session_actions: HBoxContainer = ui._row(8)
	stack.add_child(session_actions)
	leave_button = ui._button("QUITTER LE SALON", func() -> void: ui.lan_leave_requested.emit(), 18, 44)
	session_actions.add_child(leave_button)
	session_actions.add_child(ui._stretch())
	start_button = ui._button("LANCER LA COURSE   →", func() -> void: ui.lan_start_requested.emit(), 20, 44, true)
	session_actions.add_child(start_button)
	set_state("idle")
	dialog.hide()


func _build_forms(stack: VBoxContainer) -> void:
	var form: VBoxContainer = _ui._column(6)
	stack.add_child(form)
	create_form = form
	var fields: HBoxContainer = _ui._row(8)
	form.add_child(fields)
	room_name = _input("Nom du salon", 32)
	room_name.text = "Salon NIGHTSHIFT"
	fields.add_child(room_name)
	mode = OptionButton.new()
	mode.add_theme_font_override("font", _ui.game.label_font)
	mode.add_theme_font_size_override("font_size", 20)
	mode.add_item("Chrono")
	mode.add_item("Autoroute infinie")
	fields.add_child(mode)
	private_room = _check("Privé")
	fields.add_child(private_room)
	host_code = _input("Code", 4)
	host_code.secret = true
	host_code.size_flags_horizontal = Control.SIZE_FILL
	host_code.custom_minimum_size.x = 90
	host_code.hide()
	fields.add_child(host_code)
	private_room.toggled.connect(func(active: bool) -> void: host_code.visible = active)
	var publish: HBoxContainer = _ui._row(8)
	form.add_child(publish)
	online = _check("Publier sur Internet")
	publish.add_child(online)
	publish.add_child(_ui._label("Port UDP", 18, _ui.MUTE))
	host_port = _port_field()
	publish.add_child(host_port)
	publish.add_child(_ui._stretch())
	host_button = _ui._button("OUVRIR LE SALON", _host, 18, 44, true)
	publish.add_child(host_button)
	form.hide()
	var online_row: HBoxContainer = _ui._row(8)
	online_form = online_row
	stack.add_child(online_form)
	directory = _input("https://nightshift-annuaire.…workers.dev", 253)
	online_row.add_child(directory)
	online_row.add_child(_ui._button("ENREGISTRER", _configure, 18, 44))
	online_form.hide()
	var code_row: HBoxContainer = _ui._row(8)
	join_form = code_row
	stack.add_child(join_form)
	code_row.add_child(_ui._label("Code du salon privé", 19, _ui.WHITE))
	join_code = _input("4 chiffres", 4)
	join_code.secret = true
	join_code.text_submitted.connect(func(_value: String) -> void: _join_private())
	code_row.add_child(join_code)
	code_row.add_child(_ui._button("REJOINDRE", _join_private, 18, 44, true))
	join_form.hide()


func _port_field() -> SpinBox:
	var field := SpinBox.new()
	field.min_value = 1
	field.max_value = 65535
	field.value = Session.PORT
	field.custom_minimum_size = Vector2(108,44)
	return field

func _build_addresses(stack: VBoxContainer) -> void:
	direct_form = _ui._row(8)
	stack.add_child(direct_form)
	direct_ip = _input("Adresse IP de l’hôte", 80)
	direct_form.add_child(direct_ip)
	join_port = _port_field()
	direct_form.add_child(join_port)
	direct_code = _input("Code si privé", 4)
	direct_code.secret = true
	direct_form.add_child(direct_code)
	direct_form.add_child(_ui._button("REJOINDRE", _join_direct, 18, 44, true))
	direct_ip.text_submitted.connect(func(_value: String) -> void: _join_direct())
	direct_form.hide()
	address_row = _ui._column(3)
	stack.add_child(address_row)
	address_label = _ui._label("", 18, _ui.WHITE)
	address_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	address_row.add_child(address_label)
	var buttons: HBoxContainer = _ui._row(6)
	address_row.add_child(buttons)
	hide_ip = _check("Masquer les IP")
	hide_ip.button_pressed = true
	buttons.add_child(hide_ip)
	hide_ip.toggled.connect(func(_on: bool) -> void: update_addresses())
	copy_local = _ui._button("COPIER IP LOCALE", func() -> void: _copy_address(false), 16, 40)
	buttons.add_child(copy_local)
	copy_public = _ui._button("COPIER IP PUBLIQUE", func() -> void: _copy_address(true), 16, 40)
	buttons.add_child(copy_public)
	lookup = _ui._button("CHERCHER IP PUBLIQUE", func() -> void: _ui.game.router.lookup_public(), 16, 40)
	buttons.add_child(lookup)

func _join_direct() -> void:
	var address := direct_ip.text.strip_edges()
	var port := int(join_port.value)
	if address.count(":") == 1:
		var parts := address.split(":")
		if not parts[1].is_valid_int() or (int(parts[1]) < 1 or int(parts[1]) > 65535):
			status.text = "Port invalide."
			return
		port = int(parts[1])
		address = parts[0]
	if not address.is_valid_ip_address() or (not direct_code.text.is_empty() and not _valid_code(direct_code.text)):
		status.text = "Vérifie l’adresse IP et le code du salon."
		return
	_ui.lan_join_requested.emit(address, direct_code.text, "", port)

func _copy_address(public: bool) -> void:
	var game = _ui.game
	var ip: String = game.router.public_ip if public else game.router.local_ip
	if not ip.is_empty():
		DisplayServer.clipboard_set("%s:%d" % [ip, game.lan.listen_port])

func update_addresses() -> void:
	if not address_row:
		return
	var game = _ui.game
	address_row.visible = _state in ["hosting","host_ready"] and game.lan != null and game.lan.is_host()
	if not address_row.visible:
		return
	var router = game.router
	copy_local.disabled = router.local_ip.is_empty()
	copy_public.disabled = router.public_ip.is_empty()
	lookup.visible = copy_public.disabled and router.status == "LAN uniquement"
	lookup.disabled = router.looking_up
	lookup.text = "RECHERCHE…" if router.looking_up else ("RÉESSAYER" if router.lookup_failed else "CHERCHER IP PUBLIQUE")
	var local: String = "Indisponible" if copy_local.disabled else ("••••" if hide_ip.button_pressed else router.local_ip)
	var public: String = "Indisponible" if copy_public.disabled else ("••••" if hide_ip.button_pressed else router.public_ip)
	address_label.text = "%s · UDP %d  |  IP locale %s  |  IP publique %s" % [router.status,game.lan.listen_port,local,public]

func _input(hint: String, limit: int) -> LineEdit:
	var entry := LineEdit.new()
	entry.custom_minimum_size.y = 44
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.placeholder_text = hint
	entry.max_length = limit
	entry.add_theme_font_override("font", _ui.game.label_font)
	entry.add_theme_font_size_override("font_size", 20)
	var box: StyleBoxFlat = _ui._style(Color("#0b121e"), _ui.SHOWROOM_EDGE, 1, 5)
	box.content_margin_left = 11
	box.content_margin_right = 11
	entry.add_theme_stylebox_override("normal", box)
	entry.add_theme_stylebox_override("focus", _ui._focus())
	return entry


func _check(title: String) -> CheckButton:
	var button := CheckButton.new()
	button.text = title
	button.add_theme_font_override("font", _ui.game.label_font)
	button.add_theme_font_size_override("font_size", 18)
	return button


func open() -> void:
	mode.set_item_text(0,"Chrono Miami" if _ui.game.miami_selected else "Chrono Wangan")
	directory.text = _ui.game.server_browser.directory_url
	dialog.show()
	_ui.game.server_browser.set_browsing(true)


func close() -> void:
	for entry: LineEdit in [room_name, host_code, join_code, directory, direct_ip, direct_code]:
		entry.release_focus()
	dialog.hide()
	_toggle_form(null)
	if _ui.game.server_browser:
		_ui.game.server_browser.set_browsing(false)


func has_keyboard_focus() -> bool:
	return dialog.visible


func set_state(state: String, detail: String = "") -> void:
	_state = state
	var idle := state in ["idle", "error"]
	for choice: Button in _ui.game.car_choices:
		choice.disabled = not idle
	update_addresses()
	direct_button.disabled = not idle
	create_button.disabled = not idle
	host_button.disabled = not idle
	start_button.visible = state in ["hosting", "host_ready"]
	leave_button.visible = not idle
	race_leave_button.visible = state == "racing"
	garage_button.visible = state != "racing"
	status.text = detail
	status.add_theme_color_override("font_color", Color("#ff9786") if state == "error" else _ui.MUTE)
	if not idle:
		_toggle_form(null)
	if state == "racing":
		close()
	elif state == "error" and _ui.game.state == "menu" and not dialog.visible:
		open()
	update_rooms()


func update_rooms() -> void:
	if not dialog.visible or not _ui.game.server_browser:
		return
	var browser = _ui.game.server_browser
	online.disabled = browser.directory_url.is_empty()
	if online.disabled:
		online.button_pressed = false
	_network_status.text = browser.local_status if not browser.local_status.is_empty() else browser.directory_status
	if _network_status.text.is_empty():
		_network_status.text = "LAN + Internet" if not browser.directory_url.is_empty() else "Réseau local"
	var active := {}
	for room: Dictionary in browser.rooms():
		active[room.id] = true
		if not _rows.has(room.id):
			_add_row(room.id)
		var row: Dictionary = _rows[room.id]
		row.name_label.text = room.name
		row.detail.text = ("%s · %s%s" % ["LAN" if room.local else "Internet", "En course" if room.driving else "Lobby",
			" · Privé" if room.private else ""])
		row.mode_label.text = ("Infini" if room.endless else "Chrono") + (" · Miami" if room.get("miami",false) else " · Wangan")
		row.count.text = "%d/%d" % [room.players, Session.CAPACITY]
		row.ping.text = "%d ms" % room.ping if room.ping > 0 else "—"
		row.join.text = "COMPLET" if room.players == Session.CAPACITY else "REJOINDRE"
		row.join.disabled = _state not in ["idle", "error"] or room.players == Session.CAPACITY
		row.room = room
	for id in _rows.keys():
		if not active.has(id):
			_rows[id].panel.queue_free()
			_rows.erase(id)
	_empty.visible = active.is_empty()
	if not active.is_empty():
		open_button.text = "SERVEURS (%d EN LIGNE)   →" % active.size()
		_count_expires = Time.get_ticks_msec() + 12000
	else:
		open_button.text = "SERVEURS   →"
		_count_expires = 0
	_empty.text = "Aucun salon détecté. Tu peux en créer un ou actualiser la liste."


func expire_lobby_count() -> void:
	if _count_expires > 0 and Time.get_ticks_msec() >= _count_expires:
		open_button.text = "SERVEURS   →"
		_count_expires = 0


func _add_row(id: String) -> void:
	var panel: PanelContainer = _ui._panel(Color("#142130"), _ui.SHOWROOM_EDGE, 1, 5, 10, 4)
	_list.add_child(panel)
	var row: HBoxContainer = _ui._row(10)
	panel.add_child(row)
	var identity: VBoxContainer = _ui._column(0)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(identity)
	var name_label: Label = _ui._label("", 23, _ui.WHITE)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(name_label)
	var detail: Label = _ui._label("", 16, _ui.MUTE)
	identity.add_child(detail)
	var labels: Array[Label] = []
	for width in [165, 70, 55]:
		var label: Label = _ui._label("", 19, _ui.WHITE)
		label.custom_minimum_size.x = width
		row.add_child(label)
		labels.append(label)
	var button: Button = _ui._button("REJOINDRE", _pick_room.bind(id), 18, 43)
	button.custom_minimum_size.x = 128
	row.add_child(button)
	_rows[id] = {"panel": panel, "name_label": name_label, "detail": detail, "mode_label": labels[0],
		"count": labels[1], "ping": labels[2], "join": button, "room": {}}


func _toggle_form(form: Control) -> void:
	var show_form := form != null and not form.visible
	for candidate: Control in [create_form, online_form, join_form, direct_form]:
		candidate.visible = candidate == form and show_form


func _configure() -> void:
	var error: Error = _ui.game.server_browser.configure(directory.text)
	if error == OK:
		status.text = "Adresse de l’annuaire enregistrée."
		_toggle_form(null)
	else:
		status.text = "Adresse HTTPS invalide ou enregistrement impossible."
	update_rooms()


func _host() -> void:
	var code := host_code.text if private_room.button_pressed else ""
	if private_room.button_pressed and not _valid_code(code):
		status.text = "Saisis un code de quatre chiffres."
		return
	var name := room_name.text.strip_edges()
	if name.is_empty():
		status.text = "Saisis le nom du salon."
		return
	_ui.lan_host_requested.emit(name, code, mode.selected == 1, online.button_pressed, int(host_port.value))


func _pick_room(id: String) -> void:
	if not _rows.has(id):
		return
	_pending = _rows[id].room
	if not _pending.private:
		_ui.lan_join_requested.emit(_pending.address, "", _pending.id, _pending.port)
		return
	join_code.clear()
	_toggle_form(null)
	_toggle_form(join_form)
	join_code.grab_focus()


func _join_private() -> void:
	if not _valid_code(join_code.text):
		status.text = "Saisis un code de quatre chiffres."
		return
	if _rows.has(_pending.id):
		_ui.lan_join_requested.emit(_pending.address, join_code.text, _pending.id, _pending.port)
		join_code.clear()
	else:
		status.text = "Ce salon n’est plus disponible."


func _valid_code(code: String) -> bool:
	return RegEx.create_from_string("^[0-9]{4}$").search(code) != null
