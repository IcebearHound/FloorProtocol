extends RefCounted
## Station hardware follows the existing interaction areas, including the
## train's acceleration. The plunger and feed only display accepted hold time.
const Parts=preload("res://scripts/campaign/residential_mesh.gd")
const BLACK=Color("171d20")
const ENAMEL=Color("193c78")
const STEEL=Color("8a93ac")
const BRASS=Color("dfa761")
const MILK=Color("f1e0b8")
const RED=Color("ad3c28")
const AMBER=Color("ffb75e")
const LIT=Color("8dd6ff")
var units={}
var tracing
var face=Basis(Vector3.RIGHT,PI*.5)

func plate(b,pos: Vector3,w: float,h: float,d: float,r: float,c: Color,finish=Parts.PAINT):
	b.soft(pos,Vector3(w,d,h),r,c,finish,face,minf(d*.28,.009))

func print_line(parent,pos: Vector3,t: String,size: float,c: Color):
	var label=Label3D.new()
	label.text=t; label.position=pos; label.modulate=c; label.font_size=72
	label.pixel_size=size/72.; label.outline_size=0
	parent.add_child(label)
	return label

func make_unit(area: Area3D,departure: bool) -> Dictionary:
	var root=Node3D.new()
	root.name="Dispatch" if departure else "TicketPress"
	area.add_child(root); root.rotation.y=PI*.5
	root.position=Vector3(.168,-.03,0) if departure else Vector3(-.04,.045,0)
	var b=Parts.new()
	var tone=RED if departure else ENAMEL
	var w=.66 if departure else .81
	var h=.87 if departure else 1.11
	plate(b,Vector3(0,0,-.123),w-.02,h-.02,.264,.052,BLACK)
	plate(b,Vector3(0,0,-.002),w,h,.057,.05,STEEL,b.METAL)
	plate(b,Vector3(0,0,.02),w-.018,h-.018,.047,.046,tone)
	plate(b,Vector3(0,0,.044),w-.062,h-.062,.008,.03,BRASS,b.METAL)
	plate(b,Vector3(0,0,.048),w-.074,h-.074,.007,.027,tone)
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var tip=Vector3(sign_x*(w*.5-.06),sign_y*(h*.5-.06),.05)
			b.turn(tip,[Vector2(.014,0),Vector2(.014,.006),Vector2(.011,.01),Vector2(0,.01)],STEEL,b.METAL,12,face)
			b.box(tip+Vector3.BACK*.01,Vector3(.015,.002,.001),BLACK,b.PAINT,Basis(Vector3.BACK,sign_x*.73))
	var y=h*.5-.116
	plate(b,Vector3(0,y,.052),w-.215,.107,.012,.012,MILK)
	print_line(root,Vector3(0,y,.059),"确 认 发 车" if departure else "本 人 脉 搏 登 记",.061,BLACK)
	var moving=Node3D.new(); root.add_child(moving)
	var part=Parts.new()
	if departure:
		var center=Vector3(0,-.038,.051)
		b.turn(center,[Vector2(.209,0),Vector2(.204,.024),Vector2(.193,.03),Vector2(.152,.03),Vector2(.146,.024),Vector2(.146,0)],BRASS,b.METAL,64,face)
		b.turn(center,[Vector2(.151,0),Vector2(.151,.019),Vector2(0,.019)],BLACK,b.PAINT,48,face)
		for i in range(-7,8):
			var r=Vector3.UP.rotated(Vector3.BACK,.212*i)
			b.rod(center+r*.218,center+r*(.245 if i%3==0 else .232),.0037,MILK,b.PAINT)
		part.turn(center,[Vector2(.131,0),Vector2(.131,.063),Vector2(.123,.076),Vector2(.108,.081),Vector2(0,.081)],MILK,b.PAINT,64,face)
		for x in [-.034,.02]:
			for sign_y in [-1,1]:
				part.box(center+Vector3(x,.022*sign_y,.082),Vector3(.069,.013,.003),RED,b.PAINT,Basis(Vector3.BACK,-sign_y*.79))
	else:
		plate(b,Vector3(0,.171,.054),.616,.292,.027,.027,STEEL,b.METAL)
		plate(b,Vector3(0,.171,.068),.588,.267,.018,.018,BLACK)
		for x in 29:
			b.box(Vector3((x-14)*.019,.171,.078),Vector3(.0014,.23,.002),ENAMEL)
		for j in 9:
			b.box(Vector3(0,.171+(j-4)*.026,.078),Vector3(.55,.0014,.002),ENAMEL)
		for x in [-.173,0.,.173]:
			var trace=[Vector2(-.086,0),Vector2(-.042,0),Vector2(-.028,.013),Vector2(-.015,-.024),Vector2(0,.095),Vector2(.014,-.058),Vector2(.026,0),Vector2(.049,.015),Vector2(.06,0),Vector2(.086,0)]
			for i in range(1,trace.size()):
				var u=trace[i-1]; var v=trace[i]
				b.rod(Vector3(x+u.x,.171+u.y,.081),Vector3(x+v.x,.171+v.y,.081),.0042,LIT,b.PAINT,6)
		plate(b,Vector3(0,-.081,.064),.554,.093,.055,.024,BRASS,b.METAL)
		plate(b,Vector3(0,-.081,.095),.487,.047,.019,.018,BLACK)
		plate(b,Vector3(0,-.107,.117),.512,.017,.055,.008,STEEL,b.METAL)
		plate(part,Vector3.ZERO,.405,.201,.006,.007,MILK)
		plate(part,Vector3(0,.072,.003),.4,.036,.002,.001,RED)
		if DisplayServer.get_name()!="headless":
			tracing=preload("res://scripts/campaign/backline_press.gd").new()
			tracing.receipt(moving)
	part.mount(moving,"Piston" if departure else "Receipt")
	var bottom=-h*.5+.108
	plate(b,Vector3(0,bottom,.053),w-.236,.078,.017,.016,BLACK)
	var lamp=print_line(root,Vector3(0,bottom,.065),"",.041,AMBER)
	b.mount(root,"Enamel",1,30.)
	var light=OmniLight3D.new(); root.add_child(light)
	light.position=Vector3(0,.14,.58); light.omni_range=1.27
	light.light_color=Color("ffe0bd"); light.light_energy=.73
	return {"moving":moving,"lamp":lamp}

func make_dispatch(area: Area3D) -> Dictionary:
	var root=Node3D.new(); area.add_child(root); root.rotation.y=PI*.5
	root.position.x=-.125; root.name="DispatchHandle"
	var b=Parts.new()
	plate(b,Vector3(0,0,-.126),.784,.932,.29,.052,BLACK)
	plate(b,Vector3(0,0,.013),.76,.914,.045,.035,BRASS,b.METAL)
	plate(b,Vector3(0,0,.031),.731,.888,.036,.026,ENAMEL)
	plate(b,Vector3(0,.291,.05),.604,.168,.018,.015,BLACK)
	var lamp=print_line(root,Vector3(0,.29,.061),"",.06,AMBER)
	for x in [-.123,.123]:
		plate(b,Vector3(x,-.048,.053),.066,.422,.015,.03,BRASS,b.METAL)
		plate(b,Vector3(x,-.048,.061),.037,.398,.012,.018,BLACK)
	for i in 9:
		for sign_x in [-1,1]:
			b.box(Vector3(sign_x*.216,.122-i*.043,.05),Vector3(.045 if i%4==0 else .021,.006,.005),MILK)
	for x in [-1,1]:
		b.rod(Vector3(0,-.127,.052),Vector3(x*.049,-.077,.052),.009,MILK,b.PAINT)
	print_line(root,Vector3(0,-.348,.056),"下 拉 换 车",.054,MILK)
	b.mount(root,"Gate")
	var handle=Node3D.new(); root.add_child(handle)
	var lever=Parts.new()
	for x in [-.123,.123]:
		lever.rod(Vector3(x,0,.052),Vector3(x,0,.203),.019,STEEL,lever.METAL,16)
	lever.rod(Vector3(-.199,0,.176),Vector3(.199,0,.176),.041,RED,lever.PAINT,32)
	for sign_x in [-1,1]:
		for i in 4:
			var x=sign_x*(.138+.016*i)
			lever.rod(Vector3(x,0,.176),Vector3(x+sign_x*.009,0,.176),.043,BRASS,lever.METAL,20)
	lever.mount(handle,"Grip")
	var glow=OmniLight3D.new(); root.add_child(glow)
	glow.position=Vector3(0,.22,.73); glow.omni_range=1.56; glow.light_color=Color("fde3bb"); glow.light_energy=.61
	return {"lamp":lamp,"moving":handle}

func station_signs(station: Node3D):
	var wall=Node3D.new(); station.add_child(wall)
	wall.position=Vector3(-7.785,1.93,45.4); wall.rotation.y=PI*.5
	var b=Parts.new()
	plate(b,Vector3.ZERO,2.37,1.17,.063,.046,BRASS,b.METAL)
	plate(b,Vector3(0,0,.03),2.34,1.14,.041,.036,ENAMEL)
	plate(b,Vector3(0,-.107,.053),2.26,.824,.024,.022,MILK)
	print_line(wall,Vector3(-.65,.443,.057),"末班车   /   07",.112,MILK)
	print_line(wall,Vector3(.72,.443,.057),"南出口   →",.123,MILK)
	for i in 3:
		var x=(i-1)*.738
		if i>0: b.box(Vector3(x-.369,-.105,.068),Vector3(.009,.73,.006),ENAMEL)
		print_line(wall,Vector3(x,-.352,.067),["南出口","三盏白灯","无人影"][i],.108,BLACK)
		if i==0:
			plate(b,Vector3(x,.006,.067),.365,.354,.015,.057,ENAMEL)
			plate(b,Vector3(x,.039,.078),.27,.151,.012,.014,MILK)
			for dx in [-.096,.096]: b.rod(Vector3(x+dx,-.119,.074),Vector3(x+dx,-.119,.08),.023,MILK,b.PAINT,16)
		elif i==1:
			for dx in [-.181,0.,.181]:
				b.rod(Vector3(dx,0,.066),Vector3(dx,0,.074),.083,ENAMEL,b.PAINT,22)
				b.rod(Vector3(dx,0,.074),Vector3(dx,0,.08),.062,MILK,b.PAINT,22)
				for sign_y in [-1,1]: b.box(Vector3(dx,sign_y*.144,.072),Vector3(.018,.066,.01),ENAMEL)
		else:
			plate(b,Vector3(x,0,.068),.43,.34,.014,.025,ENAMEL)
			for dx in [-.094,.094]: plate(b,Vector3(x+dx,0,.077),.168,.272,.012,.009,MILK)
			b.rod(Vector3(x-.091,.045,.08),Vector3(x-.091,.045,.09),.044,BLACK,b.PAINT,20)
			b.rod(Vector3(x-.091,-.115,.08),Vector3(x-.091,-.053,.08),.059,BLACK,b.PAINT,12)
			b.rod(Vector3(x-.213,.19,.134),Vector3(x+.213,-.192,.134),.021,RED,b.PAINT)
	b.mount(wall,"ServiceBoard",1,32.)
	for label in station.get_children():
		if not label is Label3D: continue
		if label.text.begins_with("候车须知") or label.text=="本人活体登记" or label.text.begins_with("调度台"):
			label.visible=false
		elif label.text.begins_with("末 班 车"):
			var sign=Parts.new()
			plate(sign,Vector3(0,0,-.048),2.69,.376,.075,.021,ENAMEL)
			sign.mount(label,"Route",1,32.)

func build(refs: Dictionary):
	station_signs(refs.targets.metro_register.area.get_parent())
	units.metro_skip=make_dispatch(refs.targets.metro_skip.area)
	for key in ["metro_register","metro_depart"]:
		var area=refs.targets[key].area
		units[key]=make_unit(area,key=="metro_depart")
	# Aim at the visible sign and the three lamps, not the opaque panel below.
	# Keep the lower part of the original sight for point-and-hold saves.
	for key in ["metro_destination","metro_lights"]:
		var area=refs.targets[key].area
		var col=area.get_child(0)
		var lift=.43 if key=="metro_destination" else .99
		var full=col.shape.size
		area.position.y+=lift
		col.position.y-=lift*.5
		col.shape=col.shape.duplicate()
		col.shape.size=full+Vector3(0,lift,.32 if key=="metro_lights" else 0.)

func sync(m,p,state: Dictionary={}):
	if not is_instance_valid(p): return
	for key in units:
		var item=units[key]
		var depart=key=="metro_depart"
		var done=m.stage=="departing" if depart else m.verified.get("p"+str(p.peer_id),false)
		var t=clampf(p.hold_progress/(2. if depart else 1.3),0.,1.) if p.hold_key==key else 0.
		if key=="metro_skip":
			item.moving.position.y=.121-.343*t
			var word="接 车 中" if m.stage=="arriving" else "本 班   %02d"%m.cycle
			if t>0.: word="换  车   %02d"%floori(t*100)
			if item.lamp.text!=word: item.lamp.text=word
			continue
		if done: t=1.
		if depart: item.moving.position.z=-.042*smoothstep(0.,1.,t)
		else:
			if t>0 and is_instance_valid(tracing): tracing.issue(state)
			item.moving.visible=t>0
			item.moving.position=Vector3(0,-.088-.109*t,.119)
			item.moving.scale.y=maxf(.01,t)
		item.lamp.modulate=LIT if done else AMBER
		var status="已发车" if depart else "已登记"
		if not done:
			status="长按确认" if depart else "等待登记"
			if depart and m.has("escort") and (m.escort<0 or m.actors[m.escort].mode!="boarded"): status="等候同行"
			if t>0.: status="%03d   /   100"%floori(t*100)
		if item.lamp.text!=status: item.lamp.text=status
