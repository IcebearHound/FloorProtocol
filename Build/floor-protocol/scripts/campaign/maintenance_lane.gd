extends "res://scripts/campaign/field_hardware.gd"
## Watch the locked grille, then follow the raised bank to the footbridge.
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const THUD=preload("res://assets/five-day/authored/linen-crate.wav")
const WATCH=3.
var _evac: WeakRef
var e:
	get: return _evac.get_ref()
var gate: Vector3
var path_lights=[]
var centre_lights=[]
var gate_lamp: OmniLight3D
var back_lamp: OmniLight3D
var brake: AudioStreamPlayer3D
var last={}
var started=false
var lost=0.
var previous=-1.
var handle_lamp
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

func build(owner,steps: Vector3):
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
	var bend=Vector3(gate.x,e.bridge.y,e.bridge.z)
	for stop in [["five_evac_clear","铁门另一侧",grille.get_meta("approach")],
			["five_evac_turn","浅水桥转角",bend],
			["five_evac_bank","黄标桥头",e.route.start]]:
		e.w.anchor(stop[0],stop[1],stop[2]+Vector3.UP*.45,stop[2])
		c.targets[stop[0]].collision_layer=0
	gate_lamp=light(self,gate+Vector3(.12,2.26,-.52),Color("f9a362"),.11,2.55)
	back_lamp=light(self,gate+Vector3(0,1.37,1.26),Color("ffa151"),0.,2.75)
	brake=sound(gate+Vector3(0,1.,0),THUD)
	header=mount(self,gate+Vector3(0,2.37,-.16),PI)
	# The directory retracts during the check. Carry the annunciator
	# independently from the left spring wall, behind the moving grille.
	if not e.Space.active(c):
		plate(header,Vector3(.72,0,-.025),Vector3(.91,.064,.051),CAST)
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
	build_bridge()
	var box=e.route.case
	var bounds: AABB=box.get_meta("box_bounds")
	var top=bounds.get_center(); top.y=bounds.end.y
	var base=mount(box,top); base.scale=Vector3.ONE/box.scale
	handle_lamp=light(base,Vector3(0,.223,0),Color("f2ca8b"),.041,.68)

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
		# Continuous sleepers bear on the paving below the water. The
		# walking surface, hand positions and the ends of the deck stay put.
		plate(deck,Vector3(0,.012,side*.38),Vector3(5.97,.028,.09),CAST)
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
			tube(deck,Vector3(x,.026,z),.065,.054,CAST)
		var wall=mount(deck,Vector3(0,0,side*(e.route.half_width-.005)),PI if side>0 else 0.)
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
			var lens=lit(bulb,shade)
			lens.emission_energy_multiplier=1.55
			for clip in [-.236,0.,.236]:
				plate(face,Vector3(clip,0,.102),Vector3(.019,.175,.018),CAST)
			var pool=light(face,Vector3(0,.014,.214),shade,.26,1.92)
			if x==0.: centre_lights.append([lens,pool])
	var placard=mount(deck,Vector3(2.78,.713,.65),PI/2-.41)
	plate(deck,Vector3(2.74,.713,.6525),Vector3(.093,.053,.041),CAST)
	plate(placard,Vector3.ZERO,Vector3(.42,.156,.019),INK)
	print_on(placard,Vector3(0,0,.011),"扶 栏",.086,GOLD)
	light(deck,Vector3(2.68,1.49,.74),Color("ffbf72"),.21,2.55)
	light(deck,Vector3(0,1.76,-.68),Color("76acaa"),.19,2.87)
	var exit_sign=mount(deck,Vector3(-3.7,1.63,.04-e.route.half_width))
	for x in [-.46,.46]: plate(exit_sign,Vector3(x,0,-.026),Vector3(.075,.22,.034),CAST)
	Wayfinding.enamel(exit_sign,Vector3.ZERO,Vector3(1.24,.314,.024),Wayfinding.HAZARD)
	Wayfinding.letter(print_on(exit_sign,Vector3(0,0,.014),"←   黄线核验区",.124,INK))
	light(exit_sign,Vector3(0,.19,.32),Color("ffeac5"),.18,1.9)

func scan(p,token: String,row: Dictionary,f: Dictionary,s: Dictionary,dt: float):
	var before=last.get(token,p.global_position)
	last[token]=p.global_position
	if not f.done.has("open") or f.done.has("steps"): return
	var stationary=before.distance_squared_to(p.global_position)<.000025 and Vector2(p.velocity.x,p.velocity.z).length_squared()<.04
	var looking=stationary and s.route.get("gate_secured",false) and e.w.interaction.looking(p,e.c.targets.five_evac_steps,false,null,e.c.Reach.LOOK_RANGE)
	row.steps=minf(WATCH,float(row.get("steps",0))+dt) if looking else 0.

func next_step() -> Dictionary:
	var c=e.c; var p=c.game.local_player; var f=c.public.five_day
	var s=f.world.get("evacuation",{}).get("route",{})
	if f.event!="E-01" or s.is_empty() or not is_instance_valid(p): return {}
	if not f.done.has("radio"):
		var missing=e.w.refuge_radio.recovery(c.public,p.peer_id)
		if not missing.is_empty(): return missing
		return {"key":"pipe","title":"在蓝牌收音机旁按 E，抄下通行信息"}
	if not f.done.has("observe"):
		if c.phone_power.away_from_dock(): return {"key":c.phone_power.state().source,"title":"从充电座取回手机，查看双闸监控"}
		if c.phone_power.dropped(): return {"key":"","title":"先捡起手机，再按 Tab 查看双闸监控"}
		if c.phone_power.level()<=0:
			if c.phone_power.remaining_uses(p)>0: return {"key":"","title":"拿出充电宝按 E 给手机充电"}
			return {"key":"","title":"给手机充电，或请同伴查看双闸监控" if c.game.players.size()>1 else "给手机充电，再按 Tab 查看双闸监控"}
		return {"key":"","title":"按 Tab 打开手机，查看双闸监控","phone":"gate_monitor"}
	var point=p.global_position-c.ORIGIN
	if s.cargo.mode=="ground" and not s.cargo.crossed:
		return {"key":"five_evac_cargo","title":e.route.pickup_title(s.cargo)}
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
		var close=c.Reach.accessible(p,c.targets.five_evac_steps,c.Reach.LOOK_RANGE)
		return {"key":"five_evac_steps","title":"站定，看着铁网后的人影三秒" if close else "回到铁门四米内，停步看铁网"}
	var token=e.identity(c.public,p.peer_id)
	var beat=e.route.pair.balance(s,token,point.x-e.bridge.x)
	if not beat.is_empty(): return {"key":"five_evac_bridge","title":beat}
	if s.crossings.get(token,0)==3:
		if not s.cargo.crossed and s.cargo.holder==token: return {"key":"five_evac_bank","title":"回到桥头，手提工具箱过桥"}
		return {"key":"five_evac_bridge","title":"等同伴和工具箱到对岸"}
	if point.z>e.bridge.z+1.1 and point.x>gate.x-2.:
		return {"key":"five_evac_turn","title":"背对铁门直走，到弯道左转"}
	if s.cargo.holder==token and p.inventory.equipped!="evac_toolbox": return {"key":"five_evac_bank","title":"从背包拿出工具箱"}
	if s.support==token: return {"key":"five_evac_bridge","title":"扶栏过桥" if c.game.players.size()==1 else "扶稳，和同伴一起走"}
	if point.x<e.bridge.x and s.crossings.get(token,0)!=2: return {"key":"five_evac_bank","title":"退回桥头，再扶稳过桥"}
	if not e.route.pair.near(p): return {"key":"five_evac_bank","title":"沿地灯去黄标桥头"}
	if c.game.players.size()==1: return {"key":"five_evac_support","title":"蹲下，靠近左边黄扶手" if not p.crouching else "对准左侧黄标按左键扶栏"}
	return {"key":"five_evac_support","title":e.route.pair.instruction(p,s,token)}

func before_open(f: Dictionary) -> String:
	if not f.done.has("radio"): return "先在蓝牌收音机旁抄下清晨的通行信息"
	if not f.done.has("observe"): return "按 Tab 打开手机，查看双闸监控"
	var cargo=f.world.evacuation.route.cargo
	if cargo.mode!="held": return "先"+e.route.pickup_title(cargo)
	return "[ E ] 只开车站铁门"

func hint(key: String) -> String:
	var c=e.c; var f=c.public.five_day
	if f.event!="E-01": return ""
	if key=="five_hatch" and not f.done.has("open"): return before_open(f)
	if key=="five_evac_steps" and not f.done.has("steps"):
		return "等最后一个人过闸" if not f.world.evacuation.route.gate_secured else ""
	return ""

func sync(f: Dictionary,s: Dictionary):
	var c=e.c; var p=c.game.local_player
	if not is_instance_valid(p) or s.is_empty(): return
	var now=float(c.public.total_time)
	var id=p.peer_id
	var token=e.identity(c.public,id)
	var active=f.event=="E-01"
	handle_lamp.visible=active and f.done.has("radio") and s.route.cargo.mode=="ground"
	header.visible=active and s.route.gate_secured
	gate_mark.visible=not active
	var clear=f.done.has("steps")
	var held=s.route.support==token
	var grip=c.targets.five_evac_support
	var contact=grip.position.x-e.bridge.x
	var steady=held and e.route.gripping_rail(p)
	var stamped=s.route.get("steady",{}).has(token) or s.route.crossings.get(token,0)==3
	e.route.water_surface.set_shader_parameter("clear_lamp",1. if stamped else 0.)
	var shade=Color("f2f8ff") if stamped else Color("ffa344")
	var pulse=1. if stamped else .71+.29*sin(now*6.)
	for row in centre_lights:
		row[0].emission=shade
		row[0].emission_energy_multiplier=2.2*pulse
		row[1].light_color=shade
		row[1].light_energy=.36*pulse
	for row in path_lights:
		var near_hand=clear and grip.collision_layer!=0 and absf(contact-row[1])<.445
		var band=row[0]
		band.emission=GREEN if steady and near_hand else GOLD
		band.emission_energy_multiplier=.56 if steady and near_hand else .49+.12*sin(now*5.) if near_hand else .127
	if f.event=="E-02":
		back_lamp.light_energy=0.
		gate_lamp.light_energy=.19
		return
	var ghost=e.route.phantom
	var locked=active and s.route.gate_secured and not clear
	var seen=0.
	for participant in s.get("live",{}).values():
		seen=maxf(seen,float(s.observations.get(participant,{}).get("steps",0.)))
	if clear:
		if lost<=0.: lost=now if started else now-1.
	elif locked: lost=0.
	# The stranger advances in two steps, then hits the mesh. Cutting the
	# light hides his departure; no sideways slide or camera takeover.
	var restore=smoothstep(.14,.65,now-lost) if clear else 0.
	var beat=0.
	for i in STRIKES.size():
		var age=seen-STRIKES[i]
		var hit=age>=0. and locked
		if hit:
			beat=maxf(beat,1.-smoothstep(.0,.27,age))
			if started and previous>=0. and previous<STRIKES[i]:
				if i==2: brake.play()
				else: c.game.sound.spatial("step",ghost.global_position,-16.+i*2.)
		relays[i].emission=GREEN if clear else GOLD
		relays[i].emission_energy_multiplier=1.14*restore if clear else 2.5 if hit else .025
	var lean=.42*smoothstep(.17,.52,seen)+.37*smoothstep(.97,1.37,seen)+.21*smoothstep(2.,2.15,seen)
	ghost.visible=locked
	ghost.position=gate+Vector3(.23*(1.-lean),0,1.26-1.01*lean)
	ghost.rotation.y=PI-.27*(1.-lean)
	ghost.rotation.z=.14*smoothstep(1.85,2.15,seen)
	ghost.moving=ghost.visible and ((seen>.17 and seen<.56) or (seen>.97 and seen<1.41))
	back_lamp.light_energy=(.31+1.39*lean+.49*beat)*(1.-smoothstep(2.65,2.98,seen)) if ghost.visible else 0.
	gate_lamp.light_energy=.19*restore if clear else .075+.37*beat if locked else .19
	previous=seen; started=true
