extends SceneTree
## Native contracts for the shared palm sampler and station cameras.
const Hands=preload("res://scripts/campaign/five_day_evacuation_hands.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Occlusion=preload("res://dev/production_underground_occlusion_adapter.gd")
var checks=0
var failures=[]

class Site extends RefCounted:
	var active=true
	var map=Node3D.new()

func _initialize(): call_deferred("run")

func expect(condition: bool,label: String):
	checks+=1
	if not condition:
		failures.append(label)
		print("FAIL ",label)

func contacts():
	var rig=Skeleton3D.new(); root.add_child(rig)
	var sleeve=MeshInstance3D.new(); sleeve.mesh=BoxMesh.new(); sleeve.skin=Skin.new()
	rig.add_child(sleeve)
	sleeve.position=Vector3(27.6,3.71,-8.2); sleeve.rotation.z=.76
	var rows=[]
	for i in 8:
		rig.add_bone("Joint"+str(i))
		rig.set_bone_pose_position(i,Vector3(.1*i,0,-.1*i))
		rig.set_bone_pose_rotation(i,Quaternion(Vector3.UP,i*.21))
	for i in 6:
		var parts=[]; var count=4 if i<3 else 8
		for j in count:
			parts.append([j,Vector3(i*.1,j*.08,-i*.25),1./count])
		rows.append({"parts":parts,"tags":{"left":1.,"left_palm":.35 if i<2 else .34,"left_hand":.74 if i<4 else .32}})
	var hands=Hands.new(); hands.rig=rig
	hands.surfaces.append(Hands.ContactSurface.new(sleeve,rows))
	expect(hands.primary("left")==sleeve and hands.primary("right")==null,"source identity follows the half-hand threshold")
	var tags=["left","left_palm","left_hand","right"]
	for k in 3:
		rig.set_bone_pose_position(2,Vector3(0,.14*k,-.037*k))
		var together=hands.sample_points(tags)
		for tag in tags:
			var expected=PackedVector3Array()
			for row in rows:
				if row.tags.get(tag,0.)<.35: continue
				var p=Vector3.ZERO
				for part in row.parts:
					p+=(rig.get_bone_global_pose(part[0])*part[1])*part[2]
				expected.append(sleeve.global_transform*p)
			expect(together[tag]==expected and hands.final_points(tag)==expected,"pose, order and same-tick regrip "+tag+" "+str(k))
	sleeve.skin=Skin.new()
	expect(hands.final_points("left").is_empty(),"replaced skin cannot certify a grip")
	sleeve.free()
	expect(hands.final_points("left").is_empty() and not hands.primary("left"),"released surface cannot certify a grip")
	hands.free(); rig.free()

func station():
	const Layout=preload("res://scripts/campaign/huaiyin_station.gd")
	var old_stop=Vector3(50.623,Layout.FLOOR+.035,-78.65)
	var clear=Layout.clear_window(old_stop)
	expect(clear.z>Layout.Screens.EDGE+.5 and Layout.clear_window(clear)==clear,"legacy boarding approach clears the new glazing exactly once")
	for safe in [Vector3(50.623,-10.,-80.05),Vector3(70.06,Layout.FLOOR,-78.68)]:
		expect(Layout.clear_window(safe)==safe,"car and maintenance walk retain saved positions")
	var site=Site.new()
	var map=site.map; root.add_child(map)
	map.position=Vector3(3000,0,0); map.set_meta("layout_revision","huaiyin-v6")
	var below=Node3D.new(); below.name="Underground"; map.add_child(below)
	var enclosure=Node3D.new(); enclosure.name="MetroEnclosure"; below.add_child(enclosure)
	var b10=Node3D.new(); b10.name="B10"; below.add_child(b10)
	var panel=MeshInstance3D.new(); panel.name="St_03"
	var tile=StandardMaterial3D.new()
	panel.material_override=tile; panel.mesh=BoxMesh.new(); panel.mesh.size=Vector3(5,3,.12)
	panel.scale.x=-1; panel.visibility_range_end=65; b10.add_child(panel)
	var set_a=Occlusion.create(map)
	expect(set_a.get_child_count()==0,"one-sided mirrored imports remain excluded")
	set_a.free(); tile.cull_mode=BaseMaterial3D.CULL_DISABLED
	var set_b=Occlusion.create(map)
	expect(set_b.get_child_count()>0 and panel.visibility_range_end==0,"real opaque double-sided shell can occlude")
	set_b.free()
	expect(panel.visibility_range_end==65,"original distance policy restored")
	var finish=ShaderMaterial.new()
	panel.material_override=finish
	var opaque=[preload("res://shaders/station_enamel.gdshader"),preload("res://shaders/yellow_line.gdshader")]
	for shader in opaque+[preload("res://shaders/consist_tube.gdshader"),preload("res://shaders/station_glass.gdshader")]:
		finish.shader=shader
		var painted=Occlusion.create(map)
		expect((painted.get_child_count()>0)==(shader in opaque),"station occluders limited to opaque fixed skins: "+shader.resource_path)
		painted.free()
	panel.material_override=tile
	for key in ["St_02","Door_003","Glass_001","Train"]:
		panel.name=key
		var group=Occlusion.create(map)
		expect(group.get_child_count()==0,"moving or cut source never blocks sight: "+key)
		group.free()
	panel.name="St_01"; panel.scale.x=1; panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var shadows=Occlusion.create(map)
	expect(not shadows.get_child_count(),"shadow batches are not solid walls")
	shadows.free()
	var cam=Camera3D.new(); map.add_child(cam)
	cam.current=true; cam.set_cull_mask_value(3,false)
	for at in [Vector3(-10,-4.3,-74),Vector3(20,1.6,-73.),Vector3(-22,-8,-55),Vector3(73.,-8.5,-70.)]:
		cam.position=at
		expect(Space.view_distance(site,cam)==1500.,"open and street stairs retain full reach")
	for at in [Vector3(20,-8.4,-71),Vector3(50,-8.5,-77),Vector3(75.,-8.5,-81.),Vector3(104.,-8.5,-81.)]:
		cam.position=at
		for i in 12:
			cam.rotation=Vector3(-.9+i*.16,i*PI/6.,0)
			var depth=Space.view_distance(site,cam)
			var contains_all=depth<1500.
			for j in 8:
				var pt=Space.B10_SIGHT.get_endpoint(j)
				contains_all=contains_all and -cam.to_local(map.to_global(pt)).z<depth
			expect(contains_all,"turns retain the whole terminal and train route")
	cam.set_cull_mask_value(3,true)
	expect(Space.view_distance(site,cam)==1500.,"exterior lens unchanged")
	map.free()

func run():
	contacts(); station()
	print("PLATFORM_CONTACTS ",checks," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
