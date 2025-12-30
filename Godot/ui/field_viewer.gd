extends RefCounted
# A window into the same living animal used by the herd and the studio.
# Stock plates are displayed instantly while the field cache streams the rig.
const View=preload("res://ui/specimen.gd")
const Calls=preload("res://sound/call.gd")
const Cache=preload("res://world/field_cache.gd")
var cache
var stage:View
var selected=""
var revision=-1
var load_after=.0
var playing=false
var near=false
var yaw=-1.245
var tilt=.122
var size_hint=Vector2i(640,304)
var model_shown=""
var sound={}
var since=.0
var clock=1.877
var drawn=-1.
var frame_due=true
var folded=false

func bind(pane,queue):
    clear()
    cache=queue
    if queue and not stage:
        stage=View.new()
        pane.add_child(stage)
        stage.msaa_3d=Viewport.MSAA_2X
        stage.brightness=1.136
        stage.setup()

func clear():
    selected=""
    revision=-1
    model_shown=""
    sound={}
    folded=false
    playing=false
    near=false
    if stage:stage.render_target_update_mode=SubViewport.UPDATE_DISABLED

func choose(owner,id:String,space:Vector2):
    var version=owner.w.stock.turn(id)
    if selected!=id or revision!=version:
        clear()
        selected=id
        revision=version
        load_after=.075
        yaw=-1.245
        tilt=.122
        clock=1.877
        frame_due=true
    var x=clampi(ceili(space.x*owner.unit*1.543),492,1080)
    var ideal=Vector2i(x,clampi(roundi(x*space.y/maxf(space.x,1.)),218,700))
    if size_hint!=ideal:
        size_hint=ideal
        frame_due=true

func gesture(delta:Vector2):
    yaw=wrapf(yaw-delta.x*.011,-PI,PI)
    tilt=clampf(tilt+delta.y*.008,-.345,.811)
    frame_due=true

func action(e,key:String):
    if not selected or not e.w.stock.recorded(e.w,selected):return
    match key:
        "guide_turn":yaw=-1.245;tilt=.122;near=false
        "guide_head":near=not near
        "guide_walk":playing=not playing
        "guide_voice":
            if sound:return
            var profile=e.w.stock.profile(selected)
            var size=profile.get("size",4.9 if selected==e.w.epic.ID else 1.)
            sound=Calls.recording(e.w.p.voices[selected]) if selected in e.w.p.voices else Calls.character(e.w.stock.appearance(selected),size)
            since=.0
            e.request.emit("guide_voice",sound)
        _:return
    frame_due=true
    if key!="guide_voice":e.cue.emit("tap")
    e.queue_redraw()

func tick(e,dt:float):
    if e.page!="journal" or e.listing not in ["Species","Herds"] or e.journal.inspecting:
        if selected:clear()
        return
    if not selected:return
    clock+=dt
    if sound:
        since+=dt
        if since>sound.duration+.04:
            sound={}
            frame_due=true
            e.queue_redraw()
    if not cache or cache.disabled or not stage:return
    if model_shown!=selected:
        load_after-=dt
        if load_after>.0:return
        var job=Cache.key(selected,0,0)
        var stock=e.w.stock
        cache.sync(stock,selected)
        if job not in cache.cache:
            cache.request(stock,selected,0,0,-1800.)
            cache.pump(stock)
        if job not in cache.cache:return
        cache.accessed(job)
        stage.size=size_hint
        stage.show_model(cache.cache[job],near,yaw,tilt)
        model_shown=selected
        cache.trim()
        frame_due=true
    var elapsed=clock-drawn
    if not frame_due and elapsed<.032:return
    if Wild.settings.reduce_motion and not playing and not sound and not frame_due:return
    if stage.size!=size_hint:stage.size=size_hint
    var a=stage.subject
    a.call_amt=Calls.jaw(sound,since)
    a.glance=sin(clock*.86)*.38 if not Wild.settings.reduce_motion else .0
    a.walking=move_toward(a.walking,1. if playing else .0,4.5*clampf(elapsed,.002,.10))
    if a.walking>.0:a.phase=fposmod(a.phase+minf(.077,elapsed)*6.29,TAU)
    a.animate(clock)
    stage.bust=near
    stage.cam_yaw=yaw
    stage.cam_pitch=tilt
    stage.point_camera()
    drawn=clock
    frame_due=Wild.settings.reduce_motion and not playing and a.walking>.0
    e.queue_redraw()

func draw(e,id:String,box:Rect2,known:bool,live=true):
    var enable=known and live and stage and cache and not cache.disabled
    if known and live:choose(e,id,box.size)
    elif selected:clear()
    var center=box.get_center()
    var ready=enable and model_shown==id
    if enable:
        e.hit("guide_turn",box)
        var hint="Drag to rotate" if ready else "Preparing model…"
        if e.hover=="guide_turn":e.align_text(hint,center.x,box.end.y-21.,13,e.MUTED,e.NUM,1)
    if ready:
        e.draw_texture_rect(stage.get_texture(),box,false)
    else:
        var plate=e.w.stock.plate(id)
        e.image(plate,box.position.x,box.position.y,box.size.x,box.size.y,Color.WHITE if known else Color("091617"))
    if not known:
        e.glyph("help",center.x,center.y,44.,e.FAINT)
        return
    if not live:return
    var cy=box.end.y-48.
    if enable:
        e.chip("guide_head","",box.position.x,cy,43.,43.,"eye","active" if near else "overlay",14,"Full body" if near else "Inspect head")
        e.chip("guide_walk","",box.position.x+50.,cy,43.,43.,"pause" if playing else "play","active" if playing else "overlay",14,"Stand still" if playing else "Walk")
    var recorded=id in e.w.p.voices
    e.chip("guide_voice","",box.end.x-43.,cy,43.,43.,"voice" if recorded else "sound","active" if sound else "overlay",15,"Replay the field call you learned" if recorded else "Hear this animal’s call")
    if sound:e.arc(Vector2(box.end.x-21.5,cy+21.5),21.,e.AU,clampf(since/maxf(.08,sound.duration),.0,1.),1.7)

