extends SceneTree
const Stage=preload("res://scripts/campaign/drum_descent.gd")
var effects=[]

func _initialize(): run.call_deferred()
func effect(key,db,pitch): effects.append([key,db,pitch])
func run():
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var visual=DisplayServer.get_name()!="headless"
	var checks=0
	for dry in 3:
		var stage=Stage.new()
		root.add_child(stage)
		stage.install(dry)
		for n in [0,3,8,13,16,19,24,29,35,41,65,100,128,157,171,177,180,182,185]:
			var t=n*.1
			var desired=1 if t<10. else 2
			var choice=-1 if n<176 else desired
			var age=maxf(.0,t-17.6)
			stage.sample(t,desired,choice,age,.21,true,false)
			stage.sound_cues(self,t,age,choice)
			assert(stage.eye.transform.is_finite())
			if visual:
				await RenderingServer.frame_post_draw
				if not path.is_empty() and (dry==0 or dry==2 and n>=171):
					root.get_texture().get_image().save_png(path.path_join("drum-%d-%03d.png"%[dry,n]))
			checks+=1
		assert(stage.returnees[dry]==null)
		stage.sample(3.,2,-1,.0,.1,false,true)
		assert(is_zero_approx(stage.eye.rotation.z))
		stage.free()
		await process_frame
	assert(effects.any(func(a): return a[0]=="lung_wash") and effects.any(func(a): return a[0]=="lung_drag") and effects.any(func(a): return a[0]=="lung_shutter"))
	print("BREATH_OK drum ",checks," checks · audio ",effects.size())
	quit()
