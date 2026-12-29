extends SceneTree
## Quick deterministic checks + optional offscreen render of all three moving sets.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Passage=preload("res://scripts/campaign/lost_passage.gd")
const STEP=1./60.
var checks=0
var failures=0

class Quiet:
	extends RefCounted
	func hold_breath(_amount): pass
	func effect(_cue,_gain,_pitch): pass

func _initialize():
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("LOST_FAIL "+label)

func drive(row: Dictionary,axis: Vector2,frames: int,pitch: float=0.):
	for i in frames:
		Path.advance(row,axis,Vector2(0.,pitch),true,STEP)

func geometry():
	for k in [Path.STAIR,Path.ROAD,Path.LADDER]:
		for sign_y in [-1.,1.]:
			var long=Path.begin(7,1,k,"test",sign_y<0.)
			drive(long,Vector2(0,sign_y),60*300,-sign_y)
			check(long.out<0. and absf(long.at)>Path.PERIOD[k]*50,"no forward or backward timeout %d %s"%[k,sign_y])
			check(is_equal_approx(absf(long.at),Path.SPEED[k]*300.),"metres over five minutes")
			Path.guide(long,16,1.1)
			Path.guide(long,0,.01)
			Path.guide(long,9,.77)
			check(long.out<0. and long.light<.5,"broken light")
			Path.guide(long,12,.98)
			check(long.out<0.,"one steady beam")
			Path.guide(long,12,.72)
			Path.finish(long,"back")
			check(long.ending=="beam","single resolution")
	var stairs=Path.begin(8,2,Path.STAIR,"D1-05",true)
	drive(stairs,Vector2.UP,180)
	check(stairs.seen,"second flight")
	drive(stairs,Vector2.DOWN,84)
	check(stairs.answer>0. and stairs.out<0.,"count treads, not landing")
	drive(stairs,Vector2.DOWN,48)
	check(stairs.ending=="alone","down seven real treads")
	check(absf(Path.treads(-.001))<.01 and absf(Path.treads(Path.FLIGHT)-8.)<.01,"step continuity")
	var road=Path.begin(8,3,Path.ROAD,"D3-03",true)
	drive(road,Vector2.UP,114)
	drive(road,Vector2.RIGHT,63)
	drive(road,Vector2.ZERO,121)
	check(not road.seen and road.out<0.,"first stop")
	drive(road,Vector2.UP,140)
	check(Path.shelter(road.at) and road.at<9.,"windbreak")
	drive(road,Vector2.LEFT,38)
	drive(road,Vector2.UP,220)
	drive(road,Vector2.RIGHT,58)
	drive(road,Vector2.ZERO,60)
	check(road.seen and road.answer>.2 and road.out<0.,"wait inside second shelter")
	drive(road,Vector2.RIGHT,1)
	check(road.answer==0.,"pushing into panel is not waiting")
	drive(road,Vector2.ZERO,99)
	var by_stop=road.at
	drive(road,Vector2.UP,142)
	check(by_stop==road.at,"bus cannot be reset by straying into traffic")
	check(road.ending=="alone","night bus")
	for up in [true,false]:
		var rail=Path.begin(12,4,Path.LADDER,"test",up)
		var sign_y=-1. if up else 1.
		drive(rail,Vector2(0,sign_y),250,sign_y)
		check(rail.seen and rail.answer==0.,"must stop even while looking back")
		drive(rail,Vector2.ZERO,90,-sign_y)
		check(rail.out<0.,"look behind, not ahead")
		drive(rail,Vector2.ZERO,42,sign_y)
		Path.advance(rail,Vector2.ZERO,Vector2(0,sign_y),false,STEP)
		check(rail.answer==0.,"stale controls")
		drive(rail,Vector2.ZERO,72,sign_y)
		check(rail.ending=="alone","opposite ladder ends")

func render(kind: int,shots: Array,folder: String):
	var c={"game":{"authority":true,"head_bob":true,"sound":Quiet.new()}}
	var stage=Passage.new()
	root.add_child(stage)
	stage.install(kind,72.)
	var row=Path.begin(1,1,kind,"test",true)
	for shot in shots:
		if kind==Path.LADDER: row.up=shot[1]>=0.
		row.at=shot[1]; row.peak=Path.treads(row.at); row.t=4.+absf(row.at)*.2
		row.seen=absf(row.at)>[5.,13.9,4.4][kind]
		row.side=shot[4]; row.answer=shot[5]; row.out=shot[6]
		if row.out>=0.: row.ending="alone"
		stage.play(c,row,row,Vector2(shot[2],shot[3]),STEP)
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(folder.path_join(shot[0]+".png"))==OK,"write "+shot[0])
	stage.queue_free()
	await process_frame

func run():
	geometry()
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()!="headless" and not folder.is_empty():
		await render(Path.STAIR,[
			["first",1.,0.,.31,0.,0.,-1.],["stairs",7.61,0.,.31,0.,0.,-1.],
			["late",13.1,0.,.31,0.,0.,-1.],["back",12.1,PI,-.4,0.,.62,-1.]],folder)
		await render(Path.ROAD,[
			["street",14.3,0.,-.02,0.,0.,-1.],["stop",17.,-.87,.03,1.45,0.,-1.],
			["inside",20.,-.85,-.09,3.05,.16,-1.],["bus",20.,.65,0.,3.15,.66,-1.],
			["people",20.,1.57,-.02,3.22,1.,.29]],folder)
		await render(Path.LADDER,[
			["ladder",.81,0.,.58,0.,0.,-1.],["grip",5.1,0.,0.,0.,0.,-1.],
			["below",6.4,0.,-1.21,0.,0.,-1.],["above",-6.4,0.,1.21,0.,0.,-1.]],folder)
	print("LOST_END checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
