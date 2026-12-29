extends "res://scripts/campaign/safe07_joinery.gd"
## The same public counter can be seen from two addresses. The second
## room is physical scenery behind glass, never another target or portal.

func night_hall(world):
	var stock=world.checkpoint.stock
	var trace=world.imprint
	stock.piece("check_clerk",room)
	stock.piece("check_board",room,Vector3(-1.51,2.754,13.378))
	var station=Vector3(-9.47,0,6.387)
	stock.piece("check_issuer",room,station)
	locate(station)
	solid(Vector3(0,.89,.04),Vector3(.674,1.78,.643),"counter")
	# Folded floor channel and the ticket unit's wall spur.
	box(Vector3(-.533,.033,-.189),Vector3(.584,.066,.094),ALLOY,BRUSH)
	box(Vector3(-.93,.146,-.188),Vector3(.134,.289,.212),SAGE,SHEET)
	task_light(room,station+Vector3(0,2.694,.588),2.46,.68,false)
	trace.blind=stock.piece("check_roll",room,Vector3(-3.674,2.464,5.796))
	trace.blind.scale=Vector3(2.83,.019,1.)
	trace.blind.hide()
	# A second strip of carbon stays caught on the lip, even after the
	# original receipt has been withdrawn.
	trace.carbon=stock.piece("check_receipt",room,Vector3(-2.972,.813,6.744))
	trace.carbon.rotation.z=-.19
	trace.carbon.hide()
	trace.fit_tracks(room,world.checkpoint.passage)

func rotunda(world):
	var props=room.get_node("../../Areas/hub/Props")
	var trace=world.imprint
	var stock=world.checkpoint.stock
	# Keep the four original collision rails and the concrete pad. The
	# ceiling mesh was a single octagon, not the adjacent tunnel roofs.
	for part in props.get_children():
		if not part is Node3D: continue
		if part is MeshInstance3D:
			var bounds=part.transform*part.get_aabb()
			if bounds.position.is_equal_approx(Vector3(-8,4.3,-13)) and bounds.size.distance_to(Vector3(14,0,14))<.001: part.hide()
			if part.position.is_equal_approx(Vector3(-1,.18,-6)) and part.mesh is BoxMesh: part.hide()
		elif part.position.is_equal_approx(Vector3(-1,.36,-6)) and part.get_meta("asset_key","")=="haunted/chair":
			trace.chair=part
			part.position.y=.409
		else:
			for pos in [Vector3(-1.,.36,-7.25),Vector3(-1.,.36,-4.75),Vector3(-2.25,.36,-6.),Vector3(.25,.36,-6.)]:
				if part.position.is_equal_approx(pos) and part.get_child_count()>12: part.hide()
	var origin=Vector3(-1.,0,-6.)
	stock.piece("check_cell",room,origin)
	locate(origin)
	for i in 4:
		var frame=Basis(Vector3.UP,i*PI*.5)
		for x in [-1.,1.]:
			box(frame*Vector3(x*1.478,.007,1.289),Vector3(.073,.009,.369),Color("235393"),PAINT,frame)
			for j in 3:
				box(frame*Vector3(x*(1.146+j*.123),.008,1.644),Vector3(.057,.01,.145),GOLD,PAINT,frame*Basis(Vector3.UP,.56*x))
	var roof=stock.piece("check_ocular",room,origin+Vector3.UP*4.3)
	trace.well=stock.piece("check_gallery",roof)
	stock.piece("check_upper",trace.well,Vector3.UP*3.21).rotation.x=PI
	for x in [-1.756,1.756]:
		light_in(trace.well,Vector3(x,1.466,-.11),"ffe2bc",4.35,1.74)
	trace.well.hide()
	for i in 12:
		var z=(i-5.5)*.58
		var blade=stock.piece("check_louvre",roof,Vector3(0,.311,z))
		blade.scale.x=2.*minf(3.48,4.922-absf(z)+.303)
		trace.blades.append(blade)

func comparison(world):
	var trace=world.imprint
	var stock=world.checkpoint.stock
	var station=Vector3(-12.,0,-16.89)
	var window=stock.piece("check_window",room,station)
	window.rotation.y=-PI*.5
	locate(station,-PI*.5)
	solid(Vector3(0,1.6,0),Vector3(3.44,3.2,.18))
	trace.screen=stock.piece("check_roll",window,Vector3(0,2.562,-.156))
	trace.screen.scale=Vector3(3.249,1.697,1.)
	# Recessed comparison lights have their own battery. No light is
	# attached to the master outage circuit across the wall.
	box(Vector3(0,2.593,.243),Vector3(2.991,.119,.283),OXIDE,SHEET)
	box(Vector3(0,2.526,.271),Vector3(2.744,.018,.133),IVORY,STRIP)
	task_light(room,Vector3(-12.286,2.491,-16.89),2.699,.8)
	var cabinet=Vector3(-14.155,0,-12.214)
	var chest=stock.piece("check_index",room,cabinet)
	chest.rotation.y=PI
	locate(cabinet,PI)
	solid(Vector3(0,.68,-.175),Vector3(2.473,1.36,.944),"counter")
	for i in 4:
		var slide=stock.piece("check_drawer",chest,Vector3((i-1.5)*.597,.258+.291*(3-i),.032))
		trace.drawers.append(slide)
	var dryer=Vector3(-12.758,0,-9.742)
	stock.piece("check_dryer",room,dryer).rotation.y=-PI*.5
	locate(dryer,-PI*.5)
	solid(Vector3(0,.453,-.191),Vector3(1.73,.906,.869),"counter")
	task_light(room,Vector3(-12.655,2.163,-9.742),1.987,.59)
	# Dead space between the north loading aisle and the observation
	# shell. Force perspective by 13%, never mirroring Chinese text.
	var alcove=Node3D.new()
	alcove.name="UnlistedOffice"
	room.add_child(alcove)
	trace.copy=alcove
	var paper=world.mat("d7cbbd")
	var blue=world.mat("314269")
	world.box(Vector3(-8.83,-.041,-16.827),Vector3(6.482,.08,7.224),world.mat("89868b"),false,alcove)
	world.box(Vector3(-8.83,3.174,-16.827),Vector3(6.482,.144,7.224),paper,false,alcove)
	for z in [-20.436,-13.223]:
		world.box(Vector3(-8.83,1.55,z),Vector3(6.453,3.12,.083),blue,false,alcove)
	world.box(Vector3(-5.69,1.56,-16.827),Vector3(.12,3.13,7.224),paper,false,alcove)
	world.box(Vector3(-5.78,.526,-16.827),Vector3(.105,1.059,7.224),blue,false,alcove)
	var lens=Node3D.new()
	lens.name="Duplicate"
	alcove.add_child(lens)
	lens.transform=Transform3D(Basis(Vector3.UP,-PI*.5).scaled(Vector3.ONE*.872),Vector3(-3.99,0,-13.956))
	stock.piece("check_office",lens)
	stock.piece("check_clerk",lens)
	stock.piece("check_tray",lens,Vector3(-2.931,1.096,6.246))
	stock.piece("check_receipt",lens,Vector3(-2.925,.817,6.727))
	world.box(Vector3(-4.11,.419,2.507),Vector3(2.881,.84,.543),world.mat("765641"),false,lens)
	light_in(alcove,Vector3(-7.381,2.241,-16.502),"ffe5bc",3.42,1.362)
	light_in(alcove,Vector3(-10.221,2.388,-16.91),"d6e1ff",2.873,.774)
	alcove.hide()

func light_in(where: Node3D,at: Vector3,tint: String,radius: float,power: float):
	var lamp=OmniLight3D.new()
	lamp.position=at; lamp.omni_range=radius
	lamp.light_color=Color(tint); lamp.light_energy=power
	lamp.distance_fade_enabled=true; lamp.distance_fade_begin=15.; lamp.distance_fade_length=4.
	lamp.light_volumetric_fog_energy=.08
	where.add_child(lamp)
