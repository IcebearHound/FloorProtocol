extends "res://scripts/campaign/feast_space.gd"
## The residents share a floor but see their own side of the ceremony.
## No AI, animation timeline or pickup can advance the host's ledger.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const Joinery=preload("res://scripts/campaign/seventh_craft.gd")
const Paper=preload("res://scripts/campaign/seventh_paper.gd")
const Gallery=preload("res://scripts/campaign/return_gallery.gd")
const Lanterns=preload("res://scripts/campaign/seventh_lanterns.gd")
const Procession=preload("res://scripts/campaign/seventh_procession.gd")
const Wings=preload("res://scripts/campaign/seventh_wings.gd")
const Horizon=preload("res://scripts/campaign/seventh_horizon.gd")
var horizon: Horizon
var bridge: Array[OmniLight3D]=[]
var lanterns: Lanterns
var procession: Procession
var wings: Wings
var night: int
var sound
var time=0.
var since=0.
var last_at=-1.
var beat=0
var builders=[]
var flame: OmniLight3D
var threshold: OmniLight3D
var bride: MeshInstance3D
var veil: ShaderMaterial
var knot: MeshInstance3D
var seats=[]
var heads=[]
var hot: int
var pair: MeshInstance3D
var plume: MeshInstance3D
var vapour: MeshInstance3D
var seat: Node3D
var tablet: Label3D
var screen: ShaderMaterial
var mark: float
var cord: MeshInstance3D
var cast: MeshInstance3D
var held: MeshInstance3D
var lamps=[]
var raise_hand=0.

# A brush of silk across the eyes covers the cut between the solid stair
# wall and the first real floorboard. It never captures the input pointer.
static func part(ui: CanvasLayer,which: int,entering: bool):
	if not is_instance_valid(ui) or DisplayServer.get_name()=="headless": return
	var cloth=ColorRect.new()
	cloth.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var silk=ShaderMaterial.new()
	silk.shader=preload("res://shaders/seventh_crossing.gdshader")
	silk.set_shader_parameter("night",which)
	silk.set_shader_parameter("going_home",not entering)
	cloth.material=silk
	ui.add_child(cloth)
	cloth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween=cloth.create_tween()
	tween.tween_method(func(v): silk.set_shader_parameter("travel",v),0.,1.,.56)
	tween.tween_callback(cloth.queue_free)

func fit(which: int,f: Dictionary,audio):
	name="Uninvited"
	night=which; sound=audio
	hot=Rite.hot_side(f); mark=Rite.mark(f)
	hide()
	var shell=Joinery.new()
	pending.append(shell.floorboards.bind(night))
	pending.append(shell.envelope.bind(night))
	pending.append(shell.threshold.bind(night))
	pending.append(shell.finish_at.bind(self,"BoardsAndLattice",night==3))
	var frame=Joinery.new()
	if night==2: lanterns=Lanterns.new()
	for row in [[1.49,Rite.GATE-.37,false],[1.49,Rite.GATE-2.73,true],[2.858,-5.549,true],[2.858,-8.323,true],[2.858,-10.916,false]]:
		if lanterns: pending.append(lanterns.bay.bind(self,row[0],row[1],row[2]))
		else: pending.append(frame.beam.bind(night,row[0],row[1],row[2]))
	if not lanterns: pending.append(frame.finish_at.bind(self,"FiveBays",night==3))
	pending.append(lights)
	var end=Joinery.new()
	if night==4:
		pending.append(end.proscenium)
		pending.append(theatre)
		wings=Wings.new()
		pending.append(wings.fit.bind(self))
	else:
		pending.append(end.memorial.bind(night==3))
		if night==2:
			pending.append(end.rail)
			pending.append(wedding)
		else:
			pending.append(end.altar)
			pending.append(funeral)
			pending.append(figures)
			procession=Procession.new()
			pending.append(procession.fit.bind(self))
			if sound!=null and not sound.samples.has("feast_porcelain"): pending.append(clink.bind(sound.samples,"feast_porcelain",1107.))
			if sound!=null and not sound.samples.has("feast_reply"): pending.append(clink.bind(sound.samples,"feast_reply",673.))
	pending.append(end.finish_at.bind(self,"FarEnd",night==3))
	if lanterns: pending.append(lanterns.fit.bind(self,shell,end))
	horizon=Horizon.new()
	horizon.install(self)
	# A Callable does not retain its RefCounted target between frames.
	builders=[shell,frame,end]

func assemble(immediate: bool):
	while not pending.is_empty():
		pending.pop_front().call()
		if not immediate and not pending.is_empty(): return
	builders.clear()

func lights():
	var tint={2:Color("ff5932"),3:Color("abcfd8"),4:Color("ffa048")}[night]
	var paper=Color("99c5d6") if night==3 else Color("ff8742")
	threshold=glow(self,Vector3(0,1.95,Rite.GATE-.81),paper,.91,3.8)
	for i in 4:
		var z=Rite.GATE-3.31-i*4.74
		bridge.append(glow(self,Vector3(0,2.16,z),tint,1.08,4.5))
	for s in [-1.,1.]:
		lamps.append(glow(self,Vector3(s*2.24,2.171,-5.42),tint,.89,3.83))
		lamps.append(glow(self,Vector3(s*2.148,2.154,-8.535),paper,.92,4.1))
	flame=glow(self,Vector3(0,2.256,-9.631),paper,.89,3.99)
	if night==4: glow(self,Vector3(0,2.16,-6.79),Color("ffcc73"),1.73,3.05)
	if night==3:
		glow(self,Vector3(.77,1.82,Rite.TRAY.z-.29),Color("ffc579"),.63,1.77)
		for s in [-1.,1.]: glow(self,Vector3(s*1.26,1.593,-9.24),Color("ffb761"),.6,1.36)
	if night==2: glow(self,Vector3(0,1.473,-7.44),Color("ffad6b"),.77,2.26)
	var word=inscription(self,Vector3(0,2.59,Rite.GATE-.211),"归",.184,Joinery.GOLD)
	word.rotation.y=PI
	word.shaded=false
	word.visibility_range_end=32.

func wedding():
	var relief=Gallery.Relief.new()
	Gallery.new().guest(relief)
	bride=relief.mount(self,"VeiledGuest")
	bride.visibility_range_end=32.
	bride.position=Vector3(0,.021,-10.064)
	bride.extra_cull_margin=1.
	veil=ShaderMaterial.new()
	veil.shader=Gallery.WINDOW
	veil.set_shader_parameter("on_floor",true)
	bride.material_override=veil
	var ribbon=Joinery.new()
	ribbon.bouquet()
	knot=ribbon.finish_at(self,"ReturnGift")
	knot.position=Rite.THREAD; knot.hide()
	couplets(true)
	var silk=Joinery.new()
	silk.borrowed_hand(false)
	held=silk.finish_at(self,"SilkInHand")
	held.hide()

func couplets(red: bool):
	for s in [-1.,1.]:
		var at=Vector3(1.1*s,1.96,-11.188)
		var words="热饭敬生人" if s>0 else "冷饭留故人"
		if red:
			var label=inscription(self,at,"一拜天地" if s>0 else "二拜高堂",.16,Joinery.GOLD)
			lanterns.sashes.append([label,"\n".join(words.split(""))])
		else:
			inscription(self,at,words,.16,Joinery.NIGHT)

func funeral():
	inscription(self,Vector3(0,2.309,-11.058),"奠",.93,Joinery.NIGHT)
	couplets(false)
	for s in [-1.,1.]:
		var chop=Joinery.new()
		chop.pair()
		var sticks=chop.finish_at(self,"Chopsticks")
		sticks.position=Vector3(s*Rite.RICE.x,1.088,Rite.RICE.z)
		if (s<0.)==(hot==0): pair=sticks
	plume=Pottery.HotPlate.plume()
	plume.name="OneWarmBowl"; plume.set_meta("optical_only",true)
	plume.position=pair.position+Vector3(0,.373,.028)
	plume.scale=Vector3(1.72,2.637,1.)
	add_child(plume)
	vapour=plume.duplicate()
	vapour.position+=Vector3(.017,.056,-.022)
	vapour.scale=Vector3(1.437,3.039,1.)
	add_child(vapour)
	seat=pivot("PlaceOfDuty",self)
	seat.position=Rite.TRAY; seat.rotation.y=-2.224
	var side_table=Joinery.new()
	side_table.seventh_seat()
	side_table.finish_at(seat,"SmallTable",true)
	tablet=inscription(seat,Vector3(0,.359,-.04),"第七席",.122,Joinery.GOLD)
	tablet.visibility_range_end=32.
	var chop=Joinery.new()
	chop.borrowed_hand(true)
	held=chop.finish_at(self,"PairInHand",true)
	held.hide()

func figures():
	var shape=Joinery.new()
	shape.mourner()
	var skull=Joinery.new()
	skull.head()
	var robe=shape.bake()
	var face=skull.bake()
	skull.mourning(false)
	for s in [-1.,1.]:
		for i in 4:
			var doll=pivot("PaperAttendant",self)
			doll.position=Vector3(s*1.57,0,-10.38) if i==3 else Vector3(s*2.898,0,-4.613-i*2.086)
			doll.rotation.y=-s*(1.235 if i==3 else PI*.5)
			var dress=MeshInstance3D.new(); dress.mesh=robe; doll.add_child(dress)
			var head=MeshInstance3D.new(); head.mesh=face; head.position=Vector3.UP*1.637
			doll.add_child(head)
			Paper.portrait(head)
			seats.append(doll); heads.append(head)

func theatre():
	screen=Paper.theatre(self,Vector2(5.04,2.515),Vector3(0,1.648,-10.212))
	screen.set_shader_parameter("mark",mark)
	var thread=Joinery.new()
	thread.tie()
	cord=thread.finish_at(self,"TieToTheScreen")
	cord.position=Rite.CORD
	# Once freed the same silhouette falls across the homeward door.
	cast=MeshInstance3D.new()
	var mesh=QuadMesh.new(); mesh.size=Vector2(1.53,2.289)
	cast.name="Following"; cast.mesh=mesh; cast.rotation.y=PI
	cast.position=Vector3(0.,1.19,Rite.GATE-.246)
	cast.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade=StandardMaterial3D.new()
	shade.albedo_texture=Paper.player
	shade.albedo_color=Color(.03,.011,.021,.85)
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	cast.material_override=shade; add_child(cast); cast.hide()

func cue(key: String,at: Vector3,level: float):
	if sound!=null: sound.spatial(key,to_global(at),level)

func play(row: Dictionary,at: Vector3,dt: float,torch=false):
	var eye=get_viewport().get_camera_3d()
	if not eye: return
	var next=int(row.get("beat",Rite.ARRIVED))
	time+=dt; since+=dt
	var stamp=float(row.get("at",0.))
	var resume=false
	if next!=beat or stamp!=last_at:
		var repeated=next==beat
		resume=(not visible or beat==0) and (next!=Rite.ARRIVED or row.get("cold",false))
		since=4. if resume else 0.
		beat=next; last_at=stamp
		if beat==Rite.ARRIVED and not repeated and not resume: cue("locker_rattle",Vector3(0,1.269,Rite.GATE-.265),-13.)
		if not resume:
			respond(row,at)
		elif night==3:
			procession.gust=0.
			procession.rustled=beat>=Rite.ANSWER
		elif night==4:
			wings.resume(beat==Rite.RELEASED)
	var flicker=.052*sin(time*8.6)+.018*cos(time*18.9)
	threshold.light_energy=(1.62 if beat==Rite.RELEASED else .82)+flicker
	flame.light_energy=.882+flicker
	var hush=beat>=Rite.CLAIM or (night==3 and (row.get("cold",false) or beat>=Rite.ANSWER))
	for i in lamps.size():
		var fade=smoothstep(i*.083,.41+i*.083,since) if hush else 0.
		lamps[i].light_energy=lerpf(.94,.22,fade)+.028*sin(time*2.31+i*1.9)
	match night:
		2:
			reply()
			lanterns.answer(self,eye,torch,dt)
		3:
			procession.escort(self,at,eye,row.get("cold",false) and beat==Rite.ARRIVED,dt)
			offering(row,at)
		4:
			projection(at)
			wings.follow(self,at,eye,dt)
	horizon.perform(self,eye,at,dt,resume)
	for i in bridge.size():
		var around=absf(bridge[i].position.z-at.z)
		var dim=smoothstep(.14*i,.44+.14*i,horizon.opening)
		var chase=.61*(1.-smoothstep(.2,4.6,around)) if horizon.departing else 0.
		bridge[i].light_energy=1.08-.53*dim+chase+.29*horizon.shock+flicker
	if held!=null:
		raise_hand=move_toward(raise_hand,1. if held.visible else 0.,dt*3.1)
		hand_pose()

func respond(row: Dictionary,at: Vector3):
	match night:
		2:
			if beat==Rite.ANSWER:
				cue("cloth",bride.position+Vector3.UP,-10.)
				cue("lung_chest",at+Vector3(-1.6,3.12,-2.31),-12.)
			if beat==Rite.CLAIM: cue("step_scrape",Rite.THREAD,-8.)
			if beat==Rite.RELEASED: cue("sleeve_swish",Rite.THREAD,-9.)
		3:
			if beat==Rite.ARRIVED and row.get("cold",false):
				procession.gust=1.8
				cue("feast_reply",Vector3(-pair.position.x,1.29,Rite.RICE.z),-4.)
				cue("desk_paper",Vector3(-1.88,1.55,at.z+.3),-8.)
			if beat==Rite.ANSWER:
				procession.gust=0.
				cue("feast_porcelain",pair.position,-7.)
			if beat==Rite.RELEASED:
				cue("feast_reply",Rite.TRAY,-8.)
				cue("lung_wash",at+Vector3(-1.23,-1.58,-1.75),-13.)
		4:
			if beat==Rite.ANSWER: cue("locker_tap",Rite.CORD,-13.)
			if beat==Rite.CLAIM: cue("bell",Rite.CORD,-16.)
			if beat==Rite.RELEASED: cue("drawer_catch",Rite.CORD,-6.)

func _process(_delta):
	if visible and held!=null and held.visible: hand_pose()

func hand_pose():
	var eye=get_viewport().get_camera_3d()
	if not eye or not held.visible: return
	# Stay within the capsule, above the lower edge of the player's lens.
	var sway=Vector3(.004*sin(1.9*time),-.172*(1.-smoothstep(.0,1.,raise_hand))+.004*sin(time*2.72),0.)
	held.global_transform=eye.global_transform*Transform3D(Basis.IDENTITY,sway).scaled(Vector3.ONE*.444)

func reply():
	var answered=beat>=Rite.CLAIM
	var taken=beat==Rite.RELEASED
	var bow=smoothstep(.0,.63,since) if beat==Rite.ANSWER else 0.
	if answered and not taken: bow=1.-smoothstep(.0,.467,since)
	veil.set_shader_parameter("seconds",time)
	veil.set_shader_parameter("bow",bow)
	veil.set_shader_parameter("empty_veil",taken)
	var advance=1. if taken else smoothstep(.0,.16,since) if answered else 0.
	bride.position.z=lerpf(-10.064,-8.719,advance)
	bride.position.y=.021+.016*sin(time*2.)-(1.041*smoothstep(.17,.799,since) if taken else 0.)
	bride.rotation.z=.055*sin(time*1.26) if taken else -.038*smoothstep(.23,.64,since) if answered else 0.
	knot.visible=beat==Rite.CLAIM
	knot.rotation.z=.071*sin(time*2.73)
	held.visible=taken

func offering(row: Dictionary,at: Vector3):
	var lifted=beat>=Rite.ANSWER
	var placed=beat==Rite.RELEASED
	var offended=row.get("cold",false) and not lifted
	plume.visible=not lifted
	vapour.visible=not lifted
	var towards=atan2(at.x-plume.position.x,at.z-plume.position.z)
	plume.rotation.y=towards
	vapour.rotation.y=towards+.63
	pair.visible=not lifted or placed
	held.visible=lifted and not placed
	if placed:
		pair.transform=seat.transform*Transform3D(Basis(Vector3.BACK,-PI*.5),Vector3(-.206,.034,.154))
		tablet.text="当\n值\n人"
	if offended and since<.57: flame.light_energy*=.15+.55*absf(cos(since*18.6))
	for i in heads.size():
		var head=heads[i]
		var here=seats[i].to_local(to_global(at))
		var turn=clampf(atan2(here.x,here.z),-1.44,1.44)
		var snap=smoothstep(.036*(i%3),.147+.036*(i%3),since)
		head.rotation.y=turn*snap if offended else (turn*.68*smoothstep(.17,.57,since) if lifted else 0.)
		head.rotation.x=-.66*smoothstep(.0,.61,since) if placed else -.063
		head.rotation.z=.18*signf(here.x)*snap if offended else 0.

func projection(at: Vector3):
	var fixed=beat==Rite.CLAIM
	var free=beat==Rite.RELEASED
	screen.set_shader_parameter("seconds",time)
	screen.set_shader_parameter("shadow_x",mark if fixed or free else clampf(at.x,-2.17,2.17))
	screen.set_shader_parameter("locked",fixed or free)
	screen.set_shader_parameter("freed",smoothstep(.0,.45,since) if free else 0.)
	screen.set_shader_parameter("match_light",1.-smoothstep(.07,.54,absf(at.x-mark)))
	var bow=smoothstep(.0,.81,since) if fixed else .044*sin(time*2.18)
	screen.set_shader_parameter("bow",1.-smoothstep(.0,.36,since) if free else bow)
	cast.visible=free and since>.24
	cast.position.x=at.x*.73
	if fixed: flame.light_energy+=.19+.08*sin(time*13.)
