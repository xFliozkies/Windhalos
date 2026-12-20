extends Node

# Discovery advertises the seed and whether incoming speech is wanted.
# Voice packets add XYZ and optionally 20 ms of mono PCM16.
signal message_received(sender:String,text:String)
signal peer_joined(ip:String)
signal sky_state_received(state:Dictionary)
signal sky_event_received(event_name:String,payload:Dictionary)

const PORT=49742
const MAGIC=0x57485631
const CHAT_ONLY=0x57485431
const SPEAKER_OFF=0x57485331
const CHAT=0x57484331
const SKY_STATE=0x57485354
const SKY_EVENT=0x57485345
const SKY_STATE_SIZE=30
const SKY_EVENT_SIZE=13
const MAX_TEXT=160
const MAX_NAME=32
const MAX_TAG=5
const CHAT_HEADER=9
const TIMEOUT_MS=1200
const RANGE_M=30.
const RATE=16000
const FRAMES=320
const HEADER=20
const MAX_PEERS=8
var username="Traveler"
var user_tag=""
var link:PacketPeerUDP
var enabled=true
var open_mic=false
var listening=true
var hearing=false
var level=0.
var peers={}
var session
var in_session=false
var session_rate={}
var local_ips=PackedStringArray()
var retry_at=0
var announce_at=0
var update_at=0
var last_count=0
var notice=""
var mic=AudioStreamPlayer.new()
var capture=AudioEffectCapture.new()
var bus=-1

func private_ip(ip:String):
	if not ip.is_valid_ip_address() or ":" in ip:return false
	var parts=ip.split(".")
	if parts.size()!=4 or int(parts[3]) in [0,255]:return false
	return ip.begins_with("10.") or ip.begins_with("192.168.") or (ip.begins_with("172.") and int(parts[1]) in range(16,32))

func _ready():
	add_child(mic)

func clean_name(value: String) -> String:
	return clean_text(value).replace("#", "").strip_edges().left(MAX_NAME)

func clean_tag(value: String) -> String:
	var tag=""
	for i in value.length():
		var code=value.unicode_at(i)
		if code>=97 and code<=122:code-=32
		if (code>=48 and code<=57) or (code>=65 and code<=90):
			tag+=char(code)
			if tag.length()==MAX_TAG:break
	return tag

func clean_text(value:String):
	return value.strip_escapes().replace("\u2028"," ").replace("\u2029"," ").replace("\u202e","").strip_edges()

func send_chat(seed_id,text:String):
	var body=clean_text(text).left(MAX_TEXT)
	if body.is_empty():return
	var author=username.to_utf8_buffer()
	var packet=PackedByteArray()
	packet.resize(CHAT_HEADER)
	packet.encode_u32(0,CHAT)
	packet.encode_u32(4,seed_id)
	packet[8]=author.size()
	packet.append_array(author)
	packet.append_array(body.to_utf8_buffer())
	if session and session.active():
		session.send_chat(packet)
	elif link:
		for ip in peers:send_to(ip,packet)
	message_received.emit(username,body)

func receive_chat(sender,packet,seed_id):
	if packet.size()<CHAT_HEADER or packet.decode_u32(0)!=CHAT or packet.decode_u32(4)!=seed_id:return
	return read_chat(sender,packet,Time.get_ticks_msec())

func read_chat(ip,packet,now):
	if ip is int and not session_rate.has(ip):session_rate[ip]={}
	var peer=session_rate.get(ip) if ip is int else peers.get(ip)
	if peer==null or packet.size()<CHAT_HEADER+2:return
	var split=CHAT_HEADER+packet[8]
	if packet[8]==0 or packet[8]>4*MAX_NAME or split>=packet.size():return
	if packet.size()-split>4*MAX_TEXT:return
	# Permit short bursts when several messages arrive in the same frame.
	if now>=peer.get("reset_at",0):
		peer.reset_at=now+1000
		peer.messages=0
	if peer.messages>=5:return
	var sender=clean_text(packet.slice(CHAT_HEADER,split).get_string_from_utf8()).left(MAX_NAME)
	if ip is int and session:sender=session.player_name(ip)
	var body=clean_text(packet.slice(split).get_string_from_utf8()).left(MAX_TEXT)
	if sender.is_empty() or body.is_empty():return
	peer.messages+=1
	message_received.emit(sender,body)
	return true

func _encode_sky_state(seed_id,state:Dictionary) -> PackedByteArray:
	var packet=PackedByteArray()
	packet.resize(SKY_STATE_SIZE)
	packet.encode_u32(0,SKY_STATE)
	packet.encode_u32(4,seed_id)
	var phase=float(state.get("phase",.37))
	var speed=float(state.get("time_speed",1.))
	var rain=float(state.get("rain",0.))
	var mist=float(state.get("mist",0.))
	var storm=float(state.get("storm",0.))
	packet.encode_float(8,fposmod(phase,1.) if is_finite(phase) else .37)
	packet.encode_float(12,clampf(speed,0.,20.) if is_finite(speed) else 1.)
	packet.encode_float(16,clampf(rain,0.,1.) if is_finite(rain) else 0.)
	packet.encode_float(20,clampf(mist,0.,1.) if is_finite(mist) else 0.)
	packet.encode_float(24,clampf(storm,0.,1.) if is_finite(storm) else 0.)
	var w=int(state.get("weather",-1))
	if w not in [-1,0,1,2,3]:w=-1
	packet.encode_s8(28,w)
	var flags=0
	if bool(state.get("aurora",false)):flags|=1
	if bool(state.get("meteor_shower",false)):flags|=2
	if bool(state.get("firefly_surge",false)):flags|=4
	if bool(state.get("clock_running",true)):flags|=8
	if bool(state.get("rainbow",false)):flags|=16
	packet[29]=flags
	return packet

func send_sky_state(seed_id,state:Dictionary,target_ip=""):
	if in_session or (session and session.active()) or not link:return
	var packet=_encode_sky_state(seed_id,state)
	if target_ip is String and not target_ip.is_empty():
		if peers.has(target_ip):send_to(target_ip,packet)
		return
	for ip in peers:
		if ip is String:send_to(ip,packet)

func send_sky_event(seed_id,event_name:String,payload:Dictionary={},target_ip=""):
	if in_session or (session and session.active()) or not link:return
	var kind=1 if event_name=="shooting_star" else (2 if event_name=="lightning_strike" else 0)
	if kind==0:return
	var packet=PackedByteArray()
	packet.resize(SKY_EVENT_SIZE)
	packet.encode_u32(0,SKY_EVENT)
	packet.encode_u32(4,seed_id)
	packet[8]=kind
	packet.encode_u32(9,int(payload.get("seed",0))&0xFFFFFFFF)
	if target_ip is String and not target_ip.is_empty():
		if peers.has(target_ip):send_to(target_ip,packet)
		return
	for ip in peers:
		if ip is String:send_to(ip,packet)

func read_sky_state(ip,packet:PackedByteArray,now) -> bool:
	if in_session or (session and session.active()):return false
	if not (ip is String) or not peers.has(ip) or packet.size()!=SKY_STATE_SIZE:return false
	var peer=peers[ip]
	if now>=peer.get("sky_reset_at",0):
		peer.sky_reset_at=now+1000
		peer.sky_packets=0
	if peer.sky_packets>=20:return false
	var phase=packet.decode_float(8)
	var speed=packet.decode_float(12)
	var rain=packet.decode_float(16)
	var mist=packet.decode_float(20)
	var storm=packet.decode_float(24)
	if not (is_finite(phase) and is_finite(speed) and is_finite(rain) and is_finite(mist) and is_finite(storm)):return false
	var w=packet.decode_s8(28)
	if w not in [-1,0,1,2,3]:return false
	var flags=packet[29]
	if (flags&~0x1F)!=0:return false
	peer.sky_packets+=1
	peer.seen=now
	sky_state_received.emit({
		"phase":fposmod(phase,1.),
		"time_speed":clampf(speed,0.,20.),
		"rain":clampf(rain,0.,1.),
		"mist":clampf(mist,0.,1.),
		"storm":clampf(storm,0.,1.),
		"weather":w,
		"aurora":(flags&1)!=0,
		"meteor_shower":(flags&2)!=0,
		"firefly_surge":(flags&4)!=0,
		"clock_running":(flags&8)!=0,
		"rainbow":(flags&16)!=0
	})
	return true

func read_sky_event(ip,packet:PackedByteArray,now) -> bool:
	if in_session or (session and session.active()):return false
	if not (ip is String) or not peers.has(ip) or packet.size()!=SKY_EVENT_SIZE:return false
	var peer=peers[ip]
	if now>=peer.get("sky_reset_at",0):
		peer.sky_reset_at=now+1000
		peer.sky_packets=0
	if peer.sky_packets>=20:return false
	var ev="shooting_star" if packet[8]==1 else ("lightning_strike" if packet[8]==2 else "")
	if ev.is_empty():return false
	var seed_val=packet.decode_u32(9)
	peer.sky_packets+=1
	peer.seen=now
	sky_event_received.emit(ev,{"seed":int(seed_val)})
	return true

func listen():
	local_ips=IP.get_local_addresses()
	link=PacketPeerUDP.new()
	if link.bind(PORT,"0.0.0.0")!=OK:
		link=null
		notice="Voice unavailable. Retrying automatically."
		open_mic=false
		return
	link.set_broadcast_enabled(true)
	notice=""

func send_to(ip,packet):
	if ip is int:
		if in_session:session.send_voice(ip,packet)
	elif link and link.set_dest_address(ip,PORT)==OK:
		link.put_packet(packet)

func announce(seed_id,ip="255.255.255.255"):
	var hello=PackedByteArray()
	hello.resize(8)
	var mode=MAGIC if listening else SPEAKER_OFF
	hello.encode_u32(0,mode if enabled else CHAT_ONLY)
	hello.encode_u32(4,seed_id)
	send_to(ip,hello)

func forget(ip):
	var speaker=peers[ip].speaker
	if speaker:
		speaker.stop()
		speaker.queue_free()
	peers.erase(ip)

func toggle_speaker():
	listening=not listening
	announce_at=0
	hearing=false
	for peer in peers.values():
		peer.active_until=0
		if peer.speaker:peer.speaker.stop()

func mute_mic():
	open_mic=false
	level=0.
	if mic.playing:mic.stop()
	capture.clear_buffer()

func remove_player(id):
	session_rate.erase(id)
	if peers.has(id):forget(id)

func end_session():
	session_rate.clear()
	if in_session:suspend()

func suspend():
	hearing=false
	mute_mic()
	if link or in_session:last_count=peers.size()
	in_session=false
	if link:
		link.close()
		link=null
	for ip in peers.keys():forget(ip)
	announce_at=0
	update_at=0
	retry_at=0

func leave():
	suspend()
	last_count=0
	notice=""
	if bus>=0:
		mic.bus="Master"
		AudioServer.remove_bus(bus)
		bus=-1

func _exit_tree():
	leave()

func prepare_input():
	if bus<0:
		bus=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,"Windhalos Mic")
		AudioServer.set_bus_mute(bus,true)
		AudioServer.add_bus_effect(bus,capture)
		mic.bus=AudioServer.get_bus_name(bus)
		mic.stream=AudioStreamMicrophone.new()

func start_mic():
	prepare_input()
	capture.clear_buffer()
	mic.play()

func meter(samples:PackedVector2Array):
	# 20 ms blocks. Ignore quiet room noise and let syllables fade gently.
	var power=0.
	for i in range(0,samples.size(),4):
		power+=samples[i].length_squared()
	var rms=sqrt(power*.5/ceilf(samples.size()/4.))
	var target=smoothstep(-49.,-16.,linear_to_db(maxf(rms,.00001)))
	level=lerpf(level,target,.58 if target>level else .14)

func header(seed_id,pos):
	var packet=PackedByteArray()
	packet.resize(HEADER)
	packet.encode_u32(0,MAGIC)
	packet.encode_u32(4,seed_id)
	packet.encode_float(8,pos.x)
	packet.encode_float(12,pos.y)
	packet.encode_float(16,pos.z)
	return packet

func receive_audio(sender,packet,seed_id):
	if not in_session or packet.size() not in [8,HEADER+FRAMES*2]:return
	receive(sender,packet,seed_id,Vector3.ZERO,Time.get_ticks_msec())

func receive(ip,packet:PackedByteArray,seed_id,pos,now):
	if packet.size()<8 or packet.decode_u32(4)!=seed_id:return
	var kind=packet.decode_u32(0)
	if kind==CHAT:
		if ip is String:read_chat(ip,packet,now)
		return
	if kind==SKY_STATE:
		if ip is String:read_sky_state(ip,packet,now)
		return
	if kind==SKY_EVENT:
		if ip is String:read_sky_event(ip,packet,now)
		return
	if packet.size()==8 and kind in [MAGIC,CHAT_ONLY,SPEAKER_OFF]:
		var had_peer=peers.has(ip)
		if kind==CHAT_ONLY and had_peer and peers[ip].mode!=CHAT_ONLY:forget(ip)
		if not peers.has(ip):
			if peers.size()>=MAX_PEERS:return
			peers[ip]={"seen":now,"position":Vector3.INF,"speaker":null,"mode":kind}
			# Reply directly so discovery works with one-way broadcast delivery.
			announce(seed_id,ip)
		peers[ip].mode=kind
		peers[ip].seen=now
		if not had_peer and ip is String and not in_session and not (session and session.active()):
			peer_joined.emit(ip)
		return
	if kind!=MAGIC or packet.size() not in [HEADER,HEADER+FRAMES*2]:return
	if not enabled or not peers.has(ip) or peers[ip].mode==CHAT_ONLY:return
	var remote=Vector3(packet.decode_float(8),packet.decode_float(12),packet.decode_float(16))
	if not remote.is_finite():return
	var peer=peers[ip]
	peer.seen=now
	peer.position=remote
	peer.position_at=now
	var distance=session.partner_distance(ip) if in_session else pos.distance_to(remote)
	if not listening or packet.size()==HEADER or distance>=RANGE_M:return
	if not peer.speaker:
		var stream=AudioStreamGenerator.new()
		stream.mix_rate=RATE
		stream.buffer_length=.16
		peer.speaker=AudioStreamPlayer.new()
		peer.speaker.stream=stream
		add_child(peer.speaker)
	var speaker=peer.speaker
	speaker.volume_db=volume_at(distance)
	var starting=not speaker.playing
	if starting:speaker.play()
	var playback=speaker.get_stream_playback()
	if not playback:return
	if starting:
		# Leave two frames of headroom for uneven network and render timing.
		var lead=PackedVector2Array()
		lead.resize(FRAMES*2)
		playback.push_buffer(lead)
	if not playback.can_push_buffer(FRAMES):return
	var samples=PackedVector2Array()
	samples.resize(FRAMES)
	var power=0.
	for i in FRAMES:
		var sample=packet.decode_s16(HEADER+2*i)/32768.
		samples[i]=Vector2.ONE*sample
		power+=sample*sample
	if playback.push_buffer(samples) and power/FRAMES>.000025:
		peer.active_until=now+180
		var target=smoothstep(-46.,-16.,linear_to_db(sqrt(power/FRAMES)))
		var previous=peer.get("speech_level",0.) if now-peer.get("speech_at",0)<180 else 0.
		peer.speech_level=lerpf(previous,target,.58 if target>previous else .25)
		peer.speech_at=now

func speech_level(id: int) -> float:
	if not listening or not enabled:return 0.
	var peer=peers.get(id,{})
	var elapsed=Time.get_ticks_msec()-int(peer.get("speech_at",0))
	return float(peer.get("speech_level",0.))*(1.-smoothstep(45.,180.,elapsed))

func encode_audio(packet:PackedByteArray,samples:PackedVector2Array):
	packet.resize(HEADER+2*FRAMES)
	for i in FRAMES:
		var value=0.
		var first=i*samples.size()/FRAMES
		var end=(i+1)*samples.size()/FRAMES
		for j in range(first,end):value+=samples[j].x+samples[j].y
		packet.encode_s16(HEADER+2*i,clampi(roundi(value*16384./(end-first)),-32768,32767))
	return packet

func volume_at(distance):
	return linear_to_db(maxf(.0001,1.-smoothstep(3.,RANGE_M,distance)))

func poll_lan(seed_id,pos,now):
	if not link:
		if now<retry_at:return
		retry_at=now+5000
		listen()
		if not link:return
	if now>=announce_at:
		announce(seed_id)
		announce_at=now+800
	for i in mini(link.get_available_packet_count(),64):
		var packet=link.get_packet()
		var ip=link.get_packet_ip()
		if link.get_packet_port()==PORT and ip not in local_ips and private_ip(ip):
			receive(ip,packet,seed_id,pos,now)

func tick(seed_id,pos):
	var now=Time.get_ticks_msec()
	if session and session.active():
		if link:suspend()
		in_session=true
		notice=""
		if now>=announce_at:
			for id in session.partners():announce(seed_id,id)
			announce_at=now+400
	else:
		if in_session:end_session()
		poll_lan(seed_id,pos,now)
		if not link:return
	var listeners=[]
	hearing=false
	for ip in peers.keys():
		var peer=peers[ip]
		if now-peer.seen>TIMEOUT_MS:
			forget(ip)
			continue
		if not enabled or peer.mode==CHAT_ONLY:continue
		if not in_session and now>=update_at:send_to(ip,header(seed_id,pos))
		if now-peer.get("position_at",-2000)>TIMEOUT_MS:
			peer.position=Vector3.INF
		var distance=session.partner_distance(ip) if in_session else pos.distance_to(peer.position)
		if distance<RANGE_M:
			if peer.mode==MAGIC:listeners.append(ip)
			if peer.speaker:
				peer.speaker.volume_db=volume_at(distance)
				if listening and peer.speaker.playing and peer.get("active_until",0)>now:hearing=true
		elif peer.speaker and peer.speaker.playing:peer.speaker.stop()
	if now>=update_at:update_at=now+100
	if not open_mic:return
	if not mic.playing:start_mic()
	var count=roundi(AudioServer.get_mix_rate()/50.)
	if capture.get_frames_available()>count*6:capture.clear_buffer()
	for i in mini(5,capture.get_frames_available()/count):
		var samples=capture.get_buffer(count)
		meter(samples)
		if listeners.is_empty():continue
		var audio=encode_audio(header(seed_id,pos),samples)
		for ip in listeners:send_to(ip,audio)
