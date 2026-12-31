extends "res://dev/qa_five_day_continuous.gd"
## Run against an isolated, fresh five-day host. Test both sides of the
## camera order; navigation, message acknowledgement, prices and receipts
## then use the actual controls, chapter clock, shared basket and wallet.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var handset
var apps

func part(key: String) -> Control:
	return c.panel.find_child(key,true,false)

func tap(key: String) -> bool:
	return await opening_click(part(key),key,part.bind(key))

func stamps() -> bool:
	var ledger=game.hud.achievements.ledger
	var starting=ledger.unlocked.duplicate()
	var scroll=c.panel_body.get_parent()
	var launch=part("Open_achievements")
	if not check(is_instance_valid(launch) and scroll.get_global_rect().encloses(launch.get_global_rect()),"stamp app is on the first screen"): return false
	if not await tap("Open_achievements"): return false
	var album=part("PhoneAchievements")
	if not check(is_instance_valid(album) and album.ledger==ledger and handset.device.raised and not c.paused,"native portrait app uses the existing ledger"): return false
	if not await tap("StampSection4"): return false
	if not check(album.selected=="leaves" and album.picture.texture_normal!=null and album.rows[5].visible,"six street records and a preview print"): return false
	if not await tap("InspectPrint"): return false
	if not check(album.spread.vertical and not album.grid.visible and album.picture.size.y>300,"enlarged print stays in the handset"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(c.panel.visible and part("PhoneAchievements")==album and album.grid.visible and not album.spread.vertical and album.selected=="leaves","Esc shrinks only the print"): return false
	if not await tap("InspectPrint") or not await tap("PhoneBack") or not check(part("PhoneAchievements")==album and album.grid.visible and not album.spread.vertical,"return to the same page"): return false
	if not await tap("StampSection5") or not await tap("StampRow5"): return false
	if not check(album.selected=="passage" and album.condition.text==ledger.description("passage").replace("\n","") and album.picture.visible==ledger.unlocked.has("passage"),"sealed records do not reveal artwork or the answer"): return false
	if not await tap("StampSection0"): return false
	if not check(not album.rows[5].visible and album.size.x<=scroll.size.x and ledger.unlocked==starting,"short page, no overflow or rewards for browsing"): return false
	if not await tap("PhoneBack"): return false
	return check(c.handbook.page=="home" and part("Open_achievements")!=null,"back goes to launcher")

func edit(field: LineEdit,value: String):
	field.grab_focus()
	field.text=value
	field.caret_column=value.length()
	field.text_changed.emit(value)
	await process_frame
	await step(4)

func receive(nonce: int,body: String,to: int=0):
	c.services.delivered({"from":729,"to":to,"nonce":nonce,"name":"林宁","body":body,"emoji":"","time":handset.time_text()})

func message_details() -> bool:
	var reply=apps.chat_body.get_child(1).find_child("MessageActionsKey",true,false)
	if not await opening_click(reply,"message menu") or not await tap("Message_star"): return false
	if not check(handset.juxin.saved.size()==1 and handset.juxin.saved.values()[0].text=="我去取件","the selected reply is saved, not the latest message"): return false
	if not await opening_click(reply,"quote menu") or not await tap("Message_quote"): return false
	if not check(part("QuotedMessage").visible and apps.quotes.team.contains("我去取件") and apps.entry.text=="还没发的草稿","quoting a reply preserves unsent text"): return false
	if not await tap("CancelQuote") or not await tap("JuxinChatInfo"): return false
	if not await tap("TeamMember_1") or not check(is_instance_valid(part("MyCode")),"own group portrait leads to the local profile"): return false
	if not await tap("JuxinBack") or not await tap("PinChat"): return false
	if not check(handset.juxin.pinned.has("team") and not apps.quotes.has("team"),"pinning and clearing a quote are independent"): return false
	if not await tap("SearchInChat"): return false
	await edit(part("JuxinLookup"),"我去取件")
	if not await tap("JuxinHit_1"): return false
	if not check(not apps.at_tail() and apps.entry.text=="还没发的草稿","in-chat search jumps to a matching historical reply without sending"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not check(c.panel.visible and is_instance_valid(part("JuxinLookup")) and part("JuxinLookup").text=="我去取件","Esc returns to the exact lookup"): return false
	if not await tap("JuxinBack") or not await tap("JuxinBack"): return false
	return check(not apps.at_tail() and apps.entry.text=="还没发的草稿" and apps.contact=="team","return through chat info to the original thread position")

func interrupted_draft() -> bool:
	var editor=apps.entry
	var settings=c.phone_power.state().settings
	var draft=editor.text
	var caret=editor.caret_column
	settings.airplane=true; handset.tick()
	var offline=editor==apps.entry and editor.has_focus() and apps.composer.send.disabled
	settings.airplane=false; handset.tick()
	if not check(offline and editor==apps.entry and editor.has_focus() and editor.caret_column==caret and editor.text==draft and not apps.composer.send.disabled,"losing and recovering service keeps the same focused editor and caret"): return false
	var count=c.services.messages.size()
	if not await tap("JuxinEmojiToggle") or not await tap("GivePacket"): return false
	if not check(part("GiftSheet").is_visible_in_tree() and not part("JuxinQuickReplies").visible and editor.text==draft,"gift and quick replies share one drawer without consuming text"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	if not check(c.panel.visible and editor==apps.entry and editor.has_focus() and not part("GiftSheet").visible,"Esc dismisses just the drawer and restores text focus"): return false
	await edit(editor,draft+"。")
	editor.delete_text(draft.length(),draft.length()+1)
	key(KEY_TAB); key(KEY_TAB,false); await step(4)
	if not check(not c.panel.visible and not game.ui_block and not c.paused and apps.drafts.team==draft,"Tab from the editor stows the phone without losing the draft"): return false
	if not handset.lock.configured:
		handset.lock.enroll()
		await step(3)
		key(KEY_1); key(KEY_1,false)
		if not check(c.handbook.page=="setup" and handset.lock.field.text=="1","a partial PIN stays in the handset"): return false
		key(KEY_TAB); key(KEY_TAB,false); await step(3)
		if not check(not c.panel.visible and not game.ui_block and not handset.lock.configured,"Tab cancels enrollment without storing a partial PIN"): return false
	handset.open("messages",false)
	await step(8)
	if not await ready_phone(): return false
	return check(apps.contact=="team" and is_instance_valid(apps.entry) and apps.entry.text==draft and c.services.messages.size()==count,"raising the handset restores the original draft without resending it")

func chat() -> bool:
	if not await tap("Open_juxin"): return false
	if not check(handset.juxin.tab=="chat" and is_instance_valid(part("JuxinSearch")),"launcher opens the conversation index"): return false
	var search=part("JuxinSearch")
	await edit(search,"队伍")
	receive(1,"收到")
	await step(8)
	var tile=part("JuxinConversation_team")
	if not check(search==part("JuxinSearch") and search.has_focus() and search.text=="队伍","incoming mail preserves the active search and focus"): return false
	if not check(tile.is_visible_in_tree() and tile.find_child("UnreadCount",true,false).text=="1","new team message is unread on the filtered row"): return false
	if not await tap("JuxinUnread") or not await tap("JuxinConversation_team"): return false
	if not check(not c.services.unread.has("team") and c.services.notifications.entries.any(func(e):return e.key.begins_with("sms:729:1:") and e.read),"only the displayed chat and its matching notice have been read"): return false
	var first=apps.chat_body.get_child(0).find_child("JuxinMessageBubble",true,false)
	if not check(first.size.x<100 and first.size.y>30 and part("JuxinSend").disabled,"short replies hug their content; blank messages cannot be submitted"): return false
	await edit(apps.entry,"我去取件")
	if not await tap("JuxinSend"): return false
	if not check(c.services.messages.back().body=="我去取件","Send routes the exact text to the host"): return false
	if not check(apps.entry.text.is_empty() and not apps.drafts.has("team"),"authoritative local delivery clears just the submitted draft"): return false
	await edit(apps.entry,"还没发的草稿")
	if not await interrupted_draft() or not await tap("JuxinBack"): return false
	if not check(part("JuxinSearch").text=="队伍" and apps.drafts.team=="还没发的草稿","Back restores the original inbox search and the draft"): return false
	if handset.juxin.unread_only and not await tap("JuxinUnread"): return false
	if not await tap("JuxinConversation_team"): return false
	if not check(apps.entry.text=="还没发的草稿","draft belongs to its original team conversation"): return false
	for i in range(2,12): receive(i,"我在北门等你。".repeat(7))
	await step(12)
	await process_frame
	var scroller=apps.chat_scroll
	var row=apps.chat_body.get_child(-1)
	var bubble=row.find_child("JuxinMessageBubble",true,false)
	if not check(bubble.size.y>60 and bubble.size.x<=320 and row.size.x<=scroller.size.x,"long messages wrap inside the phone without widening the viewport"): return false
	if not await opening_click(handset.device.clock_tap,"tap the clock to reach the oldest message"): return false
	if not check(scroller.scroll_vertical==0 and part("JuxinLatest").visible,"status bar reaches history without losing the latest shortcut"): return false
	receive(12,"记得带水")
	await step(8)
	if not check(scroller.scroll_vertical<20 and part("JuxinLatest").visible,"reading history stays put when new messages arrive"): return false
	if not await tap("JuxinLatest"): return false
	if not check(apps.at_tail() and not part("JuxinLatest").visible,"the latest control returns to the actual end"): return false
	receive(13,"等一下",1)
	await step(8)
	var inbox=c.services.notifications.inbox()
	var dm=inbox.filter(func(thread):return thread.target=="peer:729")
	if not check(dm.size()==1 and int(c.services.unread.get("peer:729",0))==1,"private and team notifications resolve to different threads"): return false
	c.services.notifications.visit(dm[0])
	await step(10)
	if not check(apps.contact=="peer:729" and apps.chat_body.get_child_count()==1 and not c.services.unread.has(apps.contact),"private notice opens only the sender’s conversation"): return false
	if not await tap("JuxinBack"): return false
	await edit(part("JuxinSearch"),"我去取件")
	if not check(part("JuxinConversation_team").is_visible_in_tree() and not part(("JuxinConversation_peer:729").validate_node_name()).is_visible_in_tree(),"an older message remains searchable behind a different preview and draft"): return false
	if not await tap("JuxinConversation_team"): return false
	if not check(not apps.at_tail() and apps.entry.text=="还没发的草稿","search opens at the matched historical reply and keeps the draft"): return false
	if not await message_details(): return false
	if not await tap("JuxinBack"): return false
	await edit(part("JuxinSearch"),"")
	var top=part("JuxinSearch").get_global_rect().position.y
	for peer in range(730,736):
		c.services.delivered({"from":peer,"to":1,"nonce":peer,"name":"邻居"+str(peer),"body":"稍后见","emoji":"","time":handset.time_text()})
	await step(12)
	var scroll=handset.juxin.c_scroll()
	scroll.scroll_vertical=int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	var offset=scroll.scroll_vertical
	if not check(offset>100 and absf(part("JuxinSearch").get_global_rect().position.y-top)<1,"inbox search remains in reach while scrolling longer histories"): return false
	if not await tap("JuxinConversation_notice") or not await tap("JuxinBack"): return false
	if not check(abs(scroll.scroll_vertical-offset)<=2,"returning to the inbox restores the last visible rows"): return false
	if not await tap("JuxinTab_role") or not await tap("MySaved"): return false
	if not await tap("JuxinHit_1") or not await tap("Message_star"): return false
	if not check(handset.juxin.saved.is_empty() and not part("JuxinHit_1"),"removing a saved reply leaves the conversation intact"): return false
	if not await tap("JuxinBack") or not await tap("MyPhoneSettings"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
	if not check(c.panel.visible and is_instance_valid(part("JuxinPage_role")),"Esc returns from settings to the profile that opened it"): return false
	if not await tap("JuxinTab_discover") or not await tap("FindMarket"): return false
	if not await tap("PhoneBack") or not check(is_instance_valid(part("JuxinPage_discover")),"a shop visit from Discover returns to Discover"): return false
	if not await tap("JuxinTab_contacts"): return false
	await edit(part("JuxinSearch"),"配送")
	var balance=c.social.cents()
	if not await tap("JuxinPlus"): return false
	await step(15)
	if not await tap("Juxin_friend"): return false
	var show=part("ShowHandset")
	if not check(is_instance_valid(show) and not show.disabled and handset.juxin.chrome.get_global_rect().encloses(show.get_global_rect()) and part("JuxinQRCode").texture!=null,"the host-issued friend code and presentation button both fit the glass"): return false
	if not await tap("JuxinBack"): return false
	if not check(part("JuxinSearch").text=="配送" and c.social.cents()==balance,"dismissing a code restores the filtered address book without a transaction"): return false
	if not await tap("JuxinConversation_delivery") or not await tap("JuxinBack"): return false
	if not check(handset.juxin.tab=="contacts" and part("JuxinSearch").text=="配送","a contact returns to the address book instead of the chat index"): return false
	if not await tap("JuxinConversation_delivery") or not await tap("JuxinOrders"): return false
	return check(handset.apps.market_shelf.view=="orders" and is_instance_valid(part("ParcelCounter")),"parcel chat deep-links to real orders")

func purchase() -> bool:
	var cash=c.social.cents()
	if not await tap("MarketCategory_补给"): return false
	var shelf=apps.market_shelf
	var scroll=shelf.viewport
	var field=apps.shop_search
	await edit(field,"可颂")
	if not check(is_instance_valid(part("MarketItem_sandwich")) and not is_instance_valid(part("MarketItem_water")),"search reaches other aisles without losing the selected category"): return false
	if not await tap("Add_sandwich"): return false
	if not check(apps.shop_search==field and field.text=="可颂" and part("DeliveryBasket").goods=={"sandwich":1},"adding from search keeps the field and one actual item"): return false
	await edit(field,"")
	if not await tap("ProductInfo_powerbank"): return false
	if not check(is_instance_valid(part("ProductNotes_powerbank")) and part("ProductNotes_powerbank").is_visible_in_tree() and part("DeliveryBasket").goods=={"sandwich":1},"inspecting an item's use and capacity never adds it"): return false
	if not await tap("MarketSave_powerbank") or not await tap("ProductZoom"): return false
	if not check(shelf.view=="photo" and apps.market_saved.has("powerbank"),"enlarged artwork and the saved item refer to the same product"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(c.panel.visible and shelf.view=="detail" and shelf.target=="powerbank" and part("DeliveryBasket").goods=={"sandwich":1},"Esc shrinks the product photo without losing the basket"): return false
	if not await tap("ProductZoom") or not await tap("ProductFullImage") or not await tap("PhoneBack"): return false
	if not await tap("MarketLibrary") or not check(is_instance_valid(part("MarketItem_powerbank")) and not part("MarketItem_water"),"saved list contains only the selected product"): return false
	if not await tap("MarketLibrary_足迹") or not check(apps.market_recent.front()=="powerbank","recently viewed products retain order"): return false
	if not await tap("PhoneBack") or not await tap("Add_powerbank"): return false
	var basket=part("DeliveryBasket")
	var pay=part("StandardCheckout")
	var direct=part("ExpressCheckout")
	if not check(c.social.cents()==cash and basket.goods.size()==2 and basket.shipping==2 and pay.accessibility_name=="次日自提结算 ¥114" and direct.accessibility_name.contains("¥200"),"two quotes include exactly one fare and no money has moved"): return false
	if not check(scroll.scroll_vertical>0 and scroll.get_global_rect().end.y<=basket.get_global_rect().position.y and c.panel.get_global_rect().encloses(pay.get_global_rect()) and c.panel.get_global_rect().encloses(direct.get_global_rect()),"both purchase buttons stay below, not on top of, the scrolling goods"): return false
	var offset=scroll.scroll_vertical
	if not await tap("DeliveryBasket") or not await tap("Remove_sandwich"): return false
	if not check(part("DeliveryBasket").goods=={"powerbank":1} and part("StandardCheckout").accessibility_name=="次日自提结算 ¥101","removing one line requotes the remaining item"): return false
	# Another participant may change the basket between mouse-down and
	# mouse-up. The latter must not authorize the replacement quote.
	if not await tap("StandardCheckout"): return false
	if not check(shelf.view=="review" and c.social.cents()==cash and part("ConfirmOrder").accessibility_name=="支付额外订单 ¥101","the review is not payment"): return false
	var old=part("ConfirmOrder")
	var point_on_bill=old.get_global_transform_with_canvas()*(old.size*.5)
	var motion=InputEventMouseMotion.new()
	motion.position=point_on_bill; motion.global_position=point_on_bill; root.push_input(motion,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=point_on_bill; event.global_position=point_on_bill
		event.button_index=MOUSE_BUTTON_LEFT; event.pressed=down
		root.push_input(event,true)
		if down: c.request("five_delivery","add:water","phone_shop")
		await step(8)
	if not check(c.social.cents()==cash and not part("ConfirmOrder") and part("RefreshOrder"),"a release on a replaced price cannot spend the new quote"): return false
	if not await tap("RefreshOrder") or not check(part("ConfirmOrder").accessibility_name=="支付额外订单 ¥103","explicitly review the replacement cart"): return false
	if not await tap("ReviewExpress") or not check(part("ConfirmOrder").accessibility_name=="无人机急送 共付 ¥189" and c.social.cents()==cash,"switching fares does not spend"): return false
	if not await tap("EditOrder") or not await tap("Remove_water"): return false
	if not await tap("DeliveryBasket"): return false
	if not check(abs(scroll.scroll_vertical-offset)<=2,"closing the basket returns to the product position"): return false
	if not await tap("StandardCheckout") or not await tap("ConfirmOrder"): return false
	var ledger=c.public.five_day.delivery
	if not check(ledger.orders.size()==1 and ledger.cart.is_empty() and c.social.cents()==cash-10100,"one confirmation buys one shared parcel for the exact displayed price"): return false
	var receipt=part("Waybill1")
	if not check(is_instance_valid(receipt) and receipt.number==ledger.orders.back().number and receipt.paid==101,"successful payment opens the corresponding original waybill"): return false
	if not await tap("TrackParcel_1") or not check(is_instance_valid(part("ParcelTracking")),"tracking uses the paid order"): return false
	if not await tap("PhoneBack") or not await tap("PhoneBack"): return false
	if not check(shelf.view=="goods","Back from a paid order returns to the active shelf"): return false
	if not await tap("MarketCategory_订单") or not await tap("OrderFilter_已结束"): return false
	if not check(not part("Order_1"),"an uncollected order is not complete"): return false
	if not await tap("OrderFilter_配送中") or not await tap("Order_1"): return false
	if not check(part("Waybill1").number==receipt_number(),"filtered orders reopen the exact same waybill"): return false
	if not await tap("PhoneBack") or not await tap("PhoneBack"): return false
	if not await tap("PhoneBack") or not check(c.handbook.page=="juxin" and apps.contact=="delivery","the shopping journey returns to its actual sender"): return false
	if not check(apps.chat_body.find_children("*","Label",true,false).any(func(node):return node.text==receipt_number()) and apps.chat_body.find_children("*","Label",true,false).any(func(node):return node.text.contains("实付 ¥101")),"delivery conversation contains the same order number and fare-inclusive amount"): return false
	if not await tap("ParcelLink_1") or not check(apps.market_shelf.view=="tracking" and apps.market_shelf.target=="1","parcel chat links to that shipment, not to the latest order list"): return false
	if not await tap("PhoneBack"): return false
	return check(apps.contact=="delivery" and is_instance_valid(part("ParcelLink_1")),"tracking returns to the delivery conversation")

func receipt_number() -> String:
	return c.public.five_day.delivery.orders.back().number

func other_apps() -> bool:
	handset.open("home",false)
	await step(10)
	if not await opening_click(handset.device.clock_tap,"clock opens notification center") or not await tap("MarkAllNotices"): return false
	if not check(c.services.notifications.unread()==0 and handset.juxin.unread_total()==0,"mark-all reconciles badges in the notification center and messenger"): return false
	if not await tap("PhoneBack") or not await tap("Open_news"): return false
	for story in handset.news.STORIES:
		var lead=str(story[4]).get_slice("\n",0)
		if not check(not lead.is_empty() and lead.length()<=26 and lead[-1] in "。？！』」" and lead!=story[4],"one complete front-page lead: "+story[2]): return false
	await edit(part("NewsSearch"),"103")
	if not check(part("ReadNews_1").is_visible_in_tree() and not part("ReadNews_0").is_visible_in_tree() and not is_instance_valid(part("ReadNews_2")),"search returns the matching story and no future issues"): return false
	if not await tap("ReadNews_1") or not await tap("SaveNews_1"): return false
	if not check(handset.news.selected==1 and 1 in handset.news.read_ids and 1 in handset.news.bookmarks,"opening and saving a report keep the selected article"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(c.panel.visible and is_instance_valid(part("NewsSearch")) and part("NewsSearch").text=="103" and part("SaveNews_1").text.begins_with("已收藏"),"back restores the filter and bookmark"): return false
	if not await tap("PhoneBack") or not await opening_click(handset.device.network_tap,"home network indicator"): return false
	if not check(handset.settings.section=="network","signal bars open Wi-Fi and cellular settings"): return false
	if not await tap("PhoneBack") or not await tap("PhoneBack"): return false
	if not await opening_click(handset.device.battery_tap,"home battery indicator"): return false
	if not check(handset.settings.section=="battery" and part("EnergyGauge").amount==c.phone_power.shown_percent(),"battery indicator opens the live power reading"): return false
	if not await tap("PhoneBack") or not await tap("PhoneBack"): return false
	if not await tap("Open_drone"): return false
	var aircraft=c.aircraft.screen.hud
	if not await opening_click(aircraft.find_child("DroneStore",true,false),"shop from the aircraft app"): return false
	if not check(apps.shop_search.text=="无人机" and part("MarketItem_drone") and not part("MarketItem_water"),"the aircraft app brings the right goods into view"): return false
	await edit(apps.shop_search,"无人机电池")
	if not check(is_instance_valid(part("MarketItem_drone_cell")) and not part("MarketItem_drone"),"the visible battery name finds the spare, not the aircraft"): return false
	var fleet={"supplies":{"drone":10},"five_day":{},"physical_items":{"airlift":{"1":{}},"ground":{"2":{"item":"drone"},"3":{"item":"water"}}}}
	var market=c.five_day.delivery
	if not check(market.order_stock(fleet,"drone")==12 and not market.available(fleet,"drone"),"the stock displayed on the shelf and the host limit both count deployed and dropped aircraft"): return false
	if not await tap("PhoneBack") or not await tap("Open_settings"): return false
	if not await tap("Settings_操作与辅助") or not await tap("Settings_手柄"): return false
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(3)
	if not check(c.panel.visible and handset.settings.section=="controls" and is_instance_valid(part("Settings_手柄")),"Esc from controller tuning returns to the controls section"): return false
	if not await tap("PhoneBack"): return false
	await edit(part("PhoneSettingsSearch"),"电池")
	var results=handset.settings.groups.back()[1]
	if not await opening_click(results.find_child("Settings_电池",true,false),"open battery from settings search"): return false
	return check(is_instance_valid(part("EnergyGauge")) and part("EnergyGauge").amount==c.phone_power.shown_percent(),"battery search opens the live gauge")

# D4-02 has two distinct transactions: a free loan from the local
# counter and a paid, shared basket. Neither one may cover the other.
func equipment(f: Dictionary):
	c.close_panel()
	f.history=["D1-01","D1-02","D1-03"]
	Rules.enter(c.model,"D1-04")
	f.branches.broken_window=true
	f.world.window={"measurement":[1.45,1.18]}
	c.sync_state()
	handset.open("shop",false)
	await step(10)
	if not check(not part("StoryFirstOrderCheckout") and not part("MarketShelf"),"neither a payment nor ordinary goods bypass the first callback"): return
	if not await tap("EquipmentCall"): return
	if not check(part("HandsetCall").key=="D1-04/incoming" and not f.done.has("incoming"),"the blocked first order opens the real receiver without taking the call"): return
	c.close_panel()
	f.done={"incoming":true,"callback":true}
	c.sync_state()
	handset.open("shop",false)
	await step(10)
	var first=part("StoryFirstOrderCheckout")
	if not check(is_instance_valid(first) and first.text.contains("518") and part("EquipmentTicket").goods.size()==3 and c.panel.get_global_rect().encloses(first.get_global_rect()),"the measured side pane stays on the original, single-screen camera order"): return
	c.close_panel()
	f.order={"number":f.codes.order,"camera":2,"glass":true,"due_day":2,"delivery":"door","status":"received"}
	f.history.append("D1-04")
	Rules.enter(c.model,"D4-02")
	c.five_day.initialize_event()
	f.world.hospital_visit={"donated":true}
	if not check(handset.news.destination(handset.news.EAST_GATE,f)=="tasks","east gate bulletin opens the unanswered patrol request"): return
	c.sync_state()
	handset.open("shop",false)
	await step(12)
	var shelf=apps.market_shelf
	var cash=c.social.cents()
	if not check(is_instance_valid(part("EquipmentCall")) and not part("ReserveToday"),"a community loan waits for the patrol response"): return
	f.done.route=true
	if not check(handset.news.destination(handset.news.EAST_GATE,f)=="terminal","after confirmation the bulletin links to the cameras"): return
	c.sync_state()
	await step(16)
	var reserve=part("ReserveToday")
	if not check(shelf==apps.market_shelf and is_instance_valid(reserve) and shelf.viewport.get_global_rect().encloses(reserve.get_global_rect()) and part("EquipmentTicket").goods.back()[0]=="bread","patrol confirmation and today's donated bread appear without reopening the store"): return
	if not await tap("MarketCategory_补给") or not await tap("Add_water"): return
	if not check(not part("ReserveToday") and c.panel.get_global_rect().encloses(part("StandardCheckout").get_global_rect()) and part("DeliveryBasket").goods=={"water":1},"a normal parcel retains a fully visible checkout without the loan sheet"): return
	if not await tap("MarketCategory_预约"): return
	if not check(not part("StandardCheckout") and part("ReserveToday").accessibility_name==Rules.find_task(c.public,"order").title,"free reservation is the only action on the borrowing ticket"): return
	if not await tap("ReserveToday"): return
	if not check(f.get("local_order",{}).get("status","")=="reserved" and c.social.cents()==cash and f.delivery.cart=={"water":1} and f.delivery.orders.is_empty(),"reserving does not purchase, empty or charge the shared cart"): return
	var code=part("LocalPickupCode")
	if not check(is_instance_valid(code) and code.text.ends_with(str(f.local_order.number).trim_prefix("LOCAL-")) and not part("ReserveToday"),"the same page switches to the issued pickup code, without a second booking action"): return
	if not await tap("LocalPickupMap"): return
	check(c.handbook.page=="map" and c.handbook.tracked_place==c.five_day.physical_key("parcel_desk") and c.social.cents()==cash,"pickup shortcut tracks the real counter without collecting the equipment")
	c.close_panel()
	await step(6)
	# Project the counter result while this handset still shows the ticket.
	# The continuous route owns the physical pickup and its recorded line.
	handset.open("shop",false)
	await step(12)
	if not await tap("MarketCategory_预约"): return
	if not check(is_instance_valid(part("LocalPickupCode")),"outstanding ticket reopens"): return
	if not check(Rules.act(c.model,"D4-02","pickup",{"id":1,"station":"parcel_desk","online":[1]}).ok,"counter commits the loan"): return
	c.sync_state()
	await step(16)
	check(apps.market_shelf.view=="orders" and not part("MarketCategory_预约").visible and not part("LocalPickupCode") and not part("LocalPickupMap"),"collected loan retires its code and map even with the shop open")
	c.close_panel()
	await step(6)

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	var f=c.model.data.five_day
	f.branches.network_repaired=true
	f.history=["D1-01"]
	Rules.enter(c.model,"D1-02")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=false; power.settings.cellular=true; power.cellular_seconds=600.
	c.phone_power.publish(); c.sync_state()
	handset=c.handbook.phone; apps=handset.apps
	handset.open("home",false)
	await step(12)
	if not await ready_phone(): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D4-02":
		await equipment(f)
		return
	if not await stamps(): return
	var initial=c.social.cents()
	if not await tap("Open_shop") or not await tap("Product_water"): return
	if not check(is_instance_valid(part("MarketPreview")) and is_instance_valid(part("ProductNotes_water")) and part("ProductNotes_water").visible and not part("Add_water") and not part("StandardCheckout"),"before the original equipment order, product pictures open information only"): return
	if not await tap("MarketPreview"): return
	if not check(part("ParcelCounter") and not f.has("order") and f.get("delivery",{}).get("cart",{}).is_empty() and initial==c.social.cents(),"browsing does not place a story order, mutate the cart or spend"): return
	c.close_panel()
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	c.sync_state()
	handset.open("home",false)
	await step(12)
	if not await chat() or not await purchase() or not await other_apps(): return
	c.close_panel()
	await step(8)
