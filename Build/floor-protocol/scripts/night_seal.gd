extends RefCounted
## Rubber die in a 100-unit circle. Reuse the same mark on the original,
## the index and the short receipt. No font fallback for pictograms.
static func stamp(c: Control,id: String,at: Vector2,radius: float,ink: Color,turn=0.):
	c.draw_set_transform(at,turn,Vector2.ONE*radius/50.)
	c.draw_circle(Vector2.ZERO,48,ink,false,3.5,true)
	c.draw_arc(Vector2.ZERO,41.,-.36,PI-.57,56,ink,1.8,true)
	c.draw_arc(Vector2.ZERO,41.,PI-.36,TAU-.57,56,ink,1.8,true)
	var line=func(coords: Array):
		var points=PackedVector2Array()
		for i in range(0,coords.size(),2): points.append(Vector2(coords[i],coords[i+1]))
		c.draw_polyline(points,ink,4.,true)
	var ring=func(x,y,r): c.draw_circle(Vector2(x,y),r,ink,false,4.,true)
	var dot=func(x,y,r): c.draw_circle(Vector2(x,y),r,ink,true,-1.,true)
	match id:
		"cup":
			line.call([-22,-8,16,-8,13,18,-18,18,-22,-8])
			line.call([16,-6,25,-6,25,4,15,9])
			line.call([-24,24,20,24])
			for x in [-12,0,12]: line.call([x,-15,x-3,-21,x,-28])
		"signature":
			line.call([-21,15,-14,-3,9,-26,22,-13,-1,10,-21,15,-9,3])
			line.call([4,-20,16,-8]); line.call([-19,24,21,24])
		"echo":
			line.call([-16,24,-16,-23,13,-28,13,25,-22,25])
			dot.call(4,3,3); line.call([20,-9,26,-14]); line.call([20,0,30,0]); line.call([20,9,26,14])
		"dog":
			for p in [Vector2(-22,-6),Vector2(-8,-19),Vector2(8,-19),Vector2(22,-6)]: dot.call(p.x,p.y,6)
			line.call([-16,9,-6,-1,6,-1,16,9,18,18,13,23,0,20,-13,23,-18,18,-16,9])
		"pizza":
			line.call([-24,-14,-14,-22,0,-25,14,-22,24,-14,0,29,-24,-14,-10,-16,10,-16,24,-14])
			for p in [Vector2(-7,-6),Vector2(7,-6),Vector2(0,7)]: dot.call(p.x,p.y,3.5)
		"mask":
			line.call([-21,-21,21,-21,18,10,0,28,-18,10,-21,-21])
			for x in [-9,9]: dot.call(x,-6,4)
			line.call([-12,4,0,12,12,4])
		"line":
			line.call([-32,0,-20,0,-14,-19,-5,15,4,-6,12,0,31,0]); line.call([18,-24,-18,25])
		"mirror":
			c.draw_arc(Vector2(0,-4),21,0,TAU,60,ink,4.,true)
			line.call([-11,-2,3,-16]); line.call([-10,9,11,-12]); line.call([0,18,0,26]); line.call([-12,26,12,26])
		"landing":
			line.call([-24,-8,-12,-23,0,-8]); line.call([0,8,12,23,24,8])
			line.call([-25,23,24,-23])
		"umbrella":
			c.draw_arc(Vector2(0,3),26,PI,TAU,48,ink,4.,true)
			line.call([-28,4,-14,0,0,4,14,0,28,4]); line.call([0,-29,0,24,6,28,12,23,12,17])
		"silence":
			line.call([-20,15,-15,5,-14,-11,-7,-19,7,-19,14,-11,15,5,20,15,-20,15])
			dot.call(0,22,4); dot.call(0,-24,3); line.call([24,-22,-24,22])
		"dodge":
			for x in [-15,5]: line.call([x,-21,x+16,0,x,21])
		"callback":
			line.call([-24,-10,-24,-17,-12,-22,12,-22,24,-17,24,-10,14,-10,10,-15,-10,-15,-14,-10,-24,-10])
			line.call([-21,21,-18,3,-10,-4,10,-4,18,3,21,21,-21,21]); ring.call(0,8,6)
		"aunt":
			ring.call(-8,-10,9); ring.call(13,-7,7)
			line.call([-25,17,-22,8,-12,3,-4,3,6,8,9,20]); line.call([8,4,19,4,25,11,25,18])
		"pane":
			line.call([-20,-24,20,-24,20,24,-20,24,-20,-24])
			line.call([5,-23,-5,-6,4,0,-10,24]); line.call([3,0,19,9])
		"parcel":
			line.call([0,-26,24,-12,24,13,0,26,-24,13,-24,-12,0,-26])
			line.call([-24,-12,0,2,24,-12]); line.call([0,2,0,26]); line.call([-12,-19,12,-5,12,5])
		"shoes":
			for x in [-12,12]:
				var y=6 if x>0 else -6
				line.call([x-6,y+6,x-9,y-12,x-5,y-19,x+4,y-19,x+8,y-12,x+6,y+6,x-6,y+6])
				line.call([x-6,y+14,x+6,y+14])
		"tracks":
			line.call([-26,-17,26,-17,26,17,-26,17,-26,-17])
			for x in [-13,13]: ring.call(x,-3,6)
			line.call([-16,17,-11,10,11,10,16,17])
		"brake":
			ring.call(0,2,22); line.call([0,-26,0,-32]); line.call([-8,-31,8,-31])
			line.call([0,-14,0,2,12,7])
		"early":
			line.call([0,-26,27,20,-27,20,0,-26]); line.call([0,-8,0,6]); dot.call(0,13,2.5)
		"proof":
			line.call([-16,-24,18,-24,18,22,-16,22,-16,-24])
			line.call([-9,-10,10,-10]); line.call([-10,4,-3,11,11,-3])
		"breakfast":
			line.call([-27,0,27,0,23,10,13,19,-13,19,-23,10,-27,0]); line.call([-13,25,13,25])
			line.call([1,-1,22,-25]); line.call([-9,-1,9,-30])
		"clean":
			line.call([0,-27,22,-18,19,9,0,27,-19,9,-22,-18,0,-27])
			line.call([-11,0,-2,10,13,-8])
		"home":
			line.call([-28,1,0,-24,28,1]); line.call([-19,-6,-19,22,19,22,19,-6]); line.call([-6,22,-6,5,6,5,6,22])
		_:
			line.call([-28,0,-15,-10,0,-14,15,-10,28,0,15,10,0,14,-15,10,-28,0])
			dot.call(0,0,8)
	c.draw_set_transform(Vector2.ZERO)
