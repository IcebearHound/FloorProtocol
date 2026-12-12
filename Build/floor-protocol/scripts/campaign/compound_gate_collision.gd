extends RefCounted
## Offline oriented boxes for individual authored rods and fittings. Keeping
## separate components retains lattice gaps and the central pedestrian lane.
## Only collision nodes are changed; render meshes/materials stay authored.
const PATH="res://assets/compound-gate-collisions.res"
const SCHEMA=1
static func key(shape: ConcavePolygonShape3D) -> String:
	var hash_=HashingContext.new(); hash_.start(HashingContext.HASH_SHA256)
	hash_.update(var_to_bytes(shape.get_faces())); return hash_.finish().hex_encode()
static func apply(map: Node3D):
	var gates=map.get_node_or_null("CompoundGates")
	if gates: apply_to(gates)
static func apply_to(gates: Node3D) -> Array:
	if gates.has_meta("gate_contact_optimized") or not ResourceLoader.exists(PATH): return []
	var cache=load(PATH); var changes=[]; var keys={}
	if cache.entries.get("schema",0)!=SCHEMA: return []
	var misses=0
	for node in gates.find_children("*","CollisionShape3D",true,false):
		var original=node.shape
		if not original is ConcavePolygonShape3D: continue
		if not keys.has(original): keys[original]=key(original)
		var id=keys[original]
		# A changed source mesh falls back to its original collider until baked.
		if not cache.entries.has(id): misses+=1; continue
		var pieces=cache.entries[id]
		if pieces.is_empty(): continue
		var original_transform=node.transform
		node.shape=pieces[0].shape
		node.transform=original_transform*pieces[0].transform
		var added=[]
		for i in range(1,pieces.size()):
			var part=CollisionShape3D.new(); part.shape=pieces[i].shape
			# Imported colliders retain generated @CollisionShape3D names. A
			# runtime automatic name can reuse one and corrupt the parent's
			# child lookup in 4.5.1; give every added piece an explicit name.
			part.name="BakedGateContact_%s_%d" % [str(node.name).replace("@","_"),i]
			part.transform=original_transform*pieces[i].transform; part.disabled=node.disabled
			node.get_parent().add_child(part,true); added.append(part)
		changes.append([node,original,added,original_transform])
	gates.set_meta("gate_contact_optimized",true)
	gates.set_meta("gate_collision_hits",changes.size()); gates.set_meta("gate_collision_misses",misses)
	return changes
static func restore(gates: Node3D,changes: Array):
	for row in changes:
		row[0].shape=row[1]; row[0].transform=row[3]
		for part in row[2]: part.free()
	gates.remove_meta("gate_contact_optimized")
	gates.remove_meta("gate_collision_hits"); gates.remove_meta("gate_collision_misses")
