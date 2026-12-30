extends "res://scripts/campaign/neighborhood_package.gd"
@export var motion_libraries: Dictionary={}
@export var cast_profiles: Dictionary={}
@export var geometry_cuts: Dictionary={}
@export var geometry_inputs: Array=[]
@export var fitting_patterns: Dictionary={}
# Shared immutable props only; no player, animation or audio playback state.
@export var entry_props: Dictionary={}
@export var pages: PackedStringArray=[]
# The old index streamed two pages before the props. A new bake can
# identify more geometry that is safe to read while scripts compile.
@export var geometry_prefix=-1
@export var geometry_tail: PackedInt32Array=[]

# For each physical page, store the original slot of each packed scene.
# Readers are per loading attempt: cancelling one cannot affect a retry.
@export var page_slots: Array[PackedInt32Array]=[]
# In authored order, not physical page order. Only parity-checked native
# bakes provide this plan. Older indexes retain their NodePath route.
@export var parent_slots: PackedInt32Array=[]

class PageReader:
	var index
	var next=0
	# Slots are dense and known at bake time. Avoid allocating a dictionary
	# entry and a [scene, parent] pair for every piece in the street.
	var pieces: Array[PackedScene]=[]
	var parents: Array[NodePath]=[]
	var mounted: Array[Node]=[]

	func _init(source,root: Node):
		index=source
		if root and not source.parent_slots.is_empty(): mounted.append(root)
		var count=0
		for slots in source.page_slots: count+=slots.size()
		pieces.resize(count)
		if mounted.is_empty(): parents.resize(count)

	func ordered(page,number: int):
		if not page or page.parents.size()!=page.pieces.size(): return null
		if index.page_slots.is_empty(): return page if index.parent_slots.is_empty() else null
		if index.page_slots.size()!=index.pages.size(): return null
		if not index.parent_slots.is_empty() and index.parent_slots.size()!=pieces.size(): return null
		var slots=index.page_slots[number]
		if slots.size()!=page.pieces.size(): return null
		for i in slots.size():
			var slot=slots[i]
			if slot<next or slot>=pieces.size() or pieces[slot]!=null or page.pieces[i]==null: return null
			pieces[slot]=page.pieces[i]
			if mounted.is_empty(): parents[slot]=page.parents[i]
		var start=next
		while next<pieces.size() and pieces[next]!=null: next+=1
		if number==index.pages.size()-1 and next!=pieces.size(): return null
		var ready=preload("res://scripts/campaign/neighborhood_package.gd").new()
		ready.pieces=pieces.slice(start,next)
		if mounted.is_empty(): ready.parents=parents.slice(start,next)
		# A standalone verifier streams one page at a time without the
		# loader's resource cache. Only keep references to pending scenes.
		for i in range(start,next): pieces[i]=null
		return ready

	# No nodes live on the cached resource. An interrupted attempt drops
	# this table with its reader; a retry always starts at the new shell.
	func attach(packed: PackedScene) -> Node:
		var slot=mounted.size()-1
		if slot<0 or slot>=next: return null
		var parent=index.parent_slots[slot]
		if parent<0 or parent>slot or not is_instance_valid(mounted[parent]): return null
		var piece=packed.instantiate()
		if not piece: return null
		mounted[parent].add_child(piece)
		mounted.append(piece)
		return piece

func queue_geometry(props: Array) -> Array:
	var count=mini(2 if geometry_prefix<0 else geometry_prefix,pages.size())
	var first=mini(2,count)
	# Keep the small models responsive. Use only the spare part of the
	# story compilation window for more pages, on the same reader.
	var queue=Array(pages.slice(0,first))+props+Array(pages.slice(first,count))
	for number in geometry_tail:
		if number>count and number<pages.size(): queue.append(pages[number])
	return queue

func page_reader(root: Node=null):
	return PageReader.new(self,root)
