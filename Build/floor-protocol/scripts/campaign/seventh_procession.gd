extends RefCounted
## The paper on the runner is also the paper in the air. When the
## chopsticks come out the aisle narrows, but no body blocks the way.
const Craft=preload("res://scripts/campaign/seventh_craft.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const COUNT=31
var coins: MultiMesh
var floor_marks=PackedVector3Array()
var lift=PackedFloat32Array()
var pairs=[]
var quiet=0.
var gust=0.
var rustled=false

func fit(stage):
	var paper=Craft.new()
	paper.coin(Vector3.ZERO,.11)
	# The outside and inside faces of each stamp face opposite ways.
	for r in [.086,.097]:
		for side in [-1.,1.]:
			paper.turn(Vector3.BACK*.0009*side,[Vector2(r,0.),Vector2(r-.004*side,0.)],Color("ac784d"),Craft.PAINT,24,Craft.FACE)
	for i in 4:
		var rot=Basis(Vector3.BACK,i*PI*.5)
		paper.box(rot*Vector3.UP*.061,Vector3(.029,.02,.002),Craft.TEA,Craft.PAINT,rot)
		paper.box(rot*Vector3.UP*.061,Vector3(.01,.009,.003),Craft.MILK,Craft.PAINT,rot)
	coins=MultiMesh.new()
	coins.transform_format=MultiMesh.TRANSFORM_3D
	coins.mesh=paper.bake()
	coins.instance_count=COUNT
	coins.custom_aabb=AABB(Vector3(-2.6,-.2,-10.2),Vector3(5.2,3.6,10.5+Rite.GATE))
	var sheets=MultiMeshInstance3D.new()
	sheets.name="PaperMoney"
	sheets.multimesh=coins
	sheets.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheets.set_meta("optical_only",true)
	stage.add_child(sheets)
	for i in COUNT:
		var z=lerpf(Rite.GATE-.28,-9.07,float(i)/(COUNT-1))
		var at=Vector3(sin(i*17.14)*(.58+.48*sin(i*13.21)),.017+i*.00034,z)
		floor_marks.append(at)
		lift.append(0.)
	for doll in stage.seats:
		# Two attendants stay behind the offerings. Three pairs are free
		# to leave their alcoves when the visitor can no longer see them.
		if absf(doll.position.x)<2.: continue
		pairs.append({"body":doll,"home":doll.position,"away":0.,"step":0.})

func scatter(stage,at: Vector3,dt: float):
	var carried=stage.beat==Rite.ANSWER
	var placed=stage.beat==Rite.RELEASED
	var t=stage.time
	gust=maxf(0.,gust-dt)
	var burst=smoothstep(.0,.98,gust)*smoothstep(.0,.22,1.8-gust)
	for i in COUNT:
		var start=floor_marks[i]
		var side=-1. if i%2==0 else 1.
		var phase=3.73*i+t*2.6
		var gap=absf(start.z-at.z+.68)
		var wake=1.-smoothstep(.12,1.65,gap)
		var wave=.22*wake if not placed else 0.
		if carried:
			var delay=(COUNT-i)*.031
			wave=smoothstep(delay,delay+.45,stage.since)
		var spout=burst*smoothstep(19.,26.,i)
		var height=move_toward(lift[i],maxf(wave,spout),dt*(2.5 if carried else 3.8))
		lift[i]=height
		var lane=Vector3(side*(.78+.38*sin(phase*.53)),.89+.56*sin(phase)+.54*cos(4.895*i),.83+.25*cos(phase))
		# Leave the warm bowl's steam, the player's hand and the tablet clear.
		lane.y=maxf(.29,lane.y)
		if start.z>Rite.TRAY.z-1.3:
			lane.y=maxf(.17,lane.y*.31)
			lane.z=.17
			if side>0.: lane.x=.29
		lane.z+=start.z
		var pos=start.lerp(lane,height)
		if spout>.0:
			var spin=t*5.14+i*7.39
			var bowl=Vector3(-stage.pair.position.x,1.48,Rite.RICE.z)
			pos=pos.lerp(bowl+Vector3(.69*sin(spin),.53+.68*sin(phase),.16+.24*cos(spin)),spout)
		# Keep paper away from the near plane even when backing through it.
		var near=Vector2(pos.x-at.x,pos.z-at.z).length()
		var safe=smoothstep(.17,.58,near)
		pos.y=lerpf(start.y,pos.y,safe)
		var rise=height*safe
		var turn=Basis(Vector3.UP,i*1.36+rise*(1.7*sin(phase*.45)+spout*4.))
		turn*=Basis(Vector3.RIGHT,-PI*.5+rise*(1.53+.83*sin(phase*1.2)))
		turn*=Basis(Vector3.BACK,rise*(1.3*cos(phase*.52)+spout*1.9))
		pos.y=maxf(pos.y,start.y+.114*sqrt(maxf(0.,1.-turn.z.y*turn.z.y)))
		var size=(.087+.026*cos(i*31.15))/.11
		coins.set_instance_transform(i,Transform3D(turn.scaled(Vector3.ONE*size),pos))
	if not rustled and carried and stage.since>.51:
		stage.cue("desk_paper",Vector3(-.71,.82,-4.26),-12.)
		rustled=true

func observed(eye: Camera3D,doll: Node3D) -> bool:
	# Include the head, hem and both edges. A peripheral glimpse is enough
	# to arrest a step, rather than waiting for the crosshair to reach it.
	var at=doll.global_position
	var wide=eye.global_basis.x*.35
	for y in [.06,.99,1.88]:
		var center=at+Vector3.UP*y
		if eye.is_position_in_frustum(center-wide) or eye.is_position_in_frustum(center+wide): return true
	return false

func escort(stage,at: Vector3,eye: Camera3D,offended: bool,dt: float):
	scatter(stage,at,dt)
	quiet-=dt
	var placed=stage.beat==Rite.RELEASED
	for i in pairs.size():
		var guest=pairs[i]
		var doll=guest.body
		var home=guest.home
		var side=signf(home.x)
		var row=i%3
		var summoned=at.z<home.z-.28 or offended or stage.beat==Rite.ANSWER
		if guest.step>=1. or placed or not summoned or observed(eye,doll):
			guest.away=0.
		else:
			guest.away+=dt
		if guest.away>.22+.091*row and guest.step<1.:
			if quiet<=0. and is_zero_approx(guest.step):
				stage.cue("step_scrape",doll.position+Vector3.UP*.2,-15.)
				quiet=.84
			guest.step=move_toward(guest.step,1.,dt*(2.93 if offended else 1.2))
		var stride=.51*smoothstep(0.,.37,guest.step)+.49*smoothstep(.58,.94,guest.step)
		var x=lerpf(absf(home.x),1.81 if row==2 else .94+.16*row,stride)
		# A resident can choose to walk down a side aisle. Fold the paper
		# back against the lattice rather than let the camera cut through it.
		var clear=1.-smoothstep(.45,1.43,absf(at.z-home.z))
		x=maxf(x,lerpf(.0,side*at.x+.79,clear))
		doll.position.x=side*minf(absf(home.x),x)
		doll.position.y=.041*absf(sin(2.*PI*stride))
		doll.rotation.z=side*.084*sin(2.*PI*stride)
		if placed:
			var dip=smoothstep(.085*row,.66+.085*row,stage.since)
			doll.rotation.x=.35*dip
			doll.rotation.y=lerp_angle(-side*PI*.5,atan2(Rite.TRAY.x-doll.position.x,Rite.TRAY.z-home.z),dip)
