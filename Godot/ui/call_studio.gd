extends RefCounted
# Audition changes in place. The sliders work on a separate record and
# only the final accepted edit is copied into the workshop undo log.
const K=preload("res://ui/kit.gd")
const Tone=preload("res://sound/call.gd")
const MEMO=["action","clock","sounding","stopped","spin","t","focus","yaw","pitch","pan","zoom","lamp","focus_side","joint_frame","node","active_pair","selected"]
const HEADS=["Adult","Yearling","Hatchling"]
const SIZES=[1.,.584,.366]
var saved={}
var draft={}
var base={}
var settings={}
var selected=0
var again=.0
var last_heard={}
var bars=[]
var time_label:Label
var total:Label
var headline:Label
var description:Label
var track:Panel
var sliders={}
var room=[]
var era=[]
var save_button:Button
var picked={}
var area=.0
var location=.0
var plotted={}
var play:Button
var wild=false
var wild_index=0
var rows_visible=0
var source=false
var voices=[]
var pick_voice:Button
var copy_voice:Button
var pitch_hint:Label
var tabs_local=[]

func open(e):
    if e.modal or saved:return
    e.s.resolve_surface()
    for key in MEMO:saved[key]=e.s.get(key)
    saved.joint_frame=saved.joint_frame.duplicate()
    selected=0
    wild=false
    source=false
    wild_index=0
    voices=e.wild_calls.keys()
    voices.sort_custom(func(a,b):return e.wild_calls[a].name.naturalnocasecmp_to(e.wild_calls[b].name)<0)
    e.s.spin=false
    e.s.show_angle("Whole")
    base=e.w.draft.get("call",{}).duplicate()
    draft=e.w.draft.duplicate(true)
    settings=base.duplicate()
    e.modal="voice"
    e.s.preview("Idle")
    show(e)
    audition(e)

func close(e):
    if not saved:return
    e.s.actor.juvenile=.0
    while e.s.lamp!=saved.lamp:e.s.change_light()
    for key in saved:
        if key!="lamp":e.s.set(key,saved[key])
    saved={}
    e.s.dirty=true
    e.s.initial=true
    e.fixed.show()
    e.display_handles()
    bars.clear()
    sliders.clear()
    picked.clear()
    era.clear()
    room.clear()
    draft={}
    last_heard={}
    plotted={}
    settings={}
    again=.0

func choose(e,p,code,name,x,y,width,height,style="plain",icon="",on=false,size=15,tip=""):
    return e.btn(p,"voice:"+code,name,x,y,width,height,style,icon,on,size,K.BOLD,tip)

func show(e):
    if not saved:return
    K.clear(e.overlay)
    e.fixed.hide()
    e.s.modeling=false
    e.s.pulling=false
    e.s.sculpting=false
    e.s.tweak=false
    e.s.joint_mode=false
    e.s.limb_page=""
    bars.clear()
    picked.clear()
    sliders.clear()
    era.clear()
    room.clear()
    plotted={}
    tabs_local.clear()
    var side=e.aside
    var wide=e.size.x
    area=wide-side
    var middle=e.size.y-e.HEAD-e.FOOT
    var span=side-48.
    var compact=middle<697.
    var head=K.panel(e.overlay,0,0,wide,e.HEAD,K.INK)
    var rail=K.panel(e.overlay,0,e.HEAD,side,middle,Color("131f22"))
    var foot=K.panel(e.overlay,0,e.size.y-e.FOOT,wide,e.FOOT,K.INK)
    K.line(head,0,e.HEAD-1,wide)
    K.line(rail,side-1,0,1.,middle)
    K.line(foot,0,0,wide)
    choose(e,head,"cancel","",25,17,42,42,"circle","back",false,15,"Cancel  ·  Esc")
    K.text(head,"Calls",86,15,side-97,45,27,K.IVORY,K.TITLE)
    var tabs=K.panel(head,side+.5*area-184,15,368,46,Color("1b282b"),K.SEAM)
    for i in 3:
        era.append(choose(e,tabs,"age"+str(i),HEADS[i],4+i*120,4,120,38,"quiet","",i==selected,15))
    choose(e,head,"lamp",e.s.LAMPS[e.s.lamp][0],wide-180,17,147,41,"plain","sun" if e.s.lamp<2 else "moon",false,14)
    var mode=K.panel(rail,24,14,span,46,Color("0e181a"),K.SEAM)
    var unit=(span-8.)*.5
    tabs_local.append(choose(e,mode,"tones","Voice",4,4,unit,38,"quiet","",not wild,15,"Edit this animal’s voice"))
    tabs_local.append(choose(e,mode,"wild","Field calls"+("  ·  %d"%voices.size() if voices else ""),4+unit,4,unit,38,"quiet","",wild,15,"Browse calls learned in the wild"))
    if wild:field(e,rail,span,middle)
    else:instruments(e,rail,span,middle,compact)
    var scene=K.group(e.overlay,side,e.HEAD,area,middle)
    var name=K.text(scene,e.w.moniker,28,21,area-360,47,28,K.IVORY,K.TITLE)
    name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    headline=K.text(scene,"",31,68,area-70,29,16,K.GOLD,K.BOLD)
    var lens=K.panel(scene,area-290,27,260,42,Color("111d20dd"),K.SEAM)
    for i in 3:
        var which=["Whole","Head","Side"][i]
        room.append(choose(e,lens,"cam_"+which,which,4+i*84,4,84,34,"quiet","",e.s.focus==which,14))
    var length=minf(724.,area-84.)
    var transport=K.panel(scene,.5*(area-length),middle-102,length,76,Color("0e191bef"),K.SEAM,8,true)
    play=choose(e,transport,"play","",14,15,45,45,"circle","play",false,16,"Play your voice  ·  Space")
    var width=length-165.
    var x0=79.
    var count=floori(width/4.)
    for i in count:
        var x=x0+i*4.
        var bar=K.line(transport,x,36.,2.67,3.,K.MUTED)
        bars.append(bar)
    track=K.panel(transport,x0-1,11,1.53,54.,K.IVORY)
    time_label=K.text(transport,"",length-89.,16.,72.,22.,16,K.IVORY,K.BOLD,2)
    total=K.text(transport,"",length-89.,38.,72.,21.,13,K.MUTED,K.FONT,2)
    K.icon(foot,"voice",27,26,23,K.GOLD)
    K.text(foot,"Voice follows the body as it grows",63,8,wide-492,27,16,K.IVORY,K.BOLD)
    var hint="Age is a preview. Press Y in the wild to call across the valley."
    if wild:hint="Select a call, then M to match it. Space plays your voice." if voices else "Hold Sense, then stop behind an adult to hear its call."
    if e.pad_mode:
        hint="D-pad to select   ·   LB original   ·   RB match   ·   X your voice" if wild and voices else "Y switches voices and field calls. X plays your voice."
    K.text(foot,hint,63,34,wide-492,28,15,K.MUTED)
    choose(e,foot,"cancel","Cancel",wide-373,14,121,46)
    save_button=choose(e,foot,"apply","Use this voice",wide-232,14,206,46,"primary","",false,16,"Apply the sound to your draft")
    feedback(e)
    meter(e)

func instruments(e,rail,span:float,middle:float,compact:bool):
    var y=75.
    var rows=7
    var size=clampf(floorf((middle-349.)/rows),28.,49.)
    var col=.5*(span-7.)
    var entries=["auto"]+Tone.CATALOG.keys()
    for j in entries.size():
        var id=entries[j]
        var native=id=="auto"
        var label="Natural" if native else Tone.CATALOG[id][0]
        var help="Automatically follows the jaw, skull and neck." if native else Tone.CATALOG[id][1]
        var x=24.+(col+7.)*(j%2)
        var item=choose(e,rail,"key_"+id,label,x,y+floorf(j/2.)*size,col,size-5.,"plain","",false,14,help)
        picked[id]=item
    y+=size*rows+13.
    description=K.text(rail,"",24,y,span,42.,15,K.MUTED,K.FONT,0,true)
    y+=51.
    K.line(rail,24,y,span)
    y+=15.
    for key in Tone.BOUNDS:
        var b=Tone.BOUNDS[key]
        K.text(rail,"Pitch" if key=="pitch" else "Secondary call",24,y,span,22.,16,K.IVORY,K.BOLD)
        var output=K.text(rail,"",24,y,span,22.,15,K.GOLD,K.BOLD,2)
        var control=K.slider(rail,24,y+24.,span,26.,settings.get(key,b[2]),b[0],b[1],.25 if key=="pitch" else .01)
        K.tag(control,"voice_slider:"+key)
        control.value_changed.connect(adjust.bind(e,key))
        control.drag_ended.connect(released.bind(e))
        control.tooltip_text="Shift the whole call by up to six semitones" if key=="pitch" else "Mix in the sound of your fitted organs"
        sliders[key]=[control,output]
        y+=61. if compact else 68.
    var reset_y=minf(middle-45.,maxf(y+5.,middle-59.))
    choose(e,rail,"reset","Reset to natural",24,reset_y,span,39,"quiet","reset")

func adjust(value:float,e,key:String):
    settings[key]=value
    settings=Tone.clean(settings)
    feedback(e)
    again=.33

func released(_user_changed:bool,e):
    if again>0.:audition(e)

func feedback(e):
    var reg=settings.get("register","auto")
    for key in picked:K.themed(picked[key],"plain",key==reg)
    for key in sliders:
        var pair=sliders[key]
        var v=settings.get(key,Tone.BOUNDS[key][2])
        pair[0].set_value_no_signal(v)
        pair[1].text="%+.2f st"%v if key=="pitch" else "%d%%"%roundi(100.*v)
    Tone.store(draft,settings)
    var g=Tone.character(draft)
    var call=Tone.CATALOG[g.type]
    var layer=Tone.CATALOG[g.second][0]
    if not wild:
        description.text="Natural voice from your skull and jaws." if reg=="auto" else call[1]+"."
        if settings.has("second"):description.text=call[0]+" and "+layer.to_lower()+" from a wild call."
    elif voices:
        var original=e.wild_calls[voices[wild_index]]
        var same=settings==adapted(e,original)
        copy_voice.text="Match applied" if same else "Match my voice"
        K.themed(copy_voice,"plain",same)
        pitch_hint.text="The same two sounds, shaped by your own skull and throat." if same else "Keep both sounds and bring the pitch within your animal’s range."
    headline.text=call[0]+("    +    "+layer if g.color>.002 else "")+"     /     "+HEADS[selected]
    if wild and source and voices:headline.text="Hearing     /     "+e.wild_calls[voices[wild_index]].name
    for j in 3:K.themed(era[j],"quiet",j==selected)
    save_button.text="Use this voice" if settings!=base else "Back to builder"

func audition(e):
    again=.0
    if source:
        source=false
        feedback(e)
    e.s.actor.juvenile=preload("res://actors/growth.gd").immaturity(SIZES[selected])
    e.listen_to(draft,SIZES[selected])
    last_heard=e.s.sounding
    meter(e)

func meter(e):
    if not last_heard:return
    var d=last_heard.duration
    location=clampf(e.s.clock/d,.0,1.)
    time_label.text="%.2f s"%(location*d)
    total.text="%.2f s"%d
    if not is_same(plotted,last_heard):
        for i in bars.size():
            var x=float(i)/bars.size()
            var peak=Tone.jaw(last_heard,x*d)
            var h=2.4+42.*peak
            bars[i].position.y=38.-.5*h
            bars[i].size.y=h
        plotted=last_heard
    for i in bars.size():
        bars[i].color=K.GOLD if float(i)/bars.size()<=location else Color("52716b")
    track.position.x=79.+location*(bars.size()-1)*4.

func step(e,dt:float):
    if again>0.:
        again-=dt
        if again<=.0:audition(e)
    if location<1.:meter(e)

func handle(e,value:String):
    if e.modal!="voice":return
    if value in ["wild","tones","toggle"]:
        wild=not wild if value=="toggle" else value=="wild"
        source=false
        show(e)
        if wild and voices:listen(e)
        else:audition(e)
        return
    if value in ["next","prev","forward","backward"] or value.begins_with("sample_"):
        if not wild or not voices:return
        var new_index=wild_index
        if value.begins_with("sample_"):
            new_index=clampi(int(value.substr(7)),0,voices.size()-1)
        elif value in ["next","prev"]:
            new_index=posmod(wild_index+(1 if value=="next" else -1),voices.size())
        else:
            var count=ceili(float(voices.size())/rows_visible)
            new_index=posmod(wild_index/rows_visible+(1 if value=="forward" else -1),count)*rows_visible
        wild_index=new_index
        show(e)
        listen(e)
        return
    if value in ["match","repeat"]:
        if not wild or not voices:return
        if value=="repeat":listen(e);return
        settings=adapted(e,e.wild_calls[voices[wild_index]])
        source=false
        feedback(e)
        audition(e)
        return
    if value=="apply":
        if settings==base:e.dismiss();return
        e.w.start()
        Tone.store(e.w.draft,settings)
        e.w.commit()
        e.dismiss()
        e.changed()
        return
    if value=="cancel":
        e.dismiss()
        return
    if value=="lamp":
        e.s.change_light()
        show(e)
        return
    if value.begins_with("cam_"):
        e.s.show_angle(value.substr(4))
        show(e)
        return
    if value=="reset":settings={}
    if value.begins_with("key_"):
        settings.erase("second")
        var key=value.substr(4)
        if key=="auto":settings.erase("register")
        elif key in Tone.CATALOG:settings.register=key
    if value.begins_with("age"):selected=clampi(int(value.substr(3)),0,2)
    feedback(e)
    audition(e)

func field(e,rail,span:float,middle:float):
    if not voices:
        var center=span*.5+24.
        var base_y=middle*.385
        K.icon(rail,"voice",center-23.,base_y-48.,46.,K.GOLD)
        K.text(rail,"Listen to wildlife",24.,base_y+16.,span,31.,22,K.IVORY,K.TITLE,1)
        var tip="Hold LB and move slowly behind a wild adult. Stop nearby and keep holding until you hear the whole call." if e.pad_mode else "Hold Q and move slowly behind a wild adult. Stop nearby and keep holding until you hear the whole call."
        K.text(rail,tip,44.,base_y+66.,span-40.,137.,16,K.MUTED,K.FONT,1,true)
        return
    var height=49.
    rows_visible=clampi(floori((middle-268.)/height),4,14)
    var page=wild_index/rows_visible
    var count=ceili(float(voices.size())/rows_visible)
    var start=page*rows_visible
    var end=mini(start+rows_visible,voices.size())
    K.text(rail,"Heard in the wild",24,76,span-125.,33.,17,K.IVORY,K.BOLD)
    if count>1:
        choose(e,rail,"backward","",24+span-125.,75,32,32,"quiet","left",false,15,"Previous page")
        choose(e,rail,"forward","",24+span-32.,75,32,32,"quiet","right",false,15,"Next page")
        K.text(rail,"%d / %d"%[page+1,count],24+span-94.,75.,62.,32.,14,K.MUTED,K.BOLD,1)
    for i in range(start,end):
        var rec=e.wild_calls[voices[i]]
        var row=choose(e,rail,"sample_"+str(i),"",24,119+(i-start)*height,span,height-4.,"quiet","",i==wild_index,15,"Play "+rec.name+" in the original voice")
        var shade=K.GOLD if i==wild_index else K.MUTED
        K.icon(row,"voice",12.,12.,20.,shade)
        var name=K.text(row,rec.name,40.,3.,span-141.,37.,15,K.IVORY,K.BOLD)
        name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
        K.text(row,Tone.CATALOG[rec.type][0],span-99.,3.,85.,37.,14,shade,K.FONT,2)
    var y=middle-135.
    K.line(rail,24.,y,span)
    pitch_hint=K.text(rail,"",24.,y+12.,span,52.,15,K.MUTED,K.FONT,0,true)
    pick_voice=choose(e,rail,"repeat","Original",24.,y+70.,.426*span-4,47,"plain","play",false,14,"Listen to the original field call")
    copy_voice=choose(e,rail,"match","Match my voice",24.+.426*span+4.,y+70.,.574*span-4.,47,"plain","",false,15,"Try this sound on your own animal")

func listen(e):
    # The reference plays without opening the player's jaw. The new
    # version uses the same animated throat and growth controls as all voices.
    source=true
    again=.0
    last_heard=Tone.recording(e.wild_calls[voices[wild_index]])
    e.s.preview("Idle")
    # Keep the mixer's preview voice alive until the sample finishes.
    # Only a Call action animates the studio jaw.
    e.s.sounding=last_heard
    e.hear.emit(last_heard)
    feedback(e)
    meter(e)

func adapted(e,sample:Dictionary)->Dictionary:
    return Tone.imitate_voice(draft,sample,e.voice_scale())

