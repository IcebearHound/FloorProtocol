extends "res://scripts/campaign/field_hardware.gd"
## Two shared dressings mounted in the original recess. The first occupied
## latch travels with the longest active pull. Stock always comes from the host.
const Care=preload("res://scripts/campaign/facility_care.gd")
var game
var packs=[]
var lamps=[]
var lever: Node3D
var lamp: OmniLight3D
var slide=0.
var caption: Label3D

func build(g):
	game=g
	var target=g.world.targets[Care.KEY]
	target.reach=2.
	target.front=Vector3.BACK
	position=target.position
	for marker in g.world.find_children("*","Label3D",true,false):
		if marker.text=="急救站" and marker.global_position.distance_to(position)<1.:
			caption=marker; caption.hide()
			break
	plate(self,Vector3(0,0,.01),Vector3(1.04,1.24,.19),CAST)
	plate(self,Vector3(0,0,.105),Vector3(.992,1.19,.068),PAPER)
	plate(self,Vector3(0,.432,.146),Vector3(.92,.24,.04),TEAL)
	for ext in [Vector3(.134,.042,.01),Vector3(.042,.134,.01)]:
		lit(plate(self,Vector3(-.32,.433,.17),ext,PAPER),GREEN)
	print_on(self,Vector3(.074,.44,.17),"共  用  急  救",.088)
	plate(self,Vector3(0,-.01,.146),Vector3(.928,.592,.038),INK)
	for i in 2:
		var x=-.227+.454*i
		plate(self,Vector3(x,-.012,.166),Vector3(.422,.547,.018),CAST)
		print_on(self,Vector3(x,-.014,.18),"已取",.056,TRIM)
		var pack=mount(self,Vector3(x,.014,.17))
		packs.append(pack)
		plate(pack,Vector3(0,0,.048),Vector3(.365,.429,.092),Color("d9cdb3"))
		for end in [-1,1]:
			plate(pack,Vector3(0,end*.207,.05),Vector3(.38,.034,.098),PAPER)
			plate(pack,Vector3(0,end*.192,.098),Vector3(.355,.004,.004),TRIM)
		plate(pack,Vector3(0,.025,.098),Vector3(.36,.245,.009),TEAL)
		for ext in [Vector3(.148,.046,.006),Vector3(.046,.148,.006)]:
			plate(pack,Vector3(0,.023,.106),ext,PAPER)
		print_on(pack,Vector3(0,-.144,.103),"F P    /    0%d"%(i+1),.044,INK)
		lamps.append(lit(plate(self,Vector3(x,-.263,.228),Vector3(.24,.019,.028),TEAL),GREEN))
	lever=mount(self,Vector3(0,-.422,.151))
	for side in [-1,1]:
		plate(lever,Vector3(side*.284,0,.059),Vector3(.066,.114,.136),TRIM)
		plate(self,Vector3(side*.423,-.511,.143),Vector3(.025,.025,.009),CAST)
	plate(lever,Vector3(0,0,.118),Vector3(.646,.083,.067),INK)
	print_on(lever,Vector3(0,.003,.154),"▼    拉 下 取 用    ▼",.043,PAPER)
	lamp=light(self,Vector3(0,.48,.8),Color("d3f1e1"),.88,2.5)

func detach():
	if is_instance_valid(caption): caption.show()
	var target=game.world.targets.get(Care.KEY,{})
	target.erase("reach"); target.erase("front")

func _process(delta):
	if not game.state.has("medical_uses"): return
	var amount=int(game.state.medical_uses)
	var pull=0.
	for member in game.players.values():
		if member.hold_key==Care.KEY: pull=maxf(pull,member.hold_progress/Care.DRAW)
	slide=move_toward(slide,clampf(pull,0.,1.),delta*5.)
	lever.position.y=-.422-slide*.097
	lever.rotation.x=slide*.28
	for i in 2:
		var left=i>=2-amount
		packs[i].visible=left
		var depth=slide if pull>0 and i==2-amount else 0.
		packs[i].position.z=.17+depth*.165
		packs[i].rotation.x=-depth*.245
		lamps[i].emission=GOLD if depth>0. else GREEN if left else INK
	lamp.light_energy=.88 if amount>0 else .23
