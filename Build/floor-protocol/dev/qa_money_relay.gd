extends "res://dev/qa_patrol_seats_relay.gd"
## Both processes have independent player profiles and accept only personal
## wallet views. No client is given another player's positions or gift share.
func play_scene():
	p=game.local_player
	if not await joined("room"): return
	if host:
		for peer in game.players:
			var power=c.phone_power.ensure(peer)
			power.cellular_seconds=600.
			power.settings.cellular=true; power.settings.airplane=false
		c.phone_power.publish(); c.sync_state()
	if not await wait_for(func(): return c.phone_power.online(),"phone online",35.): return
	check(c.public.watch_round.keys()==["board"] and c.social.cents()==380000,"two players start with one free board")
	if not await joined("ready-to-pay"): return
	if not host:
		var msg="1|520|1234567890abcdef00000000"
		c.social.request("packet",msg)
		c.social.request("packet",msg)
	if not await wait_for(func():return c.social.own.get("packets",[]).size()==1,"private envelope arrived",30.): return
	var packet=c.social.own.packets[0]
	check(not packet.group and packet.pending==host and packet.mine!=host,"private status")
	if host:
		c.social.request("unpack",str(packet.id))
		c.social.request("unpack",str(packet.id))
	if not await wait_for(func():return c.social.cents()==(380520 if host else 379480),"one debit and one credit",30.): return
	if not await joined("private"): return
	if host: c.social.request("packet","0|888|abcdef123456789000000000")
	if not await wait_for(func():return c.social.own.packets.size()==2,"group envelope arrived",30.): return
	packet=c.social.own.packets[1]
	check(packet.group and packet.contact=="team","team view")
	if not host: c.social.request("unpack",str(packet.id))
	if not await wait_for(func():return c.social.cents()==(379632 if host else 380368),"team gift settled",30.): return
	if not await joined("group"): return
	if not host:
		c.social.request("borrow","board")
		c.social.request("trade","一键买|207|0|0")
	if not await wait_for(func():return "board" in c.social.own.get("pledged",[]),"shared collateral locked",30.): return
	if not host:
		if not await wait_for(func():return c.social.own.has("stocks"),"remote order fills",30.): return
		check(c.social.own.loans.board==50000 and c.social.own.stocks["207"].shares>0,"private debt and holding")
	if not await joined("done"): return
	check(not c.public.has("gifts") and not c.public.has("personal_wallets"),"public feed contains no private wallets")
	if host: check(not c.social.own.has("stocks") and c.social.cents()==379632,"peer trades never debit host")
	await joined("finish")
