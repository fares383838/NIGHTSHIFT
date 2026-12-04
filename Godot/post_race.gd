extends ColorRect

const Progress = preload("res://driver_progress.gd")
const ICE := Color("#70f4f3")
const PINK := Color("#f775b7")
const WHITE := Color("#f1f5fb")
const DIM := Color("#afbecf")
const GLASS := Color("#080e17ec")
const CARD := Color("#0c1722e8")
const LINE := Color("#3d5d735e")
const DEEP_INK := Color("#061119")
const FINISH_LOGO := "NIGHTSHIFT   /   RAPPORT DU PILOTE"
const LEVEL_NOTES: Array[float] = [523.25,659.25,783.99]
const VISIBLE_CONTRIBUTIONS := 5

class Veil extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _wash(rect: Rect2, near: Color, far: Color, sideways: bool) -> void:
		var tl:=rect.position
		var tr:=rect.position+Vector2(rect.size.x,0)
		var bl:=rect.position+Vector2(0,rect.size.y)
		var br:=rect.end
		var colors:=PackedColorArray([near,far,far,near] if sideways else [near,near,far,far])
		draw_polygon(PackedVector2Array([tl,tr,br,bl]),colors)

	func _draw() -> void:
		_wash(Rect2(0,0,size.x*.40,size.y),Color("#00c8da18"),Color("#00c8da00"),true)
		_wash(Rect2(size.x*.59,0,size.x*.41,size.y),Color("#f775b700"),Color("#bd367e17"),true)
		_wash(Rect2(0,0,size.x,120),Color("#03070bab"),Color("#03070b00"),false)
		_wash(Rect2(0,size.y-112,size.x,112),Color("#03070b00"),Color("#03070bc2"),false)
		for edge: float in [1.0,-1.0]:
			var x := 36.0 if edge>0.0 else size.x-36.0
			var y := 47.0 if edge>0.0 else size.y-48.0
			var mark := Color("#70f4f368") if edge>0.0 else Color("#f775b765")
			draw_line(Vector2(x,y),Vector2(x+34.0*edge,y),mark,1.5,true)
			draw_line(Vector2(x,y),Vector2(x,y+21.0*edge),mark,1.5,true)
			for i in 3:
				var p:=Vector2(x+float(i+1)*8.0*edge,y+9.0*edge)
				draw_line(p,p+Vector2(4.0,5.0)*edge,mark,1.0,true)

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
var garage: Button
var scroll: ScrollContainer
var receipt := {}
var clock := 0.0
var duration := 0.0
var last_level := 1
var chime := AudioStreamPlayer.new()
var _sheet: PanelContainer
var _mode: Label
var _active_caption: Label
var _wall_caption: Label
var _loot_panel: PanelContainer
var _next_panel: PanelContainer
var _metrics: Array[Label] = []
var _metric_tags: Array[Label] = []
var _gain_hint: Label
var _reward: Label
var _reward_detail: Label
var _reward_condition: Label
var _progress_box: PanelContainer
var _progress_fill: StyleBoxFlat
var _hud_gain_cash := 0
var _hud_gain_xp := 0
var _last_printed_xp := -1
var _level_pulse := 0.0
var _start_level := 1
var _start_xp := 0
var _end_xp := 0
var _crossings := 0
var _shown_level := -1
var _track_flash: ColorRect
var _panel_outline: StyleBoxFlat
var _chime_last_at := -5.0
var _shown := false

func build(controller) -> void:
	ui = controller
	game = ui.game
	name = "PostRace"
	color = Color("#040810b7")
	mouse_filter = Control.MOUSE_FILTER_STOP
	ui._full(self)
	visibility_changed.connect(_visibility_sync)
	add_child(chime)
	chime.name = "LevelUpChime"
	chime.volume_db = -20.0
	if AudioServer.get_bus_index(&"Nightshift Interface")>=0:
		chime.bus=&"Nightshift Interface"

	var veil := Veil.new()
	add_child(veil)
	ui._full(veil)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	ui._full(center)
	_sheet = _panel(GLASS,Color("#59748a90"),12,22,17)
	_sheet.name = "RunReceipt"
	_sheet.custom_minimum_size.x = 1090
	resized.connect(_fit_width)
	_panel_outline = _sheet.get_theme_stylebox("panel") as StyleBoxFlat
	center.add_child(_sheet)

	var stack: VBoxContainer = ui._column(9)
	_sheet.add_child(stack)
	var ribbon: HBoxContainer = ui._row(9)
	stack.add_child(ribbon)
	var accent := ColorRect.new()
	accent.color = ICE
	accent.custom_minimum_size = Vector2(3,14)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(accent)
	ribbon.add_child(_label(FINISH_LOGO,17,ICE))
	ribbon.add_child(ui._stretch())
	_mode = _label("",16,DIM)
	_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mode.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mode.custom_minimum_size.x=197
	ribbon.add_child(_mode)

	headline = _label("",54,WHITE,true)
	headline.name = "FinishTitle"
	headline.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(headline)

	var summary: HBoxContainer = ui._row(14)
	stack.add_child(summary)
	var telemetry: VBoxContainer = ui._column(6)
	telemetry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_child(telemetry)
	var metrics_header: HBoxContainer = ui._row(9)
	telemetry.add_child(metrics_header)
	metrics_header.add_child(_label("TÉLÉMÉTRIE",18,ICE))
	metrics_header.add_child(ui._stretch())
	stats = _label("",15,DIM)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats.mouse_filter = Control.MOUSE_FILTER_PASS
	stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats.custom_minimum_size.x = 138
	metrics_header.add_child(stats)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	telemetry.add_child(grid)
	var labels := ["DISTANCE", "VITESSE DE POINTE", "TEMPS EN COURSE", "FRÔLEMENTS", "MEILLEUR COMBO", "VITESSE MOYENNE"]
	for i in labels.size():
		var tile := _panel(CARD,LINE,6,9,5)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(132,70)
		grid.add_child(tile)
		var lane: VBoxContainer = ui._column(0)
		tile.add_child(lane)
		var caption := _label(labels[i],16,DIM)
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lane.add_child(caption)
		_metric_tags.append(caption)
		var value := _label("—",32,PINK if i==4 else (ICE if i==1 else WHITE),true)
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lane.add_child(value)
		_metrics.append(value)

	var times := _panel(Color("#0b1621d9"),LINE,6,9,5)
	times.custom_minimum_size.y=30
	telemetry.add_child(times)
	var beat: HBoxContainer = ui._row(8)
	times.add_child(beat)
	_active_caption=_label("",16,DIM)
	beat.add_child(_active_caption)
	_active_caption.mouse_filter=Control.MOUSE_FILTER_PASS
	beat.add_child(ui._stretch())
	_wall_caption=_label("",16,DIM)
	_wall_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	beat.add_child(_wall_caption)

	var loot := _panel(Color("#101924ee"),LINE,7,12,8)
	loot.custom_minimum_size = Vector2(355,0)
	_loot_panel=loot
	summary.add_child(loot)
	var loot_stack: VBoxContainer = ui._column(2)
	loot.add_child(loot_stack)
	loot_stack.add_child(_label("DÉTAIL DES GAINS",18,ICE))
	scroll = ScrollContainer.new()
	scroll.name = "RewardBreakdown"
	scroll.custom_minimum_size.y = 124
	# Exact visible row height. Only explicit scrolling ever offsets rows;
	# a newly opened summary should never bisect the next line.
	scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	loot_stack.add_child(scroll)
	var grip := _style(Color("#227984b0"),Color("#70f4f396"),1,3)
	var groove := _style(Color("#0b121bec"),LINE,0,3)
	groove.content_margin_left=3
	groove.content_margin_right=3
	var scrollbar := scroll.get_v_scroll_bar()
	scrollbar.add_theme_stylebox_override("scroll",groove)
	scrollbar.add_theme_stylebox_override("grabber",grip)
	scrollbar.add_theme_stylebox_override("grabber_highlight",grip)
	scrollbar.add_theme_stylebox_override("grabber_pressed",grip)
	rows = GridContainer.new()
	rows.columns=3
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("h_separation",9)
	rows.add_theme_constant_override("v_separation",2)
	scroll.add_child(rows)
	totals = _label("",28,ICE,true)
	totals.name = "EarnedTotal"
	loot_stack.add_child(totals)
	_gain_hint = _label("",15,DIM)
	_gain_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	loot_stack.add_child(_gain_hint)

	var progression: HBoxContainer = ui._row(14)
	stack.add_child(progression)
	_progress_box = _panel(Color("#101d2af0"),Color("#3e7d8a96"),8,13,9)
	_progress_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progression.add_child(_progress_box)
	var progress_stack: VBoxContainer = ui._column(4)
	_progress_box.add_child(progress_stack)
	progress_stack.add_child(_label("PROGRESSION PILOTE",16,ICE))
	level_text = _label("",20,WHITE)
	level_text.name = "PilotXP"
	level_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	progress_stack.add_child(level_text)
	var track := Control.new()
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	track.custom_minimum_size.y=15
	progress_stack.add_child(track)
	bar=ProgressBar.new()
	bar.name="PilotXPTrack"
	bar.show_percentage=false
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_progress_fill = _style(ICE,ICE,0,4)
	bar.add_theme_stylebox_override("background",_style(Color("#243649"),Color("#2a455a"),1,4))
	bar.add_theme_stylebox_override("fill",_progress_fill)
	track.add_child(bar)
	ui._full(bar)
	_track_flash=ColorRect.new()
	_track_flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_track_flash.color=Color(1.0,.60,.83,0.0)
	track.add_child(_track_flash)
	ui._full(_track_flash)
	notice=_label("",16,DIM)
	notice.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	progress_stack.add_child(notice)

	var next := _panel(Color("#1a1424ee"),Color("#80516f9e"),8,13,9)
	next.custom_minimum_size.x=355
	_next_panel=next
	progression.add_child(next)
	var next_stack: VBoxContainer = ui._column(2)
	next.add_child(next_stack)
	next_stack.add_child(_label("PROCHAINE RÉCOMPENSE",16,PINK))
	_reward = _label("",30,WHITE,true)
	_reward.name="NextMilestone"
	_reward.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	next_stack.add_child(_reward)
	_reward_detail = _label("",16,DIM)
	_reward_detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	next_stack.add_child(_reward_detail)
	_reward_condition=_label("",15,DIM)
	_reward_condition.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	next_stack.add_child(_reward_condition)

	var actions: HBoxContainer = ui._row(10)
	stack.add_child(actions)
	replay = ui._button("REJOUER",game._replay_summary,23,54,true)
	replay.name="ReplayRun"
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_decorate_action(replay,true)
	actions.add_child(replay)
	garage=ui._button("RETOUR AU GARAGE",func() -> void:
		game._show_menu()
		if game.state == "menu":
			ui._show_page(1)
	,21,54)
	garage.name="GarageRun"
	garage.custom_minimum_size.x = 262
	_decorate_action(garage,false)
	actions.add_child(garage)
	replay.focus_neighbor_right=replay.get_path_to(garage)
	replay.focus_neighbor_top=replay.get_path_to(scroll)
	garage.focus_neighbor_left=garage.get_path_to(replay)
	garage.focus_neighbor_top=garage.get_path_to(scroll)
	scroll.focus_neighbor_bottom=scroll.get_path_to(replay)
	_fit_width()
	hide()
	set_process(false)

func _fit_width() -> void:
	if not is_instance_valid(_sheet) or not is_instance_valid(_next_panel):
		return
	var tight := size.x>0.0 and size.x<1180.0
	_sheet.custom_minimum_size.x = minf(1090.0,maxf(758.0,size.x-50.0)) if size.x>0.0 else 1090.0
	_loot_panel.custom_minimum_size.x = 302.0 if tight else 355.0
	_next_panel.custom_minimum_size.x = _loot_panel.custom_minimum_size.x
	garage.custom_minimum_size.x = 211.0 if tight else 262.0

func _label(text: String, point_size: int, tint: Color, editorial := false) -> Label:
	var label: Label = ui._label(text,point_size,tint,editorial)
	return label

func _style(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = ui._style(bg,border,width,radius)
	return style

func _panel(bg: Color, border: Color, radius: int, x: int, y: int) -> PanelContainer:
	var panel: PanelContainer = ui._panel(bg,border,1,radius,x,y)
	return panel

func _decorate_action(button: Button, primary: bool) -> void:
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var hot:=state in ["hover","pressed","hover_pressed"]
		var bg := ICE if primary else Color("#121f2cee")
		var border := ICE if primary else Color("#4b657e")
		if hot:
			bg = Color("#b0ffff") if primary else Color("#203743")
			border = PINK if state!="hover" else ICE
		if state=="disabled":
			bg=Color("#354b56")
			border=Color("#526775")
		if state=="focus":
			bg=Color.TRANSPARENT
			border=PINK
		var style := _style(bg,border,2 if state=="focus" else 1,6)
		style.content_margin_left=14
		style.content_margin_right=14
		button.add_theme_stylebox_override(state,style)
		var color_key: String = "font_color" if state=="normal" else "font_"+state+"_color"
		var fg:=DEEP_INK if primary else WHITE
		button.add_theme_color_override(color_key,DIM if state=="disabled" else fg)

func present(title: String, data: Dictionary, chrono: float) -> void:
	receipt=data
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	chime.stop()
	replay.text="REJOUER"
	headline.text=title
	headline.add_theme_color_override("font_color",WHITE)
	notice.add_theme_color_override("font_color",DIM)
	notice.text=""
	notice.tooltip_text=""
	_mode.text=_run_tag(chrono)
	clock=0.0
	_level_pulse=0.0
	_shown_level=-1
	_last_printed_xp=-1
	_chime_last_at=-5.0
	_progress_fill.bg_color=ICE
	_track_flash.color.a=0.0
	_panel_outline.border_color=Color("#59748a90")
	_sheet.modulate=Color.WHITE
	_shown=false
	show()
	scroll.set_deferred("scroll_vertical",0)
	if not game.using_touch:
		replay.call_deferred("grab_focus")

	if data.is_empty():
		for label in _metrics:
			label.text="—"
		_metric_tags[2].text="TEMPS EN COURSE"
		stats.text="Sauvegarde en attente."
		_active_caption.text="EN ATTENTE DE VALIDATION"
		_wall_caption.text=""
		totals.text="GAINS NON CONFIRMÉS"
		_gain_hint.text="Vérifie l’espace de sauvegarde puis réessaie."
		level_text.text="Progression indisponible"
		notice.text="Aucun gain n’est affiché avant confirmation."
		bar.max_value=1
		bar.value=0
		_reward.text="—"
		_reward_detail.text="Sauvegarde en attente"
		_reward_condition.text=""
		_cell("AUCUNE DONNÉE VALIDÉE",DIM,false)
		_cell("—",DIM,true)
		_cell("—",DIM,true)
		_fit_scroll_rows()
		set_process(false)
		return

	if bool(data.get("record",false)):
		headline.text+="  ·  NOUVEAU RECORD"
		headline.add_theme_color_override("font_color",ICE)
	_set_metrics(data,chrono)
	_cell("PERFORMANCE",DIM,false)
	_cell("CR",ICE,true)
	_cell("XP",PINK,true)
	for row: Dictionary in data.get("rows",[]):
		var category := str(row.get("label",""))
		var payout := int(row.get("cash",0))
		var xp := int(row.get("xp",0))
		_cell(category,WHITE,false)
		_cell("+"+_group(payout) if payout>0 else "—",ICE if payout>0 else DIM,true)
		_cell("+"+_group(xp) if xp>0 else "—",PINK if xp>0 else DIM,true)
	_fit_scroll_rows()
	_start_xp=maxi(0,int(data.get("start_xp",0)))
	_hud_gain_xp=maxi(0,int(data.get("xp",0)))
	_end_xp=maxi(_start_xp,int(data.get("end_xp",_start_xp+_hud_gain_xp)))
	_hud_gain_cash=maxi(0,int(data.get("cash",0)))
	_start_level=Progress.level_at(_start_xp)
	last_level=_start_level
	_crossings=maxi(0,Progress.level_at(_end_xp)-_start_level)
	if _crossings>0 and game.sound_enabled and not chime.stream:
		chime.stream=_level_chime()
	var contribution_count: int = data.get("rows",[]).size()
	_gain_hint.text=("%d lignes  ·  Défile pour voir la suite" % contribution_count) if contribution_count>VISIBLE_CONTRIBUTIONS else "Crédits et XP de cette session"
	duration=minf(5.35,1.53+float(_crossings)*.56)
	if _hud_gain_xp==0 and _hud_gain_cash==0:
		duration=.55
	_shown=true
	_sheet.modulate.a=.92
	_draw_progress(0.0)
	set_process(true)

func _run_tag(chrono: float) -> String:
	var world = game.world
	var district := "MIAMI" if is_instance_valid(world) and world.miami else "WANGAN"
	var mode := "CHRONO" if chrono>=0.0 else "MODE INFINI"
	if game._lan_driving:
		mode="MULTIJOUEUR"
	elif is_instance_valid(world) and not world.endless and chrono<0.0:
		mode="PARCOURS"
	return district+"   /   "+mode

func _set_metrics(data: Dictionary, chrono: float) -> void:
	var driving_time := maxf(0.0,float(data.get("seconds",0.0)))
	var wallclock := maxf(0.0,float(data.get("wallclock_seconds",driving_time)))
	var finished := str(data.get("wallclock","")).strip_edges()
	var epoch := int(data.get("finished_at",0))
	if finished.is_empty() and epoch>0:
		var zone := Time.get_time_zone_from_system()
		var local_date := Time.get_datetime_dict_from_unix_time(epoch+int(zone.get("bias",0))*60)
		finished = "FIN À %02d:%02d" % [int(local_date.get("hour",0)),int(local_date.get("minute",0))]
	_metrics[0].text=(" %.2f km" % (maxf(0.0,float(data.get("distance",0.0)))/1000.0)).replace(".",",").strip_edges()
	_metrics[1].text="%d km/h" % roundi(float(data.get("peak",0.0)))
	_metrics[2].text=game._time(driving_time)
	_metric_tags[2].text="TEMPS EN COURSE"
	_metrics[3].text=_group(int(data.get("near",0)))
	_metrics[4].text="×%d" % int(data.get("combo",0))
	_metrics[5].text="%d km/h" % roundi(float(data.get("average",0.0)))
	stats.text=finished if not finished.is_empty() else "Bilan enregistré"
	_active_caption.text=("CHRONO AVEC PÉNALITÉS   "+game._time(chrono)) if chrono>=0.0 else "SESSION ENREGISTRÉE"
	var place:=int(data.get("place",0))
	_wall_caption.text=("PLACE   %d" % place) if place>0 else ""
	stats.tooltip_text="Conduite : "+game._time(driving_time)
	if data.has("wallclock_seconds"):
		stats.tooltip_text+="  ·  Durée réelle : "+game._time(wallclock)
	_active_caption.tooltip_text=stats.tooltip_text
	_wall_caption.tooltip_text=stats.tooltip_text
	if not finished.is_empty():
		stats.tooltip_text+="  ·  "+finished

func _cell(value: String, tint: Color, right: bool) -> void:
	var label := _label(value,17,tint)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if right:
		label.custom_minimum_size.x=55
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.x=140
	rows.add_child(label)

func _fit_scroll_rows() -> void:
	if rows.get_child_count()==0:
		return
	var first := rows.get_child(0) as Label
	var line := first.get_combined_minimum_size().y
	var gutter := rows.get_theme_constant("v_separation")
	scroll.custom_minimum_size.y=ceilf(line*float(VISIBLE_CONTRIBUTIONS+1)+float(gutter*VISIBLE_CONTRIBUTIONS))

func _visibility_sync() -> void:
	if not is_visible_in_tree():
		_shown=false
		chime.stop()
		set_process(false)

func _process(delta: float) -> void:
	if not _shown or not is_visible_in_tree():
		set_process(false)
		return
	clock += delta
	var t:=clampf(clock/maxf(duration,.01),0.0,1.0)
	if t<1.0 or _last_printed_xp<_hud_gain_xp:
		# Readable acceleration/deceleration without rushing the thresholds.
		_draw_progress(t*(1.17-.17*t))
	else:
		_draw_progress(1.0)
	_sheet.modulate.a=lerpf(.92,1.0,smoothstep(0.0,.24,clock))
	if _level_pulse>0.0:
		_level_pulse=maxf(0.0,_level_pulse-delta)
		var lift:=smoothstep(0.0,.43,_level_pulse)
		_progress_fill.bg_color=ICE.lerp(PINK,lift*.81)
		_track_flash.color.a=.22*lift*lift
		_panel_outline.border_color=Color("#59748a90").lerp(Color("#e479b8c2"),lift*.62)
	if t>=1.0 and _level_pulse<=0.0:
		set_process(false)

func _draw_progress(fraction: float) -> void:
	if receipt.is_empty():
		return
	var f:=clampf(fraction,0.0,1.0)
	var xp:=roundi(_hud_gain_xp*f)
	var total:=clampi(_start_xp+xp,_start_xp,_end_xp) if f<1.0 else _end_xp
	var level:=Progress.level_at(total)
	var local:=maxi(0,total-Progress.level_start(level))
	var threshold:=Progress.xp_for_next_level(level)
	var remaining:=maxi(0,threshold-local)
	bar.max_value=threshold
	bar.value=local
	if _last_printed_xp!=xp or _shown_level!=level:
		_last_printed_xp=xp
		_shown_level=level
		level_text.text="NIV. %d   ·   %s / %s XP" % [level,_group(local),_group(threshold)]
		var rank: Variant = receipt.get("new_rank",{}) if level==Progress.level_at(_end_xp) else (receipt.get("old_rank",{}) if level==_start_level else {})
		if rank is Dictionary:
			var title:=str(rank.get("name",rank.get("title",rank.get("label",""))))
			var mark:=str(rank.get("mark",""))
			if not title.is_empty():
				level_text.text+="   ·   "+title+(" "+mark if not mark.is_empty() else "")
		_set_reward(level,remaining,total)
	totals.text="+%s CR   /   +%s XP" % [_group(roundi(_hud_gain_cash*f)),_group(xp)]
	if level>last_level:
		var old_level:=last_level
		last_level=level
		_level_pulse=.78
		_progress_fill.bg_color=PINK
		_track_flash.color.a=.20
		notice.add_theme_color_override("font_color",PINK)
		notice.text="NIVEAU %d ATTEINT   /   +%s CR DE PRIME" % [level,_group((level-_start_level)*Progress.LEVEL_BONUS)]
		for milestone: Dictionary in receipt.get("rewards",[]):
			if int(milestone.get("level",0))>old_level and int(milestone.get("level",0))<=level:
				var milestone_title:=str(milestone.get("title",""))
				if not milestone_title.is_empty():
					notice.text="NIVEAU %d ATTEINT   /   %s" % [level,milestone_title]
					notice.tooltip_text=str(milestone.get("detail",milestone_title))
		if game.sound_enabled and clock-_chime_last_at>.30:
			if not chime.stream:
				chime.stream=_level_chime()
			chime.pitch_scale=1.0+minf(float(level-_start_level-1)*.025,.10)
			chime.play()
			_chime_last_at=clock
	elif last_level==_start_level:
		notice.text="Encore %s XP avant le niveau %d" % [_group(remaining),level+1]

func _set_reward(level: int, remaining: int,total: int) -> void:
	var milestone: Variant=receipt.get("next_reward",null)
	var real_level := Progress.level_at(_end_xp)
	if level==real_level and milestone is Dictionary:
		var title := str(milestone.get("title",milestone.get("label","")))
		if not title.is_empty():
			var target:=maxi(level+1,int(milestone.get("level",level+1)))
			var target_xp:=maxi(0,Progress.level_start(target)-total)
			_reward.text=title
			_reward_detail.text="NIVEAU %d   ·   %s XP RESTANTS" % [target,_group(target_xp)]
			_reward_condition.text=str(milestone.get("detail",""))
			_reward_detail.tooltip_text=_reward_condition.text
			return
	_reward.text="+%s CR" % _group(Progress.LEVEL_BONUS)
	_reward_detail.text="NIVEAU %d   ·   %s XP RESTANTS" % [level+1,_group(remaining)]
	_reward_condition.text="Prime du prochain niveau"
	_reward_detail.tooltip_text=""

static func _group(amount: int) -> String:
	var digits:=str(maxi(0,amount))
	var output:=""
	for i in digits.length():
		if i>0 and (digits.length()-i)%3==0:
			output+=" "
		output+=digits[i]
	return output

func _level_chime() -> AudioStreamWAV:
	# Quiet three-note ascent, synthesized once. No asset, external sample,
	# per-frame audio work, or dependence on the engine/music buses.
	var tone:=AudioStreamWAV.new()
	tone.mix_rate=24000
	tone.format=AudioStreamWAV.FORMAT_16_BITS
	var samples:=PackedByteArray()
	var frames:=roundi(float(tone.mix_rate)*.43)
	samples.resize(frames*2)
	for i in frames:
		var t:=float(i)/tone.mix_rate
		var mixed:=0.0
		for note in 3:
			var local:=t-float(note)*.076
			if local<0.0:
				continue
			var pitch: float=LEVEL_NOTES[note]
			var envelope := smoothstep(0.0,.016,local)*exp(-9.7*local)
			var wave:=sin(TAU*pitch*local)+sin(TAU*pitch*local*2.0)*.14
			mixed+=wave*envelope*(.59 if note==2 else .48)
		mixed*=1.0-smoothstep(.35,.430,t)
		samples.encode_s16(i*2,roundi(clampf(mixed,-1.0,1.0)*17000.0))
	tone.data=samples
	return tone
