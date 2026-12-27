extends SceneTree
const Sound=preload("res://src/sfx.gd")
const S=preload("res://src/simulation.gd")
const W=preload("res://src/wire.gd")
var fail:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:fail+=1;printerr("FAIL "+what)
func _initialize()->void:call_deferred("test")
func capture_stats(cap:AudioEffectCapture)->Dictionary:
	var frames:=cap.get_frames_available()
	var stereo:=cap.get_buffer(frames)
	var peak:=0.;var energy:=0.
	for v in stereo:
		peak=maxf(peak,maxf(absf(v.x),absf(v.y)));energy+=v.length_squared()*.5
	return {"frames":frames,"peak":peak,"rms":sqrt(energy/maxi(1,frames))}
func mix_check(sfx,cap:AudioEffectCapture,volume:Dictionary,time:float)->Dictionary:
	sfx.set_levels(volume);await create_timer(.14).timeout;cap.clear_buffer()
	await create_timer(time).timeout
	return capture_stats(cap)
func test()->void:
	var audio:=Sound.new();root.add_child(audio);await process_frame
	check(audio.channels.size()==Sound.VOICES and audio.voice_players.size()==2,"bounded gameplay and separate speech voices")
	for cue in Sound.REAL_SAMPLES:
		var count:int=Sound.REAL_SAMPLES[cue].size()
		check(int(audio.real_loaded.get(cue,0))==count,"authored sample override "+cue)
		for index in count:
			var source:=load("res://assets/audio/reviewed/%s.wav"%Sound.REAL_SAMPLES[cue][index]) as AudioStreamWAV
			check(source!=null and audio.bank[cue][index].data==source.data,"actual WAV bytes selected "+cue)
	for key in Sound.BACKGROUND_FILES:
		check(audio.background.has(key),"background "+key)
		if audio.background.has(key):
			var stream:AudioStreamWAV=audio.background[key].stream
			check(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end>stream.mix_rate*8,"long loop "+key)
	var mix:=AudioServer.get_bus_index(Sound.MIXBUS)
	check(mix>0 and AudioServer.get_bus_send(mix)==&"Master","isolated game master")
	for name in [Sound.CENTER,Sound.VOICE_CENTER,Sound.AMBIENCE_BUS,Sound.MUSIC_BUS]:
		var idx:=AudioServer.get_bus_index(name)
		check(idx>mix and AudioServer.get_bus_send(idx)==Sound.MIXBUS,"routing "+str(name))
	audio.set_level("music",0.)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.MUSIC_BUS)) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.CENTER)),"category mute independent")
	audio.set_level("music",1.)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.MUSIC_BUS)) and is_zero_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Sound.MUSIC_BUS))),"100% is unity, not gain")
	# Portable config round trip, no real player's preferences touched.
	var cfg:=ConfigFile.new();var wanted:={"master":.66,"sfx":.73,"voices":.21,"ambience":.48,"music":.91}
	Sound.levels_to_config(cfg,wanted);check(Sound.levels_from_config(cfg)==wanted,"all five values persist/read back")
	check(Sound.levels_from_config(ConfigFile.new())==Sound.DEFAULT_LEVELS,"old preference file defaults safely")
	var invalid:=Sound.normalize_levels({"master":2.,"sfx":-1.,"music":"bad"})
	check(invalid.master==1. and invalid.sfx==0. and invalid.music==Sound.DEFAULT_LEVELS.music,"clamp corrupt/out of range preference values")
	var sim:=S.new();sim.add_player(1,1,0);sim.add_player(2,7,1);sim.t=650.
	var p:Dictionary=sim.players[1]
	audio.set_levels(Sound.DEFAULT_LEVELS);audio.fresh(W.unpack(W.pack(sim.frame(),1)))
	check(audio.background.wind.playing and audio.background.crickets.playing and audio.background.size()==2,"only approved wind and crickets at run start")
	var cap:=AudioEffectCapture.new();cap.buffer_length=1.5
	AudioServer.add_bus_effect(0,cap)
	var music_only:=Sound.DEFAULT_LEVELS.duplicate();music_only.ambience=0.;music_only.sfx=0.;music_only.voices=0.
	var music=await mix_check(audio,cap,music_only,.7)
	check(music.frames>1000 and music.rms<.0005,"no unapproved music loaded even at full music level")
	var ambient_only:=Sound.DEFAULT_LEVELS.duplicate();ambient_only.music=0.;ambient_only.sfx=0.;ambient_only.voices=0.
	var ambience=await mix_check(audio,cap,ambient_only,.7)
	check(ambience.frames>1000 and ambience.rms>.003 and ambience.peak<.5,"actual ambient bed at default audible level")
	var silent:=Sound.DEFAULT_LEVELS.duplicate();silent.master=0.
	var mute=await mix_check(audio,cap,silent,.4)
	check(mute.rms<.0005,"0% master actually silent")
	print("MIX DEFAULT MUSIC ",music," AMBIENCE ",ambience," MUTE ",mute)
	audio.set_levels(Sound.DEFAULT_LEVELS)
	# Intensity is local visible threats and damage; NOT global late-wave floor.
	for i in 22:
		sim.spawn(p.p,0)
		var m:Dictionary=sim.mobs.values().back();m.p=Vector2(p.p)+Vector2.from_angle(i*.28)*100.
	for i in 16:
		sim.t+=.20;audio.observe(W.unpack(W.pack(sim.frame(),1)),1);audio.advance_soundscape(.20)
	check(audio.combat_intensity>.8 and not audio.combat_music and audio.background.wind.playing and audio.background.crickets.volume_db< -10.,"combat recedes ambient without unapproved music")
	sim.mobs.clear()
	for i in 55:
		sim.t+=.20;audio.observe(W.unpack(W.pack(sim.frame(),1)),1);audio.advance_soundscape(.20)
	check(not audio.combat_music and audio.combat_intensity<.2 and audio.background.wind.playing and audio.density>.5,"late quiet returns to ambient")
	audio.pause_gate({"phase":"paused"});audio.advance_soundscape(.25);audio.advance_soundscape(.25)
	check(audio.pause_gain<.3 and audio.background.wind.playing,"paused game ducks background")
	var n:=int(audio.heard.get("partner_nudge",0));audio.nudge();audio.nudge()
	check(int(audio.heard.get("partner_nudge",0))==n+1,"nudge remains audible during pause and rate-limited")
	audio.pause_gate({"phase":"live"});audio.halt();audio.stamp=25.
	audio.audit_dry_run=true
	var efforts:=int(audio.heard.get("effort",0))
	for i in 24:audio._emit_cue("effort",str(i%4))
	check(int(audio.heard.get("effort",0))-efforts==2,"effort voice pool clamps simultaneous attacks")
	audio.set_level("voices",0.)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.VOICE_CENTER)) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.CENTER)),"voice slider separate from SFX")
	audio.halt();audio.queue_free();AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1);await process_frame
	# Actual game entry, UI signal and pause lifecycle; no player's config written.
	var game=load("res://main.tscn").instantiate();game.qa_role="r13_audio_fixture"
	root.add_child(game);game.set_process(false);game.set_physics_process(false);game.sfx.audit_dry_run=true
	game.ui.settings(game.muted);await process_frame
	check(game.ui.audio_sliders.size()==5 and game.ui.settings_open(),"five real menu sliders")
	game.ui.audio_sliders.music.value=37.;game.ui.audio_sliders.ambience.value=0.
	check(is_equal_approx(float(game.audio_levels.music),.37) and is_equal_approx(float(game.sfx.levels.music),.37),"slider signal sets actual music category")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.AMBIENCE_BUS)),"slider 0% mutes ambient bus")
	game.ui.close_settings();game.start_solo(0,false);game.gate.set_manual(true)
	game.ui.settings(game.muted);await process_frame
	var old_time:float=game.sim.t
	game.ui.audio_sliders.sfx.value=52.
	game._action("mute",null)
	check(game.state=="run" and is_equal_approx(float(game.sim.t),old_time) and game.gate.blocks_simulation(),"settings and mute do not destroy active run")
	game._action("mute",null);game.ui.close_settings()
	check(game.gate.get_status().local_manual and game.gate.blocks_simulation(),"settings close preserves original manual pause")
	game.gate.end_session();game.sfx.halt();game.queue_free();await process_frame
	print("R13 AUDIO checks=",checks," FAIL=",fail)
	quit(1 if fail else 0)
