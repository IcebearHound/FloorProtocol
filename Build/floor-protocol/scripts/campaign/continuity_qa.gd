extends RefCounted

func run(qa,c,story):
	var g=qa.game; var host=g.local_player
	var actor=load("res://scripts/staff_avatar.gd").new(); g.add_child(actor)
	actor.build(false,0,c.RESIDENT_SKINS[0])
	var area=Area3D.new(); area.name="Conversation"; actor.add_child(area)
	actor.change_appearance("cast/psx/Character_17_Police")
	await g.get_tree().process_frame
	qa.check(is_instance_valid(area) and area.get_parent()==actor,"costume preserves live conversation anchor")
	actor.queue_free()
	var first="qa-first-identity".sha256_text(); var second="qa-second-identity".sha256_text()
	c.member_tokens[888]=first.sha256_text(); g.roster[888]={"name":"甲","role":2,"skin":""}; g._spawn_player(888)
	c.member_tokens[889]=second.sha256_text(); g.roster[889]={"name":"乙","role":1,"skin":""}; g._spawn_player(889)
	qa.check(not c.token_available(890,first),"duplicate live token rejected before identity restore")
	qa.check(c.token_available(890,"unique-third-token".sha256_text()),"unrelated live identities do not block legitimate reconnect")
	var other=g.players[888]; other.position=Vector3(4,0,4); other.supplies.aid=2; other.battery=43; other.captured=true
	g.state.case_carrier=888; g.state.case_pos=other.position; g.state.case_ground=false
	story.checkpoint()
	g.players.erase(888); g.roster.erase(888); other.queue_free()
	g.roster[890]={"name":"甲","role":2,"skin":""}; g._spawn_player(890); c.member_tokens[890]=first.sha256_text()
	qa.check(story.restore(),"facility snapshot restores after peer id changes")
	qa.check(g.state.case_carrier==890 and not g.state.case_ground,"unique case follows token to new peer id")
	qa.check(g.players[890].supplies.aid==2 and g.players[890].battery==43 and g.players[890].captured,"inventory battery and custody survive peer remapping")
	qa.check(g.players[890].position==Vector3(4,0,4),"restored player uses saved physical position")
	g.players[890].supplies.aid=1; story.checkpoint()
	var absent=g.players[890]; g.players.erase(890); g.roster.erase(890); absent.queue_free()
	qa.check(story.restore() and g.state.case_carrier==0 and g.state.case_ground and g.state.case_pos==Vector3(4,0,4),"offline case carrier leaves recoverable world item")
	story.checkpoint()
	qa.check(c.model.data.facility_players[first.sha256_text()].counts.aid==1,"autosave retains disconnected member inventory")
	# Grounded case and restored player cannot both own the unique item.
	g.roster[891]={"name":"甲","role":2,"skin":""}; g._spawn_player(891); c.attach_member(891,first)
	qa.check(g.players[891].supplies.aid==1 and g.state.case_carrier==0,"late rejoin restores inventory without duplicating dropped case")
	for id in [889,891]:
		g.players[id].queue_free(); g.players.erase(id); g.roster.erase(id)
	for id in [888,889,890,891]: c.member_tokens.erase(id)
	host.captured=false
	g.subway.begin(true)
	g.state.metro.verified={"p1":true,"n0":false}
	var truth=g.subway.truth.duplicate(true); var actors=g.state.metro.actors.duplicate(true)
	story.checkpoint(); g.subway.truth.clear(); g.monsters.automatic=true
	qa.check(story.restore() and g.subway.truth==truth,"metro hidden identities survive save and restore")
	qa.check(g.state.metro.actors==actors and g.state.metro.verified.get("p1",false),"metro actor progress and live signatures persist")
	qa.check(not g.monsters.automatic and g.subway.enabled,"metro restore preserves stopped facility monsters")
	qa.check(not c.model.public_view().has("facility_runtime") and not c.model.public_view().has("facility_peers"),"private truth and token map never enter public campaign view")
