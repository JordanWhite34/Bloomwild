extends "res://tests/audio.gd"

func audition(grove):
    var h=m.habitat
    var bank=h.wood
    var q=w.wind.canopy.sites[grove]
    # The previous call keeps background sounds down for the whole reply.
    # Advance past that exchange between unrelated ascents.
    w.clock+=15.
    w.settle(q.point)
    h.reset()
    w.events.clear()
    var id=w.p.canopies.size()
    frames(2)
    var voice=bank.breeze.duplicate()
    expect(voice and voice.sender.bus=="Chorus",grove+" leaves at takeoff")
    if voice:
        var y=voice.sender.global_position.y
        frames(3)
        expect(voice.sender.global_position.y>=y+.28,grove+" leaves rise")
        frames(12)
        expect(voice.sequence==voice.sender.get_meta("sequence"),grove+" no repeat")
    w.act("jump")
    w.jump_held=true
    var height=.0
    var best=.0
    var heard={}
    var got_it=false
    for i in 736:
        w.clock+=.05
        w.p.elapsed+=.05
        w.move(.05)
        for e in w.events:m.event(e)
        w.events.clear()
        m.timer+=.05
        h.wood.step(m,.05,sky,.56,true)
        m.motifs.tick(m)
        if bank.wash>best:
            best=bank.wash
            height=w.b.y
        if i==74:stop_oneshots()
        if i%24==0:
            for speaker in m.wild_pool:
                var played=speaker.get_meta("clip","")
                if speaker.playing and played.begins_with("wood_") and not played.begins_with("wood_swirl"):
                    var key=speaker.get_meta("sequence")
                    if key in heard:continue
                    heard[key]=true
                    var found=false
                    for bone in bank.branch:
                        if speaker.global_position.is_equal_approx(bone[0]):
                            expect((bone[1]==2)==played.begins_with("wood_leaf"),grove+" leaf or branch")
                            found=true
                            break
                    expect(found and speaker.bus=="Chorus",grove+" sound anchored to mesh")
        if w.wind.canopy.emerged:
            var cue="wood_air"+str(3 if id==8 else id%3)
            got_it=m.motifs.recent==cue
            break
    print(grove,"   %d branch sounds, maximum %.2f at %.1f m"%[heard.size(),best,height])
    expect(best>.03 and heard.size()>0,grove+" passed branches")
    expect(got_it,grove+" short phrase")
    expect(w.p.canopies.size()==id+1,grove+" ascent")
    w.act("hail")
    var before=bank.next
    frames(22)
    expect(bank.next==before,grove+" room for the answer")
    expect(w.sky.company.size()==2 and w.contact_call.quiet_until>w.clock,grove+" call thins the ambience")
    w.settle(q.point+Vector2(78.,92.))
    frames(27)
    expect(bank.wash<.029,grove+" open air")
    stop_oneshots()

func _ready():
    add_child(sky)
    sky.setup()
    add_child(m)
    w=World.new()
    w.started=true
    w.p.stage=5
    w.p.level=6
    w.form.back="wings"
    w.refresh_stats()
    m.attach(w)
    var wood=m.habitat.wood
    var clips=wood.clips
    expect(clips.header.size()==12 and clips.samples.is_empty(),"takes are lazy")
    var keys=wood.spans.keys()
    for key in keys:
        var source=Wild.mesh_data("botany",key)
        var valid=true
        var offsets={}
        for i in source.count:
            var p=source.xyz[i]*1000.
            var unit=Vector3i(p.round())
            offsets[unit]=int(source.joints[i].z)
        for sample in wood.spans[key]:
            var pos=Vector3(sample[0],sample[1],sample[2])
            var rounded=Vector3i((pos*1000.).round())
            if offsets.get(rounded,-1)==sample[3]:continue
            var found=false
            for i in source.count:
                if pos.distance_to(source.xyz[i])<.001 and int(source.joints[i].z)==sample[3]:
                    found=true
                    break
            if not found:valid=false
        expect(valid and wood.spans[key].size()>=24,key+" source mesh")
    for key in w.wind.canopy.sites:audition(key)
    expect(clips.loaded_bytes<2.1*1048576 and "wood_air3" in clips.samples,"final phrase in memory")
    m.attach(World.new())
    expect(not wood.breeze and not wood.branch and wood.wash==.0,"new lineage")
    stop_oneshots()
    var old=m.play_clip("wood_leaf1",1.,.5,m.field.player.pos,"Chorus",1,121.)
    old.max_distance=77.
    old.unit_size=15.3
    old.stop()
    var replacement=m.play_clip("grass2",1.,.43,m.field.player.pos,"Chorus",2)
    expect(replacement==old and old.max_distance==46. and absf(old.unit_size-7.86)<.01,"restore range when sharing a voice")
    m.shutdown()
    expect(not clips.source and not clips.samples,"close recordings")
    for i in 4:await get_tree().process_frame
    print("Highwood ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

