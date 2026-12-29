extends "res://scripts/campaign/guest_stage.gd"
## The item, the lamp and the robot all stay real. Only the moult
## makes a second trip to the induction pad; it can't be collected.
var ribs=[]
var feelers=[]
var mass
var jaw
var case_skin
var bloom
var head
var glints
var answer=-1.
var last_at=-1.
var phase=-1
var caught=false
var scan=0.
var lit_for=0.
var flash_until=-1.
var last_wing=-1
var buried=false

static func active(f) -> bool:
	return f.done.has("alarm") and not f.done.has("lure") and f.world.get("preparation",{}).get("stock_received",false)

static func route(unit,age: float) -> Vector3:
	# Follow the real clear strip between the retrieval point and the pad.
	# Veer off beside the robot before burrowing into its terminal.
	var k=smoothstep(.83,5.13,age)
	var slip=Vector3(.73*smoothstep(.0,.34,k)+.075*sin(k*21.),0.,-.06)
	return unit.FETCH.lerp(unit.DOCK,k)+slip*smoothstep(0.,.44,age)

func tick(w,dt: float):
	if buried: return
	var c=w.c
	var f=c.model.data.five_day
	var info=f.world.preparation
	var mode=2 if info.get("fetch_returned",false) else (1 if info.get("cargo",false) else 0)
	var now=f.event_seconds
	var line=w.preparation.robot
	if shared.is_empty() or (mode==0 and shared.mode!=0):
		shared={"mode":0,"at":now,"open":-1.,"home":-1.,"lit":false,"shed":-1.}
		lit_for=0.
		flash_until=-1.
	if mode!=shared.mode:
		if mode>0 and shared.mode==0: shared.open=now
		if mode==2: shared.home=now
		shared.mode=mode
	if mode==2 and now-maxf(shared.home,shared.open+5.13)>7.73:
		buried=true
		shared={}
		return
	scan-=dt
	if scan>0.: return
	scan=.08
	var at=route(line,now-shared.open if mode else 0.)+c.ORIGIN+Vector3.UP*.18
	var lamp=false
	for p in c.game.players.values():
		if p.effective_flashlight() and sees(c,p,at,5.3,.955):
			lamp=true
			break
	shared.lit=lamp
	if shared.shed>=0.: return
	if lamp:
		lit_for+=.08
		if lit_for>=.54: flash_until=now+.84
	else:
		lit_for=0.
		if now<=flash_until:
			# Looking at the source with the light *off* rules out just
			# turning to light the stairs. A second player can be the witness.
			for p in c.game.players.values():
				if not p.effective_flashlight() and sees(c,p,at,4.2,.924):
					shared.shed=now
					remember(w,"hatch","车库 · 库存复点","灯一开，八条腿全缩回负极。灭灯的时候，它拿两根铜丝摸索着点了点我。")
					break

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	if s.shed>=0. or s.mode!=0 or c.public.five_day.event_seconds-s.at>55.: return []
	if not sees(c,p,c.ORIGIN+c.five_day.preparation.robot.FETCH+Vector3.UP*.12,3.7,.936): return []
	return ["备用电池","电极下的细丝在躲光。","用手电照住它，再关灯看"] if not s.lit else ["备用电池","它把腿收进去了。","别移开视线，关掉手电"]

static func bead(b,at: Vector3,r: float,tint: Color):
	b.turn(at,[Vector2(0.,-r),Vector2(.81*r,-r*.61),Vector2(r,.0),Vector2(.81*r,r*.61),Vector2(0.,r)],tint,b.GLAZE,12)

func mount(w):
	mass=branch(self,Vector3.ZERO)
	var skin=Color("973d2a")
	var dark=Color("251015")
	var gristle=Color("f9dab0")
	var copper=Color("d9824e")
	# A deflated pack; share the same castings and service print, never
	# reparent the original or even copy its interaction area.
	case_skin=MeshInstance3D.new()
	case_skin.mesh=w.preparation.robot.item.get_node("CarryPack").mesh
	case_skin.set_meta("optical_only",true)
	case_skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mass.add_child(case_skin)
	var b=Meshwork.new()
	for k in 9:
		var a=float(k-4)
		var r=sqrt(1.-a*a/28.)*.062
		var center=Vector3(0.,.01,a*.033)
		b.turn(center,[Vector2(0.,-.026),Vector2(r*.87,-.021),Vector2(r,.005),Vector2(r*.66,.023),Vector2(0.,.029)],dark if k%3==0 else skin,b.GLAZE,17,Basis(Vector3.RIGHT,PI*.5))
		for side in [-1.,1.]:
			bead(b,center+Vector3(side*r*.77,.017,.013),.022,gristle if k%2 else copper)
			bead(b,center+Vector3(side*r*.98,.015,.017),.012,skin)
	prop(b,mass,"Sacs")
	# Eight stripped leads bend at their ferrules. Armatures and
	# rectangular copper lugs at the toes share one mesh per side.
	for side in [-1.,1.]:
		var leg=Meshwork.new()
		var joint=Vector3(.138*side,.137,0.)
		var toe=Vector3(.254*side,-.069,.023)
		var wire=PackedVector3Array([Vector3.ZERO,joint*.51+Vector3.UP*.019,joint,joint.lerp(toe,.74)-Vector3.UP*.013,toe])
		leg.sweep(wire,.012,dark,leg.GLAZE)
		for j in [-1.,1.]:
			var halo=PackedVector3Array()
			for point in wire: halo.append(point+Vector3(0.,.002,.012*j))
			leg.sweep(halo,.0032,copper if j>0. else Color("9b7840"),leg.METAL,6)
		bead(leg,joint,.023,copper)
		leg.rod(joint*.68,joint,.019,skin,leg.GLAZE)
		leg.rod(toe,Vector3(.296*side,-.101,.048),.006,gristle)
		leg.soft(Vector3(.306*side,-.099,.045),Vector3(.033,.009,.026),.004,copper,leg.METAL)
		var part=leg.bake()
		for j in 4:
			var hip=branch(mass,Vector3(.044*side,0.,(j-1.5)*.062))
			var shank=MeshInstance3D.new()
			shank.mesh=part
			shank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shank.set_meta("optical_only",true)
			hip.add_child(shank)
			ribs.append([hip,side,j])
	head=branch(mass,Vector3(0.,.034,.126))
	b=Meshwork.new()
	bead(b,Vector3.ZERO,.064,dark)
	var horn=Meshwork.new()
	var eyes=Meshwork.new()
	for side in [-1.,1.]:
		for j in 3:
			var center=Vector3((.019+j*.024)*side,.037-j*.015,.059-j*.012)
			bead(b,center,.0215,skin)
			bead(eyes,center+Vector3.BACK*.008,.014,Color("ffbf78"))
			bead(b,center+Vector3.BACK*.019,.009,dark)
		var nerve=branch(head,Vector3(.043*side,.026,.019))
		var lead=Meshwork.new()
		lead.sweep(PackedVector3Array([Vector3.ZERO,Vector3(.029*side,.15,.042),Vector3(.071*side,.263,.108),Vector3(.109*side,.21,.212)]),.005,copper)
		bead(lead,Vector3(.109*side,.21,.212),.015,gristle)
		prop(lead,nerve,"Antenna")
		feelers.append(nerve)
		horn.sweep(PackedVector3Array([Vector3(.057*side,0.,0.),Vector3(.082*side,-.014,.036),Vector3(.046*side,.008,.103),Vector3(.023*side,.031,.109)]),.009,gristle,Meshwork.GLAZE)
	for j in 10:
		var x=(j-4.5)*.008
		b.rod(Vector3(x,-.017,.05),Vector3(x,-.042+.006*sin(j),.064),.003,gristle,b.GLAZE,6)
		horn.rod(Vector3(x,-.01,.055),Vector3(x,.013-.006*cos(j),.069),.003,gristle,b.GLAZE,6)
	prop(b,head,"Mandibles")
	glints=prop(eyes,head,"Filaments")
	var film=glints.mesh.surface_get_material(0)
	film.emission_enabled=true
	film.emission=Color("ff580e")
	jaw=branch(head,Vector3(0.,-.047,0.))
	prop(horn,jaw,"StolenPins")
	var lamp=Fit.new()
	bloom=lamp.light(head,Vector3(0.,.15,.18),Color("ff8849"),.25,.79)
	lamp.free()

func sample(w,s: Dictionary,dt: float):
	var line=w.preparation.robot
	var clock=time-s.at
	var trip=time-s.open if s.mode else 0.
	var pos=route(line,trip)
	var molt=smoothstep(0.,.41,trip)
	var crack=time-s.shed if s.shed>=0. else -1.
	var close=smoothstep(6.52,7.63,time-maxf(s.home,s.open+5.13)) if s.mode==2 else 0.
	var show_leg=1. if not s.lit else .06
	if last_at!=s.at:
		phase=-1
		last_wing=-1
		last_at=s.at
		caught=false
		answer=show_leg
	answer=lerpf(answer,show_leg,1.-exp(-dt*(21. if s.lit else 6.)))
	position=pos
	var scurry=smoothstep(.71,1.6,trip)*(1.-smoothstep(4.19,5.27,trip))
	var gait=clock*6.6+14.*clampf(trip,.72,5.13)
	var recoil=exp(-pow((crack-.38)*3.2,2.))
	var snap=sin(gait*5.)*maxf(0.,sin(clock*2.95))
	var size=.51+.54*answer+.26*recoil
	mass.position.y=.011+(.087+.01*sin(gait*2.)+.007*snap)*answer+.039*recoil
	mass.rotation=Vector3(-.06*recoil,.092*sin(gait*.61)+.7*smoothstep(4.71,5.68,trip),.037*snap)
	mass.scale=Vector3.ONE*size*maxf(.002,1.-close)
	case_skin.visible=molt>0.
	case_skin.position.y=.021
	case_skin.scale=Vector3(.91,maxf(.01,molt*.57+.04*sin(gait)),.88)
	head.rotation.x=-.47*answer-.32*recoil-.13*sin(gait*.72)
	jaw.rotation.x=.52+.26*sin(gait)+.22*snap
	for part in ribs:
		var hip=part[0]
		var step=(part[2]-1.5)
		var beat=gait+step*PI+part[1]*1.57
		hip.rotation.z=part[1]*(.032+.31*maxf(0.,cos(beat))*(.36+scurry))
		hip.rotation.y=part[1]*(-step*.46+.28*sin(beat))
		hip.scale=Vector3.ONE*(.17+.83*answer)
	for j in 2:
		var antenna=feelers[j]
		antenna.rotation=Vector3(-.49+.2*sin(gait*.72+j*PI)+.13*snap+recoil,.46*cos(gait*.69+j*2.),.23*snap)
		antenna.scale=Vector3.ONE*maxf(.05,answer*(.94+1.85*recoil))
	bloom.light_energy=(.2+.06*sin(gait)+.52*recoil)*answer*(1.-close)
	var step_no=int(clock/4.)
	if phase!=s.mode:
		if s.mode==1 and trip<.69: w.c.game.sound.spatial("other_molt",global_position,-15)
		phase=s.mode
	if not caught and crack>0.:
		caught=true
		if crack<.55: w.c.game.sound.spatial("other_molt",global_position,-14)
	if step_no!=last_wing:
		last_wing=step_no
		if step_no<3 or step_no%3==0 or scurry>.0: w.c.game.sound.spatial("other_wire",global_position,-21)
