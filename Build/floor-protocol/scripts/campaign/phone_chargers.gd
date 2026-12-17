extends Node3D
const Device=preload("res://scripts/campaign/phone_device.gd")
const Pad=preload("res://scripts/campaign/wireless_pad.gd")
var power
var docks={}
var props={}
var clock=0.0
func build():
 var c=power.c; var map=c.map
 var source=map.get_node_or_null("Buildings/A02")
 if not source: return
 var disc=Pad.body()
 # Use the free front corner of each nightstand, opposite the phone or clock.
 var offsets=[Vector2(.11,.18),Vector2(-.11,-.18),Vector2(.11,-.18),Vector2(-.62,-.25)]
 for i in 4:
  var anchor=source.get_node(["Chest_drawers_03_002","Chest_drawers_03_006","Chest_drawers_03_012","Table"][i])
  var box=anchor.global_transform*anchor.mesh.get_aabb()
  var at=box.get_center()+Vector3(offsets[i].x,0,offsets[i].y)
  at.y=box.end.y+Pad.BASE_HEIGHT
  var dock=Area3D.new(); var key="charger_"+str(i); dock.name=key; add_child(dock); dock.global_position=at
  dock.collision_layer=4; dock.collision_mask=0; dock.set_meta("campaign_target",key); dock.set_meta("title",["卧室 1 床头","卧室 2 床头","卧室 3 床头","一楼餐桌"][i]+" · 无线充电")
  var collision=CollisionShape3D.new(); var shape=BoxShape3D.new(); shape.size=Vector3(.30,.20,.30) if i<3 else Vector3(.38,.20,.38); collision.shape=shape; collision.position.y=.07; dock.add_child(collision)
  dock.rotation.y=-PI/2 if i in [1,3] else PI/2
  docks[key]=Pad.setup(dock,disc); c.targets[key]=dock
func pickup_frame(player) -> Transform3D:
 if player.local and is_instance_valid(player.camera) and not player.camera.is_queued_for_deletion(): return player.camera.global_transform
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
  var rapid=active and power.peers.values().any(func(s): return s.get("source","")==key and s.get("rapid",false))
  var mat=docks[key].ring.material_override
  mat.albedo_color=Color("ffad4d")*(.78+.22*sin(clock*8)) if rapid else Color("a2f8ce") if full else Color("74efd0")*(.7+.3*sin(clock*4)) if active else Color("5ab4ad") if supplied else Color("e3a054") if occupied else Color("353536")
  docks[key].label.modulate=Color("bafae4") if supplied else Color("ffc47e") if occupied else Color("888780")
  docks[key].label.text="快充" if rapid else "已充满" if full else "充电中" if active else "充电暂停" if occupied else "无线充电" if supplied else "已断电"
 for id in power.peers:
  var s=power.peers[id]; var source=str(s.get("source",""))
  if source.is_empty() or not power.c.game.players.has(id): continue
  var player=power.c.game.players[id]
  if not is_instance_valid(player) or player.is_queued_for_deletion(): continue
  # Handheld charging lives on the equipment skeleton in both views.
  # Only a handset left on a wireless pad needs a persistent world prop.
  if not docks.has(source) or not is_instance_valid(docks[source].node) or docks[source].node.is_queued_for_deletion(): continue
  var dock=docks[source].node
  var at=dock.to_global(Vector3(0,Pad.PHONE_Y,0))
  if not props.has(id) or not is_instance_valid(props[id]):
   var n=Node3D.new(); add_child(n); Device.build_handset(n); n.scale=Vector3.ONE*.025
   var screen=Label3D.new(); screen.name="ChargeScreen"; screen.font_size=120; screen.pixel_size=.0065; screen.position=Vector3(0,0,.264); screen.outline_size=0; screen.double_sided=false; screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(screen)
   props[id]=n
  var n=props[id]
  if n.is_queued_for_deletion(): continue
  var readout=n.get_node("ChargeScreen")
  var live=power.chargers_powered(power.c.public)
  var percent=power.shown_percent(id)
  if readout.get_meta("charge",-1)!=(percent if live else -2):
   Device.set_display(n,Device.Display.CHARGE if live else Device.Display.SLEEP,percent)
   readout.set_meta("charge",percent if live else -2)
  readout.text="%d%%"%percent
  readout.modulate=Color("91ffdc") if live else Color("ffb363")
  n.global_position=at
  n.global_rotation=(dock.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-PI/2)).get_euler()
 for id in props.keys():
  var source=str(power.peers.get(id,{}).get("source","")); var player=power.c.game.players.get(id)
  var player_valid=is_instance_valid(player) and not player.is_queued_for_deletion()
  var source_valid=docks.has(source) and is_instance_valid(docks[source].node) and not docks[source].node.is_queued_for_deletion()
  if not power.peers.has(id) or source.is_empty() or not player_valid or not source_valid:
   var n=props[id]; props.erase(id)
   if not is_instance_valid(n) or n.is_queued_for_deletion(): continue
   var tween=create_tween().set_parallel(true)
   if player_valid:
    tween.tween_property(n,"global_position",pickup_frame(player)*Vector3(.2,-.3,-.5),.3)
   tween.tween_property(n,"scale",Vector3.ONE*.001,.3); tween.chain().tween_callback(n.queue_free)
