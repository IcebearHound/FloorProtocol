extends Node3D
## Local only. Resolve the wristband again on *every* snapshot: a previous
## holder's peer, bed, skin or name is not proof of a returning resident.
const Book=preload("res://scripts/campaign/replacement.gd")
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Setting=preload("res://scripts/campaign/opposite_setting.gd")
const VOICE=preload("res://assets/afterimage/recognition.wav")
const CLERK_IN=1.45
const CLOTH=preload("res://shaders/safe07_quilt.gdshader")
const PRINT=preload("res://assets/afterimage/crane.png")
const BLUE=Color("163170")
const RED=Color("b73722")
var grille: Node3D
var reel: MeshInstance3D
var voice: AudioStreamPlayer3D
var caption: Label3D
var number: Digits
var sheet: MeshInstance3D
var spoon: Node3D
var crumbs: MeshInstance3D
var greeted=false
var recognized=false
var slot=-1
var local_serial=""
var timed=""
var origin=0.
var last=0.

static func personal(view: Dictionary,peer: int) -> bool:
	if peer<=0 or Book.holder(view)!=peer: return false
	var serial=view.replacement.serial
	# A host can publish a new roster before the first live row for it.
	var row=view.get("safe07",{}).get("live",{}).get(str(peer),{})
	return row.get("serial",serial)==serial

static func bed(view: Dictionary) -> int:
	var id=Book.holder(view)
	if id<=0: return -1
	var row=view.get("safe07",{}).get("live",{}).get(str(id),{})
	# Use the current assignment, not the permanent torn stub from yesterday.
	if row.get("serial","")!=view.replacement.serial or row.get("ready",false): return -1
	var index=int(row.get("bed",-1))
	return index if index>=0 and index<8 else -1

static func on_pan(view: Dictionary) -> bool:
	var facts=view.evidence
	return view.stage=="morning" and not facts.has("morning_stub") and not (facts.has("morning_bowl") and facts.has("morning_log"))

func install(safe):
	name="SecondHearing"
	# A low, twin-cone talkback set bolted underneath the existing lamp.
	grille=Node3D.new()
	add_child(grille)
	var window=safe.c.map.marker("register").origin
	grille.position=Vector3(window.x,2.004,window.z+.241)
	var b=Cast.new()
	b.casting(Vector3.ZERO,Vector3(.874,.157,.124),.054,Cast.IRON,BLUE)
	b.casting(Vector3(0,0,.061),Vector3(.602,.122,.011),.028,Cast.COPPER)
	b.casting(Vector3(0,0,.068),Vector3(.588,.108,.009),.02,Cast.RUBBER)
	for sign_x in [-1.,1.]:
		var p=Vector3(.363*sign_x,0,.063)
		b.turn(p,[Vector2(.06,0),Vector2(.055,.009),Vector2(.048,.01),Vector2(.045,.003)],Cast.LIGHT,Cast.ZINC,32,Cast.FACE)
		b.turn(p,[Vector2(.046,.005),Vector2(0,.005)],BLUE,Cast.RUBBER,32,Cast.FACE)
		for j in range(-3,4):
			var width=sqrt(.044*.044-pow(j*.011,2.))
			b.rod(p+Vector3(-width,.011*j,.009),p+Vector3(width,.011*j,.009),.0027,Cast.LIGHT,Cast.ZINC)
		b.rod(p+Vector3(0,.061,-.088),p+Vector3(0,.168,-.088),.012,Cast.SHADE,Cast.ZINC)
	b.attach(grille,"Talkback")
	b=Cast.new()
	b.turn(Vector3.ZERO,[Vector2(.036,0),Vector2(.036,.006),Vector2(.032,.009),Vector2(0,.009)],RED,Cast.GLAZE,24,Cast.FACE)
	b.box(Vector3(.016,0,.01),Vector3(.028,.006,.003),Cast.LIGHT)
	reel=b.attach(grille,"Needle")
	reel.position=Vector3(-.235,0,.074)
	number=Digits.put(grille,Vector3(.196,0,.075),"",.039,Color("ffba69"),.158)
	caption=safe.fittings.ink(grille,Vector3(-.045,0,.075),"传声",.051,"ffe7bd")
	voice=AudioStreamPlayer3D.new(); grille.add_child(voice)
	voice.stream=VOICE; voice.bus="Voice"; voice.unit_size=2.2; voice.max_distance=5.
	voice.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
	voice.volume_db=-3.
	var cloth=PlaneMesh.new()
	cloth.size=Vector2(1.18,1.62); cloth.subdivide_width=48; cloth.subdivide_depth=68
	sheet=MeshInstance3D.new(); sheet.mesh=cloth; sheet.name="CraneSpread"
	sheet.extra_cull_margin=1.2
	var fabric=ShaderMaterial.new(); fabric.shader=CLOTH; fabric.set_shader_parameter("linen",PRINT)
	sheet.material_override=fabric
	add_child(sheet); sheet.hide()

func serving(dish: Node3D):
	# Hinge the spoon on the near rim. A wet trail and a few loose grains
	# stay inside this porcelain only; the archive and other dinners use
	# the unmodified shared ration mesh.
	spoon=Node3D.new(); spoon.name="EnamelSpoon"; dish.add_child(spoon)
	var b=Cast.new()
	b.turn(Vector3.ZERO,[Vector2(0,-.009),Vector2(.017,-.007),Vector2(.028,.001),Vector2(.031,.011),Vector2(.029,.013),Vector2(.025,.004),Vector2(.015,-.003),Vector2(0,-.004)],Cast.LIGHT,Cast.GLAZE,24)
	b.turn(Vector3.ZERO,[Vector2(.031,.010),Vector2(.031,.013),Vector2(.028,.013)],BLUE,Cast.GLAZE,24)
	b.soft(Vector3(0,.008,.094),Vector3(.020,.009,.148),.009,Cast.LIGHT,Cast.GLAZE)
	b.soft(Vector3(0,.013,.126),Vector3(.011,.002,.061),.005,BLUE,Cast.GLAZE)
	b.soft(Vector3(0,.014,.138),Vector3(.007,.002,.019),.003,RED,Cast.GLAZE)
	var silver=b.attach(spoon,"Glaze")
	silver.position=Vector3(0,-.009,-.063)
	spoon.position=Vector3(0,.042,.131)
	b=Cast.new()
	for i in 18:
		var a=.47+1.51*i/18.
		var r=.092+.014*sin(i*7.44)
		var edge=Vector3(r*sin(a),-.011+.528*(r-.092),r*cos(a))
		b.soft(edge,Vector3(.008,.004,.004),.002,Color("ec8c37") if i%5==0 else Cast.LIGHT,Cast.GLAZE,Basis(Vector3.UP,2.7*i))
	crumbs=b.attach(dish,"RimGrains")

func shortcut(safe,key: String) -> String:
	var view=safe.c.public
	if view.stage=="safe_night" or key not in ["register","meal","alarm"] and key not in safe.BED_KEYS: return ""
	var id=safe.c.game.multiplayer.get_unique_id()
	var row=safe.live_row(id)
	if row.is_empty() or row.get("ready",false) or view.safe07.activities.has(str(id)): return ""
	if row.get("meal_taken",false) and not row.get("meal",false): return ""
	if key=="register":
		if view.stage=="intake" and row.get("register",false): return ""
		if view.safe07.activities.values().any(func(job): return job.action=="register"): return ""
		return "再听一遍" if greeted or view.stage=="morning" else "按传声钮"
	if key=="meal": return "碰一下碗沿" if on_pan(view) else ""
	if key=="alarm":
		if view.stage!="morning": return ""
		return "切回值守台" if safe.fittings.intercom.on_corridor() else "看寝室走廊"
	if safe.BED_KEYS.find(key)==bed(view): return "按下被角"
	return ""

func touch(safe,key: String) -> bool:
	if shortcut(safe,key).is_empty(): return false
	var c=safe.c; var p=c.game.local_player
	if c.paused or c.failure or not is_instance_valid(p) or p.downed or p.hidden or p.captured or p.traversing: return false
	if not c.targets.has(key) or not c.Reach.accessible(p,c.targets[key]): return false
	if key=="alarm":
		safe.fittings.intercom.switch_corridor(c)
		return true
	if timed==key and c.public.total_time-origin<.72: return true
	start(safe,key)
	return true

func start(safe,key: String):
	var c=safe.c
	stop()
	timed=key; origin=float(c.public.total_time); last=0.
	match key:
		"register":
			greeted=true
			c.game.sound.spatial("switch",grille.global_position,-17.)
			voice.play(0. if recognized else CLERK_IN)
		"meal": c.game.sound.spatial("supper_ping",safe.serving_bowls[0].global_position,-11.)
		_:
			var pos=sheet.to_local(c.game.local_player.global_position)
			sheet.material_override.set_shader_parameter("side",1. if pos.x>0. else -1.)
			c.game.sound.spatial("cloth",sheet.global_position+Vector3.UP*.81,-11.)

func stop():
	if timed=="register":
		voice.stop(); caption.text="传声"; number.text=""; reel.rotation.z=0.
	timed=""

func sync(safe,registering: bool):
	var c=safe.c; var view=c.public; var p=c.game.local_player
	if not is_instance_valid(p):
		stop(); greeted=false; local_serial=""; recognized=false
		sheet.hide()
		if is_instance_valid(spoon):
			spoon.hide(); crumbs.hide()
			Setting.set_portion(spoon.get_parent().get_node("RiceAndStew"),1.)
		return
	var id=c.game.multiplayer.get_unique_id()
	var serial=view.get("wristbands",{}).get(str(id),{}).get("serial","")
	var mine=personal(view,id)
	var actual=bed(view)
	if local_serial!=serial or recognized!=mine:
		stop(); greeted=false; local_serial=serial; recognized=mine
	if slot!=actual:
		if timed in safe.BED_KEYS: stop()
		slot=actual
		if slot>=0: sheet.position=safe.BED_POINTS[slot]+Vector3(0,-.824,.211)
	var clock=float(view.total_time)
	var idle=c.actions.talking.is_empty() and not c.game.ui_block and not c.paused and not c.failure
	if view.stage=="safe_night" or not idle or timed=="register" and registering or timed=="meal" and not on_pan(view):
		stop()
	if idle and view.stage=="intake" and not greeted and not registering and not serial.is_empty() and not safe.live_row(id).get("register",false):
		var at=grille.to_local(p.global_position)
		if at.z>.15 and at.z<3.8 and absf(at.x)<1.64 and c.Reach.accessible(p,c.targets.register,3.9):
			start(safe,"register")
	var age=maxf(0.,clock-origin)
	if timed=="register": greet(safe,age)
	sheet.visible=slot>=0 and view.stage!="safe_night" and sheet.global_position.distance_squared_to(p.global_position)<144.
	if sheet.visible: breathe(safe,clock,age)
	if view.stage=="morning": breakfast(safe,age)
	last=age

func greet(safe,age: float):
	var c=safe.c
	var old=recognized and age<CLERK_IN
	var length=2.62 if recognized else 1.32
	if age>=length or c.game.local_player.global_position.distance_squared_to(grille.global_position)>25.:
		stop(); return
	caption.text="回来了呀。" if old else "到了就好。"
	number.text=local_serial if recognized else ""
	reel.rotation.z=-1.13+.27*sin(age*18.)
	if recognized and last<CLERK_IN and age>=CLERK_IN:
		c.game.sound.spatial("recorder_arm",grille.global_position,-21.)
	if c.public.stage!="intake": return
	var actor=safe.actors.get(0)
	var hands=safe.counters.poses.get(0)
	if not is_instance_valid(actor) or not is_instance_valid(hands): return
	var look=actor.to_local(c.game.local_player.global_position)
	var nod=smoothstep(.06,.48,age)*(1.-smoothstep(length-.45,length,age))
	var lift=nod*(1.-smoothstep(1.14,1.74,age)) if recognized else 0.
	hands.show_hands({"right":actor.to_global(Vector3(-.228,1.067+.368*lift,.36))},-.19*nod,clampf(atan2(look.x,look.z),-.42,.42)*nod)
	hands.lean=.13*nod
	hands.approach=nod

func breathe(safe,clock: float,age: float):
	var pressing=timed in safe.BED_KEYS
	var response=0.
	var dent=0.
	if pressing:
		dent=smoothstep(0.,.19,age)*(1.-smoothstep(.35,.61,age))
		if recognized:
			response=smoothstep(.58,.94,age)*(1.-smoothstep(1.18,1.77,age))
			if last<.61 and age>=.61 and age<1.1:
				safe.c.game.sound.spatial("other_sheet",sheet.to_global(Vector3(0,.86,-.5)),-13.)
			if last<.92 and age>=.92 and age<1.4:
				safe.c.game.sound.spatial("other_bed",sheet.to_global(Vector3(0,.4,-.52)),-16.)
		if age>=1.82: stop()
	var fabric=sheet.material_override
	fabric.set_shader_parameter("sleeper",1. if recognized else 0.)
	fabric.set_shader_parameter("inhale",.5+.5*sin(clock*1.74) if recognized and safe.c.game.horror_fx else .35)
	fabric.set_shader_parameter("answer",response)
	fabric.set_shader_parameter("touch",dent)

func breakfast(safe,age: float):
	var dish=safe.serving_bowls[0]
	if not is_instance_valid(spoon) or spoon.get_parent()!=dish: serving(dish)
	var food=dish.get_node("RiceAndStew")
	var contact=timed=="meal"
	var answer=0.
	if contact:
		if recognized:
			answer=smoothstep(.21,.46,age)*(1.-smoothstep(.57,.72,age))
			if last<.71 and age>=.71 and age<1.:
				safe.c.game.sound.spatial("supper_answer",dish.global_position,-9.)
		if age>=1.18: stop()
	var amount=.5-.128*answer if recognized else 1.
	if not is_equal_approx(food.scale.x*food.scale.x,amount): Setting.set_portion(food,amount)
	crumbs.visible=recognized
	# Step clear when the gesturing hand or the pair of real sticks moves
	# this evidence; do not change its root, underside or support contacts.
	var rods=safe.service_view.setting.sticks
	spoon.visible=safe.c.actions.talking!="meal" and not rods.visible
	var rattle=.128*sin(37.*age)*exp(-age*6.) if contact else 0.
	if contact and rods.visible:
		# The opposite place setting owns this pose, resetting it before
		# every frame. Pivot about the contact at the far rim, never the slip.
		rods.rotate_object_local(Vector3.RIGHT,-.081*answer-.18*absf(rattle))
	spoon.rotation=Vector3(-.34+.18*answer+rattle,0.,0.)
	spoon.position.y=.042+.027*answer
