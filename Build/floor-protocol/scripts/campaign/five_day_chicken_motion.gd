extends Node3D
## Original injury walk and fall clips layered on the indexed chicken model.
@export var elapsed=0.0
@export var fallen=false
var bird: Node3D
func _ready():
	bird=load("res://assets/five-day/chicken.scn").instantiate(); add_child(bird)

var feathers=preload("res://scripts/campaign/flight_feathers.gd").new()
var travel=-1.
var touched=-1.
var tumble=0.
var fitted=false

func present(at: float,down: bool,metres: float=-1.):
	if not is_instance_valid(bird): return
	if not fitted:
		feathers.fit(bird)
		fitted=true
	if down and not fallen:
		touched=(at-.5 if travel<0. else at)
	elif not down: touched=-1.
	elapsed=at; fallen=down
	var distance=metres if metres>=0. else at*.85
	tumble=smoothstep(0.,.43,at-touched) if down else 0.
	var stride=smoothstep(0.,.098,distance)
	feathers.move(bird,at,distance,stride,tumble)
	travel=distance
