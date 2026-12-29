extends Resource
# Always serialize the baker's version. A missing field in an older file
# must not silently acquire the new format when its script is updated.
@export var version=0
@export var renderer=""
@export var inputs: Dictionary={}
@export var maps: Dictionary={}
