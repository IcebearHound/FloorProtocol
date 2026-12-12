extends Node3D
## Original injury walk and fall clips layered on the indexed chicken model.
@export var elapsed=0.0
@export var fallen=false
var bird: Node3D
func _ready():
	bird=load("res://assets/five-day/chicken.scn").instantiate(); add_child(bird)
func present(at: float,down: bool):
	elapsed=at; fallen=down
	if not is_instance_valid(bird): return
	bird.rotation=Vector3(.07*sin(at*5),.04*sin(at*6),PI/2 if down else .11*sin(at*7))
	bird.position=Vector3(0,.13 if down else .012*absf(sin(at*7)),0)
