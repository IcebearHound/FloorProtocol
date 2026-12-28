extends Node3D
## Three knocks, three passengers. The fare punched by this little
## machine has a different number. It never counts as a train credential.
const Fare=preload("res://scripts/campaign/river_fare.gd")
const PLATE=preload("res://assets/after_hours/crossing.png")
const RUN=preload("res://assets/after_hours/berth_keys.wav")
const FEED=preload("res://assets/after_hours/berth_ticket.wav")
const PIER=Vector3(-5.282,4.524,4.366)
const CANT=-.26
const SLOT=Vector3(-.094,.119,-.108)
const ROLL=2.36
const PUNCH=3.95
const READY=4.28
var link: Area3D
var boat: MeshInstance3D
var paddle: MeshInstance3D
var ports: MeshInstance3D
var hats: Array[MeshInstance3D]=[]
var ticket: MeshInstance3D
var motor: AudioStreamPlayer3D
var started=-1.
var last=-1.
var answering=false
var moored=false
var pocketed=false

static func aboard(data:Dictionary) -> bool:
	var f=data.get("five_day",{})
	return f.get("event","")=="D4-02" and not f.get("failed",false) and f.get("world",{}).get("preparation",{}).get("boarding",{}).get("west_front",false)

func install(board):
	name="TinFerry"
	var c=board.c
	var house=c.map.get_node("Buildings/HouseA")
	board.props.add_child(self)
	global_transform=house.global_transform*Transform3D(Basis(Vector3.UP,CANT),PIER)
	var layer=c.home_lighting.LAYER
	boat=part("Huaiyin",self,preload("res://assets/after_hours/berth_packet.res"),layer)
	paddle=part("Port",boat,preload("res://assets/after_hours/berth_paddle.res"),layer)
	paddle.position=Vector3(.083,.084,-.09)
	interior(layer)
	for i in 3:
		var peg=part("Peg"+str(i),boat,preload("res://assets/after_hours/berth_passage.res"),layer)
		peg.position=Vector3(.076-i*.09,.146,-.048)
		hats.append(peg)
	var slip=QuadMesh.new()
	slip.size=Vector2(.183,.0915)
	var paper=StandardMaterial3D.new()
	paper.albedo_texture=PLATE
	paper.roughness=.91
	paper.cull_mode=BaseMaterial3D.CULL_DISABLED
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paper.emission_enabled=true
	paper.emission_texture=PLATE
	paper.emission_energy_multiplier=.23
	slip.material=paper
	ticket=part("Pass",boat,slip,layer)
	ticket.basis=Basis(Vector3.RIGHT,.94)*Basis(Vector3.UP,PI)
	motor=AudioStreamPlayer3D.new()
	motor.bus="SFX"
	motor.max_distance=8.2
	motor.unit_size=1.8
	boat.add_child(motor)
	var reach=board.w.root.global_transform.affine_inverse()*global_transform
	var stand=house.to_global(Vector3(-5.29,3.84,3.06))
	board.w.anchor(Fare.KEY,Fare.TITLE,reach*Vector3(-.081,.142,-.072),board.w.root.to_local(stand))
	link=c.targets[Fare.KEY]
	link.basis=reach.basis
	link.get_child(0).shape.size=Vector3(.386,.259,.245)
	link.collision_layer=0
	pose(-1.,false)

func part(label:String,parent:Node3D,form:Mesh,layer:int) -> MeshInstance3D:
	var m=MeshInstance3D.new()
	m.name=label
	m.mesh=form
	m.layers=layer
	m.visibility_range_end=11.
	parent.add_child(m)
	return m

func interior(layer:int):
	var shade=ShaderMaterial.new()
	shade.shader=preload("res://scripts/campaign/moving_receivers.gd").CONTACT
	shade.set_shader_parameter("fitted_base",true)
	shade.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
	var contact=MeshInstance3D.new()
	contact.name="Keel"
	contact.mesh=BoxMesh.new()
	contact.scale=Vector3(.709,.065,.278)
	contact.visibility_range_end=11.
	preload("res://scripts/campaign/home_footprints.gd").fit(boat,contact,shade,layer)
	# A single strip behind the twelve mullions, not twelve house lights.
	var line=BoxMesh.new()
	line.size=Vector3(.398,.024,.131)
	var amber=StandardMaterial3D.new()
	amber.albedo_color=Color("ffa452")
	amber.emission_enabled=true
	amber.emission=Color("ffb354")
	amber.emission_energy_multiplier=1.2
	line.material=amber
	ports=part("Portholes",boat,line,layer)
	ports.position=Vector3(.015,.149,0)
	ports.set_meta("optical_only",true)
	ports.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func pose(age:float,removed:bool):
	ports.visible=not removed and age>.57
	var run=smoothstep(ROLL,PUNCH,age)
	var amount=.594*(1.-run)
	boat.position.x=amount
	paddle.rotation.z=(.594-amount)/.071
	for i in 3:
		var h=hats[i]
		var dt=age-preload("res://scripts/campaign/folding_screen.gd").REPLIES[i]
		h.visible=not removed and dt>0.
		if not h.visible: continue
		h.position.y=.147+.047*smoothstep(0.,.102,dt)+.004*sin(38.*dt)*exp(-dt*5.8)
		h.rotation.y=(i-1)*.17+.9*(1.-smoothstep(.11,.39,dt))
	ticket.visible=not removed and age>PUNCH
	if ticket.visible:
		var feed=smoothstep(PUNCH,READY,age)
		ticket.scale.y=maxf(.001,feed)
		ticket.position=SLOT-ticket.basis.y*.04575
	link.collision_layer=4 if age>=READY and not removed else 0

func sound(clip:AudioStream,volume:float):
	motor.stream=clip
	motor.volume_db=volume
	motor.play()

func present(c,screen):
	if c.paused!=motor.stream_paused: motor.stream_paused=c.paused
	if c.paused: return
	var active=aboard(c.public)
	if not active and not answering and moored==screen.secured: return
	moored=screen.secured
	if not active:
		# A later day retains the empty boat, not a spare ticket.
		started=-1.
		last=-1.
		answering=false
		motor.stop()
		pose(READY if moored else -1.,true)
		return
	var collected=Fare.kept(c.public)
	var now=float(c.public.total_time)
	if not answering:
		# A completed pane restored from disk or joined in progress must
		# not play its motor a second time. Only a fresh catch winds it.
		answering=true
		started=screen.seated_at
		pocketed=collected
	var age=now-started if started>=0. and now>=started else READY
	if collected!=pocketed:
		pocketed=collected
		if collected:
			c.game.sound.spatial("cloth",ticket.global_position,-6.)
			c.message("004 号返程票夹进了值夜簿。",3.4)
	if age>=READY and last>=READY and (link.collision_layer==0)==collected: return
	if age>=PUNCH and last>=0. and last<PUNCH: sound(FEED,-9.)
	elif age>=ROLL and last>=0. and last<ROLL: sound(RUN,-6.)
	pose(age,collected)
	last=age

func take(w,id:int):
	var c=w.c
	var data=c.model.data
	if Fare.kept(data) or not aboard(data) or link.collision_layer!=4 or not ticket.visible: return
	if str(c.member_tokens.get(id,"")).is_empty() or w.request_context(id,Fare.KEY).is_empty(): return
	var p=c.game.players.get(id)
	if p.revive_target!=0 or not preload("res://scripts/campaign/physical_items.gd").aimed(p,link,2.5): return
	c.model.fact(Fare.FARE,Fare.TITLE,Fare.NOTE)
	w.commit()
