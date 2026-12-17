extends "res://dev/qa_hallway_hud.gd"
## Isolated D1 room. Route high level sounds through the actual spatial pool,
## not the indicator's callback: rejected or inaudible sounds must stay dark.
func drill():
	await process_frame
	var audio=game.sound
	var eye=p.camera
	var here=eye.global_position
	var side=eye.global_basis.x.slide(Vector3.UP).normalized()
	var front=Vector3.UP.cross(side)
	audio.spatial("door",here+side*3.,-19.)
	check(not game.noise_cues and not is_instance_valid(audio.bearings),"no extra UI on the default mix")
	game.noise_cues=true
	audio.spatial("step",here+side*27.)
	audio.spatial("attack_breath",here-side*2.,-66.)
	audio.spatial("switch",here+front*3.)
	audio.effect("step")
	check(not is_instance_valid(audio.bearings) or audio.bearings.marks.is_empty(),"out of range, very quiet, own feet and switching give no bearings")
	var effects=AudioServer.get_bus_index("SFX")
	var muted=AudioServer.is_bus_mute(effects)
	AudioServer.set_bus_mute(effects,true)
	audio.spatial("step",here+side*4.,-19.)
	audio.spatial("door",here-side*4.,-18.)
	audio.spatial("metro_chime",here+front*5.,-12.)
	audio.spatial("attack_breath",here-front*2.,-16.)
	AudioServer.set_bus_mute(effects,muted)
	var ring=audio.bearings
	if not check(is_instance_valid(ring) and ring.marks.size()==4,"one marker per direction on a muted mix"): return
	var bearings=ring.marks.map(func(mark):return ring.sector(mark.dir))
	check(bearings==[0,4,6,2],"right, left, ahead and behind use camera space")
	await floor_test.shot("bearings")
	var initial=eye.global_basis
	eye.global_basis=Basis(Vector3.UP,PI)*initial
	check(ring.marks.map(func(mark):return ring.sector(mark.dir))==[4,0,2,6],"turning around reverses the remembered sound")
	eye.global_basis=initial
	await create_timer(1.04).timeout
	check(ring.marks.is_empty() and not ring.is_processing(),"the last sound goes quiet")
	audio.spatial("locker_tap",here+side*3.,-16.)
	audio.spatial("locker_rattle",here+side*3.+front*.1,-15.)
	check(ring.marks.size()==1,"rapid knocks in one direction share a single mark")
	await floor_test.shot("knock")
	game.ui_block=true
	await process_frame; await process_frame
	check(ring.marks.is_empty(),"an interface clears sounds immediately")
	game.ui_block=false
	game.noise_cues=false
	audio.spatial("attack_breath",here-side*2.,-14.)
	check(ring.marks.is_empty(),"disabled stays silent")
	print("BEARINGS ",floor_test.checks.size()," failures=",floor_test.failed)
