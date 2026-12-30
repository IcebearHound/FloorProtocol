extends SceneTree
## Photograph the production sleep camera through all eight assigned beds,
## including the reversed view from the back row and the waking exposure.
const Director=preload("res://scripts/campaign/chapter_director.gd")
const Ward=preload("res://scripts/campaign/safe07_shift.gd")
const Map=preload("res://scenes/safe07_intake.tscn")
const Kit=preload("res://scripts/campaign/safe07_fittings.gd")
const Pose=preload("res://scripts/campaign/life_presentation.gd")
var bad=0
var tests=0
var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
class Resident extends Node3D:
	var camera=Camera3D.new()
	var dev_third_person=false
	var peer_id=1

func _initialize(): call_deferred("run")

func check(ok: bool,message: String):
	tests+=1
	if not ok:
		bad+=1
		print("FAIL ",message)

func still(key: String):
	if DisplayServer.get_name()=="headless" or path.is_empty(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image()
	check(picture.save_webp(path.path_join(key+".webp"),true,.96)==OK,"save "+key)

func run():
	var c=Director.new()
	var resident=Resident.new()
	root.add_child(resident)
	resident.add_child(resident.camera)
	c.game={"local_player":resident}
	c.map=Map.instantiate()
	c.map_kind="intake"
	root.add_child(c.map)
	var scene={"safe07_points":{},"nightmare":false}
	c.public={"sleep_scene":scene,"code":"511","stage":"safe_night"}
	c.ui=CanvasLayer.new()
	root.add_child(c.ui)
	c.safe07.c=c
	c.update_environment()
	var kit=Kit.new()
	c.map.add_child(kit)
	var ward=Ward.new()
	kit.add_child(ward)
	c.safe07.hot=Node3D.new(); c.map.add_child(c.safe07.hot)
	c.safe07.hot.transform=c.safe07.Hall.pass_pose(c.map)
	ward.build(kit,c)
	var life=Pose.new(); life.c=c
	life.sleep_camera=resident.camera
	life.sleep_camera.near=.04
	life.sleep_camera.fov=74
	life.sleep_fade=ColorRect.new()
	c.ui.add_child(life.sleep_fade)
	var display=ward.get_node("GoodNight")
	var spots=c.safe07.BED_POINTS
	check(display.lines.size()==spots.size(),"one per bed")
	check(display.find_children("*","CollisionObject3D",true,false).is_empty(),"no phantom interactions")
	display.set_process(false)
	var size=root.get_visible_rect().size
	for i in spots.size():
		var bed=spots[i]
		scene.safe07_points["1"]=[bed.x,bed.y,bed.z]
		life.sleep_frame(scene,2.48)
		check(life.sleep_fade.color.a<.001 and resident.camera.current,"unfaded sleep camera")
		var line=display.lines[i]
		var bird=line.get_node("Fold")
		check(bird.mesh==display.lines[0].get_node("Fold").mesh,"shared paper")
		var origin=line.global_transform
		var well_framed=true
		for n in 24:
			display._process(.64)
			var pos=resident.camera.unproject_position(bird.global_position)
			well_framed=well_framed and line.to_global(Vector3.UP*display.DROP).distance_to(display.anchors[i])<.0001 and (pos/size-Vector2(.5,.5)).length()<.048
			var box=bird.global_transform*bird.get_aabb()
			well_framed=well_framed and box.position.y>2.1 and box.end.y<2.58 and box.position.z> -20.895
		check(well_framed and not origin.is_equal_approx(line.global_transform),"centred sway, wall clearance and fixed hook "+str(i))
		await still("pillow-%02d"%(i+1))
		life.sleep_frame(scene,4.61)
		check(life.sleep_fade.color.a>.99 and not is_instance_valid(life.nightmare),"real sleep, no apparition")
	for stage in ["intake","morning"]:
		c.public.stage=stage
		ward.set_shift(c)
		c.update_environment()
		resident.camera.position=Vector3(-25.29,1.68,-11.92)
		resident.camera.look_at(Vector3(-26.,1.49,-16.4))
		await still(stage+"-aisle")
		resident.camera.position=Vector3(-27.71,1.84,-14.4)
		resident.camera.look_at(display.lines[0].global_position)
		await still(stage+"-fold")
	c.ui.free(); c.map.free(); resident.free()
	c.free()
	await process_frame
	print("BED_CRANES checks=",tests," failures=",bad)
	quit(1 if bad else 0)
