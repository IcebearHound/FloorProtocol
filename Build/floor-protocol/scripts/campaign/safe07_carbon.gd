extends RefCounted
## The six offices travel behind a single fixed inspection window.
## The level plates, desk, roller blinds and inspection holes belong to
## the building. The night shift only changes what is behind them.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const Station=preload("res://scripts/campaign/october88_station.gd")
const Shears=preload("res://scripts/campaign/october88_shears.gd")
const Admission=preload("res://scripts/campaign/replacement.gd")
const Cuff=preload("res://scripts/campaign/ward_band.gd")
const PITCH=Walk.GLASS
const FLOOR=-12.6
const DESK=Vector3(-9.,FLOOR,-7.)
const WEST=File.END
const LEDGE=Vector3(6.88,-8.225,-.423)
const HALF_BAY=1.518
const GIRO=7.32
var room: Node3D
var workshop: Node3D
var plant
var gallery
var notice: MeshInstance3D
var roll: Node3D
var cars: Node3D
var offices=[]
var shutters=[]
var windows=[]
var keys=[]
var trays=[]
var slip: MeshInstance3D
var cancelled: MeshInstance3D
var machines=[]
var release=Shears.new()
var glass=preload("res://scripts/campaign/october88_glass.gd").new()
var tea=preload("res://scripts/campaign/relief_desk.gd").new()
var worker
var duplicate
var previous=-1
var shown=-1

func install(map: Node3D,world):
	plant=world.layout.floors[2]
	gallery=world.layout.floors[3]
	room=Station.pivot(map,"Counterfoils",Vector3.ZERO)
	workshop=Station.pivot(map,"FalseDuct",Vector3.ZERO)
	reclaim(world)
	travelling()
	# One of the leaves is a reversing enamel cassette.
	var gate=world.doors.door_survey
	notice=sign_face(gate.slab,Vector3(0,1.637,.107),0.,4,.824)
	machines=Station.assemble(map,world)
	release.install(room,world)
	glass.install(room,world,DESK,workshop)
	tea.install(room,gallery.get_node("Details/counterfoil"))

static func clipping(index: int) -> Rect2i:
	return Press.tile([0,768,1536],[0,173,343,513,683,844,1024],index)

static func sign_face(parent: Node3D,at: Vector3,angle: float,index: int,w: float):
	return Press.face(parent,at,Vector2(w,w*202./1012.),"transom",clipping(index),Basis(Vector3.UP,angle),.41)

func travelling():
	roll=plant.piece("check_roll",workshop,Vector3(LEDGE.x,-5.573,-.781))
	roll.rotation.y=PI
	roll.scale=Vector3(5.756,1.60,1)
	roll.hide()
	cars=Station.pivot(workshop,"MobileOffices",LEDGE)
	for i in 6:
		var bay=plant.piece("check_bay",cars)
		bay.rotation.y=PI
		bay.scale=Vector3(.662,.793,.736)
		sign_face(bay,Vector3(-.278,2.104,-.155),0.,[0,1,2,3,0,9][i],1.871)
		var frame=BoxMesh.new()
		frame.size=Vector3(1.931,.429,.047)
		var back=MeshInstance3D.new()
		back.mesh=frame
		back.material_override=plant.coating("Alloy")
		back.position=Vector3(-.278,2.104,-.181)
		bay.add_child(back)
		Station.pool(bay,Vector3(.13,2.273,-1.783),1.89)
		offices.append(bay)
	cars.hide()

func reclaim(world):
	var details=gallery.get_node("Details")
	for i in 2:
		keys.append(details.get_node("button_%d"%i))
		trays.append(details.get_node("bottom_%d"%i))
		world.targets[File.KEYS[i]].front=Vector3.BACK
	for i in Walk.BLOCKS:
		shutters.append(details.get_node("film_blind_%d"%i))
		var id=world.layout.at(Walk.INLET+Vector3((i+.5)*PITCH,0,-1.4)).id
		windows.append(world.display.room_lights.get(id,[]))
	var desk=details.get_node("counterfoil")
	slip=sign_face(desk,Vector3(0,2.692,.193),0.,3,1.485)
	cancelled=Station.sign_at(desk,slip.position,1.275,3)
	cancelled.hide()

func tick(game):
	var s=game.state
	var b=s.imprints
	var file=s.get("section_file",{})
	if file.has("matched") and not file.has("opened") and not file.has("beckon"):
		for p in game.players.values():
			if Cues.awake(s,p) and absf(p.position.y-WEST.y)<.51 and Rect2(-23.71,-19.,19.49,3.).has_point(Vector2(p.position.x,p.position.z)):
				file["beckon"]=s.elapsed
				break
	if s.get("elevator_called",false) or s.elapsed<b.get("until",0.) or b.has("train"): return
	for p in game.players.values():
		if absf(p.position.y+8.4)>.51 or not Rect2(3.04,-4.,7.711,3.).has_point(Vector2(p.position.x,p.position.z)): continue
		if not Cues.awake(s,p) or not Cues.calm(s,p): continue
		if not game.director.observing(p,Vector3(clampf(p.position.x,4.3,9.471),-6.88,-1.14)) and absf(p.velocity.x)<.73: continue
		b["clerk"]=Admission.likeness(s,s.get("double_entry",{}).get("face",p.avatar.appearance))
		Cues.enter(s,p,"train",GIRO+.71)
		game.log_event("维护廊 · 废弃风道","本该是风管的地方，六间办公室正接连向西滑过去。玻璃上的磨砂线纹丝不动。")
		return

func display(game):
	var s=game.state
	var b=s.get("imprints",{})
	var file=s.get("section_file",{})
	var t=s.elapsed
	var audio=game.world.imprint
	room.visible=gallery.visible
	workshop.visible=plant.visible
	var opened=file.has("opened")
	var filed=file.get("choice")=="sign"
	var code=int(file.has("knock") and not opened)+int(opened)*2+int(filed)*4
	if code!=previous:
		Press.change(notice,"transom",clipping(5 if code==1 else 4),.31)
		plant.shift_frame(plant.get_node("Details/plate_end"),"AtrDatumShift",Vector2(.5,0) if opened else Vector2.ZERO)
		gallery.shift_frame(gallery.get_node("Details/plate_start"),"AtrDatumShift",Vector2(.5,0) if filed else Vector2.ZERO)
		previous=code
	if file.has("knock"):
		audio.play(game,file.knock,"desk_knock",WEST+Vector3(0,1.419,-.81),-3.)
	if opened:
		audio.play(game,file.opened,"desk_knock",WEST+Vector3(0,1.56,.41),-1.)
		audio.play(game,file.opened+.23,"drawer_slide",WEST+Vector3.UP*2.016,-4.)
		audio.play(game,file.opened+.88,"lift_seal",WEST+Vector3.UP*2.319,-9.)
	glass.west(game,file,t,WEST)
	office_run(game,b,t)
	var known=b.get("notices",{})
	for machine in machines: machine.present(game,known)
	release.present(game,file)
	tea.present(game,file)
	file_lift(game,file,t)
	glass.present(game,file,t)
	desk_action(game,file,t)

func office_run(game,b: Dictionary,t: float):
	var age=t-b.get("train",INF)
	# If someone calls from the dry main, an office already seen glides
	# back to the glass for four seconds. A second witness can see it.
	var beckon=t-game.state.get("section_file",{}).get("beckon",INF)
	var second=age>=GIRO+4.6 and beckon>=0. and beckon<4.3 and b.has("clerk")
	var active=age>=0. and age<GIRO+4.16
	cars.visible=second or (active and age>.548 and age<GIRO+3.468)
	roll.visible=active or second
	if not active and not second: return
	if second: age=GIRO+1.
	# Two very brief closures hide the exchange. The sill, etched film,
	# grille and pulley stops never move, even at the ends of the run.
	var close=smoothstep(.0,.51,age)-smoothstep(.618,1.376,age)
	close+=smoothstep(GIRO+2.62,GIRO+3.39,age)-smoothstep(GIRO+3.531,GIRO+4.126,age)
	roll.scale.y=maxf(.031,1.669*close)
	var travel=smoothstep(.943,GIRO,age)
	for i in offices.size():
		var x=LEDGE.x+(i-1.-3.*travel)*2.*HALF_BAY
		var a=maxf(1.679,x-HALF_BAY)
		var edge=minf(11.844,x+HALF_BAY)
		var bay=offices[i]
		# Fold the outboard return into the jamb, never into the next room.
		bay.visible=edge-a>.04
		if not bay.visible: continue
		bay.position.x=.5*(a+edge)-LEDGE.x
		bay.scale.x=(edge-a)/4.584
	var audio=game.world.imprint
	for i in 3:
		var at=LEDGE+Vector3((i-1)*2.4,1.895,0)
		audio.play(game,b.train+.19*i,"drawer_slide",at,-8.)
		audio.play(game,b.train+1.017+1.838*(2-i),"lift_drive",at,-9.)
	audio.play(game,b.train+GIRO,"lift_seal",LEDGE+Vector3.UP*1.254,-5.)
	audio.play(game,b.train+GIRO+2.693,"drawer_slide",LEDGE+Vector3.UP*2.451,-5.)
	if DisplayServer.get_name()=="headless": return
	if not is_instance_valid(worker):
		worker=Avatar.new(); cars.add_child(worker)
		worker.build(false,0,b.clerk,true)
	elif worker.appearance!=b.clerk: worker.change_appearance(b.clerk)
	worker.position=Vector3(6.*HALF_BAY*(1.-travel),.0,1.943)
	worker.visible=worker.position.x<4.187
	worker.rotation.y=PI+1.341*(1.-smoothstep(GIRO-.33,GIRO+1.311,age))
	if second:
		worker.position.y=-2.37*smoothstep(3.43,4.28,beckon)
		worker.rotation.y=.91*smoothstep(1.84,2.86,beckon)

func file_lift(game,file: Dictionary,t: float):
	var age=t-file.get("filed",INF)
	var retired=file.get("choice")=="retire"
	for i in Walk.BLOCKS:
		var stamp=.47+.89*(Walk.BLOCKS-i-1)
		var drop=.0 if retired else smoothstep(stamp,stamp+1.56,age)
		shutters[i].scale.y=lerpf(.118,1.407,drop)
		var fade=smoothstep(stamp-.11,stamp+.176,age)-smoothstep(stamp+.411,stamp+.986,age)
		for lamp in windows[i]: lamp["anomaly"]=1.-.97*fade
		if file.has("filed"):
			var at=Walk.INLET+Vector3(PITCH*(i+.5),1.819,-.231)
			if retired:
				game.world.imprint.play(game,file.filed+stamp,"switch",at,-9.)
				continue
			game.world.imprint.play(game,file.filed+stamp,"drawer_slide",at,-6.)
			game.world.imprint.play(game,file.filed+stamp+1.434,"case_clasp",at,-5.)

func desk_action(game,file: Dictionary,t: float):
	var choice=file.get("choice","")
	var retired=choice=="retire"
	var index=8 if retired else 10 if choice=="withdraw" else 11 if choice=="sign" else 3
	if index!=shown:
		if not retired: Press.change(slip,"transom",clipping(index),.37)
		slip.visible=not retired; cancelled.visible=retired
		shown=index
	for i in 2:
		var progress=.0
		for p in game.players.values():
			if p.hold_key==File.KEYS[i]: progress=maxf(progress,p.hold_progress/File.HOLD)
		var stroke=smoothstep(.0,.49,t-file.get("filed",INF))
		if file.get("offer",{}).get("key")==File.KEYS[i]: progress=1.
		if choice==File.CHOICES[i]: progress=1.
		keys[i].position.y=1.279-.037*progress
		trays[i].scale.y=1.48*(1.-progress*.72)*(.067+.933*(1.-stroke))
		trays[i].visible=stroke<1.
		game.world.targets[File.KEYS[i]].title=File.STAMPS[File.CHOICES.find(choice)] if file.has("choice") else File.CAPTIONS[i]+" · 按住 E"
	var seen=file.has("at_desk") and (index not in [8,10] or t-file.filed<1.88)
	if is_instance_valid(duplicate): duplicate.visible=seen
	if not seen or not game.local_player or DisplayServer.get_name()=="headless": return
	# The display case and the person behind its glass refer to a single
	# public wristband. Earlier saves have no recorded likeness.
	var own=Admission.likeness(game.state,game.local_player.avatar.appearance)
	if not is_instance_valid(duplicate):
		duplicate=Avatar.new(); room.add_child(duplicate)
		duplicate.remove_from_group("dialogue_actors")
		duplicate.build(false,0,own)
		Cuff.wear(duplicate,File.October.band(game.state))
	elif duplicate.appearance!=own:
		duplicate.change_appearance(own)
		Cuff.wear(duplicate,File.October.band(game.state))
	var depth_in=1.-smoothstep(.0,1.78,t-file.at_desk)
	var testing=file.get("offer",{}).get("key","")
	var cutting=testing==File.KEYS[2]
	var signing=testing==File.KEYS[1]
	var pleading=(glass.fearful(game) or cutting) and choice.is_empty()
	duplicate.locomotion="offer" if signing else "stun" if pleading else "offer" if choice.is_empty() else "idle"
	if is_instance_valid(duplicate.detailed_face):
		var smile=.72 if choice.is_empty() and not pleading else .0
		duplicate.detailed_face.set_instance_shader_parameter("crooked_smile",smile)
		duplicate.detailed_face.set_instance_shader_parameter("expression",-.67-.17*sin(t*6.) if pleading else .0)
		duplicate.detailed_face.set_instance_shader_parameter("speech",Vector2(.6+.28*sin(t*5.),.4) if pleading else Vector2.ZERO)
	duplicate.position=DESK+Vector3(.381,-1.974*smoothstep(.85,1.877,t-file.get("filed",INF)) if index==10 else .0,-.889-.585*depth_in)+Vector3.BACK*(.079*absf(sin(t*4.47)) if pleading else .0)
	duplicate.rotation.y=.311*sin(minf(2.93,t-file.at_desk))
	# No per-viewer impostor. From across the room a witness can watch
	# both copies turn towards one another, even if the host is elsewhere.
	var target=game.players.get(Admission.holder(game.state))
	if choice.is_empty() and target and not target.hidden and not target.captured:
		var toward=target.global_position-duplicate.global_position
		if toward.z>.14 and absf(toward.y)<1.9 and toward.length_squared()<28.:
			var turn=clampf(wrapf(atan2(toward.x,toward.z),-PI,PI),-.94,.94)
			duplicate.rotation.y=lerp_angle(duplicate.rotation.y,turn,smoothstep(.88,2.14,t-file.at_desk))
	if signing:
		var writing=t-file.offer.at
		duplicate.position+=Vector3(.084*sin(18.*writing),-.057*absf(sin(8.1*writing)),.097)*smoothstep(.0,.26,writing)
	if retired:
		var depart=smoothstep(.23,1.86,t-file.filed)
		duplicate.position+=Vector3(1.874,0,-.688)*depart
		duplicate.rotation.y+=1.989*smoothstep(.0,.61,t-file.filed)
