extends RefCounted
const C=preload("res://simulation/colonies.gd")
var pending=""
var current=""
var place=Vector2.INF
var occupied=false
var invalid=false
var on_file=false
var taken=-1
var starter=""
const Founder=preload("res://simulation/founders.gd")
const Nests=preload("res://ui/habitats.gd")
var hero
var portraits=[]
var identity=0

# Both portraits borrow the very mesh the player is wearing. Render once
# after a change and keep the GPU textures, without saving UI art to disk.
func observe(e,actor):
    hero=actor
    identity=0
    if portraits:return
    for bust in [true,false]:
        var viewport=preload("res://ui/specimen.gd").new()
        e.add_child(viewport)
        viewport.size=Vector2i(364,346) if bust else Vector2i(688,411)
        viewport.headroom=.224 if bust else .0
        portraits.append(viewport)

func portrait(index:int)->Texture2D:
    if not is_instance_valid(hero) or portraits.is_empty() or not hero.sculpt:
        return Wild.plate("founder-stalker" if not index else "plan0")
    if identity!=hero.sculpt.mesh.get_instance_id():
        identity=hero.sculpt.mesh.get_instance_id()
        for i in 2:
            portraits[i].call_deferred("show_model",hero.sculpt,i==0,-1.105 if i==0 else -1.243,.127)
    return portraits[index].get_texture()

const SEEDS=["","piper","veil","littoral","flint","dust"]

func seed_for(w,id:String)->String:
    var n=0
    for key in C.SLOTS:
        if key in w.colony.places:continue
        if key==id:return SEEDS[n]
        n+=1
    return ""

func open(e,id:String):
    var w=e.w
    if not w.can_edit or id not in C.SLOTS:return
    if on_file and (taken<0 or taken>=w.colony.reserves.size() or id in w.colony.places):return
    starter=seed_for(w,id) if not on_file and id not in w.colony.places else ""
    pending=id
    current=id
    occupied=id in w.colony.places
    var suggestion=w.colony.places[id].pos if occupied else C.near_player(w,id)
    if not occupied and w.waypoint:
        var from_pin=C.propose(w,w.waypoint.pos,id)
        if from_pin.is_finite():suggestion=from_pin
    e.show_page("map","here")
    e.layers.nests=true
    select(e,suggestion)
    if place.is_finite():
        e.chart_focus=place.lerp(w.player.pos,.267) if place.distance_to(w.player.pos)<240. else place
        e.zoom=e.local_zoom(1.39)

func select(e,p:Vector2):
    place=C.propose(e.w,p,pending)
    invalid=not place.is_finite()
    if invalid:
        e.choose_point({})
        e.queue_redraw()
        return
    e.choose_point({"pos":place,"icon":"nest","title":"New nesting ground","type":"Site","color":e.AU})

func choose(e,point:Vector2):
    var p=e.world_coord(point)
    if e.map_box.has_point(point):select(e,p)

func page(e):
    e.listing="Herds"
    if on_file:
        if not e.w.colony.reserves:on_file=false
        else:taken=clampi(taken,0,e.w.colony.reserves.size()-1)
    if current not in C.SLOTS:current=e.w.colony.empty_slot()
    if not current:current=C.SLOTS[0]

func back(e):
    pending=""
    e.choose_point({})
    page(e)
    e.show_page("journal","Herds")

func map_controls(e,rail:float):
    var w=e.w
    var x=31.
    var width=rail-2.*x
    var bottom=e.dims.y
    var name=w.fauna[pending].name if occupied else "New herd"
    if on_file:name=w.colony.reserves[taken].name
    elif starter:name=Founder.KIN[starter][0]
    var valid=not invalid and place.is_finite()
    e.slab(-2,77,rail+2,bottom-76,e.DARK,Color("6a604c"),0,1)
    e.cap("Nesting ground",x,109,e.JADE,14)
    e.align_text(e.fit(name,width,31,e.TITLE),x-1,137,31,e.IV,e.TITLE)
    e.paragraph("Click a patch of dry land. The pin settles on the nearest gentle slope with room for a nest.",x,196,width,16,e.DUST,23.)
    e.line(x,307.,width)
    if valid:
        var info=Wild.book.regions[Wild.habitat(place)]
        e.cap("Chosen site",x,336,e.AU,15)
        e.align_text(info.name,x,367,22,e.IV,e.TITLE)
        e.align_text(e.metric(place.distance_to(w.player.pos))+" away",x,407,16,e.MUTED,e.NUM)
        e.align_text("Elevation   %.1f m"%Wild.soil(place),x,436,16,e.MUTED,e.NUM)
        if bottom>820.:
            e.paragraph(info.description,x,487,width,15,e.DUST,22.,e.BODY,0,maxi(2,floori((bottom-719.)/22.)))
    else:
        e.cap("No safe site",x,336,e.RED,15)
        e.paragraph("Choose flatter ground, clear of water and trees. Leave at least 28 m between nests.",x,373,width,16,e.IV,24.)
    if bottom>768.:
        e.line(x,bottom-211.,width)
        e.paragraph("You can change this location later.",x,bottom-192.,width,15,e.MUTED,21.,e.BODY)
    e.chip("resettle","Find a site nearby",x,bottom-148.,width,40.,"compass","",15)
    e.chip("cancel_place","Back",x,bottom-91.,88.,48.,"back","",15)
    e.chip("found","Edit herd" if occupied else "Build herd",x+98.,bottom-91.,width-98.,48.,"paw","main" if valid else "off",15)

func sheet(e,m:float,z:float,cols:float,x:float,span:float,end:float):
    var w=e.w
    page(e)
    if on_file:
        archive(e,m,z,cols,x,span,end)
        return
    var room=w.can_edit
    e.cap("Your herds",m,z+4,e.AU,16)
    if w.colony.reserves:
        e.chip("browse_herds","Archive   "+str(w.colony.reserves.size()),m+cols-146.,z-3.,146.,33.,"book","",14)
    e.align_text("%d of 6 sites"%w.colony.places.size(),m+cols-(164. if w.colony.reserves else 3.),z+4,16,e.MUTED,e.NUM,2)
    var dx=(cols+10.)*.5
    var dy=(end-z-41.)/3.
    for i in C.SLOTS.size():
        var id=C.SLOTS[i]
        var tx=m+dx*(i%2)
        var ty=z+42.+floorf(i/2.)*dy
        var wide=dx-10.
        var high=dy-10.
        var p=Vector2(tx+wide/2.,ty+high/2.)
        var active=current==id
        var hover=e.hit("choose_herd:"+id,Rect2(tx,ty,wide,high))
        e.slab(tx,ty,wide,high,Color("233432") if active or hover else e.DARK,e.AU if active else e.EDGE,6,2 if active else 1)
        if id in w.stock.introduced:
            var info=w.fauna[id]
            var style=w.colony.places[id].style
            e.image(w.stock.plate(id),tx+8.,ty+5.,wide-16.,high-60.)
            e.align_text(e.fit(info.name,wide-20.,17),p.x,ty+high-58.,17,e.IV,e.NUM,1)
            e.align_text(C.HABITS[style.temper][0]+"   ·   "+str(C.members(style))+" animals",p.x,ty+high-32.,14,e.MUTED,e.BODY,1)
            if w.has(id):e.glyph("paw",tx+wide-23.,ty+20.,17.,e.JADE)
            elif id in w.p.friendships:e.glyph("heart",tx+wide-23.,ty+20.,17.,e.JADE)
        else:
            var seed_id=seed_for(w,id)
            var picture=Wild.plate("founder-"+seed_id) if seed_id else portrait(0)
            var label=Founder.KIN[seed_id][0] if seed_id else "Your animal"
            e.image(picture,tx+9.,ty+5.,wide-18.,high-59.,Color.WHITE if hover or active else Color(.879,.914,.934))
            e.align_text(label,p.x,ty+high-56.,17,e.IV if active else e.DUST,e.NUM,1)
            e.align_text("Start a herd",p.x,ty+high-31.,14,e.JADE,e.BODY,1)
            e.arc(Vector2(tx+wide-25.,ty+22.),12.,e.EDGE,1.,1.)
            e.glyph("add",tx+wide-25.,ty+22.,16.,e.AU if active or hover else e.JADE)
    if current in w.stock.introduced:
        e.specimen(current,x,z,span,end)
        return
    var name=w.player.name
    var high=clampf((end-z)*.398,145.,361.)
    var y=z+75.
    e.cap("Wildlife studio",x,z+4,e.JADE,15)
    e.align_text(e.fit(name,span,31,e.TITLE),x-1.,z+31.,31,e.IV,e.TITLE)
    e.image(portrait(1),x,y,span,high)
    y+=high+16.
    e.line(x,y,span)
    y=e.paragraph("Pick a starting animal and a nesting ground. Sculpt it or load a saved design, then choose its temperament and family mix.",x,y+21.,span,16,e.IV,23.)+14.
    if y<end-123.:
        e.paragraph("This herd belongs to this lineage. Wild designs cost no DNA. Evolving your own animal still costs DNA.",x,y,span,15,e.MUTED,22.)
    e.chip("site","Start with your animal",x,end-49.,span,46.,"map","main" if room else "off")


func archive(e,m:float,z:float,cols:float,x:float,span:float,end:float):
    var w=e.w
    e.cap("Archived herds",m,z+4,e.AU,16)
    e.chip("browse_herds","Active herds",m+cols-153.,z-3.,153.,33.,"back","",14)
    var dx=(cols+10.)*.5
    var dy=(end-z-41.)/3.
    for i in w.colony.reserves.size():
        var doc=w.colony.reserves[i]
        var tx=m+dx*(i%2)
        var ty=z+42.+floorf(i/2.)*dy
        var wide=dx-10.
        var high=dy-10.
        var cx=tx+.5*wide
        var hover=e.hit("choose_saved:"+str(i),Rect2(tx,ty,wide,high))
        e.slab(tx,ty,wide,high,Color("233432") if taken==i or hover else e.DARK,e.AU if taken==i else e.EDGE,6,2 if taken==i else 1)
        e.image(w.colony.portrait(i),tx+8.,ty+4.,wide-16.,high-60.)
        e.align_text(e.fit(doc.name,wide-19.,17),cx,ty+high-58.,17,e.IV,e.NUM,1)
        e.align_text(C.HABITS[doc.habits.temper][0]+"   ·   "+Nests.NESTS[doc.habits.nest],cx,ty+high-32.,14,e.MUTED,e.BODY,1)
    var chosen=w.colony.reserves[taken]
    var label=Nests.STYLE[chosen.habits.scale]+"   ·   "+str(C.members(chosen.habits))+" animals"
    e.cap(label,x,z+4.,e.JADE,15)
    e.align_text(e.fit(chosen.name,span,30,e.TITLE),x,z+31.,30,e.IV,e.TITLE)
    var h=clampf((end-z)*.398,131.,361.)
    e.image(w.colony.portrait(taken),x,z+75.,span,h)
    var y=z+h+91.
    e.line(x,y,span)
    var free=not w.colony.empty_slot().is_empty()
    var note="Choose a new home for the family. You can still change its body, relatives and behavior before settling." if free else "All six territories are occupied. Archive an active herd to open a new site."
    y=e.paragraph(note,x,y+21.,span,16,e.IV,23.)+11.
    if y<end-129.:
        e.paragraph("After resettlement, you’ll need to meet the herd again to earn its trust.",x,y,span,15,e.MUTED,22.)
    e.chip("settle_saved","Resettle herd",x,end-49.,span-56.,46.,"map","main" if free and w.can_edit else "off")
    e.chip("erase_herd","",x+span-46.,end-49.,46.,46.,"delete","warn" if w.can_edit else "off",16,"Delete archived herd")

