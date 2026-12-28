extends SceneTree
## Exercise the actual mounted rigs, not a still image or a UI placeholder.
const Portrait=preload("res://scripts/campaign/impact_portrait.gd")
const Skins=preload("res://scripts/campaign/residential_cast.gd").SKINS

func _initialize():
	run.call_deferred()

func run():
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var visual=DisplayServer.get_name()!="headless"
	var checks=0
	for style in ["hatch","procession","mist","visitor","wrist","receipt","alley","umbrella","bell_keeper","brute","stalker","watcher","listener","borrower","camp","platform","drain"]:
		var shot=Portrait.new()
		root.add_child(shot)
		var skin={"visitor":Skins[0],"wrist":Skins[0],"receipt":Skins[1],"alley":Skins[1],"camp":Skins[2],"platform":Skins[3],"borrower":Skins[4]}.get(style,"")
		shot.fit(style,skin)
		for position in [.09,.24,.46,.72,.93]:
			shot.sample(position*shot.length,true)
			if visual:
				await RenderingServer.frame_post_draw
				if not path.is_empty() and (position==.46 or style in ["visitor","receipt","procession"]):
					var frame=root.get_texture().get_image()
					frame.save_png(path.path_join("%s-%02d.png"%[style,roundi(position*100)]))
			assert(shot.focus.is_finite() and shot.focus.y>1.0)
			if style=="procession": assert(shot.company.size()==2)
			if style=="stalker" and position==.46: assert(shot.carrier.basis.y.y<-.82)
			checks+=1
		print("IMPACT_FIT ",style," anchor=",shot.focus," bone=",shot.bone)
		shot.sample(.2,false)
		assert(shot.eye.rotation.is_zero_approx())
		shot.free()
		await process_frame
	print("BREATH_OK portrait ",checks)
	quit()
