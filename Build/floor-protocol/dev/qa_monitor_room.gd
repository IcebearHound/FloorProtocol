extends SceneTree
## Eight physical camera footprints, one sampled population. No campaign,
## live players, network sockets or monitor controls are needed here.
const Fixtures=preload("res://dev/qa_monitor_face.gd")
const Feed=preload("res://scripts/surveillance.gd")
const Plate=preload("res://scripts/monitor_room.gd")
var checks=0
var failed=0
var game=Fixtures.Host.new()
var feed=Feed.new()
var glass=SubViewport.new()

func _initialize(): call_deferred("run")

func check(ok: bool,note: String):
	checks+=1
	if not ok:
		failed+=1
		push_error(note)

func shot(name_: String):
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	feed.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame=glass.get_texture().get_image()
	check(not frame.is_empty() and frame.save_webp(out.path_join("plate-"+name_+".webp"),false,.97)==OK,"capture "+name_)

func run():
	glass.size=Vector2i(760,480); glass.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(glass)
	glass.add_child(game)
	var m=game.monitoring
	var s=game.state
	m.set_process(false)
	feed.game=game; feed.size=glass.size
	glass.add_child(feed)
	var before=s.duplicate(true)
	var bounds={}
	for i in 8:
		var tex=Plate.SHEETS[i]
		var crop=Plate.crop(i)
		check(Rect2(Vector2.ZERO,tex.get_size())==crop and crop.size.x>=1260 and crop.size.y>=610,"full die, no resampling strip")
		check(not bounds.has(tex.resource_path),"different channel, different room")
		bounds[tex.resource_path]=crop
		check(absf(crop.size.aspect()-Plate.GLASS.size.aspect())<.01,"correct screen proportions")
		for x in [-.1,.5,1.1]:
			for z in [-.1,.45,1.1]:
				for creep in [-1.,.4,1.]:
					var p=Plate.project(i,x,z,creep)
					var mark=Rect2(Vector2(p.x-34.*p.z,p.y-126.*p.z),Vector2(68.*p.z,126.*p.z+29.))
					check(Plate.GLASS.encloses(mark),"pose plus label fits glass "+str(i))
		feed.channel=i
		var place=m.ANCHORS[i]
		check(m.region(place)==i,"actual floor location for CH %02d"%(i+1))
		game.live=[{"pos":place,"type":"monster"} if i==0 else {"pos":place,"type":"player","moving":i==3,"crouch":i==6,"badge":i==1,"peer":4}]
		var snap=m.feed(i)
		check(snap.count==1 and snap.odd==int(i==0) and snap.badged==int(i==1),"only the current sample is on the plate")
		await shot("%02d"%(i+1))
		check(s==before and snap==m.feed(i),"looking does not change the location or actor")
	# Badges and abnormal-posture strips can appear at the same time.
	for x in [98.,380.,651.]:
		var occupied: Array[Rect2]=[]
		for word in [124,72,124,124,72,72,124,72,72]:
			var box=Plate.berth(Vector2(x,365),word,occupied)
			check(Plate.GLASS.encloses(box),"badge stays on glass")
			for old in occupied: check(not old.intersects(box),"two people do not share a name strip")
			occupied.append(box)
	feed.channel=1
	var floor_at=m.ANCHORS[1]
	game.roster[7]={"name":"齐子岚"}
	game.live=[{"pos":floor_at+Vector3.LEFT*.32,"type":"player","peer":4,"badge":true},{"pos":floor_at+Vector3.RIGHT*.32,"type":"player","peer":7,"badge":true},{"pos":floor_at+Vector3(1.18,0,-.54),"type":"monster"}]
	var group=m.feed(1)
	check(group.count==3 and group.badged==2 and group.odd==1,"sample contains two visible badges and one abnormal figure")
	await shot("group")
	var frozen=group.duplicate(true)
	var layers=Plate.compose(1,m.AREAS[1],group.entities)
	check(layers.size()==3 and layers[0].item.odd,"the far silhouette still draws behind the employees")
	for i in layers.size():
		for j in i:
			var a=layers[i]
			var b=layers[j]
			if b.foot.x<a.foot.x: a=layers[j]; b=layers[i]
			check(b.foot.x-a.foot.x>=a.right+b.left+2.,"heads, shoulders and credentials can be read side by side")
	check(group==frozen,"posture reconstruction never moves radar or sensor contacts")
	var crowd=[]
	for i in 8: crowd.append(group.entities[0].duplicate())
	var crowded=Plate.compose(1,m.AREAS[1],crowd)
	for layer in crowded: check(layer.foot.x>100 and layer.foot.x<660,"crowd stays on glass")
	s.pollution=true; s.polluted_channel=1
	s.replay_entities=[]; s.replay_time=2.
	s.elapsed=48.
	s.lamp_tests[1]=51.
	game.live=[{"pos":m.ANCHORS[1],"type":"player","peer":4,"badge":true}]
	var echo=m.feed(1)
	check(echo.entities.size()==1 and echo.time==2. and echo.entities[0].intrusion==1. and not echo.entities[0].badge and not m.lamp_visible(1),"old tape has no current badge or lamp")
	await shot("echo")
	s.monitor_reboots[1]=50.
	check(m.feed(1).offline and m.feed(1).entities.is_empty(),"offline has no room occupants")
	await shot("blank")
	s.elapsed=50.1; s.pollution=false
	check(m.feed(1).badged==1 and m.lamp_visible(1),"recover the real badge and lamp")
	await shot("proof")
	glass.free()
	print("CAMERA_GLASS ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
