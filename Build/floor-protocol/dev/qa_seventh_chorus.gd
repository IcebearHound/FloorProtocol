extends SceneTree
## Small first-person optical test. The full stair, actor and E key are
## exercised by qa_seventh_hall. Add --photos to compare both renderers.
const Stage=preload("res://scripts/campaign/seventh_stage.gd")
const Feast=preload("res://scripts/campaign/return_feast.gd")
const Gallery=preload("res://scripts/campaign/return_gallery.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
const STEP=1./60.
const START=Vector3(0.,0.,-.94)
const ALTAR=Vector3(.0,0.,-7.75)
class Sounds:
	var samples={"feast_porcelain":true,"feast_reply":true}
	var calls=[]
	func spatial(key,where,volume): calls.append([key,where,volume])
	func count(key): return calls.filter(func(row):return row[0]==key).size()

class Sight:
	var sound=Sounds.new()
	var clear=false
	func clear_line(_a,_b): return clear

var game=Sight.new()
var eye=Camera3D.new()
var stage: Stage
var row={}
var failures=0
var checks=0
var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func _initialize(): call_deferred("run")

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("CHORUS: "+what)

func photo(key: String):
	if not "--photos" in OS.get_cmdline_user_args(): return
	for i in 3: await process_frame
	RenderingServer.force_draw(false)
	var image=root.get_texture().get_image()
	check(image.save_png(out.path_join(key+".png"))==OK,"photo "+key)

func run():
	root.unfocusable=true
	if out.is_empty(): out=OS.get_user_data_dir()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b4b7b9")
	env.ambient_light_energy=.2
	eye.environment=env
	eye.fov=74.
	root.add_child(eye)
	eye.current=true
	for night in [2,3,4]:
		await landing(night)
		open(night,"8723")
		match night:
			2: await wedding()
			3: await funeral()
			4: await theatre()
		stage.free()
	open(4,"8724")
	await theatre()
	stage.free()
	print("SEVENTH_CHORUS checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)

func landing(night: int):
	var wall=Feast.new()
	wall.night=night
	root.add_child(wall)
	var gallery=Gallery.new()
	gallery.install(wall)
	while not wall.pending.is_empty(): wall.pending.pop_front().call()
	var door=gallery.hall
	eye.global_position=door.to_global(Vector3(.16,1.51,1.43))
	eye.look_at(door.to_global(Vector3(0.,1.32,0.)))
	game.clear=false
	for i in 20: gallery.watch(self,eye,STEP)
	check(is_zero_approx(gallery.elapsed),"through-wall glance ignored")
	game.clear=true
	for i in 90: gallery.watch(self,eye,STEP)
	if night==2:
		# From one step short of the landing the procession takes 4.8 s.
		for i in 210:
			if gallery.sealed: break
			gallery.watch(self,eye,STEP)
		check(gallery.sealed and gallery.knocks==3,"closed without waiting on either ring")
		for i in 23: gallery.watch(self,eye,STEP)
		check(gallery.scene.get_shader_parameter("knock").x>.72,"first knocker lifts")
	if night==3: check(absf(gallery.streamers[0].rotation.x)>.045,"paper lifts at the white gate")
	if night==4: check(gallery.scene.get_shader_parameter("pull")>.33,"hands at the stair")
	await photo(str(night)+"-landing")
	for i in 125: gallery.watch(self,eye,STEP)
	if night==2: check(gallery.answered==2 and game.sound.count("locker_tap")==2,"both strikes are one-shots")
	wall.free()

func open(night: int,code: String):
	game.sound=Sounds.new()
	stage=Stage.new()
	root.add_child(stage)
	stage.position=Rite.ORIGIN
	stage.fit(night,{"codes":{"order":code,"repair":code}},game.sound)
	while not stage.pending.is_empty(): stage.assemble(false)
	check(stage.builders.is_empty() and not stage.visible,"finished offstage")
	check(stage.find_children("*","CollisionObject3D",true,false).is_empty(),"purely optical")
	row={"beat":Rite.ARRIVED,"at":1.}
	advance(START,Vector3(0.,1.31,-10.),67)

func advance(at: Vector3,target: Vector3,frames: int,torch=false):
	eye.global_position=stage.to_global(at+Vector3.UP*1.63)
	eye.look_at(stage.to_global(target))
	var before=row.duplicate(true)
	for i in frames:
		stage.play(row,at,STEP,torch)
		stage.show()
	check(row==before,"the reply did not write to the visit")

func beat(value: int):
	row.beat=value
	row.at+=2.

func wedding():
	var lights=stage.lanterns
	var lamp=lights.lamps[0]
	check(lights.lamps.size()==6 and lamp.lid>.51,"the pair over the entrance sees the visitor")
	await photo("2-entry")
	var low=lamp.bulb.position
	advance(START,low,24,true)
	check(lamp.lid<.02 and lamp.bulb.position.y>low.y+.5,"the aimed lamp folds its eye and pulls up")
	check(lights.lamps[1].shy<=0. and game.sound.count("lung_shutter")==1,"no blanket flash response")
	await photo("2-beam")
	advance(START,low,110,true)
	check(lamp.shy>1. and game.sound.count("lung_shutter")==1,"steady light keeps the same eye shut")
	advance(START,low,125)
	check(lamp.lid>.51,"reopens after the light passes")
	advance(Vector3(0.,0.,-4.03),Vector3(0.,1.46,-9.8),62)
	check(eye.is_position_in_frustum(lights.lamps[2].bulb.global_position),"second pair swings into view")
	await photo("2-aisle")
	advance(Rite.CUSHION,Vector3(0.,1.37,-10.),62)
	check(lights.lamps.all(func(n):return n.woke),"all three pairs have taken a turn")
	beat(Rite.ANSWER)
	advance(Rite.CUSHION,Vector3(0.,1.28,-10.),61)
	check(lights.bays.back().lean>.57 and lights.bays.front().lean<.21,"bow runs from altar to threshold")
	for lamp_row in lights.lamps:
		var top=lamp_row.bulb.transform*(Vector3.UP*.282)
		check((lamp_row.cord.transform*Vector3.DOWN).distance_to(top)<.002,"braid meets lantern cap")
	await photo("2-bow")
	beat(Rite.CLAIM)
	advance(Rite.CUSHION,Rite.THREAD,42)
	check(stage.knot.visible and not stage.held.visible,"the gift stays on the rail")
	beat(Rite.RELEASED)
	advance(Rite.CUSHION,Vector3(0.,1.45,-10.),37)
	check(lights.bays.back().wash>.95 and lights.bays.front().wash<.01,"white travels toward the exit")
	await photo("2-turn")
	advance(Rite.CUSHION,Vector3(0.,1.28,-10.),72)
	check(lights.grief.visible and not lights.joy.visible and stage.held.visible,"white shrine, red gift")
	check(lights.sashes.all(func(s):return s[0].text==s[1]),"tomorrow's instructions on the reverse")
	check(lights.bays.all(func(b):return b.wash==1.) and lights.lamps.all(func(b):return b.lid<.01),"the room has let go")
	await photo("2-white")
	var heard=game.sound.calls.size()
	stage.hide()
	beat(Rite.RELEASED)
	advance(START,Vector3(0.,1.2,-10.),45)
	check(game.sound.calls.size()==heard and lights.grief.visible,"a returning helper does not replay the wedding")

func funeral():
	var wake=stage.procession
	check(wake.pairs.size()==6 and wake.coins.instance_count==31,"six escorts, two stationary guards")
	var guest=wake.pairs[0]
	var head=guest.home+Vector3.UP*1.62
	advance(ALTAR,head,56)
	check(guest.body.position.is_equal_approx(guest.home),"staring holds a paper body against the wall")
	advance(ALTAR,Rite.RICE,41)
	var midway=guest.body.position
	check(absf(midway.x)<2.35 and guest.step<1.,"the unseen figure steps in")
	advance(ALTAR,midway+Vector3.UP*1.63,40)
	check(guest.body.position.is_equal_approx(midway),"turning back interrupts a step")
	await photo("3-turn")
	row.cold=true
	beat(Rite.ARRIVED)
	advance(ALTAR,Vector3(-.66,1.47,-9.35),26)
	check(wake.gust>1. and wake.lift[29]>.79 and stage.pair.visible,"the cold bowl scatters the paper and leaves the hot pair")
	await photo("3-cold")
	beat(Rite.ANSWER)
	advance(ALTAR,Rite.RICE,45)
	advance(ALTAR,Vector3(.0,1.25,-.15),47)
	check(stage.held.visible and wake.lift[6]>.91 and wake.lift[29]>.91,"the airborne paper leads the way back")
	await photo("3-aisle")
	advance(Vector3(.11,0.,-3.44),Rite.TRAY,21)
	beat(Rite.RELEASED)
	advance(Vector3(.11,0.,-3.44),Rite.TRAY,44)
	check(wake.lift.count(0.)==wake.COUNT and stage.pair.visible and not stage.held.visible,"placing the pair settles the money")
	await photo("3-seat")

func theatre():
	var wings=stage.wings
	var sign_label="right" if stage.mark>0. else "left"
	check(wings.strips.size()==4 and wings.pull==0. and wings.shadows.visible_instance_count==0,"no premature strings or shadows over the stencil")
	if stage.mark>0.: await photo("4-entry")
	beat(Rite.ANSWER)
	advance(Rite.LIGHT,Vector3(.0,1.53,-10.),65)
	check(wings.company.z>8.4 and wings.pull>.68 and not stage.screen.get_shader_parameter("locked"),"the cast comes alongside the moving silhouette")
	await photo("4-align-"+sign_label)
	var mark=Rite.LIGHT+Vector3.RIGHT*stage.mark
	beat(Rite.CLAIM)
	advance(mark,Vector3(stage.mark*.6,1.56,-10.),68)
	check(wings.bow>.97 and stage.cord.visible and stage.screen.get_shader_parameter("shadow_x")==stage.mark,"the entire company holds the bow "+sign_label)
	await photo("4-locked-"+sign_label)
	var cut=Vector3(0.,0.,-8.58)
	advance(cut,Rite.CORD,29)
	if stage.mark>0.: await photo("4-cut")
	beat(Rite.RELEASED)
	advance(cut,Rite.CORD,13)
	check(stage.cord.position.y>1.92 and stage.cord.visible,"severed knot recoils before it vanishes")
	advance(cut,Rite.CORD,47)
	check(not wings.sent and wings.company.z>8.7,"looking at the cut keeps the cast waiting")
	advance(cut,Vector3(0.,1.47,-.2),57)
	check(not stage.cord.visible and stage.cast.visible and wings.company.z<6.36 and wings.shadows.visible_instance_count==6,"the shadows turn home")
	if stage.mark>0.: await photo("4-run")
	advance(Vector3(0.,0.,-5.41),Vector3(.0,.68,-.2),37)
	if stage.mark>0.: await photo("4-floor")
	advance(Vector3(0.,0.,-1.71),Vector3(.0,1.3,-.2),70)
	check(wings.company.z<0. and game.sound.count("door_knock")==1,"last shadow strikes the real door once")
	advance(cut,Vector3(0.,1.47,-.2),45)
	check(wings.company.z<0. and game.sound.count("door_knock")==1,"backtracking does not summon them again")
	stage.hide()
	beat(Rite.RELEASED)
	advance(START,Vector3(0.,1.2,-10.),1)
	check(wings.shadows.visible_instance_count==0 and wings.company.z<0. and game.sound.count("door_knock")==1,"no second exit when coming back to help")
