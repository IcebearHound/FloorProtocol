extends SceneTree
## Original packed neighbour -> campaign appearance -> finished Character_03
## with its imported Skin and idle clip. No district or save is loaded.
const Cast=preload("res://scripts/campaign/residential_cast.gd")
const Clerk=preload("res://scripts/campaign/window_clerk.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const MARK=Vector3(2.98372,.661,-78.20145)
const SKY=Vector3(.02690,0,9.21780)
const TILL=Vector3(4.541,2.084,-77.63)
const DETAIL="res://assets/cast_detail/03.res"
class Patron extends CharacterBody3D:
	var downed=false
	var captured=false
	var hidden=false
	var traversing=false
	var crouching=false
	var lit=false
	var local=false
	var pitch=0.
	var yaw=0.
	var lamp: SpotLight3D
	func effective_flashlight() -> bool: return lit

class Shop extends Node3D:
	var authority=true
	var players={}
	var rays=0
	var source=Vector3.ZERO
	func clear_line(at: Vector3,to: Vector3) -> bool:
		rays+=1; source=at
		var ray=PhysicsRayQueryParameters3D.create(at,to,9)
		return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

class Speech:
	var active=true
	var player=Clip.new()
	class Clip:
		var playing=true
		var t=0.
		func get_playback_position(): return t

class Slip extends Node3D:
	var print_time=-1.

var shop_sequence=preload("res://scripts/campaign/five_day_shop_sequence.gd").new()
var clerk=Clerk.new()
var props=Node3D.new()
var receipt=Slip.new()
var actor
var rig: Skeleton3D
var skin: MeshInstance3D
var map=Shop.new()
var view={"stage":"home","total_time":0.,"five_day":{"event":"D1-05","failed":false,"done":{}}}
var players={1:Patron.new(),4:Patron.new()}
var guest=CharacterBody3D.new()
var actors={"shop_customer":guest}
var w
var c
var customer={}
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if DisplayServer.get_name()!="headless" else ""
var checks=0
var failures=0

func _initialize():
	run.call_deferred()

func check(ok: bool,note: String):
	checks+=1
	if ok: return
	failures+=1
	if failures<10: printerr("FAIL ",note)

func setup():
	root.add_child(map)
	map.players=players
	map.position=Vector3(3000,0,0)
	map.set_meta("layout_revision",Space.REVISION)
	map.set_meta("v8_offsets",{"B05":SKY})
	map.add_child(props)
	actor=load(Cast.scene(3)).instantiate()
	map.add_child(actor)
	if actor.appearance!=Cast.SKINS[3]: actor.change_appearance(Cast.SKINS[3],false)
	actor.set_meta("resident_index",3); actor.set_meta("day4_shop_shift",PI)
	actor.position=MARK+SKY; actor.rotation.y=PI*.5
	rig=actor.skeleton
	actor.set_process(false)
	actor.animation.process_mode=Node.PROCESS_MODE_DISABLED
	actor.animation.play("motion/idle")
	skin=actor.model.find_children("*","MeshInstance3D",true,false)[0]
	if DisplayServer.get_name()=="headless":
		skin.mesh=load(DETAIL); skin.set_surface_override_material(0,null)
		actor.detailed_face=skin
	check(skin.mesh.resource_path==DETAIL and skin.get_node(skin.skeleton)==rig and skin.skin!=null,"production skin on resident 3")
	var area=Area3D.new()
	actor.add_child(area)
	area.position.y=1.65; area.collision_layer=0
	var counter=Area3D.new()
	map.add_child(counter)
	counter.position=actor.position+Vector3.UP*1.2
	for p in players.values(): map.add_child(p)
	players[1].position=MARK+SKY+Vector3(2.57,.02,0.)
	players[4].position=Vector3(6.36,.66,-75.92)+SKY
	map.add_child(guest)
	guest.position=shop_sequence.CUSTOMER+SKY
	props.add_child(receipt); receipt.hide()
	receipt.position=TILL+SKY; receipt.rotation.y=PI*.5
	c={"targets":{"neighbor_3":area,"shop":counter},"dialogue_audio":{"current":{},"current_voice":Speech.new()},"game":map,"public":view,"ORIGIN":map.position,"map":map,"paused":false,"failure":false}
	w={"actors":actors}
	c.five_day={"visitors":self}
	shop_sequence.setup(self)
	rig.skeleton_updated.connect(sample)

func step(dt=.02):
	view.total_time+=dt
	clerk.update(self,customer)
	actor.animation.seek(fposmod(view.total_time,.81),true)
	rig.advance(.02)
	await process_frame

const Origin=preload("res://scripts/campaign/five_day_speech_origin.gd")
const Lines=preload("res://scripts/dialogue/after_hours.gd")
const WHO={"voice_source":"node","source_key":"shop_staff"}
var lips=preload("res://scripts/dialogue/articulation.gd").new()

func speech():
	check(not Origin.resolve(c,WHO).available,"missing marker cannot borrow a nearby body")
	var stage=Node3D.new(); stage.name="Buildings"; map.add_child(stage)
	var room=Node3D.new(); room.name="SixTwelve"; stage.add_child(room)
	var pin=Marker3D.new(); pin.name="Shopkeeper"; room.add_child(pin)
	pin.position=MARK+SKY
	var src=Origin.resolve(c,WHO)
	var at=pin.global_position+Vector3.UP*1.4
	check(src.available and not src.remote and src.at==at and src.avatar==actor,"marker audio, real clerk lips")
	for line in Lines.TAKES["许店长"]:
		var clip=Lines.get_cut("许店长",line)
		lips.begin(clip,src.avatar)
		check(lips.current==skin and not lips.track.is_empty(),"facial curve "+clip.file)
		lips.follow(c.dialogue_audio.current_voice,src.avatar)
	view.five_day.event="D4-02"
	var other=Origin.resolve(c,WHO)
	check(other.at==at and other.avatar==null,"other days retain original origin")
	lips.follow(c.dialogue_audio.current_voice,other.avatar)
	check(lips.current==null and lips.track.is_empty(),"stop speaking when off shift")
	view.five_day.event="D1-05"

var garment=[]
var fingertips=[]
var sleeve=[]
var last_head=Vector3.ZERO
var watch=Transform3D()
var wrist=Vector3.ZERO
var max_bend=0.
var max_step=0.
var max_aim=0.
var space=1.
var samples=0

func index_skin():
	garment=skin.mesh.surface_get_arrays(0)
	var ids=garment[Mesh.ARRAY_BONES]
	var weight=garment[Mesh.ARRAY_WEIGHTS]
	var stride=ids.size()/garment[Mesh.ARRAY_VERTEX].size()
	var fore={}
	for i in garment[Mesh.ARRAY_VERTEX].size():
		var peak=i*stride
		for k in range(1,stride):
			if weight[i*stride+k]>weight[peak]: peak=i*stride+k
		var role=str(skin.skin.get_bind_name(ids[peak]))
		if "RightHand" in role: fingertips.append(i)
		elif "LeftForeArm" in role: fore[i]=true
	var mesh=garment[Mesh.ARRAY_INDEX]
	for i in range(0,mesh.size(),3):
		if fore.has(mesh[i]) or fore.has(mesh[i+1]) or fore.has(mesh[i+2]):
			sleeve.append([mesh[i],mesh[i+1],mesh[i+2]])

# The hanging fingers come to rest on the opposite sleeve. Measure the
# skinned vertices over the actual sleeve triangles in the shoulder frame.
func distances(shift):
	var chest=shift.pose(shift.bones.chest)
	var xf=Transform3D(actor.global_basis*Basis(Vector3.UP,shift.turn),chest.origin).affine_inverse()
	var transforms=[]
	for k in skin.skin.get_bind_count():
		var i=rig.find_bone(skin.skin.get_bind_name(k))
		transforms.append(xf*shift.pose(i)*skin.skin.get_bind_pose(k))
	var pts=garment[Mesh.ARRAY_VERTEX]
	var ids=garment[Mesh.ARRAY_BONES]
	var weight=garment[Mesh.ARRAY_WEIGHTS]
	var stride=ids.size()/pts.size()
	var surface=PackedVector3Array()
	var back=Transform3D(Basis(Vector3.UP,shift.turn),actor.to_local(chest.origin))
	for i in pts.size():
		var p=Vector3.ZERO
		for k in range(i*stride,(i+1)*stride):
			if weight[k]>0.: p+=weight[k]*(transforms[ids[k]]*pts[i])
		surface.append(p)
		# Mostrator's closest point to the original Shopkeeper marker.
		space=minf(space,.75289-(back*p).z)
	if shift.shade>.9:
		var finger=INF; var cuff=-INF
		for i in fingertips: finger=minf(finger,surface[i].y)
		for tri in sleeve:
			for i in tri: cuff=maxf(cuff,surface[i].y)
		return finger-cuff
	var gap=INF
	for t in sleeve:
		var a=surface[t[0]]; var b=surface[t[1]]; var d=surface[t[2]]
		var ab=Vector2(b.x-a.x,b.z-a.z); var ad=Vector2(d.x-a.x,d.z-a.z)
		var den=ab.cross(ad)
		if absf(den)<.0000001: continue
		for k in fingertips:
			var p=surface[k]
			var test=Vector2(p.x-a.x,p.z-a.z)
			var u=test.cross(ad)/den
			var v=ab.cross(test)/den
			if u>=0. and v>=0. and u+v<=1.:
				gap=minf(gap,p.y-a.y-(b.y-a.y)*u-(d.y-a.y)*v)
	return gap

func sample():
	var shift=clerk.shift
	if not is_instance_valid(shift) or not shift.active: return
	samples+=1
	var head=shift.pose(shift.bones.head)
	watch=Transform3D(head.basis.orthonormalized()*shift.rest.head.inverse(),head.origin)
	if last_head!=Vector3.ZERO:
		max_step=maxf(max_step,rad_to_deg(last_head.angle_to(watch.basis.z)))
	last_head=watch.basis.z
	wrist=shift.pose(shift.bones.right_hand).origin
	for side in ["left","right"]:
		var lower=shift.pose(shift.bones[side+"_forearm"])
		var hand=shift.pose(shift.bones[side+"_hand"])
		max_bend=maxf(max_bend,rad_to_deg(lower.basis.y.angle_to(hand.basis.y)))
	if measure:
		var gap=distances(shift)
		print("CLERK_SKIN ",key," sleeve mm=",snappedf(gap*1000,.01)," counter mm=",snappedf(space*1000,.1))
		if shift.shade>.9: check(gap>.15,"raised skin above left sleeve")
		else: check(gap>=-.001 and gap<.005,"relaxed fingers rest over original cuff "+key)
		measure=false

var key=""
var measure=false
func station():
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	var lamp=DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-27,56,0)
	lamp.light_energy=1.12
	map.add_child(lamp)
	var eye=Camera3D.new()
	map.add_child(eye)
	eye.position=MARK+SKY+Vector3(2.56,1.57,.82)
	eye.fov=22.
	eye.look_at(actor.global_position+Vector3(.04,1.395,0))
	eye.make_current()

func hold(tag: String,count: int,focus: String,point=Vector3.INF):
	key=tag
	for i in count:
		measure=i==count-1
		await step(1./60. if tag=="torch" else .02)
	check(clerk.shift.focus==focus and not measure,"observed current posed skin "+tag)
	if point!=Vector3.INF:
		var eye=watch*Vector3(0,.068,.096)
		var error=rad_to_deg(watch.basis.z.angle_to(point-eye))
		max_aim=maxf(max_aim,error)
		check(error<4.,"gaze to real target "+tag+" "+str(error))
	if not output.is_empty():
		if tag in ["sale","map"]:
			var text=shop_sequence.LINES[3][1] if tag=="sale" else "认得回去的路吧？这个拿着。"
			lips.begin(Lines.get_cut("许店长",text),Origin.resolve(c,WHO).avatar)
			c.dialogue_audio.current_voice.player.t=.62
			lips.follow(c.dialogue_audio.current_voice,actor)
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		lips.clear()
		check(image.save_webp(output.path_join("clerk-"+tag+".webp"),false,.95)==OK,tag)

# 79° world / 58° viewmodel. Project the authored Grip and Lens as in
# view_arms.overlay_to_world, without bringing a second viewport online.
func face_beam(p):
	var eye=p.global_position+Vector3.UP*1.64
	var toward=actor.global_position+Vector3.UP*1.46-eye
	var gaze=Basis.looking_at(toward)
	var grip=Vector3(.249,-.178,-.504)
	var torch=Basis.looking_at(Vector3(0,0,-7)-grip)
	var scale_xy=tan(deg_to_rad(79./2))/tan(deg_to_rad(58./2))
	var projection=Vector3(scale_xy,scale_xy,1.)
	var lens=(grip+torch*Vector3(0,.017794,-.1125)+Vector3.UP*.028)*projection
	p.lamp.global_transform=Transform3D(gaze*Basis.looking_at((-torch.z)*projection),eye+gaze*lens)
	p.yaw=atan2(-toward.x,-toward.z)
	p.pitch=atan2(toward.y,Vector2(toward.x,toward.z).length())

func cones():
	var p=players[1]; var other=players[4]
	p.local=true; p.lit=true
	p.lamp=SpotLight3D.new()
	p.add_child(p.lamp)
	p.lamp.spot_range=19.; p.lamp.spot_angle=38.
	face_beam(p)
	p.lamp.rotate_y(PI)
	for i in 4: await step()
	check(clerk.shift.shade==0. and map.rays==0,"turned lamp beats stale player yaw; no occlusion query")
	face_beam(p)
	p.lamp.hide()
	check(clerk.glare(map,p,actor)==0.,"stowed light")
	p.lamp.show()
	p.lamp.spot_range=1.
	check(clerk.glare(map,p,actor)==0.,"short throw")
	p.lamp.spot_range=19.; p.lamp.spot_angle=2.
	check(clerk.glare(map,p,actor)==0.,"off-axis beam outside narrow cone")
	p.lamp.spot_angle=38.
	var screen=StaticBody3D.new()
	var blocker=CollisionShape3D.new(); blocker.shape=BoxShape3D.new()
	blocker.shape.size=Vector3(.1,1.,1.6); screen.add_child(blocker)
	map.add_child(screen); screen.position=actor.position+Vector3(1.,1.55,0)
	await physics_frame
	check(clerk.glare(map,p,actor)==0.,"real geometry blocks both cheek and shirt")
	screen.free()
	await physics_frame
	check(clerk.glare(map,p,actor)>.99,"lens can reach the cashier")
	var home=other.position
	other.position=actor.position+Vector3(2.7,.02,.4)
	other.lit=true; other.yaw=-PI*.5
	p.lit=false
	for i in 2: await step()
	check(clerk.shift.peer==1 and clerk.shift.shade==0.,"lit teammate looking away cannot steal the answer")
	c.dialogue_audio.current={"source_key":"shop_staff","actor":1}
	other.crouching=true
	other.yaw=PI*.5; other.pitch=-1.2
	check(clerk.glare(map,other,actor)==0.,"remote beam on the floor")
	other.pitch=.21
	await step()
	check(clerk.shift.peer==1 and clerk.shift.shade>0. and is_equal_approx(map.source.y,other.global_position.y+1.04),"remote crouched beam reaches Xu without redirecting reply")
	other.position=home; other.crouching=false; other.lit=false
	c.dialogue_audio.current={}
	await step()
	p.lit=true
	for i in 9: await step()
	var raised=clerk.shift.shade
	p.lamp.rotate_y(PI)
	var before=map.rays
	await step()
	check(clerk.shift.shade<raised and raised-clerk.shift.shade<.06,"turning away eases the hand down")
	for i in 10: await step()
	check(clerk.shift.shade==0. and map.rays==before,"no light or rays from turned lens")
	face_beam(p)
	map.rays=0
	customer.shop_next_at=view.total_time+3.65

func run():
	setup()
	index_skin()
	station()
	var mark=actor.global_transform
	var eye=players[1].global_position+Vector3.UP*1.57
	await hold("checkout",3,"player",eye)
	speech()
	var folded=wrist
	check(clerk.shift.peer==1,"nearest active customer")
	players[1].lit=true
	customer={"phase":"trading","shop_line":0,"shop_next_at":view.total_time+3.65}
	await cones()
	await hold("torch",22,"player")
	check(wrist.y-folded.y>.22 and clerk.shift.shade>.9,"Xu shields his eyes at the tried lamp")
	var raised=clerk.shift.shade
	for i in 49: await step()
	var before=map.rays
	check(wrist.distance_to(folded)<.009 and clerk.shift.shade<.001,"hand down before the knock")
	customer.shop_line=1
	await hold("answer",37,"window",guest.global_position+Vector3.UP*1.6)
	check(clerk.shift.turn<-.32 and clerk.shift.look.x<-.9,"eyes and shoulders turn to pane")
	customer.shop_line=2
	await step()
	check(clerk.shift.focus=="window","question to visitor")
	customer.shop_line=3
	await step()
	check(clerk.shift.focus=="window","listening for answer")
	customer.shop_line=4
	receipt.print_time=view.total_time
	receipt.show()
	await hold("sale",40,"receipt",receipt.to_global(Vector3(0,.083,.013)))
	view.five_day.done.receipt=true
	await hold("return",34,"player",eye)
	customer.phase="window_shift"
	for i in 28:
		guest.position.x+=1.05/28.
		await step()
	check(clerk.shift.focus=="window","follow moving bag")
	customer.phase="leaving"
	var middle=guest.position
	for i in 45:
		guest.position=middle.lerp(Vector3(5,.04,-63.1)+Vector3.UP*.32,(i+1)/45.)
		await step()
	await hold("departure",10,"window",guest.global_position+Vector3.UP*1.6)
	var paused=watch
	c.paused=true
	guest.position+=Vector3(4,0,0)
	for i in 3: await step(0.)
	check(paused.is_equal_approx(watch),"paused pose remains fixed")
	c.paused=false
	customer.phase="departed"
	c.dialogue_audio.current={"source_key":"shop_staff","actor":4}
	await hold("map",35,"player",players[4].global_position+Vector3.UP*1.57)
	check(clerk.shift.peer==4,"address second patron rather than first lamp")
	c.dialogue_audio.current_voice.player.t=.23
	for i in 6: await step()
	check(clerk.shift.accent>.7,"small nod from actual audio cursor")
	c.dialogue_audio.current_voice.active=false
	players[4].hidden=true
	await step()
	check(clerk.shift.peer==1,"ignore hidden addressee")
	players[4].hidden=false
	players[4].crouching=true
	await hold("reply",34,"player",players[4].global_position+Vector3.UP*1.02)
	var other=players[4]
	players.erase(4)
	await step()
	check(clerk.shift.peer==1,"disconnect releases gaze")
	players[4]=other
	check(max_bend<36. and max_step<4.5,"bounded wrist and gaze velocity")
	check(space>.32,"all garment and finger surfaces behind counter")
	check(actor.global_transform==mark and c.targets.neighbor_3.collision_layer==0 and actor.animation.current_animation=="motion/idle","root, interaction and native idle remain untouched")
	check(map.rays==before,"no ray work after trial even if the lamp stays on")
	print("CLERK_BEAM shade@22=",snappedf(raised,.001)," trial rays=",before," dialogue rays=",map.rays-before)
	print("CLERK_RIG samples=",samples," max gaze error=",snappedf(max_aim,.01)," max bend=",snappedf(max_bend,.01)," max deg/20ms=",snappedf(max_step,.01))
	guest.hide()
	customer.phase="trading"; customer.shop_line=2
	view.total_time=.2
	await step()
	check(clerk.shift.focus=="player" and clerk.shift.shade==0.,"rewind with no visible visitor")
	guest.show()
	await step()
	check(clerk.shift.focus=="window","live visitor after reload")
	c.game.authority=false
	customer.phase="departed"
	var previous=watch
	await step(.1)
	check(rad_to_deg(watch.basis.z.angle_to(previous.basis.z))<17.1,"remote 10 Hz sample does not teleport gaze")
	c.game.authority=true
	view.five_day.event="D4-02"
	await step()
	check(not is_instance_valid(clerk.shift) and actor.global_transform==mark,"ordinary shop shift released")
	view.five_day.event="D1-05"
	await step()
	players[1].downed=true; other.traversing=true
	await step()
	check(not is_instance_valid(clerk.shift),"no eligible interior players")
	players[1].downed=false
	var original=players[1].position
	players[1].position=guest.position
	await step()
	check(not is_instance_valid(clerk.shift),"outside the store")
	players[1].position=original
	await step()
	check(is_instance_valid(clerk.shift),"return to shop")
	actor.hide()
	await step()
	check(not is_instance_valid(clerk.shift) and not actor.visible and Origin.resolve(c,WHO).avatar==null,"do not reveal a hidden neighbour")
	actor.show()
	await step()
	var old=clerk.shift
	props.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_valid(old),"deliveries teardown detaches from surviving avatar")
	map.free()
	print("WINDOW_CLERK checks=",checks," failed=",failures)
	quit(1 if failures else 0)
