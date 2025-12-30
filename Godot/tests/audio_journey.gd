extends Node
## Run an uninterrupted cross-island survey without waiting for a full
## hour of wall time. Godot's stream resources give the real song lengths.
## Advance the long tracks on the same clock as movement, climate and AI.
## One-shots use real players. Use audio_reel to check final stereo output.
## godot --headless res://tests/audio_journey.tscn -- --qa --minutes=60 [--cutovers]
## With --cutovers, step the studio and menus without advancing the world.
## For controls, album playback and archive changes see audio_transport.
const World=preload("res://simulation/simulation.gd")
const Climate=preload("res://world/climate.gd")
const Founders=preload("res://simulation/founders.gd")
const DT=1./20.
const ROUTE=["ember","star","home","den6","den10","grove","den38","den40","den37","den24","den21",
    "den14","den16","den27","den35","den36","den7","tide","den26","den41","den25","den8","den3"]
const SOLO=["grass","leaf","stone","sand","frost","wade","swim","silt"]
class ClockTrack:
    var stream
    var volume_db=-80.
    var playing=false
    var stream_paused=false
    var t=.0
    var starts=0
    var plays=0
    func _init(node):stream=node.stream
    func play(at=.0):
        playing=true
        t=at
        if at<.1:starts+=1
        plays+=1
    func stop():playing=false
    func get_playback_position():return t
    func update(delta:float):
        if not playing or stream_paused:return
        t+=delta
        if t>=stream.get_length():playing=false

class Meter extends "res://sound/mixer.gd":
    var hits=[]
    func play_clip(id:String,pitch:float,gain:float,at:Vector2=Vector2.INF,
            channel:String="Effects",rank:int=2,altitude:float=INF):
        var sender=super.play_clip(id,pitch,gain,at,channel,rank,altitude)
        if sender:
            var distance=at.distance_to(field.player.pos) if at.is_finite() else .0
            hits.append([id,pitch,gain,channel,distance])
        return sender

var m=Meter.new()
var sky=Climate.new()
var camera=Camera3D.new()
var w:World
var real_tracks={}
var names={}
var route_index=0
var target=""
var start=.0
var start_distance=.0
var last_progress=.0
var destination=Vector2.ZERO
var total=.0
var duration=3600.
var progress=.0
var at_rest=.0
var record={}
var log={}
var waiting=false
var reports=0
var repeats={}
var actual={}
var since={}
var minimum_gap=INF
var segment=0.
var sequence=[]
var shortest=INF
var stops={}
var recent={}
var longest=.0
var last_spot=.0
var last_song=""
var checks=0
var errors=0
var previous=""
var steps=0
var direct=0
var seen={}
var replay=0
var hailed=0
var next_hail=31.
var next_sense=19.
var previous_mode=""
var long_quiet=.0
var last_music=.0
var misses=0
var frames=0
var cutovers=false
var menu_count=0
var studio_count=0
var far_replies=0
var replies=0
var maximum=.0
var held_tracks={}
var next_menu=77.65

func check(ok:bool,note:String):
    checks+=1
    if ok:return
    errors+=1
    if errors<8:push_error("Sound journey "+note)

func add(map:Dictionary,name:String,amount=1):
    map[name]=map.get(name,0)+amount

func plan():
    target=ROUTE[route_index%ROUTE.size()]
    route_index+=1
    destination=w.sites[target].pos if target in w.sites else w.nest.pos if target=="home" else w.ranges.dens[target].pos
    start=total
    start_distance=w.p.distance
    last_progress=total
    progress=w.p.distance
    w.approach(destination)
    log={"at":roundi(total),"where":target,"start":w.player.pos,"spots":{},"score":{},"rain":0,"contacts":0,"steps":0,"battle":0,"sight":0}
    print("Leave %.1f  %s to %s  %.1f m"%[total,str(w.player.pos),target,w.player.pos.distance_to(destination)])

func arrival():
    log.seconds=roundi(total-start)
    log.meters=roundi(w.p.distance-start_distance)
    log.end=w.player.pos
    var gap=destination.distance_to(w.player.pos)
    log.error=snappedf(gap,.01)
    print("Route ",log)
    if gap>4.:misses+=1
    waiting=true
    at_rest=total+12.5+5.*sin(.63*route_index)

func gram(voice:Array):
    var id:String=voice[0]
    var channel=voice[3]
    var base=id.trim_suffix(id.right(1)) if id.right(1).is_valid_int() else id
    if channel in ["LeftFoot","RightFoot"] and base in SOLO:
        steps+=1
        log.steps+=1
        add(record,"steps")
        if previous==id:replay+=1
        previous=id
    elif channel=="Chorus":
        var gap=total-recent.get(id,-3600.)
        recent[id]=total
        add(log.spots,base)
        add(seen,base)
        if gap<17.:
            add(record,"close_repeat")
            add(repeats,base)
        last_spot=total
    elif id.begins_with("v_"):
        log.contacts+=1
        add(record,"calls")
        last_spot=total
    elif id in ["scrape","rush","intake","venom","alert","chomp","hurt","bite"]:
        add(record,"threat")
    elif id=="discover":log.sight+=1
    if channel=="Habitat" or channel=="Chorus":direct+=1

func response(reply:Dictionary):
    var delta=w.contact_call.side-w.player.pos
    var distance=delta.length()
    replies+=1
    if distance>46.:far_replies+=1
    maximum=maxf(maximum,distance)
    var actual_source=false
    for entry in m.motion.live_calls:
        if not entry.contact or entry.owner!=reply.owner_id:continue
        var listener=entry.sender
        if not listener.playing or listener.get_meta("sequence")!=entry.sequence:continue
        var at=listener.global_position
        var direction=Vector2(at.x,at.z)-w.player.pos
        actual_source=true
        check(direction.length()<20.01 and at.distance_to(camera.global_position)<listener.max_distance,"answer reaches the listener")
        if distance>.11:
            var alignment=direction.normalized().dot(delta.normalized())
            check(alignment>.9999,"answer stays on bearing %.2f m, cosine %.6f, at %.2f s"%[distance,alignment,total])
    check(actual_source,"reply in active pool")

func break_at_menu(studio:bool,seconds:float):
    var snapshot=[w.clock,w.player.pos,w.rng.state]
    menu_count+=1
    if studio:studio_count+=1
    var before=m.main_track
    var started=m.played.size()
    for i in ceili(seconds/.17):
        var dt=minf(.17,seconds-i*.17)
        for player in m.score_voices.values():player.update(dt)
        m.tick(dt,sky,studio,not studio)
        var live=0
        for player in m.score_voices.values():
            if player.playing:live+=1
        check(live<=2 and not m.solo.playing and not m.held_scene,"single crossfade in menu")
    check(snapshot==[w.clock,w.player.pos,w.rng.state],"menu leaves ecology untouched")
    if studio:
        check(m.main_track in m.Interludes.STUDIO,"builder arrangement")
        for name in m.played.slice(started):add(held_tracks,name)
    for player in m.score_voices.values():player.update(DT)
    m.tick(DT,sky,false,false)
    check(not m.passages.studio and m.main_track not in ["forge","atelier"],"field score after menu")
    print("Break %.1f s  "%total, "studio" if studio else "map","  ",before," to ",m.main_track,"  ",m.played.slice(started))
    m.hits.clear()
    for node in m.local_pool+m.wild_pool:
        if node.playing:node.stop()

func tick():
    var dt=minf(DT,duration-total)
    total+=dt
    frames+=1
    if waiting and total>=at_rest:
        waiting=false
        plan()
    if total>=next_hail:
        next_hail=total+42.43+13.21*sin(total*.032)
        w.act("hail")
        hailed+=1
    if total>=next_sense:
        next_sense=total+43.1+8.41*cos(total*.061)
        w.act("sense")
    var sprint=fposmod(total,19.3)<4.131
    w.update(dt,Vector2.ZERO,sprint)
    check(not w.down,"survey interrupted")
    if not waiting:
        if w.p.distance-progress>1.:
            progress=w.p.distance
            last_progress=total
        if w.route.is_empty():arrival()
        elif total-last_progress>6.:
            w.approach(destination)
            last_progress=total
    var state=w.rng.state
    sky.apply(w.day,w.days,w.clock,w.region)
    var pos=w.player.pos-Wild.dir(w.player.yaw)*4.18
    camera.global_position=Wild.point(pos,2.06)
    camera.look_at(Wild.point(w.player.pos,.915))
    var reply={}
    for cue in w.events:
        if cue.event=="cry" and cue.get("contact",false) and cue.get("owner_id",""):reply=cue
        m.event(cue)
    w.events.clear()
    for k in m.score_voices:m.score_voices[k].update(dt)
    m.tick(dt,sky,false,false)
    if reply:response(reply)
    check(state==w.rng.state,"mix changed the ecology")
    for row in m.hits:gram(row)
    if m.hits:
        m.hits.clear()
        for node in m.local_pool+m.wild_pool:
            if node.playing:node.stop()
    if cutovers and total>=next_menu and not w.battle and not w.down and not w.contact_call.speaker and not w.contact_call.target and not w.duet:
        var studio=menu_count%4==1
        break_at_menu(studio,[.27,148.63,.97,23.16,6.31,57.81][menu_count%6])
        next_menu=total+89.7+31.93*sin(.73*menu_count)
    if w.battle>0.:log.battle+=1
    if sky.rain>.51:
        log.rain+=1
        add(record,"rain",dt)
    if w.night:add(record,"night",dt)
    if w.region!=previous_mode:
        add(record,"entered_"+w.region)
        previous_mode=w.region
    if w.region not in names:names[w.region]=0.
    names[w.region]+=dt
    var playing=false
    for key in m.score_voices:
        var voice=m.score_voices[key]
        if voice.playing and voice.volume_db>-37.:
            playing=true
            add(log.score,key,dt)
            add(actual,key,dt)
    if playing:last_music=total
    else:add(record,"rests",dt)
    if m.main_track!=last_song:
        if last_song:
            shortest=minf(shortest,total-segment)
            if total-segment<12.:add(stops,last_song)
        segment=total
        var primary=m.score_voices[m.main_track]
        var resumed=primary.t>.106
        if not resumed:
            minimum_gap=minf(minimum_gap,total-since.get(m.main_track,-INF))
            since[m.main_track]=total
        sequence.append("%d %s%s @%.0f"%[roundi(total),"+" if resumed else "",m.main_track,primary.t])
        last_song=m.main_track
        add(record,"cues")
    long_quiet=maxf(long_quiet,total-last_music)
    longest=maxf(longest,total-last_spot)
    if total+.00001>=60.*(reports+1):
        reports+=1
        print("Survey ",reports," min  ",roundi(w.p.distance)," m  ",w.region,"  ",m.main_track,"  ",steps," steps  ",w.days," days")

func _ready():
    if not Wild.test_run:get_tree().quit(1);return
    for arg in OS.get_cmdline_user_args():
        if arg=="--cutovers":cutovers=true
        if arg.begins_with("--minutes="):duration=clampf(60.*float(arg.trim_prefix("--minutes=")),6.,7200.)
    Wild.settings.drain=false
    w=World.new()
    w.started=true
    w.settle(Wild.Continent.ENTRY)
    w.player.model=Founders.design("stalker")
    w.p.stage=3
    w.p.level=4
    w.refresh_goals()
    w.refresh_stats()
    w.player.health=w.health_max
    w.player.food=80.
    # The soundscape is the subject. Avoid ending the survey after an
    # attack while still allowing nearby hunters and local encounters.
    w.b.immunity=duration+1.
    add_child(sky)
    sky.setup()
    add_child(camera)
    camera.current=true
    add_child(m)
    for id in m.score_voices:
        real_tracks[id]=m.score_voices[id]
        m.score_voices[id]=ClockTrack.new(real_tracks[id])
    m.attach(w)
    plan()
    while total<duration-.00001 and errors<12:
        tick()
        if frames%200==0:await get_tree().process_frame
    print("Final stretch ",log)
    var cues={}
    for key in m.score_voices:
        var node=m.score_voices[key]
        cues[key]=[node.starts,node.plays]
        m.score_voices[key]=real_tracks[key]
    print("Music starts, returns ",cues," max score gap ",long_quiet)
    print("Sequence ",sequence)
    print("Repeat gaps ",minimum_gap," minimum start to start. Shortest section ",shortest,". Short exits ",stops)
    print("Played seconds ",actual)
    print("World ",record," seconds per biome ",names)
    print("Repeated field effects ",repeats)
    print("Ambient palette ",seen," longest interlude %.1f s, %d hails, %d directional sounds, %d repeated steps, %d total"%[longest,hailed,direct,replay,steps])
    check(steps>duration*1.7 and w.p.distance>duration*2.,"travelled at a plausible pace")
    check(replay==0,"immediate repeated footstep")
    if duration>700.:
        check(misses==0,"unreached goal")
        check(names.size()>=5,"distinct biomes")
        check(seen.size()>=7,"distinct field sounds")
    m.shutdown()
    for i in 4:await get_tree().process_frame
    print("Replies ",replies,"  beyond 46 m ",far_replies,"  furthest %.1f m  "%maximum,menu_count," menu visits, ",studio_count," studio visits ",held_tracks)
    if cutovers and duration>1500.:
        check(far_replies>0,"long-distance response")
        check(menu_count>=8 and studio_count>=2 and held_tracks.has("atelier"),"menu and studio transitions")
    print("Island sound ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)

