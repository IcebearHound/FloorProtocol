extends "res://dev/qa_five_day_continuous.gd"
## Walk from the real home to the depot or the convenience store. Check
## the playing voices, not just the existence of a file in the sound bank.
const Steps=preload("res://scripts/shoe_contact.gd")
var foot_count=0
var prior_heel=-1
var contacts={}
var played={}
var repeats=0

func listen():
	if not is_instance_valid(p) or foot_count==p.soles.contacts: return
	var shoes=p.soles
	var floor_type=shoes.recent
	foot_count=shoes.contacts
	if prior_heel==shoes.last_variant: repeats+=1
	prior_heel=shoes.last_variant
	if not contacts.has(floor_type):
		print("TREAD_CONTACT ",floor_type," at ",p.global_position-c.ORIGIN)
	contacts[floor_type]=int(contacts.get(floor_type,0))+1
	var key=Steps.PREFIX+floor_type+"_"+str(prior_heel)
	for voice in game.sound.effect_pool:
		if voice.playing and voice.bus=="SFX" and voice.get_meta("sfx_key","")==key and voice.stream==game.sound.samples[key]:
			played[floor_type]=int(played.get(floor_type,0))+1
			break

func route():
	var event=c.public.five_day.event
	var actual=[]
	for surface in Steps.FLOORS:
		for i in 4:
			var cue=Steps.PREFIX+surface+"_"+str(i)
			var stream=game.sound.samples.get(cue)
			if not check(is_instance_valid(stream) and stream not in actual and stream.get_length()>.38 and game.sound.effect_priority(cue)==0,"independent low-priority footfall "+cue): return
			actual.append(stream)
	physics_frame.connect(listen)
	await super.route()
	physics_frame.disconnect(listen)
	print("TREAD_TRAVEL ",contacts," audible=",played," repeats=",repeats)
	check(contacts.size()>=2 and repeats==0,"the floor changes under the player; no two consecutive contacts use the same take")
	if event in ["D1-02","D1-05"]:
		var street="water" if event=="D1-05" else "tarmac"
		check(played.get("board",0)>2 and played.get(street,0)>12,"real threshold and "+street+" from the live sound pool")
