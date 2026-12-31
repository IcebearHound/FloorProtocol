extends Node3D
## One shared two-place induction station, not a new charger per purchase.
## The inset is flush with GarageFinish. It doesn't introduce a physics
## step for the rider, the robot's return track, or the shutter sweep.
const Power=preload("res://scripts/campaign/ride_power.gd")
const Kit=preload("res://scripts/campaign/casting_surface.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const INK=Color("152d35")
const ICE=Color("65f4c2")
const AMBER=Color("ffb95b")
var slots=[]

func install(chapter):
	name="BoardInduction"
	chapter.map.add_child(self)
	set_meta("gameplay_dynamic",true)
	var plate=Kit.new()
	plate.soft(Vector3.DOWN*.004,Vector3(1.25,.008,1.016),.116,Color.WHITE,Kit.ZINC)
	plate.soft(Vector3.UP*.0002,Vector3(1.203,.003,.97),.102,Color.WHITE,Kit.RUBBER)
	plate.soft(Vector3.UP*.001,Vector3(1.085,.003,.864),.082,INK)
	# Twin traction strips flank a copper coil and an inlaid lightning bolt.
	for r in [.163,.188,.213]:
		plate.turn(Vector3.UP*.003,[Vector2(r+.008,0),Vector2(r,0)],Color.WHITE,Kit.COPPER,44)
	for side in [-1.,1.]:
		for j in range(-5,6):
			plate.box(Vector3(.347*side,.0035,j*.041),Vector3(.153,.002,.016),Color("546264"),Kit.PAINT,Basis(Vector3.UP,side*.12))
		for end in [-1.,1.]:
			plate.stud(Vector3(.547*side,.002,.414*end),.68,Basis.IDENTITY)
			for i in 3:
				plate.box(Vector3((.455-i*.038)*side,.003,.398*end),Vector3(.018,.002,.067),Kit.BELT,Kit.PAINT,Basis(Vector3.UP,.47))
	var bed=plate.bake()
	var diffuser=Kit.new()
	for side in [-1.,1.]:
		diffuser.soft(Vector3(.551*side,.003,0),Vector3(.025,.006,.62),.012,Color.WHITE)
		diffuser.rod(Vector3(0,.005,side*.37),Vector3(.128*side,.005,side*.281),.008,Color.WHITE)
	diffuser.tube([Vector3(.04,.005,-.116),Vector3(-.054,.005,.012),Vector3(.052,.005,-.012),Vector3(-.04,.005,.116)],.012,Color.WHITE)
	var strips=diffuser.bake()
	for i in Power.BEDS.size():
		var root=Node3D.new()
		root.name="Coil"+str(i+1)
		root.hide()
		add_child(root); root.global_position=chapter.ORIGIN+Power.BEDS[i]
		plate.mount_mesh(root,"ChargingPlate",bed,1,32.)
		var led=StandardMaterial3D.new()
		led.emission_enabled=true
		diffuser.mount_mesh(root,"Guides",strips,1,32.).material_override=led
		var label=Label3D.new()
		root.add_child(label)
		label.name="Status"; label.font=FONT; label.pixel_size=.00148
		label.font_size=34; label.outline_size=4; label.position=Vector3(0,.007,.423)
		label.rotation.x=-PI*.5; label.visibility_range_end=12.
		slots.append({"root":root,"led":led,"label":label,"state":""})

func present(index: int,enabled: bool,powered: bool,value: float,time: float):
	var slot=slots[index]
	if slot.root.visible!=enabled: slot.root.visible=enabled
	if not enabled: return
	var charging=powered and value>=0. and value<100.
	var tint=AMBER if not powered else ICE if value>=0. else Color("74c8e7")
	var title="无线充电" if value<0. else "充电中" if charging else "电量已满" if value>=100. else "已停靠"
	if not powered: title="供电中断"
	if value>=0.: title+="  %d%%"%Power.percent(value)
	if slot.state!=title:
		slot.state=title
		slot.label.text=title; slot.label.modulate=tint
		slot.led.albedo_color=tint.darkened(.32); slot.led.emission=tint
		slot.led.emission_energy_multiplier=.81 if powered else .12
	if charging: slot.led.emission_energy_multiplier=1.36+.57*sin(time*4.)
