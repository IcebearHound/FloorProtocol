extends RefCounted
## Tools/game/Start-MetroPreview.ps1 -CheckViews. This runs only at the
## end of the disposable Dawn check; never replace the map environment.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const POSITIONS=[
	# East cheek, stair, office, former partition, mid-platform, train door.
	Vector3(8.82,-8.48,-78.1),Vector3(11.6,-8.41,-73.74),Vector3(18.53,-8.45,-73.34),
	Vector3(28.15,-8.46,-77.9),Vector3(34.56,-9.02,-77.16),Vector3(50.38,-8.42,-78.53),
	# West end, service walk, and three points on the passenger line.
	Vector3(66.1,-8.46,-75.66),Vector3(70.29,-8.46,-78.21),Vector3(51.2,-8.53,-81.21),
	Vector3(75.16,-8.65,-81.08),Vector3(101.4,-8.67,-81.05),
]

func sky_pixels(screen: Image) -> int:
	if screen.get_format()!=Image.FORMAT_RGBA8: screen.convert(Image.FORMAT_RGBA8)
	var pixels=screen.get_data()
	var seen=0
	for i in range(0,pixels.size(),4):
		if pixels[i]>173 and pixels[i+2]>163 and pixels[i+1]<81: seen+=1
	return seen

func run(game) -> bool:
	if DisplayServer.get_name()=="headless": return false
	var c=game.campaign
	var tree=game.get_tree()
	var view=tree.root
	var player=game.local_player.camera
	var lens=Camera3D.new()
	view.add_child(lens)
	lens.cull_mask=player.cull_mask
	lens.attributes=player.attributes
	lens.near=player.near
	lens.fov=82.
	var source=player.environment if player.environment else c.map.get_world_3d().environment
	var sky=source.duplicate() if source else Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color(1.,0.,1.)
	sky.background_energy_multiplier=2.
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color(.47,.45,.48)
	sky.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	sky.fog_enabled=false
	sky.volumetric_fog_enabled=false
	sky.glow_enabled=false
	lens.environment=sky
	lens.make_current()
	for child in view.find_children("*","CanvasLayer",true,false): child.hide()
	# A positive outdoor control also rejects a black or unreadable viewport.
	var control=false
	var tested=0
	var failures=0
	for at in [Vector3(15.,17.,-80.)]+POSITIONS:
		var outside=at.y>0
		lens.global_position=c.map.to_global(at)
		for j in (1 if outside else 6):
			lens.rotation=Vector3(1.33 if outside else (-.079 if j%2 else .097),PI*.5+j*PI/3.,0.)
			lens.far=Space.view_distance(c,lens)
			# Let temporal history from the previous view retire.
			for i in 8: await tree.process_frame
			await RenderingServer.frame_post_draw
			var screen=view.get_texture().get_image()
			var seen=sky_pixels(screen)
			if outside:
				control=seen>.95*screen.get_width()*screen.get_height()
			else:
				tested+=1
				if seen>0 or view.get_camera_3d()!=lens or lens.far>=1500.:
					failures+=1
					print("METRO_LEAK ",at," yaw=",rad_to_deg(lens.rotation.y)," far=",lens.far," pixels=",seen)
	player.make_current()
	lens.queue_free()
	print("METRO_SIGHTLINES control=",control," views=",tested," failures=",failures)
	return control and tested==6*POSITIONS.size() and failures==0
