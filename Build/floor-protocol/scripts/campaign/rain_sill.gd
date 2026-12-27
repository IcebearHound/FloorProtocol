extends Node3D
## Two tiny sounds on the outside, fingers, then a face on the wrong floor.
## Nothing is attached to the camera. Closing the actual blind wins.
const Climber=preload("res://scripts/campaign/rain_climber.gd")
const Screen=preload("res://scripts/campaign/five_day_boarding.gd")
const Breath=preload("res://shaders/rain_breath.gdshader")
const Palm=preload("res://assets/ui/registry/rain/palm.png")
const PRESS=preload("res://assets/audio/field/rain_glass.wav")
const SLIP=preload("res://assets/audio/field/rain_slide.wav")
# The south pane looks straight onto a roof, not an open wall.
const BEDROOMS=["west_front","west","north_room"]
const CONTACT=1.34
const WET_RADIUS=.194
var c
var pane=""
var screen
var guest: Climber
var glass: MeshInstance3D
var veil: ShaderMaterial
var age=0.
var side=1.
var height=.784
var pause=1.2
var offset=.91
var lit_time=0.
var release=-1.
var scare=false
var beam=0.
var head=Vector3.ZERO
var stain=Vector3.ZERO
var missed=0.
var heard=false
var friction: AudioStreamPlayer3D
var hand_at=0

func open(key: String) -> bool:
	var board=c.five_day.preparation.boarding.boards.get(key)
	return is_instance_valid(board) and not board.secured and board.last<=.01 and not c.public.five_day.world.get("preparation",{}).get("boarding",{}).get(key,false)

func offer(chapter,p,_card: String,rng: RandomNumberGenerator,inside: bool) -> bool:
	if not inside: return false
	c=chapter
	var best=-1.
	var eye=p.camera.global_position
	var facing=-p.camera.global_basis.z
	for key in BEDROOMS:
		if not open(key): continue
		var row=Screen.WINDOWS[key]
		var window=c.map.get_node_or_null("Buildings/A02/"+row[0])
		if not window or not window.is_visible_in_tree(): continue
		var box=window.global_transform*window.mesh.get_aabb()
		var normal: Vector3=row[1]
		var right=Vector3.UP.cross(normal)
		var width=absf(box.size.dot(right))
		var center=box.get_center()
		if width<.87 or box.size.y<.82 or absf(center.y-eye.y)>1.39: continue
		var blank=.0 if key=="west" else width*.249
		var approach=(eye-center).dot(normal)
		if approach<.88 or approach>5.82: continue
		for spot in ([.0] if blank==.0 else [1.,-1.]):
			var at=center+right*spot*blank
			at.y=box.position.y
			at-=normal*absf(box.size.dot(normal))*.5
			var target=at+Vector3.UP*.52+normal*.18
			var ray=target-eye
			var aim=ray.normalized().dot(facing)
			if aim<.39 or approach<ray.length()*.62 or ray.length()>5.98: continue
			var rank=aim-ray.length()*.114+rng.randf_range(-.061,.061)
			if rank<=best or not c.game.clear_line(eye,target): continue
			best=rank; pane=key
			global_transform=Transform3D(Basis(right,Vector3.UP,normal),at)
			height=clampf(box.size.y*.64,.662,.801)
	if pane.is_empty(): return false
	screen=c.five_day.preparation.boarding.boards[pane]
	return stage(rng)

func stage(rng: RandomNumberGenerator) -> bool:
	name="OutsideTheBedroom"
	side=1. if rng.randf()>.5 else -1.
	offset=rng.randf_range(.69,1.19)
	pause=rng.randf_range(.59,1.58)
	guest=Climber.new()
	add_child(guest)
	if not guest.dress(): return false
	glass=MeshInstance3D.new()
	Climber.optical(glass)
	var pane_mesh=QuadMesh.new()
	pane_mesh.size=Vector2(.91,1.032)
	glass.mesh=pane_mesh
	glass.position=Vector3(0,.516,.002)
	veil=ShaderMaterial.new()
	veil.shader=Breath
	veil.render_priority=3
	veil.set_shader_parameter("palm",Palm)
	veil.set_shader_parameter("grain",Climber.Grain)
	glass.material_override=veil
	add_child(glass)
	pose(Vector3(0,1.,2.))
	return true

func contact(s: float) -> float:
	return CONTACT+(offset if s!=side else 0.)

func knuckle(s: float) -> Vector3:
	return Vector3(s*(.21 if s==side else .184),.068 if s==side else -.067,-.024)

func hand(i: int,away: float):
	var s=-1. if i==0 else 1.
	var elapsed=age-contact(s)
	var rise=smoothstep(-.91,.0,elapsed)
	var peel=smoothstep(.42,1.38,away+(.34 if s!=side else 0.))
	var fixed=knuckle(s)
	# One hand bears her weight while the other leaves the sill, reaches
	# higher and sticks to the glass. The shoulder follows a moment later.
	var higher=smoothstep(.98+pause,2.06+pause,elapsed) if s!=side else 0.
	fixed+=Vector3(.062*s,.438,0.)*higher
	var grip=rise*(1.-peel)
	var pos=fixed-Vector3(.035*s,.555,.171)*(1.-grip)
	pos.y-=.084*smoothstep(.06,.49,elapsed)+higher*.368*smoothstep(.01,.51,away)
	pos.z-=.071*sin(PI*higher)
	var curl=.61*(1.-grip)+.09+.22*smoothstep(.05,.43,elapsed)+.043*sin(4.3*age+2.7*i)
	guest.plant(i,pos,curl,age,beam)
	var print_at=fixed-glass.position-Vector3.UP*.059
	var print_strength=smoothstep(-.03,.26,elapsed)*(1.-smoothstep(2.2,4.88,away))
	print_strength*=lerpf(.143,1.,peel)*(1.-sin(higher*PI))
	veil.set_shader_parameter("left_hand" if i==0 else "right_hand",Vector3(print_at.x,print_at.y,print_strength))

func pose(eye: Vector3):
	var away=maxf(.0,age-release) if release>=0. else 0.
	var t=age-CONTACT-offset
	var peek=smoothstep(-.17,1.62,t)
	var reach=smoothstep(1.56+pause,3.69+pause,t)
	# The eyes stay just above the sill for a beat. The hands brace before
	# the final lift. They stay in place after she has gone below the ledge.
	var fall=smoothstep(.0,.56 if scare else 1.03,away)
	var rise=lerpf(-.111,.183,peek)+(height-.183)*reach
	rise=lerpf(rise,-.16,fall)
	var strain=sin(4.32*t)*.007+sin(2.58*t)*.011
	var reach_z=lerpf(-.278,-.199,reach)+strain*.32
	guest.position=Vector3(lerpf(.058,-.068,reach)*side+.013*sin(t*1.3),rise+strain-Climber.HEIGHT,reach_z-.097*fall)
	var watch=smoothstep(.51,1.53,t)
	var tilt=side*lerpf(-.31,.375,smoothstep(2.+pause,2.79+pause,t))+.036*sin(t*2.04)
	guest.lean(eye,age,watch,tilt+side*.301*fall,beam)
	head=guest.position+guest.temple*Vector3(0,1.818,.142)
	hand(0,away); hand(1,away)
	guest.visible=away<1.55
	if not heard and reach>.94 and away==0.:
		stain=guest.mouth-glass.position
		heard=true
	var breath_time=t-3.37-pause
	var cloud=smoothstep(.0,.71,breath_time)*(1.-smoothstep(.81,4.32,away)) if heard else 0.
	guest.skin.set_shader_parameter("exhale",cloud*(1.-smoothstep(.8,1.83,breath_time)))
	veil.set_shader_parameter("breath",Vector3(stain.x,stain.y,cloud))
	veil.set_shader_parameter("damp",smoothstep(.15,1.89,age)*(1.-smoothstep(1.2,4.84,away)))
	veil.set_shader_parameter("beam",beam)
	veil.set_shader_parameter("clock",age)

func advance(p,dt: float) -> bool:
	if not is_instance_valid(screen) or not open(pane): return true
	var eye=to_local(p.camera.global_position)
	if eye.z<.31 or eye.length_squared()>7.7*7.7: return true
	var prior=age
	age+=dt
	var sight=to_global(Vector3(head.x,maxf(.18,head.y),.18))
	var looking=-p.camera.global_basis.z.dot(p.camera.global_position.direction_to(sight))>.73 and c.game.clear_line(p.camera.global_position,sight)
	var lit=looking and Climber.lit(c,p,sight,WET_RADIUS)
	beam=move_toward(beam,float(lit),dt*5.4)
	if release<0.:
		missed=.0 if looking else missed+dt
		if head.y>.098:
			lit_time=move_toward(lit_time,float(lit),dt)
			scare=lit_time>=.61
			if scare or missed>2.64 or eye.z<.73 or age>CONTACT+offset+pause+6.37:
				release=age
				hand_at=1 if guest.hands[1].position.y>guest.hands[0].position.y else 0
				friction=Climber.friction(self,guest.position+guest.hands[hand_at].position,SLIP,2.4,-11. if scare else -14.,1.28 if scare else .96)
	var previous=heard
	pose(eye)
	var after=age-release if release>=0. else 0.
	var runoff=smoothstep(.0,1.4,age)*(1.-smoothstep(.7,4.71,after))
	guest.rainfall(self,Vector3(0,.45,-.06),runoff,2.6,-24.)
	if prior<.203 and age>=.203: c.game.sound.spatial("step_water_1",to_global(Vector3(.28*side,-.31,0)),-19.)
	for s in [-1.,1.]:
		if prior<contact(s) and age>=contact(s): c.game.sound.spatial("rain_tap",to_global(knuckle(s)),-13.)
	if prior<CONTACT+.07 and age>=CONTACT+.07:
		hand_at=0 if side<0. else 1
		friction=Climber.friction(self,knuckle(side),PRESS,2.4,-11.,1.03+.067*side)
	if is_instance_valid(friction) and friction.playing:
		friction.position=guest.position+guest.hands[hand_at].position
	var knock=CONTACT+offset+pause+2.06
	if prior<knock and age>=knock and release<0.: c.game.sound.spatial("rain_tap",to_global(knuckle(-side)+Vector3.UP*.354),-15.)
	if not previous and heard: c.game.sound.spatial("five_reverse_breath",to_global(guest.mouth),-15.)
	if release<0.: return false
	if prior<release+1.39 and after>=1.39: c.game.sound.spatial("step_water_2",to_global(Vector3(-side*.2,-1.3,-.23)),-16.)
	return after>=4.92
