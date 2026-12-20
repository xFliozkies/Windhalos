extends Control
const NATURE=preload("../sound/music.gd").NATURE
# Logical canvas. Menu rows share a single pointer / keyboard action table.
var game
var rows=[]
var index=0
var state="loading"
var previous="title"
var draft=""
var merge_seeds=[]
var handoff_guests=[]
var meadow=preload("meadow_panel.gd").new()
var chat=LineEdit.new()
var identity_name=LineEdit.new()
var identity_tag=LineEdit.new()
var identity_error=""
const MIC_OUTLINE=preload("mic-outline.svg")
const MIC_FILL=preload("mic-fill.svg")
var messages=[]
var chat_time=0.
var lan_seed=74
var lan_address=LineEdit.new()
var title=preload("cinzel.ttf")
var body=preload("manrope.ttf")
var cream=Color("fff5de")
var gold=Color("ffd783")
var quiet=Color("c6d5d7")
var fade=GradientTexture2D.new()
var footer=GradientTexture2D.new()
var message=""
var life=0.
var show_hud=true
var zoom=1.
var margin=Vector2.ZERO
var top=0.
var gap=56.
var seed_names=[]
var wide=1600.
var highlight=0.
var heights=900.
const PRESETS=["Low","Medium","High","Ultra","Cinematic"]
const DEV_PRESETS=[["Dawn",.255],["Morning",.37],["Noon",.50],["Golden",.68],["Dusk",.735],["Night",.02]]
const DEV_SPEEDS=[["Paused",0.],["Normal",1.],["Fast",6.],["Rapid",20.]]
const DEV_WEATHERS=[-1,0,1,2,3]
var dev_guest_ids=[]

func _ready():
	add_child(meadow)
	add_child(chat)
	chat.hide()
	chat.max_length=game.voice.MAX_TEXT
	chat.placeholder_text="Type a message…"
	chat.add_theme_font_override("font",body)
	chat.add_theme_color_override("font_color",cream)
	chat.add_theme_color_override("font_placeholder_color",Color("e1eaf0"))
	chat.add_theme_color_override("font_outline_color",Color("06111dec"))
	chat.add_theme_constant_override("outline_size",4)
	chat.add_theme_color_override("caret_color",gold)
	chat.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	chat.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	chat.context_menu_enabled=false
	game.voice.message_received.connect(add_message)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	fade.width=600
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0.,.33,.72,1.])
	fade.gradient.colors=PackedColorArray([Color("06111dfb"),Color("07131ede"),Color("07152073"),Color("08162100")])
	footer.gradient=Gradient.new()
	footer.gradient.colors=PackedColorArray([Color("040c17a0"),Color("04101a00")])
	footer.fill_from=Vector2(.5,1.)
	footer.fill_to=Vector2(.5,0.)
	lan_address.placeholder_text="Invite code or host IP address"
	lan_address.max_length=45
	lan_address.add_theme_font_override("font",body)
	lan_address.text_submitted.connect(game.lan.join)
	add_child(lan_address)
	lan_address.hide()
	for field in [identity_name,identity_tag]:
		field.add_theme_font_override("font",body)
		field.add_theme_color_override("font_color",cream)
		field.add_theme_color_override("caret_color",gold)
		add_child(field)
		field.hide()
	identity_name.placeholder_text="Name"
	identity_name.max_length=game.voice.MAX_NAME
	identity_tag.placeholder_text="Tag"
	identity_tag.text_changed.connect(format_identity_tag)

func format_identity_tag(value: String):
	# Filter before truncating so pasted punctuation does not consume a slot.
	var caret=game.voice.clean_tag(value.left(identity_tag.caret_column)).length()
	var tag=game.voice.clean_tag(value)
	if value!=tag:
		identity_tag.text=tag
		identity_tag.caret_column=caret

func confirm_identity():
	var username=game.voice.clean_name(identity_name.text)
	var tag=game.voice.clean_tag(identity_tag.text)
	if username.is_empty() or tag.is_empty():
		identity_error="Enter a name and a tag."
		(identity_name if username.is_empty() else identity_tag).grab_focus()
		return
	game.voice.username=username
	game.voice.user_tag=tag
	if not game.save_options():
		identity_error="Could not save your player name. Try again."
		return
	game.needs_identity=false
	page("title")

func say(t,d=3.6):
	message=t
	life=d

func dev_preset_index() -> int:
	var p=fposmod(float(game.dev_sky_state().phase),1.)
	var best=0
	var dist=2.
	for i in DEV_PRESETS.size():
		var d=absf(p-DEV_PRESETS[i][1])
		d=minf(d,1.-d)
		if d<dist:
			dist=d
			best=i
	return best

func dev_speed_index() -> int:
	var sp=float(game.dev_sky_state().time_speed)
	var best=0
	var dist=1e9
	for i in DEV_SPEEDS.size():
		var d=absf(sp-DEV_SPEEDS[i][1])
		if d<dist:
			dist=d
			best=i
	return best

func dev_guest_summary() -> String:
	var ids=game.lan.guests.keys()
	if ids.is_empty():return "None"
	var n=0
	for id in ids:
		if game.lan.guest_has_dev_access(id):n+=1
	return "%d / %d"%[n,ids.size()]

func refresh_pause_rows():
	top=382.
	gap=61.
	rows=["Resume","Field journal","Photo mode","Settings","Return to grove","Save & leave"]
	if game.benchmark:rows[5]="Leave benchmark"
	elif game.lan.visiting:
		rows=["Resume","Field journal","Photo mode","Settings","Leave world"]
	else:rows.append("Multiplayer" if game.lan.hosting else "Host world")
	if not game.benchmark:
		gap=50.
		rows.append("Nearby voice")
	if game.can_use_devtool():
		rows.append("Sky & weather")
	if game.lan.visiting or game.lan.hosting:
		rows.append("World merge")
		if game.lan.hosting and game.lan.invite and game.lan.invite.supports_handoff and not game.lan.guests.is_empty():
			rows.append("Hand over & leave")
	if rows.size()>8:
		top=372.
		gap=minf(45.,372./(rows.size()-1))
	index=clampi(index,0,rows.size()-1)
	highlight=minf(highlight,float(rows.size()-1))
	queue_redraw()

func refresh_devtool_rows():
	rows=["Time of day","Time preset","Time flow","Weather","Shooting star","Lightning strike","Meteor shower","Aurora veil","Firefly drift","Rainbow","Reset to natural"]
	if game.is_devtool_host() and game.lan.hosting:rows.append("Guest access")
	rows.append("Back")
	top=270. if rows.size()>=13 else 280.
	gap=39. if rows.size()>=13 else 40.
	index=clampi(index,0,rows.size()-1)

func refresh_devtool_guests():
	dev_guest_ids=game.lan.guests.keys()
	dev_guest_ids.sort()
	rows=[]
	for i in dev_guest_ids.size():rows.append("Guest %d"%(i+1))
	if not dev_guest_ids.is_empty():rows.append("Revoke all")
	rows.append("Back")
	top=352. if dev_guest_ids.is_empty() else 304.
	gap=45.
	index=clampi(index,0,rows.size()-1)

func page(p):
	if state=="pause" and p!="pause":game.remap=-1
	if p!="photo":meadow.hide()
	if p!="play":close_chat()
	if p in ["loading","title"]:messages.clear()
	if p in ["play","photo","devtool","devtool_guests"]:
		if p!="play" and game.voice.open_mic:game.voice.mute_mic()
	elif game.voice.link or game.voice.open_mic or game.voice.in_session:
		game.voice.suspend()
	if state!="nature" and p in ["settings","journal","seed","join","host"]:previous=state
	elif p=="devtool" and state in ["play","pause","photo"]:previous=state
	if state=="join" and p!="join" and game.lan.joining and p!="loading":game.lan.close()
	lan_address.visible=p=="join"
	identity_name.visible=p=="identity"
	identity_tag.visible=p=="identity"
	state=p
	if game.studio:game.studio.visible=p=="photo"
	index=0
	gap=61.
	top=382.
	game.pointer_free=false
	game.sync_mouse_mode()
	match state:
		"identity":
			top=488.
			rows=["Continue"]
			identity_name.grab_focus.call_deferred()
		"title":
			rows=["Continue" if game.has_save() else "Begin journey","Worlds","Settings","Asset showroom","Visual benchmark","Quit","Join world"]
		"seed":
			draft=str(game.code)
			top=384.
			rows=["Enter world","Random seed","Back"]
			seed_names=game.saves()
			for s in seed_names:rows.append("Seed   "+s)
			gap=51.
		"pause":
			refresh_pause_rows()
		"handoff":
			var transfer=game.lan.handoff
			handoff_guests=game.lan.guests.keys()
			if not transfer.outgoing.is_empty():rows=["Cancel handoff"] if not transfer.outgoing.has("code") else []
			elif not transfer.incoming.is_empty():rows=["Accept world","Decline"] if not transfer.incoming.get("accepted",false) else []
			else:
				rows=["Back"]
				for i in handoff_guests.size():rows.append("Offer world to guest %d"%(i+1))
		"merge":
			merge_seeds=game.lan.merge_session.source_seeds()
			rows=["Back"]
			if game.lan.visiting:
				rows.append("Claim merge recovery")
				for seed in merge_seeds:rows.append("Request merge of seed %d"%seed)
				if not game.lan.merge_session.outgoing.is_empty():rows.append("Cancel merge request")
			else:
				if not game.lan.merge_session.offer.is_empty() and not game.lan.merge_session.offer.accepted:
					rows.append_array(["Accept request","Decline request"])
				rows.append("Claim my merge recovery")
		"voice":
			top=420.
			rows=["Disable nearby voice" if game.voice.enabled else "Enable nearby voice","Back"]
		"join":
			lan_seed=game.code
			rows=["Join world","Back"]
			lan_address.grab_focus.call_deferred()
		"host":
			rows=["Stop hosting" if game.lan.hosting else "Start direct hosting","Back","Host by code"]
		"nature":
			top=255.
			gap=58.
			rows=NATURE.keys()+["Back"]
		"settings":
			top=245.
			gap=44.
			rows=["Graphics","Field of view","Look sensitivity","Invert vertical","Ambience","Music","Reduced motion","Large type","Render distance","Sunlight strength","Reduce flashes","Nature sounds","Back"]
		"journal":
			top=764.
			rows=["Back"]
		"devtool":
			top=282.
			gap=42.
			refresh_devtool_rows()
		"devtool_guests":
			refresh_devtool_guests()
		_:rows=[]
	highlight=index
	queue_redraw()

func activate(dir=1,adjust_only=false):
	match state:
		"identity":confirm_identity()
		"title":
			match index:
				0:game.enter(game.code)
				1:page("seed")
				2:page("settings")
				3:game.showroom()
				4:game.enter(74,true)
				5:game.shutdown()
				6:page("join")
		"pause":
			if rows[index]=="World merge":
				page("merge")
				return
			if rows[index]=="Hand over & leave":
				page("handoff")
				return
			match index:
				0:page("play")
				1:page("journal")
				2:game.begin_photo()
				3:page("settings")
				4:
					if game.lan.visiting:game.leave()
					else:game.home()
				5:
					if game.lan.visiting:page("voice")
					else:game.leave()
				6:
					if game.lan.visiting:
						if game.can_use_devtool():page("devtool")
					else:
						if not game.lan.hosting and game.lan.Invite.service_url().is_empty():game.lan.host()
						page("host")
				7:page("voice")
				8:
					if game.can_use_devtool():page("devtool")
		"handoff":
			var transfer=game.lan.handoff
			if not transfer.outgoing.is_empty():transfer.cancel("Handoff cancelled")
			elif not transfer.incoming.is_empty():transfer.reply_proposal(index==0)
			elif index==0:page("pause")
			elif index-1<handoff_guests.size():transfer.start(handoff_guests[index-1])
		"merge":
			if index==0:
				page("pause")
			elif game.lan.visiting:
				if index==1:game.lan.merge_session.claim_recovery.rpc_id(1)
				elif index-2<merge_seeds.size():game.lan.merge_session.request(merge_seeds[index-2])
				else:game.lan.merge_session.cancel_request()
			elif rows[index]=="Claim my merge recovery":
				game.lan.merge_session.claim_as_host()
			else:
				game.lan.merge_session.answer_offer(index==1)
			if index!=0:page("merge")
		"voice":
			if index==1:page("pause")
			else:
				game.voice.enabled=not game.voice.enabled
				game.voice.leave()
				page("voice")
		"join":
			if index==0:game.lan.join(lan_address.text)
			else:page("title")
		"host":
			if index==0:
				if game.lan.hosting:game.lan.close()
				else:game.lan.host()
			elif index==1:page("pause")
			elif game.lan.invite:
				if not game.lan.invite.code.is_empty():
					DisplayServer.clipboard_set(game.lan.invite.code)
					say("Invite copied")
			else:game.lan.host_invite()
		"nature":
			if index==NATURE.size():page("settings")
			else:
				var mix=game.prefs.mix
				var key=NATURE[rows[index]]
				mix[key]=clampi(mix[key]+dir*5,0,100)
				game.apply_prefs()
		"settings":
			var p=game.prefs
			match index:
				0:p.quality=posmod(int(p.quality)+dir,5)
				1:p.fov=clampi(p.fov+dir*3,48,93)
				2:p.sense=clampi(p.sense+dir,1,20)
				3:p.invert=not p.invert
				4:p.sound=clampi(p.sound+dir*5,0,100)
				5:p.music=clampi(p.music+dir*5,0,100)
				6:p.still=not p.still
				7:p.large=not p.large
				8:p.view_distance=clampi(p.view_distance+dir*100,1100,1900)
				9:p.sunlight=clampi(p.sunlight+dir*5,0,150)
				10:p.flashes=not p.flashes
				11:page("nature")
				12:page(previous)
			game.apply_prefs()
		"seed":
			match index:
				0:game.enter(clampi(draft.to_int(),0,999999999))
				1:draft=str(randi()%1000000000)
				2:page(previous)
				_:game.enter(seed_names[index-3].to_int())
		"journal":page(previous)
		"devtool":
			var label=rows[index] if index>=0 and index<rows.size() else ""
			match label:
				"Time of day":game.dev_step_time(dir*(1./48.))
				"Time preset":game.dev_set_time(DEV_PRESETS[posmod(dev_preset_index()+dir,DEV_PRESETS.size())][1])
				"Time flow":game.dev_set_time_speed(DEV_SPEEDS[posmod(dev_speed_index()+dir,DEV_SPEEDS.size())][1])
				"Weather":
					var cur=DEV_WEATHERS.find(game.weather)
					if cur<0:cur=0
					game.dev_set_weather(DEV_WEATHERS[posmod(cur+dir,DEV_WEATHERS.size())])
				"Shooting star":
					if not adjust_only and game.dev_trigger_shooting_star():say("Shooting star launched",2.4)
				"Lightning strike":
					if not adjust_only and game.dev_trigger_lightning():say("Lightning strike",2.4)
				"Meteor shower":game.dev_toggle_event("meteor_shower")
				"Aurora veil":game.dev_toggle_event("aurora")
				"Firefly drift":game.dev_toggle_event("firefly_surge")
				"Rainbow":game.dev_toggle_event("rainbow")
				"Reset to natural":
					if not adjust_only and game.dev_reset_sky():say("Sky restored to natural",2.4)
				"Guest access":
					if not adjust_only:page("devtool_guests")
				"Back":
					if not adjust_only:page(previous)
		"devtool_guests":
			if index<dev_guest_ids.size():
				var id=dev_guest_ids[index]
				game.lan.grant_dev_access(id,not game.lan.guest_has_dev_access(id))
			elif not adjust_only:
				var label=rows[index] if index>=0 and index<rows.size() else ""
				if label=="Revoke all":
					game.lan.revoke_all_dev_access()
					say("All guest access revoked",2.4)
				elif label=="Back":
					page("devtool")

func handle(e):
	if state=="journal" and e is InputEventKey and e.pressed and e.keycode==KEY_M:
		var r=game.record
		var caches=r.sites.keys().filter(func(k):return r.sites[k].kind=="chest")
		caches.push_front("")
		r.track=caches[posmod(caches.find(r.track)+1,caches.size())]
	if rows.is_empty():return
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var pos=e.position/zoom-margin
		var i=roundi((pos.y-top)/gap)
		var max_x=640. if state in ["devtool","devtool_guests"] else 611.
		if pos.x>=74 and pos.x<=max_x and i>=0 and i<rows.size():
			index=i
			if e is InputEventMouseButton and e.pressed:
				if e.button_index in [1,4,5]:
					var wheel=e.button_index in [4,5]
					var left=state in ["settings","nature"] and pos.x<482 or state=="devtool" and pos.x>=370 and pos.x<505
					var dir=-1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN or (not wheel and left) else 1
					activate(dir,wheel and state in ["devtool","devtool_guests"])
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_UP,KEY_W:index=posmod(index-1,rows.size())
			KEY_DOWN,KEY_S:index=posmod(index+1,rows.size())
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:activate()
			KEY_LEFT,KEY_RIGHT:
				if state in ["settings","nature"]:activate(1 if e.keycode==KEY_RIGHT else -1)
				elif state in ["devtool","devtool_guests"]:activate(1 if e.keycode==KEY_RIGHT else -1,true)
			KEY_A,KEY_D:
				if state in ["devtool","devtool_guests"]:activate(1 if e.keycode==KEY_D else -1,true)
			KEY_ESCAPE:
				if state=="pause":page("play")
				elif state=="nature":page("settings")
				elif state in ["voice","merge"]:page("pause")
				elif state=="devtool_guests":page("devtool")
				elif state=="handoff":
					if game.lan.handoff.incoming.is_empty() and game.lan.handoff.outgoing.is_empty():page("pause")
				elif state!="title":page(previous)
			_:
				if state=="seed":
					if e.keycode==KEY_BACKSPACE:draft=draft.left(-1)
					elif e.unicode>=48 and e.unicode<=57 and draft.length()<9:draft+=char(e.unicode)
					index=0

func txt(t,x,y,sz,c,display=false,center=false):
	var f=title if display else body
	if game.prefs.large and sz<31:sz+=4
	var pt=Vector2(x,y)
	if center:pt.x-=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*.5
	draw_string_outline(f,pt,t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,4,Color(0,0,.03,.34*c.a))
	draw_string(f,pt,t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)
func line(x,y,u,v,c,width=1.):
	draw_line(Vector2(x,y),Vector2(u,v),c,width,true)
func diamond(x,y,r,c,solid=false):
	var pts=PackedVector2Array([Vector2(x,y-r*1.26),Vector2(x+r,y),Vector2(x,y+r*1.26),Vector2(x-r,y),Vector2(x,y-r*1.26)])
	if solid:draw_colored_polygon(pts,c)
	else:draw_polyline(pts,c,1.5,true)
func crest(x,y,r):
	var center=Vector2(x,y)
	for k in 24:
		var a=k*TAU/24.
		var d=Vector2.from_angle(a)
		draw_line(center+d*r*1.08,center+d*r*(1.54 if k%6==0 else 1.26 if k%3==0 else 1.15),gold,1.4,true)
	for s in [1.,.84]:
		draw_arc(center,r*s,0,TAU,74,gold,1.9 if s==1. else .85,true)
	diamond(x,y,.51*r,gold)
	diamond(x,y,.21*r,gold,true)

func _process(dt):
	if not chat.visible:chat_time=maxf(0.,chat_time-dt)
	if state=="host":
		rows[0]="Stop hosting" if game.lan.hosting else "Start direct hosting"
		rows[2]="Copy invite code" if game.lan.invite and not game.lan.invite.code.is_empty() else "Host by code"
	elif state=="pause":
		var want_dev=game.can_use_devtool()
		if want_dev!=("Sky & weather" in rows):refresh_pause_rows()
	elif state=="devtool":
		if not game.can_use_devtool():page("photo" if previous=="photo" else "play")
		else:
			var want_guests=game.is_devtool_host() and game.lan.hosting
			if want_guests!=("Guest access" in rows):refresh_devtool_rows()
	elif state=="devtool_guests":
		if not (game.is_devtool_host() and game.lan.hosting):
			page("devtool" if game.can_use_devtool() else ("photo" if previous=="photo" else "play"))
		else:
			var ids=game.lan.guests.keys()
			ids.sort()
			if ids!=dev_guest_ids:refresh_devtool_guests()
	highlight=lerpf(highlight,float(index),1.-exp(-dt*19.))
	if state in ["play","photo","devtool","devtool_guests"]:life=maxf(0.,life-dt)
	queue_redraw()
func close_chat():
	chat.release_focus()
	chat.hide()
	chat.clear()

func toggle_chat():
	if chat.visible:
		if not chat.text.strip_edges().is_empty():
			game.voice.send_chat(game.code,chat.text)
		close_chat()
	else:
		chat.add_theme_font_size_override("font_size",21 if game.prefs.large else 18)
		chat.show()
		chat.grab_focus()

func add_message(sender,text):
	push_chat(sender+": "+text,cream)

func player_joined(author: String):
	push_chat(author+" joined the world.",gold)

func push_chat(text: String,color: Color):
	messages.push_front({"text":text,"color":color,"size":0,"layout":null})
	if messages.size()>20:messages.pop_back()
	chat_time=9.

func draw_chat():
	var expanded=chat.visible
	var alpha=1. if expanded else minf(chat_time,1.)
	var width=minf(570.,wide*.46)
	var bottom=722. if expanded else 758.
	var pt=21 if game.prefs.large else 18
	var visible_messages=[]
	if alpha>0.:
		for entry in messages:
			if entry.size!=pt or entry.get("width",0.)!=width:
				entry.size=pt
				entry.width=width
				entry.layout=TextParagraph.new()
				entry.layout.width=width-45.
				entry.layout.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
				entry.layout.add_string(entry.text,body,pt)
			var paragraph=entry.layout
			var height=paragraph.get_size().y+9.
			if bottom-height<(410. if expanded else 625.):break
			bottom-=height
			visible_messages.append([paragraph,bottom,entry.color])
	if expanded or not visible_messages.is_empty():
		var bounds=Rect2(46,bottom-16,width+46.,(792. if expanded else 770.)-bottom+16.)
		draw_texture_rect(fade,bounds,false,Color(1,1,1,alpha))
	for entry in visible_messages:
		entry[0].draw_outline(get_canvas_item(),Vector2(62,entry[1]),4,Color("06111d",.93*alpha))
		entry[0].draw(get_canvas_item(),Vector2(62,entry[1]),Color(entry[2],alpha))
	if expanded:
		var input_box=Rect2(58,727,width,38)
		draw_rect(input_box,Color("081d2be6"))
		draw_rect(input_box,Color(gold,.62),false,1.)
		chat.scale=Vector2.ONE*zoom
		chat.position=(margin+input_box.position+Vector2(10,0))*zoom
		chat.size=Vector2(width-20.,38)
		txt("Global    ·    Enter Send    ·    Esc Collapse",62,786,14,gold)
	elif show_hud:
		txt("Enter   Chat",62,785,15,quiet)

func draw_traveler_names():
	for id in game.lan.avatars:
		var avatar=game.lan.avatars[id]
		if not avatar.visible or not game.lan.player_position(id).is_finite():continue
		var rig=avatar.rig
		var face=rig.get_bone_pose(rig.find_bone("face"))
		var head=avatar.to_global(face*Vector3(0,1.96,0))
		if game.cam.is_position_behind(head) or head.distance_squared_to(game.cam.global_position)>6400.:continue
		var screen=game.cam.unproject_position(head)
		if not Rect2(Vector2.ZERO,size).has_point(screen):continue
		if game.pilot.ray(game.cam.global_position,head,1):continue
		var point=screen/zoom-margin
		var username=game.lan.player_name(id)
		var level=game.voice.speech_level(id)
		var pt=22 if game.prefs.large else 18
		var width=body.get_string_size(username,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x
		var left=point.x-(width+(26. if level>.01 else 0.))*.5
		if level>.01:
			var icon_pos=Vector2(left,point.y-18.)
			var fill_top=31.5-28.5*level
			draw_texture_rect_region(MIC_FILL,Rect2(icon_pos+Vector2(0,fill_top*.5),Vector2(24,(48.-fill_top)*.5)),
				Rect2(0,fill_top,48,48.-fill_top))
			draw_texture_rect(MIC_OUTLINE,Rect2(icon_pos,Vector2(24,24)),false)
			left+=26.
		draw_string_outline(body,Vector2(left,point.y),username,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,5,Color("06111d"))
		draw_string(body,Vector2(left,point.y),username,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,cream)

func mic_badge():
	var muted=not game.voice.open_mic
	var hint=Color("f5f7f9b8")
	var ink=Color("ff555bb8") if muted else hint
	var level=0. if muted else game.voice.level
	var size_px=maxf(zoom*.65,.56)*(1.15 if game.prefs.large else 1.)
	# Keep the mic inside the viewport even in a small window.
	var inset=roundf(maxf(34.*zoom,18.*size_px+8.))
	var center=Vector2(size.x-inset,inset)
	draw_set_transform(center-Vector2(38.*size_px,0),0,Vector2.ONE*size_px)
	var speaker=Color("159cff") if game.voice.hearing else hint
	if not game.voice.listening:speaker=Color("ff555bb8")
	draw_colored_polygon(PackedVector2Array([Vector2(-11,-4),Vector2(-6,-4),Vector2(1,-10),Vector2(1,10),Vector2(-6,4),Vector2(-11,4)]),speaker)
	for radius in [6.,10.]:
		draw_arc(Vector2.ZERO,radius,-.85,.85,14,speaker,2.,true)
	if not game.voice.listening:
		line(-10,-10,10,10,Color("101c2990"),4.5)
		line(-10,-10,10,10,speaker,2.)
	for width in [4.,2.]:
		var key_ink=Color("08131e68") if width>3. else hint
		line(-5,19,0,25,key_ink,width)
		line(5,19,0,25,key_ink,width)
		line(0,25,0,31,key_ink,width)
	draw_set_transform(center,0,Vector2.ONE*size_px)
	line(0,-7,0,0,ink,7.)
	for y in [-7,0]:draw_circle(Vector2(0,y),3.5,ink,true,-1.,true)
	if level>.02:
		# Clip the blue fill to the capsule's rounded ends, growing from below.
		var top=lerpf(3.5,-10.5,level)
		var fill=PackedVector2Array()
		for i in 17:
			var y=lerpf(top,3.5,i/16.)
			var dy=y-clampf(y,-7.,0.)
			var x=sqrt(maxf(0.,3.5*3.5-dy*dy))
			fill.append(Vector2(x,y))
		for i in range(15,-1,-1):
			if fill[i].x>0.:fill.append(Vector2(-fill[i].x,fill[i].y))
		draw_colored_polygon(fill,Color("159cff"))
	draw_arc(Vector2.ZERO,6.7,0.,PI,18,ink,1.9,true)
	for x in [-6.7,6.7]:line(x,-2,x,0,ink,1.9)
	line(0,6,0,10,ink,2.)
	line(-4,10,4,10,ink,2.)
	if muted:
		line(-9,-9,9,9,Color("101c2990"),4.5)
		line(-9,-9,9,9,ink,2.)
	# The key hint shares the mic's scale but is about 60% as tall.
	for width in [4.,2.]:
		var color=Color("08131e68") if width>3. else hint
		line(-5,19,5,19,color,width)
		line(0,19,0,31,color,width)
	draw_set_transform(margin*zoom,0,Vector2.ONE*zoom)

func photo_hud_text() -> String:
	var text="PHOTO    /    O   Orbit    WASD   Move    QE   Rise    Wheel   Lens    T   Time    V   Weather"
	if game and game.can_use_devtool():text+="    F8   Sky"
	return text+"    C   Traveler    H   HUD    Enter   Capture    Esc   Back"

func _draw():
	if not game or state=="photo":return
	zoom=minf(size.x/1600.,size.y/900.)
	if zoom<=0:return
	wide=size.x/zoom
	heights=size.y/zoom
	margin=Vector2(0,(heights-900.)*.5)
	draw_set_transform(margin*zoom,0,Vector2.ONE*zoom)
	var mid=wide*.5
	if state=="pack":
		desk()
		return
	if state=="loading":
		draw_rect(Rect2(-margin,Vector2(wide,heights)),Color("091923"))
		crest(mid,383.,43.)
		txt("Windhalos",mid,521,47,cream,true,true)
		txt("C R O S S I N G    T H E    V E I L",mid,581,14,gold,false,true)
		var ratio=0.
		if game.world and game.world.has_method("tick"):ratio=minf(1.,game.world.active.size()/198.)
		line(mid-111,630,mid+111,630,Color("35535a"),2.)
		line(mid-111,630,mid-111+222.*ratio,630,gold,2.)
		return
	if state=="play":
		if not game.benchmark and game.voice.enabled and (show_hud or game.voice.open_mic):
			mic_badge()
		if not show_hud:
			if chat.visible:draw_chat()
			return
		var fps_top=-margin.y+16.
		draw_rect(Rect2(16.,fps_top,100.,32.),Color("081d2bbf"))
		txt("%d FPS"%Engine.get_frames_per_second(),66.,fps_top+22.,17,cream,false,true)
		var loc=game.pilot.position
		var target=game.work.tracked
		var distance=Vector2(loc.x-target.x,loc.z-target.z).length()
		draw_texture_rect(footer,Rect2(0,heights-176-margin.y,wide,176),false)
		belt(mid)
		if not game.benchmark:draw_chat()
		txt(game.area,50,827,28,cream,true)
		if game.lan.active():
			draw_traveler_names()
			draw_multiplayer(mid)
		if target!=Vector3.INF:
			var turn=wrapf(atan2(loc.x-target.x,loc.z-target.z)-game.cam.rotation.y,-PI,PI)
			var u=mid-clampf(turn*175,-255.,255.)
			line(mid-268,48,mid+268,48,Color(1,1,1,.39))
			line(mid,44,mid,53,cream,2.)
			diamond(u,48,8,Color("283444"),true)
			diamond(u,48,9,gold)
			diamond(u,48,3.2,gold,true)
			txt("%d m"%roundi(distance),u,79,16,cream,false,true)
			txt("Cache",u,102,16,cream,false,true)
		if life>0:
			var a=minf(life*1.7,1.)
			txt(message,mid,739,25,Color(cream,a),true,true)
		return
	if state=="gallery":return
	draw_texture_rect(fade,Rect2(0,-margin.y,1120 if state in ["settings","journal"] else 911,heights),false)
	if state=="pause":
		var key_help="F2   Rebind a play key     F3   Reset bindings"
		if game.remap==0:key_help="Press original key    ·    Esc cancels"
		elif game.remap>0:key_help="New key for "+OS.get_keycode_string(game.remap)+"    ·    Esc cancels"
		if game.remap>=0:key_help+="    ·    Enter and F11 reserved"
		txt(key_help,96,800,18,gold)
	if state=="identity":
		crest(119,97,19)
		txt("Choose your player name",90,185,50,cream,true)
		txt("Your name appears in chat and above your traveler.",96,246,20,quiet)
		txt("Name",96,309,18,gold)
		txt("Tag",423,309,18,gold)
		txt("#",397,354,24,cream)
		txt("Use 1–5 letters or numbers for your tag.",96,403,18,quiet)
		if not identity_error.is_empty():txt(identity_error,96,447,18,gold)
		identity_name.scale=Vector2.ONE*zoom
		identity_name.position=(margin+Vector2(96,322))*zoom
		identity_name.size=Vector2(280,48)
		identity_tag.scale=Vector2.ONE*zoom
		identity_tag.position=(margin+Vector2(423,322))*zoom
		identity_tag.size=Vector2(132,48)
	elif state=="title" or state=="pause":
		crest(143,157,33)
		line(209,157,346,157,Color(gold,.72))
		diamond(352,157,3,gold,true)
		txt("Windhalos" if state=="title" else "At Rest",87,283,88,cream,true)
		txt("T H E    S U N K E N    H I G H L A N D S" if state=="title" else game.area.to_upper(),98,322,16,gold)
	elif state in ["devtool","devtool_guests"]:
		crest(128,92,24)
		line(174,92,312,92,Color(gold,.72))
		diamond(318,92,3,gold,true)
		txt("Sky & Weather" if state=="devtool" else "Guest Access",87,192,62,cream,true)
		txt("H O S T    C O N T R O L S" if game.is_devtool_host() else "T E M P O R A R Y    A C C E S S",92,224,15,gold)
		if state=="devtool":
			txt(game.dev_time_text()+"  ·  "+game.dev_weather_name(),92,256,17,quiet)
		else:
			txt("Guest access is temporary and clears automatically when they leave.",92,256,17,quiet)
			if dev_guest_ids.is_empty():
				txt("No friends connected right now",92,304,20,cream)
	else:
		crest(119,97,19)
		txt("W I N D H A L O S",172,103,17,gold)
		txt({"nature":"Nature sounds","handoff":"Hand over world","merge":"World merge","voice":"Nearby voice","seed":"Worlds","journal":"Field journal","settings":"Settings","join":"Join world","host":"Host world"}[state],90,185,54,cream,true)
	if state=="handoff":
		txt("The new host will keep the playable save.",99,245,22,quiet)
		if life>0:txt(message,99,303,19,gold)
	if state=="merge":
		if game.lan.visiting:
			txt("Recovery items waiting   %d"%game.lan.merge_session.recovery_count,99,247,23,gold)
			txt("A successful merge retires the selected local save.",99,303,19,quiet)
			var items=game.lan.merge_session.recovery_preview
			if not items.is_empty():
				draw_rect(Rect2(665,205,400,360),Color("061521e8"))
				txt("MERGE RECOVERY",700,249,20,gold)
				for i in items.size():
					var item=items[i]
					txt("%d × %s"%[item.n,item.id.capitalize()],700,288+29*i,19,cream)
		else:
			var proposal=game.lan.merge_session.offer
			txt("No pending request" if proposal.is_empty() else "Receiving guest world…" if proposal.accepted else "A guest wants to contribute their world.",99,245,22,gold)
		if life>0:txt(message,99,648,19,gold)
	if state=="voice":
		var mode="Hosted world" if game.lan.active() else "Automatic discovery"
		txt(mode if game.voice.enabled else "Voice disabled",99,252,26,gold)
		txt("Same world seed   /   Players before pause   %d"%game.voice.last_count,99,303,20,cream)
		txt(game.voice.notice,99,351,18,gold)
		txt("Chat and voice stay in this session." if game.lan.active() else "Players on your local network connect automatically.",99,585,19,cream)
		txt("The microphone starts muted. You can still listen.",99,616,19,cream)
		txt("T   Open or mute mic in play   /   Range 30 m",99,647,19,cream)
		txt("Menus and switching windows mute your mic.",99,682,19,cream)
		txt("Y   Mute or restore incoming speech" if game.lan.invite else "Trusted networks only. Position and voice are unencrypted.",99,736,17,quiet)
	if state=="join":
		txt("Enter the invite code or IP address shared by the host.",99,245,20,quiet)
		lan_address.position=Vector2(99,270)*zoom+margin*zoom
		lan_address.size=Vector2(440,55)*zoom
		lan_address.add_theme_font_size_override("font_size",maxi(14,roundi(25*zoom)))
	if state=="host":
		if game.lan.invite:
			var code=game.lan.invite.code
			txt("Creating invite…" if code.is_empty() else "Invite code   ·   "+code,99,276,27,gold)
		else:
			txt("Direct connection   ·   Share an IP address",99,239,20,quiet)
			txt(game.lan.host_addresses if game.lan.hosting else "Hosting is off",99,276,24,gold)
			txt("Internet   ·   Public IP   ·   UDP %d"%game.lan.PORT,99,321,20,quiet)
	if state in ["join","host"] and life>0:txt(message,99,568,20,gold)
	if state=="title" and life>0:txt(message,99,800,20,gold)
	if state=="seed":
		txt("Type a seed number  ·  Existing worlds resume",99,245,20,quiet)
		txt(draft+"_" if draft else "_",99,311,34,gold)
		line(99,326,561,326,Color(gold,.54))
	if state=="journal":
		var r=game.record
		txt(game.area,99,254,32,gold,true)
		txt("SEED  %d      /      EAST  %d      NORTH  %d"%[game.code,game.mx(),-game.mz()],99,293,17,quiet)
		txt("Gather on foot with E. Use I to craft and pin a goal.",99,358,22,cream)
		txt("F takes flight or lands. E climbs and Q dives.",99,391,22,cream)
		txt("B places a guide light. E rings a nearby bell.",99,424,22,cream)
		txt("%d   Bells        %d   Lights        %d   Regions"%[r.bells.size(),r.pins.size(),r.areas.size()],99,474,21,gold)
		for i in r.areas.size():txt(r.areas[i],99+280*(i%2),516+32*(i/2),21,cream)
		txt("F5  View    + / −  Zoom    Shift  Run    Space  Jump",99,716,18,quiet)
		draw_rect(Rect2(870,128,610,630),Color("081d2bd9"))
		txt("Field notes",922,206,35,gold,true)
		for j in 4:
			icon(["reeds","flint","branch","lupine"][j],945,270+68*j,24)
			txt(["Reeds • Follow the water’s edge","Flint • Blue shards among pale stones","Branches • Search beneath the canopy","Flowers • Shear a cutting, then water it"][j],990,278+68*j,19,cream)
		if "Emerald Rainforest" in r.areas:txt("Mistbell • Shear near cascades. Blooms at dusk.",922,517,18,cream)
		txt("Caches   /   M to cycle tracking",922,561,21,gold)
		var n=0
		for k in r.sites:
			var a=r.sites[k]
			if a.kind=="chest" and n<4:
				txt("Cache %s    E %d     N %d"%[k.substr(4),a.x,-a.z],922,607+32*n,19,gold if k==r.track else cream)
				n+=1
	var settings=state=="settings"
	var dev_page=state in ["devtool","devtool_guests"]
	var sky_st=game.dev_sky_state() if state=="devtool" else {}
	var p=game.prefs
	var vals=[PRESETS[p.quality],str(p.fov)+"°",str(p.sense),"On" if p.invert else "Off",str(p.sound)+"% ",str(p.music)+"% ","On" if p.still else "Off","On" if p.large else "Off","%.1f km"%(p.view_distance*.001),str(p.sunlight)+"%","On" if p.flashes else "Off"]
	var y=top+gap*highlight
	line(57,y,94,y,gold,1.2)
	diamond(109,y,6.3,gold,true)
	for i in rows.size():
		var sel=i==index
		var c=gold if sel else cream
		var row=top+i*gap
		txt(rows[i],138 if sel else 132,row+8,22 if dev_page else (24 if settings else 26),c)
		if state=="nature" and i<NATURE.size():txt("‹    "+str(p.mix[NATURE[rows[i]]])+"%    ›",482,row+8,21,c,false,true)
		elif settings and i<vals.size():txt("‹    "+vals[i]+"    ›",482,row+8,21,c,false,true)
		elif state=="devtool":
			var val=""
			var arrows=true
			match rows[i]:
				"Time of day":val=game.dev_time_text()
				"Time preset":val=DEV_PRESETS[dev_preset_index()][0]
				"Time flow":val=DEV_SPEEDS[dev_speed_index()][0]
				"Weather":val=game.dev_weather_name()
				"Shooting star":
					val="Launch"
					arrows=false
				"Lightning strike":
					val="Strike"
					arrows=false
				"Meteor shower":val="On" if sky_st.get("meteor_shower",false) else "Off"
				"Aurora veil":val="On" if sky_st.get("aurora",false) else "Off"
				"Firefly drift":val="On" if sky_st.get("firefly_surge",false) else "Off"
				"Rainbow":val="Active" if sky_st.get("rainbow",false) else "Off"
				"Guest access":
					val=dev_guest_summary()
					arrows=false
			if val!="":
				var vc=c if arrows or sel else quiet
				txt(("‹    "+val+"    ›") if arrows else val,505,row+8,19,vc,false,true)
		elif state=="devtool_guests" and i<dev_guest_ids.size():
			var granted=game.lan.guest_has_dev_access(dev_guest_ids[i])
			txt("‹    "+("Temporary" if granted else "Off")+"    ›",505,row+8,19,c,false,true)
	if settings:txt("Graphics preset streaming and grass density apply on world entry.",94,810,17,quiet)
	if state=="nature" and p.sound==0:txt("Ambience is muted. Raise it in Settings to hear nature sounds.",94,772,17,gold)
	if dev_page and life>0:txt(message,92,812,17,Color(gold,minf(life*1.7,1.)))
	var help="↑ ↓    Select         Enter    Confirm"+("         ← →    Adjust" if settings or state=="nature" else "")
	if state=="identity":help="Enter    Continue"
	elif state=="join":help="Enter    Join         Esc    Back"
	elif state=="devtool":help="↑ ↓    Select         ← →    Adjust         Enter    Trigger         F8 / Esc    Close"
	elif state=="devtool_guests":help="↑ ↓    Select         ← → / Enter    Toggle         Esc    Back"
	txt(help,97,850,17,quiet)

func player_list_visible() -> bool:
	return state=="play" and show_hud and not chat.visible and game.lan.active() and Input.is_key_pressed(KEY_TAB)

func draw_multiplayer(mid):
	var top_edge=-margin.y
	var latency=game.lan.ping_ms()
	var value="%d ms"%latency if latency>=0 else "Waiting"
	# Leave the upper-right corner clear for the mic and speaker controls.
	var ping_right=wide-(112 if game.voice.enabled else 28)
	draw_rect(Rect2(ping_right-177,top_edge+24,177,38),Color("081d2be6"))
	txt(("Max ping   " if game.lan.hosting else "Ping   ")+value,ping_right-163,top_edge+49,17,cream)
	if not player_list_visible():return
	var ids=game.lan.player_ids()
	var self_id=multiplayer.get_unique_id()
	var left=mid-214
	var top_row=top_edge+112
	draw_rect(Rect2(left,top_row,428,70+42*ids.size()),Color("081d2bf2"))
	txt("Players",left+22,top_row+35,24,cream,true)
	txt("PING TO HOST",left+294,top_row+35,14,quiet)
	line(left+22,top_row+49,left+406,top_row+49,Color(gold,.42))
	for i in ids.size():
		var id=ids[i]
		var label=game.lan.player_name(id)
		if id==self_id:label+="  ·  You"
		var ping=game.lan.roster_ping(id)
		var y=top_row+80+42*i
		var pt=24 if game.prefs.large else 20
		var end=Vector2(left+22,y)
		draw_string(body,end,label,HORIZONTAL_ALIGNMENT_LEFT,295,pt,cream)
		txt("%d ms"%ping if ping>=0 else "—",left+337,y,18,quiet)

var searching=false
var recipe_focus=false
var scroll=0
# Item art uses a 48-unit canvas centered on the slot.
func blade(a:Vector2,b:Vector2,width:float,tint:Color):
	var side=(b-a).orthogonal().normalized()*width
	var mid=a.lerp(b,.46)
	draw_colored_polygon([a,mid+side,b,mid-side],tint)
	draw_colored_polygon([a,mid+side,b],tint.lightened(.29))

func bloom(p:Vector2,r:float,n:int,tint:Color,heart:Color):
	for i in n:
		var d=Vector2.from_angle(i*TAU/n-PI*.5)
		var tip=p+d*r*(.78 if n>6 else .66)
		var w=r*(.21 if n>6 else .47)
		draw_line(p,tip,tint,w*1.8,true)
		draw_circle(tip,w,tint.lightened(.18 if d.y<0 else 0.),true,-1,true)
	draw_circle(p,r*.39,heart,true,-1,true)
	draw_circle(p-Vector2.ONE*r*.1,r*.14,cream)

func botanical(n):
	var base=Vector2(-3,21)
	var green=Color("88ce67")
	var deep=Color("379b74")
	var mint=Color("81dfbb")
	var tip=Vector2(3,-9)
	match n:
		"mushroom":
			for j in 2:
				var p=Vector2(-6,-6) if j==0 else Vector2(12,5)
				var r=15. if j==0 else 10.
				draw_line(p,p+Vector2(-2,r*1.46),Color("ffc68e"),r*.69,true)
				draw_line(p,p+Vector2(-2,r*1.46),cream,r*.36,true)
				var cap=PackedVector2Array()
				for i in 17:cap.append(p+Vector2.from_angle(PI+i*PI/16)*r)
				draw_colored_polygon(cap,Color("ff6341"))
				draw_line(p-Vector2(r,0),p+Vector2(r,0),Color("913646"),r*.37,true)
				for v in [Vector2(-.45,-.42),Vector2(.08,-.68),Vector2(.49,-.31)]:
					draw_circle(p+v*r,r*.13,cream)
		"fern","myrtle":
			var fern=n=="fern"
			for j in 2:
				var end=Vector2(13,-22) if j==0 else Vector2(-17,-8)
				var axis=end-base
				draw_line(base,end,green,2,true)
				for k in (6 if fern else 3):
					var t=.19+k*(.13 if fern else .25)
					var p=base+axis*t
					for s in [-1,1]:
						var d=axis.normalized()*6+axis.orthogonal().normalized()*s*(12-7*t)
						blade(p,p+d,2.5 if fern else 4.4,green if s==1 else deep)
					if not fern:draw_circle(p,3,Color("ff8064"))
				blade(end-axis*.18,end,3,green)
		"reeds","silk plume","coral agave":
			for j in [-1,1,0]:
				var p=Vector2(14*j,-20+abs(j)*8)
				draw_line(base,p,green,1.8,true)
				if n=="reeds":
					draw_line(p,p+Vector2(-j*3,12),Color("e7a143"),4.6,true)
					draw_circle(p,2.2,gold)
				elif n=="silk plume":
					blade(p+Vector2(-j*4,21),p,5,Color("f5dda4"))
					draw_line(p,p+Vector2(-j*4,17),cream,1.5,true)
				else:
					diamond(p.x,p.y+2,4.5,Color("ff6947"),true)
					draw_circle(p,1.8,gold)
			for j in range(-2,3):
				blade(base,Vector2(j*11,-7+abs(j)*8),5 if n=="coral agave" else 2.6,mint if n=="coral agave" else green)
		_:
			if n!="lunar lantern":draw_line(base,tip,green,2.7,true)
			blade(base,Vector2(-19,1),5,deep)
			blade(base,Vector2(17,6),5,green)
			match n:
				"daisy":bloom(tip,14,9,cream,Color("ffa827"))
				"poppy":bloom(tip,14,5,Color("ff4737"),Color("452841"))
				"mistbell orchid":
					for s in [-1,1]:
						blade(tip,tip+Vector2(18*s,-8),7,Color("a1e3fa"))
						blade(tip,tip+Vector2(12*s,11),6,Color("65c5e2"))
					bloom(tip,10,5,Color("e7fbff"),Color("7c58ce"))
					blade(tip,tip+Vector2(0,13),5,Color("a57bfc"))
				"lunar lantern":
					for j in [-1,1]:
						var p=Vector2(j*11,-8+j*4)
						draw_line(base,p,mint,2,true)
						blade(p+Vector2(0,10),p-Vector2(0,12),10,Color("9869f3"))
						diamond(p.x,p.y-3,4,Color("d4faff"),true)
				"lupine","sun spear":
					var purple=n=="lupine"
					for j in 5:
						var p=Vector2(4-j,-19+j*5)
						for s in [-1,1]:
							var c=Color("9974fa") if purple else Color("ff832d")
							var q=p+Vector2(s*(2+j),-2)
							if purple:draw_circle(q,3+j*.44,c.lightened(.38-j*.08),true,-1,true)
							else:blade(p+Vector2(0,4),q+Vector2(s*4,-4),3.7,c.lightened(.4-j*.1))

func dye_icon(id):
	var profile=preload("../field/gear.gd").flasks[id]
	var tint=Color(preload("../field/pack.gd").dyes[id])
	var lip=profile.back()
	var bottom=(lip.y+6)*.5
	if id=="sun dye":draw_arc(Vector2(0,-7),10,0,TAU,32,gold,2,true)
	for i in range(1,profile.size()):
		var a=profile[i-1]
		var b=profile[i]
		var y=bottom-a.y
		var z=bottom-b.y
		var c=tint.lightened(.52) if b==lip else tint
		draw_colored_polygon([Vector2(-a.x,y),Vector2(a.x,y),Vector2(b.x,z),Vector2(-b.x,z)],c.darkened(.29))
		draw_colored_polygon([Vector2(-a.x*.9,y),Vector2(a.x*.5,y),Vector2(b.x*.5,z),Vector2(-b.x*.9,z)],c)
		line(-a.x*.67,y,-b.x*.67,z,c.lightened(.56),2)
	draw_rect(Rect2(-lip.x,-bottom,lip.x*2,6),Color("bd7040"))
	for y in [6,9]:line(-lip.x-2,y-bottom,lip.x+2,y-bottom,gold,2)
	line(-profile[0].x,bottom,profile[0].x,bottom,gold,2)
	match id:
		"violet dye":diamond(0,5,5,gold,true)
		"coral dye":bloom(Vector2(0,5),7,5,cream,gold)
		"sun dye":line(-15,14,15,14,Color("077e80"),3)

func icon(id,x,y,r,tree=-1):
	var center=Vector2(x,y)
	var oak=Color("b8653c")
	var straw=Color("f8be5d")
	var pale=Color("ffefc1")
	if tree>=0:oak=Color(preload("../canopy/wood.gd").traits[tree][0])
	var sea=Color("4cd6bf")
	var steel=Color("94b5cf")
	var ink=Color("121e2c")
	var n=id.trim_suffix(" cutting")
	draw_circle(center+Vector2(1,3),r*.84,Color("09182560"))
	var dye=n in preload("../field/pack.gd").dyes
	if dye or n in preload("../catalog.gd").flower_items.values():
		draw_set_transform((center+margin)*zoom,0,Vector2.ONE*r*zoom/24.)
		if dye:dye_icon(n)
		else:botanical(n)
		draw_set_transform(margin*zoom,0,Vector2.ONE*zoom)
		if id.ends_with("cutting"):diamond(x,y+r*.47,r*.22,gold,true)
		return
	match n:
		"sapling","kapok sapling","fig sapling","laurel sapling":
			var tint=Color(preload("../canopy/wood.gd").traits[maxi(tree,0)][2])
			line(x,y+r*.89,x,y-r*.81,oak,r*.13)
			for j in 3:
				for side in [-1,1]:
					var start=center+Vector2(0,.51-j*.44)*r
					var tip=start+Vector2(side*(.73-j*.17),-.36)*r
					draw_line(start,tip,oak,r*.085,true)
					if tree==13:continue
					if tree in [6,7,8]:tip.y+=r*.35
					blade(start,tip,r*.19,tint)
					if tree in [11,12]:blade(tip,tip+Vector2(0,r*.49),r*.1,tint)
		"axe","hammer","branch","shears":
			var v=Vector2(.59,-.71)*r
			draw_line(center-v,center+v,oak,r*.24,true)
			draw_line(center-v+Vector2(1,0),center+v,straw,r*.075,true)
			var cross=Vector2(-v.y,v.x)
			if id=="branch":draw_line(center,center+Vector2(-.22,-.69)*r,oak,r*.14,true)
			elif id=="shears":
				for i in [-1,1]:
					draw_arc(center-v*.6+cross*.26*i,r*.231,0,TAU,18,gold,r*.083,true)
					draw_line(center-v*.4+cross*.22*i,center+v-cross*i*.23,steel,r*.105,true)
			else:
				var top=center+v*.65
				draw_line(top-cross*.54,top+cross*.69,steel,r*.47,true)
				if id=="axe":draw_line(top+cross*.6-v*.47,top+cross*.6+v*.36,pale,r*.217,true)
				diamond(top.x,top.y,.16*r,gold,true)
		"stone","pebble","flint":
			var points=PackedVector2Array()
			for i in 7:points.append(center+Vector2.from_angle(i*.9)*Vector2(.91,.68)*r)
			draw_colored_polygon(points,Color("537397") if id=="flint" else Color("aeaaa5"))
			draw_colored_polygon([points[3],points[4],points[5],points[0],center],steel if id=="flint" else pale)
		"binding":
			for i in 4:draw_arc(center+Vector2(0,(i-2)*r*.19),r*.51,0,TAU,24,straw,r*.119,true)
		"water":
			diamond(x,y,.59*r,Color("58dafa"),true)
			diamond(x,y,.64*r,gold)
			diamond(x-.12*r,y-.19*r,.122*r,pale,true)
		"log","timber":
			for i in [-1,1]:
				var v=Vector2(r*.46,-r*.48)
				var o=center+Vector2(.23,.21)*r*i
				draw_line(o-v,o+v,oak,r*.51,true)
				draw_circle(o-v,r*.262,straw)
				draw_circle(o-v,r*.134,oak)
		_:
			if id=="bucket":draw_arc(center,r*.68,PI,TAU,24,steel,r*.109,true)
			draw_rect(Rect2(center-Vector2(.8,.31)*r,Vector2(1.6,1.07)*r),steel if id=="stone planter" else oak)
			for i in [-1,0,1]:
				var v=center+Vector2(i*.51*r,0)
				draw_line(v-Vector2(0,.31*r),v+Vector2(0,.76*r),Color("2f192d7a"),r*.067)
			for i in [-.29,.58]:draw_line(center+Vector2(-.84,i)*r,center+Vector2(.84,i)*r,straw,r*.113)
			if id=="chest":diamond(x,y+.13*r,r*.23,sea,true)
func slot_position(i):
	return Vector2(112+(i%9)*83,208+(i/9)*81+(22 if i>8 else 0)+(57 if i>=36 else 0))
func slot(a,i,pt,w,on):
	draw_rect(Rect2(pt,Vector2.ONE*w),Color("215058ed") if on else Color("102632ed"))
	draw_rect(Rect2(pt,Vector2.ONE*w),gold if on else Color("628084a5"),false,2.5 if on else 1.)
	if i<9:txt(str(i+1),pt.x+6,pt.y+17,13,cream if on else quiet)
	if a.is_empty():return
	icon(a.id,pt.x+w*.5,pt.y+w*.48,w*.31,preload("../field/pack.gd").species(a))
	if a.n>1:txt(str(a.n),pt.x+w-18,pt.y+w-6,16,cream,false,true)
	if a.id=="bucket":
		for j in 4:draw_rect(Rect2(pt.x+7+j*w*.21,pt.y+w-9,w*.17,4),Color("57ebff") if a.water>j else quiet.darkened(.5))
func belt(mid):
	var w=game.work
	var b=w.pack
	var r=game.record
	var s=66 if game.prefs.large else 59
	var x=mid-s*4.5
	for i in 9:slot(b.bag[i],i,Vector2(x+i*s,865-s),s-5,r.slot==i)
	txt(b.label(b.bag[r.slot],game.catalog),mid,792,18,cream,false,true)
	if game.glide:
		txt("Q   Dive     E   Climb     F   "+("Resume" if game.pilot.landing else "Land"),mid,92,18,cream,false,true)
	elif w.prompt!="":
		var t=("E    " if not w.ghost else "")+w.prompt
		var size=body.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+46
		draw_rect(Rect2(mid-size*.5,632,size,43),Color("0a1d2add"))
		txt(t,mid,661,20,gold,false,true)
	if r.pin!="":
		txt(r.pin.capitalize(),58,74,24,gold,true)
		var j=0
		for k in b.recipes[r.pin][0]:
			txt("%s   %d / %d"%[k.capitalize(),b.count(k),b.recipes[r.pin][0][k]],58,108+j*28,18,cream)
			j+=1
func matches():
	var b=game.work.pack
	return b.recipes.keys().filter(func(k):return b.filter.is_empty() or b.filter.to_lower() in k)
func desk():
	var b=game.work.pack
	draw_rect(Rect2(-margin,Vector2(wide,heights)),Color("05131ddd"))
	draw_rect(Rect2(75,68,1450,759),Color("0a1f2bf5"))
	draw_rect(Rect2(75,68,1450,759),Color("b39967"),false,1.4)
	crest(134,132,21)
	txt("Field pack",189,147,44,cream,true)
	txt("1 – 9     QUICK ACCESS",602,146,15,gold)
	line(899,118,899,776,Color("45565b"))
	for i in 36+b.chest.size():
		slot(b.get_item(i),i,slot_position(i),74,i==b.focus)
		if b.selected==i:draw_rect(Rect2(slot_position(i)+Vector2.ONE*5,Vector2.ONE*64),Color("41dcbd"),false,3.)
	if b.chest.size():
		txt("Cache    ·    %d / 18"%(18-b.chest.count({})),112,593,19,gold)
	else:
		txt("Select two slots to move, merge or swap.",116,619,21,quiet)
		txt("Right click splits a stack or pours one measure into a bucket.",116,658,19,quiet)
		txt("Shift click transfers to a cache.  G drops a stack.",116,696,19,quiet)
	var a=b.get_item(b.focus)
	if a.size():txt(b.label(a,game.catalog)+"    %d / %d"%[a.n,b.limit(a.id)]+("    Water %d / 4"%a.water if a.id=="bucket" else ""),114,799,20,cream)
	txt("Workshop",945,149,39,gold if recipe_focus else cream,true)
	txt("/   "+(b.filter+"_" if searching else (b.filter if b.filter!="" else "Search")),1280,145,19,gold)
	var m=matches()
	for i in mini(12,m.size()):
		var k=m[i]
		var x=942+269*(i%2)
		var y=184+51*(i/2)
		if b.recipe==k:draw_rect(Rect2(x,y,258,47),Color("215058"))
		icon(k,x+25,y+25,17)
		txt(k.capitalize(),x+54,y+31,18,gold if b.recipe==k else cream)
		if b.possible(k):diamond(x+241,y+23,5,gold,true)
	line(946,505,1476,505,Color("897952"))
	if m.is_empty():txt("No matching recipe",960,253,21,gold)
	var d=b.recipes[b.recipe]
	txt(b.recipe.capitalize()+("   × 4" if b.recipe=="timber" else ""),946,552,26,gold,true)
	txt(d[1],946,584,18,quiet)
	var n=0
	for k in d[0]:
		var count=b.count(k)
		var req=d[0][k]
		txt("%s    %d / %d   %s"%[k.capitalize(),count,req,"" if count>=req else "Need "+str(req-count)],950,623+n*29,18,cream if count>=req else Color("ff996c"))
		n+=1
	draw_rect(Rect2(946,704,320,54),Color("16716f" if b.possible(b.recipe) else "30404b"))
	txt("Craft   [Space]    ·    %d possible"%b.possible(b.recipe),966,739,19,cream)
	txt(("Unpin" if b.r.pin==b.recipe else "Pin goal")+"   [P]",1308,738,19,gold)
	txt(b.status,948,798,19,gold)
	txt("Esc   Back       Tab   Change panel       Arrows   Browse       Enter   Move       Shift   Transfer       X   Split       G   Drop",112,866,17,cream)
func pack_input(e):
	if game.lan.visiting:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_I,KEY_TAB]:page("play")
		return
	var b=game.work.pack
	var m=matches()
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var pt=e.position/zoom-margin
		var click=e is InputEventMouseButton and e.pressed
		for i in 36+b.chest.size():
			if Rect2(slot_position(i),Vector2.ONE*74).has_point(pt):
				b.focus=i
				if click and e.button_index in [1,2]:b.click(i,e.button_index==2,e.shift_pressed)
				return
		if not click or e.button_index!=1:return
		searching=Rect2(1260,102,235,63).has_point(pt)
		for i in m.size():
			if Rect2(942+269*(i%2),184+51*(i/2),258,47).has_point(pt):b.recipe=m[i]
		if Rect2(946,704,320,54).has_point(pt):make_item()
		if Rect2(1280,699,210,58).has_point(pt):pin()
	if e is InputEventKey and e.pressed and not e.echo:
		if searching:
			match e.keycode:
				KEY_ESCAPE,KEY_ENTER:searching=false
				KEY_BACKSPACE:b.filter=b.filter.left(-1)
				_:
					if e.unicode>=32 and b.filter.length()<12:b.filter+=char(e.unicode)
			if matches().size():b.recipe=matches()[0]
			return
		match e.keycode:
			KEY_ESCAPE,KEY_I:
				b.selected=-1
				b.chest=[]
				b.focus=0
				b.status=""
				game.save()
				page("play")
			KEY_TAB:recipe_focus=not recipe_focus
			KEY_SLASH:searching=true
			KEY_SPACE:make_item()
			KEY_P:pin()
			KEY_G:game.work.drop(b.focus)
			KEY_ENTER,KEY_X:b.click(b.focus,e.keycode==KEY_X,e.shift_pressed)
			KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
				var step={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-1,KEY_DOWN:1}[e.keycode]
				if e.keycode in [KEY_UP,KEY_DOWN]:step*=2 if recipe_focus else 9
				if recipe_focus and m.size():b.recipe=m[posmod(m.find(b.recipe)+step,m.size())]
				else:b.focus=posmod(b.focus+step,36+b.chest.size())
func make_item():
	var b=game.work.pack
	b.selected=-1
	if matches().is_empty():return
	if b.craft(b.recipe):game.music.play("lyre",.75,1.33)
func pin():
	var b=game.work.pack
	b.r.pin="" if b.recipe==b.r.pin else b.recipe
