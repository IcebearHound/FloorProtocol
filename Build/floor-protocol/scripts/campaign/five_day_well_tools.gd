extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## The same bathroom stock case passes into evacuation custody at dawn.
var STORED:
	get: return Space.point(c,"A02",w.preparation.reserve.CASE_FLOOR+Vector3(.77,.15,.20))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var body: AnimatableBody3D
var shape: BoxShape3D
func setup(world):
	_world=weakref(world); c=w.c
	body=AnimatableBody3D.new(); body.name="BathroomToolbox"; body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=0; w.root.add_child(body)
	body.set_meta("campaign_target","five_lower_stock"); body.position=STORED
	var mesh=load("res://assets/five-day/house-toolbox-0.glb").instantiate(); w.root.add_child(mesh)
	w.underground.well.fitted(mesh,body,Vector3(.32,.28,.57),Vector3(-.16,-.14,-.285)); mesh.free()
	preload("res://scripts/campaign/guide_chest.gd").fit(body,Vector3.UP*.14,Vector3(.32,.28,.57),false)
	var collision=CollisionShape3D.new(); shape=BoxShape3D.new(); shape.size=Vector3(.34,.30,.59); collision.shape=shape; body.add_child(collision)
func state() -> Dictionary: return c.model.data.five_day.world.get("well_tools",{})
func initialize():
	var f=c.model.data.five_day
	if not f.world.get("preparation",{}).get("stock_received",false) and not f.event.begins_with("D5-") and not f.event.begins_with("E-"): return
	if state().get("mode","") in ["stored","taken","evacuated"]: return
	reset_attempt()

func reset_attempt():
	var f=c.model.data.five_day
	f.world.well_tools={"progress":1.0,"mode":"stored","holder":0,"token":"","blocked":false}
	f.items.well_tools=true
	if not f.world.has("reserve"): f.world.reserve={"goods":{},"gear":{},"radio_cell":false}
	f.world.reserve.gear.well_tools=true

func tick(_delta: float):
	var s=state()
	if s.get("mode","")!="taken": return
	var p=c.game.players.get(int(s.holder))
	if not is_instance_valid(p) or s.token!=c.member_tokens.get(int(s.holder),"!") or p.downed: reset_attempt()

func visuals():
	if not is_instance_valid(body): return
	var s=c.public.five_day.world.get("well_tools",{})
	body.visible=s.get("mode","")=="stored"
	var layer=1 if body.visible else 0
	if body.collision_layer!=layer: body.collision_layer=layer

func restore():
	body=null; shape=null

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["ready","outbound","at_well","taken","returning","stored","evacuated"] or not s.get("blocked") is bool or not s.get("token") is String: return false
	for field in ["progress","holder"]:
		if not (s.get(field) is int or s.get(field) is float) or not is_finite(float(s[field])): return false
	if s.progress<0 or s.progress>1 or s.holder<0 or s.holder!=floor(s.holder) or s.token.length()>64: return false
	if s.mode=="ready" and s.progress!=0 or s.mode=="at_well" and s.progress!=1: return false
	return s.mode=="taken" and s.holder>0 and not s.token.is_empty() or s.mode!="taken" and s.holder==0 and s.token.is_empty()
