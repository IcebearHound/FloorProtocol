extends Node3D
## One world-space cast per procession. The host supplies the wet footprints;
## clients interpolate between those and look over each shoulder in passing.
const Tenant=preload("res://scripts/campaign/airless.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const NUMBER=1
var cast=[]
var volume: BoxMesh
var fitted_frame=-1
var age=0.
var previous=-1.
var foot=-1
var sun: ShaderMaterial
var resting=0.
var marks=PackedVector4Array()

func prepare():
	name="WrongWay"
	var shadow=MeshInstance3D.new()
	shadow.mesh=QuadMesh.new()
	shadow.mesh.size=Vector2(2,2)
	shadow.extra_cull_margin=1000.
	add_child(shadow)
	sun=preload("res://scripts/campaign/rain_in_reverse.gd").veil(shadow,preload("res://shaders/sidewalk_well.gdshader"),1)
	sun.set_shader_parameter("grain",preload("res://assets/fieldwork/old_zinc.png"))
	marks.resize(5)
	volume=BoxMesh.new()
	volume.size=Vector3(3.,4.6,3.)
	var ink=ShaderMaterial.new()
	ink.shader=preload("res://shaders/sidewalk_mist.gdshader")
	ink.render_priority=1
	volume.material=ink

# Several physics updates can share one render frame. Never build the
# whole line on a catch-up tick, even when joining a crossing in progress.
func fit_more(limit: int):
	if cast.size()>=limit or fitted_frame==Engine.get_process_frames(): return
	fitted_frame=Engine.get_process_frames()
	var i=cast.size()
	var skin=Tenant.new()
	skin.hide()
	add_child(skin)
	skin.build(i+NUMBER)
	var scale_x=.87+.08*((i*3+NUMBER)%4)
	skin.scale=Vector3(scale_x,.94+.059*((NUMBER+i*3)%5),scale_x)
	var extra
	if i==2:
		extra=Tenant.part(skin.torso,"cranium",Vector3(.174,.703,.014))
	var mist=MeshInstance3D.new()
	mist.mesh=volume
	mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	mist.set_meta("optical_only",true)
	mist.hide()
	add_child(mist)
	var parts=skin.find_children("*","GeometryInstance3D",true,false)
	cast.append({"body":skin,"parts":parts,"mist":mist,"form":i,"extra":extra,
		"at":null,"step":0.,"look":0.,"heard":false})

func carried(piece: Dictionary,t: float,gape: float,swipe: float):
	var body=piece.body
	var sway=sin(3.61*t+NUMBER)
	var hang=1.-swipe
	match piece.form:
		0: # Knock on the token with the back of one wrist.
			body.arms[0].upper.rotation.x-=hang*.55
			body.arms[0].lower.rotation.x-=hang*(1.84+.29*sway)
			body.arms[0].lower.rotation.z+=.38*hang
		1: # Shoulders pulled up as if the cuffs are tied behind its neck.
			for arm in body.arms:
				arm.upper.rotation.z+=arm.side*hang*(1.41+.14*sway)
				arm.lower.rotation.x+=hang*(1.13+.67*sway)
				arm.lower.rotation.z-=arm.side*hang*.46
			body.head.rotation.x+=.47*hang
		2: # A passenger keeps looking back over the other shoulder.
			body.head.position.x-=.071
			body.head.rotation.z+=.41
			piece.extra.position.y=.704+.051*sway+.076*gape
			piece.extra.rotation=Vector3(.04,-piece.look+.44*sway,-.99-.24*gape)
			Tenant.Cast.pose(piece.extra,.64+.19*sway-.27*gape,0.,.031,.43)
		3:
			body.torso.rotation.z+=.31+.12*sway
			body.head.rotation.z-=1.23+.47*sway
			body.arms[1].upper.rotation.z+=hang*(2.42+.24*sway)
		4:
			body.torso.rotation.x+=.45*hang
			body.head.rotation.x-=.73*hang
			body.head.rotation.y+=hang*.43
			for arm in body.arms:
				arm.upper.rotation.x+=hang*(1.17+.37*sway)
				arm.lower.rotation.z+=arm.side*hang*1.04

func past(t: float) -> bool:
	return previous<t and age>=t and age<t+.37

func present(c,row: Dictionary,dt: float,walk):
	var p=c.game.local_player
	if not is_instance_valid(p): return
	if not visible:
		age=row.t
		sun.set_shader_parameter("along",Vector2(-row.way.x,-row.way.z))
		show()
	age=clampf(age+dt,row.t,row.t+.12)
	var approach=1.-exp(-dt*19.)
	var nearest=-1
	var first=INF
	var visible_ends=0.
	resting=move_toward(resting,1. if p.peer_id in row.quiet else 0.,dt*2.5)
	# A narrow street can fit fewer people than we dressed. Unused
	# suits stay hidden, without a transform update or a footprint.
	for i in mini(cast.size(),row.line.size()):
		var mark=row.line[i]
		var piece=cast[i]
		if piece.at==null:
			piece.at=mark[0]
			piece.body.rotation.y=atan2(mark[1].x,mark[1].z)
		var t=age-walk.delay(i)
		# Only the entrance moves through the pavement. The whole figure
		# fades at its last footfall, leaving the mist on the same clock.
		var heave=1.-smoothstep(.12,.88,t)
		var leave=0. if mark[2]<0. else smoothstep(.0,walk.DISSOLVE,age-mark[2])
		var fade=smoothstep(.0,.3,leave)
		var body=piece.body
		body.visible=t>0. and fade<1.
		var mist=piece.mist
		mist.visible=leave>0. and leave<1.
		visible_ends=maxf(visible_ends,1.-leave)
		marks[i]=Vector4.ZERO
		if not body.visible and not mist.visible: continue
		var spot=piece.at.lerp(mark[0],approach)
		piece.step+=spot.distance_to(piece.at)*.58
		piece.at=spot
		if mist.visible:
			mist.global_position=spot+Vector3.UP*1.04*body.scale.y
			mist.set_instance_shader_parameter("dispersal",Vector2(leave,body.phase))
		if not body.visible: continue
		if fade>0.:
			for part in piece.parts: part.transparency=fade
		var offset=Ground.flat(p.global_position-spot)
		var distance=offset.length()
		if distance<first:
			first=distance
			nearest=i
		var right_here=1.-smoothstep(.93,3.17,distance)
		var swipe=right_here if p.peer_id not in row.quiet and p.peer_id not in row.taken else 0.
		var gape=.38*smoothstep(.51,.92,sin(t*4.))+right_here*.62
		var yaw=atan2(mark[1].x,mark[1].z)
		body.rotation.y=lerp_angle(body.rotation.y,yaw,approach)
		body.global_position=spot+Vector3.DOWN*(heave*2.47+.096)
		body.pose(t,.79*heave+.81*swipe,gape,piece.step)
		var roll=-1. if i%2 else 1.
		body.torso.rotation.x+=.61*heave+.094*sin(age*3.4+i)
		var turn=wrapf(atan2(offset.x,offset.z)-yaw,-PI,PI)
		if absf(turn)>1.84: turn=(signf(piece.look) if absf(piece.look)>.51 else roll)*2.54
		piece.look=lerpf(piece.look,turn*(1.-smoothstep(2.71,6.9,distance)),1.-exp(-dt*9.83))
		body.head.rotation.y+=piece.look
		body.head.rotation.z+=roll*(.72*heave+.44*right_here)
		body.head.rotation.x+=right_here*.32
		carried(piece,t,gape,swipe)
		if not piece.heard and distance<1.91 and leave==0.:
			piece.heard=true
			c.game.sound.spatial("lung_draw" if i%2 else "lung_teeth",body.head.global_position,-21.)
		marks[i]=Vector4(spot.x,spot.y,spot.z,smoothstep(.0,.42,t)*(1.-fade))
	sun.set_shader_parameter("lead",cast[0].at)
	sun.set_shader_parameter("bearers",marks)
	sun.set_shader_parameter("silent",resting)
	sun.set_shader_parameter("age",age)
	sun.set_shader_parameter("power",smoothstep(.0,.83,age)*visible_ends)
	if nearest>=0:
		var at=cast[nearest].at
		if past(.16): c.game.sound.spatial("lung_wash",at,-12.)
		if past(.78): c.game.sound.spatial("lung_drag",at+Vector3.UP*1.64,-13.)
		var beat=floori((age-.92)*2.26)
		if beat>foot:
			foot=beat
			c.game.sound.spatial(Ground.splash(beat+NUMBER),at,-17.)
	previous=age
