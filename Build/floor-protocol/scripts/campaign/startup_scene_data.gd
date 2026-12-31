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
# Only store one map-local centroid per page. The builder drops per-piece positions.
var piece_centers=PackedVector3Array()
@export var page_centers: PackedVector3Array=[]

# For each physical page, store the original slot of each packed scene.
# Readers are per loading attempt: cancelling one cannot affect a retry.
@export var page_slots: Array[PackedInt32Array]=[]
# In authored order, not physical page order. Only parity-checked native
# bakes provide this plan. Older indexes retain their NodePath route.
@export var parent_slots: PackedInt32Array=[]

class PageReader:
	var index
	var next=0
	var received={}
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
		if number<0 or number>=index.pages.size() or received.has(number): return null
		received[number]=true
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
		if received.size()==index.pages.size() and next!=pieces.size(): return null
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

# Keep page zero as the parent anchor. Give two pages near the saved
# position priority before following the tree's dependencies.
func nearest_pages(numbers: Array,focus: Variant) -> Array:
	if not focus is Vector3 or page_centers.size()!=pages.size() or page_slots.size()!=pages.size(): return numbers
	var distances=[]
	for i in numbers:
		var delta=page_centers[i]-focus
		distances.append([-1. if i==0 else delta.length_squared(),i])
	distances.sort_custom(func(a,b): return a[1]<b[1] if a[0]==b[0] else a[0]<b[0])
	var result=[]
	for pair in distances: result.append(pair[1])
	return result

# Regional pages group shared resources, not consecutive tree slots. Read
# the page that can unblock PageReader.next first. Only the IO order changes:
# ordered() still checks every slot and publishes an authored prefix.
func assembly_order(numbers: Array,focus: Variant) -> Array:
	if page_slots.size()!=pages.size(): return numbers
	var priority=[]
	if focus is Vector3 and page_centers.size()==pages.size():
		priority=nearest_pages(numbers,focus).slice(0,3)
	var first_slot={}
	var rest=[]
	for number in numbers:
		if number in priority: continue
		var slots=page_slots[number]
		if slots.is_empty(): return numbers
		var first=slots[0]
		for slot in slots: first=mini(first,slot)
		first_slot[number]=first
		rest.append(number)
	rest.sort_custom(func(a,b): return first_slot[a]<first_slot[b])
	return priority+rest

func read_order(focus: Variant) -> Array:
	return assembly_order(range(pages.size()),focus)

func queue_geometry(props: Array,focus: Variant=null) -> Array:
	var count=mini(2 if geometry_prefix<0 else geometry_prefix,pages.size())
	var safe=range(count)
	for number in geometry_tail:
		if number>count and number<pages.size(): safe.append(number)
	var queue=[]
	for number in assembly_order(safe,focus): queue.append(pages[number])
	var first=mini(2,count)
	return queue.slice(0,first)+props+queue.slice(first)

func page_reader(root: Node=null):
	return PageReader.new(self,root)
