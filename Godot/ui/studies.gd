extends RefCounted
const Studies=preload("res://simulation/studies.gd")
const GUIDE=Studies.GUIDE
const MOMENTS=Studies.MOMENTS
const TABS={"field":["Field studies",GUIDE],"rare":["Rare sightings",MOMENTS]}
var chosen="portrait"
# Return to the last entry on each page of the album.
var last={"field":"portrait","rare":"moth"}
var sought=""
var cached=""
var picture:ImageTexture
var matches:Array=[]
var reviewing=""
var retake=false
var inspecting=false

func photo_print(saved:Dictionary)->Texture2D:
    var src=saved.get("print","")
    if src==cached:return picture
    cached=src
    picture=null
    if not src:return null
    var bytes=Studies.read_thumb(src)
    if bytes.is_empty():return null
    var img=Image.new()
    if img.load_webp_from_buffer(bytes)==OK:
        picture=ImageTexture.create_from_image(img)
    return picture

func entry()->Dictionary:
    if not matches:return {}
    for q in matches:
        if q.id==reviewing:return q
    return matches[0]

func section()->String:
    return "rare" if chosen in MOMENTS else "field"

func choose(id:String):
    if not Studies.card(id):return
    chosen=id
    last[section()]=id

func turn(tab:String):
    if tab in TABS:chosen=last[tab]

func cycle():
    retake=false
    if matches.size()<2:return
    var n=matches.find(entry())
    reviewing=matches[posmod(n+1,matches.size())].id

func set_frame(choices:Array):
    var prev=entry().get("id","")
    matches=choices.duplicate()
    if prev!=entry().get("id",""):retake=false

func guide(e,m,z,cols,x,area,end):
    var tab=section()
    var entries=TABS[tab][1]
    var records=Studies.ledger(e.w.p,chosen)
    var total=entries.size()
    var i=0
    var wide=(cols-9.)*.5
    for key in TABS:
        var book=TABS[key][1]
        var found=Studies.ledger(e.w.p,book.keys()[0]).size()
        var tip="Complete" if found==book.size() else "+%d DNA for the set"%Studies.COMPLETE if key=="field" else "Each photograph unlocks a coat for the builder"
        e.chip("album:"+key,"%s   %d / %d"%[TABS[key][0],found,book.size()],m+i*(wide+9.),z-6.,wide,37.,"","active" if tab==key else "",15,tip)
        i+=1
    var start=z+41.
    # Four sightings keep the proportions of the longer list.
    var h=minf(94.,floorf((end-start+5.)/total))
    i=0
    for id in entries:
        var q=entries[id]
        var y=start+i*h
        var p=y+(h-6.)*.5
        var known=id in records
        var selected=chosen==id
        var color=e.JADE if known else e.AU if selected else e.MUTED
        var hot=e.hit("study:"+id,Rect2(m,y,cols,h-6.))
        e.slab(m,y,cols,h-6.,e.OLIVE if hot or selected else e.DARK,e.AU if selected else e.EDGE,4)
        if h>59.:
            e.circle(Vector2(m+36.,p),minf(24.,h*.34),Color(color,.09))
            e.glyph(q.icon,m+36.,p,24.,color)
            e.align_text(q.title,m+74.,p-22.,17,e.IV)
            e.align_text(q.detail,m+74.,p+2.,15,e.MUTED,e.BODY)
        else:
            e.glyph(q.icon,m+31.,p,21.,color)
            e.align_text(q.title,m+62.,p-11.,16,e.IV)
        if known:
            e.align_text("Day %d"%records[id].day,m+cols-50.,p-10.,14,e.JADE,e.NUM,2)
            e.glyph("check",m+cols-28.,p,19.,e.JADE)
        else:
            e.align_text("+%d DNA"%q.pay,m+cols-22.,p-10.,15,e.AU,e.NUM,2)
        i+=1
    var data=entries[chosen]
    var taken=records.get(chosen,{})
    var print_image=photo_print(taken)
    var height=minf((end-z)*.472,area*.66)
    var y=z+71.
    e.cap("On file" if taken else "Photo opportunity",x,z+2.,e.JADE if taken else e.AU,15)
    e.align_text(data.title,x-2.,z+25.,29,e.IV,e.TITLE)
    e.slab(x,y,area,height,Color("0c1818"),e.EDGE,5)
    if print_image:
        e.image(print_image,x+5.,y+5.,area-10.,height-10.)
        if e.hit("enlarge",Rect2(x,y,area,height),"View photograph"):
            e.slab(x+area-51.,y+10.,40.,38.,e.GLASS,e.EDGE,3)
            e.glyph("fullscreen",x+area-31.,y+29.,20.,e.IV)
    else:
        var mid=Vector2(x+area*.5,y+height*.5)
        var rad=minf((height-24.)*.49,area*.31)
        for fraction in [.61,1.]:
            e.arc(mid,rad*fraction,Color(e.FAINT,.146),1.,1.)
        var plate=data.plate
        if data.at=="home":
            plate=""
        if plate:e.image(Wild.plate("fauna-"+plate),x+22.,y+10.,area-44.,height-20.)
        else:e.glyph(data.icon,mid.x,mid.y,rad*1.17,e.JADE)
        for dx in [1.,-1.]:
            for dy in [1.,-1.]:
                var corner=mid+Vector2(dx*(area*.5-17.),dy*(height*.5-17.))
                e.draw_polyline(PackedVector2Array([corner-Vector2(dx*19.,.0),corner,corner-Vector2(.0,dy*19.)]),e.BROWN,1.55,true)
    y+=height+14.
    if taken:
        e.align_text(taken.get("caption",Studies.subject_name(taken.subject,e.w.stock.introduced)),x,y,18,e.IV)
        e.align_text("Day %d"%taken.day,x+area,y+1.,16,e.JADE,e.NUM,2)
        e.align_text(Wild.book.regions[taken.region].name,x,y+26.,16,e.MUTED,e.BODY)
        y+=62.
        if data.has("paint"):
            reward(e,data,x,y-6.,area)
            y+=31.
        if end-y>115.:e.paragraph("Use Replace in photo mode to change this print. Your original PNG stays in Pictures.",x,y,area,15,e.MUTED,21.)
    else:
        e.align_text(data.detail,x,y,17,e.IV)
        e.align_text("+%d DNA"%data.pay,x+area,y,16,e.AU,e.NUM,2)
        y+=30.
        if data.has("paint"):
            reward(e,data,x,y,area)
            y+=31.
        e.paragraph(e.controls(data.hint),x,y,area,16,e.DUST,22.)
    var half=(area-11.)*.5
    e.chip("locate-study","Show on map",x,end-47.,half,47.,"pin")
    e.chip("study-camera","Take a photo",x+half+11.,end-47.,half,47.,"camera","main")

func reward(e,data:Dictionary,x:float,y:float,area:float):
    for j in 3:e.slab(x+j*17.,y+2.,21.,19.,Color(data.swatch[j]),e.EDGE,4)
    e.align_text("Paint   ·   "+data.paint,x+66.,y+1.,15,e.DUST,e.BODY)
    e.align_text("Iridescence",x+area,y+1.,14,e.MUTED,e.BODY,2)

func loupe(e):
    var bounds=Rect2(Vector2.ZERO,e.dims)
    e.hits.clear()
    e.tips.clear()
    e.draw_rect(bounds,Color("061111f8"))
    e.hit("enlarge",bounds)
    if picture:e.image(picture,45.,48.,e.dims.x-90.,e.dims.y-114.)
    e.align_text(Studies.card(chosen).title,e.dims.x*.5,e.dims.y-53.,24,e.IV,e.TITLE,1)
    e.chip("enlarge","Close",e.dims.x-144.,18.,116.,41.,"close")

func banner(e):
    var q=entry()
    var id=q.id if q else sought
    var records=Studies.ledger(e.w.p,id)
    var rare=id in MOMENTS
    var total=(MOMENTS if rare else GUIDE).size()
    var claimed=q and q.id in records
    var n=matches.size()
    var x=30.
    var y=29.
    var span=369.
    var h=113. if q or records.size()<total else 50.
    e.slab(x,y,span,h,Color("0b191ad9"),e.EDGE,5)
    e.glyph("camera",x+26.,y+25.,21.,e.JADE)
    e.cap("%s   %d / %d"%["Rare sightings" if rare else "Field studies",records.size(),total],x+48.,y+15.,e.JADE,14)
    if n>1:e.chip("cycle-study","Next",x+span-88.,y+9.,76.,31.,"","ghost",14,"Choose another subject  ·  G")
    if h<=50.:return
    if q:
        var data=Studies.card(q.id)
        e.align_text(data.title,x+20.,y+42.,20,e.IV)
        e.align_text(q.get("caption",Studies.subject_name(q.subject,e.w.stock.introduced)),x+20.,y+77.,15,e.MUTED,e.BODY)
        if claimed:
            e.chip("retake","Replace",x+span-111.,y+64.,95.,35.,"","active" if retake else "",14,"Replace this study on the next capture")
        else:e.align_text("+%d DNA"%(data.pay+(Studies.COMPLETE if not rare and records.size()+1==total else 0)),x+span-20.,y+77.,15,e.AU,e.NUM,2)
    elif rare:
        e.align_text(MOMENTS[id].title,x+20.,y+43.,17,e.IV)
        e.align_text(MOMENTS[id].detail,x+20.,y+76.,15,e.MUTED,e.BODY)
    else:
        e.align_text("Frame a wild animal",x+20.,y+43.,17,e.IV)
        e.align_text("See all eight studies in the field guide  ·  J",x+20.,y+76.,15,e.MUTED,e.BODY)

