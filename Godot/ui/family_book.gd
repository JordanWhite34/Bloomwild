extends RefCounted
# This is a view of the three real population recipes. It never rolls
# preview-only specimens. Only Apply writes to the parent Workshop.
const Kit=preload("res://ui/kit.gd")
const Lineage=preload("res://simulation/lineage.gd")
const Specimen=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const ANGLES=["Profile","Walk","Face","Turn"]
var samples=[]
var origin=""
var census_sample=[]
var printed=[]
var proposals=[]
var limits=[]
const Plans=preload("res://simulation/templates.gd")
var working={}
var parent={}
var chosen=0
var views=[]
var pending=[]
var digits=[]
var sliders=[]
var plates=[]
var arrival:Label
var open_button:Button
var accept:Button
var syncing=false
var phase=.0
var mode=0
var caption=""
var angle_buttons=[]
var completed=0
var mesh_job=preload("res://ui/body_job.gd").new()
var active_card=-1
var samples_cache

static func tally(n:int):
    return str(n)+" animal" if n==1 else str(n)+" animals"

func affected(w):
    var counts=Lineage.prevalence(w.family,samples)
    var n=counts[w.active]
    if not w.active:
        for i in [1,2]:
            if not w.family.has(str(i)):n+=counts[i]
    return "Herd    ·    "+tally(n)

# Compare a recorded family as starting points for the current body.
# Quoting and loading use the exact same recipes as the animation cards.
func borrow(e,id:String,stock,draws:Array):
    origin=id
    mode=0
    phase=.0
    samples_cache=e.s.samples
    census_sample=draws
    parent=stock.appearance(id).duplicate(true)
    working=stock.families.get(id,{}).duplicate(true)
    chosen=Lineage.representative(working,draws)
    caption=stock.profile(id).name
    e.modal="family"
    e.s.visible=false
    show(e)

func open(e):
    origin=""
    census_sample=samples
    mode=0
    chosen=e.w.active
    phase=.0
    samples_cache=e.s.samples
    parent=e.w.founder.duplicate(true)
    working=e.w.family.duplicate(true)
    caption=Lineage.Design.label(e.w.original.name)
    e.modal="family"
    e.s.visible=false
    show(e)

func close():
    mesh_job.reset()
    active_card=-1
    samples_cache=null
    origin=""
    census_sample=[]
    printed.clear()
    proposals.clear()
    limits.clear()
    views.clear()
    pending.clear()
    digits.clear()
    plates.clear()
    sliders.clear()
    angle_buttons.clear()
    open_button=null
    accept=null
    arrival=null
    parent={}
    working={}

func select(e,which:int):
    var previous=chosen
    chosen=which
    if previous!=which:
        if previous not in pending:pose_one(previous)
        if chosen not in pending:pose_one(chosen)
    if chosen in pending:
        pending.erase(chosen)
        pending.push_front(chosen)
    for i in 3:
        Kit.themed(plates[i],"tile",chosen==i)
        plates[i].get_node("Check").visible=chosen==i
        plates[i].get_node("Name").add_theme_color_override("font_color",Kit.GOLD if chosen==i else Kit.IVORY)
    open_button.text="Try full design" if origin else "Edit "+Lineage.NAMES[chosen].to_lower()
    open_button.disabled=chosen in pending
    totals()

func show(e):
    var height=minf(742.,e.size.y-52.)
    var width=minf(1214.,e.size.x-58.)
    var frame=e.modal_frame(width,height)
    views.clear()
    plates.clear()
    sliders.clear()
    digits.clear()
    angle_buttons.clear()
    mesh_job.reset()
    active_card=-1
    pending=[0,1,2]
    printed=Lineage.prevalence(working,census_sample)
    proposals=[]
    limits=[]
    for i in 3:
        var plan=Lineage.member(parent,working,i)
        proposals.append(plan)
        limits.append(Plans.cost(plan,e.w))
    completed=0
    var gap=14.
    var inset=30.
    var usable=width-2.*inset
    var cw=(usable-2.*gap)/3.
    var ch=height-(323. if origin else 382.)
    Kit.text(frame,"Choose a relative" if origin else "Wild relatives",inset,21,425,42,28,Kit.IVORY,Kit.TITLE)
    Kit.text(frame,caption+"    /    "+tally(census_sample.size())+" on the island",inset,64,620,30,17,Kit.MUTED,Kit.BOLD)
    for m in ANGLES.size():
        angle_buttons.append(e.btn(frame,"family:view"+str(m),ANGLES[m],width-518+98*m,29,92,42,"plain","",mode==m))
    e.btn(frame,"cancel_modal","",width-81,29,42,42,"circle","close")
    for i in 3:
        var x=inset+(cw+gap)*i
        var y=112.
        var tile=e.btn(frame,"family:choose"+str(i),"",x,y,cw,ch,"tile","",chosen==i)
        plates.append(tile)
        var view=Specimen.new()
        view.size=Vector2i(622,roundi(622.*(ch-80.)/(cw-22.)))
        view.msaa_3d=Viewport.MSAA_2X
        tile.add_child(view)
        views.append(view)
        Kit.image(tile,view.get_texture(),11.,37.,cw-22.,ch-80.)
        var working_tag=Kit.text(tile,"Growing…",0,ch*.5-13,cw,26,15,Kit.MUTED,Kit.FONT,1)
        working_tag.name="Working"
        var title=Kit.text(tile,Lineage.NAMES[i],17.,10,cw-50,32,20,Kit.IVORY,Kit.BOLD)
        title.name="Name"
        var check=Kit.icon(tile,"check",cw-38,16,20,Kit.GOLD)
        check.name="Check"
        var link=i>0 and str(i) not in working
        var label="Parent design" if i==0 else ("Follows founder" if link else "Independent design")
        if origin:
            var quote=limits[i]
            var needed=quote[0]
            var cost="No new parts" if not needed else "%d DNA"%needed
            if quote[1]>e.w.rank:cost+="   ·   Level %d"%quote[1]
            Kit.text(tile,tally(printed[i]),17,ch-40.,cw-34,27,14,Kit.MUTED,Kit.BOLD)
            Kit.text(tile,cost,14,ch-40.,cw-31,27,14,Kit.GOLD if needed else Kit.GREEN,Kit.BOLD,2)
            continue
        Kit.text(tile,label,17,ch-40.,cw-34,27,15,Kit.GREEN if link else Kit.MUTED,Kit.BOLD)
        y+=ch+8
        var text=Kit.text(frame,"",x+2,y,cw-114,36,16,Kit.LIGHT,Kit.BOLD)
        digits.append(text)
        var slider=Kit.slider(frame,x+3,y+40,cw-8,26,0.,0.,1.,.001)
        slider.value_changed.connect(adjust.bind(i))
        Kit.tag(slider,"share:"+str(i))
        sliders.append(slider)
        if i and not link:
            e.btn(frame,"family:link"+str(i),"Relink",x+cw-102,y,102,33,"plain","reset",false,14,Kit.BOLD,"Grow from the founder again. Accept, then undo to recover this independent form.")
        else:
            e.btn(frame,"family:all"+str(i),"All",x+cw-72,y,72,33,"quiet","",false,14,Kit.BOLD,"Use this form for every individual")
    var y=height-169.
    Kit.line(frame,inset,y,usable)
    arrival=Kit.text(frame,"",inset+1,y+7.,usable if origin else usable-240.,36,16,Kit.IVORY,Kit.BOLD)
    if origin:
        Kit.text(frame,"Shape only keeps your parts and paint. Apply in the builder to buy any new parts.",inset+1,y+41.,usable,28,15,Kit.MUTED)
        Kit.line(frame,inset,height-87.,usable)
        e.btn(frame,"family:return","Body plans",inset,height-68.,178,45,"plain","back")
        accept=e.btn(frame,"family:shape","Shape only",width-438.,height-68.,186,45,"plain","bone",false,16)
        open_button=e.btn(frame,"family:apply","Try full design",width-242,height-68.,212,45,"primary","paw",false,17)
        select(e,chosen)
        return
    Kit.text(frame,"Drag to change the mix. Each animal keeps the same nest, behaviour and history.",inset+1,y+41.,usable-215.,28,15,Kit.MUTED)
    e.btn(frame,"family:reset","Reset mix",width-185.,y+20,154,40,"quiet","reset",false,16)
    Kit.line(frame,inset,height-87.,usable)
    e.btn(frame,"cancel_modal","Cancel",inset,height-68.,116,45,"plain")
    accept=e.btn(frame,"family:keep","Keep mix",width-417.,height-68.,162,45,"plain","check",false,16,Kit.BOLD,"Keep the mix in this draft and return to the current design.")
    open_button=e.btn(frame,"family:edit","Edit founder",width-243,height-68.,213,45,"primary","pencil",false,17)
    select(e,chosen)

func adjust(value:float,i:int):
    if syncing:return
    Lineage.set_share(working,i,value)
    totals()

func totals():
    if origin:
        var count=limits[chosen][2].size()
        var quote="Includes only parts you own" if count==0 else "%d new %s   ·   %d DNA"%[count,"part" if count==1 else "parts",limits[chosen][0]]
        arrival.text=caption+"   /   "+Lineage.NAMES[chosen]+"   ·   "+quote
        accept.disabled=chosen in pending
        return
    var census=Lineage.prevalence(working,samples)
    var mix=Lineage.distribution(working)
    syncing=true
    var n=census[chosen]
    for i in 3:
        digits[i].text="%.1f%%   ·   "%(100.*mix[i])+tally(census[i])
        sliders[i].value=mix[i]
        if i and not chosen and not working.has(str(i)):n+=census[i]
    syncing=false
    var msg="Changes to the founder reach "+tally(n)+" through linked relatives."
    if chosen:
        msg=("Editing this form separates it from the founder.  " if str(chosen) not in working else "Independent form.  ")+tally(n)+" will use it."
    if not n:msg="No animals currently use this form. Raise its share to see it in the wild."
    arrival.text=msg

func act(e,key:String):
    var last=int(key[-1]) if not key.is_empty() else 0
    if key.begins_with("choose"):
        select(e,clampi(last,0,2))
    elif key.begins_with("view"):
        mode=clampi(last,0,3)
        phase=.0
        for k in angle_buttons.size():Kit.themed(angle_buttons[k],"plain",k==mode)
        for i in 3:
            if i not in pending:pose_one(i)
    elif origin:
        if key=="return":
            close()
            e.modal="frames"
            e.lineups.show(e)
        elif key in ["shape","apply"] and chosen not in pending:
            var next=Plans.shape_only(origin,e.w.draft,proposals[chosen]) if key=="shape" else proposals[chosen]
            var msg=caption+"   ·   "+Lineage.NAMES[chosen]
            e.w.load_model({"name":e.w.moniker,"model":next})
            e.dismiss()
            e.handles=false
            e.s.show_angle("Whole")
            e.s.preview("Idle")
            e.page="Anatomy"
            e.group="Frame"
            e.changed()
            e.pending_scroll=0
            e.toast(msg+"   ·   "+("Your parts and paint" if key=="shape" else "Preview"))
    elif key.begins_with("all"):
        adjust(1.,clampi(last,0,2))
    elif key.begins_with("link"):
        working.erase(str(last))
        if chosen==last:chosen=0
        show(e)
    elif key=="reset":
        working.erase("mix")
        totals()
    elif key in ["keep","edit"]:
        var form=chosen if key=="edit" else e.w.active
        if key=="keep" and form and str(form) not in working:form=0
        e.w.edit_family(working,form)
        e.dismiss()
        e.handles=false
        e.s.show_angle("Whole")
        e.s.preview("Idle")
        e.page="Anatomy"
        e.group="Frame"
        e.changed()
        e.toast("Editing "+Lineage.NAMES[form].to_lower()+"   ·   Update species to apply to the island")

func pose_one(i:int):
    var v=views[i]
    v.subject.relax()
    var live=i==chosen
    v.bust=mode==2
    v.cam_yaw=-.897 if v.bust else -1.426+(.61*phase if mode==3 and live else .0)
    v.cam_pitch=.111
    v.subject.walking=1. if mode==1 and live else .0
    v.subject.phase=phase*6.22 if live and mode==1 else 1.33
    v.subject.animate(1.877+(phase if live else .0))
    v.point_camera()
    # Give projecting tusks, crests and ears space at portrait framing.
    if v.bust:v.lens.position+=v.lens.basis.z*.39*v.subject.r.size

func step(dt:float):
    if not views:return
    if pending:grow_card()
    if mode in [1,3] and chosen not in pending:
        phase+=minf(dt,.075)
        pose_one(chosen)


# Resolve a single full-detail member at a time. The user can still edit
# shares and inspect a finished animal while the next skin is assembled.
func grow_card(blocking=false):
    if not pending:return
    var result={}
    if active_card<0:
        active_card=pending.front()
        var g=proposals[active_card]
        result=samples_cache.recall(g)
        if not result:mesh_job.latest(g,Sculpt.HIGH)
    if not result:
        result=mesh_job.take(blocking)
        if not result:return
        samples_cache.remember(result)
    var i=active_card
    active_card=-1
    pending.erase(i)
    views[i].show_model(result,false)
    pose_one(i)
    completed+=1
    plates[i].get_node("Working").hide()
    if origin:accept.disabled=chosen in pending
    open_button.disabled=chosen in pending

