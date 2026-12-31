extends Node3D
## The counter, the duplicate ticket and the empty desk all follow the same
## snapshot as the door reader. There is no local second copy of the decision.
const DARK="1e2c4a"
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const IVORY="e8dec0"
const MINT="a1ceff"
const AMBER="ffba7a"
var vacant: Node3D
var serving: Node3D
var ticket: Node3D
var original_number: Digits
var returned: Label3D
var disputed: Label3D
var desk_lights=[]
var lit_strips=[]
const Response=preload("res://scripts/campaign/safe07_knock.gd")
var bulbs=[]
var resting={}
var dimmed={}
var complete={}
var morning_lamps=[]
var bedside=[]
var assigned_slot=-1
var lamps_on=[]
var shift=""
var form: Node3D
var registered: Digits
var queue_lights=[]
var queue_labels=[]
const HotPlate=preload("res://scripts/campaign/pass_rail.gd")
var pass_rail=HotPlate.new()
var progress=[]

func build(f,c):
	# Beds, cupboards, lintels and casework are real fixtures of the P sheet.
	# Only the things a guest can change travel with this particular shift.
	var map=c.map
	var cranes=preload("res://scripts/campaign/bed_cranes.gd").new()
	cranes.name="GoodNight"; add_child(cranes); cranes.hang(c.safe07.BED_POINTS)
	for node in map.get_node("P/Circuit").get_children():
		bulbs.append([node,node.light_energy,node.light_color])
	var battens=preload("res://scripts/campaign/ward_batten.gd").new()
	for i in c.safe07.BED_POINTS.size():
		var at=c.safe07.BED_POINTS[i]
		var pin=f.group(self,at+Vector3(0,-.171,1.092))
		for side in [-1.,1.]:
			f.slab(pin,Vector3(.09*side,.078,-.033),Vector3(.023,.218,.024),"ada08e")
		pin.rotation.x=-.11
		f.slab(pin,Vector3.ZERO,Vector3(.232,.139,.024),DARK)
		Press.face(pin,Vector3(0,0,.014),Vector2(.23,.138),Print.TOKENS,Print.bedside(i),Basis.IDENTITY,.52)
		var strip=f.slab(pin,Vector3(0,.079,0),Vector3(.226,.019,.028),AMBER,true)
		strip.hide(); bedside.append(strip)
		var fixture=Vector3(at.x,1.892,at.z-(1.453 if i>=4 else 1.211))
		if i>=4:
			fixture=Vector3(at.x,1.997,-20.691)
			battens.fit(self,fixture)
		lamps_on.append(f.slab(self,fixture,Vector3(.726,.024,.168),"fff2d8",true))
		var light=SpotLight3D.new(); add_child(light)
		light.position=fixture+Vector3(0,-.047,.077)
		light.rotation.x=-1.91; light.spot_angle=48; light.spot_range=2.38
		light.light_color=Color("ffdfb9"); light.light_specular=.28
		morning_lamps.append(light)
	vacant=f.group(self,Vector3.ZERO)
	serving=f.group(self,Vector3.ZERO)
	var window=map.marker("register").origin
	var clinic=map.marker("medical").origin
	for i in 2:
		var counter=window if not i else clinic
		var top=Vector3(counter.x,1.024 if not i else counter.y,counter.z)
		# A shutter drops over the speaking grille at dawn. In the clinic
		# there is no glazing; the enamel sign stands on hinged feet instead.
		if not i:
			var shutter=f.group(vacant,top+Vector3(0,.56,.095))
			for j in 14:
				f.slab(shutter,Vector3(0,.495-.071*j,0),Vector3(.909,.069,.025),"6e6866" if j%2 else "78716d")
			f.slab(shutter,Vector3(0,-.489,.009),Vector3(.913,.051,.039),"554642")
		var closed=f.group(vacant,top+Vector3(0,.52 if not i else .227,.198))
		if i:
			closed.rotation.x=-.205
			for side in [-1.,1.]:
				var prop=f.slab(closed,Vector3(.41*side,-.056,-.157),Vector3(.031,.41,.029),"615148")
				prop.rotation.x=.73
		# The reading lamp is suspended over the inspection table, not in
		# the visitor path. The registration lamp clips to the transom.
		var hood=f.group(self,Vector3(top.x,2.612 if i else 2.221,top.z if i else top.z+.148))
		f.slab(hood,Vector3.ZERO,Vector3(1.833,.096,.221),"514645")
		if i:
			for side in [-1,1]:
				f.slab(hood,Vector3(.787*side,.399,0),Vector3(.027,.773,.027),"625f61")
		lit_strips.append(f.slab(hood,Vector3(0,-.053,0),Vector3(1.759,.021,.159),"e1efff" if i else "ffeab8",true))
		var lamp=SpotLight3D.new(); hood.add_child(lamp); lamp.position=Vector3(0,-.124,.125)
		lamp.rotation_degrees.x=-94; lamp.spot_angle=57; lamp.spot_range=2.86
		lamp.light_color=Color("e1efff" if i else "ffdcac")
		lamp.light_specular=.22; desk_lights.append(lamp)
		f.slab(closed,Vector3.ZERO,Vector3(1.14,.42,.083),"322f2c")
		for side in [-1,1]:
			var face=f.group(closed,Vector3(0,0,.046*side),PI if side<0 else 0.)
			Press.face(face,Vector3.ZERO,Vector2(1.136,.414),Print.PLATES,Print.AWAY[i],Basis.IDENTITY,.48)
		var queue=f.group(serving,top+Vector3(.832,.161,.238),-.25)
		var terminal=HotPlate.new(); terminal.cradle()
		terminal.attach(queue,"Bakelite")
		Print.display(queue,Vector3(0,0,.074),Vector2(.395,.217))
		queue_labels.append(Vfd.fit(queue,Vector3(0,.012,.077),Vector2(.324,.093),"请上前",Color(MINT)))
		progress.append(f.slab(queue,Vector3(0.,-.067,.079),Vector3(.375,.012,.009),MINT,true))
		var lamp_link=f.slab(queue,Vector3(0,.172,0),Vector3(.233,.04,.061),MINT,true)
		queue_lights.append(lamp_link)
	# The copy really crosses the counter; the number follows host registration.
	form=f.group(serving,window+Vector3(0,.008,-.183))
	f.slab(form,Vector3.ZERO,Vector3(.524,.009,.427),"bcb392")
	f.slab(form,Vector3(0,.007,0),Vector3(.498,.004,.412),IVORY)
	# The clamp reaches z=-.133; leave the title below its lower jaw.
	Press.face(form,Vector3(0,.01,.038),Vector2(.496,.334),Print.FORMS,Print.REGISTER,Basis(Vector3.RIGHT,-PI*.5),.31)
	registered=Digits.put(form,Vector3(.143,.012,.079),"",.028,Color("932e22")); registered.rotation.x=-PI*.5
	var press=HotPlate.new(); press.jotter()
	press.attach(form,"Clamp")
	var tray=HotPlate.new(); tray.apothecary()
	tray.attach(serving,"Apothecary").position=clinic+Vector3(-.676,0,-.067)
	preload("res://scripts/campaign/safe07_aidbay.gd").install(self,Vector3(window.x,1.024,window.z),clinic)
	pass_rail.install(self,c)
	# Evidence still on the counter, not a free-floating quest sheet.
	var pass_side=f.group(vacant,Vector3.ZERO)
	pass_side.transform=c.safe07.hot.transform
	var card_light=OmniLight3D.new(); pass_side.add_child(card_light)
	card_light.position=Vector3(.34,1.52,-4.378); card_light.light_energy=.21; card_light.omni_range=1.15
	card_light.light_color=Color("ffe5bb")
	var holder=f.group(pass_side,Vector3(.319,1.142,-4.764),-.12); holder.rotation.x=-.32
	var easel=preload("res://scripts/campaign/folding_place.gd").new()
	easel.docket()
	easel.attach(holder,"SpringHinge")
	var card=preload("res://scripts/campaign/replacement.gd").public_card(c.public)
	original_number=f.docket(holder,str(c.public.code),card.name)
	ticket=f.meal_ticket(holder,str(c.public.code),card.name)
	returned=Print.refund(holder,Vector3(-.136,-.084,.032),.025)
	disputed=f.ink(holder,Vector3(.083,-.085,.033),card.name.left(9)+"   "+card.serial,.017,"9f241a")
	# A narrow cold light leaks under the bedroom doors at dawn.
	for x in [-26,-10]:
		var light=OmniLight3D.new(); vacant.add_child(light); light.position=Vector3(x,.24,-9.13)
		light.light_color=Color("b8c9ea"); light.light_energy=.36; light.omni_range=2.0
	var canteen=SpotLight3D.new(); c.safe07.hot.add_child(canteen); canteen.position=Vector3(0,2.482,-4.23)
	canteen.rotation_degrees.x=-123; canteen.spot_angle=45; canteen.spot_range=4.35; canteen.light_color=Color("ffdfae")
	canteen.light_energy=1.4; canteen.light_specular=.23
	set_shift(c)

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
	var sheet=c.map.get_node("P")
	sheet.emission("Lamp",Color(.14,.12,.104) if night else Color(.68,.79,1.0) if dawn else Color.WHITE)
	for spec in bulbs:
		var lamp=spec[0]
		var at=sheet.transform*lamp.position
		var service=at.x>6. and at.z< -9.
		var hall=at.z>=-9. and at.z<=-6.
		lamp.light_energy=spec[1]*(.162 if night else (.91 if service else .61 if hall else .42) if dawn else 1.)
		lamp.light_color=spec[2].lerp(Color("cfdefb"),.69) if dawn and not service else spec[2]
		if at.z< -9. and (at.x< -22. or at.x> -14. and at.x< -6.):
			var door=Response.DOORS[0 if at.x< -22. else 1]
			if not resting.has(door): resting[door]=[]
			resting[door].append([lamp,lamp.light_energy,lamp.light_color])
	for i in morning_lamps.size():
		morning_lamps[i].light_energy=0 if night else .62 if dawn else .38
	for tube in lamps_on: tube.visible=not night

func sync(c):
	var view=c.public
	if shift!=view.stage: set_shift(c)
	var row=c.safe07.live_row(c.game.multiplayer.get_unique_id())
	var slot=int(row.get("bed",-1)) if shift!="morning" and view.flags.get("meal",false) and row.get("meal",false) else -1
	if assigned_slot!=slot:
		for i in bedside.size(): bedside[i].visible=i==slot
		assigned_slot=slot
	if shift=="morning":
		answer(view)
		ticket.visible=not view.evidence.has("morning_stub")
		returned.visible=not ticket.visible
		disputed.visible=not ticket.visible
		original_number.text="S-"+str(view.code)
		return
	if row.is_empty(): return
	var acts=view.safe07.activities
	for i in 2:
		var key="medical" if i else "register"
		var task={}
		var signer=row
		for id in acts:
			if acts[id].action==key:
				signer=view.safe07.live.get(id,row)
				task=acts[id]; break
		var done=row.get(key,false)
		var t=0.0 if task.is_empty() else clampf((float(view.total_time)-float(task.started))/c.safe07.DURATIONS[key],0,1)
		queue_lights[i].visible=task.is_empty() and not done and (not i or row.register)
		queue_labels[i].text=("检查中" if i else "登记中") if not task.is_empty() else ("已检查" if i else "已登记") if done else "请上前" if queue_lights[i].visible else "等候"
		progress[i].visible=not task.is_empty()
		progress[i].scale.x=maxf(.001,t); progress[i].position.x=-.187*(1-t)
		if not i:
			registered.text=signer.get("serial","") if (t>.48 if not task.is_empty() else done) else ""
			form.position.z=1.498+(.182 if done and task.is_empty() else lerpf(-.183,.182,smoothstep(.35,.94,t)))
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
		for socket in resting[door]:
			socket[0].light_energy=socket[1]*(1.-.78*breath)
			socket[0].light_color=socket[2].lerp(Color("ffc288"),breath*.77)
