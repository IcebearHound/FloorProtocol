extends SceneTree
## Standalone --road-photos uses the same poses as the rendered passage suite
## without starting a campaign, creating a save or running the other routes.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Passage=preload("res://scripts/campaign/lost_passage.gd")
const STEP=1./60.
const STATION=Path.BLOCK+Path.STOP
const ROAD_SHOTS=[
	["arrival",0.,0.,-.02,0.,0.,-1.],
	["raised",Path.STOP-6.,-.30,.36,0.,0.,-1.],
	["approach",Path.STOP-3.,-.82,.025,.9,0.,-1.],
	["bend",Path.BLOCK-6.,0.,-.035,0.,0.,-1.],
	["return",Path.BLOCK,0.,-.02,0.,0.,-1.],
	["street",STATION-5.7,0.,-.02,0.,0.,-1.],
	["stop",STATION-3.,-.87,.03,1.45,0.,-1.],
	["inside",STATION,-.85,-.09,3.05,.16,-1.],
	["bus",STATION,.65,0.,3.15,.69,-1.],
	["people",STATION,1.57,-.02,3.22,1.,.29]]

class Quiet:
	extends RefCounted
	var audible=0
	func hold_breath(_amount): pass
	func effect(_cue,_gain,_pitch): pass
	func spatial(_cue,_at,_gain): audible+=1

func _initialize():
	root.unfocusable=true
	run.call_deferred()

func photograph(stage,c,row: Dictionary,shot: Array,folder: String) -> Error:
	if row.kind==Path.LADDER: row.up=shot[1]>=0.
	row.at=shot[1]; row.peak=Path.treads(row.at); row.t=4.+absf(row.at)/Path.SPEED[row.kind] if row.kind==Path.ROAD else 4.+absf(row.at)*.2
	row.seen=absf(row.at)>=[5.,Path.BLOCK-.1,4.4][row.kind]
	row.side=shot[4]; row.answer=shot[5]; row.out=shot[6]
	row.ending="alone" if row.out>=0. else ""
	stage.play(c,row,row,Vector2(shot[2],shot[3]),STEP)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(folder.path_join(shot[0]+".png"))

func run():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var args=OS.get_cmdline_user_args()
	if not "--road-photos" in args or DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(folder):
		quit(2); return
	var stage=Passage.new()
	root.add_child(stage)
	stage.install(Path.ROAD,72.)
	var row=Path.begin(1,1,Path.ROAD,"test",true)
	var c={"game":{"authority":true,"head_bob":true,"sound":Quiet.new()}}
	var saved=0
	for shot in ROAD_SHOTS:
		if args.size()>1 and not shot[0] in args: continue
		if await photograph(stage,c,row,shot,folder)!=OK:
			quit(1); return
		saved+=1
	stage.queue_free()
	await process_frame
	print("ROAD_PHOTOS ",saved)
	quit(0 if saved>0 else 2)
