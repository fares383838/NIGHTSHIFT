extends RefCounted
## Two editorial pages on the lobby's 1280 × 720 canvas. Browsing does not
## write to the profile or replace Main's equipped player car.
const Progress := preload("res://driver_progress.gd")
const Physics := preload("res://vehicle_physics.gd")
const Arcade := preload("res://arcade_vehicle.gd")
const CYAN := Color("#70f4f3")
const PINK := Color("#f775b7")
const WHITE := Color("#eef7ff")
const MUTED := Color("#a3b8c9")
const INK := Color("#081420")
const SOFT_RULE := Color("#7dacc957")
const DARK_RULE := Color("#455d738a")
const GLASS := Color("#101d2dec")
const ACTIVE := Color("#173849")
const CARD_H := 112
const CARD_W := 148
const CARD_STEP := CARD_W+8
const GARAGE_CELL_W := 115
const GARAGE_STEP := GARAGE_CELL_W+7

var _garage := {}
var _career := {}
var _garage_page: Control
var _career_page: Control
var _stat_tw: Tween
var _career_tw: Tween
var _card_tw: Tween
var _carousel_tw: Tween
var _shown_stats := ""
var _car_profiles := {}
var _garage_index := -1
var _paint_index := 0
var _known_equipped := -1
var _career_index := -1
var _garage_key: Array = []
var _career_key: Array = []
var _steps: Array[Dictionary] = []

func build_garage(lobby, page: Control) -> void:
	_garage_page=page
	_foundation(lobby,page,CYAN)
	_l(lobby,page,"COLLECTION PRIVÉE  /  01",15,CYAN,Rect2(64,148,290,24))
	_l(lobby,page,"GARAGE",60,WHITE,Rect2(61,171,383,66),true)
	_garage.counter=_l(lobby,page,"",18,CYAN,Rect2(432,162,94,34))
	_garage.counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_rule(lobby,page,Rect2(64,243,462,1))
	_garage.brand=_l(lobby,page,"",16,CYAN,Rect2(64,252,304,23))
	_garage.name=_l(lobby,page,"",47,WHITE,Rect2(62,273,465,52),true)
	_garage.name.name="GaragePreviewModel"
	_garage.model_status=_tag(lobby,page,"",Rect2(391,250,135,25),CYAN)
	_garage.class_chip=_tag(lobby,page,"",Rect2(389,286,80,24),Color("#d5b9fc"))
	_garage.traction_chip=_tag(lobby,page,"",Rect2(477,286,49,24),CYAN)
	_garage.tagline=_l(lobby,page,"",17,MUTED,Rect2(64,328,462,23))
	_garage.tagline.name="GarageDrivetrain"
	_garage.spec=[]
	for i in 4:
		var col := i % 2
		var row := i >> 1
		var x := 64+col*237
		var y := 365+row*40
		var names := ["VITESSE","ACCÉLÉRATION","ADHÉRENCE","FREINAGE"]
		var value := _l(lobby,page,"",15,WHITE,Rect2(x+176,y,49,20))
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var title := _l(lobby,page,names[i],15,MUTED,Rect2(x,y,167,20))
		title.tooltip_text="Indice comparatif calculé à partir du réglage du véhicule dans NIGHTSHIFT."
		var rail := _box(lobby,page,Rect2(x,y+24,225,5),Color("#31465b"),Color.TRANSPARENT,2,0)
		var bar := _box(lobby,rail,Rect2(0,0,1,5),CYAN if i%2==0 else PINK,Color.TRANSPARENT,2,0)
		_garage.spec.append({"fill":bar,"value":value})
	_garage.paint_label=_l(lobby,page,"PEINTURE",15,CYAN,Rect2(64,448,267,20))
	_garage.paint_status=_l(lobby,page,"",15,MUTED,Rect2(320,448,206,20))
	_garage.paint_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var g = lobby.game
	_garage.swatches=[]
	var paint_count: int=g.PAINTS.size()
	var paint_width := (462.0-7.0*float(paint_count-1))/maxf(1.0,paint_count)
	for i in paint_count:
		var p: Dictionary=g.PAINTS[i]
		var swatch := _btn(lobby,_paint_short(i,str(p.label)),_look_paint.bind(lobby,i),15,49)
		swatch.name="PaintSwatch%d" % i
		swatch.toggle_mode=true
		var color: Color=p.get("color",Color.WHITE) if p.get("color") is Color else Color("#abbccc")
		_garage.swatches.append(swatch)
		g.paints.append(swatch)
		lobby.place(page,swatch,Rect2(64.0+float(i)*(paint_width+7.0),471,paint_width,49))
		_box(lobby,swatch,Rect2(7,7,paint_width-14,11),color,Color("#ffffff5c"),3,1)
		var stripe := _box(lobby,swatch,Rect2(9,8,paint_width-18,2),Color("#ffffff48"),Color.TRANSPARENT,1,0)
		stripe.modulate.a=.62
	_rule(lobby,page,Rect2(64,532,462,1))
	var previous := _btn(lobby,"‹",_move_car.bind(lobby,-1),26,44)
	previous.name="GaragePrevious"
	previous.tooltip_text="Voiture précédente"
	lobby.place(page,previous,Rect2(64,544,44,44))
	var next := _btn(lobby,"›",_move_car.bind(lobby,1),26,44)
	next.name="GarageNext"
	next.tooltip_text="Voiture suivante"
	lobby.place(page,next,Rect2(482,544,44,44))
	_garage.previous=previous
	_garage.next=next
	var scroller := _scroll(lobby,page,"GarageCarCarousel",Rect2(115,544,3*GARAGE_CELL_W+2*7,46))
	_garage.scroll=scroller
	var collection := HBoxContainer.new()
	collection.name="VehicleCards"
	collection.add_theme_constant_override("separation",7)
	scroller.add_child(collection)
	_garage.choices=[]
	for i in g.CAR_DATA.size():
		var car: Dictionary=g.CAR_DATA[i]
		var tab := _btn(lobby,str(car.get("short_label",car.label)).to_upper(),_look_car.bind(lobby,i),17,44)
		tab.name="Select"+str(car.code)
		tab.custom_minimum_size.x=GARAGE_CELL_W
		tab.toggle_mode=true
		collection.add_child(tab)
		_garage.choices.append(tab)
		g.car_choices.append(tab)
	var primary := _btn(lobby,"",_garage_act.bind(lobby),20,47,true)
	primary.name="GarageEquip"
	lobby.place(page,primary,Rect2(64,606,310,47))
	_garage.primary=primary
	var atelier := _btn(lobby,"ATELIER  ›",_open_workshop.bind(lobby),18,47)
	atelier.name="OpenGarageShop"
	atelier.tooltip_text="Personnaliser les pièces de la voiture équipée."
	lobby.place(page,atelier,Rect2(383,606,143,47))
	_garage.workshop=atelier
	if not is_instance_valid(g.selection):
		var legacy := _l(lobby,page,"",13,MUTED,Rect2(63,321,462,22))
		legacy.name="SelectionCompatibility"
		legacy.hide()
		g.selection=legacy
	_scroll_pan(scroller,GARAGE_STEP)
	_refresh_garage(lobby,true)

func build_career(lobby, page: Control) -> void:
	_career_page=page
	_steps=Progress.career_steps()
	_foundation(lobby,page,PINK)
	_l(lobby,page,"NIVEAUX & RÉCOMPENSES  /  02",15,PINK,Rect2(64,148,360,24))
	_l(lobby,page,"CARRIÈRE",60,WHITE,Rect2(61,171,386,66),true)
	_career.level=_tag(lobby,page,"NIV. 01",Rect2(432,178,94,31),PINK)
	_rule(lobby,page,Rect2(64,243,462,1))
	_box(lobby,page,Rect2(64,253,462,78),Color("#182a40b8"),SOFT_RULE,8,1)
	_career.rank=_l(lobby,page,"",24,WHITE,Rect2(77,260,259,30),true)
	_career.rank.name="CareerRank"
	_career.xp=_l(lobby,page,"",16,CYAN,Rect2(331,265,181,20))
	_career.xp.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var rail := _box(lobby,page,Rect2(77,303,436,7),Color("#34475c"),Color.TRANSPARENT,3,0)
	_career.xp_fill=_box(lobby,rail,Rect2(0,0,1,7),CYAN,Color.TRANSPARENT,3,0)
	_l(lobby,page,"DERNIÈRE RÉCOMPENSE",14,MUTED,Rect2(64,341,221,17))
	_l(lobby,page,"PROCHAINE RÉCOMPENSE",14,PINK,Rect2(305,341,221,17))
	_career.current=_l(lobby,page,"",21,WHITE,Rect2(64,360,226,28))
	_career.next=_l(lobby,page,"",21,WHITE,Rect2(305,360,220,28))
	_rule(lobby,page,Rect2(294,342,1,42))
	_rule(lobby,page,Rect2(64,394,462,1))
	_l(lobby,page,"PALIERS DE CARRIÈRE",17,WHITE,Rect2(64,406,197,35))
	_career.step_count=_l(lobby,page,"",15,MUTED,Rect2(265,406,125,35))
	var back := _btn(lobby,"‹",_move_step.bind(lobby,-1),26,44)
	back.name="CareerPrevious"
	back.tooltip_text="Palier précédent"
	lobby.place(page,back,Rect2(435,400,44,44))
	var forward := _btn(lobby,"›",_move_step.bind(lobby,1),26,44)
	forward.name="CareerNext"
	forward.tooltip_text="Palier suivant"
	lobby.place(page,forward,Rect2(482,400,44,44))
	_career.back=back
	_career.forward=forward
	var scroller := _scroll(lobby,page,"CareerMilestones",Rect2(64,451,3*CARD_W+2*8,115))
	_career.scroll=scroller
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation",8)
	scroller.add_child(cards)
	_career.cards=[]
	for i in _steps.size():
		var step: Dictionary=_steps[i]
		var card := _btn(lobby,"",_look_step.bind(lobby,i),17,CARD_H)
		card.name="CareerLevel%02d" % int(step.level)
		card.toggle_mode=true
		card.custom_minimum_size=Vector2(CARD_W,CARD_H)
		card.tooltip_text="Niveau %d · %s — %s" % [int(step.level),str(step.title),str(step.detail)]
		cards.add_child(card)
		_l(lobby,card,"NIV.",12,MUTED,Rect2(10,9,37,19))
		_l(lobby,card,"%02d" % int(step.level),35,WHITE,Rect2(10,24,52,39),true)
		var type := _l(lobby,card,_reward_label(str(step.kind)),13,CYAN,Rect2(54,13,71,20))
		type.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var status := _l(lobby,card,"",13,MUTED,Rect2(66,34,59,23))
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_rule(lobby,card,Rect2(10,62,CARD_W-20,1))
		var headline := _l(lobby,card,_reward_short(step),19,WHITE,Rect2(10,65,CARD_W-20,42))
		headline.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		headline.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_career.cards.append({"button":card,"status":status,"headline":headline,"type":type})
	_set_focus_links(_career.cards)
	_box(lobby,page,Rect2(64,578,462,75),Color("#241b36d6"),Color("#c991c57f"),7,1)
	_career.detail_title=_l(lobby,page,"",18,PINK,Rect2(77,583,436,23))
	_career.detail_title.name="CareerRewardPreview"
	var details := _l(lobby,page,"",16,WHITE,Rect2(77,607,436,39))
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	_career.detail=details
	_scroll_pan(scroller,CARD_STEP)
	_refresh_career(lobby,true)

func refresh(lobby) -> void:
	if not is_instance_valid(lobby.game):
		return
	if is_instance_valid(_garage_page):
		_refresh_garage(lobby)
	if is_instance_valid(_career_page):
		_refresh_career(lobby)

## Mode changes discard only the visual browsing session. No save mutation.
func page_entered(lobby, page_name: String) -> void:
	var g = lobby.game
	g.reset_menu_preview()
	if page_name=="GaragePage":
		_garage_index=int(g.selected)
		_paint_index=_saved_paint(lobby,_garage_index)
		_refresh_garage(lobby,true)
		_reveal_car(_garage_index,false)
	elif page_name=="CareerPage" or page_name=="LevelsPage":
		var level: int=g.progression.pilot_level()
		_career_index=_current_step(level)
		_refresh_career(lobby,true)
		_reveal_step(_career_index,false)

func _refresh_garage(lobby, force:=false) -> void:
	var g = lobby.game
	if _garage.is_empty() or g.progression==null or g.CAR_DATA.is_empty():
		return
	var actual := int(g.selected)
	if _garage_index<0 or _known_equipped!=actual:
		_known_equipped=actual
		_garage_index=actual
		_paint_index=_saved_paint(lobby,actual)
	var car: Dictionary=g.CAR_DATA[_garage_index]
	var code := str(car.code)
	var level: int=g.progression.pilot_level()
	var owned: bool=g.progression.owns_car(code)
	var can_buy: bool=g.progression.unlocked("car",code)
	var can_paint: bool=g.progression.unlocked("paint",_paint_index)
	var saved := _saved_paint(lobby,_garage_index)
	var busy := _lan_locked(lobby)
	var key := [actual,_garage_index,_paint_index,level,owned,can_buy,can_paint,saved,busy]
	if not force and _garage_key==key:
		return
	_garage_key=key
	_garage.counter.text="%02d / %02d" % [_garage_index+1,g.CAR_DATA.size()]
	var name := str(car.get("short_label",car.label)).to_upper()
	# Reuse actual make/variant text, not a fictional performance spec.
	_garage.brand.text=str(car.title).to_upper()+("  /  "+str(car.display_code) if car.has("display_code") else "")
	_garage.name.text=name
	_garage.tagline.text=str(car.tag)
	var dyn := _car_profile(code)
	var badge_values: Array = car.get("badges",[])
	var class_label := ("%d CYL." % int(car.cylinders)) if badge_values.is_empty() else str(badge_values[0]).to_upper().replace("CLASS ","CLASSE ")
	if code=="GOLF_R":
		class_label="CLASSE A"
	_set_tag(_garage.class_chip,class_label,Color("#d5b9fc"))
	_set_tag(_garage.traction_chip,"AWD" if dyn.awd else "RWD",CYAN)
	var vehicle_state := ("ÉQUIPÉE" if _garage_index==actual else "COLLECTION") if owned else ("À ACQUÉRIR" if can_buy else "VERROUILLÉE")
	_set_tag(_garage.model_status,vehicle_state,CYAN if owned else PINK)
	for i in _garage.choices.size():
		var button: Button=_garage.choices[i]
		var info: Dictionary=g.CAR_DATA[i]
		var in_garage: bool=g.progression.owns_car(str(info.code))
		_skin(button,CYAN if in_garage else PINK,false)
		if not in_garage: _lock_outline(button)
		button.set_pressed_no_signal(i==_garage_index)
		button.tooltip_text=str(info.title) if in_garage else "%s · NIV. %d · Aperçu 3D" % [str(info.title),int(g.progression.car_level(str(info.code)))]
		var title_base := str(info.get("short_label",info.label)).to_upper()
		button.text=title_base
	for i in _garage.swatches.size():
		var button: Button=_garage.swatches[i]
		var open: bool=g.progression.unlocked("paint",i)
		var p: Dictionary=g.PAINTS[i]
		_skin(button,CYAN if open else PINK,false,17.0)
		if not open: _lock_outline(button)
		button.text=_paint_short(i,str(p.label))
		button.set_pressed_no_signal(i==_paint_index)
		button.tooltip_text=str(p.label) if open else str(p.label)+" · Verrouillée, aperçu 3D disponible."
	_garage.paint_label.text="PEINTURE  /  "+str(g.PAINTS[_paint_index].label).to_upper()
	var p_state := "VERROUILLÉE · APERÇU" if not can_paint else ("APPLIQUÉE" if _paint_index==saved and actual==_garage_index else "APERÇU")
	_garage.paint_status.text=p_state
	_garage.paint_status.add_theme_color_override("font_color",CYAN if can_paint else PINK)
	var action: Button=_garage.primary
	action.disabled=busy or (not owned and not can_buy) or (_garage_index==actual and _paint_index!=saved and not can_paint)
	if busy:
		action.text="SESSION LAN ACTIVE"
	elif not owned:
		action.text="VOIR L’ACHAT  ›" if can_buy else "NIVEAU %02d REQUIS" % int(g.progression.car_level(code))
	elif actual!=_garage_index:
		action.text="ÉQUIPER CETTE VOITURE  ›"
	elif _paint_index!=saved:
		action.text="APPLIQUER LA TEINTE  ›" if can_paint else "TEINTE VERROUILLÉE"
	else:
		action.text="PRENDRE LE VOLANT  ›"
	_garage.workshop.disabled=busy or actual!=_garage_index
	_garage.previous.disabled=busy
	_garage.next.disabled=busy
	for swatch: Button in _garage.swatches:
		swatch.disabled=busy
	if _shown_stats!=code:
		_shown_stats=code
		_animate_specs(code)

func _refresh_career(lobby, force:=false) -> void:
	var g = lobby.game
	if _career.is_empty() or g.progression==null or _steps.is_empty():
		return
	var summary: Dictionary=g.progression.summary()
	var level: int=g.progression.pilot_level()
	var xp := int(summary.get("xp",0))
	var current := _current_step(level)
	if _career_index<0:
		_career_index=current
	var key := [level,xp,_career_index]
	if not force and _career_key==key:
		return
	_career_key=key
	var rank: Dictionary=Progress.rank_at(level)
	var rank_color: Color=rank.get("color",CYAN)
	_set_tag(_career.level,"NIV. %02d" % level,rank_color)
	_career.rank.text=str(rank.get("name","PILOTE")).to_upper()
	_career.rank.add_theme_color_override("font_color",rank_color)
	var earned := maxi(0,xp-Progress.level_start(level))
	var threshold := maxi(1,Progress.xp_for_next_level(level))
	_career.xp.text="%s / %s XP" % [_number(earned),_number(threshold)]
	if _career_tw!=null and _career_tw.is_valid():
		_career_tw.kill()
	_career_tw=_career_page.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_career_tw.tween_property(_career.xp_fill,"size:x",maxf(1.0,436.0*clampf(float(earned)/threshold,0.0,1.0)),.36)
	_career.current.text="NIV. %02d · %s" % [int(_steps[current].level),_reward_short(_steps[current])]
	_career.next.text="NIV. %02d · %s" % [int(_steps[current+1].level),_reward_short(_steps[current+1])] if current+1<_steps.size() else "TOUS LES PALIERS ATTEINTS"
	_career.step_count.text="%02d / %02d" % [_career_index+1,_steps.size()]
	for i in _career.cards.size():
		var item: Dictionary=_career.cards[i]
		var button: Button=item.button
		var open := int(_steps[i].level)<=level
		var accent := CYAN if open else PINK
		_skin(button,accent,false,0.0,8)
		button.set_pressed_no_signal(i==_career_index)
		item.status.text="ATTEINT" if open else "À GAGNER"
		item.status.add_theme_color_override("font_color",accent)
		item.type.add_theme_color_override("font_color",MUTED if open else PINK.lightened(.20))
		item.headline.add_theme_color_override("font_color",WHITE if open or i==_career_index else Color("#b9c9dc"))
	_career.back.disabled=_career_index<=0
	_career.forward.disabled=_career_index>=_steps.size()-1
	var step: Dictionary=_steps[_career_index]
	var on := int(step.level)<=level
	var kind := str(step.kind)
	var preview := "APERÇU 3D" if kind in ["car","paint","neon","rim","rims","wheel","wheels"] else "RÉCOMPENSE"
	_career.detail_title.text="%s · %s" % [preview,"PALIER ATTEINT" if on else "NIVEAU %02d REQUIS" % int(step.level)]
	_career.detail_title.add_theme_color_override("font_color",CYAN if on else PINK)
	_career.detail.text=str(step.detail)

func _look_car(lobby, index: int) -> void:
	if _lan_locked(lobby):
		return
	var g = lobby.game
	var i := posmod(index,g.CAR_DATA.size())
	if i!=_garage_index:
		_garage_index=i
		_paint_index=_saved_paint(lobby,i)
	g.preview_menu_car(i)
	_refresh_garage(lobby,true)
	_reveal_car(i,true)

func _move_car(lobby, increment: int) -> void:
	_look_car(lobby,_garage_index+increment)

func _look_paint(lobby, index: int) -> void:
	if _lan_locked(lobby):
		return
	var g = lobby.game
	_paint_index=clampi(index,0,g.PAINTS.size()-1)
	g.preview_menu_paint(_paint_index)
	_refresh_garage(lobby,true)

func _garage_act(lobby) -> void:
	if _lan_locked(lobby) or _garage_index<0:
		return
	var g = lobby.game
	var code:=str(g.CAR_DATA[_garage_index].code)
	if not g.progression.owns_car(code):
		if g.progression.unlocked("car",code):
			lobby.offer_car(_garage_index)
		return
	if _garage_index!=int(g.selected):
		if g.request_menu_car(_garage_index):
			_paint_index=_saved_paint(lobby,_garage_index)
			_refresh_garage(lobby,true)
		return
	if _paint_index!=_saved_paint(lobby,_garage_index):
		if g.progression.unlocked("paint",_paint_index) and g.request_menu_paint(_paint_index):
			_refresh_garage(lobby,true)
		return
	g._start_from_menu()

func _open_workshop(lobby) -> void:
	if not _lan_locked(lobby) and _garage_index==int(lobby.game.selected):
		lobby.game.reset_menu_preview()
		_paint_index=_saved_paint(lobby,_garage_index)
		_refresh_garage(lobby,true)
		lobby.ui.garage_shop.open()

func _look_step(lobby,index: int) -> void:
	if _steps.is_empty():
		return
	_career_index=clampi(index,0,_steps.size()-1)
	var step: Dictionary=_steps[_career_index]
	if not _lan_locked(lobby):
		lobby.game.preview_menu_reward(str(step.kind),step.value)
		# The level 20 card presents both rewards together: preview paint
		# leaves the separately applied preview rims intact.
		for bonus: Dictionary in step.get("extras",[]):
			if str(bonus.kind)=="paint":
				lobby.game.preview_menu_paint(int(bonus.value))
	_refresh_career(lobby,true)
	_reveal_step(_career_index,true)

func _move_step(lobby, increment: int) -> void:
	_look_step(lobby,_career_index+increment)

func _saved_paint(lobby,index: int) -> int:
	var g = lobby.game
	return clampi(int(g.record.get_value("paint",g.CAR_DATA[index].code,0)),0,g.PAINTS.size()-1)

func _current_step(level: int) -> int:
	var index := 0
	for i in _steps.size():
		if int(_steps[i].level)<=level:
			index=i
	return index

func _reveal_car(index: int, animate: bool) -> void:
	if index<0 or index>=_garage.choices.size():
		return
	var scroller: ScrollContainer=_garage.scroll
	var goal := clampi(index-1,0,maxi(0,_garage.choices.size()-3))*GARAGE_STEP
	if _carousel_tw!=null and _carousel_tw.is_valid():
		_carousel_tw.kill()
	if animate:
		_carousel_tw=scroller.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_carousel_tw.tween_property(scroller,"scroll_horizontal",goal,.26)
	else:
		scroller.set_deferred("scroll_horizontal",goal)

func _reveal_step(index: int, animate: bool) -> void:
	var scroller: ScrollContainer=_career.scroll
	var goal := clampi(index-1,0,maxi(0,_steps.size()-3))*CARD_STEP
	if _card_tw!=null and _card_tw.is_valid():
		_card_tw.kill()
	if animate:
		_card_tw=scroller.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_card_tw.tween_property(scroller,"scroll_horizontal",goal,.30)
	else:
		scroller.set_deferred("scroll_horizontal",goal)

func _animate_specs(code: String) -> void:
	var spec := _car_profile(code)
	var theoretical_top := float(spec.get("arcade_top",Arcade.POWER_LIMITS.get(int(spec.mass),85.0)))
	var rating: Array[float]=[
		.45+.53*inverse_lerp(68.0,105.0,theoretical_top),
		.31+.64*inverse_lerp(6.1,10.9,float(spec.get("arcade_power",8.4)) + (.16 if spec.awd else -.08)),
		.40+.56*inverse_lerp(.94,1.23,float(spec.mu)),
		.42+.53*inverse_lerp(.89,1.22,float(spec.mu)*float(spec.get("brake_gain",1.0))*(1570.0/float(spec.mass))**.1)
	]
	if _stat_tw!=null and _stat_tw.is_valid():
		_stat_tw.kill()
	_stat_tw=_garage_page.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in rating.size():
		var value := clampf(rating[i],.14,1.0)
		_garage.spec[i].value.text="%02d" % roundi(value*100.0)
		_stat_tw.tween_property(_garage.spec[i].fill,"size:x",225.0*value,.34+float(i)*.055)

func _car_profile(code: String) -> Dictionary:
	if not _car_profiles.has(code):
		_car_profiles[code]=Physics.profile_for(code)
	return _car_profiles[code]

func _lan_locked(lobby) -> bool:
	var list: Array=lobby.game.car_choices
	return not list.is_empty() and bool(list[0].disabled)

func _foundation(lobby,page: Control,accent: Color) -> void:
	_box(lobby,page,Rect2(42,132,506,533),GLASS,SOFT_RULE,12,1,true)
	_rule(lobby,page,Rect2(64,133,132,2),accent)
	_rule(lobby,page,Rect2(200,133,37,2),Color(accent,.34))
	_rule(lobby,page,Rect2(507,146,19,1),Color(accent,.51))
	_rule(lobby,page,Rect2(516,150,10,1),Color(accent,.32))
	_rule(lobby,page,Rect2(64,660,220,1),Color(accent,.29))
	_rule(lobby,page,Rect2(398,660,128,1),Color(accent,.17))

func _l(lobby,parent: Control,title: String,size_: int,tint: Color,rect: Rect2,display:=false) -> Label:
	var label: Label=lobby.ui._label(title,size_,tint,display)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	lobby.place(parent,label,rect)
	return label

func _rule(lobby,parent: Control,rect: Rect2,tint:=DARK_RULE) -> void:
	var line := ColorRect.new()
	line.color=tint
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lobby.place(parent,line,rect)

func _box(lobby,parent: Control,rect: Rect2,background: Color,edge: Color,radius: int,width: int,shade:=false) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style := _shape(background,edge,radius,width)
	if shade:
		style.shadow_color=Color("#000810a8")
		style.shadow_size=15
		style.shadow_offset=Vector2(3,5)
	panel.add_theme_stylebox_override("panel",style)
	lobby.place(parent,panel,rect)
	return panel

func _tag(lobby,parent: Control,caption: String,rect: Rect2,accent: Color) -> Label:
	var label := _l(lobby,parent,caption,14,accent,rect)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_set_tag(label,caption,accent)
	return label

func _set_tag(label: Label,title: String,tint: Color) -> void:
	label.text=title
	label.add_theme_color_override("font_color",tint)
	label.add_theme_stylebox_override("normal",_shape(Color(tint,.09),Color(tint,.51),6,1))

func _btn(lobby,title: String,callback: Callable,font: int,height: int,primary:=false) -> Button:
	var button: Button=lobby.ui._button(title,callback,font,height,primary)
	button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.focus_mode=Control.FOCUS_ALL
	_skin(button,CYAN,primary)
	return button

func _shape(bg: Color,edge: Color,radius: int,border: int) -> StyleBoxFlat:
	var surface := StyleBoxFlat.new()
	surface.bg_color=bg
	surface.border_color=edge
	surface.set_border_width_all(border)
	surface.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		surface.set_content_margin(side,0)
	return surface

func _skin(button: Button,tint: Color,primary: bool,top:=0.0,radius:=7) -> void:
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var active := state in ["pressed","hover_pressed"]
		var hover := state=="hover"
		var focus := state=="focus"
		var disabled := state=="disabled"
		var bg := tint if primary else Color("#19293cd8")
		var edge := tint if primary else Color("#62819b97")
		var font := INK if primary else WHITE
		if disabled:
			bg=Color("#162233da")
			edge=Color("#50627785")
			font=Color("#abc0d0")
		elif active or hover:
			bg=tint.lightened(.20) if primary else ACTIVE.lerp(Color(tint,.93),.11)
			edge=tint
			font=INK if primary else tint.lightened(.17)
		var surface := _shape(Color.TRANSPARENT if focus else bg,tint if focus else edge,radius,2 if focus or active else 1)
		surface.content_margin_left=6.0
		surface.content_margin_right=6.0
		surface.content_margin_top=top
		if active and not primary:
			surface.shadow_color=Color(tint,.30)
			surface.shadow_size=4
		button.add_theme_stylebox_override(state,surface)
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",font)

func _scroll(lobby,parent: Control,n: String,rect: Rect2) -> ScrollContainer:
	var view := ScrollContainer.new()
	view.name=n
	view.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER
	view.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	view.follow_focus=true
	view.scroll_deadzone=9
	view.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	lobby.place(parent,view,rect)
	return view

func _scroll_pan(view: ScrollContainer,stride: int) -> void:
	view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			view.scroll_horizontal=(roundi(float(view.scroll_horizontal)/stride)+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1))*stride
			view.accept_event()
	)

func _lock_outline(button: Button) -> void:
	var box := button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	box.border_color=Color(PINK,.47)
	button.add_theme_stylebox_override("normal",box)
	button.add_theme_color_override("font_color",Color("#f3c4dd"))

func _set_focus_links(buttons: Array) -> void:
	for i in buttons.size():
		var b: Button=buttons[i].button
		if i>0:
			b.focus_neighbor_left=b.get_path_to(buttons[i-1].button)
		if i+1<buttons.size():
			b.focus_neighbor_right=b.get_path_to(buttons[i+1].button)

static func _paint_short(index: int,caption: String) -> String:
	match index:
		4: return "GLACIER"
		5: return "BORÉAL"
		_: return caption.to_upper()

static func _reward_short(step: Dictionary) -> String:
	match int(step.level):
		1: return "Golf R de départ"
		3: return "Audi RS 3"
		8: return "Mercedes C 63"
		15: return "BMW M5"
		20: return "Bronze & Boréal"
		25: return "Porsche 911 GT3 RS"
		30: return "Prime Miami Legend"
		_: return str(step.title)

static func _reward_label(kind: String) -> String:
	match kind:
		"car": return "VOITURE"
		"paint": return "TEINTE"
		"neon": return "NÉONS"
		"rim","rims","wheel","wheels": return "JANTES"
		_: return "BONUS"

static func _number(n: int) -> String:
	var raw := str(n)
	var text := ""
	for i in raw.length():
		if i>0 and (raw.length()-i)%3==0:
			text+=" "
		text+=raw[i]
	return text
