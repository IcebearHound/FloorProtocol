extends "res://scripts/campaign/field_hardware.gd"
## One real gate and two enamel paddles. The player has to turn back, then
## match the rubbing to the junction. Only the host certifies either action.
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const CLACK=preload("res://assets/five-day/authored/east-bolt.wav")
const THUD=preload("res://assets/five-day/authored/linen-crate.wav")
const WATCH=3.
const WIDTH=.265
var _evac: WeakRef
var e:
	get: return _evac.get_ref()
var gate: Vector3
var junction: Vector3
var panel: Node3D
var pads=[]
var transfer: Label3D
var path_lights=[]
var gate_lamp: OmniLight3D
var back_lamp: OmniLight3D
var brake: AudioStreamPlayer3D
var switch: AudioStreamPlayer3D
var last={}
var started=false
var lost=0.
var previous=-1.
var stamp=""
var rejected=-1
var until=0.
var done=false
var handle_lamp
var scope: Node3D
var ports=[]
var scope_lamp: OmniLight3D
var gate_mark: Node3D
var relays=[]
const STRIKES=[.52,1.37,2.15]
var header: Node3D

func sound(at: Vector3,clip: AudioStream) -> AudioStreamPlayer3D:
	var source=AudioStreamPlayer3D.new()
	add_child(source)
	source.position=at; source.stream=clip; source.bus="SFX"
	source.unit_size=3.; source.max_distance=12.; source.volume_db=-9.
	return source

func build(owner,steps: Vector3,sign: Vector3):
	_evac=weakref(owner)
	e.props.add_child(self)
	var c=e.c
	var leaf=e.w.underground.gates.metro
	gate=Vector3(steps.x,steps.y,leaf.position.z)
	var grille=c.targets.five_evac_steps
	grille.position=gate+Vector3(0,1.34,-.15)
	grille.get_child(0).shape.size=Vector3(1.43,1.99,.1)
	# Leave room for the gate to close behind the entire capsule, but
	# keep the face of the grille inside the shared interaction range.
	grille.set_meta("approach",gate+Vector3(0,0,-2.15))
	# Guide the walk to the clear side, then around the brick corner. These
	# stops must never catch E or follow the injured player's moving shoulder.
	var bend=Vector3(sign.x,e.bridge.y,e.bridge.z)
	for stop in [["five_evac_clear","铁门另一侧",grille.get_meta("approach")],
			["five_evac_turn","通往浅水桥的岔口",bend],
			["five_evac_bank","黄标桥头",e.route.start]]:
		e.w.anchor(stop[0],stop[1],stop[2]+Vector3.UP*.45,stop[2])
		c.targets[stop[0]].collision_layer=0
	gate_lamp=light(self,gate+Vector3(.12,2.26,-.52),Color("f9a362"),.11,2.55)
	back_lamp=light(self,gate+Vector3(0,1.37,1.26),Color("ffa151"),0.,2.75)
	brake=sound(gate+Vector3(0,1.,0),THUD)
	header=mount(self,gate+Vector3(0,2.37,-.16),PI)
	gate_mark=e.w.underground.gate_labels.metro
	plate(header,Vector3.ZERO,Vector3(.83,.147,.043),INK)
	Wayfinding.letter(print_on(header,Vector3(0,0,.023),"检 修 区    /    07",.084))
	# Three independent contacts in the old gate annunciator. No
	# progress overlay between the player and the face behind the mesh.
	var block=mount(header,Vector3(0,-.157,0))
	plate(block,Vector3.ZERO,Vector3(.49,.167,.081),CAST)
	plate(block,Vector3(0,.09,.027),Vector3(.54,.016,.18),TRIM)
	for i in 3:
		var socket=Vector3((i-1)*.143,0,.045)
		tube(block,socket,.061,.039,INK).rotation.x=PI*.5
		var lens=tube(block,socket+Vector3(0,0,.025),.045,.021,Color("543221"))
		lens.rotation.x=PI*.5
		relays.append(lit(lens,GOLD))
	# The left raised bank is 1.15 m from the brickwork. The inspection
	# target stops on the face of the console, not on the player's feet.
	junction=sign+Vector3(-.991,1.48,0)
	panel=mount(self,junction,PI/2.)
	var target=c.targets.five_evac_sign
	target.position=junction+Vector3(.066,0,0)
	target.get_child(0).shape.size=Vector3(.10,.69,1.10)
	switch=sound(junction,CLACK)
	build_panel()
	build_bridge()
	build_viewfinder(c.targets.five_evac_view.position)
	var box=e.route.case
	var bounds: AABB=box.get_meta("box_bounds")
	var top=bounds.get_center(); top.y=bounds.end.y
	var base=mount(box,top); base.scale=Vector3.ONE/box.scale
	handle_lamp=light(base,Vector3(0,.223,0),Color("f2ca8b"),.041,.68)

func build_viewfinder(spot: Vector3):
	# Both the engraved pair and the ray face the in-room standing point.
	var target=e.c.targets.five_evac_view
	var facing: Vector3=target.get_meta("approach")-spot
	scope=mount(self,spot,atan2(facing.x,facing.z))
	scope.name="TwinGateScope"
	var frame=mount(scope,Vector3.ZERO)
	frame.name="Eyepieces"
	frame.rotation.x=-.88
	var pick=target.get_child(0)
	pick.shape.size=Vector3(.408,.222,.197)
	pick.transform=Transform3D(scope.basis*frame.basis,scope.basis*frame.basis*Vector3(0,0,.026))
	# Use the closed wooden surface even when reusing a partly open map.
	var cover=e.w.underground.cover
	var plank: MeshInstance3D=cover.get_node("WoodenPanelThickness")
	var top=(plank.transform*plank.mesh.get_aabb()).end.y
	var base=scope.to_local(cover.get_parent().to_global(cover.position+Vector3.UP*(top*cover.scale.y))).y
	var foot=Castings.new()
	foot.soft(Vector3(0,base+.009,0),Vector3(.182,.018,.113),.018,Color.WHITE,Castings.IRON)
	for side in [-1,1]:
		for end in [-1,1]: foot.stud(Vector3(.066*side,base+.018,.033*end),.69,Basis.IDENTITY)
	foot.rod(Vector3(0,base+.017,0),Vector3(0,-.087,0),.027,Color.WHITE,Castings.ZINC,16)
	for at in [base+.018,-.124]:
		foot.turn(Vector3(0,at,0),[Vector2(.038,0),Vector2(.038,.023),Vector2(.031,.031),Vector2(.026,.031)],Color.WHITE,Castings.IRON,20)
	foot.rod(Vector3(0,-.087,0),Vector3(0,-.043,-.062),.024,Color.WHITE,Castings.ZINC,16)
	foot.turn(Vector3(0,-.043,-.062),[Vector2(0,-.079),Vector2(.024,-.079),Vector2(.024,.079),Vector2(0,.079)],Color.WHITE,Castings.COPPER,20,Castings.AXLE)
	foot.attach(scope,"FoldingStand")
	var head=Castings.new()
	head.casting(Vector3(0,0,-.018),Vector3(.384,.192,.088),.032,Castings.RUBBER)
	head.casting(Vector3(0,0,.025),Vector3(.379,.187,.042),.029,Castings.ZINC)
	head.casting(Vector3(0,0,.045),Vector3(.363,.172,.016),.024,Castings.IRON,Color("a7bdda"))
	for i in 2:
		var side=2*i-1
		var at=Vector3(.089*side,.022,.053)
		head.turn(at,[Vector2(.061,0),Vector2(.061,.008),Vector2(.056,.014),Vector2(.049,.014)],Color.WHITE,Castings.COPPER,32,Castings.FACE)
		head.turn(at,[Vector2(.053,.012),Vector2(.05,.024),Vector2(.055,.044),Vector2(.051,.049),Vector2(.041,.049),Vector2(.038,.044),Vector2(.038,.014)],Color.WHITE,Castings.RUBBER,32,Castings.FACE)
		head.stud(Vector3(.159*side,.056,.053),.51)
		var glass=tube(frame,at+Vector3(0,0,.026),.039,.009,Color("1e253a"))
		glass.rotation.x=PI*.5
		ports.append(lit(glass,GOLD if i==0 else Color("4daaff")))
		Enamel.fit(frame,"Municipal" if i==0 else "Metro",Enamel.GATES,Vector3(.088*side,-.058,.054),Basis.IDENTITY,Vector2(.16,.0335),Enamel.PORTS[i])
	head.attach(frame,"OcularCasting")
	scope_lamp=light(frame,Vector3(0,.07,.24),Color("bbd8ff"),.063,.76)

func build_panel():
	plate(panel,Vector3.ZERO,Vector3(1.14,.78,.083),INK)
	plate(panel,Vector3(0,0,.045),Vector3(1.10,.732,.016),CAST)
	for side in [-1,1]:
		for y in [-.33,.33]:
			plate(panel,Vector3(.519*side,y,.063),Vector3.ONE*.021,TRIM)
	print_on(panel,Vector3(.002,.295,.058),"检 修 分 流     /     选 段",.061)
	plate(panel,Vector3(0,.197,.063),Vector3(.97,.02,.05),INK)
	lit(plate(panel,Vector3(0,.184,.078),Vector3(.93,.013,.026),PAPER),PAPER)
	light(panel,Vector3(0,.231,.34),Color("f4d099"),.12,1.37)
	for side in [-1,1]:
		var root=mount(panel,Vector3(side*WIDTH,0,.057))
		plate(root,Vector3.ZERO,Vector3(.483,.32,.031),INK)
		var key=mount(root,Vector3(0,0,.033))
		plate(key,Vector3.ZERO,Vector3(.439,.268,.044),TEAL)
		plate(key,Vector3(0,-.133,.007),Vector3(.43,.016,.023),TRIM)
		var label=print_on(key,Vector3(0,.042,.024),"",.103)
		var bulb=lit(plate(key,Vector3(-.126*side,-.079,.026),Vector3(.083,.020,.01),PAPER),GOLD)
		# The segment number varies by save, but the passage never mirrors.
		# Switch knurling avoids giving false directions on the other seed.
		for j in 5:
			plate(key,Vector3((.015+.025*j)*side,-.076,.025),Vector3(.009,.037,.012),TRIM)
		pads.append({"root":key,"label":label,"bulb":bulb})
	# Both physical documents already exist inside the case. The comparison
	# appears on its own clips only in reach, without creating inventory.
	var strip=mount(panel,Vector3(.003,-.253,.071))
	strip.rotation.z=-.035
	plate(strip,Vector3.ZERO,Vector3(.743,.135,.01),PAPER)
	plate(strip,Vector3(.296,.057,.009),Vector3(.068,.046,.009),TRIM)
	transfer=print_on(strip,Vector3(-.02,0,.007),"",.066,INK)
	var beacon=mount(panel,Vector3(.055,.477,.037))
	plate(beacon,Vector3.ZERO,Vector3(.318,.119,.061),INK)
	for j in [-1,0,1]:
		lit(plate(beacon,Vector3(.089*j,0,.018),Vector3(.029,.069,.03),PAINT),GOLD)
	# A blade sign protrudes far enough to see edge-on down the bank.
	var edge=mount(panel,Vector3(-.421,.47,.208),-PI/2.)
	plate(edge,Vector3.ZERO,Vector3(.42,.167,.018),INK)
	print_on(edge,Vector3(0,0,.011),"选段",.108,GOLD)

func tube(parent: Node3D,at: Vector3,radius: float,length: float,color: Color) -> MeshInstance3D:
	var ring=plate(parent,at,Vector3.ONE,color)
	var pipe=CylinderMesh.new()
	pipe.radial_segments=16; pipe.rings=1
	pipe.top_radius=radius; pipe.bottom_radius=radius; pipe.height=length
	ring.mesh=pipe
	return ring

func build_bridge():
	var deck=mount(self,e.bridge)
	for side in [-1,1]:
		var z=side*.63+.0225
		if side>0:
			# Bonded wraps stay put as the hand slides. A dark band remains
			# legible at full bloom, including when the light changes colour.
			for i in 7:
				var x=2.58-i*.86
				var centre=Vector3(x,.8725,z)
				var wrap=tube(deck,centre,.0245,.581,PAINT)
				wrap.rotation.z=PI*.5
				path_lights.append([lit(wrap,GOLD),x])
				for offset in [-.217,.217]:
					tube(deck,centre+Vector3.RIGHT*offset,.025,.039,INK).rotation.z=PI*.5
		for x in [2.7,0.,-2.7]:
			tube(deck,Vector3(x,.8725,z),.031,.075,CAST).rotation.z=PI*.5
			tube(deck,Vector3(x,.819,z),.031,.036,TRIM)
			tube(deck,Vector3(x,.03,z),.065,.053,CAST)
		var wall=mount(deck,Vector3(0,0,side*1.395),PI if side>0 else 0.)
		# The short low light run and feed line follow the actual recess.
		plate(wall,Vector3(0,.139,.017),Vector3(6.37,.278,.038),Color("243334"))
		plate(wall,Vector3(0,.277,.039),Vector3(6.37,.035,.041),Color("673924"))
		tube(wall,Vector3(0,.558,.032),.022,6.38,CAST).rotation.z=PI*.5
		for x in [-2.12,0.,2.12]:
			var face=mount(wall,Vector3(x,.56,.056))
			plate(face,Vector3.ZERO,Vector3(.75,.212,.079),INK)
			plate(face,Vector3(0,.106,.032),Vector3(.811,.025,.155),CAST)
			var shade=Color("7ed9d3") if x==0. else Color("ffab54")
			var bulb=tube(face,Vector3(0,0,.063),.039,.633,PAPER)
			bulb.rotation.z=PI*.5
			lit(bulb,shade).emission_energy_multiplier=1.55
			for clip in [-.236,0.,.236]:
				plate(face,Vector3(clip,0,.102),Vector3(.019,.175,.018),CAST)
			light(face,Vector3(0,.014,.214),shade,.26,1.92)
	var placard=mount(deck,Vector3(2.78,.713,.65),PI/2-.41)
	plate(placard,Vector3.ZERO,Vector3(.42,.156,.019),INK)
	print_on(placard,Vector3(0,0,.011),"扶 栏",.086,GOLD)
	light(deck,Vector3(2.68,1.49,.74),Color("ffbf72"),.21,2.55)
	light(deck,Vector3(0,1.76,-.68),Color("76acaa"),.19,2.87)
	var exit_sign=mount(deck,Vector3(-3.7,1.63,-1.36))
	Wayfinding.enamel(exit_sign,Vector3.ZERO,Vector3(1.24,.314,.024),Wayfinding.HAZARD)
	Wayfinding.letter(print_on(exit_sign,Vector3(0,0,.014),"←   黄线核验区",.124,INK))
	light(exit_sign,Vector3(0,.19,.32),Color("ffeac5"),.18,1.9)

static func plates(code: String) -> Array:
	var number=int(code.get_slice("-",1))
	var other="M-%02d"%(number+1 if number%10<9 else number-1)
	return [code,other] if (number/3)%2==0 else [other,code]

func slot(p) -> int:
	# Project from the same view angles replicated by the controller. Reject
	# the gap and the lower paper strip rather than guessing which side.
	var eye=p.global_position+Vector3.UP*(1.1 if p.crouching else 1.64)
	var ray=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var dir=panel.global_basis.inverse()*ray
	if dir.z>-.15: return -1
	var origin=panel.to_local(eye)
	var t=(.112-origin.z)/dir.z
	if t<0. or t>2.4: return -1
	var hit=origin+t*dir
	if absf(hit.y)>.178 or absf(hit.x)<.026 or absf(hit.x)>.52: return -1
	return 0 if hit.x<0 else 1

func input(code: int) -> bool:
	var c=e.c
	if code!=KEY_E or c.public.five_day.event!="E-01" or c.aim()!="five_evac_sign": return false
	var f=c.public.five_day
	if not f.done.has("steps") or f.done.has("sign"): return true
	var picked=slot(c.game.local_player)
	if picked<0: return true
	if plates(str(f.codes.section))[picked]!=f.codes.section:
		rejected=picked; until=float(c.public.total_time)+.95
		switch.pitch_scale=.61; switch.play()
	c.request("five_evac_route","plate:"+str(picked),"")
	return true

func request(id: int,action: String):
	var c=e.c; var f=c.model.data.five_day
	if f.event!="E-01" or not f.done.has("steps") or f.done.has("sign") or action not in ["plate:0","plate:1"]: return
	var who=e.w.request_context(id,"underground_junction")
	if who.is_empty(): return
	var player=c.game.players[id]
	var index=slot(player)
	if index<0 or action!="plate:"+str(index) or not Physical.aimed(player,c.targets.five_evac_sign,2.5): return
	var chosen=plates(str(f.codes.section))[index]
	if chosen!=f.codes.section:
		return
	who["section"]=chosen
	e.w.finish_task("E-01","sign",who)

func scan(p,token: String,row: Dictionary,f: Dictionary,s: Dictionary,dt: float):
	var before=last.get(token,p.global_position)
	last[token]=p.global_position
	if not f.done.has("open") or f.done.has("steps"): return
	var stationary=before.distance_squared_to(p.global_position)<.000025 and Vector2(p.velocity.x,p.velocity.z).length_squared()<.04
	var looking=stationary and s.route.get("gate_secured",false) and e.w.interaction.looking(p,e.c.targets.five_evac_steps)
	row.steps=minf(WATCH,float(row.get("steps",0))+dt) if looking else 0.

func next_step() -> Dictionary:
	var c=e.c; var p=c.game.local_player; var f=c.public.five_day
	var s=f.world.get("evacuation",{}).get("route",{})
	if f.event!="E-01" or s.is_empty() or not is_instance_valid(p): return {}
	if not f.done.has("radio"):
		var missing=e.w.refuge_radio.recovery(c.public,p.peer_id)
		if not missing.is_empty(): return missing
		return {"key":"pipe","title":"在蓝牌收音机旁按 E，抄下通行信息"}
	var point=p.global_position-c.ORIGIN
	if s.cargo.mode=="ground" and not s.cargo.crossed:
		return {"key":"five_evac_cargo","title":e.route.pickup_title(s.cargo)}
	if not f.done.has("observe"): return {"key":"five_evac_view","title":"左键查看盖板上的双筒观察镜"}
	if not f.done.has("open"): return {"key":"five_hatch","title":"只开通往车站的铁门"}
	if point.y> -6: return {"key":"five_hatch","title":"等同伴下完梯子" if not p.traversing and c.access.shafts.has(e.w.underground.SHAFT) else "沿检修梯下去"}
	if not f.done.has("steps"):
		if s.get("gate_manual_open",false):
			return {"key":"five_gate_metro_far","title":"要继续撤离，按 E 恢复自动关门"}
		if not s.gate_secured:
			var crossing="直接穿过铁门"
			if f.world.evacuation.metro_goal<.5: crossing="等身后的铁门落锁"
			elif point.z<gate.z:
				if point.z>gate.z-.65: crossing="再往前走，离开闸下"
				elif s.get("gate_cohort",{}).size()>1: crossing="等同伴过闸"
				else: crossing="在铁门另一侧站稳"
			return {"key":"five_evac_clear","title":crossing}
		var eye=p.global_position+c.Reach.EYE_OFFSET
		var close=eye.distance_to(c.Reach.nearest_surface(c.targets.five_evac_steps,eye))<=c.Reach.RANGE
		return {"key":"five_evac_steps","title":"停下，回头看闸后" if close else "回到闸前，听脚步"}
	if not f.done.has("sign"):
		return {"key":"five_evac_sign","title":"对照拓印，按同号键" if absf(point.z-junction.z)<2. else "沿左墙找分流器"}
	var token=e.identity(c.public,p.peer_id)
	if s.crossings.get(token,0)==3:
		if not s.cargo.crossed and s.cargo.holder==token: return {"key":"five_evac_bank","title":"回到桥头，手提工具箱过桥"}
		return {"key":"five_evac_bridge","title":"等同伴和工具箱到对岸"}
	if point.z>e.bridge.z+1.1 and point.x>junction.x-2.:
		return {"key":"five_evac_turn","title":"沿走道到岔口，再左转"}
	if s.cargo.holder==token and p.inventory.equipped!="evac_toolbox": return {"key":"five_evac_bank","title":"从背包拿出工具箱"}
	if s.support==token: return {"key":"five_evac_bridge","title":"扶栏过桥" if c.game.players.size()==1 else "扶稳，和同伴一起走"}
	if point.x<e.bridge.x and s.crossings.get(token,0)!=2: return {"key":"five_evac_bank","title":"退回桥头，再扶稳过桥"}
	if not e.route.pair.near(p): return {"key":"five_evac_bank","title":"沿地灯去黄标桥头"}
	if c.game.players.size()==1: return {"key":"five_evac_support","title":"蹲下，靠近左边黄扶手" if not p.crouching else "对准左侧黄标按左键扶栏"}
	return {"key":"five_evac_support","title":e.route.pair.instruction(p,s,token)}

func before_open(f: Dictionary) -> String:
	if not f.done.has("radio"): return "先在蓝牌收音机旁抄下清晨的通行信息"
	if not f.done.has("observe"): return "对准盖板上的双筒观察镜按左键，查看双闸"
	var cargo=f.world.evacuation.route.cargo
	if cargo.mode!="held": return "先"+e.route.pickup_title(cargo)
	return "[ E ] 只开车站铁门"

func hint(key: String) -> String:
	var c=e.c; var f=c.public.five_day
	if f.event!="E-01": return ""
	if key=="five_evac_view": return "[ 左键 ] 查看双闸" if not f.done.has("observe") else "[ 左键 ] 再看双闸 · 通路净空"
	if key=="five_hatch" and not f.done.has("open"): return before_open(f)
	if key=="five_evac_sign":
		if f.done.has("sign"): return "%s 已接通 · 往右走，到岔口左转"%f.codes.section
		if not f.done.has("steps"): return "身后还有脚步声"
		var pick=slot(c.game.local_player)
		if pick<0: return "对准和拓印同号的按键"
		if pick==rejected and float(c.public.total_time)<until: return "末位不符 · 再看拓印"
		return "[ E ] 按下 "+plates(str(f.codes.section))[pick]
	if key=="five_evac_steps" and not f.done.has("steps"):
		return "等最后一个人过闸" if not f.world.evacuation.route.gate_secured else ""
	return ""

func sync(f: Dictionary,s: Dictionary):
	var c=e.c; var p=c.game.local_player
	if not is_instance_valid(p) or s.is_empty(): return
	var now=float(c.public.total_time)
	var id=p.peer_id
	var token=e.identity(c.public,id)
	if stamp!=f.codes.section:
		stamp=f.codes.section
		var codes=plates(stamp)
		for i in 2: pads[i].label.text=codes[i]
		transfer.text="铭牌拓印   /   "+stamp
	var active=f.event=="E-01"
	scope.visible=active and not f.done.has("open")
	handle_lamp.visible=active and f.done.has("radio") and s.route.cargo.mode=="ground"
	if scope.visible:
		var ready=f.done.has("radio") and not f.done.has("observe")
		scope_lamp.visible=ready and s.route.cargo.mode=="held"
		for lens in ports: lens.emission_energy_multiplier=.82 if scope_lamp.visible else .27 if ready else .09
	header.visible=active and s.route.gate_secured
	gate_mark.visible=not active
	var right=0 if pads[0].label.text==stamp else 1
	var passed=f.done.has("sign") or not active
	if started and passed and not done: switch.pitch_scale=1.04; switch.play()
	done=passed
	var near=panel.global_position.distance_squared_to(p.global_position)<7.84
	transfer.get_parent().visible=near and f.items.get("plate_rubbing",false) and f.items.get("blueprint",false)
	var pick=slot(p) if near and active and not passed else -1
	for i in 2:
		var selected=passed and i==right
		var error=i==rejected and now<until and not passed
		pads[i].root.position.z=.013 if selected or error else .033
		var lightbar=pads[i].bulb
		lightbar.emission=GREEN if selected else WIRE if error else GOLD
		lightbar.emission_energy_multiplier=2. if selected or error or pick==i else .17 if passed else .55
	var held=s.route.support==token
	var grip=c.targets.five_evac_support
	var contact=grip.position.x-e.bridge.x
	var steady=held and e.route.gripping_rail(p)
	for row in path_lights:
		var near_hand=passed and grip.collision_layer!=0 and absf(contact-row[1])<.445
		var band=row[0]
		band.emission=GREEN if steady and near_hand else GOLD
		band.emission_energy_multiplier=.56 if steady and near_hand else .49+.12*sin(now*5.) if near_hand else .127
	if f.event=="E-02":
		back_lamp.light_energy=0.
		gate_lamp.light_energy=.19
		return
	var ghost=e.route.phantom
	var locked=active and s.route.gate_secured and not passed
	var seen=0.
	for participant in s.get("live",{}).values():
		seen=maxf(seen,float(s.observations.get(participant,{}).get("steps",0.)))
	if f.done.has("steps"):
		if lost<=0.: lost=now if started else now-1.
	elif locked: lost=0.
	# The stranger advances in two steps, then hits the mesh. Cutting the
	# light hides his departure; no sideways slide or camera takeover.
	var clear=f.done.has("steps")
	var restore=smoothstep(.14,.65,now-lost) if clear else 0.
	var beat=0.
	for i in STRIKES.size():
		var age=seen-STRIKES[i]
		var hit=age>=0. and locked
		if hit:
			beat=maxf(beat,1.-smoothstep(.0,.27,age))
			if started and previous>=0. and previous<STRIKES[i] and not clear:
				if i==2: brake.play()
				else: c.game.sound.spatial("step",ghost.global_position,-16.+i*2.)
		relays[i].emission=GREEN if clear else GOLD
		relays[i].emission_energy_multiplier=1.14*restore if clear else 2.5 if hit else .025
	var lean=.42*smoothstep(.17,.52,seen)+.37*smoothstep(.97,1.37,seen)+.21*smoothstep(2.,2.15,seen)
	ghost.visible=locked and not clear
	ghost.position=gate+Vector3(.23*(1.-lean),0,1.26-1.01*lean)
	ghost.rotation.y=PI-.27*(1.-lean)
	ghost.rotation.z=.14*smoothstep(1.85,2.15,seen)
	ghost.moving=ghost.visible and ((seen>.17 and seen<.56) or (seen>.97 and seen<1.41))
	back_lamp.light_energy=(.31+1.39*lean+.49*beat)*(1.-smoothstep(2.65,2.98,seen)) if ghost.visible else 0.
	gate_lamp.light_energy=.19*restore if clear else .075+.37*beat if locked else .19
	previous=seen; started=true
