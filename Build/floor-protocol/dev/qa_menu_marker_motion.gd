extends "res://dev/qa_menu_object_labels.gd"
## Continuous motion regression: no hidden frames, no changed anchors or jumps.
var motion=[]
func sweep(fps: int):
	var previous={}; var anchors=stage.object_labels.marker_anchors.duplicate(true)
	var max_step=0.0; var hidden=0; var clicks=0; var max_offset=0.0
	var targets=[Vector2(-.5,-.5),Vector2(.5,.5),Vector2(-.5,.5),Vector2(.5,-.5),Vector2.ZERO]
	for target in targets:
		for frame in fps:
			stage.update_view(1.0/fps,target); stage._layout_objects(1.0/fps)
			for key in stage.object_labels.MARKERS:
				var marker=stage.buttons[key]; var center=marker.get_rect().get_center()
				if not marker.visible: hidden+=1
				if previous.has(key): max_step=maxf(max_step,center.distance_to(previous[key]))
				previous[key]=center
				var anchor=stage.camera.unproject_position(stage.object_labels.marker_world(stage,key))
				max_offset=maxf(max_offset,marker.get_global_rect().get_center().distance_to(anchor))
				if stage.pointer_target(marker.get_global_rect().get_center())!=key: clicks+=1
	check(hidden==0,str(fps)+"fps / all twelve markers stay visible through every corner and reversal")
	check(max_step<=360.0/fps+.01,str(fps)+"fps / no marker teleports: "+str(max_step)+"px maximum frame step")
	check(max_offset<=16.01,str(fps)+"fps / avoidance remains within 16px of fixed anchor")
	check(anchors==stage.object_labels.marker_anchors,str(fps)+"fps / local object anchors never change")
	check(clicks==0,str(fps)+"fps / every moving pin retains its click target: "+str(clicks)+" failures")
	motion.append({"fps":fps,"max_step_px":max_step,"hidden_frames":hidden,"max_nudge_px":max_offset,"click_failures":clicks})
	print("MARKER_MOTION ",JSON.stringify(motion.back()))
	await shot("motion-"+str(fps))

func run():
	await begin()
	for frame in 180: stage.update_view(1.0/60,Vector2.ZERO); stage._layout_objects(1.0/60)
	await shot("01-rest")
	for fps in [30,60,144]: await sweep(fps)
	# Holding the camera still must settle rather than repeatedly choosing new positions.
	for frame in 240: stage.update_view(1.0/60,Vector2.ZERO); stage._layout_objects(1.0/60)
	var settled=stage.object_labels.marker_centers.duplicate(true)
	for frame in 120: stage._layout_objects(1.0/60)
	for key in settled: check(settled[key].distance_to(stage.object_labels.marker_centers[key])<.1,"still view does not jitter: "+key)
	await shot("02-settled")
	measurements=motion
	finish_report("MARKER_MOTION")
