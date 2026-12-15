extends Node3D
## A portable slat screen. One visual row per fold; server-side work still
## owns each site, so a partial pull never spends a kit or adds collision.
const Paper=preload("res://scripts/campaign/prop_surface.gd")
const Timber=preload("res://shaders/ash_slats.gdshader")
const Ash=preload("res://assets/fieldwork/ash.png")
const Metal=preload("res://shaders/painted_fittings.gdshader")
const Enamel=preload("res://assets/fieldwork/enamel.png")
const RAIL=Color("323936")
const BRASS=Color("ad8750")
const STEEL=Color("969489")
const ENAMEL=Color("e49435")
const BLACK=Color("1c201f")
var rows=[]
var plank_width=0.
var height=0.
var step=0.
var handle: MeshInstance3D
var sight=Vector3.ZERO
var last=-1.
var secured=false
const Sound=preload("res://scripts/world_interaction_audio.gd")
# The heavy sample lasts .47 s at this pitch. Leave its tail intact
# between blows: the source pool rejects a cue over its own voice.
const REPLIES=[.56,1.18,2.08]
var seated_at=-1.
var replies=0
var witness=false
var prints=[]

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

# The north screen has one inspection port. Its side walls, lips and the
# four corresponding solids are cut from the same local measurements.
const SLOT=Vector2(.34,.092)
func inspection_rim() -> ArrayMesh:
	var s=Paper.new()
	var x=SLOT.x*500.
	var y=SLOT.y*500.
	for side in [-1,1]:
		var edge=side*(y+10)
		s.strip(Vector2(-x-21,edge),Vector2(x+21,edge),20,35,42,RAIL)
		s.strip(Vector2(-x,edge-side*8),Vector2(x,edge-side*8),4,42,43,BRASS)
		s.strip(Vector2(side*(x+10),-y),Vector2(side*(x+10),y),20,35,42,RAIL)
		for corner in [-1,1]:
			var pt=Vector2(corner*(x+10),edge)
			s.disc(pt,6,42,45,BRASS,10)
			s.strip(pt-Vector2(3,1),pt+Vector2(3,1),2,45,46,BLACK)
	return s.finish()

func surface_hardware() -> ShaderMaterial:
	var fitting=ShaderMaterial.new()
	fitting.shader=Metal
	fitting.set_shader_parameter("enamel",Enamel)
	return fitting

func board_part(timber: Node3D,solid: StaticBody3D,cut: int,size: Vector3,at=Vector3.ZERO):
	var slat=MeshInstance3D.new()
	var box=BoxMesh.new()
	box.size=size
	var grain=ShaderMaterial.new()
	grain.shader=Timber
	# Pick a different part of the scan per fold. The four pieces of the
	# port share one continuous grain, even while the shutter is folding.
	var dx=(.91 if cut%2==0 else -.91)/maxf(2.24,plank_width)
	var start=Vector2(.5,.14+.72*fmod(cut*.381966,1.))
	var scale_uv=Vector2(dx,-.73)
	var origin=start+Vector2(at.x,at.y)*scale_uv
	grain.set_shader_parameter("ash",Ash)
	grain.set_shader_parameter("mapping",Vector4(dx,scale_uv.y,origin.x,origin.y))
	grain.set_shader_parameter("cut",float(cut))
	grain.set_shader_parameter("half_board",Vector2(size.x,size.y)*.5)
	box.material=grain
	slat.mesh=box
	slat.position=at
	timber.add_child(slat)
	var body=CollisionShape3D.new()
	body.shape=BoxShape3D.new()
	body.shape.size=size
	body.position=at
	solid.add_child(body)

func setup(bounds: AABB,inward: Vector3,number: int,inspection=false):
	position=bounds.get_center()+inward*.091
	rotation.y=atan2(inward.x,inward.z)
	var width=(bounds.size.x if absf(inward.z)>.5 else bounds.size.z)+.015
	height=bounds.size.y
	var count=maxi(3,ceili(height/.242))
	step=height/count
	plank_width=width
	var finish=surface_hardware()
	var trim=clip_set(width,step*497.)
	trim.surface_set_material(0,finish)
	var size=Vector3(width,step-.008,.072)
	for n in count:
		var row=Node3D.new()
		add_child(row)
		rows.append(row)
		var timber=Node3D.new()
		row.add_child(timber)
		var solid=StaticBody3D.new()
		solid.collision_layer=0
		solid.set_meta("sealed_slat",true)
		row.add_child(solid)
		var cut=23*number+n
		if inspection and n==count/2:
			var marks=rails(width)
			var offset=-.0005*(marks[marks.size()/2]+marks[marks.size()/2-1])
			sight=position+basis*Vector3(offset,height*.5-(n+.5)*step,0)
			for side in [-1,1]:
				var span=(width-SLOT.x)*.5-side*offset
				var lip=(size.y-SLOT.y)*.5
				board_part(timber,solid,cut,Vector3(span,size.y,size.z),Vector3(side*(width-span)*.5,0,0))
				board_part(timber,solid,cut,Vector3(SLOT.x,lip,size.z),Vector3(offset,side*(size.y-lip)*.5,0))
			var rim=MeshInstance3D.new()
			rim.mesh=inspection_rim()
			rim.mesh.surface_set_material(0,finish)
			rim.rotation.x=PI/2
			rim.position.x=offset
			timber.add_child(rim)
		else:
			board_part(timber,solid,cut,size)
		var clips=MeshInstance3D.new()
		clips.mesh=trim
		clips.rotation.x=PI/2
		row.add_child(clips)
		row.hide()
	handle=MeshInstance3D.new()
	handle.mesh=grip_mesh()
	handle.mesh.surface_set_material(0,finish)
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
			# The porch window uses the same taps as the first and last
			# pane, never a second set if the two coincide.
			if witness or closed in [1,8]:
				seated_at=now
				replies=0
	draw_to(fraction,done)
	if witness and (not active or not done):
		clear_prints()
	if seated_at<0.:
		if witness and active and done: show_prints(4)
		return
	if not active or not done or now<seated_at or now-seated_at>REPLIES.back()+.45:
		seated_at=-1.
		rattle(0.)
		return
	if c.paused: return
	var age=now-seated_at
	if replies<REPLIES.size() and age>=REPLIES[replies]:
		Sound.play(c,self,"slat_reply")
		replies+=1
		if witness: show_prints(replies)
	if replies>0:
		var dt=age-REPLIES[replies-1]
		rattle(.024*sin(dt*60.)*exp(-dt*17.))

func show_prints(count: int):
	while prints.size()<count:
		var mark=preload("res://scripts/campaign/fourth_print.gd").new()
		mark.place(self,prints.size())
		prints.append(mark)

func clear_prints():
	for mark in prints:
		mark.hide()
		mark.queue_free()
	prints.clear()

func rattle(offset: float):
	# Move just the board and its clips. The newly secured collider stays put.
	var row=rows[rows.size()/2]
	row.get_child(0).position.z=offset
	row.get_child(2).position.z=offset
