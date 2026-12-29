extends "res://scripts/campaign/neighborhood_package.gd"
@export var motion_libraries: Dictionary={}
@export var cast_profiles: Dictionary={}
@export var geometry_cuts: Dictionary={}
@export var geometry_inputs: Array=[]
@export var pages: PackedStringArray=[]

# For each physical page, store the original slot of each packed scene.
# Readers are per loading attempt: cancelling one cannot affect a retry.
@export var page_slots: Array[PackedInt32Array]=[]

class PageReader:
	var index
	var next=0
	var pending={}

	func _init(source):
		index=source

	func ordered(page,number: int):
		if not page or page.parents.size()!=page.pieces.size(): return null
		if index.page_slots.is_empty(): return page # Original sequential pages.
		if index.page_slots.size()!=index.pages.size(): return null
		var slots=index.page_slots[number]
		if slots.size()!=page.pieces.size(): return null
		for i in slots.size():
			var slot=slots[i]
			if slot<next or pending.has(slot): return null
			pending[slot]=[page.pieces[i],page.parents[i]]
		var ready=preload("res://scripts/campaign/neighborhood_package.gd").new()
		while pending.has(next):
			var entry=pending[next]
			pending.erase(next)
			ready.pieces.append(entry[0])
			ready.parents.append(entry[1])
			next+=1
		if number==index.pages.size()-1 and not pending.is_empty(): return null
		return ready

func page_reader():
	return PageReader.new(self)
