extends Node3D
## A portable slat screen. One visual row per fold; server-side work still
## owns each site, so a partial pull never spends a kit or adds collision.
const Paper=preload("res://scripts/campaign/prop_surface.gd")
const Timber=preload("res://shaders/ash_slats.gdshader")
const RAIL=Color("323936")
const BRASS=Color("ad8750")
const STEEL=Color("969489")
const ENAMEL=Color("e49435")
const BLACK=Color("1c201f")
var rows=[]
var height=0.
var step=0.
var handle: MeshInstance3D
var last=-1.
var secured=false
const Sound=preload("res://scripts/world_interaction_audio.gd")
# The heavy sample lasts .47 s at this pitch. Leave its tail intact
# between blows: the source pool rejects a cue over its own voice.
const REPLIES=[.56,1.18,2.08]
var seated_at=-1.
var replies=0

static func rails(width: float) -> Array:
	var marks=[]
	var span=width*1000.-minf(225.,width*400.)
	var count=maxi(1,ceili(span/1270.))
	for i in count+1: marks.append(lerpf(-.5*span,.5*span,float(i)/count))
	return marks

static func clip_set(width: float,rise: float) -> ArrayMesh:
	var s=Paper.new()
	for x in rails(width):
		s.strip(Vector2(x,-rise),Vector2(x,rise),43,34,39,RAIL)
		s.strip(Vector2(x-15,-rise),Vector2(x-15,rise),3,39,40,STEEL)
		for y in [-rise*.61,rise*.61]:
			s.disc(Vector2(x,y),11,39,41,BLACK,10)
			s.disc(Vector2(x,y),8,41,47,BRASS,6)
			s.strip(Vector2(x-5,y+2),Vector2(x+5,y-2),2,47,48,BLACK)
	return s.finish()

static func grip_mesh() -> ArrayMesh:
	var s=Paper.new()
	s.strip(Vector2(-144,0),Vector2(144,0),70,37,46,RAIL)
	for x in [-109,109]:
		s.disc(Vector2(x,0),25,46,52,BLACK,16)
		s.disc(Vector2(x,0),16,52,111,BRASS,12)
		s.disc(Vector2(x,0),10,111,114,STEEL,8)
	s.strip(Vector2(-110,0),Vector2(110,0),27,85,111,ENAMEL)
	for x in range(-75,76,10):
		s.strip(Vector2(x-2,-13),Vector2(x+2,13),4,111,113,RAIL)
	return s.finish()

func setup(bounds: AABB,inward: Vector3,number: int):
	position=bounds.get_center()+inward*.091
	rotation.y=atan2(inward.x,inward.z)
	var width=(bounds.size.x if absf(inward.z)>.5 else bounds.size.z)+.015
	height=bounds.size.y
	var count=maxi(3,ceili(height/.242))
	step=height/count
	var trim=clip_set(width,step*497.)
	var size=Vector3(width,step-.008,.072)
	for n in count:
		var row=Node3D.new()
		add_child(row)
		rows.append(row)
		var slat=MeshInstance3D.new()
		var box=BoxMesh.new()
		box.size=size
		var grain=ShaderMaterial.new()
		grain.shader=Timber
		grain.set_shader_parameter("cut",float(23*number+n))
		grain.set_shader_parameter("half_board",Vector2(size.x,size.y)*.5)
		box.material=grain
		slat.mesh=box
		row.add_child(slat)
		var solid=StaticBody3D.new()
		solid.collision_layer=0
		solid.set_meta("sealed_slat",true)
		row.add_child(solid)
		var body=CollisionShape3D.new()
		body.shape=BoxShape3D.new()
		body.shape.size=size
		solid.add_child(body)
		var clips=MeshInstance3D.new()
		clips.mesh=trim
		clips.rotation.x=PI/2
		row.add_child(clips)
		row.hide()
	handle=MeshInstance3D.new()
	handle.mesh=grip_mesh()
	handle.rotation.x=PI/2
	add_child(handle)
	handle.hide()

func draw_to(fraction: float,done: bool):
	if last==fraction and done==secured: return
	last=fraction
	var reveal=1. if done else smoothstep(.085,.825,fraction)
	var down=height*reveal
	for i in rows.size():
		var row=rows[i]
		var rest=(float(i)+.5)*step
		var fill=clampf((down-i*step)/step,0.,1.)
		if done!=secured: row.get_child(1).collision_layer=1 if done else 0
		row.visible=fill>.001
		if not row.visible: continue
		# Unfold the leading board around its upper hinge.
		var angle=acos(fill)
		row.rotation.x=-angle
		row.position=Vector3(0,height*.5-rest+step*.5*(1.-fill),step*.5*sin(angle))
	handle.visible=down>.065
	handle.position.y=minf(height*.5-step*.5,height*.5-down+step*.5)
	handle.position.z=step*.65*sin(PI*fmod(down/step,1.))
	secured=done

func present(c,fraction: float,done: bool,closed: int):
	var now=float(c.public.total_time)
	var active=c.public.five_day.event=="D4-02" and not c.failure
	if active and last>=0. and not secured:
		if last<.14 and fraction>=.14 and not done: Sound.play(c,self,"slat_unroll")
		if done and last>0.:
			Sound.play(c,self,"slat_catch")
			# After the first and final pane three quieter taps come back
			# from the other side. Never replay on restoring a sealed room.
			if closed in [1,8]:
				seated_at=now
				replies=0
	draw_to(fraction,done)
	if seated_at<0.: return
	if not active or not done or now<seated_at or now-seated_at>REPLIES.back()+.45:
		seated_at=-1.
		rattle(0.)
		return
	if c.paused: return
	var age=now-seated_at
	if replies<REPLIES.size() and age>=REPLIES[replies]:
		Sound.play(c,self,"slat_reply")
		replies+=1
	if replies>0:
		var dt=age-REPLIES[replies-1]
		rattle(.024*sin(dt*60.)*exp(-dt*17.))

func rattle(offset: float):
	# Move just the board and its clips. The newly secured collider stays put.
	var row=rows[rows.size()/2]
	row.get_child(0).position.z=offset
	row.get_child(2).position.z=offset
