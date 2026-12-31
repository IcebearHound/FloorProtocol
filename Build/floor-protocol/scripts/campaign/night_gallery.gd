extends RefCounted
## The world outside the playable bridge. These cantilevers stay upright
## when the hooks car inverts. The far course is artwork, the middle ones
## are parallax steelwork and the near layer moves on the room clock.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Masks=preload("res://scripts/campaign/night_masks.gd")
const Signals=Trial.Signals
const Capsize=Trial.Capsize
const COURSE=["ward","kiln","claim","switch","print","hooks","veil","flood"]
const DEPTH=preload("res://shaders/night_gallery.gdshader")
const CAST=preload("res://shaders/night_pressure.gdshader")
const COLD=Color("79ceff")
const GOLD=Color("ffb139")
const RED=Color("ff3923")
var kind=""
var vault: Node3D
var sky: ShaderMaterial
var subject: Node3D
var key: OmniLight3D
var rotors=[]
var petals=[]
var pours=[]
var mist: MultiMeshInstance3D
var preview=false

# Radiant light, not a printed symbol. Each of the four engraved pilots
# is a real model with the entire enamel insert on one undivided face.
static func projection(parent: Node3D,at: Vector3,size: Vector2,form: int,tint: Color) -> MeshInstance3D:
	var lamp=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.orientation=PlaneMesh.FACE_Z if form>=3 else PlaneMesh.FACE_Y
	plane.size=size
	var film=ShaderMaterial.new()
	film.shader=CAST
	film.set_shader_parameter("tint",tint)
	film.set_shader_parameter("form",form)
	lamp.mesh=plane
	lamp.material_override=film
	lamp.position=at
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(lamp)
	return lamp

static func cue(lamp: MeshInstance3D,t: float,strength: float,progress:=1.):
	var film=lamp.material_override
	film.set_shader_parameter("clock_sec",t)
	film.set_shader_parameter("strength",strength)
	film.set_shader_parameter("progress",clampf(progress,0.,1.))

static func place(at: Vector3,rot:=Vector3.ZERO,scale:=1.) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE*scale),at)

func build(s,code: String,station_view:=false):
	kind=code; preview=station_view
	vault=s.mount(s,Vector3.ZERO)
	vault.name="Gallery"
	var centre=Vector3(0,1.44,-9. if preview else -Trial.LENGTH[code]*.5)
	var globe=MeshInstance3D.new()
	var shell=SphereMesh.new()
	shell.radius=32.; shell.height=64.
	shell.radial_segments=48; shell.rings=24
	sky=ShaderMaterial.new()
	sky.shader=DEPTH
	var index=COURSE.find(kind)
	sky.set_shader_parameter("plate",s.store.backdrop(index>>2))
	sky.set_shader_parameter("corner",Vector2(index&1,(index>>1)&1)*.5)
	sky.set_shader_parameter("air",Color(Masks.LIGHT[kind]))
	sky.set_shader_parameter("light_level",.441 if preview else .67)
	globe.mesh=shell
	globe.material_override=sky
	globe.position=centre
	globe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	vault.add_child(globe)
	var spans=[]
	for j in 3:
		for i in 28:
			var a=(i+.5*(j%2))*TAU/28.
			var radial=Vector3(sin(a),0,cos(a))*17.848
			spans.append(place(centre+radial+Vector3.UP*(j*8.-4.7),Vector3(0,a,0)))
	s.edition("girder",vault,spans)
	if preview:
		omen(s)
		return
	match code:
		"ward": theatre(s)
		"kiln": furnaces(s)
		"claim": carousel(s)
		"switch": gravity(s)
		"print": film_gate(s)
		"hooks": pendulum(s)
		"veil": banquet(s)
		"flood": trench(s)

# Visible only from the returning rescue train, after committing to a
# siding. Ordinary ticket stops never give away the answer in the scenery.
func omen(s):
	var prop={
		"ward":["surgeon",6.7,5.77],"kiln":["requiem",2.63,8.05],
		"claim":["claim_jaws",1.91,3.93],"switch":["runaway",1.41,2.973],
		"print":["optical",1.137,5.69],"hooks":["crane_hand",8.1,7.372],
		"veil":["palanquin",1.863,4.034],"flood":["leviathan",1.44,5.992]
	}[kind]
	subject=s.piece(prop[0],vault,Vector3(0,prop[2],-11.757),prop[1])
	subject.set_meta("rest",subject.position)
	key=s.light(vault,Vector3(-.841,5.176,-8.611),Color("ffd6b2"),4.57,7.961)
	if kind=="switch": s.fit_engine(subject)
	var sleepers=[]
	for i in 8: sleepers.append(place(Vector3((i-3.5)*5.192,0,0)))
	var cars=s.edition("sleeper",vault,sleepers)
	cars.position=Vector3(0,1.637,-15.09)
	rotors.append(cars)

func theatre(s):
	subject=s.piece("surgeon",vault,Vector3(0,4.38,10.113),13.4)
	subject.rotation.y=PI
	key=s.light(vault,Vector3(-1.832,4.112,5.437),Color("ffd2b6"),5.73,10.28)
	s.light(vault,Vector3(2.831,2.127,7.31),Color("ff3326"),3.17,8.27)
	for side in [-1,1]:
		var row=[]
		for i in 5:
			var p=Vector3(side*(5.91+.41*sin(i)),1.94+1.81*sin(i*2.796),4.17-5.3*i)
			row.append(place(p,Vector3(.16*cos(i),-.51*PI*side,PI if i%2 else -.287*side),1.47))
		rotors.append(s.edition("crash_cart",vault,row))
		s.light(vault,Vector3(4.017*side,4.182,-6.311),Color("6fbcff"),4.38,10.19)

func furnaces(s):
	var chains=[]
	for i in 4:
		var side=-1 if i%2 else 1
		var p=Vector3(side*(7.194+1.414*(i>>1)),8.952+(i%2)*1.3,-5.-(i>>1)*11.96)
		var crown=s.piece("requiem",vault,p,3.854)
		crown.rotation.y=-side*1.11
		rotors.append(crown)
		chains.append(place(p+Vector3.UP*11.26,Vector3.ZERO,2.84))
		s.light(vault,p+Vector3(-3.14*side,-3.791,1.432),Color("ff8a37"),6.181,9.138)
		for j in 2:
			var pour=projection(vault,p+Vector3(1.2*side,-5.921,(-1 if j else 1)*4.131),Vector2(2.436,28.),4,Color("ff7024"))
			pour.rotation.y=-side*1.084
			pours.append(pour)
	s.edition("sling",vault,chains)

func carousel(s):
	for i in 3:
		var row=[]
		var radius=6.77+3.04*i
		var count=24+i*8
		for n in count:
			var a=n*TAU/count
			var p=Vector3(radius*sin(a),1.621*sin(3.*a+i),radius*cos(a))
			row.append(place(p,Vector3(.4*sin(n),a+PI+.29*cos(n),.34*sin(n*4.07)),1.86+.441*cos(n*3.47)))
		var ring=s.edition("valise",vault,row)
		ring.position=Vector3(0,6.314+1.38*i,-10.927)
		rotors.append(ring)
	for side in [-1,1]:
		s.light(vault,Vector3(side*4.57,5.48,-8.573),Color("ff9857"),7.89,13.885)
	key=s.light(vault,Vector3(.478,8.615,-13.173),Color("97b3ff"),8.23,16.51)

func gravity(s):
	for j in 2:
		var row=[]
		var count=12+j*4
		var radius=5.401/(2.*sin(PI/count))
		for n in count:
			var a=n*TAU/count
			row.append(place(Vector3(-sin(a),cos(a),0)*radius,Vector3(0,0,a)))
		var wheel=s.edition("sleeper",vault,row)
		wheel.position=Vector3(0,1.626,-8.71-j*12.29)
		rotors.append(wheel)
	for side in [-1,1]:
		s.light(vault,Vector3(side*6.07,3.82,-9.417),Color("548ce9"),7.176,13.648)
	key=s.light(vault,Vector3(0,6.7,-17.784),Color("ffd1ad"),4.52,14.92)

func film_gate(s):
	subject=s.piece("optical",vault,Vector3(0,7.137,-22.398),1.694)
	subject.rotation.x=.283
	for i in 12:
		var a=i*TAU/12.
		var joint=s.mount(subject,Vector3(-sin(a),cos(a),0)*1.397+Vector3.BACK*(.118+.004*i))
		joint.rotation.z=a
		petals.append(s.piece("petal",joint))
	key=s.light(vault,Vector3(-2.034,8.196,-17.528),Color("dddfff"),4.88,9.842)
	for side in [-1,1]:
		var film=[]
		for j in 9:
			var p=Vector3(side*(4.529+1.213*cos(j*2.572)),5.219+sin(j)*1.364,-2.57*j)
			film.append(place(p,Vector3(sin(j)*.211,-side*.976,.129*cos(j)),1.6+sin(j*3.1)*.31))
		rotors.append(s.edition("reel",vault,film))
		s.light(vault,Vector3(side*3.96,3.412,-12.57),Color("ff412c"),4.617,11.728)

func pendulum(s):
	for side in [-1,1]:
		var cars=[]; var chains=[]
		for j in 7:
			var p=Vector3(side*(7.52+3.194*(j%2)),1.695+2.08*sin(j*2.731),3.636-3.751*j)
			cars.append(place(p,Vector3(-1.41*side,0,1.571+.187*sin(j)),1.282))
			for i in range(-2,5):
				chains.append(place(p+Vector3(1.287*side,i*4.607,.213),Vector3.ZERO,1.2))
		var cage=s.mount(vault,Vector3.ZERO)
		s.edition("sleeper",cage,cars)
		s.edition("sling",cage,chains)
		rotors.append(cage)
		var fist=s.piece("crane_hand",vault,Vector3(4.17*side,5.164,-7.572),10.714)
		fist.rotation.y=-side*1.034
		rotors.append(fist)
		s.light(vault,Vector3(2.473*side,2.731,-6.775),COLD,2.86,7.14)
	key=s.light(vault,Vector3(0,5.79,-10.761),Color("ff944d"),4.38,13.217)

func banquet(s):
	var stands=[]
	for side in [-1,1]:
		for tier in 2:
			var row=[]
			var x=(5.716+3.719*tier)*side
			var h=-.916+3.362*tier
			for j in 7:
				var z=1.911-4.*j
				stands.append(place(Vector3(x,h-.6,z),Vector3(0,side*1.571,0)))
				row.append(place(Vector3(0,0,z),Vector3(0,-side*1.571,0),1.26))
			var crowd=s.edition("guests",vault,row)
			crowd.position=Vector3(x,h,0)
			rotors.append(crowd)
		s.light(vault,Vector3(4.96*side,1.98,-9.134),Color("ff602d"),6.65,12.817)
	s.edition("girder",vault,stands)
	subject=s.piece("palanquin",vault)
	key=s.light(subject,Vector3(.17,.64,1.31),Color("ff9d50"),1.83,3.594)

func trench(s):
	subject=s.piece("leviathan",vault,Vector3(0,1.84,-27.2),2.65)
	key=s.light(subject,Vector3(-.61,.793,2.391),COLD,6.897,13.32)
	for side in [-1,1]:
		var school=[]
		for j in 9:
			var p=Vector3(side*(6.7+1.729*cos(j*3.32)),1.74+2.614*sin(j*3.172+1.),5.49-3.76*j)
			school.append(place(p,Vector3(0,side*1.396,.276*cos(j)),1.624))
		rotors.append(s.edition("shoal",vault,school))
		s.light(vault,Vector3(4.229*side,1.32,-8.132),Color("4687f7"),4.47,11.44)
	mist=Masks.drift(vault,Vector3(0,1.73,-8.444),Vector3(19.,-15.73,26.),761,Color("77ccffb3"),.271,.028,6.1)

func animate(r: Dictionary,t: float):
	sky.set_shader_parameter("clock_sec",t)
	var flare=0.
	if preview:
		var a=subject.get_meta("rest")
		subject.position=a+Vector3(.268*sin(t*.82),.212*sin(t*1.79),1.771*sin(t*.713))
		subject.rotation=Vector3(.162+.071*sin(t*1.83),.194*sin(t*.71),.092*sin(t*1.51))
		key.light_energy=4.381+.622*sin(t*1.341)
		rotors[0].position.x=fposmod(t*9.227,5.192)
		return
	match kind:
		"ward":
			flare=smoothstep(Signals.LOOK,Signals.LOOK+.42,r.round_time)
			subject.rotation=Vector3(-.164,.074*sin(t*.79)+PI,.09*cos(t*.748)+.143*flare)
			subject.position.z=10.181-.472*sin(t*1.36)-1.782*flare
			key.light_energy=4.6+3.74*flare
			for i in 2:
				rotors[i].position.y=.389*cos(t*1.472+i)-1.286*flare
				rotors[i].position.z=.721*sin(t*.726+i)
		"kiln":
			flare=smoothstep(Signals.IGNITION,Signals.POUR,Signals.furnace(r))*(1.-smoothstep(.21,1.41,Signals.wave(r,23.)))
			for i in rotors.size():
				rotors[i].rotation.z=(1 if i%2 else -1)*(.096*sin(t*1.853+i)+.431*flare)
			for p in pours: cue(p,t,.86+.62*flare)
		"claim":
			flare=Signals.ram_height(r)
			for i in rotors.size():
				rotors[i].rotation=Vector3(.127+.178*i,.262*t*(1 if i%2 else -1)+flare*.417,.297*sin(.59*t+i))
				rotors[i].position.y=6.683+2.616*i-flare*1.167
			key.light_energy=6.4+6.991*flare
		"switch":
			flare=1.-smoothstep(.46,1.32,absf(Signals.run_time(r)-2.337)) if Signals.run(r)<3 else 0.
			rotors[0].rotation.z=t*.627
			rotors[1].rotation.z=-t*.476
			key.light_energy=3.97+6.15*flare
		"print":
			var age=Signals.exposure(r)
			flare=smoothstep(Signals.SHUTTER-.48,Signals.SHUTTER,age)*(1.-smoothstep(Signals.SHUTTER,Signals.DEVELOP,age))
			for blade in petals: blade.rotation.z=1.221-1.341*flare
			subject.rotation.z=.144*sin(t*.938)-.237*flare
			key.light_energy=4.432+2.12*flare
			for i in 2:
				rotors[i].position.y=.486*sin(t*.83+i)+1.631*flare
				rotors[i].rotation.z=.036*sin(t*1.477+i)
		"hooks":
			var inv=Capsize.inversion(r)
			flare=sin(PI*inv)
			key.light_energy=3.7+6.258*flare
			for i in 2:
				var side=-1 if i==0 else 1
				rotors[i*2].position.y=side*(5.316*inv-2.33)+.678*sin(t*1.324+i)
				var fist=rotors[i*2+1]
				fist.position.y=5.869-2.991*flare+.607*sin(t*1.91+i)
				fist.rotation.z=side*(-.07+.22*flare+.092*sin(t*2.12+i))
		"veil":
			var age=Signals.lantern(r)
			flare=smoothstep(Signals.BELL,Signals.STILL,age)*(1.-smoothstep(4.997,5.389,age))
			var d=Signals.procession(r)
			var descend=smoothstep(1.483,2.158,age)
			subject.visible=descend>0. and d>-.97
			subject.position=Vector3(0,1.311+.024*sin(t*17.82)+2.333*(1.-descend),-d)
			subject.rotation.z=.012*sin(t*13.63)
			for i in rotors.size():
				var bow=smoothstep(Signals.GUEST_BOW+Signals.UPPER_TIER*(i%2),3.482,age)*(1.-smoothstep(4.813,5.371,age))
				rotors[i].rotation.z=(1 if i>=2 else -1)*(.074+.843*bow)
		"flood":
			var inv=Capsize.from_roof(r)
			var rush=Capsize.rush(r)
			flare=sin(PI*rush)+.53*sin(PI*inv)
			var closing=Capsize.gate_dive(r)
			subject.position=Vector3(.863*sin(t*.679),1.84+inv*.41+.411*sin(t*1.51)+3.47*(1.-closing),-30.47+closing*(3.27+.881*flare))
			subject.rotation=Vector3(.08,.103*cos(.678*t),.197*inv+.078*cos(t*.812))
			key.light_energy=6.429+4.019*flare
			mist.material_override.set_shader_parameter("rise",lerpf(-15.73,15.73,inv))
			for i in 2:
				rotors[i].position.z=(1 if i else -1)*fposmod(t*1.48,3.76)
				rotors[i].position.y=.619*sin(t*1.12+i)+inv*2.411-1.71*flare
	sky.set_shader_parameter("flare",flare)
