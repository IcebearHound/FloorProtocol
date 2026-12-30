extends SceneTree
## Evaluate the departure and its independent mementos, not the live train.
## A replay, a power loss or an optional rescue must not rewrite the exit.
const Receipt=preload("res://scripts/campaign/facility_closeout.gd")
const Line=preload("res://scripts/campaign/night_line.gd")
const Roll=preload("res://scripts/campaign/operator_roll.gd")
const ROUTES={"":"south","withdraw":"erased","sign":"standin","retire":"off_duty"}
const DEPARTURE={"train_checks":3,"registered_aboard":2,"transfer_aboard":1,"signature_refused":1,"trains_declined":2}
const SUBJECT={"name":"林小满","serial":"S-521","appearance":"cast/psx/Character_Female_04"}
var failed=0

func expect(match_ok: bool,detail: String):
	if match_ok: return
	failed+=1
	push_error(detail)

func crossing(decision: String,meal: String,line: String):
	var trace=decision+"/"+meal+"/"+line
	var state={"elapsed":737.5,"supplies_used":2,"section_file":{},"spare_09":{"at":67.8,"spent":219.2},"shift_grade":Receipt.GRADES[1]}
	if not decision.is_empty(): state.section_file.choice=decision
	var raw=Receipt.at_completion(DEPARTURE,state)
	var story={"codes":{"parcel":"538814"},"night_line":{},"branches":{}}
	var evidence={"morning_log":{}}
	if not meal.is_empty(): evidence["morning_"+meal]={}
	if not line.is_empty(): evidence.line_receipt={}
	if line in ["seam","window"]:
		evidence.line_brake={}
		evidence.line_verified={}
		if line=="seam": story.branches.donation="donate"
	elif line=="office":
		evidence.line_parcel={}
		story.night_line.parcel=Line.channel(story,"parcel")
	var data={"stage":"complete","evidence":evidence,"facility_closeout":raw,"five_day":story,"replacement":SUBJECT}
	var before=data.duplicate(true)
	state.section_file.choice="withdraw" if decision!="withdraw" else "retire"
	var page=Receipt.present(data)
	var tag=ROUTES[decision]
	expect(raw.get("finale")==tag and page.finale==tag and page.finale_title==Receipt.TITLES[tag] and page.awarded and page.premiere,trace+" primary")
	expect(page.grade==Receipt.GRADES[1] and page.get("subject")==SUBJECT.name and page.ninth=={"on":67,"off":219},trace+" rider and ninth")
	expect(page.get("keepsake","")== (meal if line.is_empty() else line),trace+" physical keepsake")
	expect(page.get("breakfast","")==meal and (meal.is_empty() or page.serial=="521"),trace+" meal independent of the line")
	if line=="seam": expect(("明天不用来接班了" in page.postscript)==(decision=="retire"),trace+" cloth message")
	var again=Receipt.present(JSON.parse_string(JSON.stringify(data)))
	again.premiere=false
	expect(again.awarded and again.finale==tag and data==before,trace+" re-open without changing title or save")

func old_and_partial():
	for choice in ["sign","withdraw"]:
		var old=Receipt.present({"facility_closeout":{"counterfoil":choice}})
		expect(not old.premiere and old.awarded and old.finale==ROUTES[choice],"legacy counterfoil "+choice)
	var empty=Receipt.present({})
	expect(not empty.awarded and not empty.premiere and empty.finale=="south","no forged award on an empty archive")
	for key in ["registered_aboard","transfer_aboard","train_checks","finale"]:
		var raw=DEPARTURE.duplicate()
		raw.counterfoil="retire"
		raw.finale="off_duty"
		raw.erase(key)
		var page=Receipt.present({"facility_closeout":raw})
		expect(not page.premiere and page.finale!="off_duty","retirement cannot be inferred without "+key)
	expect(Receipt.at_completion({},{"section_file":{"choice":"sign"}}).is_empty(),"no receipt from a rolling autosave")

func failures():
	var state={"result":"failed","replacement":SUBJECT,"metro":{"stage":"ambush"}}
	expect(Receipt.loss(state).is_empty(),"wrong train without an impostor is a regular retry")
	state.metro.finale="companion"
	var page=Receipt.loss(state)
	expect(page.finale=="companion" and page.subject==SUBJECT.name and page.appearance==SUBJECT.appearance and page.serial==SUBJECT.serial,"wrong escort")
	state={"five_day":{"failure":"false_platform_local"}}
	expect(Receipt.loss(state).is_empty(),"one player out of the vote cannot end the party")
	state.five_day.failure="false_platform"
	expect(Receipt.loss(state).finale=="early","everybody left the real platform")

func reception():
	var data={"stage":"intake","evidence":{},"five_day":{"night_line":{"carrier":"A"}}}
	expect(not Roll.pending(data),"no desk intervention without the brake")
	data.evidence.line_brake={}
	expect(Roll.pending(data),"read both lines before admitting the worker")
	data.evidence.line_verified={}
	expect(not Roll.pending(data),"interrupted registration keeps the signed correction")
	data.evidence.erase("line_verified")
	data.evidence.line_receipt={}
	expect(not Roll.pending(data),"already admitted in a legacy game")

func _initialize():
	for decision in ROUTES:
		for meal in ["","bowl","stub"]:
			for line in ["","voicemail","office","seam","window"]:
				crossing(decision,meal,line)
	old_and_partial()
	failures()
	reception()
	print("Last shift receipts: ",failed," failure(s)")
	quit(1 if failed else 0)
