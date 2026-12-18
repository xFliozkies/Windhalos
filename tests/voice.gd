extends SceneTree

# Simulate separate machines using loopback addresses and the game port.
class Peer extends "res://sound/voice.gd":
	var host=""
	var targets=[]
	var audio_sent=[]
	func listen():
		link=PacketPeerUDP.new()
		var result=link.bind(PORT,host)
		assert(result==OK)
		local_ips=PackedStringArray([host])
	func private_ip(ip:String):
		return ip.begins_with("127.")
	func send_to(ip,packet):
		if packet.size()==HEADER+FRAMES*2:audio_sent.append(ip)
		if ip=="255.255.255.255":
			assert(packet.size()==8)
			for target in targets:super.send_to(target,packet)
		else:super.send_to(ip,packet)

func _initialize():
	run.call_deferred()

func run():
	var players=[]
	for i in 4:
		var peer=Peer.new()
		peer.host="127.0.0."+str(i+1)
		root.add_child(peer)
		players.append(peer)
		peer.listen()
		assert(not peer.open_mic)
	for peer in players:
		for other in players:peer.targets.append(other.host)
	var a=players[0]
	var b=players[1]
	players[2].enabled=false
	for i in 8:
		for peer in players:peer.tick(75 if peer==players[3] else 74,Vector3.ZERO)
		await create_timer(.03).timeout
	assert(a.peers.size()==2 and b.peers.size()==2 and players[3].peers.is_empty())
	assert(a.peers[players[2].host].mode==a.CHAT_ONLY)
	print("PASS discovery and seed separation")
	var inbox=[]
	var outside=[]
	b.message_received.connect(func(sender,text):inbox.append([sender,text]))
	players[3].message_received.connect(func(sender,text):outside.append(text))
	a.send_chat(74,"  ")
	a.send_chat(74,"Meet me by the lake!")
	await create_timer(.04).timeout
	b.tick(74,Vector3.UP*500)
	players[3].tick(75,Vector3.ZERO)
	assert(inbox==[[a.username,"Meet me by the lake!"]] and outside.is_empty())
	print("PASS global chat, blank input and seed separation")
	var silent=[]
	players[2].message_received.connect(func(sender,text):silent.append(text))
	b.send_chat(74,"Hello")
	await create_timer(.04).timeout
	players[2].tick(74,Vector3.ZERO)
	assert(silent==["Meet me by the lake!","Hello"])
	print("PASS chat with voice disabled")
	a.send_chat(74,"First")
	a.send_chat(74,"Second")
	await create_timer(.04).timeout
	b.tick(74,Vector3.UP*500)
	assert(inbox.slice(1)==[[b.username,"Hello"],[a.username,"First"],[a.username,"Second"]])
	print("PASS consecutive messages")
	var tone=PackedVector2Array()
	for i in 960:tone.append(Vector2.ONE*sin(i*.08)*.4)
	var packet=a.encode_audio(a.header(74,Vector3.ZERO),tone)
	assert(packet.size()==660 and packet.decode_s16(40)>6000)
	for y in [2,18,30]:
		a.send_to(b.host,packet)
		await create_timer(.04).timeout
		b.tick(74,Vector3.UP*y)
		var speaker=b.peers[a.host].speaker
		assert(speaker.playing==(y<30))
		assert(b.hearing==(y<30))
		if y==18:assert(speaker.volume_db< -5)
		if y==2:
			b.toggle_speaker()
			assert(not speaker.playing and not b.hearing and not b.open_mic)
			a.send_to(b.host,packet)
			await create_timer(.04).timeout
			b.tick(74,Vector3.ZERO)
			assert(not speaker.playing and not b.hearing)
			b.toggle_speaker()
			print("PASS incoming voice mute")
	print("PASS proximity")
	# Exercise the real sender with a generated stream, never a hardware mic.
	a.audio_sent.clear()
	a.prepare_input()
	var test_stream=AudioStreamGenerator.new()
	test_stream.mix_rate=48000
	a.mic.stream=test_stream
	a.open_mic=true
	a.start_mic()
	b.toggle_speaker()
	b.tick(74,Vector3.ZERO)
	await create_timer(.04).timeout
	a.tick(74,Vector3.ZERO)
	assert(a.peers[b.host].mode==a.SPEAKER_OFF and a.audio_sent.is_empty())
	b.toggle_speaker()
	b.tick(74,Vector3.ZERO)
	for i in 12:
		a.mic.get_stream_playback().push_buffer(tone)
		await create_timer(.02).timeout
		a.tick(74,Vector3.ZERO)
		b.tick(74,Vector3.ZERO)
		if b.hearing:break
	assert(b.hearing and a.audio_sent.size()>0)
	for ip in a.audio_sent:assert(ip==b.host)
	a.toggle_speaker()
	assert(a.open_mic and a.mic.playing)
	a.mute_mic()
	assert(not a.mic.playing and a.level==0. and not a.listening)
	a.audio_sent.clear()
	a.tick(74,Vector3.ZERO)
	assert(a.audio_sent.is_empty())
	print("PASS capture to peer, chat-only exclusion and independent mute")
	b.open_mic=true
	b.suspend()
	assert(not b.open_mic and not b.link and b.peers.is_empty())
	a.tick(74,Vector3.ZERO)
	for peer in a.peers.values():peer.seen-=1500
	a.tick(74,Vector3.ZERO)
	assert(a.peers.is_empty())
	print("PASS expiry")
	# Feed the capture bus without starting a real microphone.
	a.prepare_input()
	var source=AudioStreamGenerator.new()
	source.mix_rate=48000
	a.mic.stream=source
	a.start_mic()
	var output=a.mic.get_stream_playback()
	for i in 6:output.push_buffer(tone)
	var peak=0.
	for step in 30:
		await create_timer(.02).timeout
		var count=a.capture.get_frames_available()
		if not count:continue
		for frame in a.capture.get_buffer(count):
			peak=maxf(peak,absf(frame.x))
		if peak>.1:break
	assert(peak>.1)
	print("Capture peak ",peak)
	var quiet=tone.duplicate()
	for i in quiet.size():quiet[i]*=.04
	for i in 8:a.meter(quiet)
	assert(a.level>.02 and a.level<.5)
	for i in 8:a.meter(tone)
	assert(a.level>.9)
	quiet.fill(Vector2.ZERO)
	for i in 32:a.meter(quiet)
	assert(a.level<.02)
	a.meter(tone)
	a.suspend()
	assert(a.level==0.)
	print("PASS mic levels and mute")
	for peer in players:peer.leave()

	await create_timer(.3).timeout
	print("PASS voice")
	quit()
