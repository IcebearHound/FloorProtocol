extends "res://scripts/campaign/linen_grip.gd"
## A pair of local performances. The desk and chair already have actors,
## clips, furniture, triggers and clocks. Only modify the two posed skins.
var offering=false
var writing=false
var studying=false
var wiping=false
var opening=false
var seated=false
var head=-1
var torso=-1
var hips=-1
var digits=[]
var table=0.
var flap_angle=0.
var peel=0.
var sample_at: Vector3
var flap_at: Vector3
var tip: Vector3
var shaft: Vector3
var cloth: Vector3
var card: Vector3
var shoulder: Vector3=Vector3.INF
var attention=0.
var glance=0.
var acknowledge=0.
var package_error=INF
var wrist_error=INF
var wipe_error=INF
var wipe_lift=-1.
var other_error=INF
var reception=preload("res://scripts/campaign/ward_reception.gd").new()

func prepare():
	if not palms.is_empty(): return
	cache_palms()
	for side in chains:
		var bones=Array(rig.get_bone_children(chains[side].hand))
		while not bones.is_empty():
			var bone=int(bones.pop_back())
			digits.append(bone)
			bones.append_array(Array(rig.get_bone_children(bone)))
	for i in rig.get_bone_count():
		match actor.Motion.tag(rig.get_bone_name(i)):
			"head": head=i
			"spine": torso=i
			"hips": hips=i

# Tilt above the hip sockets. The original step and shoe contacts must
# survive the reach; the imported limbs never change length.
func lean(amount: float):
	if hips<0 or torso<0 or amount<=0.: return
	var legs={}
	for side in chains:
		var leg=chains[side].thigh
		legs[leg]=rig.get_bone_global_pose(leg)
	var axis=actor.global_basis.x.normalized()
	for j in [hips,torso]:
		var pitch=amount*(.62 if j==hips else .38)
		orient(j,Basis(axis,pitch)*world_pose(j).basis.orthonormalized())
	for leg in legs: rig.set_bone_global_pose(leg,legs[leg])

func look_at_work(at: Vector3,tilt: float,amount:=1.):
	if head<0: return
	var old=world_pose(head)
	var target=actor.global_basis.inverse()*(at-old.origin)
	var nod=clampf(atan2(-target.y,Vector2(target.x,target.z).length())*.86,-.27,.934)
	var turn=clampf(atan2(target.x,target.z),-.635,.635)
	var offset=Basis(Vector3.UP,turn*amount)*Basis(actor.global_basis.x.normalized(),(nod-tilt)*amount)
	orient(head,offset*old.basis.orthonormalized())

func cradle(side: String,target: Vector3,fingers: Vector3,normal: Vector3):
	var chain=chains[side]
	reach_with_clavicle(chain,target)
	solve(side,target)
	var palm=normal.slide(fingers).normalized()
	orient(chain.hand,Basis(palm,fingers,palm.cross(fingers))*palms[side].frame.inverse())
	return target.distance_to(world_pose(chain.hand).origin)

func separate():
	# Preserve the folds and their measured contacts on the two sides
	# of the package. Turn the eyes with the moving edge, not the viewer.
	var tilt=.141
	lean(tilt)
	look_at_work(sample_at.lerp(flap_at,.53),tilt)
	var draw_back=1.-smoothstep(.049,.103,sample_at.y-table)
	var under=sample_at+Vector3(-.041,-.05172,.084+.165*draw_back)
	under.y=maxf(table+.027,under.y)
	var turn=Basis(Vector3.BACK,flap_angle)
	var above=flap_at+turn*Vector3(.071,.07145,.083)
	var pick=smoothstep(.0,.12,peel)
	above=actor.to_global(Vector3(-.18,1.32,.26)).lerp(above,pick)
	package_error=maxf(cradle("left",under,Vector3(.38,-.082,-.91).normalized(),Vector3.UP),
		cradle("right",above,turn*Vector3(-.49,-.081,-.87).normalized(),turn*Vector3.DOWN))

func clear_surface():
	# Cross the cloth behind the clean mat, then lift the hand before
	# returning to the sealed dressing. Keep the other palm out of its path.
	var forward=smoothstep(.015,.201,peel)
	var release=smoothstep(.782,.996,peel)
	var tilt=.559*forward-.418*release
	lean(tilt)
	look_at_work(cloth.lerp(card+Vector3.LEFT*.24,release),tilt)
	var start=actor.to_global(Vector3(.206,1.172,.19))
	var close=card+Vector3(-.28,.086,.166)
	var wipe=cloth+Vector3(.041,wipe_lift if wipe_lift>0. else .066,.088)
	var contact=start.lerp(wipe,forward).lerp(close,release)
	contact.y+=.087*(sin(PI*forward)+sin(PI*release))
	var along=Vector3(-.293,-.106,-.95).normalized()
	wipe_error=cradle("left",contact,along,Vector3.DOWN)
	if forward>=1. and release<=0. and wipe_lift<0.:
		# The palm is now cached on arrival, not on the first wiping frame.
		# Recover the contact from the posed skin rather than the idle roll.
		wipe_lift=-palm_bounds("left",Basis.IDENTITY).position.y
		contact.y=cloth.y+wipe_lift
		wipe_error=cradle("left",contact,along,Vector3.DOWN)
	var ready=actor.to_global(Vector3(-.19,1.254,.257))
	var hold=ready.lerp(card+Vector3(.156,.048,.108),forward*(1.-release))
	other_error=cradle("right",hold,Vector3(-.572,-.071,-.817).normalized(),Vector3.DOWN)

func record():
	var tilt=.299+.035*sin(PI*peel)
	lean(tilt)
	look_at_work(tip,tilt)
	# Brace one corner of the card; the right fingers close around a point
	# on the barrel, not the projected position of the writing tip.
	other_error=cradle("left",card+Vector3(-.132,.049,.112),Vector3(.494,-.069,-.867).normalized(),Vector3.DOWN)
	var fingers=Vector3(-.6,-.272,-.75).normalized()
	var normal=Vector3(-.727,-.61,.549).slide(fingers).normalized()
	var frame=Basis(normal,fingers,normal.cross(fingers))
	var target=tip+shaft*.055-frame*Vector3(.057,.098,-.037)
	reach_with_clavicle(chains.right,target)
	solve("right",target)
	orient_grip("right",frame)
	wrist_error=world_pose(chains.right.hand).origin.distance_to(target)

func offer():
	# The learner stands to the nurse's right. Leave the illustrated card
	# legible and indicate the unopened case rather than picking it up.
	lean(.058)
	look_at_work(actor.to_global(Vector3(-1.015,1.58,.86)),.058)
	cradle("right",card+Vector3(.252,.147,-.044),Vector3(.029,-.18,-.983).normalized(),Vector3.UP)
	cradle("left",card+Vector3(-.142,.063,.119),Vector3(.494,-.069,-.867).normalized(),Vector3.DOWN)

func rest_feet():
	# The imported 34 seated clip was made for a chair without footrests.
	# Seat both shoes on the existing sloped plates, lifting the knees and
	# preserving the original left/right foot rotation and boot length.
	for side in chains:
		var chain=chains[side]
		var sign_x=-1. if side=="right" else 1.
		var boot=world_pose(chain.foot).basis.orthonormalized()
		var target=actor.to_global(Vector3(sign_x*.209,.089,.435))
		bend(chain.thigh,chain.shin,chain.foot,target,actor.global_basis*Vector3(.135*sign_x,.78,.64))
		orient(chain.foot,Basis(actor.global_basis.x.normalized(),-.198)*boot)

func passenger():
	# Runs AFTER WardCrossing's existing Listener. While turning toward
	# the pusher, the near hand moves to the chest and the other stays down.
	rest_feet()
	if acknowledge>0.:
		look_at_work(actor.to_global(Vector3(-.56,1.465,.271)),0.,acknowledge)
	shoulder=world_pose(chains.right.arm).origin
	var axis=actor.global_basis.orthonormalized()
	var stable=actor.to_global(Vector3(.156,.593,.216-.049*glance))
	other_error=cradle("left",stable,axis*Vector3(-.135,-.242,.96).normalized(),Vector3.DOWN)
	var place=Vector3(-.14,.59,.24)
	var heart=Vector3(-.108,.802,.208)
	var pos=place.lerp(heart,glance)
	pos.z+=.09*sin(PI*glance)
	var fingers=Vector3(.171,-.16,.968).lerp(Vector3(.84,.362,-.398),glance).normalized()
	var normal=Vector3.DOWN.lerp(Vector3.FORWARD,glance).normalized()
	wrist_error=cradle("right",actor.to_global(pos),axis*fingers,axis*normal)

func attend():
	var tilt=.373*attention
	lean(tilt)
	look_at_work(shoulder+Vector3.UP*.104,tilt,attention)
	var arm=actor.to_global(Vector3(-.201,1.033,.251))
	var touch=shoulder+Vector3.UP*.117-actor.global_basis.z*.092
	var at=arm.lerp(touch,attention)
	wrist_error=cradle("right",at,actor.global_basis*Vector3(-.074,-.245,.967).normalized(),Vector3.DOWN)
	var idle=actor.to_global(Vector3(.21,1.069,.218))
	other_error=cradle("left",idle,actor.global_basis*Vector3(-.275,-.72,.638).normalized(),-actor.global_basis.x)

func _process_modification_with_delta(_delta: float):
	if not studying and not seated and attention<=0. and not reception.active: return
	for digit in digits: rig.reset_bone_pose(digit)
	if seated: passenger()
	elif attention>0.: attend()
	elif wiping: clear_surface()
	elif opening: separate()
	elif writing: record()
	elif offering: offer()
	elif reception.active: reception.pose(self)
	else:
		lean(.116)
		look_at_work(card,.116)
		cradle("left",card+Vector3(-.233,.133,.137),Vector3(.367,-.173,-.914).normalized(),Vector3.UP)
		cradle("right",card+Vector3(.193,.164,.103),Vector3(-.325,-.288,-.901).normalized(),Vector3.UP)
