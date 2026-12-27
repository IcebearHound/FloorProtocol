extends Node3D
## The counter, the duplicate ticket and the empty desk all follow the same
## snapshot as the door reader. There is no local second copy of the decision.
const DARK="203435"
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const IVORY="e8dec0"
const MINT="a3ebd2"
const AMBER="ffba7a"
var vacant: Node3D
var serving: Node3D
var ticket: Node3D
var original_number: Label3D
var desk_lights=[]
var lit_strips=[]
const Piping=preload("res://scripts/campaign/isolation_ward.gd")
const Response=preload("res://scripts/campaign/safe07_knock.gd")
var bulbs=[]
var diffusers=[]
var ward_light=[]
var resting={}
var dimmed={}
var complete={}
var morning_lamps=[]
var bedside=[]
var assigned_slot=-1
var lamps_on=[]
var shift=""
var form: Node3D
var registered: Label3D
var queue_lights=[]
var queue_labels=[]
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")
var pass_rail=HotPlate.new()
var progress=[]

# The clinic stock has its own mattress, side rails and castors. The baked
# bodies and their aisle targets stay in the map for aim and sleep consent.
const BED=preload("res://assets/five-day/bed.scn")

func build(f,c):
	var map=c.map
	var glazing=Piping.ceiling(self)
	var cranes=preload("res://scripts/campaign/bed_cranes.gd").new()
	cranes.name="GoodNight"; add_child(cranes); cranes.hang(c.safe07.BED_POINTS)
	var skim={}
	var band
	for i in range(572,576):
		var old=map.get_node_or_null("Baked_Label3D_"+str(i))
		if old: old.hide()
	for i in range(532,540):
		var old=map.get_node_or_null("Baked_MeshInstance3D_"+str(i))
		if old: old.hide()
	for node in map.get_children():
		if node is OmniLight3D:
			bulbs.append(node)
			diffusers.append(Piping.fit(self,node,glazing))
		if node.get_meta("asset_key","")=="residential/Prop_Misc_Ceiling_Light_Large": node.hide()
		if node.get_meta("asset_key","")=="haunted/bed":
			node.get_node("bed/Cama").hide()
		if node is MeshInstance3D and node.mesh is BoxMesh:
			var box=node.transform*node.get_aabb()
			if box.size.y>.09 and box.get_center().y>3.17 and box.size.x>21. and box.size.z>15.:
				node.material_override=Piping.plaster(node.material_override,true)
			if box.size.y>=3 and minf(box.size.x,box.size.z)<.25:
				var previous=node.material_override
				if not skim.has(previous): skim[previous]=Piping.plaster(previous,false)
				node.material_override=skim[previous]
				# Recessed ward-colour kick panels and the steel handrail cap.
				var span=Vector3(box.size.x+.012,.77,box.size.z+.012)
				var mid=box.get_center(); mid.y=.54
				var bedside_panel=f.slab(self,mid,span,"465957")
				if not band: band=Piping.trim(bedside_panel.material_override)
				bedside_panel.material_override=band
				f.slab(self,mid+Vector3.UP*.427,Vector3(span.x+.04,.069,span.z+.04),"263939")
				f.slab(self,mid+Vector3.UP*.463,Vector3(span.x+.035,.009,span.z+.035),"a69c7e")
	# The three openings are not the room numbers. Put the bed numbers
	# on the beds rather than on the doorway.
	for i in 3:
		var node=f.group(self,Vector3((i-1)*8,2.732,-1.868))
		Wayfinding.enamel(node,Vector3.ZERO,Vector3(1.87,.325,.06),Wayfinding.LIMESTONE)
		Wayfinding.enamel(node,Vector3(0,.136,.034),Vector3(1.84,.022,.01),Wayfinding.BRONZE)
		f.ink(node,Vector3(0,-.012,.036),["西 寝 室","公 共 餐 厅","东 寝 室"][i],.148,"31251d")
	var battens=preload("res://scripts/campaign/ward_batten.gd").new()
	var linen=preload("res://scripts/campaign/ward_linen.gd").new()
	for i in c.safe07.BED_POINTS.size():
		var at=c.safe07.BED_POINTS[i]
		var bed=BED.instantiate()
		bed.name="WardBed%02d"%(i+1)
		add_child(bed)
		# Keep the head end clear of the wall and the pillow below the sleep pose.
		bed.position=Vector3(at.x,0,at.z+.05)
		bed.scale=Vector3(.82,.81,.64)
		linen.fit(bed,i)
		# Clip the number to the solid part of the rail facing the aisle.
		var pin=f.group(self,bed.position+Vector3(.587,.518,.341),PI*.5)
		pin.rotation.x=-.11
		f.slab(pin,Vector3.ZERO,Vector3(.318,.139,.024),DARK)
		f.ink(pin,Vector3(0,0,.014),"%02d   床"%(i+1),.076)
		var strip=f.slab(pin,Vector3(0,.079,0),Vector3(.306,.019,.028),AMBER,true)
		strip.hide(); bedside.append(strip)
		# Only the back row has a wall batten. Its spill goes out at lights-out,
		# independently of the amber indicator for the player's assigned bed.
		if at.z< -6:
			var fixture=Vector3(at.x,1.997,-7.706)
			battens.fit(self,fixture)
			lamps_on.append(f.slab(self,fixture,Vector3(.726,.024,.168),"fff2d8",true))
			var light=SpotLight3D.new(); add_child(light)
			light.position=fixture+Vector3(0,-.035,.044)
			light.rotation.x=-1.90; light.spot_angle=52; light.spot_range=2.32
			light.light_color=Color("ffdfb9"); light.light_specular=.28
			morning_lamps.append(light)
	vacant=f.group(self,Vector3.ZERO)
	serving=f.group(self,Vector3.ZERO)
	var stack=map.get_node_or_null("office_paper_stack")
	if stack: stack.hide()
	# Bound intake ledgers instead of the old roll of paper.
	for i in 4:
		var ledger=f.group(serving,Vector3(-7.74,.988+i*.061,2.93),.087*i-.11)
		f.slab(ledger,Vector3.ZERO,Vector3(.361,.056,.46),"cbbc9d")
		for side in [-1,1]: f.slab(ledger,Vector3(0,.028*side,0),Vector3(.373,.006,.477),DARK)
		f.slab(ledger,Vector3(0,0,.232),Vector3(.372,.058,.019),DARK)
		f.slab(ledger,Vector3(-.05,0,.243),Vector3(.175,.032,.004),IVORY)
		f.slab(ledger,Vector3(.144,0,.243),Vector3(.021,.056,.004),AMBER)
	for i in 2:
		var x=14*i-7
		var desk=f.group(self,Vector3(x,0,3))
		# Cabled light canopies illuminate the worker rather than the ceiling.
		var hood=f.group(desk,Vector3(0,2.47,.31))
		for side in [-1,1]:
			f.slab(hood,Vector3(1.09*side,.421,0),Vector3(.014,.71,.014),"323737")
		Wayfinding.enamel(hood,Vector3.ZERO,Vector3(2.52,.342,.217),Wayfinding.LIMESTONE if not i else Wayfinding.PORCELAIN)
		Wayfinding.enamel(hood,Vector3(-.965,0,.115),Vector3(.55,.34,.014),Color("994628") if not i else Wayfinding.CLINIC)
		f.ink(hood,Vector3(-.965,0,.132),"0"+str(i+1),.214)
		var copy_color="31251d" if not i else Wayfinding.CLINIC.to_html(false)
		f.ink(hood,Vector3(.092,0,.119),"接 待 登 记" if not i else "医 务 检 查",.164,copy_color)
		var back=f.group(hood,Vector3(0,0,-.119),PI)
		f.ink(back,Vector3.ZERO,"01    /   接 待 登 记" if not i else "02    /   医 务 检 查",.146,copy_color)
		lit_strips.append(f.slab(hood,Vector3(0,-.18,0),Vector3(2.32,.021,.126),"ffeab8" if not i else "e1efff",true))
		var lamp=SpotLight3D.new(); hood.add_child(lamp); lamp.position=Vector3(0,-.24,.32)
		lamp.rotation_degrees.x=-99; lamp.spot_angle=57; lamp.spot_range=3.3; lamp.light_color=Color("ffdcac" if not i else "e1efff")
		lamp.light_specular=.22; desk_lights.append(lamp)
		# Service shutters, not blocking geometry in the walking lane.
		f.slab(desk,Vector3(0,.48,.406),Vector3(2.13,.756,.036),DARK)
		for j in 13:
			f.slab(desk,Vector3(-1.018+.169*j,.487,.432),Vector3(.017,.744,.013),"4d635e")
		f.slab(desk,Vector3(0,.776,.452),Vector3(2.13,.035,.012),"bfb69e")
		var closed=f.group(vacant,Vector3(x,1.166,3.196))
		f.slab(closed,Vector3.ZERO,Vector3(1.14,.42,.083),"322f2c")
		for side in [-1,1]:
			var face=f.group(closed,Vector3(0,0,.046*side),PI if side<0 else 0.)
			f.slab(face,Vector3(0,.177,.004),Vector3(1.12,.023,.012),AMBER,true)
			f.ink(face,Vector3(0,.045,.006),"暂停接待" if not i else "陈医生   /   离岗",.113)
			f.ink(face,Vector3(0,-.096,.006),"急事请拨值守直线" if not i else "08:00 – 09:00    隔离区",.063,AMBER)
		var queue=f.group(serving,Vector3(x+.847,1.115,3.128),-.25)
		var terminal=HotPlate.new(); terminal.cradle()
		terminal.attach(queue,"Bakelite")
		f.slab(queue,Vector3(0,0,.066),Vector3(.395,.217,.016),"101b1a")
		queue_labels.append(f.ink(queue,Vector3(0,.012,.077),"请上前",.066,MINT))
		progress.append(f.slab(queue,Vector3(0.,-.067,.079),Vector3(.375,.012,.009),MINT,true))
		var lamp_link=f.slab(queue,Vector3(0,.172,0),Vector3(.233,.04,.061),MINT,true)
		queue_lights.append(lamp_link)
	# The copy really crosses the counter; the number follows host registration.
	form=f.group(serving,Vector3(-7,.969,2.83))
	f.slab(form,Vector3.ZERO,Vector3(.524,.009,.427),"bcb392")
	f.slab(form,Vector3(0,.007,0),Vector3(.498,.004,.412),IVORY)
	f.slab(form,Vector3(0,.012,-.152),Vector3(.451,.002,.031),"5f7971")
	for i in 5: f.slab(form,Vector3(-.075,.012,-.086+i*.059),Vector3(.297,.002,.005),"756f61")
	registered=f.ink(form,Vector3(.139,.015,.057),"",.036,"932e22"); registered.rotation.x=-PI*.5
	var press=HotPlate.new(); press.jotter()
	press.attach(form,"Clamp")
	var tray=HotPlate.new(); tray.apothecary()
	tray.attach(serving,"Apothecary").position=Vector3(6.303,.955,2.912)
	pass_rail.install(self,c)
	# Evidence still on the counter, not a free-floating quest sheet.
	var card_light=OmniLight3D.new(); vacant.add_child(card_light)
	card_light.position=Vector3(.34,1.52,-4.378); card_light.light_energy=.21; card_light.omni_range=1.15
	card_light.light_color=Color("ffe5bb")
	var holder=f.group(vacant,Vector3(.319,1.142,-4.764),-.12); holder.rotation.x=-.32
	var easel=preload("res://scripts/campaign/folding_place.gd").new()
	easel.docket()
	easel.attach(holder,"SpringHinge")
	f.slab(holder,Vector3(0,.012,.023),Vector3(.492,.358,.01),IVORY)
	f.ink(holder,Vector3(0,.105,.03),"早餐签领     /    07",.042,DARK)
	f.slab(holder,Vector3(0,.064,.03),Vector3(.448,.005,.002),DARK)
	original_number=f.ink(holder,Vector3(0,.02,.03),"",.044,DARK)
	ticket=f.group(holder,Vector3(.014,-.086,.048)); ticket.rotation.z=.061
	f.slab(ticket,Vector3.ZERO,Vector3(.494,.117,.007),"d6ab77",true)
	f.ink(ticket,Vector3(0,0,.007),"13    S-"+str(c.public.code)+"     餐票",.049,"75291b")
	# A narrow cold light leaks under the bedroom doors at dawn.
	for x in [-8,8]:
		var light=OmniLight3D.new(); vacant.add_child(light); light.position=Vector3(x,.24,-2.45)
		light.light_color=Color("8fcdde"); light.light_energy=.36; light.omni_range=2.0
	var canteen=SpotLight3D.new(); add_child(canteen); canteen.position=Vector3(0,2.8,-4.12)
	canteen.rotation_degrees.x=-123; canteen.spot_angle=45; canteen.spot_range=4.35; canteen.light_color=Color("ffdfae")
	canteen.light_energy=1.4; canteen.light_specular=.23
	for i in 3:
		var light=OmniLight3D.new(); add_child(light)
		light.position=Vector3((i-1)*7,2.56,-.75); light.omni_range=4.8; light.light_energy=.5
		light.light_color=Color("a6d2cc"); morning_lamps.append(light)
		var batten=f.group(self,Vector3((i-1)*7,3.131,-.75))
		f.slab(batten,Vector3.ZERO,Vector3(2.62,.069,.22),"38413f")
		lamps_on.append(f.slab(batten,Vector3(0,-.041,0),Vector3(2.45,.023,.12),"cbebe3",true))
	for child in get_parent().get_children():
		if child is SpotLight3D: ward_light.append(child)
	set_shift(c)
	preload("res://scripts/campaign/safe07_aidbay.gd").install(self)

func set_shift(c):
	resting.clear(); dimmed.clear(); complete.clear()
	shift=c.public.stage
	var dawn=shift=="morning"
	var night=shift=="safe_night"
	serving.visible=not dawn; vacant.visible=dawn
	for i in 2:
		var actor=c.safe07.actors.get(i)
		if is_instance_valid(actor): actor.visible=not dawn
		lit_strips[i].visible=not dawn and not night
		desk_lights[i].light_energy=0 if dawn or night else .74
	for i in bulbs.size():
		var lamp=bulbs[i]
		var meal=lamp.position.z<0 and absf(lamp.position.x)<1
		lamp.light_color=Color("ffe2b9" if meal or not dawn else "a5ccda")
		lamp.light_energy=.14 if night else .7 if meal else (.25 if dawn else .46)
		if lamp.position.z>0 and absf(lamp.position.x)>1: lamp.light_energy=.08 if dawn else .42
		var glass=diffusers[i]
		glass.albedo_color=Color("576267") if night else Color("cde3ed") if dawn and not meal else Color("ffe5be")
		if lamp.position.z<0 and absf(lamp.position.x)>1:
			var door=Response.DOORS[0 if lamp.position.x<0 else 1]
			resting[door]=[lamp,glass,lamp.light_energy,glass.albedo_color]
	for flood in ward_light:
		flood.light_energy=.22 if night else .89 if dawn else 1.06
	for i in morning_lamps.size():
		morning_lamps[i].light_energy=0 if night else .62 if dawn else .38
	for tube in lamps_on: tube.visible=not night

func sync(c):
	var view=c.public
	if shift!=view.stage: set_shift(c)
	var row=c.safe07.live_row(c.game.multiplayer.get_unique_id())
	var slot=int(row.get("bed",-1)) if row.get("meal",false) and shift!="morning" else -1
	if assigned_slot!=slot:
		for i in bedside.size(): bedside[i].visible=i==slot
		assigned_slot=slot
	if shift=="morning":
		answer(view)
		ticket.visible=not view.evidence.has("morning_stub")
		original_number.text="12    S-"+str(view.code)+"     已领"
		return
	if row.is_empty(): return
	var acts=view.safe07.activities
	for i in 2:
		var key="medical" if i else "register"
		var task={}
		for id in acts:
			if acts[id].action==key:
				task=acts[id]; break
		var done=row.get(key,false)
		var t=0.0 if task.is_empty() else clampf((float(view.total_time)-float(task.started))/c.safe07.DURATIONS[key],0,1)
		queue_lights[i].visible=task.is_empty() and not done and (not i or row.register)
		queue_labels[i].text=("检查中" if i else "登记中") if not task.is_empty() else ("已检查" if i else "已登记") if done else "请上前" if queue_lights[i].visible else "等候"
		progress[i].visible=not task.is_empty()
		progress[i].scale.x=maxf(.001,t); progress[i].position.x=-.187*(1-t)
		if not i:
			registered.text="S-"+str(view.code) if done else ""
			form.position.z=3.194 if done and task.is_empty() else lerpf(2.823,3.194,smoothstep(.35,.94,t))
			form.rotation.y=-.14*(1-t) if not task.is_empty() else -.04

# The duplicate ticket borrows current from just this room for one
# slow breath. Use the host's time, even when paused or re-entering.
func answer(view):
	var letters=view.get("safe07",{}).get("knocks",{})
	for door in resting:
		if complete.has(door): continue
		var row=letters.get(door)
		if not row or not row.slip or row.taps.is_empty(): continue
		var dt=float(view.total_time)-Response.last(row.taps)
		if dt<0.: continue
		if dt>=1.92:
			complete[door]=true
			if not dimmed.has(door): continue
		var breath=smoothstep(.0,.36,dt)*(1.-smoothstep(.55,1.92,dt))
		dimmed[door]=breath
		var socket=resting[door]
		socket[0].light_energy=socket[2]*(1.-.71*breath)
		socket[1].albedo_color=socket[3].lerp(Color("70655b"),breath*.7)
