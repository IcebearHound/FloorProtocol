extends "res://scripts/campaign/drone_hud.gd"
## One flight deck and one camera owner. A parked device keeps the same
## instrument positions as a parked aircraft; live video gets the space back.
const Status=preload("res://scripts/campaign/fleet_status.gd")
const Plans=preload("res://scripts/campaign/fleet_plans.gd")
const Hold=preload("res://scripts/campaign/fleet_cargo.gd")
const BAY=Status.Cargo
const TAB_STEP=158.
var device="drone"
var levels={}
var info={}
var layout_stamp=[]
var values_stamp=[]
var cab_angle=Vector2.ZERO
var car_view

func clear_preview():
	if not is_instance_valid(car_view): return
	remove_child(car_view); car_view.queue_free(); car_view=null

func tab(parent: Control,model: String) -> Button:
	var b=button(parent,"Fleet_"+model,"","","打开"+Status.NAMES[model],Vector2(TAB_STEP-7,50),command.bind("device",model),model==device)
	b.accessibility_name=tab_name(model)
	b.draw.connect(tab_label.bind(b,model))
	return b

func tab_name(model: String) -> String:
	var value=int(levels.get(model,-1))
	return Status.NAMES[model]+("  %d%%"%value if value>=0 else "  失联" if value==-2 else "  未配备")

func tab_label(b: Button,model: String):
	var on=device==model
	var value=int(levels.get(model,-1))
	var accent=Night if on else Pale if value==-1 else Coral if value==-2 else cell_color(value)
	var metric="失联" if value==-2 else "—" if value<0 else "%d%%"%value
	var fg=Night if on else White
	b.draw_texture_rect(Art.icon(Status.ICONS[model]),Rect2(11,13,24,24),false,fg)
	b.draw_string(light_font,Vector2(42,31),Status.NAMES[model],HORIZONTAL_ALIGNMENT_LEFT,-1,17,fg)
	b.draw_string(light_font if value<0 else Gauge,Vector2(96,31),metric,HORIZONTAL_ALIGNMENT_RIGHT,43,15 if value<0 else 17,accent)

func read_levels(values: Dictionary):
	if levels==values: return
	levels=values
	for model in levels:
		var key="Fleet_"+model
		var b=buttons.get(key)
		if not b and is_instance_valid(popup): b=popup.get_node_or_null(key)
		if b:
			b.accessibility_name=tab_name(model)
			b.queue_redraw()

func selector():
	if live:
		tool("Devices","fleet","载具与设备",menu.bind("devices"))
	else:
		for model in Status.NAMES: tab(self,model)

func configure(in_air: bool,pilot: bool,channel: String,loaded: String,count: int):
	clear_preview()
	device="drone"; info={}; layout_stamp=[]; values_stamp=[]
	super.configure(in_air,pilot,channel,loaded,count)
	selector(); layout(); update_tools()

func update_device(next: Dictionary,stream: bool,phone: int):
	var stamp=[next.model,next.key,next.actions,next.units,stream,next.owned,next.coatable,next.can_store,Status.Round.Paint.encode(next.paint)]
	var values=[next.status,next.caption,next.remark,next.remaining,next.manifest,next.locked,next.direction,next.near,Status.Drive.percent(next.energy),snappedf(next.energy,.1),snappedf(next.distance,.1),snappedf(next.speed,.1),phone]
	info=next; device=next.model; battery=phone
	energy=next.energy
	if stamp==layout_stamp:
		if values_stamp!=values:
			values_stamp=values; queue_redraw()
		return
	var same=not layout_stamp.is_empty() and layout_stamp[0]==info.model and layout_stamp[1]==info.key
	if not same or stream: clear_preview()
	var selecting=page=="manifest" and info.owned and not stream and same
	var keep_lens=live and stream and same
	layout_stamp=stamp; values_stamp=values
	menu("")
	for b in buttons.values():
		remove_child(b); b.queue_free()
	buttons.clear()
	live=stream; own=true; phase="manual" if stream else "garage"
	if not keep_lens:
		clear_view=false; zoom=1; precision=false; boosted=false
		cab_angle=Vector2(0,-.105 if device in ["motorcycle","car"] else .028)
	shade()
	tool("Back","back","返回设备" if live else "返回手机主页",command.bind("plate" if live else "home"))
	tool("Exit","close","收起手机  ·  Esc",command.bind("close"))
	selector()
	if live:
		tool("Clean","hide","隐藏或显示仪表  ·  V",toggle_clear)
		tool("Grid","grid","构图辅助线  ·  X",toggle_grid)
		tool("Center","level","回正镜头  ·  G",command.bind("center"))
		button(self,"Zoom","","1×","滚轮变焦",Vector2(56,56),change_zoom.bind(1,true))
	else:
		if device=="car":
			var code=Status.Round.kind(info.key) if next.owned else "elva"
			if not is_instance_valid(car_view):
				car_view=preload("res://scripts/campaign/ride_turntable.gd").new()
				add_child(car_view); car_view.setup(code,next.paint)
				car_view.size=Vector2(464,258)
			else: car_view.set_coat(next.paint)
		if next.units.size()>1:
			tool("Previous","back","上一辆",command.bind("switch","prev"),42.)
			tool("Next","next","下一辆",command.bind("switch","next"),42.)
		if info.owned:
			button(self,"FleetCargo","cargo","货单与装卸","查看运送的货物与背包",Vector2(176,50),menu.bind("manifest"))
		if info.coatable:
			button(self,"RidePaint","paint","重喷涂装","单独调整车身和轮毂",Vector2(176,50),command.bind("equipment","paint"))
		if info.can_store:
			button(self,"RideStore","pack","收回车库","入库并保留油量和涂装",Vector2(176,50),command.bind("equipment","garage"))
	for op in info.actions:
		var b=button(self,op[0],op[1],op[2],op[2],Vector2(158,56),command.bind("equipment",op[3]),op[4])
		if op[3] in ["robot_recall","recall","tow"] and not op[4]: b.self_modulate=Mint
	if selecting: menu("manifest")
	layout(); update_tools()

func update_tools():
	if device=="drone": super.update_tools(); return
	for id in buttons: buttons[id].visible=not clear_view or id=="Clean"
	if live:
		buttons.Clean.modulate.a=.45 if clear_view else 1.
		buttons.Grid.self_modulate=Mint if grid else White
		buttons.Zoom.text="%d×"%zoom
	backdrop.visible=not clear_view
	queue_redraw()

func layout():
	super.layout()
	var mid=size*.5
	var i=0
	var start=minf(mid.x-TAB_STEP*Status.NAMES.size()*.5,size.x-252.-TAB_STEP*Status.NAMES.size())
	if is_instance_valid(car_view): car_view.position=mid-Vector2(232,151)
	for key in Status.NAMES:
		place("Fleet_"+key,start+i*TAB_STEP+3.5,23)
		i+=1
	place("Devices",28,85 if device=="drone" else 23)
	if not live: place("Channel",28,90)
	elif size.x<1340: place("Channel",92,85)
	if device!="drone":
		place("Back",28,23)
		if live:
			place("Devices",94,23)
			place("Clean",size.x-144,23)
			place("Center",size.x-87,mid.y+48)
		else:
			place("Previous",mid.x-220,mid.y-257)
			place("Next",mid.x+178,mid.y-257)
			place("FleetCargo",mid.x+285,mid.y+85)
			place("RidePaint",mid.x+285,mid.y+143)
			place("RideStore",mid.x-461,mid.y+143)
		if not info.is_empty():
			var origin=Vector2(size.x-info.actions.size()*172-20,size.y-94) if live else mid+Vector2(7-info.actions.size()*86,211)
			for op in info.actions:
				place(op[0],origin.x,origin.y)
				origin.x+=172
	if page=="devices" and is_instance_valid(popup):
		popup.position=buttons.Devices.position+Vector2(0,62)

func menu(next: String):
	if next not in ["devices","manifest"]:
		super.menu(next); return
	var opening=page!=next
	super.menu("")
	if not opening: return
	page=next
	if next=="devices":
		popup=Panel.new(); popup.name="DeviceMenu"
		popup.size=Vector2(TAB_STEP+17,13+60*Status.NAMES.size())
		popup.add_theme_stylebox_override("panel",box(Color("091b25fa"),17,Color(1,1,1,.21)))
		add_child(popup)
		var y=12
		for model in Status.NAMES:
			tab(popup,model).position=Vector2(12,y)
			y+=60
	else:
		popup=Hold.new()
		add_child(popup)
		command("manifest")
	layout()

func manifest(c):
	if page=="manifest" and popup is Hold: popup.refresh(self,c,info)

func summary() -> String:
	if info.manifest.is_empty(): return "空载"
	var first=info.manifest.keys().front()
	var cargo=Items.title(first)+" ×"+str(info.manifest[first])
	if info.manifest.size()>1: cargo+="  等 %d 种"%info.manifest.size()
	return cargo

func pad():
	if device=="drone": super.pad(); return
	var mid=size*.5
	for x in range(-18,19):
		if absi(x)<=9: continue
		for y in range(-7,8): draw_circle(mid+Vector2(x*30,y*30),1,Color(.62,.82,.9,.15))
	if device!="car": draw_texture_rect(Plans.blueprint(device),Rect2(mid-Vector2(238,207),Vector2(476,384)),false)
	var title=info.name+"  /  "+info.status
	var width=light_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,29).x
	var type_size=mini(29,floori(343.*29./maxf(1.,width)))
	label(mid+Vector2(0,-223),title,type_size,White,true)
	for i in [-1,1]:
		var pin=mid+Vector2(i*238,-12)
		stroke(pin+Vector2(i*61,0),pin,Color(.48,.8,.86,.52))
		draw_circle(pin,3,Mint)
	var left=mid+Vector2(-373,-12)
	var right=mid+Vector2(373,-12)
	var motor=device in ["motorcycle","car"]
	var tint=cell_color(energy) if info.owned else Pale
	icon("fuel" if motor else "cell",left-Vector2(0,67),tint,32.)
	var reading="—" if not info.owned else "%d%%"%Status.Drive.percent(energy)
	label(left+Vector2(0,-8),reading,40,White,true,Gauge if info.owned else light_font)
	var text="机身电量" if device==Status.BOT else "平衡车电量"
	if motor:
		text="油箱" if device=="car" else "油箱  8 L"
		if info.owned: text="油量  %s / %d L"%[Status.Drive.reading(energy,true,info.key),Status.Drive.tank(info.key)]
	label(left+Vector2(0,26),text,17,Pale,true)
	if info.owned:
		draw_rect(Rect2(left+Vector2(-71,44),Vector2(142,4)),Color(Pale,.22))
		draw_rect(Rect2(left+Vector2(-71,44),Vector2(1.42*energy,4)),tint)
		var sub=info.remark if device==Status.BOT else "预计续航  "+info.remaining if info.remaining!="" else ""
		label(left+Vector2(0,79),sub,16,Pale,true)
	icon("cargo",right-Vector2(0,67),Mint,32.)
	label(right+Vector2(0,-8),BAY.payload(device,info.mass),32,White,true,Gauge)
	var limit="载重  ·  %d / %d 件"%[info.rows.size() if info.rows.size()>0 else info.manifest.size(),BAY.SLOTS[device]]
	label(right+Vector2(0,26),limit,17,Pale,true)
	if info.owned:
		label(right+Vector2(0,66),summary(),16,Mint if info.mass else Pale,true)
	if info.distance>=0.:
		var gap=info.direction+"  ·  %.1f m"%info.distance
		var anchor=mid+Vector2(0,138)
		draw_style_box(note_shade,Rect2(anchor-Vector2(87,20),Vector2(174,40)))
		icon("distance",anchor-Vector2(62,0),Mint,21.)
		label(anchor+Vector2(14,6),gap,17,White,true)
	label(mid+Vector2(0,193),info.caption,18,Amber if info.warning else Pale,true)

func flight():
	if device=="drone": super.flight(); return
	if grid:
		for i in [1.,2.]:
			stroke(Vector2(size.x*i/3.,0),Vector2(size.x*i/3.,size.y),Color(White,.36),1.)
			stroke(Vector2(0,size.y*i/3.),Vector2(size.x,size.y*i/3.),Color(White,.36),1.)
	compass(); crosshair(size*.5)
	icon(Status.ICONS[device],Vector2(180,48),Mint,34)
	label(Vector2(210,55),info.name+"   /   "+info.status,20)
	draw_style_box(telemetry_shade,Rect2(28,size.y-145,384,116))
	value(Vector2(58,size.y-102),"mode","%.1f"%(info.speed*3.6),"km/h")
	value(Vector2(248,size.y-102),"distance","%.1f"%info.distance,"m")
	icon("cargo",Vector2(57,size.y-61),Mint,22.)
	label(Vector2(79,size.y-55),BAY.payload(device,info.mass),17)
	label(Vector2(213,size.y-55),summary(),16,Mint if info.mass else Pale)
	if orbit:
		draw_circle(origin,43,Color(Night,.46),true,-1,true)
		draw_circle(origin+stick*38,10,Mint,true,-1,true)

func power_strip():
	if device=="drone": super.power_strip()
	else:
		var at=Vector2(size.x-158 if live else size.x-103,48)
		if live:
			draw_style_box(strip,Rect2(at-Vector2(201,32),Vector2(201,64)))
			var motor=device in ["motorcycle","car"]
			meter(at-Vector2(185,0),"fuel" if motor else "cell","油量" if motor else "电量",Status.Drive.reading(energy,motor,info.key),cell_color(energy),energy)
		meter(at-Vector2(78,0),"phone","手机",str(battery)+"%",cell_color(battery),battery)
	if not live and size.x>=1280.: label(Vector2(99,56),"载具与设备",22,White)
