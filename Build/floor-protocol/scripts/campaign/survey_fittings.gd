extends "res://scripts/campaign/field_hardware.gd"
## Drawer, mechanical telltales and the three pieces on the original moving lid.
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const FOLD=preload("res://assets/five-day/authored/linen-fold.wav")
const PIN=preload("res://assets/five-day/authored/forecourt-contact.wav")
const RUST=preload("res://assets/five-day/authored/alley-chain.wav")
const KNOCK=preload("res://assets/five-day/authored/laundry-knuckle.wav")
const BLUE=Color("144571")
const RED=Color("ae3822")
var tray: Area3D
var drawer_light: OmniLight3D
var room_light: OmniLight3D
var hatch_light: OmniLight3D
var folder_sound: AudioStreamPlayer3D
var response: AudioStreamPlayer3D
var windows=[]
var tests=[]
var initialized=false
var taken=false
var complete=false
var box: Node3D

func sound(parent,at,stream,db):
	var source=AudioStreamPlayer3D.new()
	parent.add_child(source)
	source.position=at; source.stream=stream; source.bus="SFX"
	source.unit_size=1.6; source.max_distance=13.; source.volume_db=db
	return source

func build(u,cabinet):
	var folder=u.archive
	# The original binder lies flat. The paper tab and the pickup volume
	# move with its drawer, not the cabinet's much higher fixed ray area.
	folder.get_node("Title").hide()
	var front=folder.get_node("FolderFront")
	preload("res://scripts/campaign/tool_chest.gd").bind_folder(folder,front)
	plate(front,Vector3(-.03,.06,.003),Vector3(.129,.053,.003),PAPER)
	print_on(front,Vector3(-.03,.06,.005),"检 修  /  02",.019,INK)
	plate(front,Vector3(.092,-.026,.004),Vector3(.014,.21,.007),GOLD)
	for y in [-.09,-.104]:
		plate(front,Vector3(-.052,y,.003),Vector3(.085,.005,.003),PAPER)
	tray=Area3D.new(); tray.collision_layer=0; tray.collision_mask=0; tray.set_meta("campaign_target",u.CABINET)
	folder.add_child(tray); tray.position=Vector3(0,.135,.032)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.42,.32,.14); tray.add_child(shape)
	var point=cabinet.global_transform
	drawer_light=light(self,to_local(point*Vector3(-.24,.92,.87)),Color("ffe0b0"),.0,1.85)
	folder_sound=sound(self,to_local(point*Vector3(0,.28,.3)),FOLD,-12)
	make_indicator(u)
	var center=u.c.targets.five_hatch.position+Vector3(.30,0,-.32)
	hatch_light=light(self,center+Vector3(.22,1.09,.24),Color("ffda9c"),0.,2.)
	response=sound(self,center-Vector3(.03,.47,.18),KNOCK,-8)
	response.pitch_scale=.78
	for i in u.lock_fittings.size():
		var base=u.lock_fittings[i]
		# Keep the blueprint ID legible even after the test. A separate
		# telltale in the casting signals tight / slipped without relabelling it.
		Enamel.fit(base,"LockNumber",Enamel.HATCH,Vector3(0,-.050,.001),Basis.IDENTITY,Vector2(.100,.059),Enamel.LOCKS[i])
		var lamp=plate(base,Vector3(0,-.015,.004),Vector3(.045,.007,.004),GOLD)
		var mat=lit(lamp,GOLD)
		mat.emission_energy_multiplier=0.
		var pin=base.get_node("SlidingPin")
		var grip=base.get_node("ReleaseHandle")
		var sfx=sound(base,Vector3.ZERO,RUST if i==2 else PIN,-12)
		tests.append({"ink":mat,"pin":pin,"grip":grip,"sound":sfx,
			"x":pin.position.x,"hinge":grip.rotation.x,"checked":false})

func make_indicator(u):
	# The laundry basket is 1.40 m high. Keep both flags and the handle
	# on the wall above it, facing the bathroom, rather than inside the lid.
	box=mount(self,u.c.targets.five_bypass_indicator.position,-PI/2)
	plate(box,Vector3(0,0,-.117),Vector3(.461,.36,.225),CAST)
	plate(box,Vector3(0,0,.005),Vector3(.455,.35,.027),Color("235552"))
	plate(box,Vector3(0,.102,.024),Vector3(.332,.071,.016),PAPER)
	print_on(box,Vector3(0,.102,.034),"地 铁 分 隔 闸",.034,INK)
	for side in [-1,1]:
		for y in [-.145,.145]: plate(box,Vector3(side*.199,y,.021),Vector3(.014,.014,.015),TRIM)
		var slot=mount(box,Vector3(side*.101,-.012,.026))
		plate(slot,Vector3.ZERO,Vector3(.183,.116,.031),INK)
		var flag=plate(slot,Vector3(0,0,.021),Vector3(.158,.087,.013),RED)
		var letters=print_on(slot,Vector3(0,0,.029),"",.042)
		windows.append([lit(flag,RED),letters])
		plate(box,Vector3(side*.154,-.114,.022),Vector3(.043,.021,.007),TRIM)
	print_on(box,Vector3(0,-.113,.022),"低 压 旁 路",.029)
	room_light=light(box,Vector3(-.21,.22,.5),Color("ffebbb"),0.,1.45)

func toggle(row,on: bool,words: String):
	var paint=TEAL if on else RED
	row[0].albedo_color=paint; row[0].emission=paint; row[0].emission_energy_multiplier=.39
	row[1].text=words

func sync(u,s):
	var f=u.c.public.five_day
	var here=f.event=="D5-02"
	var found=f.items.get("blueprint",false)
	var outward=u.drawer_ready()
	tray.collision_layer=4 if outward and not found else 0
	drawer_light.light_energy=1.04 if outward else .47 if here and not found else 0.
	if initialized and found and not taken: folder_sound.play()
	taken=found
	box.visible=f.event in ["D5-02","D5-03","D5-04"]
	room_light.light_energy=.47 if box.visible else 0.
	if box.visible:
		toggle(windows[0],s.metro_power,"有电" if s.metro_power else "失电")
		toggle(windows[1],s.metro_latched,"闭锁" if s.metro_latched else "未锁")
	hatch_light.light_energy=.61 if here and found else .26 if f.event=="D5-03" else 0.
	var testing=(here and f.done.has("route")) or f.event=="D5-03"
	for i in tests.size():
		var t=tests[i]
		var checked=i in s.locks
		var energy=(.3 if checked else .77) if testing else 0.
		if t.ink.emission_energy_multiplier!=energy: t.ink.emission_energy_multiplier=energy
		if t.checked==checked: continue
		t.checked=checked
		var color=(Color("fc6132") if i==2 else GREEN) if checked else GOLD
		t.ink.albedo_color=color; t.ink.emission=color
		var x=t.x+(.052 if t.checked and i==2 else 0.)
		if t.checked and initialized:
			t.sound.play()
			var test=create_tween()
			test.tween_property(t.grip,"rotation:x",t.hinge+.79,.12)
			test.parallel().tween_property(t.pin,"position:x",t.x+.052,.12)
			test.tween_property(t.pin,"position:x",x,.16)
			test.parallel().tween_property(t.grip,"rotation:x",t.hinge+(.45 if i==2 else .0),.16)
		else:
			t.pin.position.x=x
			t.grip.rotation.x=t.hinge+(.45 if t.checked and i==2 else 0.)
	if initialized and not complete and s.locks.size()==3:
		# One reply from underneath, never replay it on a restored snapshot.
		create_tween().tween_callback(response.play).set_delay(.54)
	complete=s.locks.size()==3
	initialized=true
