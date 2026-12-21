extends "res://dev/qa_carton_grip.gd"
## Same cast and original deformed hands as the delivery test. The corner
## adds a short yaw lag while the loaded wheels turn under the operator.
class Bay extends Delivery:
	var cart: Node3D
	var clinic:
		get: return self
	func pushed_by(_id: int): return cart

func inspect(e):
	if sample.is_empty() or not e.push.active: return
	var basis=e.player.game.campaign.cart.global_transform
	var inv=basis.affine_inverse()
	for side in ["left","right"]:
		var hand=e.world_pose(e.chains[side].hand)
		var center=e.push.BAR*Vector3(1 if side=="left" else -1,1,1)
		var seat=inv*hand.origin-center
		var points=e.palm_points(side,basis.basis)
		var gap=INF
		var forward=-INF
		var above=-INF
		var behind=-INF
		var close=0
		for point in points:
			var pos=seat+point
			var distance=Vector2(pos.y,pos.z).length()-.0228
			if absf(pos.x)>.076: continue
			gap=minf(gap,distance)
			if distance<.006: close+=1
			forward=maxf(forward,pos.z)
			behind=maxf(behind,-pos.z)
			above=maxf(above,pos.y)
		var edge_gap=gap
		for edge in e.push.edges(e.palms[side]):
			var a=seat+points[edge.x]; var b=seat+points[edge.y]
			var v=Vector2(a.y,a.z); var span=Vector2(b.y,b.z)-v
			var d=clampf(-span.dot(v)/maxf(.0000000001,span.length_squared()),0.,1.)
			if absf(lerpf(a.x,b.x,d))>.076:continue
			edge_gap=minf(edge_gap,(v+d*span).length()-.0228)
		var row={"edge_gap":edge_gap,"skin":e.actor.appearance,"clip":sample,"side":side,"reach":e.push.error,"pad":e.palms[side].get("rail_pad"),"wrist":seat,"gap":gap,"near":close,"points":points.size(),"forward":forward,"behind":behind,"above":above}
		rows.append(row)
		if e.palms[side].skin.is_empty() or e.push.error>.005 or edge_gap<-.002 or gap<-.002 or gap>.005 or forward<.007 or behind<.015:
			failures.append(row)
			if failures.size()<6: print("TROLLEY_MISS ",row)
	ready=true; sample=""

func run():
	var ward=Bay.new()
	ward.public={"five_day":{"event":"D3-02"}}
	ward.cart=Node3D.new()
	root.add_child(ward.cart)
	ward.cart.position=Delivery.ORIGIN+Vector3(-81,.015,-42)
	var keys=[]
	for spec in preload("res://scripts/cast.gd").employees(): keys.append(spec.key)
	var clips=[["carry_idle",.19,0.,0.],["carry",.38,-.93,.146],["carry",.62,-PI*.5,0.]]
	for key in keys:
		var carrier=Carrier.new()
		root.add_child(carrier)
		carrier.inventory.equipped=""
		carrier.game.campaign=ward
		var actor=preload("res://scripts/staff_avatar.gd").new()
		carrier.add_child(actor); carrier.avatar=actor
		actor.build(false,3,key); actor.rotation.y=PI
		actor.set_process(false)
		var rig=actor.skeleton
		var e=preload("res://scripts/actor_equipment.gd").new()
		rig.add_child(e); e.build(carrier,rig)
		e.push.grip=1.
		rig.skeleton_updated.connect(inspect.bind(e))
		for clip in clips:
			ward.cart.rotation.y=clip[2]
			carrier.rotation.y=PI+clip[2]+clip[3]
			carrier.position=ward.cart.position-ward.cart.basis.z*.74
			actor.animation.play("motion/"+clip[0])
			actor.animation.pause()
			actor.animation.seek(clip[1],true); actor.animation.advance(0)
			ready=false; sample=clip[0]+"/"+str(clip[1])
			for i in 6:
				await process_frame
				if ready: break
			if not ready:
				print("TROLLEY_NO_POSE ",key," ",sample)
				quit(2); return
		carrier.free()
	ward.cart.free()
	if not folder.is_empty():
		var file=FileAccess.open(folder.path_join("palms.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(rows)); file.close()
	print("TROLLEY_HANDS ",keys.size()," rigs ",rows.size()," grips ",failures.size()," failures")
	quit(0 if keys.size()>0 and failures.is_empty() and rows.size()==2*keys.size()*clips.size() else 1)
