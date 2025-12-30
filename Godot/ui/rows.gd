extends RefCounted
# All edits stay on the preview model until Keep row.
const Series=preload("res://simulation/part_row.gd")
const K=preload("res://ui/kit.gd")
const BACK=Color("0f191c")
const WALL=Color("152326")
const DARK=Color("0d191cda")
const ROWS={
    "count":["Parts in row",2.,32.,1.],
    "length":["End position",.017,.983,.001],
    "sweep":["Around body",-358.,358.,1.],
    "size":["End size",.16,1.93,.01],
    "lean":["End tilt",-80.,80.,1.],
    "timing":["Phase shift",-360.,360.,1.]}
var plan=Series.new()
var previous={}
var desk:WeakRef
var comparing=false
var guide=true
var scrubbing=.0
var start_handle=Vector2.INF
var end_handle=Vector2.INF
var message=""
var tags={}
var sliders={}
var origin:Label
var legend:Label
var guide_label:Label
var accept:Button
var bar:ScrollContainer

func open(e):
    var w=e.w
    if e.modal or not w.selected:return
    if not plan.setup(w.draft,w.picked):
        e.toast("Make room for at least one more copy.")
        return
    e.s.resolve_surface()
    desk=weakref(e)
    plan.surfaces(e.s.actor.sculpt)
    previous={}
    for k in ["action","focus","pitch","yaw","spin","pan","zoom","lamp","stopped","clock","focus_side"]:
        previous[k]=e.s.get(k)
    comparing=false
    guide=true
    message=""
    e.modal="row"
    e.s.show_angle("Side")
    e.s.yaw=-1.53 if plan.base.y<=.0 or plan.mirrored else 1.53
    e.s.pitch=.289
    e.s.preview("Idle")
    e.s.stopped=true
    show(e)
    render(e)

func close(e):
    if not previous:return
    var s=e.s
    if s.dragging:s.finish()
    s.row_tool=null
    s.rebuild(e.w.draft)
    while s.lamp!=previous.lamp:s.change_light()
    for k in previous:
        if k!="lamp":s.set(k,previous[k])
    e.fixed.show()
    e.display_handles()
    previous={}
    tags.clear()
    sliders.clear()
    plan.reset()
    desk=null
    bar=null
    accept=null
    legend=null
    origin=null
    guide_label=null
    scrubbing=.0

func pin(e,node,id:String,title:String,x,y,width,height,style="plain",icon="",active=false,fs=15,tip=""):
    var c=e.btn(node,"row:"+id,title,x,y,width,height,style,icon,active,fs,K.BOLD,tip)
    tags[id]=c
    return c

func show(e):
    var scroll=bar.scroll_vertical if is_instance_valid(bar) else 0
    K.clear(e.overlay)
    tags.clear()
    sliders.clear()
    e.fixed.hide()
    e.s.pulling=false
    e.s.modeling=false
    e.s.joint_mode=false
    e.s.sculpting=false
    e.s.tweak=false
    e.s.limb_page=""
    e.s.update_handles("",false,false,-1,0,false)
    e.s.row_tool=self
    var side=e.aside
    var width=e.size.x
    var height=e.size.y
    var mid=.5*(width+side)
    var free=width-side
    var usable=height-e.HEAD-e.FOOT
    var header=K.panel(e.overlay,.0,.0,width,e.HEAD,BACK,K.CLEAR,0,false,false)
    var left=K.panel(e.overlay,.0,e.HEAD,side,usable,WALL,K.CLEAR,0,false,false)
    var lower=K.panel(e.overlay,.0,height-e.FOOT,width,e.FOOT,BACK,K.CLEAR,0,false,false)
    K.line(header,0,e.HEAD-1,width)
    K.line(left,side-1,0,1,usable)
    K.line(lower,0,0,width)
    e.btn(header,"cancel_modal","",23,17,42,42,"circle","back",false,16,K.BOLD,"Cancel   ·   Esc")
    K.text(header,"Make a row",85,16,side-102,44,25,K.IVORY,K.TITLE)
    pin(e,header,"before","Before",mid-117,17,112,42,"plain","",comparing)
    pin(e,header,"preview","Preview",mid+1,17,116,42,"plain","",not comparing)
    pin(e,header,"reset","Reset",width-133,17,112,42,"quiet","reset",false,15,"Return to the first row")
    var root=plan.root
    var title=plan.Parts.OPTIONS[root.type][0]
    var h=77.
    var m=side-48.
    K.image(left,e.detail_texture(root.type),21,9,78,58)
    K.text(left,title,112,9,side-141,31,18,K.IVORY,K.BOLD)
    origin=K.text(left,"",112,39,side-141,25,14,K.MUTED,K.FONT)
    bar=K.scrollbar(left,0,h,side-1,usable-h-4)
    var content=K.group(bar)
    content.mouse_filter=Control.MOUSE_FILTER_PASS
    var choices=plan.STYLES+["Spine"]
    var cell=floorf((m-16.)/4.)
    for j in choices.size():
        var id=choices[j]
        var hint="Continue along the back from this part" if id=="Spine" else ""
        pin(e,content,id,id,23.+j*(cell+5.),4.,cell,36.,"plain","",id==plan.style,14,hint)
    var moving=false
    for part in plan.bundle:
        if part.type in plan.Parts.LIVE or part.type in ["web","flippers"]:moving=true
    var dy=clampf(floorf((usable-h-112.)/(6. if moving else 5.)),56.,74.)
    var y=56.
    for k in ROWS:
        if not moving and k=="timing":continue
        var values=ROWS[k]
        var cap=plan.capacity if k=="count" else values[2]
        K.text(content,values[0],24,y,m-105,24,15,K.IVORY,K.BOLD)
        tags["v_"+k]=K.text(content,"",23.+m-102.,y,102,24,15,K.GOLD,K.BOLD,2)
        var track=K.slider(content,24.,y+23.,m-4.,27.,plan.value(k),values[1],cap,values[3])
        K.tag(track,"row_"+k)
        track.value_changed.connect(slide.bind(e,k))
        track.drag_ended.connect(release.bind(e))
        sliders[k]=track
        y+=dy
    pin(e,content,"mirror","Mirror",22,y,(m-7.)*.5,37,"plain","mirror",plan.mirrored)
    pin(e,content,"guides","Handles",22.+(m+7.)*.5,y,(m-7.)*.5,37,"plain","",guide)
    y+=51.
    content.custom_minimum_size=Vector2(side-11.,y+2.)
    if scroll:bar.set_deferred("scroll_vertical",scroll)
    var top=e.HEAD+19.
    pin(e,e.overlay,"light",e.s.LAMPS[e.s.lamp][0],width-344,top,129,39,"plain","moon" if e.s.lamp in [2,3] else "sun",false,14)
    var rack=K.panel(e.overlay,width-207,top,177,39,DARK,K.SEAM)
    for n in 4:
        pin(e,rack,["in","out","whole","spin"][n],"",3+43*n,1,41,37,"quiet",["plus","minus","fit","spin"][n],n==3 and e.s.spin,14,["Zoom in","Zoom out","Reset view","Turntable"][n])
    var poses=["Idle","Walk","Run","Swim","Bite","Call"]
    var slot=clampf(floorf((free-79.)/poses.size()),56.,79.)
    var total=slot*poses.size()+54.
    var y0=height-e.FOOT
    var band=K.panel(e.overlay,mid-total*.5,y0-68.,total,47,DARK,K.SEAM)
    pin(e,band,"pause","",4,4,40,39,"quiet","play" if e.s.stopped else "pause",false,14)
    for n in poses.size():
        var id=poses[n]
        pin(e,band,"pose_"+id,id,47.+n*slot,4,slot-2,39,"quiet","",e.s.action==id,15)
    guide_label=K.halo(K.text(e.overlay,"",side+9,y0-106.,free-18.,27,14,K.IVORY,K.FONT,1))
    K.icon(lower,"copy",25,24,24,K.GOLD)
    legend=K.text(lower,"",64,10,width-482,30,17,K.IVORY,K.BOLD)
    K.text(lower,"Each copy can be adjusted separately. No extra DNA.",64,37,width-476,24,14,K.MUTED)
    e.btn(lower,"cancel_modal","Cancel",width-352,14,115,46,"plain")
    accept=pin(e,lower,"keep","Keep row",width-217,14,193,46,"primary","check",false,16)
    labels(e)

func labels(e):
    if not is_instance_valid(accept):return
    for k in sliders:
        var n=plan.value(k)
        sliders[k].set_value_no_signal(n)
        var caption="%d°"%roundi(n)
        if k=="count":caption="%d"%plan.amount
        elif k in ["length","size"]:caption="%d%%"%roundi(100.*n)
        tags["v_"+k].text=caption
    for k in plan.STYLES+["Spine"]:K.themed(tags[k],"plain",plan.style==k)
    tags.Spine.disabled=plan.paired()
    tags.Spine.tooltip_text="Place the gold handle on the back first" if plan.paired() else "Continue along the back from this part"
    K.themed(tags["mirror"],"plain",plan.mirrored)
    K.themed(tags["guides"],"plain",guide)
    K.themed(tags["preview"],"plain",not comparing)
    K.themed(tags["before"],"plain",comparing)
    var zones=plan.Parts.anatomy_zones(plan.before)
    var region=zones.get(plan.zone,"Body")
    if plan.zone!=plan.end_zone:region+=" → "+zones[plan.end_zone]
    var units=plan.bundle.size()
    origin.text=region+"   ·   "+("%d linked parts"%units if units>1 else "One part")
    var count=plan.draft.get("decorations",[]).size()
    var copies=units*(plan.amount-1)
    var span="%.2f m"%plan.total if plan.total>=.995 else "%d cm"%roundi(plan.total*100.)
    legend.text="+%d %s    ·    %d / %d fitted    ·    %s"%[copies,"parts" if copies!=1 else "part",count,plan.D.MAX_DETAILS,span]
    var hint="Drag either end on the skin   ·   Option-drag to orbit"
    if not guide:hint="Drag to orbit   ·   Scroll to zoom"
    if plan.centered>0 and guide:hint="One part on the center line   ·   Mirror applies on the sides"
    if comparing:hint="Original design"
    if message:hint=message
    if not plan.ready() and not comparing:hint="Spread the ends apart or reduce the count"
    elif plan.closest<.023 and not message and not comparing:hint="Tight spacing   ·   Drag the ends apart to give the parts room"
    accept.disabled=not plan.ready() or comparing
    guide_label.text=hint

func slide(amount:float,e,key:String):
    if e.modal!="row":return
    message=""
    comparing=false
    plan.set_parameter(key,amount)
    render(e,true)

func release(_changed:bool,e):
    if e.modal=="row":refine(e)

func render(e,interactive=false):
    e.s.rebuild(plan.before if comparing or not plan.draft else plan.draft,true)
    scrubbing=.146 if interactive else .0
    if not interactive:e.s.refine()
    labels(e)

func refine(e):
    scrubbing=.0
    e.s.refine()

func action(e,k:String):
    if e.modal!="row":return
    message=""
    var s=e.s
    if k=="keep":
        if comparing or not plan.keep(e.w):return
        var count=plan.amount
        e.dismiss()
        e.handles=true
        e.limb_page="Transform"
        e.shape_page="Transform"
        s.show_angle("Whole")
        e.changed()
        e.toast("Row of %d   ·   Select a part to adjust it"%count)
        return
    if k in plan.STYLES or k=="Spine":
        comparing=false
        plan.preset(k)
        render(e)
    elif k=="reset":
        comparing=false
        plan.setup(e.w.draft,e.w.picked)
        s.resolve_surface()
        plan.surfaces(s.actor.sculpt)
        render(e)
    elif k in ["before","preview"]:
        comparing=k=="before"
        render(e)
    elif k=="mirror":
        comparing=false
        plan.mirrored=not plan.mirrored
        if plan.style=="Ring":plan.preset("Ring")
        else:plan.grow()
        render(e)
    elif k=="guides":
        guide=not guide
        s.dirty=true
        labels(e)
    elif k in ["in","out"]:s.zoom_by(.186 if k=="in" else -.186)
    elif k=="spin":
        s.spin=not s.spin
        K.themed(tags["spin"],"quiet",s.spin)
    elif k=="whole":
        s.show_angle("Whole")
        K.themed(tags["spin"],"quiet",false)
    elif k=="light":
        s.change_light()
        show(e)
    elif k=="pause":
        s.stopped=not s.stopped
        s.dirty=true
        show(e)
    elif k.begins_with("pose_"):
        s.preview(k.trim_prefix("pose_"))
        show(e)

func step(e,dt:float):
    if scrubbing>0. and not e.s.dragging:
        scrubbing-=dt
        if scrubbing<=.0:refine(e)

func project(s,t:float)->Vector2:
    var pos=plan.point(t)
    var r=plan.rig
    var area=plan.region(t)
    var v=r.point_on(area,pos.x,pos.y)
    var b=r.binding(area,pos.x,pos.y)
    return s.rig_point(v,b)

func draw(s):
    start_handle=Vector2.INF
    end_handle=Vector2.INF
    if not guide or comparing or not plan.rig:return
    var path=PackedVector2Array()
    var view=Rect2(Vector2.ZERO,s.size)
    for i in 33:
        var at=project(s,i/32.)
        if at.is_finite():path.append(at)
    if path.size()!=33:return
    s.overlay.draw_polyline(path,Color("09171bd0"),3.8,true)
    s.overlay.draw_polyline(path,Color("efdeb6cc"),1.5,true)
    for n in range(1,plan.amount-1):
        var fraction=float(n)/(plan.amount-1)
        var dist=(2.*fraction+(plan.taper-1.)*fraction*fraction)/(1.+plan.taper)
        var centre=project(s,plan.parameter(dist))
        s.overlay.draw_circle(centre,3.8,K.INK,true,-1,true)
        s.overlay.draw_circle(centre,2.46,K.GOLD,true,-1,true)
    start_handle=path[0]
    end_handle=path[32]
    if start_handle.distance_squared_to(end_handle)<38.*38.:
        var old=end_handle
        end_handle=start_handle+Vector2(36.,-16.)
        s.overlay.draw_line(old,end_handle,Color(K.GOLD,.84),1.37,true)
    for i in 2:
        var point=start_handle if not i else end_handle
        if not view.has_point(point):continue
        var tint=K.GOLD if not i else K.IVORY
        var near=point.distance_to(s.cursor)<19.
        var size=15. if near else 13.
        s.overlay.draw_circle(point,size+2.,Color("0c171caa"),true,-1.,true)
        s.overlay.draw_circle(point,size,tint,true,-1.,true)
        s.overlay.draw_string(K.BOLD,point+Vector2(-12,5),str(1+i),HORIZONTAL_ALIGNMENT_CENTER,24,14,K.INK)

func begin(s,p:Vector2)->bool:
    if not guide or comparing:return false
    var a=p.distance_to(start_handle)
    var b=p.distance_to(end_handle)
    if minf(a,b)>22.:return false
    s.dragging="part_row"
    s.grip={"start":a<b}
    s.hit_cache.erase("layout")
    s.build_collision("layout")
    return true

func move(s,p:Vector2):
    if p.distance_squared_to(s.drag_start)<8.:return
    var at=s.hit(p,"layout")
    var first=s.grip.start
    if not at:return
    var e=desk.get_ref()
    if not e:return
    if not plan.move_end(at,first):
        message="Keep both ends on one limb, or move the gold handle first"
        labels(e)
        return
    message=""
    render(e,true)

func finish(s):
    s.hit_cache.erase("layout")
    s.refine()

