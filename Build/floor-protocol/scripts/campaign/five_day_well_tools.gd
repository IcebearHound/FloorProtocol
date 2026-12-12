extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
## Pre-staged side-yard toolkit travels on an exterior guide, never through House walls.
var START:
	get: return Space.point(c,"A02",Vector3(-20.4,1.6,-18.2))
var END:
	get: return Space.point(c,"A02",Vector3(-20.4,1.05,-26.5))
const KEY="five_well_toolbox"
var STORED:
	get: return Space.point(c,"A02",Vector3(-11.40,.73,-28.94))
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var body: AnimatableBody3D
var shape: BoxShape3D
var guide: Node3D
var caption: Label3D
func setup(world):
	_world=weakref(world); c=w.c
	body=AnimatableBody3D.new(); body.name="GuidedToolbox"; body.sync_to_physics=false; body.collision_layer=1; body.collision_mask=0; w.root.add_child(body)
	body.set_meta("campaign_target",KEY)
	var mesh=load("res://assets/five-day/house-toolbox-0.glb").instantiate(); w.root.add_child(mesh)
	w.underground.well.fitted(mesh,body,Vector3(.32,.28,.57),Vector3(-.16,-.14,-.285)); mesh.free()
	var collision=CollisionShape3D.new(); shape=BoxShape3D.new(); shape.size=Vector3(.34,.30,.59); collision.shape=shape; body.add_child(collision)
	w.anchor(KEY,"侧院工具箱 · 可回收",START,START+Vector3(.65,-1.42,0))
	c.targets[KEY].reparent(body,false); c.targets[KEY].position=Vector3.ZERO; c.targets[KEY].set_meta("approach",Vector3(.65,-1.42,0)); c.targets[KEY].get_child(0).shape.size=shape.size
	guide=Node3D.new(); guide.name="ExteriorToolGuide"; w.root.add_child(guide); guide.position=START+Vector3.UP*.22
	guide.basis=Basis.looking_at(-(END-START).normalized(),Vector3.UP)
	var cable=preload("res://scripts/asset_library.gd").new().instantiate("wing/Prop_Cable_3"); w.root.add_child(cable)
	w.underground.well.fitted(cable,guide,Vector3(.025,.025,START.distance_to(END)),Vector3(-.0125,-.0125,0)); cable.free()
	var carrier=w.Assets.instantiate("guide_carriage"); body.add_child(carrier)
	caption=Label3D.new(); body.add_child(caption); caption.position=Vector3(0,.4,0); caption.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf"); caption.font_size=22; caption.pixel_size=.0025; caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
func state() -> Dictionary: return c.model.data.five_day.world.get("well_tools",{})
func initialize():
	var f=c.model.data.five_day
	if f.event in ["D4-02","D5-01","D5-02","D5-03"] and state().is_empty(): f.world.well_tools={"progress":0.0,"mode":"ready","holder":0,"token":"","blocked":false}
func controls():
	var row=HBoxContainer.new(); c.panel_body.add_child(row)
	for action in ["send","recall"]:
		var button=Button.new(); row.add_child(button); button.text="放行侧院预置工具箱" if action=="send" else "回收工具箱"; button.custom_minimum_size=Vector2(395,43); button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(func(): c.request("five_well_tools",action,""))
func request(id: int,action: String):
	var p=c.game.players.get(id); var f=c.model.data.five_day; var s=state()
	if f.event not in ["D5-03","D5-04"] or s.is_empty() or not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return
	if action=="take":
		if s.mode in ["taken","stored"] or str(c.member_tokens.get(id,"")).is_empty() or not c.Reach.accessible(p,c.targets[KEY],2.2): return
		if not preload("res://scripts/campaign/physical_items.gd").aimed(p,c.targets[KEY],2.2): return
		s.mode="taken"; s.holder=id; s.token=c.member_tokens.get(id,""); s.blocked=false; f.items.well_tools=true
		c.send_message(id,"已收起侧院工具箱。工具随队保管，可用于随后卫生间整备。")
	elif action in ["send","recall"]:
		if not w.underground.watch.permitted(c.model.data,p) or s.mode in ["taken","stored"]: return
		s.mode="outbound" if action=="send" else "returning"; s.blocked=false
	else: return
	w.commit()
func reset_attempt():
	var s=state()
	if s.is_empty(): return
	s.mode="returning"; s.holder=0; s.token=""; s.blocked=false; c.model.data.five_day.items.erase("well_tools")
func tick(delta: float):
	var s=state()
	if s.is_empty() or c.model.data.five_day.event not in ["D5-03","D5-04"]: return
	if s.mode=="taken":
		if not c.game.players.has(int(s.holder)) or s.token!=c.member_tokens.get(int(s.holder),"!") or c.game.players[int(s.holder)].downed: reset_attempt()
		return
	if s.mode not in ["outbound","returning"]: return
	var next=move_toward(float(s.progress),1.0 if s.mode=="outbound" else 0.0,clampf(delta,0,.1)*.9/START.distance_to(END))
	var from=START.lerp(END,float(s.progress)); var to=START.lerp(END,next)
	var query=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=11; query.exclude=[body.get_rid()]; query.transform.origin=c.ORIGIN+from; query.motion=to-from
	var space=c.map.get_world_3d().direct_space_state
	var clear=space.intersect_shape(query,1).is_empty() and space.cast_motion(query)[0]>.999
	s.blocked=not clear
	if clear:
		s.progress=next
		if next==0: s.mode="ready"
		elif next==1: s.mode="at_well"
	body.position=START.lerp(END,float(s.progress))
func visuals():
	if not is_instance_valid(body): return
	var f=c.public.five_day; var s=f.world.get("well_tools",{})
	var installed=not s.is_empty() and (f.event.begins_with("D5-") or f.items.get("fixed_alarm",false))
	var evacuated=f.world.get("evacuation",{}).get("route",{}).get("source","")=="well_tools"
	body.visible=installed and s.get("mode","")!="taken" and not evacuated; guide.visible=installed
	body.collision_layer=1 if body.visible else 0; c.targets[KEY].collision_layer=4 if body.visible and s.get("mode","")!="stored" and f.event in ["D5-03","D5-04"] else 0
	body.position=STORED if s.get("mode","")=="stored" else START.lerp(END,float(s.get("progress",0)))
	caption.text="工具箱 · "+("导索受阻，请让开路线" if s.get("blocked",false) else {"ready":"侧院待放行 · E 收起","outbound":"沿导索送往井口","returning":"正在回收","at_well":"已到井口 · E 收起","stored":"已存放 · 在储备处取回"}.get(str(s.get("mode","")),"已收起"))
func restore(): body=null; shape=null; guide=null; caption=null
static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("mode") not in ["ready","outbound","at_well","taken","returning","stored","evacuated"] or not s.get("blocked") is bool or not s.get("token") is String: return false
	for field in ["progress","holder"]:
		if not (s.get(field) is int or s.get(field) is float) or not is_finite(float(s[field])): return false
	if s.progress<0 or s.progress>1 or s.holder<0 or s.holder!=floor(s.holder) or s.token.length()>64: return false
	if s.mode=="ready" and s.progress!=0 or s.mode=="at_well" and s.progress!=1: return false
	return s.mode=="taken" and s.holder>0 and not s.token.is_empty() or s.mode!="taken" and s.holder==0 and s.token.is_empty()
