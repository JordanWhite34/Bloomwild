extends RefCounted

# The temporary skeleton uses the native rest vectors with independent
# timing. The preview shares the full surface but never changes a cached rig.
const K=preload("res://ui/kit.gd")
const Gait=preload("res://actors/stride.gd")
const Joints=preload("res://simulation/appendages.gd")
const Analysis=preload("res://simulation/footfall.gd")
const Bones=preload("res://ui/motion_trace.gd")
const Chart=preload("res://ui/step_strip.gd")
const MEMO=preload("res://ui/call_studio.gd").MEMO
const GUIDES={
    "adapt":"Shift from an alternating walk into a gallop.",
    "lumber":"Keep a broad base of support with long, low steps.",
    "slink":"Set each foot down low and prowl close to the ground.",
    "spring":"Push off with both hind feet to clear the ground.",
    "pace":"Move the legs on each side almost together.",
    "wade":"Lift the toes high while stepping through reeds."
}
var saved={}
var draft={}
var original={}
var settings={}
var study=Analysis.new()
var native
var running=true
var pace=.0
var speed=.5
var phase=.0
var elapsed=.0
var bones=false
var paths=true
var layer
var graph
var apply_button:Button
var play_button:Button
var notes:Label
var readout:Label
var guide:Label
var time_label:Label
var settings_ui={}
var choices={}
var activity=""

func open(e):
    if e.modal or saved:return
    var s=e.s
    s.resolve_surface()
    for key in MEMO:saved[key]=s.get(key)
    saved.joint_frame=saved.joint_frame.duplicate()
    original=e.w.draft.duplicate(true)
    draft=original.duplicate(true)
    settings=draft.get("motion",{}).duplicate()
    native=s.actor.r
    s.actor.r=s.actor.Sculpt.new().rig_only(draft,0)
    # Setup is synchronous. Any marks and attachments are already installed.
    var rig=s.actor.r
    study.setup(rig)
    e.modal="gait"
    s.show_angle("Side")
    s.initial=true
    s.spin=false
    running=not Wild.settings.reduce_motion
    pace=1. if saved.action=="Run" else .0
    phase=.16667
    elapsed=.72+phase
    speed=.5
    paths=true
    bones=false
    s.preview("Run" if pace else "Walk")
    s.stopped=true
    activity=""
    measure(e)
    show(e)

func close(e):
    if not saved:return
    var s=e.s
    s.actor.r=native
    native=null
    s.gait_phase=-1.
    s.lineage_lens=false
    while s.lamp!=saved.lamp:s.change_light()
    for key in saved:
        if key!="lamp":s.set(key,saved[key])
    s.dirty=true
    s.initial=true
    s.actor.relax()
    if is_instance_valid(graph):
        graph.scrub=Callable()
        graph.selected=Callable()
    saved={}
    graph=null
    layer=null
    settings_ui.clear()
    choices.clear()
    draft={}
    original={}
    e.fixed.show()
    e.display_handles()

func button(e,p,key,title,x,y,w,h,style="plain",icon="",state=false,sz=15,tip="")->Button:
    return e.btn(p,"gaitlab:"+key,title,x,y,w,h,style,icon,state,sz,K.BOLD,tip)

func show(e):
    if not saved:return
    var s=e.s
    var first=graph.first if is_instance_valid(graph) else 0
    var active=graph.active if is_instance_valid(graph) else -1
    e.lineage_view.pose_mode(e)
    K.clear(e.overlay)
    settings_ui.clear()
    choices.clear()
    var side=e.aside
    var wide=e.size.x
    var width=wide-side
    var height=e.size.y-e.HEAD-e.FOOT
    var head=K.panel(e.overlay,0,0,wide,e.HEAD,K.INK,K.CLEAR,0,false,false)
    var rail=K.panel(e.overlay,0,e.HEAD,side,height,Color("131f22"),K.CLEAR,0,false,false)
    var foot=K.panel(e.overlay,0,e.size.y-e.FOOT,wide,e.FOOT,K.INK,K.CLEAR,0,false,false)
    K.line(head,0,e.HEAD-1,wide)
    K.line(rail,side-1,0,1.,height)
    K.line(foot,0,0,wide)
    button(e,head,"cancel","",25,17,42,42,"circle","back",false,15,"Cancel   ·   Esc")
    K.text(head,"Locomotion",85,14,side-98,46,27,K.IVORY,K.TITLE)
    var tabs=K.panel(head,side+.5*width-121,15,242,46,Color("1b282b"),K.SEAM)
    button(e,tabs,"walk","Walk",4,4,117,38,"quiet","",not pace)
    button(e,tabs,"run","Run",121,4,117,38,"quiet","",pace>.5)
    button(e,head,"lamp",s.LAMPS[s.lamp][0],wide-180,17,147,41,"plain","sun" if s.lamp<2 else "moon",false,14)
    var span=side-48.
    K.heading(rail,"Gait",24,14,span)
    var y=47.
    var cell=floorf((span+7.)/3.)
    for j in Joints.GAITS.size():
        var key=Joints.GAITS.keys()[j]
        choices[key]=button(e,rail,"choose_"+key,Joints.GAITS[key],24+(j%3)*cell,y+int(j/3)*41.,cell-7,35,"plain","",key==draft.gait,14,GUIDES[key])
    y+=84.
    guide=K.text(rail,"",25,y,span,43,14,K.MUTED,K.FONT,0,true)
    y+=50.
    K.line(rail,24,y,span)
    y+=8.
    var row_h=clampf((height-y-64.)/6.,42.,73.)
    for key in Gait.RANGE:
        var data=Gait.RANGE[key]
        K.text(rail,data[0],24,y,span,21.,15,K.IVORY,K.BOLD)
        var output=K.text(rail,"",24,y,span,21.,14,K.GOLD,K.BOLD,2)
        var control=K.slider(rail,24,y+21.,span,minf(28.,row_h-20.),settings.get(key,data[3]),data[1],data[2],.01)
        K.tag(control,"gait_slider:"+key)
        control.value_changed.connect(adjust.bind(e,key))
        control.tooltip_text=data[4]
        settings_ui[key]=[control,output]
        y+=row_h
    y=minf(height-48.,maxf(y+6.,height-57.))
    var half=(span-7.)*.5
    button(e,rail,"fit","Fit stride",24,y,half,39,"plain","paw",false,15,"Test three speeds. Ease any overreach with a shorter stride or a lower stance.").disabled=not study.total
    button(e,rail,"reset","Reset",31+half,y,half,39,"quiet","reset",false,15,"Restore standard motion for this gait")
    var scene=K.group(e.overlay,side,e.HEAD,width,height)
    layer=Bones.new()
    scene.add_child(layer)
    K.fill(layer)
    layer.setup(s)
    layer.study=study
    layer.show_paths=paths
    layer.show_rig=bones
    layer.marked=active
    var title=K.text(scene,e.w.moniker,29,16,width-405,44,28,K.IVORY,K.TITLE)
    title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    readout=K.text(scene,"",31,58,width-61,26,15,K.GOLD,K.BOLD)
    button(e,scene,"bones","Skeleton",width-371,24,135,38,"dark","bone",bones,14,"Show or hide bones   ·   G")
    button(e,scene,"paths","Foot paths",width-229,24,143,38,"dark","paw",paths,14,"Show where feet travel   ·   P").disabled=not study.total
    button(e,scene,"camera","",width-79,24,50,38,"dark","camera",false,15,"Switch camera")
    var tall=clampf(height*.177,85.,139.)
    var size=minf(width-48.,828.)
    var chart=K.panel(scene,(width-size)*.5,height-17.-tall,size,tall,Color("0b1719e9"),K.SEAM,8,true,false)
    play_button=button(e,chart,"play","",12,(tall-44.)*.5,44,44,"circle","pause" if running else "play",false,15,"Space to pause. Arrow keys step through the cycle.")
    var end=119.
    var more=study.total>6
    graph=Chart.new()
    chart.add_child(graph)
    K.rect(graph,65.,9.,size-65.-end,tall-18.)
    graph.shown=6
    graph.study=study
    graph.active=active
    graph.first=first
    graph.tooltip_text="Drag the timeline to pause. Choose a foot label to isolate its path."
    graph.scrub=scrub.bind(e)
    graph.selected=select.bind(e)
    K.line(chart,size-end,10,1,tall-20.)
    var top=(tall-(77. if more else 59.))*.5
    time_label=K.text(chart,"",size-116,top,112,23,15,K.IVORY,K.BOLD,1)
    button(e,chart,"speed",str(speed)+"×",size-104,top+24.,88,30,"quiet","",false,14,"Change playback speed")
    if more:
        button(e,chart,"prior","",size-108,top+55.,42,24,"quiet","left",false).disabled=not first
        button(e,chart,"next","",size-60,top+55.,42,24,"quiet","right",false).disabled=first+6>=study.total
    K.icon(foot,"paw",28,25,24,K.GOLD)
    notes=K.text(foot,"",67,8,wide-513,28,16,K.IVORY,K.BOLD)
    K.text(foot,"Solid bars show ground contact. Drag to scrub or select a foot to isolate its path." if study.total else "Place a Walker leg or restore a limb pair for a footfall preview.",67,35,wide-493,26,14,K.MUTED)
    button(e,foot,"cancel","Cancel",wide-373,14,120,46)
    apply_button=button(e,foot,"apply","Use this gait",wide-232,14,206,46,"primary","",false,16)
    sync(e)
    pose(e)

func measure(e):
    Gait.store(draft,settings)
    var rig=e.s.actor.r
    rig.set_timing(draft)
    var actor=study.observer(rig)
    study.measure(actor,pace,48)
    actor.free()
    e.s.dirty=true

func sync(e):
    for key in settings_ui:
        var data=Gait.RANGE[key]
        var v=settings.get(key,data[3])
        var slider=settings_ui[key][0]
        slider.set_value_no_signal(v)
        var value="%d%%"%roundi(100.*v)
        if key=="plant" or key=="lead":value="%+d%%"%roundi(v*100.)
        var disabled=(key=="lead" and study.pair_count<2 and study.pair_count*2==study.total) or (not study.total and key not in ["step","sway"])
        slider.editable=not disabled
        slider.modulate.a=.44 if disabled else 1.
        settings_ui[key][1].text="–" if disabled else value
    for key in choices:K.themed(choices[key],"plain",draft.gait==key)
    guide.text=GUIDES[draft.gait] if study.total else "This animal travels by bending its spine. Try a different tempo or more sway."
    var leading="%.2f m per cycle"%study.longest
    if study.total:
        var height=.0
        for row in study.rows:height=maxf(height,row.top-row.floor)
        readout.text=leading+"     ·     %d feet     ·     %d cm lift"%[study.total,roundi(height*100.)]
        var ratio=roundi(100.*study.flight)
        notes.text=("%d%% airborne"%ratio if ratio>0 else "Continuous support")+"     ·     "
        if study.peak<.005:notes.text+="Leg lengths stable on level ground"
        else:notes.text+="Peak length change %.1f%% at %s"%[study.peak*100.,study.worst.to_lower()]
    else:
        readout.text=leading+"    ·    Belly contact"
        notes.text="Belly supported"
    if activity:notes.text=activity
    apply_button.text="Use this gait" if draft!=original else "Back to builder"
    e.s.dirty=true

func adjust(value:float,e,key:String):
    if not saved:return
    settings[key]=value
    activity=""
    measure(e)
    sync(e)
    pose(e)

func select(row:int,e):
    if not graph:return
    graph.active=-1 if graph.active==row else row
    layer.marked=graph.active
    if not paths:paths=true;show(e)
    else:pose(e)

func scrub(value:float,e):
    var was=running
    running=false
    phase=fposmod(value,1.)
    if was:
        # Keep the scrub control alive throughout a captured mouse drag.
        var old=play_button
        play_button=button(e,old.get_parent(),"play","",old.position.x,old.position.y,44,44,"circle","play",false,15,"Space to play")
        old.hide()
        old.queue_free()
    pose(e)

func pose(e):
    e.s.gait_phase=phase*TAU
    e.s.clock=phase
    e.s.t=elapsed
    e.s.dirty=true
    graph.position_in_cycle=phase
    graph.queue_redraw()
    layer.queue_redraw()
    time_label.text="%d%%"%floori(100.*phase)

func step(e,dt:float):
    if running:
        var speed_mps=lerpf(2.16,4.93,pace)
        # The limb cycle repeats. Gaze, ear twitches, breath and caudal
        # sway have independent rhythms, so keep their time continuous.
        elapsed+=minf(dt,.079)*speed
        var length=maxf(study.longest,.31)
        phase=fposmod(phase+minf(dt,.079)*speed*speed_mps/length,1.)
        pose(e)
    elif e.s.dirty or e.s.spin or not e.s.dragging.is_empty():layer.queue_redraw()

func handle(e,value:String):
    if e.modal!="gait":return
    if value=="cancel":
        e.dismiss()
        return
    if value=="apply":
        if draft==original:e.dismiss();return
        e.w.start()
        e.w.draft.gait=draft.gait
        Gait.store(e.w.draft,settings)
        e.w.commit()
        e.dismiss()
        e.changed()
        return
    if value=="back" or value=="forward":
        scrub(phase+(-1. if value=="back" else 1.)/48.,e)
        return
    activity=""
    var sample=false
    match value:
        "walk","run":
            pace=1. if value=="run" else .0
            e.s.action="Run" if pace else "Walk"
            sample=true
        "fit":
            if study.total:
                var before=study.peak
                var fit=study.fit(draft,e.s.actor.r)
                if fit==draft:
                    measure(e)
                    activity="Current stride kept after checking three speeds"
                else:
                    settings=fit.get("motion",{}).duplicate()
                    measure(e)
                    activity="Level ground     ·     Peak length change %.1f%% → %.1f%%"%[100.*before,100.*study.peak]
        "reset":
            settings={}
            sample=true
        "play":running=not running
        "speed":speed=.25 if speed==1. else speed*2.
        "camera":e.s.show_angle("Whole" if e.s.focus=="Side" else "Front" if e.s.focus=="Whole" else "Side")
        "lamp":e.s.change_light()
        "bones":bones=not bones
        "paths":paths=not paths
        "prior","next":
            graph.first=clampi(graph.first+(6 if value=="next" else -6),0,6*int((study.total-1)/6))
            graph.active=-1
        _:
            if value.begins_with("choose_") and value.substr(7) in choices:
                draft.gait=value.substr(7)
                sample=true
    if sample:measure(e)
    show(e)

