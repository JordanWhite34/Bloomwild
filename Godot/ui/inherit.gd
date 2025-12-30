extends RefCounted
# An overlay above the normal sculpting viewport. Until 'Keep changes'
# every tool here owns only a local proposal. Orbit, zoom, light and motion
# use the same actor, surface cache and fitted bones as the main builder.
const K=preload("res://ui/kit.gd")
const Parts=preload("res://simulation/parts.gd")
const P=preload("res://simulation/templates.gd")
const G=preload("res://simulation/inheritance.gd")
const INFO=G.REGIONS
const CONTENT=Color("152326")
const SHELF=Color("0f191c")
const FADE=Color("101c20ef")
const LABEL=Color("b5c5c0")
const TAGS={"Founders":"bone","Wildlife":"paw","Saved":"library"}
var source:Dictionary
var before:Dictionary
var draft:Dictionary
var zones:Dictionary
var chosen=[]
var roots=[]
var listing=[]
var subjects=[]
var weights={}
var source_token=""
var subject_index=0
var active="head"
var collection="Founders"
var selecting=false
var viewing="blend"
var controls={}
var rate:Label
var track:HSlider
var guide:Label
var preview:Label
var info:Label
var origin:Label
var keep:Button
var slider_holder:Control
var more:Control
var delta_price:Label
var error=""
var comparisons=[]
var selected_part=0
var previous={}
var scrubbing=.0

func open(e,token=""):
    e.s.resolve_surface()
    before=e.w.draft.duplicate(true)
    previous={"focus":e.s.focus,"pitch":e.s.pitch,"yaw":e.s.yaw,"pan":e.s.pan,"zoom":e.s.zoom,"spin":e.s.spin,
        "stopped":e.s.stopped,"action":e.s.action,"clock":e.s.clock,"lamp":e.s.lamp}
    # Allow the viewport to keep orbiting during fitting. Handles and ink
    # are restored when the player returns to the original workspace.
    e.fixed.hide()
    e.s.modeling=false
    e.s.pulling=false
    e.s.sculpting=false
    e.s.tweak=false
    e.s.joint_mode=false
    e.s.limb_page=""
    e.s.update_handles("",false,false,-1,0,false)
    e.s.preview("Idle")
    e.s.show_angle("Whole")
    e.modal="inherit"
    subjects.clear()
    for key in P.profiles():
        subjects.append({"key":key,"label":e.lineups.title_for(key),"category":"Founders"})
    for key in e.lineups.discovered:
        if key not in Wild.book.bestiary and key not in [P.Stock.Epic.ID,"deepbell"] and not e.lineups.custom(key):continue
        subjects.append({"key":key,"label":e.lineups.title_for(key),"category":"Wildlife"})
    for j in e.w.versions.size():
        var plan=e.w.versions[j]
        subjects.append({"key":j,"label":plan.name,"category":"Saved"})
    zones.clear()
    weights.clear()
    active="head"
    viewing="blend"
    selecting=false
    selected_part=0
    var initial=0
    if not token:token="piper" if before.cranium!="hornbill" else "stalker"
    for n in subjects.size():
        if subjects[n].key is String and subjects[n].key==token:initial=n
    choose(e,initial,true)

func choose(e,index:int,first=false):
    if index<0 or index>=subjects.size():return
    var entry=subjects[index]
    subject_index=index
    source_token=entry.label
    collection=entry.category
    var id=entry.key
    source=e.w.versions[id].model.duplicate(true) if id is int else e.lineups.model(id).duplicate(true)
    source=G.Design.clean(source)
    roots=G.branches(source)
    chosen.clear()
    for item in roots:chosen.append(item.root)
    if not chosen:zones.erase("extras")
    if first:
        zones={"head":.8,"senses":1.}
        weights=zones.duplicate()
    if not roots and active=="extras":active="head"
    selecting=false
    viewing="blend"
    show(e)
    refresh(e)

func current_preview()->Dictionary:
    if viewing=="original" or draft.is_empty() and viewing=="blend":return before
    if viewing=="source":return source
    return draft

func close(e):
    if previous.is_empty():return
    scrubbing=.0
    e.s.rebuild(e.w.draft,false)
    while e.s.lamp!=previous.lamp:e.s.change_light()
    for k in previous:
        if k!="lamp":e.s.set(k,previous[k])
    previous.clear()
    e.fixed.show()
    e.display_handles()
    controls.clear()
    comparisons.clear()
    source={}
    before={}
    draft={}
    keep=null

func ctl(e,c,id:String,text:String,x,y,w,h,style="plain",icon="",picked=false,sz=15,tip="")->Button:
    return e.btn(c,"inherit:"+id,text,x,y,w,h,style,icon,picked,sz,K.BOLD,tip)

func portrait(e,id):
    var tex:Texture2D
    if id is int:
        var item=e.w.versions[id]
        if item.get("preview","").begins_with("RIFF_"):
            var photo=Image.new()
            if photo.load_webp_from_buffer(Marshalls.base64_to_raw(item.preview.substr(5)))==OK:tex=ImageTexture.create_from_image(photo)
    elif e.lineups.stock and (id in e.lineups.stock.drawings or id in e.lineups.stock.families):
        tex=e.lineups.stock.plate(id)
    else:tex=Wild.plate(P.plate(id))
    return tex

func picker(e):
    var width=minf(1146.,e.size.x-48.)
    var height=minf(775.,e.size.y-58.)
    var p=e.modal_frame(width,height)
    K.text(p,"Borrow from",27,17,width-110.,43,29,K.IVORY,K.TITLE)
    ctl(e,p,"return","",width-66.,23,38,38,"circle","close")
    K.text(p,"Choose a source. You can keep adjusting individual regions afterward.",28,64,width-54.,26,15,LABEL)
    listing.clear()
    var x=28.
    for tag in TAGS:
        var tally=0
        for i in subjects.size():
            if subjects[i].category==tag:
                tally+=1
                if tag==collection:listing.append(i)
        var tab=ctl(e,p,"tab_"+tag,tag+"   "+str(tally),x,104,171,40,"plain",TAGS[tag],collection==tag,15)
        tab.disabled=tally==0
        x+=180.
    var box=K.scrollbar(p,20,164,width-40,height-247.)
    var inner=K.group(box)
    var tile=(width-72.)*.25
    inner.custom_minimum_size=Vector2(width-76.,193.*ceil(listing.size()*.25))
    for i in listing.size():
        var seq=listing[i]
        var row=subjects[seq]
        var match_id=subject_index==seq
        var block=ctl(e,inner,"pick"+str(seq),"",7+tile*(i%4),193.*floori(i/4.),tile-10.,181,"tile","",match_id,14,row.label)
        var cover=portrait(e,row.key)
        if cover:K.image(block,cover,10,7,tile-30.,129)
        else:K.icon(block,"bone",tile*.5-29,45,44,K.GOLD)
        if match_id:K.icon(block,"check",13,12,17,K.GOLD)
        K.text(block,row.label,7,139,tile-24,31,16,K.GOLD if match_id else K.IVORY,K.BOLD,1)
    if collection=="Wildlife" and not listing:K.text(p,"Find a species to learn its anatomy.",30,182,width-60,38,18,K.MUTED)
    K.line(p,25,height-80,width-50)
    ctl(e,p,"return","Return to preview",25,height-62,230,43,"plain","back")
    K.text(p,"Discover more species on the island or save a design to expand this list.",264,height-61,width-294,40,14,K.MUTED,K.FONT,2)

func show(e):
    if selecting:
        picker(e)
        return
    K.clear(e.overlay)
    e.fixed.hide()
    var sidebar=e.aside
    var width=e.size.x
    var height=e.size.y
    var w=sidebar-46.
    var top=e.HEAD
    var bottom=e.FOOT
    var header=K.panel(e.overlay,0,0,width,top,SHELF,K.CLEAR,0,false,false)
    var left=K.panel(e.overlay,0,top,sidebar,height-top-bottom,CONTENT,K.CLEAR,0,false,false)
    var foot=K.panel(e.overlay,0,height-bottom,width,bottom,SHELF,K.CLEAR,0,false,false)
    K.line(header,0,top-1,width)
    K.line(left,sidebar-1,0,1,left.size.y)
    K.line(foot,0,0,width)
    e.btn(header,"cancel_modal","",23,17,42,42,"circle","back",false,16,K.BOLD,"Cancel   ·   Esc")
    K.text(header,"Inherit anatomy",83,16,sidebar-92,44,26,K.IVORY,K.TITLE)
    var area=width-sidebar
    var mid=sidebar+.5*area
    comparisons.clear()
    for n in 3:
        var target=["original","blend","source"][n]
        comparisons.append(ctl(e,header,"look_"+target,["Before","Preview","Source"][n],mid-190+n*128,16,122,43,"plain","",viewing==target))
    ctl(e,header,"reset","Reset",width-125,16,104,43,"quiet","reset",false,15,"Clear inherited regions")
    K.heading(left,"Source animal",23,16,w)
    var picker_btn=ctl(e,left,"pick","",23,52,w,78,"tile")
    var cover=portrait(e,subjects[subject_index].key)
    if cover:K.image(picker_btn,cover,6,3,106,72)
    else:K.icon(picker_btn,"bone",39,23,33,K.MUTED)
    K.text(picker_btn,source_token,121,9,w-159,34,17,K.IVORY,K.BOLD)
    K.text(picker_btn,subjects[subject_index].category,122,43,w-160,22,14,LABEL)
    K.icon(picker_btn,"down",w-33,28,19,K.GOLD)
    K.heading(left,"Regions",23,144,w-90)
    K.text(left,"Select any",sidebar-143,143,119,26,13,K.MUTED,K.FONT,2)
    var y=182.
    var step=clampf((left.size.y-412.)/6.,42.,49.)
    controls.clear()
    var i=0
    for key in INFO:
        var row=INFO[key]
        var half=(w-7.)*.5
        var btn=ctl(e,left,"zone_"+key,row[0],23+(half+7.)*(i%2),y+step*floori(i*.5),half,step-6.,"plain",row[1],zones.has(key),14,row[2])
        if key=="extras":btn.disabled=roots.is_empty()
        controls[key]=btn
        i+=1
    y+=step*6.+9.
    K.line(left,23,y,w)
    slider_holder=K.group(left,23,y+13,w,left.size.y-y-17.)
    preview=K.text(e.overlay,"",sidebar+32,top+20,area-421,44,26,K.IVORY,K.TITLE)
    ctl(e,e.overlay,"lamp",e.s.LAMPS[e.s.lamp][0],width-344,top+21,129,39,"plain","moon" if e.s.lamp in [2,3] else "sun",false,14)
    var cam=K.panel(e.overlay,width-207,top+21,177,39,FADE,K.SEAM)
    for j in 4:
        var button=ctl(e,cam,["closer","further","whole","turn"][j],"",3+43*j,1,41,37,"quiet",["plus","minus","fit","spin"][j],j==3 and e.s.spin,14,["Zoom in","Zoom out","Reset view","Turntable"][j])
        if j==3:controls.rotation=button
    origin=K.text(e.overlay,"",sidebar+33,top+66,area-66,29,15,LABEL,K.BOLD)
    var options=["Idle","Walk","Run","Swim","Bite","Call","Glide"]
    var cell=clampf(floorf((area-69.)/options.size()),53.,80.)
    var pw=options.size()*cell+54
    var play=K.panel(e.overlay,mid-pw*.5,height-bottom-73,pw,48,FADE,K.SEAM)
    ctl(e,play,"pause","",5,4,40,40,"quiet","play" if e.s.stopped else "pause",false,14)
    for j in options.size():
        var key=options[j]
        var button=ctl(e,play,"pose_"+key,key,47+cell*j,5,cell-1.,38,"quiet","",e.s.action==key,15)
        controls["act"+key]=button
    guide=K.halo(K.text(e.overlay,"",sidebar+12,height-bottom-110,area-24,27,14,LABEL,K.FONT,1))
    K.icon(foot,"dna" if not e.wild_kind else "paw",24,24,25,K.GOLD)
    info=K.text(foot,"",62,8,width-501,31,17,K.IVORY,K.BOLD)
    delta_price=K.text(foot,"",62,38,width-501,24,14,LABEL,K.FONT)
    e.btn(foot,"cancel_modal","Cancel",width-383,14,120,46,"plain")
    keep=ctl(e,foot,"keep","Keep changes",width-248,14,220,46,"primary","check",false,17)
    side(e)
    if not source.is_empty():labels(e)


func side(e):
    var box=slider_holder
    K.clear(box)
    track=null
    var w=box.size.x
    var items=zones.keys()
    if not active in zones:active="" if not items else items.back()
    if not active:
        K.text(box,"Choose one or more regions to borrow from "+source_token+".",0,0,w,58,15,LABEL,K.FONT,0,true)
        return
    var multi=items.size()>1
    if multi:
        ctl(e,box,"prev","",0,0,35,32,"quiet","back",false,14,"Previous inherited region")
        ctl(e,box,"next","",w-35,0,35,32,"quiet","right",false,14,"Next inherited region")
    var cx=38. if multi else .0
    var title=INFO[active][0]+("   ·   %d / %d"%[items.find(active)+1,items.size()] if multi else "")
    K.text(box,title,cx,0,w-cx*2,32,15,K.GOLD,K.BOLD,1 if multi else 0)
    if active=="extras":
        K.text(box,"Keep linked parts together.",0,36,w,23,14,K.MUTED)
        more=K.group(box,0,65,w,box.size.y-65)
        fitted(e)
        return
    var l=K.text(box,"Influence",0,38,w-90,26,14,LABEL,K.BOLD)
    l.tooltip_text="Shape dimensions interpolate. A fitted organ changes as one piece."
    rate=K.text(box,"%d%%"%roundi(zones[active]*100),w-84,38,84,26,15,K.GOLD,K.BOLD,2)
    track=K.slider(box,3,68,w-6,29,zones[active],.01,1.,.01)
    K.tag(track,"fraction_"+active)
    track.value_changed.connect(adjust.bind(e,active))
    track.drag_ended.connect(release_slider.bind(e))
    if box.size.y>=136.:
        var desc=INFO[active][2]+"."
        if active in ["feet","back","mouth","crown","tail"]:desc+=" The part switches as a whole."
        K.text(box,desc,0,97,w,minf(48.,box.size.y-96.),14,K.MUTED,K.FONT,0,true)
    if box.size.y>=185.:
        ctl(e,box,"focus","View "+INFO[active][0].to_lower(),0,box.size.y-46,w,36,"plain","camera",false,14)

func fitted(e):
    K.clear(more)
    var width=more.size.x
    var i=selected_part%roots.size()
    var entry=roots[i]
    var layout=chosen.has(entry.root)
    var label=Wild.book.ornamentNames.get(entry.type,entry.type.capitalize())
    if entry.count>1:label+="   +"+str(entry.count-1)
    ctl(e,more,"prevpart","",0,0,39,36,"plain","back").disabled=roots.size()<2
    var part=ctl(e,more,"extra",label,46,0,width-92,36,"plain","check" if layout else "plus",layout,15)
    part.disabled=roots.size()<2
    ctl(e,more,"nextpart","",width-39,0,39,36,"plain","right").disabled=roots.size()<2
    if more.size.y>=71:
        K.text(more,"Set %d of %d     ·     %d selected"%[i+1,roots.size(),chosen.size()],0,40,width,28,14,LABEL,K.FONT,1)

func adjust(value:float,e,key:String):
    if e.modal!="inherit" or key!=active or not zones.has(key):return
    zones[key]=value
    weights[key]=value
    viewing="blend"
    rate.text="%d%%"%roundi(100*value)
    refresh(e,true)

func release_slider(_changed:bool,e):
    if e.modal=="inherit" and not selecting and not draft.is_empty():refine(e)

func refine(e):
    scrubbing=.0
    if e.s.editing:e.s.refine()

func labels(e):
    if selecting:return
    var subject=current_preview()
    var dirty=not draft.is_empty() and not before.recursive_equal(draft,32)
    keep.disabled=not dirty
    var allowed=subject.form.back=="wings" or "membrane" in Parts.types(subject)
    controls.actGlide.disabled=not allowed
    if not allowed and e.s.action=="Glide":e.s.preview("Idle")
    var states=["original","blend","source"]
    for i in comparisons.size():K.themed(comparisons[i],"plain",viewing==states[i])
    preview.text=source_token if viewing=="source" else e.w.moniker
    var n=zones.size()
    origin.text="Source anatomy" if viewing=="source" else "Before edits" if viewing=="original" else "Borrowing %d %s from %s"%[n,"region" if n==1 else "regions",source_token] if n else "Select a region"
    guide.text="Drag to orbit     •     Pinch or wheel to zoom     •     Shift-drag to pan"
    if draft.is_empty():
        info.text=error if error else "Select anatomy"
        info.add_theme_color_override("font_color",K.RED)
        delta_price.text="Deselect a fitted set or remove a part from your original design."
        return
    var cost=P.cost(draft,e.w)
    var unowned=cost[2]
    var tip=[]
    for id in unowned:tip.append(Wild.book.parts[id].title)
    var msg="New parts available" if unowned else "All parts owned"
    if unowned:msg=", ".join(tip)
    info.add_theme_color_override("font_color",K.IVORY)
    info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    if e.wild_kind:
        info.text="Wildlife Studio   ·   No DNA cost"
        delta_price.text="You can review these changes in the builder before updating the island."
    else:
        if cost[1]>e.w.rank:msg+="   ·   Requires level %d"%cost[1]
        elif cost[0]>e.w.dna:msg+="   ·   Need %d more DNA"%(cost[0]-e.w.dna)
        info.text="Draft total   ·   %d DNA     /     %s"%[cost[0],msg]
        info.tooltip_text=msg
        delta_price.text="Keep editing for free. DNA is spent when you apply the finished design."

func set_mesh(e,interactive=false):
    var g=current_preview()
    if not g:return
    if Wild.recipe_key(e.s.model)!=Wild.recipe_key(g):
        # A coalesced worker publishes only the last requested surface.
        # Reuse exact high-detail sculpts on Before/After comparisons.
        e.s.rebuild(g,true)
        if not interactive:e.s.refine()
    scrubbing=.14 if interactive else 0.
    labels(e)

func refresh(e,dragging=false):
    error=""
    draft=G.weave(before,source,zones,1.,chosen)
    if draft.is_empty():
        var total=before.decorations.size()+G.count_parts(source,chosen)
        error="Too many fitted parts   ·   %d / %d"%[total,G.Design.MAX_DETAILS]
    set_mesh(e,dragging)

func change(e,value:String):
    if e.modal!="inherit":return
    if value=="pick":
        selecting=true
        show(e)
    elif value=="return":
        selecting=false
        show(e)
    elif value.begins_with("tab_"):
        collection=value.trim_prefix("tab_")
        show(e)
    elif value.begins_with("pick"):
        choose(e,int(value.trim_prefix("pick")))
    elif value=="keep" and not draft.is_empty() and not keep.disabled:
        var output=draft.duplicate(true)
        var zones_size=zones.size()
        var title=source_token
        if viewing=="blend":e.s.resolve_surface()
        e.w.load_model({"name":e.w.moniker,"model":output})
        e.dismiss()
        e.page="Anatomy"
        e.group="Frame"
        e.handles=false
        e.s.show_angle("Whole")
        e.changed()
        e.pending_scroll=0
        e.toast("Inherited %d %s from %s   ·   Undo to return"%[zones_size,"region" if zones_size==1 else "regions",title])
    elif value.begins_with("look_"):
        viewing=value.trim_prefix("look_")
        set_mesh(e)
    elif value.begins_with("zone_"):
        var key=value.trim_prefix("zone_")
        if key not in INFO or (key=="extras" and not roots):return
        if zones.has(key):zones.erase(key)
        else:
            zones[key]=weights.get(key,1.)
            active=key
        K.themed(controls[key],"plain",zones.has(key))
        viewing="blend"
        side(e)
        refresh(e)
    elif value=="reset":
        zones.clear()
        weights.clear()
        viewing="blend"
        for key in INFO:K.themed(controls[key],"plain",false)
        side(e)
        refresh(e)
    elif value in ["prev","next"] and zones:
        var pos=zones.keys().find(active)+(1 if value=="next" else -1)
        active=zones.keys()[posmod(pos,zones.size())]
        side(e)
    elif value in ["prevpart","nextpart"] and roots:
        selected_part=posmod(selected_part+(1 if value=="nextpart" else -1),roots.size())
        fitted(e)
    elif value=="extra" and roots:
        var idx=roots[selected_part%roots.size()].root
        if chosen.has(idx):chosen.erase(idx)
        else:chosen.append(idx)
        if not chosen:
            zones.erase("extras")
            K.themed(controls.extras,"plain",false)
            for row in roots:chosen.append(row.root)
            side(e)
        else:fitted(e)
        viewing="blend"
        refresh(e)
    elif value=="focus":
        var camera={"head":"Head","mouth":"Head","senses":"Head","crown":"Head","feet":"Paws","tail":"Tail","limbs":"Side","frame":"Side","back":"Top"}
        e.s.show_angle(camera.get(active,"Whole"))
    elif value=="lamp":
        e.s.change_light()
        show(e)
    elif value in ["closer","further"]:e.s.zoom_by(.172 if value=="closer" else -.172)
    elif value=="turn":
        e.s.spin=not e.s.spin
        K.themed(controls.rotation,"quiet",e.s.spin)
    elif value=="whole":
        e.s.show_angle("Whole")
        K.themed(controls.rotation,"quiet",false)
    elif value=="pause":
        e.s.stopped=not e.s.stopped
        e.s.dirty=true
        show(e)
    elif value.begins_with("pose_"):
        var pose=value.trim_prefix("pose_")
        if not controls["act"+pose].disabled:
            e.s.preview(pose)
            show(e)

func step(e,dt:float):
    if scrubbing>0.:
        scrubbing-=dt
        if scrubbing<=0.:refine(e)
    if selecting:return
    if e.s.pending or e.s.adjusting():
        guide.text="Fitting anatomy…"
    elif guide.text=="Fitting anatomy…":labels(e)

