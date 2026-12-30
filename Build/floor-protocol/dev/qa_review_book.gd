extends SceneTree
## Only save-format fixtures. To walk the tray itself use qa_shift_tray --review
## with a *real* completed slot that contains a review sheet.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Book=State.Review
const Files=Book.Files
const Wallet=preload("res://scripts/campaign/ticket_wallet.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
var failures=[]
var count=0

func check(ok: bool,line: String):
	count+=1
	if not ok: failures.append(line); push_error(line)

func _initialize(): run.call_deferred()

func run():
	var base="user://qa-recheck-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var paths=[base,base+Files.COPY,Wallet.location(base)]
	for file in [base,base+Files.COPY]:
		for mark in ["night","route","desk","platform"]: paths.append(Book.location(file,mark))
	var ours=[]
	for path in paths:
		for tail in ["",".bak",".bak.tmp",".tmp"]:
			if FileAccess.file_exists(path+tail): quit(2); return
			ours.append(path+tail)
	examine(base)
	for path in ours:
		if FileAccess.file_exists(path): check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"scratch removed")
	print("REVIEW_BOOK ",count," / ",failures)
	quit(0 if failures.is_empty() else 1)

func stage(model,s: Dictionary):
	model.data["facility_snapshot"]=Marshalls.raw_to_base64(var_to_bytes(s))
	model.data["facility_runtime"]=Marshalls.raw_to_base64(var_to_bytes({"rng_state":129839,"metro_truth":{0:false,1:true}}))
	var mark=Book.section(s)
	var raw=JSON.stringify(model.data,"",true,true).to_utf8_buffer()
	check(model.save_game() and Book.keep(model,mark,raw),"authored "+mark+" on "+model.save_path.get_file())

func examine(base: String):
	var copy=base+Files.COPY
	var m=State.new()
	m.save_path=base; m.begin(8729)
	m.FiveDay.enter(m,"D5-05")
	m.data.five_day.world={"refuge_radio":{"started":0.,"announced":false,"receipts":{}}}
	m._checkpoint()
	var reader=State.new()
	var album=Book.new()
	check(m.save_game() and not album.open(reader,base),"live entries never unlock the book")
	var first=Files.imprint(Book.location(base,"night"))
	m.data.five_day.done.wire=true
	check(first[0]!=null and m.save_game() and first==Files.imprint(Book.location(base,"night")),"keep the first blank choice, not a later reading")
	m.transition("facility")
	var s={"campaign_mode":true,"monsters":[],"containers":{},"section_file":{"matched":19.2}}
	stage(m,s)
	s.section_file.merge({"opened":21.,"entered":34.,"at_desk":42.,"offer":{"actor":2},"last_call":true})
	var ready=s.duplicate(false)
	File.reset_transient(ready)
	check(s.section_file.has("offer") and not ready.section_file.has("offer") and not ready.section_file.has("last_call"),"retire only the copy's half-press")
	stage(m,ready)
	s.section_file.choice="sign"
	s.metro={"stage":"arriving","cycle":1,"facts":{"sign":"south"},"verified":{},"escort":-1,"inspected":{},"actors":[{"id":0,"sample":[]},{"id":1,"sample":[]}]}
	stage(m,s)
	s.metro.actors[0].sample=[1,3,5,7,9,11]
	check(Book.section(s)=="","used paper is not a fresh arrival")
	m.data.stage="complete"
	m.data.facility_closeout={"registered_aboard":1,"transfer_aboard":1,"train_checks":3,"finale":"standin","counterfoil":"sign"}
	check(m.save_game(),"final receipt")
	var sealed=Files.imprint(base)
	if not album.open(reader,base) or album.primary.size()!=3 or album.primary.any(func(p): return p.is_empty()):
		check(false,"all three real leaves must decode")
		return
	check(album.primary.map(func(p): return p.mark)==Book.ORDER,"only earned pages")
	check(album.reopen(reader,album.primary[0],false)=="" and Book.night(reader.data) and not reader.data.evidence.has("line_brake"),"rewind before the broadcast without a free rescue")
	check(Files.paths(copy)==Files.paths(base) and Files.paths(Files.paths(base)[1]+Files.COPY)==Files.paths(base),"same three volumes even from another side copy")
	var now=Files.imprint(copy)
	check(album.reopen(reader,album.primary[1],true)==Book.STALE,"old picker cannot rewrite the working page")
	check(album.open(reader,copy) and album.blocked and album.continuation.has("mark"),"reopen the original from its working path")
	check(album.reopen(reader,album.continuation,false)=="" and Files.imprint(copy)==now,"continue costs no save")
	check(album.reopen(reader,album.primary[1],false)!="" and Files.imprint(copy)==now,"replacement requires confirmation")
	check(album.reopen(reader,album.primary[1],true)=="" and Book.section(Book.physical(reader.data))=="desk","choose a new signature")
	var branch=State.new()
	branch.save_path=copy
	if not branch.load_game(): check(false,"branch readable"); return
	branch.fact("line_brake","qa","接通")
	branch.fact("line_receipt","qa","交班")
	stage(branch,ready)
	check(album.open(reader,base) and not album.alternatives[1].is_empty() and album.alternatives[1].note!=album.primary[1].note,"last review is available but cannot backfill the original")
	check(album.reopen(reader,album.primary[2],true)=="" and Book.physical(reader.data).section_file.get("choice")=="sign","preserve the actual original signature")
	check(bytes_to_var(Marshalls.base64_to_raw(reader.data.facility_runtime)).metro_truth=={0:false,1:true},"private identity restored")
	check(sealed==Files.imprint(base) and first==Files.imprint(Book.location(base,"night")),"both original saves and the original radio leaf are unchanged")
	var never=Wallet.Close.loss({"result":"failed","metro":{"stage":"ambush"}})
	check(never.is_empty() and Wallet.store(base,never) and Wallet.read(base).is_empty(),"wrong train alone never issues a ticket")
	check(Wallet.store(base,{"finale":"south","awarded":false}) and Wallet.read(base).is_empty(),"do not award incomplete receipts")
	for key in Wallet.ORDER:
		var slip={"finale":key,"awarded":true,"subject":"小许","secret":"not on the ticket"}
		check(Wallet.store(copy,slip) and Wallet.store(base,slip),"idempotent ticket "+key)
		if key=="companion": check(not Wallet.won(Wallet.read(base)),"two losses do not unlock review")
	var ticket=Wallet.read(Files.paths(base)[2])
	check(ticket.size()==6 and not ticket.south.has("secret") and Wallet.won(ticket),"separate slots share only the local stubs")
	check(album.open(reader,base),"read the finished book a final time")
	var changed=FileAccess.open(Book.location(base,"desk"),FileAccess.WRITE)
	changed.store_string("{}"); changed.close()
	check(album.reopen(reader,album.primary[1],true)==Book.STALE,"replacing a real leaf aborts the operation")
	check(album.open(reader,base) and album.primary[1].mark=="route","report the real fallback, never pretend the counter is available")
	m.data.evidence_album="another-shift"
	check(m.save_game() and album.reopen(reader,album.primary[0],true)==Book.STALE,"discard a stale view after slot replacement")
	check(album.open(reader,base) and album.primary.all(func(p): return p.is_empty()) and album.continuation.is_empty(),"a new case with the same seed inherits no sheets")
