extends RefCounted
## One relay on the host. Only the small public board is replicated.
## Leases, identity changes and unlatched answers never enter a save.
const Posts=preload("res://scripts/campaign/camera_watch_posts.gd")
const LEASE=.95
const SETTLE=.55
const GRACE=.25
const TITLES={"D4-02":"看清水往哪边流","D4-03":"告诉同伴你看到的方向","D4-04":"白环缩进金圈时按 E"}
const REWARDS={"D4-02":"供电已稳定 · 摄像头耗电降低 25%","D4-03":"它们在看镜头 · 砸门暂停 12 秒","D4-04":"警报已接通 · 楼下警报耗电减半"}
var board={}
var identities={}
var beats={}
var serial=0
var faults=0
var rng=RandomNumberGenerator.new()

# The main story and the live relay share one prerequisite. The saved
# channel count predates the three watch rows in the chapter catalog.
static func pending(f: Dictionary,count: int) -> bool:
	if count<2 or f.event not in TITLES: return false
	var awards=f.get("world",{}).get("preparation",{}).get("watch",{})
	if f.event=="D4-02": return int(awards.get(f.event,0))<count
	if f.get("done",{}).has("live" if f.event=="D4-03" else "clear"): return false
	return awards.has("D4-02") and not awards.has(f.event)

func reset():
	board={}; identities={}; beats={}; faults=0

func bind(event: String,posts: Dictionary,members: Dictionary):
	if board.get("event","")==event and posts==board.posts and identities==members: return
	reset()
	identities=members.duplicate()
	board={"event":event,"posts":posts.duplicate(),"live":[],"phase":"waiting","nonce":serial,
		"start":0.,"end":0.,"clues":{},"answers":{},"mirror":[],"incoming":{},"reason":""}

func release(peer: String):
	beats.erase(peer)
	if board.is_empty(): return
	board.live.erase(peer)
	if board.phase in ["read","shut"]:
		board.phase="waiting"; board.answers={}; board.reason="信号断了 · 等全员重新接入"

func heartbeat(peer: String,key: String,identity: String,now: float):
	if board.is_empty() or not board.posts.has(peer): return
	if key!=board.posts[peer] or identity!=identities[peer] or identity.is_empty():
		release(peer); return
	var beat=beats.get(peer,{})
	if beat.is_empty() or now-beat.last>LEASE or now<beat.last:
		release(peer)
		beats[peer]={"first":now,"last":now}
		return
	beat.last=now
	if now-beat.first>=SETTLE and peer not in board.live: board.live.append(peer)

func advance(now: float):
	if board.is_empty(): return
	for peer in beats.keys():
		if now-beats[peer].last>LEASE or now<beats[peer].last: release(peer)
	if board.phase=="fault" and now>=board.end: board.phase="waiting"
	if board.phase=="waiting" and board.live.size()==board.posts.size() and not board.get("approaching",false):
		begin(now)
	elif board.phase in ["read","shut"] and now>board.end+GRACE:
		fail_round(now,"超时 · 它贴上来了")

func begin(now: float):
	serial+=1
	board.nonce=serial; board.phase="read"; board.start=now; board.answers={}; board.reason=""
	board.clues={}; board.mirror=[]; board.incoming={}
	var seats=board.posts.keys()
	# One anomalous flow is guaranteed. A sighting at night is independent:
	# the person indoors cannot infer the street direction from their print.
	var offset=rng.randi_range(0,seats.size()-1)
	var half=rng.randi_range(1,seats.size()-1)
	board.end=now+13.+minf(6.,faults*1.5)
	if board.event=="D4-04":
		board["width"]=2.65+minf(2.,faults*.55)
		board.end=now+3.6+board.width
	for i in seats.size():
		var peer=seats[(offset+i)%seats.size()]
		if board.event=="D4-04":
			board.clues[peer]=now+2.1+1.5*i/(seats.size()-1)
		elif board.event=="D4-03": board.clues[peer]=rng.randi_range(0,1)
		else:
			board.clues[peer]=int(i<half)

func fail_round(now: float,reason: String,peer: String=""):
	faults+=1; board.phase="fault"; board.reason=reason
	if not peer.is_empty(): board.reason=Posts.NAMES[board.posts[peer]]+" · "+reason
	board.start=now; board.end=now+2.35

# The next station must shutter the approach seen by its neighbour,
# not the side on which the previous apparition touched its own glass.
func handoff(now: float):
	var seats=board.posts.keys()
	var flip=rng.randi_range(0,1)
	for i in seats.size():
		var peer=seats[i]; var previous=seats[i-1]
		board.incoming[peer]={"from":board.posts[previous],"side":board.answers[previous]}
		if (i+flip)%2==1: board.mirror.append(peer)
	serial+=1
	board.nonce=serial; board.phase="shut"; board.start=now; board.end=now+11.+minf(6.,faults*1.5)
	board.answers={}

func answer(peer: String,key: String,identity: String,nonce: int,side: int,now: float):
	if board.is_empty() or board.phase not in ["read","shut"] or board.nonce!=nonce: return
	if side not in [0,1] or not board.posts.has(peer) or board.posts[peer]!=key or identities[peer]!=identity: return
	advance(now)
	if board.phase not in ["read","shut"] or board.nonce!=nonce or peer not in board.live or board.answers.has(peer): return
	if now<board.start+.4: return
	if board.event=="D4-04":
		if side!=1: return
		var hit=board.clues[peer]
		if now<hit-.08 or now>hit+board.width+GRACE:
			fail_round(now,"按早了，等白环缩进金圈" if now<hit else "按晚了，等下一次",peer)
			return
	elif board.phase=="shut":
		var incoming=board.incoming[peer].side
		if side!=(1-incoming if peer in board.mirror else incoming):
			fail_round(now,"封反了，它在另一边",peer)
			return
	elif side!=board.clues[peer]:
		fail_round(now,"水流方向选反了" if board.event=="D4-02" else "报错了方向",peer)
		return
	board.answers[peer]=side
	if board.answers.size()<board.posts.size(): return
	if board.event=="D4-03" and board.phase=="read": handoff(now)
	else: board.phase="sealed"
