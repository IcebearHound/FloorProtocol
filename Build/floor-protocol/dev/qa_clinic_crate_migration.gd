extends SceneTree
## Production one-time flag-save migration. Identity maps are fixtures, not ENet.
const Physical=preload("res://scripts/campaign/physical_items.gd")
class Authority extends RefCounted:
	var authority=true
class Model extends RefCounted:
	var data={}
	var wallet_actor=""
class Chapter extends RefCounted:
	var game=Authority.new()
	var model=Model.new()
	var member_tokens={}
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks.append({"pass":ok,"title":title})
	if not ok: failures.append(title); push_error(title)
func total(c,key: String) -> int:
	var amount=0
	for bag in c.model.data.get("physical_items",{}).get("bags",{}).values(): amount+=int(bag.get(key,0))
	return amount
func run():
	for count in [1,2,4,8]:
		for scenario in ["uncollected","carried","loaded","delivered","old_missing_load_flag","current_empty","current_teammate","current_loaded_duplicate","current_delivered_duplicate"]:
			var c=Chapter.new()
			for id in range(1,count+1): c.member_tokens[id]="owner-"+str(id)
			var token=c.member_tokens[count]; c.model.wallet_actor=token
			var state={"collected":scenario!="uncollected","delivered":scenario in ["delivered","current_delivered_duplicate"],"crate_loaded":scenario in ["loaded","delivered","current_loaded_duplicate","current_delivered_duplicate"]}
			if scenario=="old_missing_load_flag": state.erase("crate_loaded")
			c.model.data={"funds":12.0,"supplies":{"water":2},"five_day":{"event":"D3-02","items":{},"world":{"clinic":state.duplicate(true)}}}
			var expected=1 if scenario in ["carried","old_missing_load_flag","current_teammate"] else 0
			if scenario.begins_with("current_"):
				c.model.data.physical_items={"migrated":true,"bags":{c.member_tokens[1]:{"clinic_crate":1 if scenario=="current_teammate" else 2 if scenario.ends_with("duplicate") else 0}}}
			var world_before=c.model.data.five_day.world.duplicate(true)
			Physical.reconcile(c,count)
			check(total(c,"clinic_crate")==expected,"one original crate across "+str(count)+" identities: "+scenario)
			check(c.model.data.five_day.world==world_before and c.model.data.funds==12 and total(c,"water")==2,"migration preserves world, money and water: "+str(count)+"/"+scenario)
			var before=c.model.data.physical_items.duplicate(true); Physical.reconcile(c,count)
			check(c.model.data.physical_items==before,"repeated migration never creates more crates: "+str(count)+"/"+scenario)
			if scenario=="current_teammate": check(int(Physical.owned(c.model.data,1).get("clinic_crate",0))==1 and (count==1 or int(Physical.owned(c.model.data,count).get("clinic_crate",0))==0),"current teammate keeps original ownership without reassignment: "+str(count))
			if scenario=="uncollected":
				var ward=preload("res://scripts/campaign/five_day_clinic.gd").new()
				ward.c=c
				ward.effect("D3-02","cargo",{"id":count})
				Physical.effect({"c":c},"D3-02","cargo",count)
				check(c.model.data.five_day.world.clinic.crate_loaded and total(c,"clinic_crate")==0,"buckling the box never grants a second copy: "+str(count))
				Physical.reconcile(c,1)
				check(total(c,"clinic_crate")==0 and total(c,"water")==2,"another identity cannot reclaim secured cargo: "+str(count))
			c.member_tokens.clear(); c.model.data.clear()
	var output=OS.get_environment("FLOOR_PROTOCOL_CLINIC_MIGRATION_RESULT")
	if output.is_empty(): output="user://qa-clinic-migration.json"
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify({"checks":checks.size(),"failures":failures,"details":checks,"scope":"Production one-time flag-save migration with 1/2/4/8 identity dictionaries. Not ENet, actual old user saves or full campaign acceptance."},"\t"))
	print("CLINIC_CRATE_MIGRATION ",checks.size()," checks; ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
