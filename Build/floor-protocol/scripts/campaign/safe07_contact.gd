extends RefCounted
## B4 glass house. The glass carries the latent contact, not a monster.
## Opening the lighting circuit develops one forecourt on all five panes;
## exactly one still contains a second person after the observer moves.
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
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
const WIDTH=Walk.GLASS
const THRESHOLD=Walk.INLET
const ROWS=Walk.BLOCKS
const MASTER=SHUNT+"main"
var shared=[]
var stations: Node3D
var panes=[]
var panels=[]
var targets={}
var lamps=[]
var settled=false
var reset=true
var status=-1

static func phase(at: Vector3) -> float:
	return (at.x-THRESHOLD.x)/WIDTH

static func in_lane(at: Vector3) -> bool:
	var v=at.z-THRESHOLD.z
	return absf(at.y-THRESHOLD.y)<.63 and v>=0. and v<6. and phase(at)>=0. and phase(at)<ROWS

static func inside(book: Dictionary,point: Vector3) -> bool:
	return book.has("negative") and not book.negative.has("clear") and in_lane(point)

static func reading(book: Dictionary) -> Array:
	return ["留置室  /  投影复核","暗房  ·  核对重影" if book.negative.has("dark") else "灯路接通  ·  投影未显"]

static func label(index: int) -> Rect2i:
	return Press.tile([0,887,1774],[0,222,444,665,887],index)

func install(map: Node3D,world,office):
	stations=Node3D.new()
	stations.name="ContactPresses"
	map.get_node("Counterfoils").add_child(stations)
	var shape=QuadMesh.new()
	shape.size=Vector2(3.384,1.344)
	var details=office.gallery.get_node("Details")
	for i in ROWS:
		var bay=THRESHOLD+Vector3.RIGHT*(WIDTH*(i+.5))
		if i in [1,3]:
			breaker(world,details.get_node("cut_%d"%i),details.get_node("knife_%d"%i),SHUNT+str(i),i)
		else: shared.append(details.get_node("spectator_%d"%i))
		var tray=details.get_node("press_%d"%i)
		var pad=details.get_node("reed_%d"%i)
		shared.append(tray)
		shared.append(pad)
		var plate=Press.face(tray,Vector3(0,2.57,.249),Vector2(.762,.183),"survey",label(3),Basis.IDENTITY,.325)
		var pane=MeshInstance3D.new()
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		pane.mesh=shape
		var film=ShaderMaterial.new()
		film.shader=preload("res://shaders/check_exposure.gdshader")
		film.set_shader_parameter("film",FILM)
		pane.material_override=film
		var surface=world.layout.mount("film_%d"%i)
		pane.position=surface
		stations.add_child(pane)
		pane.hide()
		var key=RELEASE+str(i)
		targets[key]=i
		world.targets[key]["front"]=Vector3.BACK
		world.targets[key].area.collision_layer|=Walk.mask(Walk.PRINT)
		panes.append({"film":film,"sheet":pane,"key":key,"pad":pad,"bay":bay,
			"title":plate,"home":pad.position.z,"surface":surface})
		lamps.append_array(office.windows[i])
	lamps.append_array(world.display.room_lights.get("contact",[]))
	breaker(world,details.get_node("master_switch"),details.get_node("master_throw"),MASTER,-1)

func breaker(world,cabinet: Node3D,bar: Node3D,key: String,i: int):
	if i>=0:
		shared.append(cabinet)
		shared.append(bar)
		world.targets[key].area.collision_layer|=Walk.mask(Walk.PRINT)
	var normal=cabinet.global_basis.z
	world.depth.notices.pin("negative",cabinet.to_global(Vector3(.651,1.667,.112)),normal)
	bar.rotation.x=.07
	world.targets[key]["front"]=normal
	targets[key]=i
	panels.append({"bar":bar,"key":key})

static func prepare(game) -> Dictionary:
	var s=game.state
	var book=s.imprints
	if not book.has("negative"):
		book["negative"]={"at":s.elapsed,"index":posmod(s.seed+7,ROWS),"turns":0}
		game.log_event("留置值班记录","复核门后的房间还是复核门。总闸旁有张卷了边的旧规程。")
	return book.negative

static func compare(p,record: Dictionary,u: float):
	# The contact at the copper switch is the centre sight. The second
	# sight comes from looking back across either brass edge of the berth.
	# Partners can observe and operate separately.
	var i=floori(u)
	if i<0 or i>=ROWS or p.monitor or p.focus_blocked: return
	if record.get("offsets",0)&(1<<i): return
	var point=THRESHOLD+Vector3(WIDTH*(i+.5),1.773,0)
	if absf(p.position.x-point.x)<.645: return
	var yaw=p.yaw if p.local else p.target_yaw
	var face=Vector3(-sin(yaw)*cos(p.pitch),sin(p.pitch),-cos(yaw)*cos(p.pitch))
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	if face.dot(eye.direction_to(point))>.746:
		record["offsets"]=record.get("offsets",0)|(1<<i)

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
		if file.has("at_desk") and not book.has("negative"): continue
		var record=prepare(game)
		if record.has("dark") and s.elapsed-record.dark>=DEVELOP: compare(p,record,u)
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
	var file=s.get("section_file",{})
	var master=key==MASTER and file.has("entered") and not file.has("choice") and Walk.lane(s,p)==-1
	var aisle=Walk.lane(s,p)==Walk.PRINT and inside(b,p.position)
	if not (master or aisle) or not Seam.member(game,p) or p.focus_blocked or p.station_latched or p.monitor:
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
	if master: record=prepare(game)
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
	if not (record.get("offsets",0)&(1<<record.index)):
		game.notify_player(p.peer_id,"铜片没有压到底。先站到地上黄铜框的侧面，斜着看这扇窗，再回来复核。",4.1)
		return true
	record["clear"]=t
	record.erase("aisle")
	game.log_event("注销重影","那只手还贴在玻璃上。走过最后一道复核门，手才放了下来。")
	for visitor in game.players.values():
		if Walk.lane(s,visitor)==Walk.PRINT: game.notify_player(visitor.peer_id,"重影已注销。过 05 窗，进底联签收室。",3.9)
	return true

func display(game):
	var t=game.state.elapsed
	var record=game.state.get("imprints",{}).get("negative",{})
	if record.is_empty() and reset: return
	reset=record.is_empty()
	var develop=t-record.get("dark",INF)
	var cleared=t-record.get("clear",INF)
	var press_time=t-record.get("press",INF)
	var black=smoothstep(.132,.284,develop)-smoothstep(1.1,2.533,cleared)
	if settled and cleared>3.3: return
	settled=cleared>3.3
	var person=Walk.viewer(game)
	var audio=game.world.imprint
	for lamp in lamps: lamp["anomaly"]=1.-.976*black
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
	if record.has("passed"):
		for side in [1,ROWS-1]:
			audio.play(game,record.passed+.19,"door_pound",THRESHOLD+Vector3(side*WIDTH,1.637,0),-11.)
	if record.has("source"):
		audio.play(game,record.dark+.201,"switch",game.world.targets[record.source].position,-1.)
	var source=record.get("index",-1)
	for i in ROWS:
		var row=panes[i]
		var selected=i==record.get("sample",-2)
		var spring=smoothstep(.0,.131,press_time)-smoothstep(.251,.489,press_time)
		row.pad.position.z=row.home-(.037*spring if selected else .0)
		var dx=DEVELOP-.781+.085*i
		var wave=develop-.293-.109*i
		var reveal=smoothstep(.0,.531,wave)-smoothstep(.758+i*.148,1.464+i*.141,cleared)
		row.sheet.visible=reveal>.0
		if record.has("dark"):
			audio.play(game,record.dark+dx-.556,"drawer_slide",row.bay+Vector3(0,2.332,.093),-10.)
		if selected: audio.play(game,record.press+.08,"case_clasp",game.world.targets[row.key].position,-3.)
		if i==source and record.has("clear"):
			audio.play(game,record["clear"]+.37,"desk_knock",row.bay+Vector3(0,1.57,-.423),-1.)
			audio.play(game,record["clear"]+.796,"desk_knock",row.bay+Vector3(0,1.57,5.78),-4.)
		if not row.sheet.visible or not is_instance_valid(person): continue
		var film=row.film
		var flash=smoothstep(.0,.123,press_time)-smoothstep(.181,.446,press_time) if selected else .0
		var directional=clampf((person.position.x-row.bay.x)*.061,-.083,.081)
		film.set_shader_parameter("lateral",directional)
		film.set_shader_parameter("eye",.256 if person.crouching else .0)
		film.set_shader_parameter("phase",t*.94+i)
		film.set_shader_parameter("residual",(1.-smoothstep(.11,.417,cleared)) if i==source else .0)
		film.set_shader_parameter("lamp",(.705-.471*flash)*reveal)
		row.sheet.scale.y=maxf(.001,reveal)
		row.sheet.position.y=row.surface.y+.672*(1.-reveal)
