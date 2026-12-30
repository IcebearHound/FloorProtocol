extends RefCounted
## B4 glass house. The glass carries the latent contact, not a monster.
## Opening the lighting circuit develops one forecourt on all five panes;
## exactly one still contains a second person after the observer moves.
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const Carbon=preload("res://scripts/campaign/safe07_carbon.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Hands=preload("res://scripts/campaign/physical_items.gd")
const FILM=preload("res://assets/last_service/check_photogram.png")
const KEY="proof_"
const SHUNT="proof_light_"
const RELEASE="proof_clear_"
const REACH=2.11
const HOLD=.62
const DEVELOP=1.71
const WIDTH=Carbon.PITCH
const THRESHOLD=Carbon.GALLERY
const ROWS=Carbon.BAYS
var gallery
var stations: Node3D
var panes=[]
var panels=[]
var targets={}
var bulbs=[]
var lamps=[]
var settled=false
var reset=true
var status=-1

static func phase(at: Vector3) -> float:
	return (at.z-THRESHOLD.z)/WIDTH

static func in_lane(at: Vector3) -> bool:
	return absf(at.x-THRESHOLD.x)<1.745 and phase(at)>=.0 and phase(at)<ROWS

static func inside(book: Dictionary,point: Vector3) -> bool:
	return book.has("negative") and not book.negative.has("clear") and in_lane(point)

static func reading(book: Dictionary) -> Array:
	return ["留置室  /  投影复核","暗房  ·  核对重影" if book.negative.has("dark") else "灯路接通  ·  投影未显"]

static func label(index: int) -> Rect2i:
	return Press.tile([0,887,1774],[0,222,444,665,887],index)

func install(map: Node3D,world,office):
	gallery=office
	var root=map.get_node("Counterfoils")
	stations=Node3D.new()
	stations.name="ContactPresses"
	root.add_child(stations)
	var stock=world.checkpoint.stock
	var shape=QuadMesh.new(); shape.size=Vector2(3.756,1.409)
	# Each window has a separate, retractable screen behind its safety
	# glass. Do not change the material on the other floors' luminaires.
	for i in ROWS:
		var bay=THRESHOLD+Vector3.BACK*(WIDTH*(i+.5))
		if i in [1,3]: breaker(world,root,stock,bay,i)
		var tray=stock.piece("check_contact",stations,bay+Vector3.RIGHT*1.71)
		tray.rotation.y=-PI*.5
		var pad=stock.piece("check_contact_key",tray,Vector3(0,1.054,.436))
		var plate=Press.face(tray,Vector3(0,2.57,.249),Vector2(.762,.183),"survey",label(3),Basis.IDENTITY,.325)
		var pane=MeshInstance3D.new()
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		pane.mesh=shape
		var film=ShaderMaterial.new()
		film.shader=preload("res://shaders/check_exposure.gdshader")
		film.set_shader_parameter("film",FILM)
		pane.material_override=film
		pane.position=Vector3(0,1.706,-.079)
		tray.add_child(pane); pane.hide()
		var key=RELEASE+str(i)
		var at=tray.transform*Vector3(0,1.054,.443)
		bind_target(world,key,at,Vector3(.19,.298,.486),Vector3.LEFT,"注销重影",i)
		# Compensate for the housing on the sill without narrowing the
		# clear passage beyond the inlet lock's narrowest width.
		stop(root,bay+Vector3(1.419,.628,0.),Vector3(.286,1.256,.771))
		panes.append({"film":film,"sheet":pane,"key":key,"pad":pad,"bay":bay,"title":plate})
		for source in office.shafts[i].find_children("*","OmniLight3D",true,false):
			lamps.append([source,source.light_energy])
	# Exclude the task lamps and guide LEDs. The tube light and its
	# projected pool go out together but the outlines remain readable.
	for frame in office.frames:
		for face in frame.find_children("LS_Lamp*","MeshInstance3D",true,false):
			var shade=face.material_override.duplicate()
			face.material_override=shade
			bulbs.append([shade,shade.get_shader_parameter("light_output")])

func breaker(world,root,stock,bay: Vector3,i: int):
	var cabinet=stock.piece("check_cutout",stations,bay+Vector3.LEFT*1.58)
	cabinet.rotation.y=PI*.5
	world.depth.notices.pin("negative",cabinet.transform*Vector3(.651,1.667,.112),cabinet.basis.z)
	var bar=stock.piece("check_throw",cabinet,Vector3(-.482,1.421,.299))
	bar.rotation.x=.07
	var key=SHUNT+str(i)
	var at=cabinet.transform*Vector3(-.482,1.421,.433)
	bind_target(world,key,at,Vector3(.228,.65,.583),Vector3.RIGHT,"拉下照明总闸",i)
	stop(root,bay+Vector3(-1.436,1.374,.482),Vector3(.474,1.726,.826))
	var light=OmniLight3D.new()
	light.light_color=Color("ffe1b6")
	light.position=Vector3(.606,2.319,.354)
	light.omni_range=2.422; light.light_energy=.62
	light.distance_fade_enabled=true; light.distance_fade_begin=6.7; light.distance_fade_length=3.24
	cabinet.add_child(light)
	panels.append({"bar":bar,"key":key,"light":light})

static func stop(root: Node3D,at: Vector3,size: Vector3):
	var body=root.get_node("Structure")
	var block=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size; block.shape=shape; block.position=at
	body.add_child(block)

func bind_target(world,key: String,at: Vector3,extent: Vector3,normal: Vector3,title: String,index: int):
	targets[key]=index
	world.target(key,at,title,extent)
	world.targets[key]["front"]=normal
	world.targets[key]["reach"]=REACH

static func tick(game):
	var s=game.state
	var book=s.imprints
	var file=s.get("section_file",{})
	if not file.has("opened") or file.has("choice"): return
	if book.get("negative",{}).has("clear"): return
	for p in game.players.values():
		if not Seam.member(game,p): continue
		var lane=Walk.lane(s,p)
		if lane!=-1 and lane!=Walk.PRINT: continue
		var u=phase(p.position)
		if lane<0 and (not in_lane(p.position) or u<.291 or u>ROWS-.291): continue
		if not book.has("negative"):
			if file.has("at_desk"): continue
			book["negative"]={"at":s.elapsed,"index":posmod(s.seed+7,ROWS),"turns":0}
			game.log_event("留置值班记录","复核门后的房间还是复核门。总闸旁有张卷了边的旧规程。")
		var record=book.negative
		Walk.enter(s,p,Walk.PRINT)
		if not record.has("aisle"): record["aisle"]={}
		p.safe_until=maxf(p.safe_until,s.elapsed+2.45)
		var row=floori(u/ROWS)
		if record.aisle.get(p.peer_id,0)==row: continue
		record.aisle[p.peer_id]=row
		record.turns+=1
		record["passed"]=s.elapsed
		if record.turns==2:
			game.notify_player(p.peer_id,"玻璃上压着一层纸。对墙开关边贴着冲印规程。",3.43)

func hold(game,p,key: String,delta: float) -> bool:
	if not targets.has(key): return false
	var s=game.state
	var b=s.get("imprints",{})
	var record=b.get("negative",{})
	var t=s.elapsed
	if not inside(b,p.position) or not Seam.member(game,p) or p.focus_blocked or p.station_latched or p.monitor:
		p.hold_progress=.0
		return true
	if not game._near(p,key,REACH) or not Hands.aimed(p,game.world.targets[key].area,REACH+.438):
		p.hold_progress=.0
		return true
	if t-record.get("touched",-INF)<.454:
		p.hold_progress=.0
		return true
	p.hold_progress+=delta
	if p.hold_progress<HOLD: return true
	p.hold_progress=.0; p.station_latched=true
	if key.begins_with(SHUNT):
		if record.has("dark"): return true
		record["touched"]=t; record["dark"]=t; record["source"]=key
		game.log_event("停电复核","总闸已断开。人往一边让，看看哪扇窗里还有一个人不肯走。")
		return true
	if not record.has("dark") or t-record.dark<DEVELOP:
		game.notify_player(p.peer_id,"玻璃还没显影。对墙的规程写着「关灯后再数」。",3.2)
		return true
	record["touched"]=t; record["press"]=t; record["sample"]=targets[key]
	if record.index!=targets[key]:
		game.notify_player(p.peer_id,"这张底片只有一道影子。铜片又弹了回来。",2.89)
		return true
	record["clear"]=t
	record.erase("aisle")
	game.log_event("注销重影","那只手还贴在玻璃上。走过最后一道复核门，手才放了下来。")
	for visitor in game.players.values():
		if Walk.lane(s,visitor)==Walk.PRINT: game.notify_player(visitor.peer_id,"重影已注销。往原件复核走，到里间取底联。",3.9)
	return true

func display(game):
	var t=game.state.elapsed
	var record=game.state.get("imprints",{}).get("negative",{})
	# Even after transfer, retract every shutter and keep the darkroom
	# out of the already-filed vertical swap.
	if record.is_empty() and reset: return
	reset=record.is_empty()
	var develop=t-record.get("dark",INF)
	var cleared=t-record.get("clear",INF)
	var press_time=t-record.get("press",INF)
	var black=smoothstep(.132,.284,develop)-smoothstep(1.1,2.533,cleared)
	if settled and cleared>3.3: return
	settled=cleared>3.3
	var person=game.local_player
	var audio=game.world.imprint
	for item in bulbs: item[0].set_shader_parameter("light_output",item[1]*(1.-.975*black))
	for item in lamps: item[0].light_energy=item[1]*(1.-black)
	if develop>0. and cleared<2.533:
		for light in gallery.windows: light.light_energy=2.39*(1.-.967*black)
	var mode=2 if record.has("clear") else 1 if record.has("dark") else 0
	if mode!=status:
		for row in panes:
			Press.change(row.title,"survey",label(5 if mode==2 else 3),.38)
			game.world.targets[row.key].title=["核对投影","注销重影","本层已清"][mode]
		for panel in panels:
			game.world.targets[panel.key].title=["拉下照明总闸","总闸已断开","本层已清"][mode]
		status=mode
	for panel in panels:
		var thrown=smoothstep(.0,.301,develop)-smoothstep(1.71,2.246,cleared)
		panel.bar.rotation.x=lerpf(.07,2.25,thrown)
		panel.light.light_energy=.62-.39*black
	if record.has("passed"):
		for side in [1,ROWS-1]:
			audio.play(game,record.passed+.19,"door_pound",THRESHOLD+Vector3(0,1.637,side*WIDTH),-11.)
	if record.has("source"):
		audio.play(game,record.dark+.201,"switch",game.world.targets[record.source].position,-1.)
	var source=record.get("index",-1)
	for i in ROWS:
		var row=panes[i]
		var selected=i==record.get("sample",-2)
		var spring=smoothstep(.0,.131,press_time)-smoothstep(.251,.489,press_time)
		row.pad.position.z=.436-(.037*spring if selected else .0)
		var dx=DEVELOP-.781+.085*i
		var wave=develop-.293-.109*i
		var reveal=smoothstep(.0,.531,wave)-smoothstep(.758+i*.148,1.464+i*.141,cleared)
		row.sheet.visible=reveal>.0
		if record.has("dark"):
			audio.play(game,record.dark+dx-.556,"drawer_slide",row.bay+Vector3(1.401,2.332,0),-10.)
		if selected: audio.play(game,record.press+.08,"case_clasp",game.world.targets[row.key].position,-3.)
		if i==source and record.has("clear"):
			audio.play(game,record["clear"]+.37,"desk_knock",row.bay+Vector3(1.91,1.57,0),-1.)
			audio.play(game,record["clear"]+.796,"desk_knock",row.bay+Vector3(-1.54,1.57,0),-4.)
		if not row.sheet.visible or not is_instance_valid(person): continue
		var film=row.film
		var flash=smoothstep(.0,.123,press_time)-smoothstep(.181,.446,press_time) if selected else .0
		var directional=clampf((person.position.z-row.bay.z)*.044,-.083,.081)
		film.set_shader_parameter("lateral",directional)
		film.set_shader_parameter("eye",.256 if person.crouching else .0)
		film.set_shader_parameter("phase",t*.94+i)
		film.set_shader_parameter("residual",(1.-smoothstep(.11,.417,cleared)) if i==source else .0)
		film.set_shader_parameter("lamp",(.705-.471*flash)*reveal)
		row.sheet.scale.y=maxf(.001,reveal)
		row.sheet.position.y=2.4105-.7045*reveal
