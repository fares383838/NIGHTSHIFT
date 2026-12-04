extends RefCounted
const RenderQuality = preload("res://render_quality.gd")
## Editorial, left-weighted lobby on the 1280 × 720 game-ui canvas.
## The right-hand vehicle and rooftop are the real 3D showroom.
const Progress = preload("res://driver_progress.gd")
const CYAN := Color("#70f4f3")
const PINK := Color("#f775b7")
const INK := Color("#080d15")
const MUTED := Color("#a3b2c3")
const RULE := Color("#a0b6d02b")
const WHITE := Color("#f4f8fa")
const GARAGE_HELPER := "res://menu_career_garage.gd"
const MIX_KEYS := ["master","engine","effects","music"]


class StageWash extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var dusk := Color("#080c16")
		var left := minf(624.0,w*.51)
		var outer := minf(726.0,w*.62)
		_wash(Rect2(0,0,left,h),Color("#080d18ef"),Color("#0c1323d6"),true)
		_wash(Rect2(left,0,outer-left,h),Color("#0c1323d6"),Color("#0c132300"),true)
		_wash(Rect2(0,0,w,124),Color("#060a11ed"),Color("#080b1200"),false)
		_wash(Rect2(0,h-158,w,158),Color("#0a0c1700"),dusk,false)
		draw_line(Vector2(36,101),Vector2(w-36,101),Color("#bac9e240"),1.0,true)
		draw_line(Vector2(37,101),Vector2(208,101),Color("#70f4f3aa"),1.0,true)
		draw_line(Vector2(w-136,101),Vector2(w-36,101),Color("#f775b76c"),1.0,true)
		draw_line(Vector2(41,h-38),Vector2(w-39,h-38),Color("#a0b6d044"),1.0,true)
		for j in 3:
			var start := Vector2(49.0+9.0*j,99)
			draw_line(start,start+Vector2(6.0,-6.0),Color("#70f4f3ac"),1.0,true)
		# Two registration marks on the frame, never over the vehicle.
		for corner: Vector2 in [Vector2(w-42.0,126.0),Vector2(w-42.0,h-47.0)]:
			draw_line(corner,corner-Vector2(11.0,0.0),Color("#92bacc58"),1.0,true)

	func _wash(rect: Rect2, a: Color,b: Color,x_axis: bool) -> void:
		var p := rect.position
		var q := rect.end
		draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
			PackedColorArray([a,b,b,a] if x_axis else [a,a,b,b]))


class PilotBadge extends Control:
	var rank_tier := 1
	var glow := Color("#70f4f3")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var p := size*.5
		var shape := PackedVector2Array([Vector2(0,-18),Vector2(15,-9),Vector2(15,8),
			Vector2(0,18),Vector2(-15,8),Vector2(-15,-9),Vector2(0,-18)])
		for i in shape.size():
			shape[i] += p
		draw_colored_polygon(shape,Color("#102734"))
		draw_polyline(shape,Color(glow,.76),1.25,true)
		var bands := clampi(rank_tier,1,5)
		for j in bands:
			var base := p+Vector2(0,(float(j)-float(bands-1)*.5)*5.15)
			var flare := PackedVector2Array([base+Vector2(-7,1),base+Vector2(0,-3),
				base+Vector2(7,1),base+Vector2(7,3),base+Vector2(0,0),base+Vector2(-7,3)])
			draw_colored_polygon(flare,glow.lightened(.11))


var ui
var game
var credits: Label
var destination: Button
var wangan_choice: Button
var course_badge: Label
var fixed_title: Label
var fixed_detail: Label
var _xp_bar: ProgressBar
var _xp_tween: Tween
var _pilot_xp: Label
var _rank_label: Label
var _badge: PilotBadge
var _vehicle_badges: HBoxContainer
var _page_tween: Tween
var _last_summary: Dictionary = {}
var _last_car := -1
var _last_page := -1
var _last_route := -1
var _last_graphics := -1
var _last_audio: Dictionary = {}
var _stats: Dictionary = {}
var _mode_buttons: Array[Button] = []
var _settings_buttons: Array[Button] = []
var _settings_panels: Array[Control] = []
var _graphic_presets: Array[Button] = []
var _auto_render: Button
var _mobile_render: Button
var _perf_render: Button
var _render_mode_label: Label
var _audio_sliders: Dictionary = {}
var _audio_displays: Dictionary = {}
var _start: Button
var _audio_knob: ImageTexture
var career_garage: RefCounted
var _home: Control
var _scene_caption: Label
var _scene_rule: ColorRect


func build(controller) -> void:
	ui = controller
	game = ui.game
	game.menu = PanelContainer.new()
	game.menu.name = "MainMenu"
	game.menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.menu.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	game.layout.add_child(game.menu)
	ui._full(game.menu)
	var stage: Control = ui._control()
	stage.name = "LobbyStage"
	game.menu.add_child(stage)
	ui._full(stage)
	var shade := StageWash.new()
	shade.name = "LobbyBackgroundVignette"
	stage.add_child(shade)
	ui._full(shade)

	# Runtime load so an independently edited helper can be tested without
	# creating a preload cycle with the RaceUI and the showroom controller.
	if ResourceLoader.exists(GARAGE_HELPER):
		var script := ResourceLoader.load(GARAGE_HELPER) as GDScript
		if script:
			career_garage = script.new()
	_home = _page(stage,"PlayPage")
	_build_course(_home)
	var garage := _page(stage,"GaragePage")
	if career_garage and career_garage.has_method("build_garage"):
		career_garage.call("build_garage",self,garage)
	if not is_instance_valid(game.selection):
		game.selection = ui._label("",16,MUTED)
		garage.add_child(game.selection)
		game.selection.hide()
	var settings := _page(stage,"SettingsPage")
	_build_settings(settings)
	var career := _page(stage,"CareerPage")
	if career_garage and career_garage.has_method("build_career"):
		career_garage.call("build_career",self,career)
	_build_vehicle(stage)
	_build_header(stage)
	_build_network_entry(stage)
	_build_footer(stage)
	_polish_dialogs.call_deferred()
	refresh()


func _page(stage: Control,page_name: String) -> Control:
	var page: Control = ui._control()
	page.name = page_name
	stage.add_child(page)
	ui._full(page)
	ui.pages.append(page)
	return page


func _build_header(stage: Control) -> void:
	var brand := ui._label("NIGHTSHIFT",38,WHITE,true) as Label
	place(stage,brand,Rect2(43,15,233,54))
	tag(stage,"AFTER HOURS / ÉDITION PILOTE",Rect2(47,66,235,16),MUTED,12)
	var by_page: Array[Button] = []
	by_page.resize(4)
	var icons := [preload("res://assets/lobby/play.svg"),preload("res://assets/lobby/garage.svg"),
		preload("res://assets/lobby/settings.svg"),preload("res://assets/lobby/trophy.svg")]
	var positions := [Vector2(285,123),Vector2(417,104),Vector2(643,113),Vector2(530,104)]
	var names := ["ACCUEIL","GARAGE","RÉGLAGES","CARRIÈRE"]
	for page_index in 4:
		var tab := button(names[page_index],ui._show_page.bind(page_index),18,45)
		tab.name=["PlayTab","GarageTab","SettingsTab","CareerTab"][page_index]
		tab.toggle_mode = true
		tab.icon = icons[page_index]
		tab.add_theme_constant_override("icon_max_width",16)
		tab.add_theme_constant_override("h_separation",7)
		place(stage,tab,Rect2(positions[page_index].x,31,positions[page_index].y,45))
		by_page[page_index] = tab
	for tab in by_page:
		ui.tabs.append(tab)

	var servers := button("SERVEURS",ui.lan_panel.open,17,45)
	servers.name = "ServersTab"
	servers.icon = preload("res://assets/lobby/network.svg")
	servers.add_theme_constant_override("icon_max_width",16)
	place(stage,servers,Rect2(766,31,110,45))

	var card := panel(stage,Rect2(895,17,341,69),Color("#70f4f365"))
	card.name="PilotProfile"
	_badge=PilotBadge.new()
	place(card,_badge,Rect2(8,12,39,43))
	_rank_label=ui._label("",17,WHITE)
	_rank_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_rank_label.name="PilotRank"
	place(card,_rank_label,Rect2(55,7,177,23))
	_pilot_xp=ui._label("",12,MUTED)
	_pilot_xp.name="PilotXPText"
	place(card,_pilot_xp,Rect2(55,29,177,16))
	_xp_bar=ProgressBar.new()
	_xp_bar.name="PilotXPBar"
	_xp_bar.show_percentage=false
	_xp_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_xp_bar.add_theme_stylebox_override("background",ui._style(Color("#304052"),Color.TRANSPARENT,0,2))
	var lit: StyleBoxFlat=ui._style(CYAN,Color.TRANSPARENT,0,2)
	lit.shadow_color=Color("#42f7fb66")
	lit.shadow_size=3
	_xp_bar.add_theme_stylebox_override("fill",lit)
	place(card,_xp_bar,Rect2(55,52,170,5))
	_line(card,Rect2(236,13,1,44))
	var cash: Label=ui._label("CASH",12,PINK)
	cash.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	place(card,cash,Rect2(246,6,81,18))
	credits=ui._label("0",24,WHITE)
	credits.name="Credits"
	credits.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	credits.tooltip_text="Cash gagné en course"
	credits.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	place(card,credits,Rect2(244,26,84,30))


func _build_course(page: Control) -> void:
	tag(page,"01  /  CONDUITE LIBRE",Rect2(48,121,207,24),CYAN,15)
	place(page,ui._label("PRENDS LA",66,WHITE,true),Rect2(43,143,455,71))
	place(page,ui._label("ROUTE.",77,CYAN,true),Rect2(43,198,462,77))
	_line(page,Rect2(48,278,474,1))
	course_badge=ui._label("",15,MUTED)
	place(page,course_badge,Rect2(48,287,472,23))

	var locations:=ButtonGroup.new()
	destination=button("MIAMI",_choose_course.bind(true),23,48)
	destination.name="CourseSelector"
	destination.icon=preload("res://assets/lobby/miami-preview.jpg")
	destination.add_theme_constant_override("icon_max_width",48)
	destination.tooltip_text="Floride · Ocean Drive et Brickell"
	destination.toggle_mode=true
	destination.button_group=locations
	place(page,destination,Rect2(48,316,230,48))
	wangan_choice=button("WANGAN",_choose_course.bind(false),23,48)
	wangan_choice.name="WanganChoice"
	wangan_choice.tooltip_text="Japon · Autoroute de la baie de Yokohama"
	wangan_choice.toggle_mode=true
	wangan_choice.button_group=locations
	place(page,wangan_choice,Rect2(288,316,234,48))

	var modes:=ButtonGroup.new()
	for i in 2:
		var infinite:=i==1
		var mode:=button("",game.set_solo_route.bind(infinite),18,72)
		mode.name="EndlessRoute" if infinite else "FixedRoute"
		mode.toggle_mode=true
		mode.button_group=modes
		mode.accessibility_name="Mode infini" if infinite else "Contre-la-montre"
		place(page,mode,Rect2(48+240*i,376,234,74))
		_mode_buttons.append(mode)
		var title:=ui._label("MODE INFINI" if infinite else "CONTRE-LA-MONTRE",22,WHITE,true) as Label
		place(mode,title,Rect2(11,7,194,30))
		var detail:=ui._label("Ville procédurale · Sans fin" if infinite else "",15,MUTED) as Label
		place(mode,detail,Rect2(12,40,204,21))
		var index:=ui._label("02" if infinite else "01",13,CYAN) as Label
		index.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		place(mode,index,Rect2(191,11,30,22))
		if not infinite:
			fixed_title=title
			fixed_detail=detail

	game.traffic_option=CheckButton.new()
	game.traffic_option.name="TrafficToggle"
	ui._configure_showroom_switch(game.traffic_option,"Trafic")
	game.traffic_option.button_pressed=game.traffic_enabled
	game.traffic_option.toggled.connect(func(on: bool) -> void:
		game.traffic_enabled=on
		game._refresh_record()
	)
	_place_switch(page,game.traffic_option,Rect2(48,462,142,40))
	var descriptors: Array = [["Arcade",game.arcade_enabled,game.set_arcade_enabled],
		["Poursuites",game.pursuit_enabled,game.set_pursuit_enabled]]
	for i in descriptors.size():
		var entry: Array = descriptors[i]
		var toggle:=CheckButton.new()
		ui._configure_showroom_switch(toggle,entry[0])
		toggle.button_pressed=entry[1]
		toggle.toggled.connect(entry[2])
		_place_switch(page,toggle,Rect2(206+i*157,462,142,40))

	game.record_label=ui._label("",15,Color("#c1d5e0"))
	place(page,game.record_label,Rect2(50,509,464,24))
	_start=button("LANCER LA COURSE   →",game._start_from_menu,24,55,true)
	_start.name="StartSolo"
	_start.accessibility_name="Lancer la course solo"
	place(page,_start,Rect2(51,544,271,55))
	tag(page,"SOLO  /  MEILLEURES PERFORMANCES",Rect2(49,617,326,19),MUTED,12)
	for i in 3:
		var key: String=["best_distance_m","best_score","best_overtakes"][i]
		var title: String=["DISTANCE","SCORE","DOUBLÉS"][i]
		var x:=49+158*i
		place(page,ui._label(title,12,MUTED),Rect2(x,639,145,16))
		var value: Label=ui._label("—",20,WHITE)
		value.name=key
		_stats[key]=value
		place(page,value,Rect2(x,655,148,23))


func _place_switch(page: Control,toggle: CheckButton,rect: Rect2) -> void:
	toggle.add_theme_font_size_override("font_size",17)
	toggle.custom_minimum_size=Vector2(rect.size.x-21.0,38.0)
	var shell:=panel(page,rect,RULE)
	place(shell,toggle,Rect2(10,0,rect.size.x-21,rect.size.y))


func _build_network_entry(stage: Control) -> void:
	# Keep the LAN controller's actual button and refresh handling. The
	# wrapper is only restyled/repositioned, not a second fake navigation.
	ui.lan_panel.build_entry(ui,stage)
	var action: Button = ui.lan_panel.open_button
	var stack := action.get_parent()
	var card := stack.get_parent() as PanelContainer
	for child in stack.get_children():
		if child != action:
			child.hide()
	card.reparent(_home,false)
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	ui._pin(card,Control.PRESET_TOP_LEFT,Rect2(337,544,185,55))
	action.custom_minimum_size=Vector2(0,55)
	action.text="MULTIJOUEUR"
	action.icon=preload("res://assets/lobby/network.svg")
	action.add_theme_font_size_override("font_size",16)
	action.add_theme_constant_override("icon_max_width",15)
	action.add_theme_constant_override("h_separation",6)
	action.tooltip_text="Serveurs en ligne · Réseau local · Connexion IP"
	_surface(action)


func _build_vehicle(stage: Control) -> void:
	_scene_caption=tag(stage,"",Rect2(949,125,287,24),PINK,15)
	_scene_caption.name="BackdropCaption"
	_scene_rule=ColorRect.new()
	_scene_rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(stage,_scene_rule,Rect2(1088,153,148,1))
	var rail:=panel(stage,Rect2(789,589,447,76),Color("#a1c9d060"))
	rail.name="CurrentVehicle"
	var header: Label=ui._label("VÉHICULE ACTUEL",12,CYAN)
	place(rail,header,Rect2(15,7,337,18))
	ui.preview_name=ui._label("",25,WHITE,true)
	ui.preview_name.name="CurrentVehicleName"
	ui.preview_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	place(rail,ui.preview_name,Rect2(13,23,417,30))
	_vehicle_badges=ui._row(7)
	place(rail,_vehicle_badges,Rect2(15,52,417,17))


func _build_footer(stage: Control) -> void:
	place(stage,ui._label("NS  //  NIGHTSHIFT",13,Color("#c0cddd")),Rect2(48,689,235,18))
	place(stage,ui._label("AUTOBAHN  /  AFTER DARK",13,Color("#8297ad")),Rect2(546,689,219,18))
	var patch: Label = ui._label("VER. %s" % ProjectSettings.get_setting("application/config/version"),13,MUTED)
	patch.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	place(stage,patch,Rect2(1045,689,185,18))


func _build_settings(page: Control) -> void:
	tag(page,"04  /  ATELIER DU PILOTE",Rect2(48,122,222,22),PINK,15)
	place(page,ui._label("RÉGLAGES",65,WHITE,true),Rect2(43,145,474,77))
	var topics:=ButtonGroup.new()
	for i in 3:
		var b:=button(["GRAPHISMES","AUDIO","CONTRÔLES"][i],_choose_settings.bind(i),17,45)
		b.name=["GraphicsSection","AudioSection","ControlsSection"][i]
		b.toggle_mode=true
		b.button_group=topics
		place(page,b,Rect2(48+160*i,231,154,45))
		_settings_buttons.append(b)
		var body:=panel(page,Rect2(48,289,474,336),Color("#70f4f343"))
		body.name=["GraphicsSettings","AudioSettings","ControlsSettings"][i]
		_settings_panels.append(body)
	_build_graphics(_settings_panels[0])
	_build_audio(_settings_panels[1])
	_build_controls(_settings_panels[2])
	_choose_settings(0)


func _choose_settings(i: int) -> void:
	for n in _settings_panels.size():
		_settings_panels[n].visible=n==i
		_settings_buttons[n].set_pressed_no_signal(n==i)


func _build_graphics(body: Control) -> void:
	place(body,ui._label("IMAGE & PERFORMANCE",29,WHITE,true),Rect2(17,14,432,38))
	place(body,ui._label("Choisis un préréglage ou règle chaque effet.",17,MUTED),Rect2(19,54,440,25))
	_render_mode_label=tag(body,"PROFIL AU LANCEMENT",Rect2(19,93,432,23),CYAN,14)
	var presets := ButtonGroup.new()
	for i in 3:
		var item:=button(["PERFORMANCE","PC ÉLEVÉ","PC ULTRA"][i],game.set_graphics_preset.bind(i),17,46)
		item.toggle_mode=true
		item.button_group=presets
		item.name="QuickGraphicsPreset%d" % i
		item.disabled=RenderQuality.is_mobile_profile()
		_graphic_presets.append(item)
		place(body,item,Rect2(18+147*i,124,138,46))
	_line(body,Rect2(18,190,436,1))
	_auto_render=button("AUTO",game.set_render_quality_mode.bind(0),16,42)
	_auto_render.name="QuickRenderAuto"
	_auto_render.toggle_mode=true
	_auto_render.disabled=RenderQuality.is_mobile_profile()
	place(body,_auto_render,Rect2(18,201,97,42))
	_mobile_render=button("MOBILE OPTIMISÉ",game.set_render_quality_mode.bind(3),16,42)
	_mobile_render.name="QuickRenderMobile"
	_mobile_render.toggle_mode=true
	place(body,_mobile_render,Rect2(124,201,200,42))
	_perf_render=button("COMPTEUR FPS",_toggle_fps,16,42)
	_perf_render.name="QuickRenderFPS"
	_perf_render.toggle_mode=true
	place(body,_perf_render,Rect2(333,201,121,42))
	var advanced:=button("OPTIONS GRAPHIQUES   →",ui.graphics_menu.open,19,49)
	advanced.name="OpenGraphics"
	place(body,advanced,Rect2(18,253,436,49))


func _toggle_fps() -> void:
	game.set_performance_overlay_enabled(_perf_render.button_pressed)


func _build_audio(body: Control) -> void:
	place(body,ui._label("MIXAGE",29,WHITE,true),Rect2(17,14,216,39))
	ui.sound_setting=CheckButton.new()
	ui.sound_setting.name="MasterSoundToggle"
	ui._configure_showroom_switch(ui.sound_setting,"Son du jeu")
	ui.sound_setting.custom_minimum_size.x=125
	ui.sound_setting.button_pressed=game.sound_enabled
	ui.sound_setting.toggled.connect(ui._set_audio)
	place(body,ui.sound_setting,Rect2(304,13,150,42))
	_line(body,Rect2(18,60,437,1))
	var default_values: Variant = game.get("audio_mix")
	var names := ["Global","Moteur","Effets","Musique"]
	for i in MIX_KEYS.size():
		var key: String = MIX_KEYS[i]
		var row:=72+i*51
		place(body,ui._label(names[i],18,WHITE),Rect2(19,row,119,38))
		var slider:=HSlider.new()
		slider.name="AudioMix"+key.capitalize()
		slider.accessibility_name="Volume "+names[i]
		slider.min_value=0.0
		slider.max_value=1.0
		slider.step=.01
		slider.value=float(default_values.get(key,1.0)) if default_values is Dictionary else 1.0
		_style_audio_slider(slider)
		place(body,slider,Rect2(141,row,249,38))
		var number_label: Label=ui._label("%d %%" % roundi(slider.value*100.0),17,CYAN)
		number_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		place(body,number_label,Rect2(390,row,64,38))
		_audio_sliders[key]=slider
		_audio_displays[key]=number_label
		slider.value_changed.connect(_audio_changed.bind(key))
	place(body,ui._label("Les volumes sont mémorisés pour tes prochaines sessions.",15,MUTED),Rect2(20,290,430,23))


func _style_audio_slider(slider: HSlider) -> void:
	var track: StyleBoxFlat=ui._style(Color("#293646"),Color.TRANSPARENT,0,3)
	var fill: StyleBoxFlat=ui._style(Color("#479caa"),Color.TRANSPARENT,0,3)
	var hot: StyleBoxFlat=ui._style(CYAN,Color.TRANSPARENT,0,3)
	for box: StyleBoxFlat in [track,fill,hot]:
		box.content_margin_top=3.0
		box.content_margin_bottom=3.0
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",hot)
	slider.add_theme_stylebox_override("focus",ui._style(Color.TRANSPARENT,Color("#70f4f3a5"),1,4))
	if _audio_knob==null:
		var pixels:=Image.create_empty(22,22,false,Image.FORMAT_RGBA8)
		for y in 22:
			for x in 22:
				var p:=Vector2(x+.5,y+.5)
				var d:=p.distance_to(Vector2(11.0,11.0))
				var c:=Color("#e6feff") if d<6.2 else CYAN
				c.a=clampf(8.7-d,0.0,1.0)
				pixels.set_pixel(x,y,c)
		_audio_knob=ImageTexture.create_from_image(pixels)
	slider.add_theme_icon_override("grabber",_audio_knob)
	slider.add_theme_icon_override("grabber_highlight",_audio_knob)
	slider.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND


func _audio_changed(value: float,key: String) -> void:
	_audio_displays[key].text="%d %%" % roundi(value*100.0)
	if game.has_method("set_audio_mix"):
		game.call("set_audio_mix",key,value)


func _build_controls(body: Control) -> void:
	place(body,ui._label("CONDUITE & CAMÉRA",28,WHITE,true),Rect2(17,13,436,40))
	var assists:=CheckButton.new()
	assists.name="DrivingAssists"
	ui._configure_showroom_switch(assists,"ABS et antipatinage")
	assists.button_pressed=game.assists_enabled
	assists.toggled.connect(game.set_assists_enabled)
	place(body,assists,Rect2(19,53,432,40))
	tag(body,"CAMÉRA AU DÉPART",Rect2(19,100,430,21),CYAN,14)
	for i in ui.CAMERA_NAMES.size():
		var view:=button(ui.CAMERA_NAMES[i],ui._choose_camera.bind(i),17,42)
		view.name="StartCamera%d" % i
		view.toggle_mode=true
		view.set_pressed_no_signal(i==game.camera_preference)
		ui.camera_choices.append(view)
		place(body,view,Rect2(18+i*110,128,104,42))
	_line(body,Rect2(18,187,438,1))
	var bindings := [
		["Z  /  S", "Accélérer / Reculer"], ["Q  /  D", "Direction"],
		["C  /  E","Caméra / Phares"], ["T  /  Y","Clignotants"],
		["ESPACE","Vue arrière (maintenir)"]]
	for i in bindings.size():
		var y:=196+i*23
		place(body,ui._label(bindings[i][0],15,CYAN),Rect2(20,y,109,23))
		place(body,ui._label(bindings[i][1],17,MUTED),Rect2(134,y,306,23))


func _choose_course(florida: bool) -> void:
	if florida!=game.miami_selected:
		game.toggle_course()
	refresh()


func refresh() -> void:
	if not is_instance_valid(game) or not is_instance_valid(_start):
		return
	if is_instance_valid(_scene_caption):
		var on_home:=_last_page<=0
		_scene_caption.visible=_last_page!=2
		_scene_rule.visible=_scene_caption.visible
		_scene_caption.text=("•  MIAMI" if game.miami_selected else "•  WANGAN")+"   /   CAMÉRA EN DIRECT" \
			if on_home else "•  TOIT DE MIAMI   /   SHOWROOM"
		_scene_caption.add_theme_color_override("font_color",CYAN if on_home else PINK)
		_scene_rule.color=Color("#62e9ec88") if on_home else Color("#f775b77b")
	var route_key: int = int(game.miami_selected)*2+int(game.endless_selected)
	if route_key!=_last_route:
		_last_route=route_key
		destination.set_pressed_no_signal(game.miami_selected)
		wangan_choice.set_pressed_no_signal(not game.miami_selected)
		for i in _mode_buttons.size():
			_mode_buttons[i].set_pressed_no_signal(bool(i)==game.endless_selected)
		course_badge.text="FLORIDE   //   OCEAN DRIVE · BRICKELL" if game.miami_selected else "JAPON   //   BAIE DE YOKOHAMA"
		fixed_title.text="CHRONO MIAMI" if game.miami_selected else "CHRONO WANGAN"
		fixed_detail.text="4,68 km · Ocean Drive" if game.miami_selected else "3,48 km · Chrono d’origine"
	var car_changed: bool = _last_car!=game.selected
	if car_changed:
		_last_car=game.selected
		_refresh_vehicle()
	_refresh_settings()
	if game.progression==null:
		return
	var summary: Dictionary = game.progression.summary()
	if summary==_last_summary and not car_changed:
		return
	_last_summary=summary.duplicate(true)
	_update_profile(summary)
	if career_garage and career_garage.has_method("refresh"):
		career_garage.call("refresh",self)


func _refresh_vehicle() -> void:
	var info: Dictionary=game.CAR_DATA[game.selected]
	ui.preview_name.text="%s (%s)" % [str(info.title).to_upper(),info.get("display_code",info.code)]
	for old: Node in _vehicle_badges.get_children():
		_vehicle_badges.remove_child(old)
		old.queue_free()
	var tags:=PackedStringArray(info.badges) if info.has("badges") else str(info.tag).split(" · ")
	if info.code=="GOLF_R":
		tags=PackedStringArray(["Classe A","AWD","4MOTION"])
	for i in mini(tags.size(),3):
		var badge: PanelContainer=ui._panel(Color("#75466853") if i==0 else Color("#4c63743d"),
			Color("#f775b770") if i==0 else RULE,1,3,7,0)
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_vehicle_badges.add_child(badge)
		badge.add_child(ui._label(tags[i],13,Color("#ffd5e9") if i==0 else WHITE))


func _refresh_settings() -> void:
	if _settings_panels.size()<3 or not _settings_panels[0].get_parent().visible:
		return
	var state: Dictionary=game.graphics_options
	var requested: int=game.render_quality_mode
	var mobile: bool=game.mobile_profile>=0
	var automatic:=requested==RenderQuality.Mode.AUTO and not mobile
	var effective: int=RenderQuality.auto_mode() if automatic else requested
	if mobile:
		effective=RenderQuality.Mode.MOBILE_OPTIMIZED
	var shown_mode: String=RenderQuality.MODE_NAMES[effective]
	_render_mode_label.text=("AUTO   →   "+shown_mode if automatic else "PROFIL ACTIF   /   "+shown_mode).to_upper()
	_auto_render.set_pressed_no_signal(automatic)
	_mobile_render.set_pressed_no_signal(mobile)
	_perf_render.set_pressed_no_signal(game.performance_overlay_enabled)
	var preset: int=-1
	if not mobile:
		preset=int(state.get("high_end",1))
	if preset!=_last_graphics:
		_last_graphics=preset
		for i in _graphic_presets.size():
			_graphic_presets[i].set_pressed_no_signal(i==preset)
	var values: Variant=game.get("audio_mix")
	if values is Dictionary and values!=_last_audio:
		_last_audio=values.duplicate()
		for key in MIX_KEYS:
			var next:=float(values.get(key,1.0))
			_audio_sliders[key].set_value_no_signal(next)
			_audio_displays[key].text="%d %%" % roundi(next*100.0)


func _update_profile(summary: Dictionary) -> void:
	var level: int=game.progression.pilot_level()
	var earned: int=maxi(0,int(summary.get("xp",0))-Progress.level_start(level))
	var threshold:=Progress.xp_for_next_level(level)
	var rank: Dictionary=Progress.rank_at(level)
	var rank_text:=str(rank.get("name","PILOTE")).to_upper()
	credits.text=number(int(summary.get("credits",0)))
	credits.add_theme_font_size_override("font_size",24 if credits.text.length()<7 else 20)
	_rank_label.text="NIV. %d  ·  %s" % [level,rank_text]
	_rank_label.tooltip_text=rank_text
	_pilot_xp.text="%s / %s XP" % [number(earned),number(threshold)]
	_badge.rank_tier=1+maxi(0,["I","II","III","IV","V"].find(str(rank.get("mark","I"))))
	_badge.glow=rank.get("color",CYAN)
	_badge.queue_redraw()
	var next_value:=float(earned)
	if int(_xp_bar.max_value)!=threshold or absf(_xp_bar.value-next_value)>.001:
		if _xp_tween!=null and _xp_tween.is_valid():
			_xp_tween.kill()
		_xp_bar.max_value=threshold
		_xp_tween=ui.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_xp_tween.tween_property(_xp_bar,"value",next_value,.42)
	_stats["best_distance_m"].text=("%.2f KM" % (float(summary.get("best_distance_m",0.0))/1000.0)).replace(".",",")
	for key in ["best_score","best_overtakes"]:
		_stats[key].text=number(int(summary.get(key,0)))


func animate_page(index: int) -> void:
	if index<0 or index>=ui.pages.size():
		return
	if _page_tween!=null and _page_tween.is_valid():
		_page_tween.kill()
	for page: Control in ui.pages:
		page.modulate=Color.WHITE
		page.offset_left=0.0
		page.offset_right=0.0
	var target: Control=ui.pages[index]
	if _last_page!=index:
		_last_page=index
		if career_garage and career_garage.has_method("page_entered"):
			career_garage.call("page_entered",self,str(target.name))
	target.modulate.a=.45
	target.offset_left=7.0
	target.offset_right=7.0
	_page_tween=ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(target,"modulate:a",1.0,.17)
	_page_tween.tween_property(target,"offset_left",0.0,.17)
	_page_tween.tween_property(target,"offset_right",0.0,.17)
	refresh()


func panel(parent: Control,rect: Rect2,accent := Color.TRANSPARENT) -> Panel:
	var shell:=Panel.new()
	shell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var border:=RULE if accent.a==0.0 else accent
	var fill: StyleBoxFlat=ui._style(Color("#0c1421ec"),border,1,5)
	fill.shadow_color=Color("#01050b90")
	fill.shadow_size=6
	shell.add_theme_stylebox_override("panel",fill)
	place(parent,shell,rect)
	return shell


func tag(parent: Control,message: String,rect: Rect2,tint := CYAN,size := 14) -> Label:
	var label: Label=ui._label(message,size,tint)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	place(parent,label,rect)
	return label


func button(message: String,action: Callable,size := 18,height := 46,primary := false) -> Button:
	var widget: Button=ui._button(message,action,size,height,primary)
	_surface(widget,primary)
	if primary:
		widget.add_theme_font_override("font",game.display_font)
	return widget


func _surface(widget: Button,accent := false) -> void:
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var active: bool=state in ["pressed","hover_pressed"]
		var hot: bool=active or state=="hover"
		var fill:=Color("#111b29e8")
		var edge:=RULE
		var text:=WHITE
		if accent:
			fill=CYAN.lightened(.17) if hot else CYAN
			edge=fill
			text=INK
		elif active:
			fill=Color("#1a3e4bec")
			edge=Color("#70f4f3d9")
			text=CYAN
		elif hot:
			fill=Color("#1c2a3dec")
			edge=Color("#96c2d594")
		if state=="disabled":
			fill=Color("#101722d3")
			edge=RULE
			text=MUTED
		var skin: StyleBoxFlat=ui._style(fill,edge,1,4)
		skin.content_margin_left=8.0
		skin.content_margin_right=8.0
		if accent:
			skin.skew=Vector2(-.085,0.0)
			skin.shadow_color=Color("#32f3f660") if hot else Color("#27c0d03e")
			skin.shadow_size=9 if hot else 6
		elif active:
			skin.border_width_bottom=2
		widget.add_theme_stylebox_override(state,skin)
		var key: String="font_color" if state=="normal" else "font_"+str(state)+"_color"
		widget.add_theme_color_override(key,text)
	widget.add_theme_color_override("font_focus_color",INK if accent else WHITE)
	widget.add_theme_stylebox_override("focus",ui._style(Color.TRANSPARENT,CYAN,2,4))
	widget.add_theme_color_override("icon_pressed_color",CYAN)


func _line(parent: Control,rect: Rect2,color := RULE) -> void:
	var line:=ColorRect.new()
	line.color=color
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place(parent,line,rect)


func place(parent: Control,child: Control,rect: Rect2) -> void:
	parent.add_child(child)
	ui._pin(child,Control.PRESET_TOP_LEFT,rect)


func number(value: int) -> String:
	var digits:=str(absi(value))
	var result:=""
	for index in digits.length():
		if index>0 and (digits.length()-index)%3==0:
			result+=" "
		result+=digits[index]
	return ("-" if value<0 else "")+result


func _number(value: int) -> String:
	return number(value)


func _polish_dialogs() -> void:
	if not is_instance_valid(ui) or not is_instance_valid(ui.lan_panel.dialog):
		return
	var browser: PanelContainer=ui.lan_panel.dialog
	browser.add_theme_stylebox_override("panel",ui._style(Color("#060915ed"),Color.TRANSPARENT,0,0))
	if browser.get_child_count()==0:
		return
	var stage:=browser.get_child(0)
	if stage.get_child_count()==0:
		return
	var window:=stage.get_child(0) as PanelContainer
	if window==null:
		return
	var skin: StyleBoxFlat=ui._style(Color("#0d1726f7"),Color("#71e8ee8c"),1,7)
	skin.border_width_top=2
	skin.content_margin_left=22
	skin.content_margin_right=22
	skin.content_margin_top=16
	skin.content_margin_bottom=16
	skin.shadow_color=Color("#00c6e43b")
	skin.shadow_size=12
	window.add_theme_stylebox_override("panel",skin)


func offer_car(index: int) -> void:
	if index<0 or index>=game.CAR_DATA.size():
		return
	var model: Dictionary=game.CAR_DATA[index]
	var code:=str(model.code)
	if not Progress.PREVIOUS_CAR.has(code):
		return
	var previous: String=Progress.PREVIOUS_CAR[code]
	var price: int=int(Progress.CAR_PRICES[code])
	var balance: int=int(game.progression.summary().credits)
	var eligible: bool=not game.progression.has_method("unlocked") or bool(game.progression.call("unlocked","car",code))
	var available: bool=eligible and game.progression.owns_car(previous) and balance>=price
	if game.progression.has_method("can_buy_car"):
		available=bool(game.progression.call("can_buy_car",code))
	var dialog:=ConfirmationDialog.new()
	dialog.title=str(model.title)
	dialog.dialog_text="Prix : %s CR     Solde : %s CR" % [number(price),number(balance)]
	if not eligible:
		var level: int=int(game.progression.call("car_level",code)) if game.progression.has_method("car_level") else 1
		dialog.dialog_text+="\nDisponible à partir du niveau %d." % level
	elif not game.progression.owns_car(previous):
		dialog.dialog_text+="\nDébloque d’abord %s." % previous
	elif balance<price:
		dialog.dialog_text+="\nIl manque %s CR." % number(price-balance)
	dialog.ok_button_text="ACHETER"
	dialog.cancel_button_text="RETOUR"
	dialog.get_ok_button().disabled=not available
	ui.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		var error: Error=game.progression.buy_car(code,game._write_save)
		if error==OK:
			game.request_menu_car(index)
		else:
			game._show_save_status("Achat impossible · "+error_string(error))
	)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free()
	)
	dialog.popup_centered()
