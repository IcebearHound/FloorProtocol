extends RefCounted
## One store per journey. The platform, every spectator camera and the
## cut share imported assets, never mutable poses, surfaces or crew.
const Paper=preload("res://scripts/campaign/night_print.gd")
const Stock=preload("res://scripts/campaign/night_stock.gd")
const DIRECTORY="res://assets/last_service/"
const READY=["Mask","Shirt","Face","Veil","Steel","Chipped","Tiles","Stone","Track","Print","Lime","Linen","Stamp"]
const FIRST=["hooks","bride","veil","lamp","flood","car","bench","doors","platform","threshold","door","exit",
	"collector","visor","collector_arm","turn_door","duct","interlock","shutter","handle",
	"bore","runaway","block_signal","darkroom","enlarger","drying","halo","emulsion","proof"]
const CONTACT="res://assets/plus_one/contact.glb"
var library={}
var cursor=0
var pending=""

func file(key: String) -> String:
	return DIRECTORY+key+".glb"

func collect():
	if pending.is_empty(): return
	var asset=ResourceLoader.load_threaded_get(pending)
	if asset: library[pending]=asset
	pending=""

# Decode one resource at a time during E-02. Build no background scene tree.
func warm():
	if not pending.is_empty():
		if ResourceLoader.load_threaded_get_status(pending)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		collect()
	var insert=cursor-READY.size()-FIRST.size()
	if insert>Paper.PAPERS.size(): return
	var path: String
	if insert==Paper.PAPERS.size(): path=CONTACT
	elif insert>=0: path=Paper.Press.STOCK%Paper.PAPERS[insert]
	elif cursor>=READY.size(): path=file(FIRST[cursor-READY.size()])
	else: path=Stock.TABLE[READY[cursor]][0]
	cursor+=1
	if not library.has(path) and ResourceLoader.load_threaded_request(path)==OK:
		pending=path

func fetch(path: String) -> Resource:
	if path==pending: collect()
	if not library.has(path): library[path]=load(path)
	return library[path]

func release():
	collect()
	library.clear()
	cursor=0
