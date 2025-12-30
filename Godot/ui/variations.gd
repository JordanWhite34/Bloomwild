extends RefCounted
# Six live specimens use the production rig. Generate only one at a time
# and keep their texture between frames until previewing a new parent.
const Kit=preload("res://ui/kit.gd")
const View=preload("res://ui/specimen.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Breed=preload("res://simulation/breeding.gd")
const Plans=preload("res://simulation/templates.gd")
const TRAITS=["Powerful forequarters","High hocks and a light frame","Low belly and a balancing tail","Raised withers and a long neck","Broad skull and jaw","Tall stance and long reach"]
const WEIGHTS=[.253,.546,.852]
const ASSIMILATION=["Subtle","Balanced","Strong"]
var labels=[]
var members=[]
var views=[]
var tiles=[]
var sources=[]
var remaining=[]
var base:Dictionary
var selected=0
var strength=1
var locked_skin=false
var locked_head=false
var parent=0
var token=0
var preview=0
var view_buttons=[]
var phase=0.
var apply_button:Button

func open(e):
    base=e.w.draft.duplicate(true)
    sources=[]
    labels=[]
    for id in Plans.profiles()+e.lineups.discovered:
        if id in sources or id==base.get("foundation","") or (id not in Plans.profiles() and not id in Wild.book.bestiary and not e.lineups.custom(id) and id!=Plans.Stock.Epic.ID):continue
        sources.append(id)
        labels.append(e.lineups.title_for(id))
    for j in e.w.versions.size():
        sources.append(j)
        labels.append(e.w.versions[j].name+"   ·   Saved")
    sources.append("")
    labels.append("Current design")
    token=randi()
    parent=0
    selected=0
    preview=0
    strength=1
    locked_skin=false
    locked_head=false
    e.modal="variants"
    e.s.visible=false
    prepare(e)
    show(e)

func prepare(e):
    members.clear()
    var id=sources[parent]
    var donor=e.w.versions[id].model if id is int else e.lineups.model(id) if id else base
    for type in Breed.TYPES.size():
        var g=Breed.combine(base,donor,type,token,WEIGHTS[strength],locked_head,locked_skin)
        members.append(Plans.Design.clean(g))
    reset_queue()

func reset_queue():
    remaining=[selected]
    for i in members.size():
        if i!=selected:remaining.append(i)

func close():
    remaining.clear()
    views.clear()
    tiles.clear()
    view_buttons.clear()
    members.clear()
    sources.clear()
    base={}
    apply_button=null

func control(e,frame,cmd,title,x,y,w,h,style="plain",icon="",active=false,sz=15,tip=""):
    return e.btn(frame,"vary:"+cmd,title,x,y,w,h,style,icon,active,sz,Kit.BOLD,tip)

func show(e):
    var h=minf(781.,e.size.y-36.)
    var width=minf(1126.,e.size.x-42.)
    var pad=28.
    var wide=width-pad*2
    var frame=e.modal_frame(width,h)
    views.clear()
    tiles.clear()
    var heading="Variations"
    Kit.text(frame,heading,pad,12,254,45,27,Kit.IVORY,Kit.TITLE)
    Kit.text(frame,"Keep your parts and paint. Borrow proportions from another animal.",pad,55,wide-55,25,15,Kit.MUTED)
    e.btn(frame,"cancel_modal","",width-pad-40.,18,40,40,"circle","close")
    var x=width-pad-58
    view_buttons.clear()
    for i in range(2,-1,-1):
        x-=86.
        view_buttons.push_front(control(e,frame,["still","walk","turn"][i],["Still","Walk","Orbit"][i],x,20,81,34,"plain","",preview==i,14,"Preview this motion on the selected animal."))
    var y=95.
    var stride=(wide+12.)/3.
    var left=stride-12.
    control(e,frame,"back","",pad,y,35,36,"plain","back")
    control(e,frame,"select",labels[parent],pad+39,y,left-78,36,"plain","",false,14,"Select a body plan to blend with your own")
    control(e,frame,"next","",pad+left-35,y,35,36,"plain","right")
    for i in 3:
        control(e,frame,"strength"+str(i),ASSIMILATION[i],pad+stride+i*(left+5.)/3.,y,(left-10.)/3.,36,"plain","",strength==i,14,"How strongly to inherit the second animal’s proportions")
    var last=pad+stride*2
    var third=(left-6.)*.5
    control(e,frame,"head","Keep head",last,y,third,36,"plain","lock" if locked_head else "",locked_head,14)
    control(e,frame,"skin","Keep coat",last+third+6.,y,third,36,"plain","lock" if locked_skin else "",locked_skin,14)
    y+=52.
    var step=(h-y-85.)*.5
    for i in members.size():
        var cw=stride-12.
        var ch=step-12.
        var col=i%3
        var tier=i/3
        var tile=control(e,frame,"choose"+str(i),"",pad+stride*col,y+step*tier,cw,ch,"tile","",i==selected,14,TRAITS[i])
        var v=View.new()
        tile.add_child(v)
        v.size=Vector2i(534,334)
        v.msaa_3d=Viewport.MSAA_2X
        views.append(v)
        tiles.append(tile)
        Kit.image(tile,v.get_texture(),7,5,cw-14,ch-41)
        var tag=Kit.text(tile,Breed.TYPES[i][0],3,ch-34,cw-6,28,17,Kit.IVORY,Kit.BOLD,1)
        tag.name="Tag"
        Kit.text(tile,"0"+str(i+1),12,7,35,23,14,Kit.MUTED,Kit.SMALL)
        var icon=Kit.icon(tile,"check",cw-30,11,17,Kit.GOLD)
        icon.name="Chosen"
        var working=Kit.text(tile,"Growing…",8,ch*.43-11,cw-16,28,14,Kit.MUTED,Kit.FONT,1)
        working.name="Working"
    Kit.line(frame,pad,h-79.,wide)
    control(e,frame,"more","New variations",pad,h-61,188,42,"plain","random")
    control(e,frame,"random","Surprise me",pad+198.,h-61,148,42,"quiet","",false,15,"Start a new body with the same equipped traits.")
    e.btn(frame,"cancel_modal","Cancel",width-pad-315.,h-61.,104,42,"quiet")
    apply_button=control(e,frame,"use","Use variation",width-pad-203.,h-61.,203,42,"primary","check",false,17)
    reset_queue()
    select()

func select():
    if not tiles:return
    for i in tiles.size():
        Kit.themed(tiles[i],"tile",selected==i)
        tiles[i].get_node("Tag").add_theme_color_override("font_color",Kit.GOLD if selected==i else Kit.IVORY)
        tiles[i].get_node("Chosen").visible=selected==i
    if selected in remaining:
        remaining.erase(selected)
        remaining.push_front(selected)
    apply_button.disabled=selected in remaining

func show_parents(e):
    var width=minf(1004.,e.size.x-42.)
    var height=minf(676.,e.size.y-36.)
    var frame=e.modal_frame(width,height)
    views.clear()
    tiles.clear()
    remaining.clear()
    var wide=width-56
    Kit.text(frame,"Choose a relative",28,16,400,45,27,Kit.IVORY,Kit.TITLE)
    Kit.text(frame,"Use a founder, discovered species or saved design as the second parent.",28,61,wide,30,15,Kit.MUTED)
    var room=Kit.scrollbar(frame,20,105,width-40,height-195)
    var list=Kit.group(room)
    list.custom_minimum_size=Vector2(wide-18,ceili(labels.size()*.25)*75.)
    var cw=(wide-12.)*.25
    for i in sources.size():
        var id=sources[i]
        var tile=control(e,list,"donor"+str(i),"",6+cw*(i%4),floori(i*.25)*75.,cw-7,68,"tile","",parent==i)
        var tex
        if id is int:
            var design=e.w.versions[id]
            if design.get("preview","").begins_with("RIFF_"):
                var pic=Image.new()
                if pic.load_webp_from_buffer(Marshalls.base64_to_raw(design.preview.substr(5)))==OK:tex=ImageTexture.create_from_image(pic)
        elif id:
            tex=e.lineups.stock.plate(id) if e.lineups.stock and (id in e.lineups.stock.drawings or id in e.lineups.stock.families) else Wild.plate(Plans.plate(id))
        if tex:Kit.image(tile,tex,3,5,65,58)
        else:Kit.icon(tile,"bone",20,21,25,Kit.GOLD)
        Kit.text(tile,labels[i],72.,6,cw-88.,55,14,Kit.GOLD if parent==i else Kit.IVORY,Kit.BOLD)
    control(e,frame,"return","Back to variations",28,height-65,214,43,"plain","back")
    e.btn(frame,"cancel_modal","",width-68,18,40,40,"circle","close")

func switch(e,key:String):
    if key=="use" or key=="random":
        if key=="use":e.w.load_model({"name":e.w.moniker,"model":members[selected]})
        else:e.w.randomize_design()
        var result=Breed.TYPES[selected][0] if key=="use" else "New body"
        e.dismiss()
        e.s.show_angle("Whole")
        e.s.preview("Idle")
        e.handles=false
        e.changed()
        e.toast(result+"   ·   Undo to go back")
        return
    if key.begins_with("choose"):
        var previous=selected
        selected=clampi(int(key.trim_prefix("choose")),0,5)
        if previous!=selected:
            rest(previous)
            phase=.0
        select()
        return
    if key=="select":
        show_parents(e)
        return
    if key=="return":
        show(e)
        return
    if key.begins_with("donor"):parent=clampi(int(key.trim_prefix("donor")),0,sources.size()-1)
    elif key.begins_with("strength"):strength=clampi(int(key.trim_prefix("strength")),0,2)
    elif key in ["still","walk","turn"]:
        preview=["still","walk","turn"].find(key)
        phase=.0
        rest(selected)
        for i in view_buttons.size():Kit.themed(view_buttons[i],"plain",preview==i)
        return
    elif key=="skin":locked_skin=not locked_skin
    elif key=="head":locked_head=not locked_head
    elif key=="more":token=randi()
    else:parent=posmod(parent+(-1 if key=="back" else 1),sources.size())
    prepare(e)
    show(e)

func rest(index:int):
    if index>=views.size() or index in remaining:return
    var v=views[index]
    if not v.subject:return
    v.subject.relax()
    v.subject.animate(1.877)
    v.cam_yaw=-1.238
    v.point_camera()

func step(dt:float):
    if not tiles:return
    if remaining:
        var i=remaining.pop_front()
        var v=views[i]
        var animal=Sculpt.new().run(members[i],1)
        v.show_model(animal,false,-1.238,.131)
        tiles[i].get_node("Working").hide()
        apply_button.disabled=selected in remaining
    if preview and selected not in remaining:
        var v=views[selected]
        phase+=minf(.07,dt)
        if preview==2:v.cam_yaw=-1.238+phase*.737
        v.subject.walking=1. if preview==1 else .0
        v.subject.phase=phase*6.22
        v.subject.animate(phase+1.877)
        v.point_camera()

