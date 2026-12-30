extends Node3D
## The same cast is reblocked between the wide street and the gate insert.
## The host owns the residents who carry on running after the handoff;
## these extras never enter navigation, snapshots or the latch sensor.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Street=preload("res://scripts/campaign/east_retreat.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Patrol=preload("res://scripts/campaign/east_patrol.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const Double=preload("res://scripts/campaign/east_double.gd")
const DRESS="res://assets/after_hours/doubles/"
# Cast / take / height / foot phase / m/s. Two marks for each performer:
# street (time at glass, z, change of lane per metre),
# gate (time on sill, z, lateral approach). No shared rows or spawn period.
const GROUPS=[
	["31",Street.HURRY,1.01,0.11,6.98,Vector3(4.29,-57.17,0.007),Vector3(12.41,-1.53,-0.03)],
	["45_Female",Street.HURRY,0.95,0.38,5.93,Vector3(4.47,-52.71,-0.111),Vector3(10.88,0.68,-3.6)],
	["Female_11",Street.DRIVE,0.93,0.22,5.48,Vector3(4.62,-53.7,0.019),Vector3(12.84,1.3,0.33)],
	["07",Street.VEER,1.0,0.8,5.47,Vector3(4.74,-51.07,0.045),Vector3(11.83,0.21,1.82)],
	["Female_02",Street.PACE,0.94,0.12,4.61,Vector3(4.95,-55.06,0.101),Vector3(13.12,0.18,-2.98)],
	["29",Street.PACE,1.04,0.89,5.09,Vector3(5.08,-50.92,-0.108),Vector3(8.83,1.49,-5.54)],
	["Female_10",Street.HURRY,0.98,0.26,6.78,Vector3(5.15,-49.2,0.049),Vector3(9.76,-0.13,0.26)],
	["44_Female",Street.HURRY,0.97,0.76,6.45,Vector3(5.33,-52.57,-0.111),Vector3(10.43,0.37,-2.62)],
	["32_Female",Street.HURRY,0.99,0.52,6.37,Vector3(5.47,-59.17,-0.018),Vector3(11.7,-0.86,-2.39)],
	["01",Street.DRIVE,0.99,0.01,6.46,Vector3(5.56,-51.37,0.13),Vector3(12.49,-0.42,0.44)],
	["31_Female",Street.DRIVE,0.92,0.07,5.74,Vector3(5.91,-50.01,0.03),Vector3(11.27,0.27,0.61)],
	["30_Female",Street.DRIVE,0.95,0.89,6.17,Vector3(6.05,-52.15,0.056),Vector3(13.49,-1.24,1.79)],
	["Female_14",Street.HURRY,0.91,0.39,6.59,Vector3(6.15,-53.6,0.042),Vector3(10.64,-0.59,1.54)],
	["37_Female",Street.HURRY,0.98,0.25,5.86,Vector3(6.21,-50.91,0.013),Vector3(14.06,1.52,-2.14)],
	["Female_16",Street.DRIVE,0.92,0.61,6.01,Vector3(6.28,-49.37,-0.034),Vector3(10.13,-0.44,2.77)],
	["Female_07",Street.HURRY,0.96,0.2,6.98,Vector3(6.6,-51.87,-0.12),Vector3(11.01,-0.19,-2.61)],
	["41_Female",Street.DRIVE,0.96,0.77,5.32,Vector3(6.71,-55.66,0.041),Vector3(9.45,0.38,-3.34)],
	["Male_35",Street.VEER,1.04,0.53,4.74,Vector3(6.96,-58.98,0.016),Vector3(12.31,1.51,-0.51)],
	["33_Female",Street.VEER,0.95,0.19,5.25,Vector3(7.11,-51.42,0.056),Vector3(11.13,1.52,-2.76)],
	["35_Female",Street.DRIVE,0.94,0.43,5.23,Vector3(7.24,-49.46,-0.05),Vector3(9.97,0.85,-1.31)],
	["16",Street.HURRY,1.04,0.91,6.98,Vector3(7.43,-55.23,0.132),Vector3(10.79,1.56,-1.13)],
	["Female_06",Street.DRIVE,0.94,0.33,5.6,Vector3(7.5,-57.36,0.01),Vector3(13.28,-1.22,2.83)],
	["40_Female",Street.HURRY,0.98,0.36,5.78,Vector3(7.64,-51.43,0.102),Vector3(10.18,1.44,-4.76)],
	["Male_37",Street.DRIVE,0.97,0.71,4.94,Vector3(7.72,-49.36,0.009),Vector3(9.63,1.36,1.46)],
	["Female_05",Street.VEER,0.95,0.26,5.3,Vector3(7.83,-53.48,0.134),Vector3(13.66,-1.43,-3.15)],
	["Female_08",Street.DRIVE,0.97,0.68,6.49,Vector3(8.02,-54.14,0.025),Vector3(13.93,-0.51,3.13)],
	["04",Street.HURRY,1.07,0.55,6.98,Vector3(8.16,-51.87,0.05),Vector3(12.95,-1.08,-1.73)],
	["Male_40",Street.PACE,1.02,0.74,4.64,Vector3(8.53,-50.12,0.004),Vector3(9.01,1.57,1.81)],
	["32",Street.PACE,0.99,0.57,4.94,Vector3(8.61,-51.11,-0.022),Vector3(11.4,1.2,0.95)],
	["09",Street.DRIVE,1.04,0.52,6.07,Vector3(8.72,-58.96,-0.006),Vector3(11.85,-1.23,-3.69)],
	["46_Female",Street.HURRY,0.97,0.32,6.33,Vector3(8.91,-56.71,-0.019),Vector3(9.25,-0.13,-2.89)],
	["29_Female",Street.HURRY,0.92,0.44,6.5,Vector3(9.06,-54.94,0.025),Vector3(12.18,-0.62,0.39)],
	["Female_13",Street.HURRY,0.92,0.49,6.59,Vector3(9.25,-54.27,0.079),Vector3(11.49,-1.25,-1.34)],
	["15",Street.DRIVE,1.01,0.51,6.49,Vector3(9.34,-52.44,0.109),Vector3(10.24,-1.51,0.68)],
	["43_Female",Street.PACE,0.93,0.77,4.32,Vector3(9.52,-50.65,0.029),Vector3(13.42,1.49,1.74)],
	["05",Street.PACE,0.98,0.72,5.05,Vector3(9.69,-59.75,0.014),Vector3(11.98,0.85,2.17)],
	["12",Street.HURRY,1.0,0.3,6.98,Vector3(9.86,-51.4,-0.051),Vector3(14.42,-1.37,1.96)],
	["Male_36",Street.DRIVE,0.99,0.86,5.6,Vector3(10.03,-53.56,-0.097),Vector3(12.77,-0.49,-4.29)],
	["39_Female",Street.DRIVE,0.91,0.8,5.14,Vector3(10.21,-56.75,0.027),Vector3(11.06,-0.96,-4.0)],
	["Female_09",Street.DRIVE,0.92,0.55,5.76,Vector3(10.42,-53.11,0.115),Vector3(12.63,1.16,1.28)],
	["06",Street.DRIVE,1.03,0.82,6.82,Vector3(10.58,-49.84,0.012),Vector3(11.6,-0.15,-1.18)],
	["Male_33",Street.DRIVE,1.0,0.84,4.95,Vector3(10.93,-53.35,-0.108),Vector3(10.48,-1.41,-2.19)],
]
# Once the film cuts low, the first fourteen have cleared the frame.
# Redress those doubles as a second, distant wave instead of allocating
# another fourteen skeletons. Times and routes are still on the same clock.
const REAR=[
	[Vector3(9.23,-49.47,-0.02),Color("819482")],
	[Vector3(10.62,-53.83,-0.001),Color("cc8c55")],
	[Vector3(10.43,-56.3,0.068),Color("354568")],
	[Vector3(9.42,-48.3,-0.014),Color("8d6047")],
	[Vector3(12.06,-56.5,0.013),Color("807c8b")],
	[Vector3(11.61,-52.58,-0.081),Color("a96a5a")],
	[Vector3(9.56,-52.09,-0.118),Color("57565f")],
	[Vector3(11.76,-53.45,-0.016),Color("a8ada8")],
	[Vector3(11.41,-51.31,-0.018),Color("46665f")],
	[Vector3(10.55,-56.96,0.024),Color("8e8f95")],
	[Vector3(11.49,-53.59,-0.015),Color("937955")],
	[Vector3(10.78,-54.22,0.098),Color("276178")],
	[Vector3(11.48,-49.62,0.008),Color("823a35")],
	[Vector3(11.89,-51.34,0.035),Color("816f61")],
]
var people=[]
var shop=Vector3.ZERO
var gate=Vector3.ZERO
var compact=false

# Only the doubles in these three shots use a fitted, single-take scene.
# The patrol officers and live residents keep their full interactive bodies.
static func costume(skin: String) -> String:
	return DRESS+skin+".scn"

# Both patrol cars enter on pickup; the daylight van belongs to a later day.
# Then come eight doubles and about four residents a second, gate wave last.
static func queue_arrivals(paths: Array[String]):
	Patrol.Unit.queue_entry(paths,"street",Patrol.Cars.DUTY[0])
	Patrol.Unit.queue_entry(paths,"aid",Patrol.Cars.DUTY[1])
	var resident=0
	for i in GROUPS.size():
		paths.append(costume(GROUPS[i][0]))
		if i%2==1 and resident<Street.FRONT:
			paths.append(Avatar.detail_path(Street.CAST+Street.STREET[resident].skin))
			resident+=1
	for i in range(resident,Street.STREET.size()):
		paths.append(Avatar.detail_path(Street.CAST+Street.STREET[i].skin))

func install(c):
	name="OtherStreets"
	shop=Space.offset(c,"B06")
	gate=Space.offset(c,"east_gate")
	compact=Space.active(c)
	hide()

# Each mark sits on a continuous path. Sample by arc length so a diagonal
# approach doesn't make the feet slip or accelerate on the bends.
func route(mark: Vector3,street: bool) -> Dictionary:
	var lane=mark.y*(.78 if compact and not street else 1.)
	var offset=shop if street else gate
	var line=offset+Vector3(60. if street else 35.2,0,lane)
	var centre=line
	var start=-mark.z*11. if street else mark.z
	var exit=mark.z*11. if street else lane*1.36
	var tangent=Vector3(3.65,0,-mark.z*3.65 if street else 0.)
	if street:
		# Split before the car catches up, not just beside its final mark.
		# The far lane also clears the .46 m bend towards the kerb.
		var side=lane-Patrol.STREET.z
		var outward=1. if side>=0. else -1.
		var corridor=1.9+(Patrol.STREET_BEND if side<0. else 0.)
		var spread=maxf(0.,corridor-.45*absf(side))
		centre.z+=outward*spread
		start=outward*maxf(corridor-absf(side),outward*start+spread)
		tangent.z=clampf(tangent.z,-.17,.17)
	var arm=Vector3.RIGHT*3.65
	var path=Curve3D.new()
	path.bake_interval=.32
	path.add_point(line+Vector3(48,0,start))
	path.add_point(line+Vector3(11,0,start),arm,-arm)
	path.add_point(centre,tangent,-tangent*.5 if street else -tangent)
	var crossing=path.get_baked_length()
	if street: path.add_point(centre+Vector3.LEFT*4.2,arm*.5,-arm*.5)
	path.add_point(line+Vector3(-11,0,exit),arm,-arm)
	path.add_point(line+Vector3(-44,0,exit))
	return {"path":path,"metres":crossing,"at":mark.x}

func build_one():
	var i=people.size()
	var row=GROUPS[i]
	var actor: Double=load(costume(row[0])).instantiate()
	add_child(actor)
	actor.animation.play("motion/run")
	var rider={"body":actor,"yaw":actor.rotation.y,"street":route(row[5],true),"gate":route(row[6],false)}
	if i<REAR.size():
		rider.rear=route(REAR[i][0],true)
		rider.changed=false
		if is_instance_valid(actor.detailed_face):
			var coat=actor.detailed_face.get_active_material(0).duplicate()
			coat.set_shader_parameter("cloth_color",REAR[i][1])
			rider.coat=coat
	people.append(rider)

# The north and south kerbs, crossing wings and sloped shop entrance all
# occur within the tracking shot. Sample their profiles, not the coarse
# driving plane. Only soften the vertical part of a step over one shoe.
const Crossing=preload("res://scripts/campaign/huaiyin_crossings.gd")
static func ramp(wing: float,inset: float) -> float:
	var walk=Crossing.Paving.WALK
	if inset>=Crossing.DEPTH: return walk
	if inset<=-.125: return 0.
	var lip=smoothstep(-.125,.125,inset)
	var edge=clampf((absf(wing)-Crossing.MOUTH)/(Crossing.FLARE-Crossing.MOUTH),0.,1.)
	var run=maxf(0.,inset/Crossing.DEPTH)
	return walk*minf(1.,edge*lip+run)

func pavement(at: Vector3,street: bool) -> float:
	if compact: return .012 if street else .021
	if not street:
		# West of the tactile strip the walk meets the 155 mm courtyard.
		if at.x<35.98: return lerpf(Crossing.COURT,Crossing.Paving.WALK,clampf((at.x-35.2)/.78,0.,1.))
		return ramp(at.z,absf(at.x-40.63)-Crossing.HALF_ROAD)
	if at.z< -58.46:
		# B06's incline becomes a fall to grade past the brick surround.
		var sill=lerpf(.02765,Crossing.Paving.BASE,clampf((at.x-68.3)/2.,0.,1.))
		return lerpf(Crossing.Paving.WALK,sill,clampf((-58.46-at.z)/3.18,0.,1.))
	if at.z> -47.6:
		return Crossing.Paving.WALK*clampf((-45.5-at.z)/2.1,0.,1.)
	return ramp(at.x-50.11,absf(at.z+53.03)-Crossing.HALF_ROAD)

func sample(t: float,camera: Camera3D):
	# Keep the tail of the crowd moving until the upward tilt clears it.
	var clear=t>=Edit.SKY+2.15
	visible=t>=Edit.TURN and not clear
	if clear: return
	# Warm in order of entrance during the phone call. Later arrivals are
	# still well outside the frame when the first heads pass the window.
	var needed=clampi(ceili(t*8.),0,GROUPS.size())
	while people.size()<needed: build_one()
	if not visible: return
	var street=t<Edit.GATE
	var reverse=street and t>=Edit.TRACK
	var to_view=camera.global_transform.affine_inverse()*global_transform
	var cone=tan(deg_to_rad(camera.fov*.5))
	for i in people.size():
		var row=GROUPS[i]
		var rider=people[i]
		var actor=rider.body
		var pass_by=rider.street if street else rider.gate
		if rider.has("rear"):
			if reverse: pass_by=rider.rear
			if rider.changed!=reverse:
				rider.changed=reverse
				if rider.has("coat"):
					actor.detailed_face.set_surface_override_material(0,rider.coat if reverse else null)
		var elapsed=t-pass_by.at
		var metres=elapsed*row[4]
		var path: Curve3D=pass_by.path
		var distance=pass_by.metres+metres
		var point=path.sample_baked(distance)
		# Cull before posing, including the offscreen run-in on the wide
		# shot. A padded horizontal cone keeps arms and shadows at the edges.
		var eye=to_view*(point+Vector3.UP)
		actor.visible=eye.z<1.25 and absf(eye.x)<1.95-eye.z*cone
		if not actor.visible: continue
		var facing=path.sample_baked(distance+.18)-path.sample_baked(distance-.18)
		point.y+=pavement(point,street)
		actor.position=point
		actor.rotation.y=atan2(facing.x,facing.z)+rider.yaw
		var phase=fposmod(row[3]+metres/actor.run_metres,1.)
		actor.animation.seek(phase*row[1].period,true)
		if row[1]==Street.VEER:
			actor.skeleton.get_node("ShoulderCheck").sample(elapsed+.25+row[3]*.45)
