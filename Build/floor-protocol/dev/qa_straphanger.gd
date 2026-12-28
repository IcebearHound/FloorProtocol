extends SceneTree
## Track coordinates and handprints are chosen by the invitation, never by
## the local seat or render clock. Also exercise the rotated station frame.
const Fit=preload("res://scripts/campaign/line_fittings.gd")
const Loops=Fit.Loops
var checks=0
var failures=0

func check(ok:bool,what:String):
	checks+=1
	if ok: return
	failures+=1
	print("FAIL ",what)

func _initialize(): call_deferred("study")

func study():
	var coach=Node3D.new()
	root.add_child(coach)
	var mid=Vector3(-2.,.87,12.5)
	Fit.carriage(coach,mid,0.)
	var row:Loops=coach.get_node("GrabLoops")
	var rolls=coach.get_node("FourCrossings")
	check(rolls.mesh.get_surface_count()==1 and rolls.mesh.surface_get_array_len(0)==32,"eight panels share one surface")
	rolls.journey(0.,false,-1.,0.)
	check(rolls.settings==Vector3(.5,1.,0.),"western bay starts at noon")
	rolls.journey(7.53,true,-1.,0.)
	check(rolls.settings.is_equal_approx(Vector3(1.,2.047,0.)),"the first blow only nudges the sunset reel")
	rolls.journey(31.,true,-1.,0.)
	check(rolls.settings==Vector3(1.,3.,0.),"without recognition the quay stays deserted")
	rolls.journey(16.,false,16.,1.)
	check(rolls.ink.get_shader_parameter("roll")==Vector3(.5,3.,1.),"no premature rewind")
	rolls.journey(17.6,false,16.,0.)
	check(rolls.settings==Vector3(.5,0.,0.),"recognition returns the morning ferry")
	var speaker=Node3D.new()
	coach.add_child(speaker)
	var pendants=Fit.pendants(coach,mid,speaker)
	var glass=pendants[1].transform*pendants[1].mesh.get_aabb()
	var central=glass.get_center().x-mid.x
	check(absf(central)<.001 and glass.size.x*.5+.06<.664,"free ends inside the centre stanchions")
	check(speaker.position.y-.151>glass.end.y and speaker.position.z+.151<glass.position.z,"station broadcast sits above and behind the lamps")
	var top=coach.get_node("CarSuspensions").mesh.get_aabb().end.y-mid.y
	check(top>=3.085 and top<3.10 and pendants.size()==3,"all three pairs of tubes hang from the actual roof")
	check(pendants[0].mesh==pendants[1].mesh and pendants[1].material_override!=pendants[2].material_override,"one mesh, independent blackout fronts")
	var assembly=row.multimesh
	var shell=assembly.mesh.get_aabb()
	check(assembly.instance_count==32 and assembly.mesh.get_surface_count()==1,"one moving batch")
	check(shell.position.y>-.39 and shell.size.x>.19 and shell.size.z<.08,"moulding and head clearance")
	var hand=[0,0]
	var fits=true
	var places=Loops.fittings()
	for i in assembly.instance_count:
		# The headless dummy accepts setters but returns identity and white.
		# With either renderer, verify the committed instance data as well.
		var p=places[i][0]
		var code=places[i][1].a
		if DisplayServer.get_name()!="headless":
			var uploaded=assembly.get_instance_transform(i).origin
			check(p.distance_to(uploaded)<.001 and absf(code-assembly.get_instance_custom_data(i).a)<.01,"rendered instance "+str(i))
		fits=fits and absf(p.y-2.395)<.001 and absf(absf(p.z)-.883)<.001
		if code<.25: continue
		var index=0 if code<.75 else 1
		hand[index]+=1
		var pane=Loops.FAR if index==0 else Loops.NEAR_SIDE
		check(p.z<0. and absf(p.x-pane)<.24,"grip lines up with the right window")
	check(fits and hand==[1,1],"one marked handle at each bay, centres on the rods")
	row.passage(.85,false,0.,29.5)
	check(row.motion==Vector3.ZERO and row.pull==Vector3.ZERO,"doors still closing")
	row.passage(2.,false,0.,29.5)
	check(row.motion.x<0 and row.motion.z>0,"hang back on acceleration")
	row.passage(7.61,false,.34,29.5)
	check(row.pull.is_equal_approx(Vector3(.5,.34,.34)),"first knock on the far pane")
	row.passage(8.35,true,1.,29.5)
	var stopped=row.motion
	check(row.pull==Vector3.ONE and row.ink.get_shader_parameter("catch_at")==Vector3.ONE,"invitation transfers the full pull to the near pane")
	await process_frame
	await process_frame
	check(row.motion==stopped and row.pull==Vector3.ONE,"no time source of its own")
	row.passage(16.28,true,0.,16.)
	check(row.pull.y<0 and row.pull.z==0,"rebound after the stare")
	row.passage(17.25,true,0.,16.)
	check(row.pull==Vector3.ZERO and row.motion.z>.99,"release does not stop the train")
	row.passage(33.,false,1.,29.5)
	check(row.motion.x>0 and row.pull==Vector3.ZERO,"braking and unattended departure")
	row.passage(35.,false,1.,29.5)
	check(row.motion==Vector3.ZERO,"fully still at the platform")
	row.passage(8.35,true,1.,29.5)
	check(row.motion==stopped and row.pull==Vector3.ONE,"seek to the same pose from a save")
	var station=Node3D.new()
	root.add_child(station)
	Fit.carriage(station,mid,PI/2.)
	var second:Loops=station.get_node("GrabLoops")
	station.position.z=55.
	check((second.global_transform*Vector3.RIGHT).is_equal_approx(mid+Vector3.BACK*54.),"rotated platform fittings follow the train")
	var print_on=station.get_node("FourCrossings")
	check(print_on.global_transform.is_equal_approx(second.global_transform) and print_on.settings==Vector3.ZERO,"no spectral slip at the facility")
	second.platform("arriving",3.5,13.75)
	check(second.motion.x>0 and second.pull==Vector3.ZERO and row.pull==Vector3.ONE,"station rows are independent")
	second.platform("docked",2.5,0.)
	check(second.motion==Vector3.ZERO,"settled behind open gates")
	second.platform("departing",1.,1.65)
	check(second.motion.x>0 and second.motion.z>0,"outbound lean opposes +Z")
	coach.free(); station.free()
	print("STRAPHANGER ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
