extends "res://scripts/campaign/residential_mesh.gd"
## The same fruit ripens under the window, in a palm and on the hallway
## camera. Only the stem and the few stitches of leaf are separate surfaces.
const RADIUS=[.056,.052,.058]
const CHEEK=[Color("c02e26"),Color("a7b344"),Color("e58f34")]
const SUN=[Color("f6ac54"),Color("e8db69"),Color("c83d20")]
var strips=40
var rings=23
static var cache={}
static var polish: ShaderMaterial

static func specimen(i: int,bitten:=false) -> ArrayMesh:
	if not polish:
		polish=ShaderMaterial.new()
		polish.shader=preload("res://shaders/fruit_bloom.gdshader")

	var key=i+3*int(bitten)
	if not cache.has(key):
		var b=load("res://scripts/campaign/still_life.gd").new()
		b.grow(i,bitten)
		var fruit=b.bake()
		fruit.surface_set_material(0,polish)
		cache[key]=fruit
	return cache[key]

# Rings taper below the cheek. Five lobes continue into both depressions;
# the stem sprouts from the socket rather than the silhouette of a ball.
func grow(i: int,bitten: bool):
	if bitten:
		strips=92; rings=47
	var r=RADIUS[i]
	var rows=[]
	var low=INF
	var cuts=[]
	for row in rings+1:
		var phi=PI*(float(row)/rings-.5)
		var t=sin(phi)
		var rim=cos(phi)
		var ring=[]
		var pulp=[]
		for col in strips:
			var a=TAU*col/strips
			var lobe=cos(5*a+i+.22*t)
			var width=rim*(1.+.125*t+.021*lobe+.022*sin(2*a-.5*i)+.014*cos(3*a))
			var y=t*(.902+.033*i)+(.044*lobe+.043*sin(a+i))*rim*t*t
			y+=.153*pow(maxf(-t,0.),17.)-.36*pow(maxf(t,0.),12.)
			var p=Vector3(width*cos(a)+.064*t,y,width*sin(a))
			var d=Vector2(p.x*1.31,(y-.19)*1.58).length()+.044*cos(22*p.x)
			var wound=bitten and p.z<-.44 and d<.79
			if wound: p.z=minf(-.525,p.z+(.79-d)*.65)
			low=minf(low,y)
			ring.append(p); pulp.append(1. if bitten and p.z<-.33 else 0.)
		rows.append(ring); cuts.append(pulp)
	use(GLAZE)
	for row in rings+1:
		for j in strips:
			var p=rows[row][j]
			var a=TAU*j/strips
			var along=rows[mini(row+1,rings)][j]-rows[maxi(0,row-1)][j]
			var across=rows[row][(j+1)%strips]-rows[row][j-1]
			var n=along.cross(across).normalized()
			if row in [0,rings]: n=Vector3.DOWN if row==0 else Vector3.UP
			var streak=.12*cos(14*a+p.y)+.052*sin(25*a-p.y*1.55)
			var light=.06+.46*pow(.5+.5*sin(a+i*2.1+p.y*.33),2.)+streak+.18*absf(p.y)
			var pigment=CHEEK[i].lerp(SUN[i],clampf(light,0.,.95))
			var stem_end=p.x*p.x+p.z*p.z
			pigment=pigment.lerp(Color("703517"),.86*(1.-smoothstep(.004,.106,stem_end)))
			tool.set_uv2(Vector2(p.x,p.z))
			tool.set_uv(Vector2(p.y,float(cuts[row][j])))
			point(r*(p-Vector3.UP*low),n,pigment)
		if row: join(count-2*strips,strips)
	var root=r*Vector3(.059,.48+.034*i-low,0.)
	var knot=root+r*Vector3(-.134,.441,.045)
	rod(root,root.lerp(knot,.48)+.041*r*Vector3.RIGHT,.0037,Color("64432e"),PAINT)
	rod(root.lerp(knot,.43)+.041*r*Vector3.RIGHT,knot,.0031,Color("836139"),PAINT)
	rod(knot,knot+.003*Vector3.UP,.0031,Color("ab8354"),PAINT)
	if i!=2: leaf(root.lerp(knot,.82),r,1.22+2.27*i)

func leaf(at: Vector3,r: float,yaw: float):
	var rot=Basis(Vector3.UP,yaw)
	var mid=at
	var ends={}
	use(PAINT)
	for k in 10:
		var t=k/9.
		var center=at+rot*(r*Vector3(1.14*t,.22*sin(PI*t)-.136*t,.15*t*t))
		if k: rod(mid,center,.00083,Color("b7b764"),PAINT,5)
		var n=rot*Vector3(.15-.66*cos(PI*t),1.,-.21).normalized()
		# Keep the cupped underside visible too, without making the wood two-sided.
		for side in [-1,1]:
			var edge=center+rot*(r*pow(maxf(0.,sin(PI*t)),.84)*Vector3(.023,-.066+side*.062,side*.291))
			var start=count
			point(center,n,Color("719140")); point(edge,n,Color("415832"))
			point(center,-n,Color("899854")); point(edge,-n,Color("69803f"))
			if k>0:
				var a=ends[side]
				for face in [0,2]:
					if (side>0)==(face==0):
						tri(a+face,start+face,start+face+1); tri(a+face,start+face+1,a+face+1)
					else:
						tri(a+face,start+face+1,start+face); tri(a+face,a+face+1,start+face+1)
			ends[side]=start
		mid=center

const TARGETS=["apple_mac","apple_green","apple_russet"]
const NAMES=["红苹果","青苹果","花牛苹果"]
const PLACES=[Vector3(2.854,1.514,-4.351),Vector3(2.959,1.514,-4.513),Vector3(2.833,1.514,-4.665)]

static func fit(home: Node3D,layer: int):
	var counter=Node3D.new()
	counter.name="Orchard"
	home.add_child(counter)
	for i in 3:
		var a=Area3D.new()
		a.name=TARGETS[i]
		a.position=PLACES[i]+Vector3.UP*.052
		a.collision_layer=4; a.collision_mask=0; a.monitoring=false; a.monitorable=false
		a.set_meta("campaign_target",TARGETS[i])
		a.set_meta("title",NAMES[i])
		counter.add_child(a)
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=Vector3(.14,.132,.145)
		a.add_child(shape)
		var fruit=MeshInstance3D.new()
		fruit.name="OrchardFruit"
		fruit.mesh=specimen(i)
		fruit.layers=layer; fruit.position.y=-.052
		fruit.rotation.y=[.7,-.37,1.8][i]
		fruit.visibility_range_end=13.
		a.add_child(fruit)

static func sync(c):
	for i in TARGETS.size():
		var a=c.targets.get(TARGETS[i])
		if not is_instance_valid(a): continue
		var left=(int(c.public.flags.get("apples_taken",0))&(1<<i))==0
		if a.visible!=left: a.visible=left
		if a.collision_layer!=(4 if left else 0): a.collision_layer=4 if left else 0

static func ready_for(c,view: Dictionary,p,i: int) -> bool:
	if i<0 or i>=3 or view.stage!="home" or view.day>5: return false
	if not preload("res://scripts/campaign/field_ration.gd").free_hands(c,p,view): return false
	var id=p.peer_id
	if view.total_time<c.nutrition_cooldowns.get(id,0.): return false
	if int(view.flags.get("apples_taken",0))&(1<<i): return false
	var n=c.Nutrition.state(view,id)
	# No accidental meals when the first fraction of a point ticks off.
	return n.hunger<=97. or n.hydration<=97.

static func hint(c,station: String) -> String:
	var i=TARGETS.find(station)
	return "[ E ] 吃"+NAMES[i] if ready_for(c,c.public,c.game.local_player,i) else ""

static func take(c,p,station: String):
	var i=TARGETS.find(station)
	var data=c.model.data
	if not ready_for(c,data,p,i): return
	var changed=c.Nutrition.take_fruit(data,p.peer_id,i)
	if changed.is_empty(): return
	var gain=c.SupplyGain
	var text=gain.change(changed,c.Nutrition.fruit_reading(data,p.peer_id))
	c.nutrition_feedback(p.peer_id,"apple",station,"eat")
	data.revision=int(data.get("revision",0))+1
	c.public=c.model.public_view()
	sync(c)
	c.model.save_game()
	c.sync_state()
	c.send_message(p.peer_id,text,gain.PREFIX+station)

# Very short brittle transients over a softer tearing sound, generated once.
# A single positional cue; only the addressed player gets the gauge readout.
static func crunch(c,p):
	var sound=c.game.sound
	if not sound.samples.has("apple_crunch"):
		var rate=24000
		var dice=RandomNumberGenerator.new()
		dice.seed=2381
		var data=PackedByteArray()
		data.resize(2*roundi(.262*rate))
		var last=0.
		var low=0.
		var snap=0.
		for k in data.size()/2:
			var t=float(k)/rate
			var sample=dice.randf_range(-1.,1.)
			low=lerpf(low,sample,.24)
			if dice.randf()<.0047: snap=dice.randf()
			snap*=.957
			var dry=sample-last
			last=sample
			var env=clampf(1450.*t,0.,1.)*(1.-smoothstep(.178,.26,t))
			var force=exp(-61.*t)+.7*exp(-70.*absf(t-.048))+.32*exp(-76.*absf(t-.133))
			var level=low*(force+.64*exp(-12.*t)+snap)+dry*(.137*force+.11*snap)
			data.encode_s16(2*k,roundi(clampf(env*level,-.93,.93)*32767.))
		var wave=AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_16_BITS; wave.mix_rate=rate; wave.data=data
		sound.samples["apple_crunch"]=wave
	sound.spatial("apple_crunch",p.global_position+Vector3.UP*1.46,-12)
