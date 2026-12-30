extends Node3D
## Model coordinates share the folded feather atlas. One body surface and
## one feather surface; both take the same distance from the host.
const SIZE=2.06
const STEP=.233*SIZE*.5
const FALL=.69
@export var elapsed=0.0
@export var fallen=false
var bird: Node3D
var feathers=preload("res://scripts/campaign/flight_feathers.gd").new()
var travel=-1.
var tumble=0.

func _ready():
	bird=Node3D.new()
	bird.name="HeadlessFowl"
	add_child(bird)
	feathers.build(bird)
	bird.scale=Vector3.ONE*SIZE

func present(at: float,down: bool,metres: float,fallen_at: float):
	elapsed=at; fallen=down
	travel=metres
	tumble=smoothstep(.06,FALL,at-fallen_at) if down else 0.
	var stride=smoothstep(0.,.12,metres)
	feathers.move(bird,at,metres/SIZE,stride,tumble)
