extends "res://scripts/campaign/against_the_pane.gd"
## The visitor's own skeleton reaches for the seam, spreads the leaves,
## takes the collar and draws the free arm back. Both cameras see this rig.
var phase=""
var seam=Vector3.ZERO
var collar=Vector3.ZERO
var fill: OmniLight3D
var edges={}

func pose(step: String,time: float,p,lip: Vector3,cabinet):
	phase=step; age=time
	seam=actor.to_local(lip+Vector3.UP*1.21)
	# Follow the free edges, not a guessed arc: the two hinges continue
	# at their physical speed even if the other player is in the way.
	edges.clear()
	if is_instance_valid(cabinet):
		for leaf in cabinet.leaves:
			var point=leaf.node.to_global(Vector3(-leaf.side*(leaf.width-.024),0,.025))
			point.y=lip.y+1.21
			var local=actor.to_local(point)
			edges[signf(local.x)]=local
	var height=float(p.hide_cabinet.eye)-.18
	if phase=="drag": height=lerpf(height,1.18,smoothstep(0.,.65,age))
	if phase=="blow": height=1.18
	collar=actor.to_local(p.global_position+Vector3.UP*height)
	if not is_instance_valid(fill):
		fill=OmniLight3D.new(); fill.name="WardrobeSpill"
		fill.light_color=Color("b8d7cc"); fill.omni_range=2.4
		fill.light_specular=.45; fill.shadow_enabled=false
		actor.add_child(fill)
	fill.position=Vector3(-.48,1.72,.69)
	fill.light_energy=.24*smoothstep(0.,.35,age) if phase=="rattle" else .4 if phase=="pry" else .61
	fill.visible=true
	active=true

func release():
	active=false; phase=""
	if is_instance_valid(fill): fill.hide()

func _process_modification_with_delta(_delta: float):
	if not bone.has_all(["hips","spine","chest","neck","head"]): return
	var press=smoothstep(.015,.21,age) if phase=="rattle" else 1.
	var spread=smoothstep(0.,.48,age) if phase=="pry" else 0. if phase=="rattle" else 1.
	var reach=smoothstep(.01,.34,age) if phase=="reach" else 1. if phase in ["drag","blow"] else 0.
	var drag=smoothstep(.04,.63,age) if phase=="drag" else 1. if phase=="blow" else 0.
	var draw=smoothstep(.0,.27,age) if phase=="blow" else 0.
	var jab=smoothstep(.34,.50,age) if phase=="blow" else 0.
	var through=smoothstep(.515,.65,age) if phase=="blow" else 0.
	var arch=.27*press+.24*spread+.41*reach-.62*drag-.15*draw+.46*jab
	var twist=.1*press+.23*draw-.56*jab
	turn(bone.hips,Basis(Vector3.RIGHT,arch*.22))
	turn(bone.spine,Basis(Vector3.RIGHT,arch*.38))
	turn(bone.chest,Basis(Vector3.RIGHT,arch*.40)*Basis(Vector3.UP,twist))
	turn(bone.neck,Basis(Vector3.RIGHT,-arch*.32+.14*drag))
	turn(bone.head,Basis(Vector3.RIGHT,-arch*.37+.15*drag+.14*draw)*Basis(Vector3.BACK,-.14*press+.24*draw)*Basis(Vector3.UP,-twist*.76))
	hand_error=0.
	for side in chains:
		var chain=chains[side]
		if not chain.has_all(["arm","forearm","hand"]): continue
		var x=signf(actor.to_local(world_pose(chain.arm).origin).x)
		var edge=edges.get(x,seam+Vector3(x*lerpf(.07,.49,spread),0,-.03-.32*spread))
		var hand=edge+Vector3(-.04*x,.073*x,-.068)
		hand=hand.lerp(collar+Vector3(x*.176,.04*x,-.11),reach)
		if side=="right":
			hand=hand.lerp(Vector3(x*.355,1.72,.117),draw)
			# Cross the victim's lens before the recoil, not the attacker's cheek.
			hand=hand.lerp(collar+Vector3(-.056,.157,-.128),jab)
			hand+=Vector3(.245,-.117,-.09)*through
		var goal=world_pose(chain.hand).origin.lerp(actor.to_global(hand),press)
		reach_with_clavicle(chain,goal)
		solve(side,goal)
