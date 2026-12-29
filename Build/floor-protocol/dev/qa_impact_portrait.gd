extends SceneTree
## Exercise the actual mounted rigs, not a still image or a UI placeholder.
const Portrait=preload("res://scripts/campaign/impact_portrait.gd")
const Skins=preload("res://scripts/campaign/residential_cast.gd").SKINS
const Sounds=preload("res://scripts/sound.gd")
const Cast=preload("res://scripts/cast.gd")

class Ear:
	var played=[]
	func effect(key,level,pitch):
		played.append([key,level,pitch])

func _initialize():
	run.call_deferred()

func check_disguises():
	# Every employee can be borrowed. The unchecked train has one
	# additional passenger if no intruder was actually on board.
	var faces=Cast.pool("staff")+[Cast.pool("threat")[0]]
	for person in faces:
		var shot=Portrait.new()
		root.add_child(shot)
		shot.fit("borrower",person.key)
		for at in [.24,.46,.72]:
			shot.sample(at*shot.length,true)
			var aim=shot.carrier.global_transform*shot.focus
			assert(shot.bone>=0 and shot.focus.is_finite() and shot.focus.y>1.45,person.key)
			assert(aim.z<-.29 and aim.z>-.53 and absf(aim.x)<.14,person.key)
		shot.free()
		await process_frame
	print("BORROWED_HEADS ",faces.size())

func run():
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var visual=DisplayServer.get_name()!="headless"
	var checks=0
	var paths=Sounds.effects([])
	var heard={}
	assert(Portrait.contact_style("borrower",Portrait.Glass.KEY)=="gaze")
	assert(Portrait.contact_style("borrower",Skins[4])=="borrower")
	assert(Portrait.contact_style("watcher",Portrait.Glass.KEY)=="watcher")
	for style in ["hatch","procession","mist","visitor","wrist","receipt","alley","umbrella","bell_keeper","brute","stalker","watcher","listener","borrower","gaze","camp","platform","drain"]:
		var shot=Portrait.new()
		root.add_child(shot)
		var skin={"visitor":Skins[0],"wrist":Skins[0],"receipt":Skins[1],"alley":Skins[1],"camp":Skins[2],"platform":Skins[3],"borrower":Skins[4]}.get(style,"")
		shot.fit(style,skin)
		assert(shot.hands.size()==2 and shot.hands[0].mesh==Portrait.Tenant.Cast.shape("Wrist"))
		assert(shot.hands[1].mesh==shot.hands[0].mesh and shot.hands[0].flesh!=shot.hands[1].flesh)
		assert(shot.hands[0].flesh.get_shader_parameter("downward"))
		if style=="receipt": assert(shot.hands[0].flesh.get_shader_parameter("printed"))
		var relaxed=shot.hands[0].flesh.get_shader_parameter("flex").x
		var ear=Ear.new()
		for position in [.09,.24,.46,.72,.93]:
			shot.advance({"sound":ear,"head_bob":true},position*shot.length)
			if position==.46: assert(shot.hands[0].flesh.get_shader_parameter("flex").x>relaxed+.27)
			if visual:
				await RenderingServer.frame_post_draw
				if not path.is_empty() and (position==.46 or style in ["visitor","receipt","procession","gaze"] or shot.detail):
					var frame=root.get_texture().get_image()
					frame.save_png(path.path_join("%s-%02d.png"%[style,roundi(position*100)]))
			assert(shot.focus.is_finite() and shot.focus.y>1.0)
			if style=="procession": assert(shot.company.size()==2)
			if style=="gaze":
				assert(shot.viewer and shot.bone==shot.viewer.get_parent().bone_idx)
				if visual and position in [.24,.46,.72]:
					var point=shot.viewer.global_position
					assert(point.distance_to(shot.carrier.global_transform*shot.focus)<.002)
					var screen=shot.eye.unproject_position(point)/Vector2(shot.room.size)
					assert(point.z<-.26 and screen.distance_to(Vector2(.5,.5))<.165)
			if style=="stalker" and position==.46: assert(shot.carrier.basis.y.y<-.82)
			if style in ["stalker","brute","watcher","listener"]:
				assert(shot.detail and shot.detail.visible==(position>.12 and position<.83))
				assert(shot.detail.pupils.size()=={"stalker":7,"watcher":1}.get(style,0))
				assert(shot.detail.tongues.size()=={"brute":2,"listener":5}.get(style,0))
				if position==.46:
					for part in shot.detail.pupils+shot.detail.tongues+shot.detail.racks:
						assert(part.is_visible_in_tree() and part.global_position.z<-.1)
			checks+=1
		var cues=Portrait.Foley.CUES[style]
		assert(ear.played.size()==cues.size() and cues.size()>=2)
		for i in cues.size():
			assert(ear.played[i]==cues[i].slice(1))
			var key=cues[i][1]
			var asset=load(paths[key])
			assert(asset is AudioStream and asset.get_length()>.03)
			if key.begins_with("strike_"):
				assert(Sounds.effect_priority(key)==2 and asset.get_length()<1.5)
				heard[key]=true
		print("IMPACT_FIT ",style," anchor=",shot.focus," bone=",shot.bone)
		shot.sample(.2,false)
		assert(shot.eye.rotation.is_zero_approx())
		shot.free()
		await process_frame
	assert(heard.size()==Portrait.Foley.SOURCES.size())
	if not visual: await check_disguises()
	print("BREATH_OK portrait ",checks," distinct=",heard.size())
	quit()
