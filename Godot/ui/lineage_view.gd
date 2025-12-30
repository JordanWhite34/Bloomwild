extends RefCounted
# A non-destructive viewer of actual builder states. Orbit, lighting and all
# animation controls work on the full studio surface. Keeping a step creates
# a single undo entry; scrubbing through time never alters the working copy.
const K=preload("res://ui/kit.gd")
const Trace=preload("res://simulation/ancestry.gd")
const Bones=preload("res://ui/skeleton_guide.gd")
const Growth=preload("res://actors/growth.gd")
const THEME=Color("101c1f")
const DARK=Color("101a1c")
const SIDE=Color("152326")
const FILM=Color("0c1719de")
const SIZES=[Growth.NEWBORN,Growth.YEARLING,Growth.LATE,1.]
const NAMES=["Hatchling","Young","Subadult","Adult"]
const LENSES=["Whole","Side","Head","Paws","Tail","Top"]
const ACTIONS=["Idle","Walk","Run","Swim","Feed","Bite","Call"]
const MEMO=["focus","pitch","yaw","pan","zoom","spin","stopped","action","clock","lamp","t","focus_side","active_pair","selected","node","joint_frame","inspect_bite","sounding"]
var history=[]
var steps=[]
var before={}
var token=""
var caption=""
var undo_tab=false
var moments=[]
var keepsake_tab=false
var memory_index=0
var portraits={}
var index=0
var undo_index=0
var age=1.
var skeletal=false
var show_scale=false
var bones
var previous={}
var track:HSlider
var percentage:Label
var distance_text:Label
var value_buttons=[]
var current_label:Label
var grow_button:Button
var running=false
var transport={}
var from_plans=false
var playable=[]
var progress=.0
var status:Label
var view_price:Label
var reset:Button
var title:Label
var opener:Button
var steps_per_page=6

func open(e,id="",chapter=-2):
    if e.modal not in ["","frames"]:return
    if id and not e.lineups.available(id):return
    e.s.resolve_surface()
    before=e.w.draft.duplicate(true)
    from_plans=e.modal=="frames"
    var g=e.lineups.model(id) if id else before
    token=id if id else e.wild_kind if e.wild_kind else g.get("foundation","")
    caption=e.lineups.title_for(id) if id else e.w.moniker
    var known=e.lineups.discovered.duplicate()
    if e.wild_kind and e.wild_kind not in known:known.append(e.wild_kind)
    steps=Trace.stages(token,g,known)
    history=Trace.revisions(e.w)
    index=steps.size()-1
    undo_index=history.size()-1
    undo_tab=false
    moments=[] if from_plans or e.wild_kind else e.milestones
    keepsake_tab=false
    memory_index=maxi(0,moments.size()-1)
    for i in moments.size():
        if moments[i].chapter==chapter:
            keepsake_tab=true
            memory_index=i
            break
    skeletal=false
    running=false
    show_scale=false
    age=1.
    previous.clear()
    for key in MEMO:previous[key]=e.s.get(key)
    previous.sounding=e.s.sounding.duplicate()
    previous.joint_frame=previous.joint_frame.duplicate()
    e.modal="lineage"
    e.s.preview("Idle")
    e.s.show_angle("Whole")
    show(e)
    display(e)

func close(e):
    if not previous:return
    running=false
    e.s.actor.juvenile=.0
    e.s.lineage_lens=false
    e.s.growth_ratio=1.
    e.s.actor.scale=Vector3.ONE
    if e.s.model!=e.w.draft:e.s.rebuild(e.w.draft,false)
    while e.s.lamp!=previous.lamp:e.s.change_light()
    for key in previous:
        if key!="lamp":e.s.set(key,previous[key])
    previous.clear()
    e.s.initial=true
    e.s.dirty=true
    e.fixed.show()
    e.display_handles()
    bones=null
    track=null
    value_buttons.clear()
    transport.clear()
    before={}
    history.clear()
    portraits.clear()
    moments=[]
    keepsake_tab=false
    steps.clear()

func pose_mode(e):
    e.fixed.hide()
    var s=e.s
    s.lineage_lens=true
    s.modeling=false
    s.pulling=false
    s.sculpting=false
    s.tweak=false
    s.joint_mode=false
    s.limb_page=""
    s.inspect_bite=false
    s.update_handles("",false,false,-1,0,false)

func ctl(e,p,id,label,x,y,w,h,style="plain",icon="",active=false,sz=15,tip="")->Button:
    return e.btn(p,"lineage:"+id,label,x,y,w,h,style,icon,active,sz,K.BOLD,tip)

func entries():
    return moments if keepsake_tab else history if undo_tab else steps

func which():
    return memory_index if keepsake_tab else undo_index if undo_tab else index

func chosen():
    return entries()[which()]

func show(e):
    if not previous:return
    K.clear(e.overlay)
    pose_mode(e)
    transport.clear()
    var side=e.aside
    var width=e.size.x
    var area=width-side
    var top=e.HEAD
    var bottom=e.FOOT
    var height=e.size.y-top-bottom
    var head=K.panel(e.overlay,0,0,width,top,DARK,K.CLEAR,0,false,false)
    var rail=K.panel(e.overlay,0,top,side,height,SIDE,K.CLEAR,0,false,false)
    var foot=K.panel(e.overlay,0,e.size.y-bottom,width,bottom,DARK,K.CLEAR,0,false,false)
    K.line(head,0,top-1,width)
    K.line(rail,side-1,0,1,height)
    K.line(foot,0,0,width)
    ctl(e,head,"leave","",23,17,42,42,"circle","back",false,16,"Return   ·   Esc")
    K.text(head,"Lineage",84,15,side-95,45,28,K.IVORY,K.TITLE)
    var tabs=3 if moments else 2
    var space=width-209.-maxf(273.,side-63.)
    var tab_w=minf(175.,floorf(space/tabs)-5.)
    var right=clampf(side+area*.416-tab_w*tabs*.5,260.,width-215.-(tab_w+5.)*tabs)
    ctl(e,head,"layers","Build steps",right,16,tab_w,43,"plain","bone",not undo_tab and not keepsake_tab)
    ctl(e,head,"history","Edit history",right+tab_w+5,16,tab_w,43,"plain","undo",undo_tab)
    if moments:ctl(e,head,"journey","Journey",right+2.*(tab_w+5),16,tab_w,43,"plain","story",keepsake_tab,15,"Revisit your animal at each level")
    if from_plans:ctl(e,head,"done","Back to builder",width-203,16,178,43,"quiet","back")
    var span=side-46.
    var y=19.
    var title_text="Your journey" if keepsake_tab else "Edit history" if undo_tab else "Species origins" if token in Trace.Regional.PROFILES and token in e.lineups.discovered else "Anatomy layers"
    K.heading(rail,title_text,23,y,span)
    var list=entries()
    var number=which()
    var strip_h=233.
    var room=height-strip_h-121.
    var pad=5.
    steps_per_page=clampi(floori((room-10.)/53.),3,7)
    var rows=mini(steps_per_page,list.size())
    var step_h=clampf(floorf((room-(27. if list.size()>steps_per_page else .0))/maxi(1,rows)),44.,68.)
    var start=mini(maxi(0,number-floori(rows*.48)),list.size()-rows)
    var top_y=y+39.
    if list.size()>rows:
        ctl(e,rail,"prior","",side-107,15,38,30,"quiet","back").disabled=number==0
        ctl(e,rail,"next","",side-65,15,38,30,"quiet","right").disabled=number==list.size()-1
        K.text(rail,"%d of %d"%[number+1,list.size()],side-211,13,94,33,14,K.MUTED,K.BOLD,2)
    for i in rows:
        var n=start+i
        var row=list[n]
        var active=number==n
        var text_w=span-111.
        var button=ctl(e,rail,"step_"+str(n),"",23,top_y+i*step_h,span,step_h-pad,"tile","",active,15,row.tip)
        var hue=K.GOLD if active else K.LIGHT
        if keepsake_tab and row.photo and n not in portraits:
            portraits[n]=preload("res://simulation/keepsakes.gd").print_texture(row.photo)
        if keepsake_tab and portraits.get(n):
            var height_px=minf(button.size.y-6.,43.)
            var picture=K.image(button,portraits[n],8.,(button.size.y-height_px)*.5,74.,height_px)
            picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
        elif row.source and (row.source in e.lineups.discovered or row.source in Trace.Plans.profiles()):
            var tex=Wild.plate(Trace.Plans.plate(row.source))
            if tex:K.image(button,tex,34,4,54,button.size.y-8)
        else:K.icon(button,row.icon,52.,(button.size.y-22.)*.5,22,hue)
        if not keepsake_tab:K.text(button,"%02d"%(n+1),8,0,28,button.size.y,15,hue,K.SMALL,1)
        var label=K.text(button,row.name,93,0,text_w-12,button.size.y,15,hue,K.BOLD)
        label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
        if active:K.icon(button,"check",span-30,.5*(button.size.y-16),16,K.GOLD)
    var more_y=top_y+rows*step_h+2.
    var summary="Try any past design. You can undo it before applying changes." if keepsake_tab else chosen().tip
    if undo_tab and history.size()==1:summary="Make a change in the builder to compare earlier versions here."
    var dy=minf(102.,maxf(42.,height-strip_h-more_y-6.))
    var change=K.text(rail,summary,25,more_y,span-3,dy,14,Color("c0ceca"),K.FONT,0,true)
    change.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    K.line(rail,23,height-strip_h,span)
    y=height-strip_h+13.
    K.heading(rail,"Growth",23,y,span)
    percentage=K.text(rail,"",side-224,y,201,26,15,K.GOLD,K.BOLD,2)
    y+=34.
    value_buttons.clear()
    var small_w=(span-9.)*.25
    for i in 4:
        var age_btn=ctl(e,rail,"young_"+str(i),NAMES[i],23+(small_w+3.)*i,y,small_w,37,"plain","",false,13)
        value_buttons.append(age_btn)
    y+=45.
    track=K.slider(rail,24,y,span-2,26,age,Growth.NEWBORN,1.,.001)
    K.tag(track,"age_track")
    track.value_changed.connect(slide.bind(e))
    y+=36.
    var half=(span-6.)*.5
    grow_button=ctl(e,rail,"grow","Grow",23,y,half,39,"plain","pause" if running else "play",running)
    ctl(e,rail,"size","True scale",29+half,y,half,39,"plain","fit",show_scale,14,"Keep the same camera distance as the animal grows")
    y+=49.
    distance_text=K.text(rail,"",24,y,span,38,14,K.MUTED,K.FONT,0,true)

    var scene=K.group(e.overlay,side,top,area,height)
    bones=Bones.new()
    scene.add_child(bones)
    K.fill(bones)
    bones.setup(e.s)
    bones.visible=skeletal
    var cap_w=maxf(194.,area-471.)
    title=K.text(scene,chosen().subject if keepsake_tab else caption,32,23,cap_w,43,29,K.IVORY,K.TITLE)
    title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    current_label=K.text(scene,"",34,68,area-70,27,15,K.LIGHT,K.BOLD)
    status=K.text(scene,"",34,103,area-65,24,14,K.MUTED,K.BOLD)
    ctl(e,scene,"lamp",e.s.LAMPS[e.s.lamp][0],area-398,26,144,41,"plain","sun" if e.s.lamp<2 else "moon",false,14)
    ctl(e,scene,"bones","Skeleton",area-247,26,156,41,"plain","bone",skeletal)
    ctl(e,scene,"spin","",area-84,26,51,41,"plain","spin",e.s.spin,14,"Turntable")
    var width_a=mini(650,area-82)
    var cam=K.panel(scene,.5*(area-width_a),height-122,width_a,41,FILM,K.CLEAR)
    var step_w=(width_a-85)/6.
    for i in LENSES.size():
        var camera=LENSES[i]
        var cam_button=ctl(e,cam,"cam_"+camera,camera,3+step_w*i,3,step_w-1,35,"quiet","",camera==e.s.focus,14)
        if camera=="Tail":cam_button.disabled=chosen().model.caudal=="none"
        if camera=="Paws":
            var form=chosen().model
            var grounded=false
            for n in (3 if form.form.feet=="six" else 2):
                if Trace.Design.Parts.Joints.kind(form,n)!="off":grounded=true
            cam_button.disabled=not grounded
    ctl(e,cam,"in","",width_a-83,3,39,35,"quiet","plus",false,14,"Zoom in")
    ctl(e,cam,"out","",width_a-42,3,39,35,"quiet","minus",false,14,"Zoom out")
    playable=ACTIONS.duplicate()
    if current_flying():playable.append("Glide")
    var cell=clampf(floorf((area-71.)/playable.size()),53.,80.)
    var pw=playable.size()*cell+54
    var play=K.panel(scene,.5*(area-pw),height-73,pw,49,FILM,K.SEAM)
    ctl(e,play,"pause","",6,5,39,39,"quiet","play" if e.s.stopped else "pause",false,13,"Play or hold pose   ·   Space")
    for i in playable.size():
        var action=playable[i]
        transport[action]=ctl(e,play,"pose_"+action,action,48+cell*i,5,cell-1.,39,"quiet","",action==e.s.action,15)
    K.icon(foot,"dna" if not e.wild_kind else "paw",24,24,25,K.GOLD)
    view_price=K.text(foot,"",64,8,width-511,29,17,K.IVORY,K.BOLD)
    K.text(foot,"Growth and the skeleton are previews. Only the selected adult design can be kept.",64,38,width-510,26,14,K.MUTED,K.FONT)
    ctl(e,foot,"leave","Cancel",width-389,14,126,46,"plain")
    opener=ctl(e,foot,"keep","Try this design",width-249,14,220,46,"primary","check",false,17)
    refresh(e)

func current_flying()->bool:
    var g=chosen().model
    return g.form.back=="wings" or "membrane" in Trace.Design.Parts.types(g)

func display(e):
    var g=chosen().model
    if e.s.model!=g:
        e.s.rebuild(g,true)
        e.s.refine()
    if not current_flying() and e.s.action=="Glide":
        e.s.preview("Idle")
    if e.s.focus=="Tail" and g.caudal=="none":e.s.show_angle("Whole")
    e.s.dirty=true
    refresh(e)

func refresh(e):
    current_label.text=chosen().tip if keepsake_tab else "%d / %d     ·     "%[which()+1,entries().size()]+chosen().name
    var g=chosen().model
    var cost=Trace.Plans.cost(g,e.w)
    if not e.wild_kind:
        view_price.text="Draft total     ·     %d DNA"%cost[0]
        if cost[1]>e.w.rank:view_price.text+="     ·     Requires level "+str(cost[1])
        elif cost[0]>e.w.dna:view_price.text+="     ·     Need %d more DNA"%(cost[0]-e.w.dna)
    else:view_price.text="Wildlife studio     ·     %s"%caption
    var current=g==before
    opener.text="Resume editing" if current else "Try this design"
    refresh_growth(e)

func refresh_growth(e):
    for k in 4:K.themed(value_buttons[k],"plain",absf(age-SIZES[k])<.004)
    percentage.text="%d%% of adult size"%roundi(100.*age)
    distance_text.text="The camera stays at adult distance." if show_scale else "The camera follows the animal as it grows."
    e.s.actor.juvenile=Growth.immaturity(age)
    e.s.growth_ratio=age if show_scale else 1.
    e.s.actor.scale=Vector3.ONE*e.s.growth_ratio
    e.s.dirty=true
    track.set_value_no_signal(age)
    grow_button.text="Pause growth" if running else "Grow"
    grow_button.icon=Wild.icon("pause" if running else "play")
    K.themed(grow_button,"plain",running)

func slide(value:float,e):
    running=false
    age=clampf(value,Growth.NEWBORN,1.)
    refresh_growth(e)

func step(e,dt:float):
    if not previous:return
    if running:
        age=minf(1.,age+minf(dt,.12)*.107)
        if age>=1.:running=false
        refresh_growth(e)
    if skeletal and bones:bones.queue_redraw()
    if e.s.adjusting() or e.s.pending:
        status.text="Building surface…"
    elif skeletal:
        var count=e.s.actor.g.decorations.size()
        status.text="%d vertebrae"%e.s.actor.g.spine.size()
        if count:status.text+="     ·     %d fitted %s"%[count,"part" if count==1 else "parts"]
    else:status.text=""

func change(e,value:String):
    if e.modal!="lineage":return
    if value=="leave" or value=="done":
        var return_to_plans=from_plans and value=="leave"
        e.dismiss()
        if return_to_plans:
            e.modal="frames"
            e.lineups.show(e)
        return
    if value=="keep":
        var g=chosen().model.duplicate(true)
        var label=chosen().name
        var changed=g!=before
        if changed:e.w.load_model({"name":e.w.moniker,"model":g})
        e.dismiss()
        if changed:
            e.handles=false
            e.page="Anatomy"
            e.group="Frame"
            e.s.show_angle("Whole")
            e.s.preview("Idle")
            e.changed()
            e.toast("Editing "+label+"   ·   Undo to restore")
        return
    if value in ["history","layers","journey"]:
        if value=="journey" and not moments:return
        keepsake_tab=value=="journey"
        undo_tab=value=="history"
    elif value in ["prior","next"] or value.begins_with("step_"):
        var n=which()+(-1 if value=="prior" else 1)
        if value.begins_with("step_"):n=int(value.trim_prefix("step_"))
        if n<0 or n>=entries().size():return
        if keepsake_tab:memory_index=n
        elif undo_tab:undo_index=n
        else:index=n
    elif value=="bones":skeletal=not skeletal
    elif value=="size":show_scale=not show_scale
    elif value=="grow":
        if age>.999 and not running:age=Growth.NEWBORN
        running=not running
        refresh_growth(e)
        return
    elif value.begins_with("young_"):
        var n=int(value.trim_prefix("young_"))
        if n>=0 and n<4:slide(SIZES[n],e)
        return
    elif value.begins_with("cam_"):
        var focus=value.trim_prefix("cam_")
        if focus in LENSES:e.s.show_angle(focus)
    elif value=="in" or value=="out":
        e.s.zoom_by(.172 if value=="in" else -.172)
        return
    elif value=="lamp":e.s.change_light()
    elif value=="spin":e.s.spin=not e.s.spin
    elif value=="pause":
        e.s.stopped=not e.s.stopped
        e.s.dirty=true
    elif value.begins_with("pose_"):
        var action=value.trim_prefix("pose_")
        if action=="Call":e.listen_to(chosen().model,age)
        elif action in playable:e.s.preview(action)
    else:return
    if not current_flying() and e.s.action=="Glide":e.s.preview("Idle")
    show(e)
    display(e)

