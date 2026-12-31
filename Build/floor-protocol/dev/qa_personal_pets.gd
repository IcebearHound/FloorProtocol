extends SceneTree
## Run headless with a private user:// directory and FLOOR_PROTOCOL_QA_DIR.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Pets=State.Companions
const SLOT="user://qa-personal-pets.json"
var failures=[]
var checks=0

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures.append(what)
		push_error(what)

func request(s,id: int,action: String):
	var token=s.connected_members[id]
	s.begin_wallet(token)
	s.act("pet",action,{"id":id,"token":token})
	s.end_wallet()

func _initialize():
	if OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty() or FileAccess.file_exists(SLOT):
		quit(2); return
	var s=State.new()
	s.begin_five_day(154)
	s.save_path=SLOT
	var d=s.data
	for id in range(1,9): s.connected_members[id]=str(id).repeat(64)
	var wallet=State.Accounts.ensure(d,s.connected_members[1])
	wallet.cents=47999
	request(s,1,"buy:shepherd")
	s.act("pet","buy:hound",{})
	check(d.get("companions",{}).is_empty() and wallet.cents==47999,"no purchase without funds or identity")
	wallet.cents=380000
	for id in s.connected_members:
		var token=s.connected_members[id]
		request(s,id,"buy:shepherd")
		request(s,id,"buy:shepherd")
		request(s,id,"buy:dog")
		var account=State.Accounts.ensure(d,token)
		check(account.cents==332000 and account.ledger.size()==1 and account.ledger[0].title=="宠物接回 · 阿牧","one charge per wallet "+str(id))
		var key=Pets.personal(d,token)
		check(not key.is_empty() and Pets.species(key)=="shepherd" and Pets.mine(s.public_view(),id)==key,"personal registration "+str(id))
		check(Pets.permitted("follow:"+key,"pet_"+key) and not Pets.permitted("follow:"+key,"pet_dog"),"station binding "+str(id))
		request(s,id,"follow:"+key)
		check(d.companions[key].leader==token,"separate leader "+str(id))
	check(d.companions.size()==8 and Pets.valid(d.companions),"eight identical dogs")
	check(not Pets.permitted("buy:shepherd_2","pet_keeper") and not Pets.permitted("feed:dog_02","pet_dog_02"),"no purchase by instance, no alias")
	var positions=[]
	for pet in d.companions.values():
		check(pet.position not in positions,"distinct arrivals")
		positions.append(pet.position)
	request(s,1,"stay:shepherd_2")
	request(s,1,"follow:shepherd_2")
	request(s,1,"stay:shepherd")
	check(d.companions.shepherd_2.leader==s.connected_members[2] and d.companions.shepherd.mode=="stay","no cross-owner commands")
	var food=d.supplies.food
	request(s,2,"feed:shepherd_2")
	request(s,2,"feed:shepherd_2")
	check(d.supplies.food==food-1 and d.companions.shepherd_2.fed_day==1 and d.companions.shepherd.fed_day==0,"independent daily meal")
	var public_pets=s.public_view().companions
	for pet in public_pets.values(): check(not pet.has("owner") and not pet.has("leader") and pet.owner_peer>0,"public identity only")
	check(s.save_game(),"save the party")
	var restored=State.new()
	if restored.load_game(SLOT):
		restored.connected_members[92]=s.connected_members[2]
		request(restored,92,"buy:hound")
		check(Pets.mine(restored.public_view(),92)=="shepherd_2" and Pets.mine(restored.public_view(),2)=="" and restored.data.companions.size()==8,"reconnect keeps the same pet")
		check(restored.data.companions.shepherd_2.fed_day==1 and restored.data.companions.shepherd_2.mode=="follow","care and follow restored")
		check(restored.public_view().companions.shepherd_2.get("owner_meal",false),"a successful meal still belongs to the returning adopter")
	else: check(false,"reload the party")
	var bad=d.companions.duplicate(true)
	bad.shepherd_2.owner=bad.shepherd.owner
	bad.shepherd_2.leader=bad.shepherd.owner
	check(not Pets.valid(bad),"duplicate owner rejected")
	bad=d.companions.duplicate(true)
	bad.shepherd.owner_meal=true
	check(not Pets.valid(bad),"a dog never fed has no personal meal")
	s.begin_five_day(60)
	Pets.grant(s.data,"dog")
	request(s,1,"buy:dog")
	check(Pets.valid(s.data.companions) and s.data.companions.size()==2 and not s.data.companions.dog.has("owner"),"old shared dog survives a new purchase")
	s.data.day=3
	request(s,2,"buy:dog")
	check(s.data.companions.size()==2,"no new purchase after closing")
	for already_bought in [false,true]:
		s.begin(70)
		s.data.erase("five_day")
		s.data.home_tasks.parcel_done=true
		s.data.neighbor_jobs={"laundry":{"paid":true},"feeding":{"accepted":true,"completed":[0,1],"paid":false}}
		if already_bought: request(s,1,"buy:hound")
		var token=s.connected_members[1]
		var before=State.Accounts.ensure(s.data,token).cents
		s.begin_wallet(token)
		s.act("job_visit","feeding",{"id":1,"token":token})
		s.end_wallet()
		request(s,1,"buy:shepherd")
		check(s.data.companions.size()==1 and Pets.personal(s.data,token)==("hound" if already_bought else "dog"),"one pet across quest and counter")
		check(State.Accounts.ensure(s.data,token).cents==before+State.Jobs.JOBS.feeding.reward*100,"quest reward stays payable")
	print("PERSONAL_PETS checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
