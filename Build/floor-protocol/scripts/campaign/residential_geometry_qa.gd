extends RefCounted
## Exercise the actual player collision shape against baked residential meshes.
func run(qa,c):
	var player=qa.game.local_player; var saved=player.position
	for spec in [["home_door",Vector3(0,0,4.8),Vector3(0,0,2.5)],["bath_door",Vector3(5,0,-.8),Vector3(0,0,-2.5)]]:
		var key=spec[0]; var pivot=c.map.get_node(key)
		c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); c.update_doors(3)
		await qa.get_tree().physics_frame
		player.position=c.ORIGIN+spec[1]
		qa.check(player.test_move(player.global_transform,spec[2]),key+" closed leaf blocks actual player capsule")
		qa.check(pivot.find_children("WoodenLeaf_*","MeshInstance3D",false,false).size()==1,key+" uses supplied Scene Doors mesh")
		qa.check(pivot.get_node("DoorCollision/LeafShape").shape.size.x<1.0,key+" uses single leaf collision width")
		c.model.data.flags[key+"_open"]=true; c.public=c.model.public_view(); c.update_doors(3)
		await qa.get_tree().physics_frame
		qa.check(not player.test_move(player.global_transform,spec[2]),key+" open passage clears actual 1.72m player capsule")
		player.position=c.ORIGIN+spec[1]+spec[2]
		qa.check(not player.test_move(player.global_transform,-spec[2]),key+" return path remains clear from inside")
		qa.check(pivot.rotation.y>1.5,key+" leaf opens into room away from corridor")
		player.position=c.ORIGIN+Vector3(spec[1].x,0,6 if key=="home_door" else -2)
		await qa.get_tree().physics_frame
		c.model.data.flags[key+"_open"]=false; c.public=c.model.public_view(); c.update_doors(3)
		qa.check(absf(pivot.rotation.y)<.01,key+" closes fully despite a player in the doorway")
		player.position=c.ORIGIN+spec[1]
		await qa.get_tree().physics_frame
		c.model.data.flags[key+"_open"]=true; c.public=c.model.public_view(); c.update_doors(3)
		qa.check(pivot.rotation.y>1.5,key+" reopens after closing")
		# A solid jamb still bounds the route, even with the door open.
		player.position=c.ORIGIN+spec[1]+Vector3(.55,0,0)
		qa.check(player.test_move(player.global_transform,spec[2]),key+" frame remains solid at edge of opening")
	player.position=saved
	return true

func capture_views(qa,c):
	var p=qa.game.local_player; var saved=p.position; var yaw=p.yaw; var pitch=p.pitch
	for shot in [
		["wooden-entry.png",Vector3(-1.5,0,3.5),Vector3(0,1.2,6)],
		["residential-hall.png",Vector3(4.7,0,7),Vector3(-4,1.45,9.5)],
		["fitted-kitchen.png",Vector3(0,0,-2.8),Vector3(.2,1.2,-6.3)],
		["district-store.png",Vector3(-18,-6.4,29),Vector3(-24,-4.2,18)],
		["district-stairs.png",Vector3(27,-6.4,18),Vector3(15,-2.4,8)],
		["district-courier.png",Vector3(10,-6.4,35),Vector3(10,-4.8,43)]
	]:
		p.position=c.ORIGIN+shot[1]
		var direction=(shot[2]-(shot[1]+Vector3(0,1.64,0))).normalized()
		p.yaw=atan2(-direction.x,-direction.z); p.pitch=asin(direction.y)
		await qa.get_tree().create_timer(.35).timeout
		await qa.capture(shot[0])
	p.position=saved; p.yaw=yaw; p.pitch=pitch
