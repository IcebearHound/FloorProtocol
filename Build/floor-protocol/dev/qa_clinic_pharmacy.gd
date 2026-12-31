extends "res://dev/qa_clinic_windows.gd"
## Isolated rendered D1 from the actual blue-line landing, then the two
## real desk shifts. No purchase, focus override, new lighting or grant.
## --script res://dev/qa_clinic_pharmacy.gd -- --development --five-day-dev
const LANDING=Vector3(8.38208,.04,7.15126)
const LOOK=Vector3(9.828,1.11,7.15)
var lobby: Node3D
var bench: MeshInstance3D
var issue: MeshInstance3D
var support_mm={}
var support_y_m={}
var exposure={}

# get_faces() snaps the 1.07025003 m liner and 1.07034993 m bases
# to the same 0.1 mm grid point. Read the submitted triangles on
# both sides of the gap, preserving the original draw coordinates.
func draw_triangles(part: MeshInstance3D) -> PackedVector3Array:
	var faces=PackedVector3Array()
	for surface in part.mesh.get_surface_count():
		var arrays=part.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array=part.transform*arrays[Mesh.ARRAY_VERTEX]
		var indices=arrays[Mesh.ARRAY_INDEX]
		if indices==null: faces.append_array(vertices)
		else:
			for index in indices: faces.append(vertices[index])
	return faces

# Probe the actual facing triangles, including the pressed tray and
# removable liner. Do not use collision height as the tabletop.
func shelf_top(mesh: MeshInstance3D,x: float,z: float,start: float) -> float:
	var faces=draw_triangles(mesh)
	# Avoid the centre vertex of a pressed panel's triangle fan.
	var ray=Vector3(x+.0013,start,z+.0007)
	var height=-1.
	for i in range(0,faces.size(),3):
		# The boxed order shares a batch with its liner. Do not measure
		# a carton against its own underside instead of the paper.
		if mesh==issue and maxf(faces[i].y,maxf(faces[i+1].y,faces[i+2].y))>=1.0703: continue
		var hit=Geometry3D.ray_intersects_triangle(ray,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
		if hit!=null: height=maxf(height,hit.y)
	return height

func seat_gap(label: String,part: MeshInstance3D,below: MeshInstance3D,centre: Vector2,half: Vector2,y: float):
	var edge=INF
	for v in draw_triangles(part):
		if v.y<y or absf(v.x-centre.x)>half.x or absf(v.z-centre.y)>half.y: continue
		edge=minf(edge,v.y)
	if not check(is_finite(edge),"geometry "+label): return
	var floor_y=shelf_top(below,centre.x,centre.y,edge+.003)
	var mm=1000.*(edge-floor_y)
	support_mm[label]=mm
	support_y_m[label]={"bottom":edge,"surface":floor_y}
	check(mm>=-.1 and mm<=.55,"seated "+label+" mm="+str(mm))

func supports():
	var stone=lobby.get_node("outpatient_Body")
	seat_gap("heel",bench,stone,Vector2(9.828,7.15),Vector2(.152,.28),1.)
	seat_gap("file",bench,stone,Vector2(9.854,6.341),Vector2(.05,.26),1.)
	seat_gap("bundle",bench,stone,Vector2(9.705,6.362),Vector2(.093,.15),1.)
	seat_gap("liner",issue,bench,Vector2(9.828,7.15),Vector2(.12,.24),1.)
	for row in [["amber",-.19,-.005,.036],["A17",-.064,.022,.076],["B06",.115,-.006,.076]]:
		var x=9.828-row[2]
		var z=7.15+row[1]
		seat_gap(row[0],issue,issue,Vector2(x,z),Vector2(.061,row[3]),1.0703)
	var arr=issue.mesh.surface_get_arrays(0)
	var panels=[0,0,0,0]
	for i in arr[Mesh.ARRAY_INDEX]:
		var uv: Vector2=arr[Mesh.ARRAY_TEX_UV][i]
		if uv.x>3. and uv.x<4.: panels[int(uv.x>3.5)+2*int(uv.y>.67)]+=1
	check(panels==[6,6,6,6] and issue.material_override.get_shader_parameter("desk_art")==preload("res://assets/neighborhood_life/pharmacy_parcels.png"),"two decks and two batch faces")
	check(bench.mesh.get_surface_count()==1 and issue.mesh.get_surface_count()==1 and bench.get_node("StoneContact").multimesh.instance_count==3,"two opaque batches and one contact batch")
	check(issue.get_aabb().end.y<1.217 and issue.get_aabb().position.x>9.71,"unobstructed 03 service centre")

func station(label: String,open: bool):
	p.velocity=Vector3.ZERO
	await aim_at(lobby.to_global(LANDING),Desk.RX)
	var window=c.targets[Desk.RX]
	var eye=lobby.to_local(p.camera.global_position)
	var lit=[]
	for lamp in lobby.get_children():
		if lamp is Light3D and lamp.position.distance_to(LOOK)<4.:
			lit.append([str(lamp.name),lamp.is_visible_in_tree(),lamp.light_energy])
	exposure[label]={"eye":[eye.x,eye.y,eye.z],"fov":p.camera.fov,"lights":lit,"aim":c.aim(),"issue":issue.visible}
	check(p.camera.current and Vector2(eye.x,eye.z).distance_to(Vector2(LANDING.x,LANDING.z))<.05 and absf(p.camera.fov-game.walking_fov)<.15,"walking lens "+label)
	check(issue.is_visible_in_tree()==open and lobby.get_node("ClosedRx").visible!=open and bench.is_visible_in_tree(),"tray shift "+label)
	check((c.aim()==Desk.RX)==open and c.Reach.accessible(p,window)==open,"service ray "+label)
	await capture(label)

func drill():
	if not check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered pharmacy morning"): return
	lobby=c.map.get_node(Life.LOBBY)
	bench=lobby.get_node("RxBench")
	issue=lobby.get_node("RxIssue")
	supports()
	var cents=c.social.cents()
	var bag=c.campaign_inventory.contents().duplicate(true)
	await station("at-hospital_pharmacy",true)
	await vista("handoff",Life.LOBBY,Vector3(9.22,1.428,7.069),LOOK,33.)
	await vista("lip",Life.LOBBY,Vector3(9.269,1.121,7.396),Vector3(9.788,1.096,7.15),31.)
	await vista("forms",Life.LOBBY,Vector3(9.255,1.441,6.542),Vector3(9.82,1.126,6.334),35.)
	await vista("stock",Life.LOBBY,Vector3(9.245,1.693,7.871),Vector3(10.07,1.648,7.939),26.)
	await physics_frame
	await tap(KEY_E)
	check(c.modal_key==c.Till.KEY and is_instance_valid(c.counter) and c.counter.station==Desk.RX,"original pharmacy till")
	if c.modal_key==c.Till.KEY or c.panel.visible: c.close_panel()
	check(cents==c.social.cents() and bag==c.campaign_inventory.contents(),"no issue from looking")
	var saved=c.model.data.duplicate(true)
	for event in ["D1-04","D5-01"]:
		c.State.FiveDay.enter(c.model,event)
		c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
		var late=event=="D1-04"
		await station("late" if late else "closed",late)
		await vista("late-handoff" if late else "empty-tray",Life.LOBBY,Vector3(9.22,1.428,7.069),LOOK,33.)
	c.model.data=saved
	c.public=c.model.public_view(); c.update_stage(); c.civic_view.update(c)
	check(issue.visible and not lobby.get_node("ClosedRx").visible,"issue returns with open hatch")
	var report={"shots":shots,"support_mm":support_mm,"support_y_m":support_y_m,"optics":exposure,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-pharmacy.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_PHARMACY_OK shots=",shots.size())
	else: print("CLINIC_PHARMACY_FAILED ",floor_test.failed)
