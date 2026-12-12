extends Resource
## Shared meshes/materials are serialized once across all pieces in this resource.
@export var shell: PackedScene
@export var pieces: Array[PackedScene]=[]
@export var parents: Array[NodePath]=[]
@export var source_nodes=0
