extends RefCounted
func run(qa,c):
	var g=qa.game; var p=g.local_player; var saved=c.model.data.duplicate(true); var position=p.position
	var partner=Node3D.new(); var id=999901; g.players[id]=partner
	p.position=qa.approaches.bed
	c.model.data.flags["d%s_judged"%c.model.data.day]=true
	partner.position=c.ORIGIN+Vector3(12,-6.4,22)
	var day=c.model.data.day
	c.perform(1,"rest","","bed")
	qa.check(c.model.data.day==day,"rest cannot strand a teammate outside overnight")
	partner.position=c.ORIGIN+Vector3(-1,0,3.5)
	c.perform(1,"rest","","bed")
	qa.check(c.model.data.day==day+1,"rest proceeds after the whole team returns home")
	c.model.data.stage="breach"; c.model.data.flags.inner_locked=false; c.public=c.model.public_view()
	p.position=c.ORIGIN+Vector3(3.6,0,-3.6); partner.position=c.ORIGIN+Vector3(5,-6.4,-4)
	c.perform(1,"retreat","","bath")
	qa.check(c.model.data.stage=="breach" and not c.model.data.flags.inner_locked,"bathroom lock rejects teammate on a different floor")
	c.model.data.stage="transfer"; c.public=c.model.public_view()
	p.position=c.targets.transport.global_position+Vector3(0,-1.3,.5); partner.position=c.ORIGIN+Vector3(-1,0,3.5)
	c.perform(1,"depart","","transport")
	qa.check(c.model.data.stage=="transfer","transport waits for teammates at the street pickup")
	g.players.erase(id); partner.free(); c.model.data=saved; c.public=c.model.public_view(); c.update_stage(); p.position=position
