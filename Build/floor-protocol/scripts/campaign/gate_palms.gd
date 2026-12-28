extends "res://scripts/campaign/linen_grip.gd"
## A resident on the outer face of a locked gate. The heels stay on the
## road. Shoulder and neck follow the hands rather than moving the capsule.
var index=0
var bones={}
var surface={}
var goals={}
var error=INF
var elapsed=-10.
var strength=0.
var age=0.
var bearing=0.
var side_hit=""
var touched=false
var over=0.
var fingertips=Vector3.ZERO

func install(avatar,person: int):
	index=person
	bind(avatar)
	name="RailPressure"
	for i in rig.get_bone_count():
		bones[avatar.Motion.tag(rig.get_bone_name(i))]=i
	side_hit="right" if index==3 else "left"
	cache_palms()

func _process_modification_with_delta(_delta: float):
	if goals.is_empty() or strength<=0.: return
	var frame=actor.global_basis.orthonormalized()
	var flight=smoothstep(-.32,-.12,elapsed)*(1.-smoothstep(-.105,0.,elapsed))
	var strike=smoothstep(-.10,0.,elapsed)*(1.-smoothstep(.022,.28,elapsed))
	var turned=smoothstep(-.1,.34,elapsed)
	over=smoothstep(.096,.57,elapsed)*(1.-smoothstep(1.27,1.82,elapsed)) if index==2 else 0.
	var lean=.232+.125*over+.022*sin(age*1.96+index)-.112*flight+.089*strike
	var arch=Basis(frame.x,lean)*Basis(frame.z,(-.042 if index==2 else .048)*flight)
	orient(bones.spine,arch*world_pose(bones.spine).basis.orthonormalized())
	# The last face looks at the hand, then at the observer. They don't
	# follow someone behind them or turn away from the point of contact.
	var slant=[.25,0.,-.07,-.22][index]
	var angle=lerpf(slant,bearing,turned)
	var nod=.07*sin(.8*age+index)+.118*(1.-turned)-lean*.77
	var tilt=slant*(.56+.72*turned)
	orient(bones.head,Basis(frame.y,angle)*Basis(frame.z,tilt)*Basis(frame.x,nod)*world_pose(bones.head).basis.orthonormalized())
	error=0.
	for side in chains:
		var outward=frame.z
		var curl=.19 if side=="left" else -.14
		var up=frame.y.rotated(outward,curl+(.11 if index==3 else 0.))
		var facing=Basis(outward,up,outward.cross(up))
		# Open hands: derive the support plane and fingertips from this
		# visitor's rig once; the scale of each imported hand is different.
		if not surface.has(side):
			orient(chains[side].hand,facing*palms[side].frame.inverse())
			var box=palm_bounds(side,facing)
			surface[side]=Vector3(box.end.x,box.get_center().y,box.get_center().z)
		var pull=flight if side==side_hit else .11*flight
		var hit=goals[side]
		var at=hit-facing*surface[side]-frame.z*.232*pull-frame.y*.081*pull
		# Just past the third knock the nearest of them tries to cover
		# the same hand as the woman at the roadside. Clear the cap first.
		if side==side_hit and over>0.:
			var extended=hit+frame.z*.213+Vector3.UP*.359
			at=at.lerp(extended,over)+Vector3.UP*(.201*sin(over*PI))
			facing=Basis(frame.x,1.93*over)*facing
		reach_with_clavicle(chains[side],at)
		solve(side,at)
		orient(chains[side].hand,facing*palms[side].frame.inverse())
		error=maxf(error,world_pose(chains[side].hand).origin.distance_to(at))
		if side==side_hit:
			fingertips=world_pose(chains[side].hand).origin+facing.y*surface[side].y
	touched=over==0. and flight==0. and strength>.99 and error<.025
