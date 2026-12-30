extends VBoxContainer
## Browse models without loading all sixteen scenes. Only a customised
## registration needs a turntable: stock vehicles use the baked photographs.
const Round=preload("res://scripts/campaign/watch_round.gd")
const Cars=Round.Cars
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Turntable=preload("res://scripts/campaign/ride_turntable.gd")
var desk
var apps
var rides
var cards=[]
var index=0
var groups={}

func setup(owner_desk):
	desk=owner_desk; apps=desk.apps; rides=desk.c.rides
	name="RoadCatalogue"
	add_theme_constant_override("separation",8)
	var fleet=desk.c.public.get("watch_round",{})
	for model in Cars.keys():
		var shared=""
		var mine=[]
		for unit in fleet:
			if Round.kind(unit)!=model: continue
			if not fleet[unit].get("private",false): shared=unit
			elif rides.local_manager(unit): mine.append(unit)
		var brand=Cars.name_for(model).get_slice(" ",0)
		if not groups.has(brand): groups[brand]=cards.size()
		cards.append([model,shared,brand])
		for key in mine: cards.append([model,key,brand])
	if cards.is_empty(): hide(); return
	for i in cards.size():
		if bookmark(cards[i])==rides.catalogue_choice:
			index=i; break
	select(index)

func bookmark(card) -> String:
	# If a private order came first it owns the unnumbered key. A new
	# loan must select the public #2 after delivery, never that owner's #1.
	var key=card[1]
	if key!="" and desk.c.public.watch_round[key].get("private",false): return key
	return "shared:"+card[0]

func line(parent,label: String,px: int=16,tint: Color=Glass.INK):
	var node=apps.text(parent,label,px,tint)
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	return node

func button(parent,label,callback,kind=&"PhoneTab"):
	var b=apps.action(parent,label,callback)
	b.add_theme_font_size_override("font_size",16)
	b.theme_type_variation=kind
	return b

func compact(parent):
	var row=apps.row(parent)
	row.add_theme_constant_override("separation",5)
	return row

func select(i: int):
	for child in get_children():
		remove_child(child); child.queue_free()
	index=posmod(i,cards.size())
	var card=cards[index]
	var code=card[0]; var key=card[1]; var maker=card[2]
	rides.catalogue_choice=bookmark(card)
	if groups.size()>1:
		var bar=compact(self)
		for brand in groups:
			var b=button(bar,brand,select.bind(groups[brand]),&"PhonePrimary" if maker==brand else &"PhoneQuiet")
			b.add_theme_font_size_override("font_size",15)
			b.name="Brand_"+brand
			b.autowrap_mode=TextServer.AUTOWRAP_OFF
			b.size_flags_stretch_ratio=maxf(.72,brand.length()/6.)
	var panel=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Glass.plate(Glass.SURFACE,18,12))
	add_child(panel)
	var content=VBoxContainer.new(); content.add_theme_constant_override("separation",7)
	panel.add_child(content)
	var title=compact(content)
	var spec=Cars.MODELS[code]
	var model=line(title,spec.name,18 if spec.name.length()>19 else 20)
	model.name="CarName"
	var number=line(title,"%02d / %02d"%[index+1,cards.size()],15,Glass.MUTED)
	number.name="CarNumber"
	number.autowrap_mode=TextServer.AUTOWRAP_OFF
	number.size_flags_horizontal=Control.SIZE_SHRINK_END
	var fleet=desk.c.public.watch_round
	var record=fleet.get(key,{})
	var paint=record.get("paint",{})
	var rail=compact(content)
	var left=button(rail,"‹",select.bind(index-1),&"PhoneQuiet")
	var photo=Cars.icon_for(code)
	if photo!="" and paint.is_empty():
		var poster=TextureRect.new()
		poster.texture=load(photo)
		poster.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		poster.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		poster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		poster.custom_minimum_size.y=173
		poster.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rail.add_child(poster)
	else:
		var preview=Turntable.new()
		rail.add_child(preview); preview.setup(code,paint)
		preview.custom_minimum_size.y=173
	var right=button(rail,"›",select.bind(index+1),&"PhoneQuiet")
	left.name="PreviousCar"; right.name="NextCar"
	left.accessibility_name="上一辆"; right.accessibility_name="下一辆"
	for b in [left,right]:
		b.custom_minimum_size=Vector2(40,58)
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size",31)
		b.visible=cards.size()>1
	var v=rides.vehicles.get(key)
	var busy=v!=null and (v.occupied() or v.rolling() or rides.service.busy(key))
	var duty=code in Cars.DUTY
	var private_car=record.get("private",false)
	var state="执勤公车" if duty else "我的车" if private_car else "小队共用"
	if key!="": state+=" #"+(key.get_slice("_",1) if "_" in key else "1")
	var row=compact(content)
	line(row,"%s  ·  %d 座"%[spec.line,Cars.seat_count(code)],16)
	var badge=line(row,state,15,Glass.APRICOT if duty else Glass.GREEN)
	badge.name="CarType"
	badge.autowrap_mode=TextServer.AUTOWRAP_OFF
	badge.size_flags_horizontal=Control.SIZE_SHRINK_END
	var hint="101 西侧取车，满位时停在西门内。"
	if v!=null:
		var at=v.frame.origin-desk.c.ORIGIN
		var status="西门内" if at.x< -30. and at.x>=-54. and absf(at.z)<4. else "101 西侧" if absf(at.x+27.)<2. and at.z> -23. and at.z< -6. else "街区"
		var distance=roundi(desk.c.game.local_player.global_position.distance_to(v.frame.origin))
		hint="%s  ·  %d m  ·  %s"%[status,distance,Round.Power.reading(rides.service.level(desk.c,v),true,code)]
		if busy: hint+="  ·  使用中"
	elif key!="": hint="已入库  ·  "+Round.Power.reading(Round.Power.level(record,true,code),true,code)
	line(content,hint,15,Glass.MUTED)
	var ops=compact(content)
	var offline=not desk.c.phone_power.voice_online()
	var occupied=rides.riders.has(desk.c.game.multiplayer.get_unique_id())
	var disabled=offline or busy or occupied
	if key=="":
		var loan=button(ops,"调派执勤车" if duty else "免费借用",desk.submit.bind(code,"loan"),&"PhoneMint")
		loan.name="Loan_"+code; loan.disabled=disabled
	else:
		var tow=Round.Power.level(record,true,code)<=0.
		var action="拖至油站" if tow else "调出" if v==null else "调回"
		var recall=button(ops,action,desk.submit.bind(key,"tow" if tow else "recall"),&"PhoneMint")
		recall.name="Recall_"+key; recall.disabled=disabled
		if v!=null or not record.park.is_empty():
			var park=button(ops,"入库",desk.submit.bind(key,"store"))
			park.name="Store_"+key; park.disabled=disabled
		if not duty:
			var coat=button(ops,"喷漆",desk.workshop.bind(key))
			coat.name="Paint_"+key; coat.disabled=disabled
	if occupied: line(content,"请先下车，再操作车库。",15,Glass.APRICOT)
