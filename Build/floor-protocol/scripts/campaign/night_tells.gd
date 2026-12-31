extends RefCounted
## The timetable selects an incident. Each observer discovers it through
## their own camera. Neither a look nor a spectator can change the route.
enum { OPEN, SIDE, BACK }
# At the threshold, then further inside. Never depend on the passenger
# being able to see the end of a bench from the yellow line.
const CARS={
	"hooks":[["tug","rail",OPEN],["short","stitch",SIDE],["third","rail",BACK],
		["lift","stitch",OPEN],["twist","reel",BACK]],
	"veil":[["thread","brocade",OPEN],["twins","umbrella",BACK],["knot","reel",SIDE],
		["thread","umbrella",SIDE],["twins","brocade",OPEN]],
	"flood":[["rain","wet",OPEN],["drip","waterline",BACK],["ceiling","wet",SIDE],
		["drip","mist",SIDE],["rain","waterline",BACK]]
}
# In order: one wrong word, one light too many/few, one odd lamp,
# a changing inscription, or a light that changes while out of sight.
const STOPS={
	"ward":["breath","fold","turn","pulse","lift"],
	"kiln":["embers","pulse","scorch","breath","sparks"],
	"claim":["lost","copies","turn","parcel","fold"],
	"switch":["slide","turn","pulse","reverse","slide_papers"],
	"print":["copies","negative","fold","double","reverse"]
}
const ANGLES=[SIDE,BACK,SIDE,SIDE,BACK]

# Shuffle once per kind, then deal without replacement. A circuit is
# derived from saved progress, not global RNG or number of render calls.
static func draw(seed_value: int,kind: String,lap: int) -> Dictionary:
	if kind=="safe": return {}
	var car=CARS.has(kind)
	var deck=CARS if car else STOPS
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value*31+deck.keys().find(kind)+(1 if car else 9)
	var order=[0,1,2,3,4]
	for i in range(order.size()-1,0,-1):
		var k=rng.randi_range(0,i)
		var swap=order[k]; order[k]=order[i]; order[i]=swap
	var index=order[lap%order.size()]
	var side=1 if (rng.randi_range(0,1)+lap)%2 else -1
	if car:
		var entry=deck[kind][index]
		return {"near":entry[0],"trim":entry[1],"look":entry[2],"side":side}
	# Vary the pairing as well: a lost umbrella is not a code for a
	# particular lamp. In the deceptive first-match case the glass
	# behind the passenger changes before they turn back to the sign.
	var prop=deck[kind][(index+rng.randi_range(0,4))%5]
	var pane=rng.randi_range(1,3) if index==4 else 0
	return {"defect":index,"prop":prop,"look":ANGLES[index],"side":side,"pane":pane}

var front=Vector3.ZERO
var furthest=OPEN
var initial_x=0.

# Arm on a real first look, not a passenger arriving with their back to
# the car. Latch the change off-axis so it is still there on the way back.
func watch(facing: Vector3,towards: Vector3,x: float):
	if furthest==BACK: return
	var flat=Vector3(facing.x,0,facing.z).normalized()
	if front==Vector3.ZERO:
		if absf(facing.y)>.63 or flat.dot(Vector3(towards.x,0,towards.z).normalized())<.85: return
		front=flat
		initial_x=x
		return
	if absf(facing.y)>.92: return
	var angle=front.dot(flat)
	if angle<-.5: furthest=BACK
	elif angle<.46 or absf(x-initial_x)>.84: furthest=SIDE
