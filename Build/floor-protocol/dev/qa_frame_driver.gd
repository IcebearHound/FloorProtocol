extends "res://dev/qa_route_frames.gd"
## Take the single box to all four doors; release the garage clamp partway
## through a stroke, walk between both rails and try the outside catch.
var turns={}
var filmed={}
var seen={}
var hidden=0
var largest=.0
var drift=.0
var shown=0
var kit_lost=0
var slip=0
var timer=0.
var first_site={}
var receiver={}
var socket_error=0.
var lost_socket=false

func gap(name: String,_tool):
	if name in receiver: return
	var rig=c.five_day.reinforcement
	var row=rig.bolts[name.get_slice("-",0)][int(name.get_slice("-",1))]
	# Measure at the plate, not at the tip of an advancing socket.
	var base=row.node.get_parent()
	var normal=base.global_basis.z.normalized()
	var distance=-.024 if name.begins_with("front") else -.003
	var at=base.to_global(Vector3(0,0,distance))
	var test=PhysicsRayQueryParameters3D.create(at+normal*.13,at-normal*.15,1)
	var hit=p.get_world_3d().direct_space_state.intersect_ray(test)
	var miss=normal.dot(at-hit.position) if hit else INF
	receiver[name]=miss
	print("FRAME_HEAD ",name," plate=",at-c.ORIGIN," error_mm=",miss*1000.," source=",hit.collider.get_parent().name if hit else "")
	check(absf(miss)<.002,"fitted steel against real frame: "+name)

func observe():
	var f=c.public.five_day
	if f.event!="D3-05": return
	var rig=c.five_day.reinforcement
	var arms=p.arm_motion
	var hand=arms.driver_hand
	var contact=rig.hand_contact(p)
	var shown_now=hand.visible() and arms.overlay.visible
	if not Input.is_physical_key_pressed(KEY_E):
		if timer>0. and not shown_now: hidden+=1
		elif timer<0. and shown_now: slip+=1
		timer=-.1
		return
	var key=c.five_day.local_hold.get_slice("_",0)
	var tool=rig.drivers.get(key)
	if not is_instance_valid(tool) or not is_instance_valid(contact): return
	var name=key+"-"+str(tool.part if tool.visible else 1)
	timer+=.03
	if not shown_now or arms.driver_age<.105: return
	if p.inventory.equipped!="repair_stock" or not arms.item_models.repair_stock.is_visible_in_tree():
		kit_lost+=1
		print("TORQUE_LOST ",key," inventory=",p.inventory.equipped," arms=",arms.item_models.repair_stock.visible," hold=",c.five_day.local_hold," job=",f.holds," remaining=",f.items.get("repair_stock",0))
	if tool.visible:
		var row=rig.bolts[key][tool.part if key in ["front","shutter"] else 0]
		if not row.node.is_visible_in_tree(): lost_socket=true
		socket_error=maxf(socket_error,tool.global_position.distance_to(row.node.to_global(Vector3(0,0,.0035))))
	shown+=1
	largest=maxf(largest,arms.driver_error)
	var pivot=hand.model.global_position
	var actual=arms.view_camera.unproject_position(pivot)/Vector2(arms.viewport.size)
	var expected=p.camera.unproject_position(contact.global_position)/p.camera.get_viewport().get_visible_rect().size
	# Late simulation and presentation updates can lead each other by one
	# frame. Capture the landing of each stroke and track drift separately.
	var px=(actual-expected).length()*900.
	drift=maxf(drift,px)
	if not seen.has(name):
		seen[name]=[0,INF]
		first_site[name]=contact.global_position
		turns[name]=0.
		if tool.visible: gap(name,tool)
	seen[name][0]+=1; seen[name][1]=minf(seen[name][1],px)
	turns[name]=maxf(turns[name],contact.global_position.distance_to(first_site[name]))
	if captures==0 and not filmed.has(name) and (turns[name]>.04 or seen[name][0]>=7):
		filmed[name]=true
		capture_endpoint("lever-"+name)

func route():
	if not check(current_endpoint()=="D3-05","four-door checkpoint"): return
	process_frame.connect(observe)
	await super.route()
	process_frame.disconnect(observe)
	print("TORQUE samples=",shown," seen=",seen," turn=",turns," peak_delta_px=",drift," wrist=",largest," kit_lost=",kit_lost," free=",hidden," slip=",slip)
	print("RATCHET seats=",receiver.size()," visible=",not lost_socket," on_axis_mm=",socket_error*1000.)
	check(receiver.size()==6 and not lost_socket and socket_error<.001,"all six real sockets follow the moving steel heads")
	check(current_endpoint()=="D3-06" and c.public.five_day.items.get("repair_stock",0)==0,"four kits, four locks")
	check(shown>35 and kit_lost==0 and largest<.003,"right hand keeps the tin as the left closes on the handle")
	for name in ["front-0","front-1","back-0","shutter-0","shutter-1","inner-0","inner-1"]:
		check(seen.has(name) and seen[name][0]>=2 and seen[name][1]<1. and turns[name]>.035,"projected grip follows the turning socket or sliding bolt: "+name)
	check(hidden>0 and not p.arm_motion.driver_hand.visible(),"release frees the left hand")
	for tool in c.five_day.reinforcement.drivers.values():
		check(not tool.visible and not tool.contact,"no unattended ratchet")
