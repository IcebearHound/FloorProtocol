extends SceneTree
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Food=Catalog.Food
const Can=preload("res://scripts/campaign/drink_can.gd")
const Delivery=preload("res://scripts/campaign/five_day_delivery.gd")
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Fridge=preload("res://scripts/campaign/fridge_storage.gd")
const Domestic=preload("res://scripts/campaign/domestic.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Meals=preload("res://scripts/campaign/counter_meals.gd")
var checks=[]
var failures=[]
var output="res://qa/food-survival"
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func run():
	root.unfocusable=true
	if not OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	DirAccess.make_dir_recursive_absolute(output)
	var s=State.new(); s.begin(42); s.save_path="user://qa-food-survival-unit.json"
	Nutrition.bind(s.data,1,"food-test-host"); Nutrition.bind(s.data,2,"food-test-peer")
	for key in Food.ITEMS:
		var n=s.data.nutrition["1"]; n.hunger=10.0; n.hydration=10.0; s.data.supplies[key]=2
		Nutrition.consume(s,1,key)
		check(n.hunger==10+Food.DEFINITIONS[key].hunger and n.hydration==10+Food.DEFINITIONS[key].hydration and s.data.supplies[key]==1,key+" applies both declared values and consumes one")
		check(s.data.nutrition["2"]==Nutrition.initial(),key+" does not restore another player")
		if key=="energy_drink":
			check(Nutrition.recovery_factor(s.data,1)==1.5 and Nutrition.recovery_factor(s.data,2)==1.,"recovery boost is personal")
			n.hunger=50. # Keep baseline recovery unrestricted throughout the 45 s.
			Nutrition.tick(s.data,5.,{1:true})
			Nutrition.consume(s,1,key)
			check(n.energy_left==40. and s.data.supplies[key]==1,"repeat cannot spend or extend an active can")
			Nutrition.tick(s.data,40.,{1:true})
			check(not n.has("energy_left") and Nutrition.recovery_factor(s.data,1)==1.,"ordinary recovery after expiry")
		n.hunger=99.0; n.hydration=99.0; Nutrition.consume(s,1,key)
		check(n.hunger<=100 and n.hydration<=100 and s.data.supplies[key]==0,key+" caps both needs at 100 and consumes exactly one")
		n.hunger=100.0; n.hydration=100.0; s.data.supplies[key]=1; Nutrition.consume(s,1,key)
		check(s.data.supplies[key]==1,key+" does not spend again at full needs")
		if key=="energy_drink":
			Nutrition.tick(s.data,45.,{1:true})
			n.hunger=100.; n.hydration=100.
			Nutrition.consume(s,1,key)
			check(s.data.supplies[key]==0 and n.energy_left==45.,"a fresh boost is useful even at full hydration")
			Nutrition.tick(s.data,45.,{1:true})
			s.data.supplies[key]=1
		n.hunger=100.0; n.hydration=20.0; Nutrition.consume(s,1,key)
		check(s.data.supplies[key]==(0 if Food.DEFINITIONS[key].hydration>0 else 1),key+" thirst-only use follows declared hydration")
		for house in ["HouseA","HouseB"]:
			s.data.supplies[key]=1; Domestic.act(s,"fridge","open",house)
			Domestic.act(s,"fridge","store:"+key,house)
			check(s.data.supplies[key]==0 and Fridge.contents(Domestic.flags(s.data,house)).get(key,0)==1,key+" cold storage preserves type "+house)
			Domestic.act(s,"fridge","take:"+key,house)
			check(s.data.supplies[key]==1 and Fridge.used(Fridge.contents(Domestic.flags(s.data,house)))==0,key+" retrieval conserves stock "+house)
		if key!="water":
			var icon=Catalog.icon(key)
			if key in Food.PACKAGED:
				var verb=&"drink" if key in Food.CANS else &"eat"
				check(icon!=null and icon==Catalog.ui_icon(key) and Food.verb(key)==verb,key+" has a shared icon and matching action")
				check(key in Catalog.SHOP_ITEMS and key in Delivery.AISLES["餐食"] and Delivery.valid_goods({key:1},false),key+" in-store and online")
			else:
				check(icon is AtlasTexture and icon.region.size==Vector2(96,96) and icon.atlas.resource_path.ends_with(Food.DEFINITIONS[key].sprite+".png"),key+" uses its named Food Inventory Sprites frame")
			s.data.funds=100; var before=s.data.supplies[key]; s.act("buy",key)
			check(s.data.supplies[key]==before+1 and s.data.funds==100-Food.DEFINITIONS[key].price,key+" can be purchased at declared price")
	var loaded=State.new()
	check(s.save_game() and loaded.load_game(s.save_path) and loaded.data.supplies==s.data.supplies,"all new food stocks survive save/load with exact counts")
	Nutrition.bind(loaded.data,3,"food-test-host")
	check(Nutrition.energy_seconds(loaded.data,3)==45 and Nutrition.energy_seconds(loaded.data,2)==0,"boost follows identity across reload and rebind")
	var snack=State.new(); snack.begin(42); Nutrition.bind(snack.data,1,"snack-owner")
	var needs=Nutrition.state(snack.data,1)
	snack.data.supplies.energy_bar=2; snack.data.supplies.energy_drink=1
	Nutrition.consume(snack,1,"energy_bar")
	check(snack.data.supplies.energy_bar==2 and not needs.has("energy_left"),"no bar spent when full")
	needs.hunger=30.
	Nutrition.consume(snack,1,"energy_bar")
	check(needs.hunger==62. and needs.energy_left==25. and Nutrition.recovery_factor(snack.data,1)==1.5,"bar starts a shorter boost")
	Nutrition.tick(snack.data,5.,{1:true})
	Nutrition.consume(snack,1,"energy_drink")
	Nutrition.consume(snack,1,"energy_bar")
	check(snack.data.supplies.energy_drink==1 and snack.data.supplies.energy_bar==0 and needs.hunger>93. and needs.energy_left==20.,"bar still feeds; neither item refreshes the shared clock")
	Nutrition.tick(snack.data,20.,{1:true})
	check(Nutrition.recovery_factor(snack.data,1)==1.,"bar expires normally")
	for invalid in [-1.,46.,"45",INF]:
		var broken=Nutrition.initial(); broken.energy_left=invalid
		check(not Nutrition.valid({"nutrition_profiles":{"owner":broken}}),"reject invalid boost time "+str(invalid))
	s.data.flags.fridge_storage={"curry":6}; s.data.supplies.noodle_soup=1
	Domestic.act(s,"fridge","store:noodle_soup")
	check(s.data.supplies.noodle_soup==1 and Fridge.used(s.data.flags.fridge_storage)==6,"full fridge refuses transfer without losing food")
	check(Fridge.contents({"fridge_food":3})=={"food":3},"legacy food and fridge quantities remain compatible")
	var game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await process_frame; await process_frame
	var c=game.campaign; c.model.save_path="user://qa-food-survival-live.json"; await game.campaign_loading.begin(false)
	var p=game.local_player; p.set_physics_process(false); game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.campaign_inventory.attach_backpacks(); var bag=p.get_node("CarriedBackpack")
	await process_frame; await process_frame
	check(bag.get_meta("asset_source","").begins_with("Survival PSX") and bag.bone>=0,"Survival PSX backpack is bound to a chest bone")
	for key in Food.ITEMS:
		if key=="water": continue
		c.nutrition_view.play(c,1,key)
		var prop=c.nutrition_view.props[1]
		if key in Food.CANS:
			var spare=preload("res://scripts/held_prop_factory.gd").create(key,game.world.library)
			check(prop.get_node("Can").mesh==Can.body(key,true) and spare.get_node("Can").mesh==Can.body(key) and Can.body(key)!=Can.body(key,true),key+" opens only the consumed can")
			spare.free()
			continue
		var id="IndexedPizza" if key=="pizza" else "Serving_"+key
		var dish=prop.find_child(id,true,false)
		check(dish is MeshInstance3D and dish.mesh==Meals.portion(key,false),key+" animation serves the matching whole dish")
		Meals.tasted(prop,key,true)
		check(dish is MeshInstance3D and dish.mesh==Meals.portion(key,true) and dish.mesh!=c.nutrition_view.prototypes[key].find_child(id,true,false).mesh,key+" bite changes only the eaten portion")
		Meals.tasted(prop,key,false)
		check(dish is MeshInstance3D and dish.mesh==Meals.portion(key,false),key+" new serving restores the full mesh")
	c.nutrition_view.reset()
	var view: SubViewport; var cam: Camera3D
	if DisplayServer.get_name()!="headless":
		view=SubViewport.new(); view.size=Vector2i(1000,800); view.world_3d=game.get_world_3d(); view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
		cam=Camera3D.new(); cam.cull_mask=5; cam.fov=45; view.add_child(cam); cam.current=true
		cam.environment=Environment.new(); cam.environment.background_mode=Environment.BG_COLOR; cam.environment.background_color=Color("45535a"); cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; cam.environment.ambient_light_energy=.85
		var light=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-30,-30,0); light.light_energy=1.4; game.add_child(light)
	p.global_position=Vector3(0,100,0); p.avatar.show()
	var skins=[p.avatar.appearance,preload("res://scripts/cast.gd").employees()[4].key]
	for skin_index in skins.size():
		if skin_index>0: p.avatar.change_appearance(skins[skin_index]); await process_frame
		p.avatar.set_process(false); p.avatar.animation.active=true; p.avatar.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		bag._process(0)
		check(bag.rig==p.avatar.skeleton and bag.rig.skeleton_updated.is_connected(bag.sync_pose),"costume "+str(skin_index)+" rebinds to its live skeleton")
		var idle=Vector3.ZERO
		for pose in ["idle","walk","run","crouch","jump"]:
			p.avatar.animation.play("motion/"+pose); p.avatar.animation.advance(.3)
			p.avatar.skeleton.force_update_all_bone_transforms()
			await process_frame; await process_frame
			var expected=bag.rig.global_transform*bag.rig.get_bone_global_pose(bag.bone)*bag.bone_offset
			check(bag.global_transform.is_equal_approx(expected),"costume %s %s backpack follows evaluated bone without lag"%[skin_index,pose])
			if pose=="idle": idle=bag.global_position
			if pose=="crouch": check(idle.y-bag.global_position.y>.2,"costume %s crouch actually lowers backpack with torso"%skin_index)
			if pose in ["idle","crouch"] and cam:
				cam.global_position=p.global_position+Vector3(1.55,1.75,2.5); cam.look_at(p.global_position+Vector3(0,1.05,0))
				for frame in 5: await RenderingServer.frame_post_draw
				view.get_texture().get_image().save_webp(output.path_join("backpack-%s-%s.webp"%[skin_index,pose]))
		# Rebinding while crouched must not bake the animated model offset.
		var offset=bag.bone_offset; bag.bind_rig(bag.rig)
		check(bag.bone_offset.is_equal_approx(offset),"costume %s rebinding preserves rest calibration"%skin_index)
	p.hidden=true; bag._process(0); check(not bag.visible,"hiding player hides backpack")
	p.hidden=false; p.local=false; bag._process(0); check(bag.visible and bag.find_children("*","MeshInstance3D",true,false).all(func(n):return n.layers==1),"remote backpack is visible on world layer")
	p.local=true; bag._process(0); check(bag.find_children("*","MeshInstance3D",true,false).all(func(n):return n.layers==4),"local backpack is excluded from first-person camera")
	for key in Food.ITEMS: c.model.data.supplies[key]=2
	c.public=c.model.public_view(); c.model.data.flags.fridge_open=true; c.model.data.flags.fridge_storage={"food":1,"bread":1,"dumplings":1,"noodle_soup":1,"pizza":1,"curry":1}; c.public=c.model.public_view()
	if view: view.free()
	if DisplayServer.get_name()!="headless":
		c.handbook.phone.open("fridge",false)
		for frame in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(output.path_join("fridge.webp"))
		c.handbook.phone.open("inventory",false); c.handbook.phone.selected_item="noodle_soup"; c.handbook.phone.refresh_inventory_detail()
		for frame in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(output.path_join("inventory.webp"))
		var preview=c.panel_body.find_child("BackpackPreview",true,false); var viewport=preview.get_child(0); var preview_camera=viewport.get_camera_3d()
		var model=viewport.get_child(0); var bounds=preload("res://scripts/asset_library.gd").new().bounds(model)
		var fits=true
		for corner in 8: fits=fits and Rect2(Vector2.ZERO,Vector2(viewport.size)).has_point(preview_camera.unproject_position(bounds.get_endpoint(corner)))
		check(fits,"backpack preview fits full model and straps inside viewport")
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FOOD_SURVIVAL checks=",checks.size()," failures=",failures)
	if failures.is_empty():
		game.request_quit()
	else:
		game.return_menu()
		game.queue_free()
		await process_frame
		quit(1)
