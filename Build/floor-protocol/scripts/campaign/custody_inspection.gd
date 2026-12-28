extends "res://scripts/campaign/field_hardware.gd"
## One camera on the original case. The lid, collision volumes, live stock
## and hand-off never move to a second scene or a second inventory.
var chest
var lens: Camera3D
var prior: Camera3D
var warm: OmniLight3D
var selected=""
var rails={}
var wells={}
var active=false

func build(box):
	name="CustodyInspection"
	chest=box
	lens=Camera3D.new(); add_child(lens)
	lens.near=.035; lens.cull_mask=1
	warm=light(self,Vector3(.33,1.28,.327),Color("ffe3b3"),.19,1.42)
	warm.light_specular=.22; warm.hide()
	for key in box.displays:
		var holder=box.displays[key]
		var block=mount(box.tray,holder.position)
		wells[key]=block
		# The pads and their metal runners stay in the drawer even
		# when somebody at the other side of the table takes the item.
		plate(block,Vector3(0,.004,0),Vector3(.232,.009,.226),Color("263336"))
		for side in [-1,1]:
			plate(block,Vector3(.113*side,.012,0),Vector3(.006,.013,.221),CAST)
		var bar=plate(block,Vector3(0,.016,.104),Vector3(.174,.009,.008),TRIM)
		rails[key]=lit(bar,GREEN)
		rails[key].emission_energy_multiplier=0.
		var base=plate(block,Vector3(0,.01,-.013),Vector3(.208,.018,.163),Color("101a1b"))
		for side in [-1,1]:
			plate(base,Vector3(0,.008,.071*side),Vector3(.18,.012,.013),Color("3a4948"))
		holder.position.z-=.013
		holder.position.y=.021

func aim():
	# Keep the six projected wells on the left of the bag at any aspect.
	var size=get_viewport().get_visible_rect().size
	var aspect=size.x/size.y
	var offset=.215*maxf(1.,aspect/1.6)
	lens.fov=rad_to_deg(2.*atan(.351*maxf(1.,1.6/aspect)))
	lens.position=Vector3(offset,1.98,1.06)
	lens.look_at(chest.to_global(Vector3(offset,.934,-.041)))

func begin(p):
	if not is_instance_valid(p.camera) or not p.camera.current: return
	prior=p.camera
	active=true
	aim()
	lens.make_current()
	warm.show()

func dismiss():
	active=false; selected=""
	warm.hide()
	chest.monitor.blackout()
	if lens.current and is_instance_valid(prior) and prior.is_inside_tree(): prior.make_current()
	prior=null
	if chest.game.phase=="playing" and is_instance_valid(chest.game.local_player):
		var pick=chest.game.storage.intent(chest.game.local_player,chest.KEY)
		if pick.get("amount",0)>0: chest.monitor.answer(chest.game)

func project(key: String,offset: Vector3=Vector3.ZERO) -> Vector2:
	return chest.game.hud.local_point(lens.unproject_position(wells[key].to_global(offset)))

func well_rect(key: String) -> Rect2:
	var center=project(key,Vector3(0,.025,0))
	var width=project(key,Vector3(.115,0,0)).x-project(key,Vector3(-.115,0,0)).x
	var height=project(key,Vector3(0,0,.118)).y-project(key,Vector3(0,0,-.118)).y
	var span=Vector2(width,height)
	return Rect2(center-.5*span,span)

func light_cell(key: String,match_key: bool,armed: bool,delta: float):
	var bar=rails[key]
	var on=match_key or armed
	var color=GOLD if on else GREEN
	bar.emission=color
	bar.emission_energy_multiplier=1.57 if on else .16 if chest.displays[key].visible else 0.
	bar.albedo_color=color if on else TRIM
	var well=wells[key]
	var next=move_toward(well.position.y,.083 if armed else .013 if match_key else 0.,delta*.41)
	well.position.y=next
	chest.displays[key].position.y=next+.021

func sync(delta: float,pick: Dictionary):
	if active:
		var bag=chest.game.hud.backpack
		if not lens.current or not bag.visible or bag.container!=chest.KEY or chest.game.phase!="playing":
			dismiss()
		else:
			aim()
			var at=wells[selected].position.x if wells.has(selected) else 0.
			chest.monitor.expose(chest.game,delta,at*4.)
	for key in rails:
		var armed=pick.get("item","")==key and pick.take and pick.amount>0
		light_cell(key,active and selected==key,armed,delta)
