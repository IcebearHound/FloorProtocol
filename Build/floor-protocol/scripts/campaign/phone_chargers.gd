extends Node3D
const Device=preload("res://scripts/campaign/phone_device.gd")
var power
var docks={}
var props={}
var clock=0.0
func build():
 var c=power.c; var map=c.map
 var source=map.get_node_or_null("Buildings/A02")
 if not source: return
 for i in 4:
  var anchor=source.get_node(["Chest_drawers_03_002","Chest_drawers_03_006","Chest_drawers_03_012","Table"][i])
  var box=anchor.global_transform*anchor.mesh.get_aabb()
  var at=Vector3(box.get_center().x,box.end.y+.025,box.get_center().z)
  if i<3:
   at.x+=(-.43 if i==1 else .43)
   var shelf=Node3D.new(); add_child(shelf); shelf.global_position=at-Vector3(0,.025,0)
   Device.block(shelf,Vector3(0,-.025,0),Vector3(.34,.05,.34),Device.material(Color("554231")))
   Device.block(shelf,Vector3(.13 if i==1 else -.13,-.13,0),Vector3(.05,.23,.24),Device.material(Color("343638"),.5))
  if i==3: at.x-=.62; at.z-=.25
  var dock=Area3D.new(); var key="charger_"+str(i); dock.name=key; add_child(dock); dock.global_position=at
  dock.collision_layer=4; dock.collision_mask=0; dock.set_meta("campaign_target",key); dock.set_meta("title",["卧室 1 床头","卧室 2 床头","卧室 3 床头","一楼餐桌"][i]+" · 无线充电")
  var collision=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=Vector3(.38,.20,.38); collision.shape=shape; collision.position.y=.07; dock.add_child(collision)
  var pad=MeshInstance3D.new(); var disc=CylinderMesh.new(); disc.top_radius=.12; disc.bottom_radius=.13; disc.height=.025; pad.mesh=disc; pad.material_override=Device.material(Color("171d25"),.6); dock.add_child(pad)
  var ring=MeshInstance3D.new(); var torus=TorusMesh.new(); torus.inner_radius=.105; torus.outer_radius=.113; torus.rings=32; torus.ring_segments=8; ring.mesh=torus; ring.position.y=.017; dock.add_child(ring)
  var mat=Device.material(Color("78dace")); mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; ring.material_override=mat
  # Printed indicator on the pad, not a second floating HUD over the phone.
  var label=Label3D.new(); label.text="无线充电"; label.font_size=48; label.pixel_size=.00032
  label.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf"); label.outline_size=0
  label.modulate=Color("93dac4"); label.visibility_range_end=3.0
  var side=-1 if i==1 else 1
  label.position=Vector3(.075*side,.015,0)
  label.basis=Basis(Vector3.UP,side*PI/2)*Basis(Vector3.RIGHT,-PI/2)
  dock.add_child(label)
  docks[key]={"node":dock,"ring":ring,"label":label}; c.targets[key]=dock
func remote_bank_model(player) -> Node3D:
 if player.local: return null
 var equipment=player.equipment
 if not is_instance_valid(equipment) or equipment.is_queued_for_deletion() or not is_instance_valid(equipment.rig): return null
 var held=equipment.items.get("powerbank")
 return held if is_instance_valid(held) and not held.is_queued_for_deletion() else null
func charge_frame(player) -> Transform3D:
 if player.local and is_instance_valid(player.camera) and not player.camera.is_queued_for_deletion(): return player.camera.global_transform
 var held=remote_bank_model(player)
 if is_instance_valid(held) and player.equipment.current_item=="powerbank": return held.global_transform.orthonormalized()
 var height=lerpf(1.64,.40,player.down_blend) if player.downed else 1.04 if player.crouching else 1.64
 var frame=player.global_transform.orthonormalized()
 frame.origin=player.to_global(Vector3(0,height,0)); frame.basis=frame.basis*Basis(Vector3.RIGHT,float(player.pitch))
 return frame
func _process(delta: float):
 if not is_instance_valid(power) or not is_instance_valid(power.c) or not is_instance_valid(power.c.game) or is_queued_for_deletion(): return
 clock+=delta
 for key in docks:
  if not is_instance_valid(docks[key].node) or docks[key].node.is_queued_for_deletion() or not is_instance_valid(docks[key].ring) or not is_instance_valid(docks[key].label): continue
  var occupied=power.peers.values().any(func(s): return s.get("source","")==key)
  var supplied=power.chargers_powered(power.c.public)
  var active=occupied and supplied
  var full=active and power.peers.values().any(func(s): return s.get("source","")==key and float(s.level)>=100)
  var mat=docks[key].ring.material_override
  mat.albedo_color=Color("a2f8ce") if full else Color("74efd0")*(.7+.3*sin(clock*4)) if active else Color("417c77") if supplied else Color("392c2d")
  docks[key].label.visible=occupied
  docks[key].label.text="已充满" if full else "充电中" if active else "充电暂停" if occupied else "无线充电" if supplied else "已断电"
 for id in power.peers:
  var s=power.peers[id]; var source=str(s.get("source",""))
  if source.is_empty() or not power.c.game.players.has(id): continue
  var player=power.c.game.players[id]
  if not is_instance_valid(player) or player.is_queued_for_deletion(): continue
  var first_person=player.local and is_instance_valid(player.camera) and not player.camera.is_queued_for_deletion()
  var bank_anchor=remote_bank_model(player)
  var hand_anchor=is_instance_valid(bank_anchor) and player.equipment.current_item=="powerbank"
  var frame=charge_frame(player)
  var at: Vector3
  var dock: Node3D
  if source=="bank": at=player.camera.to_global(Vector3(.26,-.30,-.55)) if first_person else frame*(Vector3(.10,.02,.03) if hand_anchor else Vector3(.26,-.30,-.55))
  elif docks.has(source) and is_instance_valid(docks[source].node) and not docks[source].node.is_queued_for_deletion():
   dock=docks[source].node; at=dock.to_global(Vector3(0,.034,0))
  else: continue
  if not props.has(id) or not is_instance_valid(props[id]):
   var n=Node3D.new(); add_child(n); Device.build_handset(n); n.scale=Vector3.ONE*.025; n.global_position=player.camera.to_global(Vector3(.2,-.25,-.5)) if source=="bank" and first_person else (frame*Vector3(.2,-.25,-.5) if source=="bank" and not hand_anchor else at); n.rotation.x=-PI/2
   var bank=preload("res://scripts/powerbank_model.gd").create(); n.add_child(bank); bank.position=Vector3(6,0,-.5); bank.scale=Vector3.ONE*40
   Device.block(bank,Vector3(-.0625,-.0375,0),Vector3(.05,.0025,.0025),Device.material(Color("252a30")))
   var screen=Label3D.new(); screen.name="ChargeScreen"; screen.font_size=120; screen.pixel_size=.007; screen.position=Vector3(0,0,.30); screen.modulate=Color("73f0ca"); screen.no_depth_test=false; n.add_child(screen)
   props[id]=n
  var n=props[id]
  if n.is_queued_for_deletion(): continue
  n.get_node("ChargeScreen").text="+
%s%%"%roundi(float(s.level)); n.get_node("ChargeScreen").modulate.a=.7+.3*sin(clock*5); n.get_node("PowerBank").visible=source=="bank" and not (is_instance_valid(bank_anchor) and bank_anchor.is_visible_in_tree())
  n.visible=source!="bank" or (player.inventory.equipped=="powerbank" and not (id==power.c.game.multiplayer.get_unique_id() and (power.c.handbook.phone.camera_app.live or power.c.panel.visible)))
  n.global_position=n.global_position.lerp(at,1-exp(-delta*10)) if source=="bank" else at
  if source=="bank":
   if first_person: n.rotation=player.camera.global_rotation+Vector3(-.2,-.15,0)
   else: n.global_rotation=frame.basis.get_euler() if hand_anchor else frame.basis.get_euler()+Vector3(-.2,-.15,0)
  else: n.global_rotation=(dock.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-PI/2)).get_euler()
 for id in props.keys():
  var source=str(power.peers.get(id,{}).get("source","")); var player=power.c.game.players.get(id)
  var player_valid=is_instance_valid(player) and not player.is_queued_for_deletion()
  var source_valid=source=="bank" or docks.has(source) and is_instance_valid(docks[source].node) and not docks[source].node.is_queued_for_deletion()
  if not power.peers.has(id) or source.is_empty() or not player_valid or not source_valid:
   var n=props[id]; props.erase(id)
   if not is_instance_valid(n) or n.is_queued_for_deletion(): continue
   var tween=create_tween().set_parallel(true)
   if player_valid:
    var first_person=player.local and is_instance_valid(player.camera) and not player.camera.is_queued_for_deletion(); var bank_anchor=remote_bank_model(player)
    var hand_anchor=is_instance_valid(bank_anchor) and player.equipment.current_item=="powerbank"; var frame=charge_frame(player)
    tween.tween_property(n,"global_position",player.camera.to_global(Vector3(.2,-.3,-.5)) if first_person else frame*(Vector3(.10,.02,.03) if hand_anchor else Vector3(.2,-.3,-.5)),.3)
   tween.tween_property(n,"scale",Vector3.ONE*.001,.3); tween.chain().tween_callback(n.queue_free)
