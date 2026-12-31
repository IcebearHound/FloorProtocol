extends SceneTree
## Local authority and remote snapshots with sparse peer IDs, not transport.
const Meal=preload("res://scripts/campaign/five_day_pizza.gd")
class Avatar extends Node3D:
	var locomotion="idle"
	var moving=false
class Guest extends Node3D:
	var avatar=Avatar.new()
	var peer_id=0
	var local=false
	var downed=false
	var hidden=false
	var traversing=false
	var captured=false
	var yaw=0.
	var pitch=0.
	var velocity=Vector3.ZERO
	var stamina=12.
	func stamina_limit(): return 120.
class Host extends RefCounted:
	var c:
		get: return self
	var ORIGIN=Vector3.ZERO
	var map
	var game={"players":{}}
	var member_tokens={}
	var model=preload("res://scripts/campaign/campaign_state.gd").new()
	var public={}
	var completed=0
	var window_peer=0
	var meal=Meal.new()
	func _init():
		model.data={"five_day":{"event":"D3-03","event_seconds":31.4,"world":{"actors":{}}}}
	func enabled(): return true
	func send_message(_id,_message): pass
	func commit(): public=JSON.parse_string(JSON.stringify(model.public_view()))
	func spawn_actor(key,_person,at,phase):
		model.data.five_day.world.actors[key]={"position":[at.x,at.y,at.z],"phase":phase}
	func finish_task(event,task,who):
		if meal.guard(event,task,who).is_empty():
			completed+=1
			meal.effect(event,task,who)
			if task=="window":
				window_peer=who.id
				model.data.five_day.event="D3-04"
			commit()
var failures=[]
var checks=0
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks+=1
	if not ok: failures.append(title); push_error(title)
func run():
	for n in range(1,9):
		var host=Host.new(); var meal=host.meal
		meal.c=host; meal.w=host
		var ids=[1,421,54,910,43,20,6,854].slice(0,n)
		var who={"id":1}
		var data=host.model.data
		data.five_day.world.pizza={"active":false,"elapsed":0.,"seats":{},"packed":false,"eaten":false}
		var s=data.five_day.world.pizza
		for id in ids:
			var p=Guest.new()
			p.peer_id=id; root.add_child(p); p.add_child(p.avatar)
			p.position=Vector3(60,.04,-63.1); host.game.players[id]=p
			host.member_tokens[id]="guest-"+str(id)
			meal.Nutrition.bind(data,id,host.member_tokens[id])
			meal.Nutrition.state(data,id).hunger=23.
		var last=host.game.players[ids.back()]
		last.position.z=-58.
		check(not meal.guard("D3-03","gather",who).is_empty(),"wait for the last guest")
		last.position.z=-65.1
		last.captured=true
		check(not meal.together(),"a captive cannot sit at the table")
		last.captured=false
		meal.effect("D3-03","gather",who); host.commit()
		check(s.guests.size()==n and not host.public.five_day.world.pizza.has("guests"),"seat identities stay in the host save only")
		var seats={}
		for p in host.game.players.values():
			check(meal.pose(p) and p.avatar.locomotion=="seated","booth pose after JSON snapshot")
			seats[p.avatar.global_position]=true
		check(seats.size()==n and s.covers==n,"one place per guest")
		var settings=meal.Booth.places(host.public.five_day.world.pizza,1)
		var across=meal.Booth.vacant(settings)
		var extra=meal.Booth.extra_piece(settings)
		check(settings.size()==n and (across>=0)==bool(n%2),"with even parties the extra cup is at the short end")
		var portions=[extra]
		for seat in settings:
			var held=Vector2i(meal.Booth.tray(seat),6 if (seat&2)==0 else 2)
			check(held not in portions,"the extra bite is never taken out of a human hand")
			portions.append(held)
		check(portions.size()==n+1,"one unclaimed portion, not one per occupied table")
		if n>=2: check(s.seats.values().has(2),"two diners face each other")
		meal.toast(999)
		check(not s.has("toasts") or s.toasts.is_empty(),"outsider cannot move a cup")
		# An already occupied save from before the gesture has no toasts.
		s.erase("toasts"); s.erase("guests"); host.commit()
		meal.tick(.5)
		check(meal.can_raise(1) and s.guests.size()==n,"an occupied legacy table keeps its clock and binds its present guests")
		meal.toast(1)
		meal.tick(1.18); meal.toast(1); host.commit()
		var snap=host.public.five_day.world.pizza
		check(snap.toasts.size()==1 and snap.toasts["0"]==.5 and not meal.can_raise(1),"repeat F cannot reset the gesture")
		var raised=meal.drinks.motion(snap,2).origin.y>1.
		check(raised==(n==1) and meal.drinks.served(snap).size()==maxi(n,2),"only empty opposite place echoes")
		if n>1:
			var opposite=0
			for id in ids:
				if int(s.seats[str(id)])==2: opposite=id
			check(meal.can_raise(opposite),"opposite player retains the choice")
			meal.toast(opposite)
			if n%2:
				var lone=ids.duplicate(); lone.sort()
				meal.toast(lone.back())
			meal.tick(.72); host.commit()
			check(meal.drinks.motion(host.public.five_day.world.pizza,2).origin.y>1.,"the other player's own F lifts their drink")
		if n>1 and n%2:
			var empty=meal.SEATS[n]
			meal.tick(.45); host.commit()
			var reply=host.public.five_day.world.pizza
			check(meal.drinks.motion(reply,empty).origin.y>1. and meal.drinks.served(reply).size()==n+1,"the unpaired diner hears an answer at their table alone")
		meal.tick(3.5 if n>1 and n%2 else 4.); host.commit()
		check(not meal.can_raise(last.peer_id),"no cue when there is not enough time to raise and set down a cup")
		meal.cancel(last.peer_id)
		check(not s.has("toasts") and not s.has("covers") and not s.has("guests") and not meal.can_raise(1),"cancellation clears the whole table")
		check(not s.active and host.completed==0 and meal.Nutrition.state(data,1).hunger==23.,"any guest may leave before completion")
		for p in host.game.players.values(): check(not meal.pose(p) and not p.avatar.top_level,"return to body")
		if n>1:
			meal.start(who); host.game.players.erase(last.peer_id); meal.tick(.1)
			check(not s.active and host.completed==0,"disconnect cancels without granting the meal")
			host.game.players[last.peer_id]=last
		if n==2:
			meal.start(who)
			meal.pose(last)
			var replacement=Guest.new(); replacement.peer_id=last.peer_id
			root.add_child(replacement); replacement.add_child(replacement.avatar)
			replacement.avatar.position=Vector3.UP
			replacement.position=last.position; host.game.players[last.peer_id]=replacement
			var original=host.member_tokens[last.peer_id]
			host.member_tokens[last.peer_id]="replacement"
			meal.Nutrition.bind(data,last.peer_id,"replacement")
			meal.Nutrition.state(data,last.peer_id).hunger=9.
			meal.toast(last.peer_id)
			check(s.toasts.is_empty(),"a reused socket cannot raise a previous guest's cup")
			meal.tick(7.)
			check(not s.active and not s.eaten and data.nutrition_profiles[original].hunger==23. and data.nutrition_profiles.replacement.hunger==9.,"replacing a seated resident cancels rather than awarding a free meal")
			check(not meal.pose(replacement) and replacement.avatar.position==Vector3.UP,"a replacement body never receives another guest's standing pose")
			replacement.free(); host.game.players[last.peer_id]=last
			last.avatar.top_level=false
			host.member_tokens[last.peer_id]=original
			meal.Nutrition.bind(data,last.peer_id,original)
		meal.start(who)
		check(s.toasts.is_empty(),"no previous gesture leaks into a fresh seating")
		meal.tick(7.); meal.tick(7.)
		meal.start(who); meal.toast(1)
		check(not s.active and not s.has("toasts"),"late inputs cannot restart a served meal")
		check(host.completed==1 and s.eaten,"single completion after rejoining")
		check(s.covers==n and meal.Booth.places(s,1).size()==n,"a departure at the till cannot rewrite the receipt")
		for p in host.game.players.values():
			check(meal.Nutrition.state(data,p.peer_id).hunger==68. and p.stamina==120.,"one portion per identity")
		var f=data.five_day
		var cut=meal.SignalTime
		check(not meal.guard("D3-03","window",who).is_empty(),"no crossing before collection")
		if n==1:
			# A packed save before the automatic crossing: keep its resident.
			s.packed=true
			f.world.actors.camp_flee_0={"skin":"original","leg":1}
			meal.tick(.05)
		else: meal.effect("D3-03","pack",who)
		var counter=host.game.players[1]
		if n>1: host.game.players.erase(1)
		f.event_seconds+=6.
		meal.tick(.05); host.commit()
		var replay=host.public.five_day
		check(not replay.world.pizza.has("packer_token"),"the counter receipt does not publish the packer's identity")
		check(cut.running(replay) and is_equal_approx(cut.elapsed(replay),6.) and cut.blocks(replay,"five_act","window") and not cut.blocks(replay,"save",""),"no manual completion, save retains the broadcast position")
		check(replay.world.actors.size()==meal.Retreat.FRONT and replay.world.actors.camp_flee_10.skin!=replay.world.actors.camp_flee_0.skin,"independent residents including two-digit slots")
		if n==1: check(replay.world.actors.camp_flee_0.leg==1,"never reset a returning resident")
		f.event_seconds=s.reel_at+cut.LENGTH-.05
		meal.tick(.05)
		check(f.world.actors.size()==meal.Retreat.STREET.size() and f.world.actors.size()>meal.Retreat.FRONT,"late wave joins before returning control; film extras never enter a save")
		check(not meal.guard("D3-03","window",who).is_empty() and host.completed==1,"no reward before the last frame")
		if n==3:
			counter.peer_id=990; host.game.players[990]=counter
			host.member_tokens[990]=host.member_tokens[1]
			var newcomer=Guest.new(); newcomer.peer_id=1; root.add_child(newcomer); newcomer.add_child(newcomer.avatar)
			host.game.players[1]=newcomer; host.member_tokens[1]="other"
		f.event_seconds+=.1; meal.tick(.1); meal.tick(.1)
		check(host.completed==2 and f.event=="D3-04" and not cut.running(f) and host.window_peer in host.game.players,"automatic handoff once even when the packer left")
		if n==3: check(host.window_peer==990 and not s.has("packer_token"),"the returning packer keeps the crossing despite a reused socket")
		else: host.game.players[1]=counter
		for p in host.game.players.values(): p.free()
		meal.c=null
	print("SUPPER_PARTY ",checks," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
