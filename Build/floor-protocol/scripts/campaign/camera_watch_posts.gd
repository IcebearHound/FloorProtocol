extends RefCounted
## A garage recorder must survive through the evidence clip, but will be
## severed before the night watch. Never give it to a sentry.
const STREET=["post","market","diner","booth"]
const NAMES={"room0":"西卧","room1":"南卧","room2":"北卧","garage":"车库","yard":"侧院",
	"post":"驿站","market":"便利店","diner":"饭店","booth":"值班亭"}
const LABELS={"room0":"西卧室门外","room1":"南卧室门外","room2":"北卧室门外","garage":"车库出口","yard":"侧院",
	"post":"驿站雨棚","market":"便利店收银台","diner":"饭店门口","booth":"值班亭外"}

static func required(rooms: Array,people: int) -> Array:
	var list=[]
	for room in rooms: list.append("room"+str(int(room)))
	list.append_array(["garage","yard"])
	list.append_array(STREET.slice(0,people/2))
	return list

# Pair a street observer with a home observer. On odd teams the last
# resident closes the ring, rather than sitting out a two-way exchange.
# The primary beds get first refusal on the three bedroom feeds.
static func assign(housing: Dictionary,ids: Array) -> Dictionary:
	var ordered=ids.duplicate()
	ordered.sort_custom(func(a,b):
		return int(housing[str(a)].slot)<int(housing[str(b)].slot))
	var posts={}
	var spare=[]
	for id in ordered:
		var bedroom="room"+str(int(housing[str(id)].room))
		if posts.size()<ceili(ordered.size()/2.) and bedroom not in posts.values():
			posts[str(id)]=bedroom
		else: spare.append(str(id))
	if spare.size()>ids.size()/2: posts[spare.pop_front()]="yard"
	var ring={}
	var inside=posts.keys()
	for i in inside.size():
		ring[inside[i]]=posts[inside[i]]
		if i<spare.size(): ring[spare[i]]=STREET[i]
	return ring
