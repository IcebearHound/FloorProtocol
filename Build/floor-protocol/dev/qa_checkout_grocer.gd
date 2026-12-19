extends "res://dev/qa_till_ribbon.gd"
## The ordinary story route also has to work past the new displays.
func walk(label: String,to: Vector3) -> bool:
	if not await super.walk(label,to): return false
	if label!="till": return true
	var stand=c.map.get_node_or_null("TillFittings/Groceries")
	if not check(is_instance_valid(stand) and stand.is_visible_in_tree(),"cashier sells actual local groceries"): return false
	var shop=c.map.get_node("Buildings/B05")
	for mesh in ["Candys","Candys_01","Candys_02"]:
		if not check(not shop.get_node(mesh).is_visible_in_tree(),"flat display retired: "+mesh): return false
	var count=0
	for key in ["Moon","Sun","Spring","Bread"]:
		var models=stand.get_node(key)
		if not check(models is MultiMeshInstance3D and models.multimesh.instance_count>1,"stock is instanced by product: "+key): return false
		count+=models.multimesh.instance_count
	if not check(count>100 and stand.find_children("*","CollisionObject3D",true,false).is_empty(),"counter collision stays with the original, not %d product colliders"%count): return false
	for row in [["drinks",Vector3(4.59,2.,-79.)],["bakery",Vector3(4.56,1.98,-76.735)],["refrigerator",Vector3(4.95,1.48,-77.45)]]:
		for i in 3:
			var d=stand.to_global(row[1])-p.camera.global_position
			p.yaw=atan2(-d.x,-d.z); p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
			await step(4)
		if not check(not c.door_nodes.has(c.aim()) and c.presentation_aim()==c.aim(),"stock cannot close a door at the other end of the counter: "+row[0]): return false
		await capture_endpoint(row[0])
	return true
