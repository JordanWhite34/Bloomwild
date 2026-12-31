extends "res://ui/ink.gd"
# Geometry, labels and input for the full-screen field notebook.
# It shares the world clock and simulation with the playable scene.
const Sim=preload("res://simulation/simulation.gd")
const Journal=preload("res://simulation/journey.gd")
const Archive=preload("res://simulation/archive.gd")
const DARK=Color("0d1518")
const DEEP=Color("141f22")
const PANE=Color("19262a")
const BROWN=Color("bea679")
const OLD=Color("d6dfda")
const SHINE=Color("e7c990")
const MUTED=K.MUTED
const RED=K.RED
const AQUA=Color("7ebbb5")
const GOLDEN=K.GOLD
const GLASS=Color("101b1ef0")
const PAGES={"map":["Island map","map","M"],"journal":["Field guide","book","J"],"goals":["Journey","story","L"],"instincts":["Instincts","adaptation","K"],"skills":["Skills","level","6"]}
var skill_tree=preload("res://ui/skill_tree.gd").new()
const Studies=preload("res://ui/studies.gd")
const JOURNAL_TABS=["Species","Nests","Field notes","Studies","Herds"]
var nav=preload("res://ui/menu_keys.gd").new()
var viewer=preload("res://ui/field_viewer.gd").new()
var ranch=preload("res://ui/ranch.gd").new()
var journal=Studies.new()
const GUIDE_TAGS=["Type","Nature","Range","Height"]
const CHART=preload("res://shaders/chart.gdshader")
const Channels=preload("res://ui/river_chart.gd")
const Woodcuts=preload("res://ui/map_wood.gd")
const HighFalls=preload("res://ui/map_falls.gd")
const MAP_TEXT={
    "meadow":Vector2(18,38),"coast":Vector2(-116,63),"glade":Vector2(-79,-96),
    "ridge":Vector2(74,-65),"summit":Vector2(-9,-142),"basalt":Vector2(95,-115),"fen":Vector2(1,108)}
const LAYERS={
    "nests":["Nesting sites","nest"],"wild":["Giants & rogues","paw"],"flowers":["Ancient blooms","bloom"],
    "gifts":["Fossils","shell"],"breeze":["Updrafts","wind"],"nacre":["Shell gardens","palette"],"reefs":["Reefs & songs","fish"]}
const DIRECTIONS=["N","NE","E","SE","S","SW","W","NW"]
var w:Sim
# This belongs to the current family. Keep the picture for its victory
# card and journal only, and release it on every save-slot change.
var cards={}
var legacy_photo:Texture2D
func family_plate()->Texture2D:
    if legacy_photo:return legacy_photo
    if ResourceLoader.exists("res://assets/plates/family.webp"):return Wild.plate("family")
    return Wild.plate("journey-5")
var page=""
var previous=""
var mouse=Vector2(-1,-1)
var down=""
var where_pressed=Vector2.ZERO
var action=""
var anim=.0
var region=""
var selected_den=""
var inspect_ability=""
var species=""
var selected_trial=""
var chapter=-1
var picked=-1
var note=""
var note_time=0.
var photo_controls=true
var origin=""
var chart:TextureRect
var map_box=Rect2()
var chart_focus=Sim.CENTER
# Zoom 1 shows the full island. Local views keep the same ground coverage
# even if the island is expanded, so a reach is legible on every map.
var chart_span=Wild.SPAN
var zoom=1.
var meters=1.
var selected_point={}
var drag_map=false
var dragging=false
var layers={"nests":true,"wild":true,"flowers":true,"gifts":false,"breeze":false,"nacre":false,"reefs":false}
var glance={}
var listing="Species"
var top=0
var scroll_remainder=.0
var selection=""
var overview=[]
var slot=1
var confirm_action=""
var confirmation=""
var confirmation_text=""
var inactive=false
var row_max=0
var sliders={}
var option_tab="Game"
var focus_trial=""
var silhouette=Color("111d21")
var held=""
var slot_hint=""
var shelter_index=false
var stop_ids=[]
var route:PackedVector2Array
var crossing=preload("res://ui/crossings.gd").new()
var portrait:Texture2D
var book_index=0
var quick=false
var jumping=false
signal request(key:String,value:Variant)
signal cue(id:String)

func setup(world:Sim,current:int):
    viewer.clear()
    cards.clear()
    legacy_photo=world.memories.print_texture(world.memories.family)
    w=world
    slot=current
    if not chart:
        chart=TextureRect.new()
        chart.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
        chart.texture=Wild.plate("starfall")
        chart.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
        chart.material=ShaderMaterial.new()
        chart.material.shader=CHART
        chart.show_behind_parent=true
        chart.visible=false
        add_child(chart)
    page=""
    hide()
    species=""
    listing="Species"
    selected_den=""
    ranch.current=""
    ranch.on_file=false
    ranch.taken=-1
    ranch.starter=""
    ranch.pending=""
    selected_point={}
    zoom=1.
    chart_focus=Sim.CENTER

func show_page(id:String,data=""):
    var keep_chart=(id=="rest" and page=="map") or (page=="rest" and id=="map")
    nav.clear()
    if page!=id:
        previous=page
        if not page or page in ["pause","help","options"] or page in PAGES:
            origin=page if page in ["pause","options","trial","studio"] else ""
    page=id
    if id!="journal":viewer.clear()
    if id!="map":ranch.pending=""
    if not keep_chart:
        shelter_index=false
        stop_ids.clear()
    scroll_remainder=.0
    down=""
    dragging=false
    drag_map=false
    hover=""
    selection=""
    note=""
    if id=="map":
        map_geometry()
        if chart.get_child_count()==0:
            Channels.setup(chart)
            chart.material.set_shader_parameter("relief",Wild.relief_texture())
            chart.material.set_shader_parameter("meters_across",chart_span)
        if data is Dictionary and not data.is_empty():
            chart_focus=data.pos
            zoom=local_zoom(2.41)
            choose_point(data)
        elif data is String and data=="here":
            chart_focus=w.player.pos
            zoom=local_zoom(2.68)
            choose_point({})
        elif not keep_chart and w.dive.active and w.tidebells.guides(w):
            choose_point(bells_point(w.tidebells.id))
            frame_route(selected_point.pos)
        elif not keep_chart and w.dive.active:
            var id2=w.dive.at if w.dive.at else w.dive.closest(w,INF,true)
            if not id2:id2=w.dive.closest(w)
            choose_point(reef_point(id2))
            frame_route(selected_point.pos)
        elif not keep_chart and w.outing.targets(w):
            choose_point(w.outing.goal)
            if w.outing.goal:frame_route(w.outing.goal.pos)
        elif not keep_chart and w.offering.site and not w.ranges.job and not w.trial:
            choose_point(w.offering.marker(w))
            frame_route(selected_point.pos)
        elif not keep_chart and (selected_point.is_empty() or not w.waypoint.is_empty()):
            choose_point(w.waypoint)
        elif selected_point.has("actor_id"):
            var animal=w.tracked_animal(selected_point.actor_id)
            if animal:selected_point.pos=animal.pos
            choose_point(selected_point if animal else {})
    journal.inspecting=false
    if id=="journal":
        if data and data is String:
            if data in Wild.book.bestiary or (data==w.epic.ID and w.epic.known):
                species=data
                listing="Species"
            elif data in w.stock.introduced:
                species=data
                ranch.current=data
                ranch.on_file=false
                listing="Herds"
            elif data in w.ranges.dens:
                listing="Nests"
                selected_den=data
                top=maxi(0,w.ranges.dens.keys().find(selected_den)-2)
            elif data in JOURNAL_TABS:
                listing=data
                top=0
        if listing=="Herds":ranch.page(self)
        if listing=="Species" and species in w.stock.introduced:species=""
        if not species:species=w.p.seen.back() if not w.p.seen.is_empty() else "puffle"
        if not selected_den:selected_den=w.p.visits.back() if w.p.visits.size() else "den0"
    if id=="skills":skill_tree.focus(w)
    if id=="instincts":
        var rank_idx=w.Instincts.next_choice(w.p)
        if rank_idx<0:rank_idx=maxi(0,w.rank-2)
        inspect_ability=w.p.instincts[rank_idx] if w.p.instincts[rank_idx] else w.Instincts.OPTIONS[rank_idx][0]
    if id=="goals":
        chapter=int(w.p.stage)
        top=0
    if id=="saves":
        overview.clear()
        for i in 3:overview.append(Archive.overview(i+1))
    if id=="den":selected_den=data
    if id=="trial":selected_trial=data
    if id=="help":top=0
    hits.clear()
    chart.visible=id=="map"
    show()
    queue_redraw()

func dismiss():
    # A chart selection is a preview while the game is paused. Once the
    # field is moving again, only the live waypoint or journey can lead.
    selected_point={}
    glance={}
    route.clear()
    nav.clear()
    viewer.clear()
    page=""
    ranch.pending=""
    hide()
    if chart:chart.hide()
    down=""
    drag_map=false

func toast(s:String):
    note=s
    note_time=2.7
    queue_redraw()

func tick(dt:float):
    if not visible:return
    anim+=dt
    viewer.tick(self,dt)
    if note_time>0.:
        note_time-=dt
        if note_time<=0:
            note=""
            queue_redraw()

func align_text(s:String,x:float,y:float,sz:int,color:Color,font:Font=NUM,align=0):
    return label(s,x,y,sz,color,font,align,0)

func paragraph(s:String,x:float,y:float,wid:float,n:int=16,color:Color=DUST,line_h:float=23.,font:Font=BODY,align=0,max_lines:int=12)->float:
    var line=""
    var count=0
    for word in s.replace("\n"," \n ").split(" ",false):
        var test=word if not line else line+" "+word
        if word=="\n" or line and width(test,n,font)>wid:
            align_text(line,x,y,n,color,font,align)
            y+=line_h
            count+=1
            line="" if word=="\n" else word
            if count>=max_lines:return y
        else:line=test
    if line:
        align_text(line,x,y,n,color,font,align)
        y+=line_h
    return y

func cap(s:String,x:float,y:float,tint=AU,size_px=16,align=0):
    return spread(s.to_upper(),x,y,size_px,tint,NARROW,1.64,align,0)

func line(x,y,l,tint=EDGE):
    draw_line(Vector2(x,y),Vector2(x+l,y),tint,1.,true)

func image(tex:Texture2D,x:float,y:float,span:float,h:float,tint=Color.WHITE):
    var native=tex.get_size()
    var scale_factor=minf(span/native.x,h/native.y)
    draw_texture_rect(tex,Rect2(Vector2(x+.5*span,y+.5*h)-native*scale_factor*.5,native*scale_factor),false,tint)

func tab(key:String,s:String,x:float,y:float,span:float,h:float,chosen=false,icon="",binding="",n=17):
    var hot=hit(key,Rect2(x+2.,y,span-4.,h))
    var ink=AU if chosen else IV if hot else MUTED
    var held=hot and down==key
    if chosen or hot:
        var color=Color("f6cd8a20") if chosen else Color("eaf8ff12")
        if held:color=Color(color,color.a+.047)
        slab(x+4.,y+4.,span-8.,h-8.,color,K.CLEAR,22)
    var center=x+.5*span
    var w0=width(s,n)
    var extra=(30. if icon else 0.)+(33. if binding else 0.)
    while n>13 and w0+extra>span-22.:
        n-=1
        w0=width(s,n)
    var left=center-(w0+extra)*.5
    if icon:glyph(icon,left+10.,y+h*.5,21.,ink);left+=30.
    align_text(s,left,y+(h-NUM.get_height(n))*.5-.46,n,ink)
    if binding:
        var bx=left+w0+11.
        slab(bx,y+h*.5-11.,23.,22.,Color(ink,.133),K.CLEAR,6)
        align_text(binding,bx+11.5,y+h*.5-9.,13,ink,NUM,1)

func chip(key:String,s:String,x:float,y:float,span:float,h:float=45.,icon="",variant="",n=16,tip=""):
    var locked=variant=="off"
    var chosen=variant=="active"
    var bright=variant in ["main","danger","gold","green"]
    var hot=hit(key,Rect2(x,y,span,h),tip) if not locked else false
    var fill=Color("314045") if hot else Color("233135")
    var edge=K.CLEAR
    var text=IV
    var outer=not s or bright or variant=="pill"
    var r=32 if outer else 12
    if bright:
        fill=JADE if variant=="green" else RED if variant=="danger" else AU
        text=DARK
        if hot:fill=fill.lightened(.183)
    elif locked:fill=Color("d9e7e812");text=Color("82908e")
    elif chosen:
        text=AU
        fill=Color("544633") if hot else Color("443a2b")
    elif variant=="ghost":fill=Color("d6e3e318") if hot else K.CLEAR;text=IV if hot else MUTED
    elif variant=="warn":text=RED
    elif variant=="overlay":fill=Color("142125f7") if hot else Color("0a1419df")
    if down==key and hot:fill=fill.darkened(.146)
    slab(x,y,span,h,fill,edge,r)
    var at=x+.5*span
    var value=s
    if value:
        var available=span-(40. if icon else 12.)
        while n>13 and width(value,n)>available:n-=1
        value=fit(value,available,n)
    if icon:
        var leg=.0 if not value else width(value,n)*.5+5.
        glyph(icon,at-leg,y+h*.5,20. if value else 21.,text)
        at+=14.5
    align_text(value,at,y+(h-NUM.get_height(n))*.5-.5,n,text,NUM,1)
    return hot

func head():
    var length=dims.x
    slab(-1,-1,length+2,78.,DARK,K.CLEAR,0)
    emblem(Vector2(44.,38.5),36.)
    spread("Bloomwild",75,22,23,IV,TITLE,.79,0,0)
    var n=PAGES.size()
    var cols=clampf((length-430.)/n,120.,196.)
    # Center between the wordmark and the buttons when space runs short.
    var x=clampf(length*.5-cols*n*.5,208.,maxf(208.,length-186.-cols*n))
    for section in PAGES:
        var row=PAGES[section]
        tab("section:"+section,row[0],x,10.5,cols,56.,page==section,row[1] if cols>150. else "","" if pad else row[2],17)
        x+=cols
    chip("options","",length-175.,16.,45.,45.,"settings","ghost",15,"Settings")
    chip("close","Back",length-119.,16.,94.,45.,"close","pill",16,"Back  ·  Esc")

func _draw():
    if not visible or page.is_empty():return
    begin()
    sliders.clear()
    row_max=0
    if page in PAGES:
        if page!="map":draw_rect(Rect2(Vector2.ZERO,dims),DEEP)
        match page:
            "map":cartography()
            "journal":wildlife()
            "goals":journey()
            "instincts":instincts()
            "skills":skill_tree.paint(self)
        head()
        if page=="journal" and listing=="Studies" and journal.inspecting:journal.loupe(self)
    else:dialogue()
    if note:
        var span=width(note,16)+44.
        var y=dims.y-87.
        var x=.5*(dims.x-span)
        if page=="photo" and photo_controls:
            x=30.
            y-=56.
        slab(x,y,span,43,DARK,AU,5,1,true)
        align_text(note,x+span*.5,y+11.,16,IV,NUM,1)
    nav.decorate(self)
    if hover in tips and down=="" and not nav.key:tooltip(mouse,tips[hover])

func map_coord(p:Vector2)->Vector2:
    return map_box.get_center()+(p-chart_focus)/meters

func world_coord(p:Vector2)->Vector2:
    return chart_focus+(p-map_box.get_center())*meters

func local_zoom(magnification:float)->float:
    return maxf(1.,magnification*chart_span/400.)

func ground_span()->float:
    return minf(map_box.size.x,map_box.size.y)*1.053

func confine():
    var d=Vector2.ONE*chart_span*.5-map_box.size*meters*.416
    d.x=maxf(0,d.x)
    d.y=maxf(0,d.y)
    chart_focus=Sim.CENTER+(chart_focus-Sim.CENTER).clamp(-d,d)

func zoom_by(k:float,anchor:Vector2):
    var z=zoom
    zoom=clampf(zoom*k,1.,local_zoom(10.))
    if not map_box.has_point(anchor):anchor=map_box.get_center()
    var spot=world_coord(anchor)
    meters*=z/zoom
    chart_focus=spot-(anchor-map_box.get_center())*meters
    if zoom<=1.01:chart_focus=Sim.CENTER
    confine()
    queue_redraw()

func frame_route(goal:Vector2):
    map_geometry()
    var bounds=Rect2(w.player.pos,Vector2.ZERO).expand(goal)
    for step in route:bounds=bounds.expand(step)
    var span=bounds.size/map_box.size/Vector2(.756,.697)
    var needed=maxf(span.x,span.y)
    zoom=clampf(chart_span/(ground_span()*maxf(.001,needed)),1.,local_zoom(3.1))
    chart_focus=bounds.get_center()
    meters=chart_span/(ground_span()*zoom)
    confine()

# Limit the dashed route to the visible paper. At local scale a crossing
# can span tens of thousands of pixels beyond the edge of the folio.
func visible_leg(a:Vector2,b:Vector2,paper=Rect2())->PackedVector2Array:
    if not paper.has_area():paper=map_box.grow(-2.)
    var delta=b-a
    var start=.0
    var end=1.
    for i in 2:
        if absf(delta[i])<.00001:
            if a[i]<paper.position[i] or a[i]>paper.end[i]:return PackedVector2Array()
            continue
        var near=(paper.position[i]-a[i])/delta[i]
        var far=(paper.end[i]-a[i])/delta[i]
        start=maxf(start,minf(near,far))
        end=minf(end,maxf(near,far))
        if start>=end:return PackedVector2Array()
    return PackedVector2Array([a+delta*start,a+delta*end])

func scale_length()->float:
    # Keep the scale bar 64 to 160 logical pixels long, even at 80×.
    for length in [1.,2.,5.,10.,20.,25.,50.,100.,200.,250.,500.,1000.,2000.,5000.]:
        if length>=64.*meters:return length
    return 5000.

func metric(distance:float)->String:
    if distance>=1000.:
        if is_zero_approx(fmod(distance,1000.)):return "%d km"%roundi(distance*.001)
        return "%.2f km"%(distance*.001)
    return "%d m"%ceili(distance)

func reef_point(k:String)->Dictionary:
    var row=w.dive.pin(k)
    if not row:return {}
    var known=k in w.p.reefs
    var count=w.dive.SITES[k][2].size()
    var done=w.dive.progress_at(w,k)
    row.id="reef_"+k
    row.icon="check" if known else "fish"
    row.color=JADE if known else w.dive.TINT
    row.type="Shoal reunited" if known else "Dive   ·   One shoal" if count==1 else "Dive   ·   %d of %d shoals home"%[done,count]
    if known:row.description="The young Opalfins live among the Suncup’s golden tentacles."
    elif w.dive.active:row.description="Tap Q to locate a shoal. Call with E, then swim back to the golden Suncup."
    else:row.description="Hold Q in deep water. Tap Q to hear the young. Call with E and lead them back."
    return row

func bells_point(k:String)->Dictionary:
    var row=w.tidebells.pin(k)
    if not row:return {}
    var clear=k in w.p.bells
    row.id="bells_"+k
    row.icon="check" if clear else "waves"
    if clear:row.color=JADE
    row.type="Deepbell   ·   Song learned" if clear else "Deepbell   ·   %d notes"%w.tidebells.SONGS[k][5].size()
    row.description="The family still sings here. Answer again to restore your air." if clear else "Dive and swim beside the calves. Answer their high and low calls. The first song unlocks a Deepbell design."
    return row

func choose_point(data:Dictionary):
    selected_point=reef_point(data.reef) if data.has("reef") else bells_point(data.bells) if data.has("bells") else data.duplicate()
    route.clear()
    if data.has("pos") and not w.dive.active:
        route.append(w.player.pos)
        for p in w.route_to(data.pos):route.append(p)
    crossing.build(route)
    queue_redraw()

func choose_here(p:Vector2):
    if p.distance_to(Sim.CENTER)>Wild.LIMIT-.5:
        toast("Open sea lies beyond this point.")
        return
    var water=Sim.Streams.site(p,minf(.36,meters*1.42))
    if water:
        choose_point(water)
        return
    var place="Open water" if Wild.soil(p)<-.249 else Wild.book.regions[Wild.habitat(p)].name
    choose_point({"pos":p,"title":place,"icon":"pin","color":AU,"type":"Landmark" if Wild.soil(p)>0 else "Water"})

func map_marker(row:Dictionary,rad=11.,filled=true):
    var at=map_coord(row.pos)
    if not map_box.grow(-rad).has_point(at):return
    if at.distance_to(Vector2(dims.x-80.,165.))<63.:return
    if at.y>dims.y-86. and (at.x<map_box.position.x+523. or at.x>dims.x-188.):return
    var key="poi:"+row.id
    var selected=selected_point.get("id")==row.id
    var caption="" if selected else row.title+"   ·   "+metric(w.player.pos.distance_to(row.pos))
    var hovered=hit(key,Rect2(at-Vector2.ONE*(rad+3),Vector2.ONE*(rad+3)*2),caption,row)
    var col=row.color
    if hovered or selected:
        arc(at,rad+4.7,IV if hovered else AU,1.,1.7)
        rad+=1.9
    if filled:
        circle(at+Vector2(1,2),rad+2.,Color("0712186b"))
        circle(at,rad+1.5,VOID)
        circle(at,rad,col)
        var linked=row.get("type")=="Shelter" or row.id=="nest"
        if not linked:circle(at,rad-1.16,DEEP)
        glyph(row.icon,at.x,at.y,rad*1.29,VOID if linked else col,not linked)
    else:
        tile(at,rad,col,Color("1d2827ea"),1.92)
        if rad>6.:tile(at,rad*.41,DEEP)
    if row.get("event",false):
        tile(at+Vector2(rad*.84,-rad*.75),4.3,GOLDEN,VOID,1.22)

func windrose(x:float,y:float):
    var p=Vector2(x,y)
    arc(p,29.,Color(IV,.4),1.,1.)
    arc(p,23.,Color(IV,.36),1.,.95)
    for j in 32:
        var d=Vector2.UP.rotated(TAU*j/32.)
        var a=p+d*24.
        draw_line(a,p+d*28.,Color(IV,.66),1.,true)
    for i in [1,3,5,7,0,2,4,6]:
        var d=Vector2.UP.rotated(i*TAU/8.)
        var l=37. if i==0 else 31. if i%2==0 else 19.
        var side=d.orthogonal()*(4.84 if i%2==0 else 3.)
        draw_colored_polygon(PackedVector2Array([p+side,p+d*l,p]),AU if not i else IV)
        draw_colored_polygon(PackedVector2Array([p-side,p+d*l,p]),BROWN if not i else Color("758b86"))
    circle(p,4.,VOID);circle(p,2.5,AU)
    label("N",x,y-61.,16,AU,TITLE,1,3)

func map_geometry():
    var rail=clampf(dims.x*.246,319.,376.)
    map_box=Rect2(rail,77.,maxf(1.,dims.x-rail),maxf(1.,dims.y-77.))
    if not is_finite(zoom) or zoom<=0.:zoom=1.
    meters=chart_span/(ground_span()*zoom)

# Test small displacements in screen space. The name should stay close
# to its region, even with the extra fossils and shelters turned on.
const LABEL_OFFSETS=[
    Vector2.ZERO,Vector2(0,-25),Vector2(0,25),Vector2(-23,0),Vector2(23,0),
    Vector2(-23,-22),Vector2(23,-22),Vector2(-23,22),Vector2(23,22),
    Vector2(0,-40),Vector2(0,40),Vector2(-43,0),Vector2(43,0),
    Vector2(-34,-35),Vector2(34,-35),Vector2(-34,35),Vector2(34,35),
    Vector2(0,-56),Vector2(0,56),Vector2(-56,0),Vector2(56,0),
    Vector2(-35,-50),Vector2(35,-50),Vector2(-35,50),Vector2(35,50)]

func map_space(rect:Rect2,occupied:Array[Rect2],paths:Array)->bool:
    if not map_box.grow(-6.).encloses(rect):return false
    for item in occupied:
        if item.intersects(rect,true):return false
    for leg in paths:
        if visible_leg(leg[0],leg[1],rect).size()==2:return false
    return true

func region_space(k:String,at:Vector2,span:Vector2,occupied:Array[Rect2],paths:Array)->Rect2:
    for offset in LABEL_OFFSETS:
        var rect=Rect2((at+offset-span*.5).round(),span)
        if map_space(rect,occupied,paths) and Wild.habitat(world_coord(rect.get_center()))==k:return rect
    return Rect2()

# The side panel always names the destination. Repeat it beside the pin
# only when the caption fits without obscuring another marker or the route.
func pin_caption(at:Vector2,span:float,occupied:Array[Rect2],paths:Array)->Rect2:
    var size_px=Vector2(span,32.)
    var x=clampf(at.x-span*.5,map_box.position.x+7.,map_box.end.x-span-7.)
    for delta in [Vector2(x-at.x,-61.),Vector2(x-at.x,29.),
                  Vector2(27.,-16.),Vector2(-27.-span,-16.),
                  Vector2(-span*.12,-61.),Vector2(-span*.88,-61.),
                  Vector2(-span*.12,29.),Vector2(-span*.88,29.)]:
        var rect=Rect2((at+delta).round(),size_px)
        if map_space(rect,occupied,paths):return rect
    return Rect2()

func map_obstacles(occupied:Array[Rect2],player:Vector2):
    occupied.append(Rect2(dims.x-131.,98.,103.,117.))
    occupied.append(Rect2(map_box.position.x,dims.y-84.,512.,84.))
    var scale_span=460. if meters/unit<.281 and map_box.size.x>810. else 196.
    occupied.append(Rect2(dims.x-scale_span,dims.y-83.,scale_span,83.))
    if map_box.grow(-5.).has_point(player):
        occupied.append(Rect2(player-Vector2.ONE*20.,Vector2.ONE*40.))
    for item in hits:
        if item[0].begins_with("poi:"):occupied.append(item[1].grow(3.))

func region_names(occupied:Array[Rect2],paths:Array):
    var n=clampi(roundi(18.*sqrt(zoom)),18,21)
    for k in MAP_TEXT:
        var at=map_coord(MAP_TEXT[k]*(chart_span/400.))
        if not map_box.has_point(at):continue
        var text=Wild.book.regions[k].name
        var ink=Color("ffecb9") if k in w.p.zones else Color("fffaf0")
        var size_px=NUM.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,n)
        var r=region_space(k,at,size_px+Vector2(13.,4.),occupied,paths)
        if not r.has_area():continue
        occupied.append(r.grow_individual(28.,13.,28.,13.))
        var p=(r.get_center()-size_px*.5+Vector2(0.,NUM.get_ascent(n))).round()
        draw_string_outline(NUM,p+Vector2(0.,2.),text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,10,Color("0b12152a"))
        draw_string_outline(NUM,p+Vector2(0.,1.),text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,6,Color("0b121574"))
        draw_string_outline(NUM,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,3,Color("0b1518ff"))
        draw_string(NUM,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,n,ink)


func cartography():
    map_geometry()
    var rail=map_box.position.x
    confine()
    chart.position=map_box.position*unit
    chart.size=map_box.size*unit
    chart.material.set_shader_parameter("center",(chart_focus-Sim.CENTER)/chart_span+Vector2(.5,.5))
    chart.material.set_shader_parameter("span",map_box.size*meters/chart_span)
    Channels.place(chart,chart_focus,meters/unit)
    var bar=map_box.position.x
    hit("chart",map_box)
    Woodcuts.paint(self)
    HighFalls.paint(self)
    if hover=="chart" and not dragging:
        var water=Sim.Streams.site(world_coord(mouse),minf(.36,meters*1.42))
        if water:tips["chart"]=water.title+"   ·   "+metric(w.player.pos.distance_to(water.pos))
    var origin_pos=map_coord(Sim.CENTER)
    var r=Wild.LIMIT/meters
    if zoom>1.21:
        arc(origin_pos,r,Color(IV,.221),1.,1.)
    # Reserve occupied space as we draw. Labels are decorative and must
    # never impair access to an active destination, legend or route.
    var names=zoom<=3.71
    var occupied:Array[Rect2]=[]
    var paths=[]
    if layers.gifts and not shelter_index:
        for f in w.foods:
            if f.type!="fossil" or f.timer>0:continue
            if zoom<1.401 and w.player.pos.distance_squared_to(f.pos)>1500.:
                var xy=map_coord(f.pos)
                if map_box.grow(-4.).has_point(xy):
                    circle(xy,3.1,DARK);circle(xy,1.89,CYAN)
                    if names:occupied.append(Rect2(xy-Vector2.ONE*4.,Vector2.ONE*8.))
                continue
            map_marker({"id":f.id,"pos":f.pos,"title":"Fossil","type":"Unearth","icon":"shell","color":CYAN},9 if zoom>2. else 5.,zoom>2.)
    if (layers.breeze or w.guide.get("kind")=="canopies") and not shelter_index:
        for site in w.wind.canopy.sites.values():
            var point=w.wind.canopy.marker(w,site)
            if site.key in w.p.canopies:point.color=JADE
            map_marker(point,13.)
    if layers.breeze and not shelter_index:
        for a in w.thermals:
            map_marker({"id":a.id,"pos":a.pos,"title":"Updraft","type":"Lift","icon":"wind","color":CYAN},10.)
    if layers.nests or shelter_index:
        for a in w.ranges.dens.values():
            var shelter=a.id in w.p.shelters
            if shelter_index and not shelter:continue
            var done=a.id in w.p.visits or a.get("planted",false)
            var event=a.id==w.ranges.offer.get("id") or zoom>1.752 and w.ranges.available_jobs.has(a.id)
            var title=a.title if done else "Wild nest"
            var habitat=w.fauna[a.kind].name+" nest" if done else "Nesting site"
            var row={"id":a.id,"pos":a.pos,"title":title,"type":habitat,"icon":"heart" if a.id in w.p.kin else "nest","color":JADE if done else OLD,"event":event}
            if shelter:
                row.merge({"icon":"home","type":"Shelter","color":Color("a4e6ce")},true)
                if shelter_index:row.event=false
            var detail=zoom>1.45 or done or event or shelter
            map_marker(row,14. if shelter else 11. if detail else 6.,detail)
    if layers.wild and not shelter_index:
        if w.epic.found or w.rank>=2:map_marker(w.epic.marker(),14.)
        var foe=w.tracked_animal(w.p.nemesis.get("id"))
        if foe:map_marker({"id":foe.id,"pos":foe.pos,"actor_id":foe.id,"title":w.Nemesis.title(w.p),"type":"Rival","icon":"claw","color":RED},14.)
        for a in w.ranges.rares.values():
            if a.mode=="dead" or a.ally or w.Nemesis.same(w,a):continue
            var title=w.fauna[a.kind].name if w.known(a.kind) else "Unseen "+a.role
            map_marker({"id":a.id,"pos":a.pos,"actor_id":a.id,"title":title,"type":a.role.capitalize(),"icon":"paw" if a.role=="giant" else "claw","color":AU if a.role=="giant" else RED},13.)
    if (layers.nacre or w.guide.get("kind")=="shells") and not shelter_index:
        for f in w.nacre.fans.values():
            var found=f.id in w.p.shells
            if found and not layers.nacre:continue
            var tag=w.nacre.SITES[f.id][2] if found else "Shell garden"
            map_marker({"id":f.id,"pos":f.pos,"title":tag,"type":"Coat found" if found else "Listen for an echo","icon":"check" if found else "palette","color":JADE if found else AU},11.)
    if (layers.reefs or w.dive.active or w.guide.get("kind") in ["reefs","bells"]) and not shelter_index:
        for key in w.dive.SITES:
            map_marker(reef_point(key),12.)
        for key in w.tidebells.SONGS:
            map_marker(bells_point(key),13.)
    if layers.flowers and not shelter_index:
        for a in w.sites.values():
            map_marker({"id":a.id,"pos":a.pos,"title":a.title,"type":"Ancient bloom","icon":"check" if a.id in w.p.blooms else "bloom","color":a.tint.lightened(.186)},14.)
    if not w.ranges.job.is_empty():
        for a in w.ranges.job.sites:
            map_marker({"id":a.id,"pos":a.pos,"title":w.describe(a).title,"type":"Encounter","icon":w.describe(a).icon,"color":GOLDEN},12.)
    var home=w.nest.pos
    if map_coord(home).distance_to(map_coord(w.player.pos))>19.3:
        map_marker({"id":"nest","pos":home,"title":"Home nest","type":"Rest","icon":"home","color":JADE},14.)
    if not w.waypoint.is_empty() and (selected_point.is_empty() or selected_point.pos.distance_to(w.waypoint.pos)>1.):
        var pin=w.waypoint.duplicate()
        pin.id="waypoint";pin.type="Current marker"
        map_marker(pin,13.)
    var player=map_coord(w.player.pos)
    if names or selected_point.has("pos"):map_obstacles(occupied,player)
    if selected_point.has("pos"):
        for i in crossing.swimming.size():
            var leg=visible_leg(map_coord(crossing.points[i]),map_coord(crossing.points[i+1]))
            if not leg.is_empty() and leg[0].distance_to(leg[1])>1.:
                paths.append(leg)
                if crossing.swimming[i]:
                    draw_line(leg[0],leg[1],Color("09262fdf"),5.51,true)
                    draw_line(leg[0],leg[1],crossing.BLUE,2.72,true)
                else:
                    draw_line(leg[0],leg[1],Color("1c231aa4"),4.84,true)
                    draw_dashed_line(leg[0],leg[1],crossing.GOLD,2.73,6.,true,true)
        var end=map_coord(selected_point.pos)
        if map_box.grow(-4.).has_point(end):
            arc(end,18.,AU,1.,1.93)
            if not selected_point.has("id"):glyph("pin",end.x,end.y-6.,26.,AU,true)
            occupied.append(Rect2(end-Vector2.ONE*21.,Vector2.ONE*42.))
            var caption=pin_caption(end,width(selected_point.title,15)+26.,occupied,paths)
            if caption.has_area():
                occupied.append(caption.grow(3.))
                slab(caption.position.x,caption.position.y,caption.size.x,caption.size.y,GLASS,AU,3,1,true)
                align_text(selected_point.title,caption.get_center().x,caption.position.y+5.,15,IV,NUM,1)
    if map_box.grow(-5.).has_point(player):
        var yaw=PI-w.player.yaw
        var tint=Color("f9c573")
        circle(player,17.,Color(VOID,.64))
        arc(player,15.,tint,1.,1.17)
        pointer(player,yaw,11.,tint)
        hit("me",Rect2(player-Vector2.ONE*14.,Vector2.ONE*28.),w.player.name+"   ·   You")
    if names:region_names(occupied,paths)
    windrose(dims.x-80.,165.)
    var scale_width=scale_length()
    var l=scale_width/meters
    var base=Vector2(dims.x-32.-l,dims.y-39.)
    draw_line(base,base+Vector2(l,0),IV,2.,true)
    for j in 5:
        var x=base.x+l*j*.25
        draw_line(Vector2(x,base.y-4),Vector2(x,base.y+5),IV,1.41,true)
    label(metric(scale_width),base.x+.5*l,base.y-25.,14,IV,NUM,1,2)
    if meters/unit<.281 and map_box.size.x>810.:
        var at=world_coord(mouse)
        var info="Index contours every 5 m"
        if hover=="chart" and not dragging and at.distance_to(Sim.CENTER)<Wild.LIMIT:
            var elevation=Wild.soil(at)
            var surface=Sim.Streams.waterline(at)
            if is_finite(surface):info="Surface  %.1f m"%surface
            elif elevation<.0:info="Depth  %.1f m"%(-elevation)
            else:info="Elevation  %.1f m"%elevation
            info+="   ·   "+metric(w.player.pos.distance_to(at))+" away"
        label(info,base.x-24.,base.y-19.,14,IV,NUM,2,3)
    chip("minus","",bar+24.,dims.y-73.,46.,44.,"minus")
    chip("plus","",bar+75.,dims.y-73.,46.,44.,"add")
    chip("home","",bar+126.,dims.y-73.,46.,44.,"center","",16,"Center on "+w.player.name)
    chip("reset","",bar+177.,dims.y-73.,46.,44.,"expand","",16,"View the whole island")
    var text="Scroll to zoom    ·    Drag to pan"
    var room=base.x-bar-268.-(246. if meters/unit<.281 and map_box.size.x>810. else .0)
    var split=selected_point.has("pos") and crossing.legend(self,bar+239.,dims.y-71.,room)
    if not split and map_box.size.x>(1004. if meters/unit<.281 else 742.):label(text,bar+248.,dims.y-62.,15,OLD,NUM,0,4)
    if ranch.pending:ranch.map_controls(self,rail)
    else:side_map(rail)

func sorted_shelters():
    if stop_ids.size()==w.p.shelters.size()+1:return
    stop_ids=w.p.shelters.duplicate()
    var p=w.player.pos
    stop_ids.sort_custom(func(a,b):
        var x=p.distance_squared_to(w.ranges.dens[a].pos)
        var z=p.distance_squared_to(w.ranges.dens[b].pos)
        return x<z)
    stop_ids.push_front("nest")

func shelter_page(x:float,y:float,area:float,span:float):
    sorted_shelters()
    var count=maxi(2,mini(6,floori((area-46.)/39.)))
    var h=minf(54.,(area-46.)/count)
    align_text("%d linked"%stop_ids.size(),x,y+6.,15,FAINT)
    page_arrows(x+span+3.,y,count,stop_ids.size())
    y+=46.
    for j in range(top,mini(stop_ids.size(),top+count)):
        var uid=stop_ids[j]
        var row=w.visit_offer(uid)
        if row.is_empty():continue
        var bright=selected_point.get("id","")==uid
        var nice="Here" if row.start==uid else metric(row.distance)
        var hot=hit("shelter_at:"+uid,Rect2(x-8.,y,span+16.,h-1.),row.title)
        if bright or hot:slab(x-8.,y,span+16.,h-2.,Color("2c413e") if bright else OLIVE,K.CLEAR,11)
        glyph("nest" if uid=="nest" else "home",x+11.,y+h*.5,18.,JADE if bright else MUTED)
        var space=span-width(nice,14)-47.
        align_text(fit(row.title,space,16),x+32.,y+h*.5-11.,16,JADE if bright else IV)
        align_text(nice,x+span-2.,y+h*.5-10.,14,DUST,NUM,2)
        y+=h
    if stop_ids.size()==1:
        paragraph("Feed a brood or help a nest to build a shelter for 35 DNA at level 2.",x,y+4.,span,15,MUTED,20.,BODY,0,4)

func rest_chip(x:float,y:float,span:float,h:float):
    var now=clock_label(w.day*1440.,true)
    var tip="Day %d   ·   %s   ·   Sleep until sunrise or nightfall"%[w.days,now]
    var hot=hit("rest_time",Rect2(x,y,span,h),tip)
    var center=y+h*.5
    var shade=Color("314045") if hot else Color("233135")
    slab(x,y,span,h,shade.darkened(.146) if hot and down=="rest_time" else shade,K.CLEAR,15)
    if span>150.:
        glyph("moon" if w.night else "day",x+21.,center,17.,AU)
        align_text(now,x+36.,center-10.,15,OLD)
    var key_x=x+span-(44. if pad else 37.)
    keycap("RS" if pad else "N",key_x,center-11.,13,22,AU if hot else IV)
    align_text("Sleep",key_x-10.,center-11.,16,AU if hot else IV,NUM,2)

func side_map(rail:float):
    var x=28.
    var span=rail-2*x
    var bottom=dims.y
    slab(-2.,77.,rail+2.,bottom-76.,DEEP,K.CLEAR,0)
    var lift=23. if bottom<818. else 0.
    var title_y=100.-lift*.56
    align_text("Starfall",x,title_y,34,IV,NUM)
    var right=x+span
    var can_sleep=w.Shelters.rest_site(w)
    if can_sleep:rest_chip(right-110.,title_y+2.,110.,39.)
    else:align_text("Day %d"%w.days,right,title_y+13.,16,MUTED,NUM,2)
    var at=w.location_name()
    glyph("arrow",x+10.,166.-lift,18.,AU)
    align_text(at,x+28.,154.-lift,16,AU)
    var now=clock_label(w.day*1440.,true)
    var icon_x=right-width(now,16)-19.
    if can_sleep:
        hit("rest_time:clock",Rect2(icon_x-12.,149.-lift,right-icon_x+15.,31.),"Sleep until sunrise or nightfall")
    glyph("moon" if w.night else "day",icon_x,166.-lift,18.,AU)
    align_text(now,right,154.-lift,16,OLD,NUM,2)
    var first=197.-lift
    var selector=span*.5
    slab(x-4.,first,span+8.,45.,DARK,K.CLEAR,16)
    for j in 2:
        var active=j==int(shelter_index)
        var left=x+selector*j
        var hot=hit("show_shelters:"+str(j),Rect2(left,first+3.,selector,39.))
        if active or hot:slab(left,first+4.,selector,37.,Color("334246") if active else OLIVE,K.CLEAR,13)
        align_text("Shelters" if j else "Map layers",left+selector*.5,first+11.,16,IV if active or hot else MUTED,NUM,1)
    first+=58.
    var loc=selected_point
    if loc.is_empty() and not shelter_index:loc=w.marker()
    if loc.is_empty():loc={"pos":w.nest.pos,"id":"nest","icon":"home","title":"Home nest","color":JADE}
    if loc.has("reef"):loc=reef_point(loc.reef)
    if loc.has("bells"):loc=bells_point(loc.bells)
    var id=loc.get("id","")
    var offer=w.visit_offer(id) if id=="nest" or id in w.p.shelters else {}
    var h=clampf((bottom-621.)*.2,32.,48.)
    var area=5.*h
    if shelter_index:
        shelter_page(x,first,area,span)
    else:
        h=area/float(LAYERS.size())
        var totals=["%d/%d"%[w.p.visits.size(),w.ranges.dens.size()],"%d/4"%w.p.trophies.size(),"%d/4"%w.p.blooms.size(),"%d/%d"%[w.p.fossils.size(),w.fossil_count],"","%d/%d"%[w.p.shells.size(),w.nacre.SITES.size()],"%d/%d"%[w.p.reefs.size()+w.p.bells.size(),w.dive.SITES.size()+w.tidebells.SONGS.size()]]
        for j in LAYERS.size():
            var layer=LAYERS.keys()[j]
            var row=LAYERS[layer]
            var y=first+h*j
            var enabled=layers[layer] or layer=="reefs" and (w.dive.active or w.guide.get("kind") in ["reefs","bells"]) or layer=="nacre" and w.guide.get("kind")=="shells"
            var hot=hit("layer:"+layer,Rect2(x-6.,y,span+12.,h-1.))
            if hot:slab(x-8.,y,span+16.,h-2.,OLIVE,K.CLEAR,10)
            var ink=IV if enabled else GREY
            glyph(row[1],x+10.,y+.5*h,20.,AU if enabled else GREY)
            align_text(row[0],x+34.,y+.5*h-11.,16,ink)
            align_text(totals[j],x+span-38.,y+.5*h-10.,14,MUTED,NUM,2)
            glyph("eye" if enabled else "hidden",x+span-11.,y+.5*h,19.,ink)
    var y=first+area+13.
    line(x,y,span)
    var sub=controls(loc.get("type","Selected point" if selected_point else "Journey target"))
    y+=17.
    if not offer.is_empty():sub="Home" if id=="nest" else "Shelter"
    align_text(fit(sub,span-12.,15),x,y,15,loc.color)
    var distance=ceili(loc.pos.distance_to(w.player.pos))
    var title=fit(loc.title,span-36.,23,NUM)
    align_text(title,x,y+24.,23,IV,NUM)
    var zone=Wild.habitat(loc.pos)
    var afloat=Wild.soil(loc.pos)<-.249
    var name="Open water" if afloat else Wild.book.regions[zone].name
    var delta=loc.pos-w.player.pos
    var dir=DIRECTIONS[posmod(roundi(4.*(PI-Wild.aim(delta))/PI),8)]
    var words="Here" if distance<4. else metric(distance)+" "+dir
    if selected_point and crossing.sea>=3.:
        # Each leg is rounded to whole metres in the legend.
        var length=ceili(crossing.foot)+ceili(crossing.sea)
        words=metric(length)+" total"
    align_text(fit(name+"   ·   "+words,span,15,BODY),x,y+63.,15,FAINT,BODY)
    if w.waypoint or selected_point:chip("clear","",x+span-32.,y+21.,36.,36.,"close","ghost",15,"Clear marker")
    var room=w.trial.is_empty() and w.ranges.job.is_empty()
    var bottom_row=bottom-76.
    var travel=bottom_row-54.
    if offer and (shelter_index or not w.p.shelters.is_empty()):
        var reason=("Arrive "+offer.arrival) if offer.ready else offer.reason
        var label_text=("Travel   ·   "+offer.duration) if offer.ready else "Shelter travel"
        var y0=maxf(y+94.,travel-98.)
        align_text(fit(reason,span,15),x,y0,15,JADE if offer.ready else MUTED)
        chip("visit:"+id,label_text,x,y0+31.,span,45.,"moon","main" if offer.ready else "off",16)
    elif travel-y>131.:
        var extra=loc.get("description","Hold Q in deep water to dive. Use Space to surface." if afloat else Wild.book.regions[zone].description)
        if id in w.ranges.dens and w.ranges.available_jobs.has(id):
            var incident=Wild.RangeBook.INCIDENTS[w.ranges.available_jobs[id]]
            extra=incident.title+". "+incident.task
        paragraph(controls(extra),x,y+98.,span,15,DUST,21.,BODY,0,maxi(1,floori((travel-103.-y)/21.)))
    if loc.has("offering"):
        chip("stop_trail","Stop trail",x,travel,span*.391,44.,"close","pill",15,"Return to your previous marker")
        if loc.icon=="paw":room=false
    else:chip("mark","Mark",x,travel,span*.391,44.,"pin","" if room else "off",15)
    var primary="main" if not offer or not offer.ready else "pill"
    if w.dive.active:
        chip("surface","Surface",x+span*.391+9.,travel,span*.609-9.,44.,"waves","main",15)
    else:
        chip("travel","Go to reef" if loc.has("reef") else "Swim here" if afloat else "Walk here",x+span*.391+9.,travel,span*.609-9.,44.,"route",primary if room else "off",15)
    chip("locate","Find my target",x,bottom_row,span,44.,"compass","ghost",16)
    glance=loc

func pick_shelter(id:String):
    var offer=w.visit_offer(id)
    if not offer:return
    var pos=w.Shelters.point(w,id).pos
    choose_point({"id":id,"title":offer.title,"type":"Shelter","color":JADE,"icon":"home","pos":pos})
    frame_route(pos)

func map_input(key:String,p:Vector2):
    var middle=map_box.get_center()
    var k=key.get_slice(":",1)
    if ranch.pending:
        var id=ranch.pending
        match key.get_slice(":",0):
            "chart","poi","me":ranch.choose(self,p);return
            "cancel_place":ranch.back(self);return
            "resettle":
                ranch.select(self,ranch.C.near_player(w,id))
                if ranch.place.is_finite():
                    chart_focus=ranch.place
                    zoom=local_zoom(1.6)
                return
            "found":
                if ranch.place.is_finite():
                    request.emit("territory",{"kind":id,"pos":ranch.place,"archive":ranch.taken if ranch.on_file else -1,"seed":ranch.starter})
                return
    match key.get_slice(":",0):
        "chart":choose_here(world_coord(p))
        "show_shelters":
            shelter_index=k=="1"
            top=0
            if shelter_index:
                zoom=1.
                chart_focus=Sim.CENTER
                if not selected_point.get("id","") in w.p.shelters:
                    var at=w.Shelters.nearby(w)
                    sorted_shelters()
                    var choice=stop_ids[1] if at=="nest" and stop_ids.size()>1 else "nest"
                    pick_shelter(choice)
        "shelter_at":pick_shelter(k)
        "visit":
            var offer=w.visit_offer(k)
            if not offer or selected_point.get("id","")!=k and glance.get("id","")!=k:return
            if offer.ready:request.emit("journey_to",k)
            else:toast(offer.reason)
            return
        "up":top=maxi(0,top-1)
        "down":top=mini(top+1,row_max)
        "layer":
            layers[k]=not layers[k]
            cue.emit("toggle_on" if layers[k] else "toggle_off")
            queue_redraw()
            return
        "home","me":
            chart_focus=w.player.pos
            if zoom<local_zoom(1.3):zoom=local_zoom(2.84)
        "plus":zoom_by(1.368,middle)
        "minus":zoom_by(1./1.368,middle)
        "reset":
            zoom=1.
            chart_focus=Sim.CENTER
        "surface":
            w.act("surface")
            request.emit("play",null)
        "mark","travel":
            if glance.is_empty() or key=="travel" and w.dive.active:return
            w.chart_point(glance,key=="travel")
            request.emit("play",null)
        "locate":
            shelter_index=false
            var goal=w.marker()
            if goal.is_empty():goal={"pos":w.nest.pos,"icon":"home","title":"Home nest","color":JADE}
            choose_point(goal)
            frame_route(goal.pos)
        "stop_trail","clear":
            if key=="stop_trail" or glance.has("offering"):w.offering.clear()
            elif not w.offering.site:w.waypoint={}
            w.cancel_route()
            w.save()
            choose_point({})
            if key=="stop_trail":request.emit("play",null)
        "poi":
            if commands.has(key):
                var point=commands[key]
                if point.has("tree"):
                    point=Woodcuts.landmark(w.player.pos,point)
                    if point.is_empty():
                        toast("No dry ground beside this tree.")
                        return
                choose_point(point)
                if zoom<local_zoom(1.36):
                    chart_focus=point.pos
                    zoom=local_zoom(2.19)
        _:return
    cue.emit("tap")
    queue_redraw()

func pointer_motion(p:Vector2):
    nav.clear()
    var delta=p/unit-mouse
    mouse=p/unit
    if down=="guide_turn" and page=="journal":
        if mouse.distance_to(where_pressed)>3.:dragging=true
        if dragging:
            viewer.gesture(delta)
            return
    if drag_map:
        if mouse.distance_to(where_pressed)>4.:dragging=true
        if dragging:
            chart_focus-=delta*meters
            confine()
            queue_redraw()
            return
    if down.begins_with("slider:"):adjust_option(down)
    pick(p)
    if hover=="chart" or hover in tips:queue_redraw()

func press_at(p:Vector2):
    pointer_motion(p)
    down=key_at(p)
    dragging=false
    drag_map=page=="map" and (down in ["chart","me"] or down.begins_with("poi:"))
    where_pressed=mouse
    if down.begins_with("slider:"):adjust_option(down)
    queue_redraw()

func release_at(p:Vector2):
    pointer_motion(p)
    var key=key_at(p)
    var saved=down
    down=""
    drag_map=false
    if saved!="" and saved==key and not dragging:
        activate(key)
    elif down!=saved and saved.begins_with("slider:"):
        Wild.save_settings()
        var channel=saved.get_slice(":",1)
        if channel in ["effects","music","ambience"]:cue.emit("sample_"+channel)
    dragging=false
    queue_redraw()

func scroll_at(p:Vector2,d:float):
    pointer_motion(p)
    if page=="journal" and hover=="guide_turn":
        viewer.gesture(Vector2(d*15.,0.))
        return
    if page=="map" and (not shelter_index or mouse.x>=map_box.position.x):
        zoom_by(exp(-d*.224),mouse)
        return
    # A Mac trackpad delivers the gesture as many fractional deltas.
    if signf(d)!=signf(scroll_remainder):scroll_remainder=.0
    scroll_remainder+=d
    var rows=int(scroll_remainder+signf(scroll_remainder)*.00001)
    if rows==0:return
    scroll_remainder-=rows
    top=clampi(top+rows,0,row_max)
    queue_redraw()

func activate(key:String):
    var cmd=key.get_slice(":",0)
    var name=key.get_slice(":",1)
    if cmd=="section":
        show_page(name)
        cue.emit("focus")
    elif cmd=="close":
        cue.emit("back")
        request.emit("back",null)
    elif cmd=="options":request.emit("options",null)
    elif cmd=="rest_time":request.emit("rest_time",null)
    elif page=="map":map_input(key,mouse)
    elif page=="journal":guide_input(key)
    elif page=="goals":goal_input(key)
    elif page=="instincts":instinct_input(key)
    elif page=="skills":skill_tree.act(self,key)
    else:dialogue_input(key)
    queue_redraw()

func dialogue():pass
func dialogue_input(_key:String):pass
func adjust_option(_key:String):pass

func guide_input(key:String):
    var group=key.get_slice(":",0)
    var id=key.get_slice(":",1)
    match group:
        "list":
            listing=id
            top=0
            if id=="Herds":ranch.page(self)
            elif id=="Species" and species in w.stock.introduced:species=w.p.seen.back() if w.p.seen else "puffle"
        "choose_herd":
            if id not in ranch.C.SLOTS:return
            if id not in w.colony.places:
                ranch.open(self,id)
            else:
                ranch.current=id
                if id in w.colony.places:species=id
        "site":
            ranch.open(self,ranch.current if ranch.current in w.stock.introduced else w.colony.empty_slot())
        "browse_herds":
            ranch.on_file=not ranch.on_file
            ranch.taken=0 if ranch.on_file else -1
            ranch.starter=""
            ranch.page(self)
        "choose_saved":
            if ranch.on_file and id.is_valid_int() and int(id)>=0 and int(id)<w.colony.reserves.size():ranch.taken=int(id)
        "settle_saved":
            if ranch.on_file:ranch.open(self,w.colony.empty_slot())
        "erase_herd":
            if ranch.on_file:request.emit("forget_herd",ranch.taken)
        "retire":
            if ranch.current in w.stock.introduced:request.emit("retire",ranch.current)
        "herd_edit":
            if ranch.current in w.stock.introduced:request.emit("sculpt_wild",ranch.current)
        "herd_pin":
            var den=w.ranges.dens.get(ranch.C.den_id(ranch.current),{})
            if den:show_page("map",{"id":den.id,"title":den.title,"pos":den.pos,"type":"Nesting site","color":JADE,"icon":"nest"})
        "study":journal.choose(id)
        "album":journal.turn(id)
        "locate-study":show_page("map",Studies.Studies.target(w,journal.chosen))
        "study-camera":request.emit("photo",journal.chosen)
        "enlarge":journal.inspecting=not journal.inspecting
        "guide_turn","guide_head","guide_walk","guide_voice":
            viewer.action(self,key)
            return
        "specimen":species=id
        "sculpt_wild":
            if w.stock.recorded(w,species):request.emit("sculpt_wild",species)
        "crossing":show_page("map",w.epic.marker())
        "range":selected_den=id
        "up":top=maxi(top-1,0)
        "down":top=mini(top+1,row_max)
        "recruit":w.call_ally(species)
        "call":
            if w.track_species(species):show_page("map",w.waypoint)
            else:toast(w.fauna[species].name+" is in your pack" if w.has(species) else "No wild tracks nearby")
        "nest":
            var a=w.ranges.dens[selected_den]
            show_page("map",{"id":a.id,"title":a.title,"pos":a.pos,"type":"Nesting site","color":JADE,"icon":"nest"})
        "habitat":
            var info=w.fauna[species]
            var g=Wild.book.regions[info.habitat]
            show_page("map",{"pos":Wild.at(g),"title":g.name,"type":"Habitat","color":AU,"icon":"bush"})
        "resident":
            species=w.ranges.dens[selected_den].kind
            listing="Species"
            if species in w.stock.introduced:ranch.current=species;listing="Herds"
        "pack":
            if not w.party.is_empty():
                listing="Species"
                species=w.party[int(id)].kind
                if species in w.stock.introduced:ranch.current=species;listing="Herds"
        _:return
    cue.emit("tap")
    queue_redraw()

func goal_input(key:String):
    var op=key.get_slice(":",0)
    var id=key.get_slice(":",1)
    match op:
        "chapter":chapter=int(id);top=0
        "milestone":
            if id.is_valid_int() and int(id) in w.memories.entries:request.emit("milestone",int(id))
            return
        "track":
            if int(id)<0 or int(id)>=w.journal.size() or chapter!=w.p.stage:return
            var row=w.journal[int(id)]
            if Journal.completed(row):return
            w.waypoint={}
            w.cancel_route()
            if not w.track_goal(int(id)):return
            if row.kind in ["adapt","traits"]:
                request.emit("studio","Details")
                return
            var mark=w.goal_marker(row)
            if mark.is_empty():
                match row.kind:
                    "practice":request.emit("techniques","")
                    "study","studies":show_page("journal","Studies")
                    "events":toast("New encounters appear tomorrow.")
                    "shelters":
                        show_page("map")
                        activate("show_shelters:1")
                    "special":toast("A wanderer will return tomorrow.")
                    _:toast("No nearby trail. Try again later.")
                return
            show_page("map",mark)
        "toggle":
            w.guiding=not w.guiding
            if w.guiding:w.waypoint={}
            w.save()
        "down":top=mini(top+1,row_max)
        "up":top=maxi(top-1,0)
    cue.emit("tap")
    queue_redraw()

func page_arrows(x:float,y:float,limit:int,total:int):
    row_max=maxi(0,total-limit)
    top=clampi(top,0,row_max)
    if not row_max:return
    chip("up","",x-91,y,41,36,"up","" if top>0 else "off",14,"Previous")
    chip("down","",x-44,y,41,36,"down","" if top<row_max else "off",14,"Next")
    align_text("%d – %d   /   %d"%[top+1,mini(total,top+limit),total],x-108,y+7,15,MUTED,NUM,2)

func wide_for_pack()->float:
    return 161.+48.*w.pack_limit

func wildlife():
    var m=clampf(dims.x*.047,44.,136.)
    var span=dims.x-2*m
    var cols=span*.548
    var x=m+cols+42.
    var area=dims.x-x-m
    var z=172.
    for i in JOURNAL_TABS.size():
        var k=JOURNAL_TABS[i]
        var step_size=clampf((span-wide_for_pack())/float(JOURNAL_TABS.size()),118.,171.)
        tab("list:"+k,k,m+i*step_size,91.,step_size,53.,listing==k,["paw","nest","feather","camera","claw"][i] if step_size>126. or i!=2 else "","",15 if step_size<144. else 16 if step_size<160. else 17)
    line(m,145.,span)
    var left=m+span
    var end=dims.y-34.
    var opening="In your pack   ·   %d / %d"%[w.party.size(),w.pack_limit]
    var wide=48.*w.pack_limit
    cap(opening,left-wide-16.,108.,MUTED,15,2)
    for j in w.pack_limit:
        var p=Vector2(left-wide+22.+48*j,117.)
        if j<w.party.size():
            var a=w.party[j]
            var hot=hit("pack:"+str(j),Rect2(p-Vector2.ONE*22.,Vector2.ONE*44.),w.fauna[a.kind].name)
            circle(p,20.,OLIVE)
            disc(w.stock.face(a.kind),p,19.)
            arc(p,21.,IV if hot else JADE,1.,1.33)
        else:
            arc(p,20.,EDGE,1.,1.2)
            glyph("paw",p.x,p.y,19.,GREY)
    if not listing in ["Species","Herds"] and viewer.selected:viewer.clear()
    if listing=="Species":
        var found=w.p.seen.size()
        var entries=Wild.book.species.duplicate()
        var total=entries.size()
        var ep=w.epic.known
        if ep:entries.append(w.epic.ID)
        align_text("Wildlife",m,z-6.,24,IV)
        align_text("%d of %d discovered"%[found,total],m+cols,z+1.,16,MUTED,NUM,2)
        var columns=5
        var rows=ceili(float(entries.size())/columns)
        var cw=cols/columns
        var h=(end-z-41.)/rows
        for i in entries.size():
            var id=entries[i]
            var epic=id==w.epic.ID
            var a=w.stock.profile(id)
            var visited=epic or id in w.p.seen
            var tx=m+i%columns*cw
            var ty=z+40.+floor(float(i)/columns)*h
            var chosen=species==id
            var hot=hit("specimen:"+id,Rect2(tx+1.,ty,cw-2.,h)) if not epic else hit("specimen:"+id,Rect2(tx+1.,ty,cw-2.,h),"Ridgeback Colossus")
            var pt=Vector2(tx+.5*cw,ty+.5*(h-23.))
            var radius=minf(cw*.384,h*.322)
            var fill=Color("34423d") if visited else Color("1d292c")
            if chosen or hot:fill=Color("47443a") if chosen else Color("44504d")
            circle(pt,radius,fill)
            disc(w.stock.face(id),pt,radius,Vector2(.49,.5),.487,.0,Color.WHITE if visited else Color("091314"))
            if chosen or hot:
                arc(pt,radius+3.,AU if chosen else IV,1.,2.5)
            if not visited:glyph("help",pt.x,pt.y,20.,Color(MUTED,.76))
            var name="Colossus" if epic else a.name if visited else a.get("role","Unknown").capitalize()
            var ink=AU if chosen else IV if visited or hot else GREY
            align_text(fit(name,cw-8.,16),pt.x,ty+h-27.,16,ink,NUM,1)
            var link="paw" if w.has(id) else "heart" if id in w.p.friendships else "claw" if id in w.p.rivals else "crown" if epic else ""
            if link:
                var at=pt+Vector2(.76,-.62)*radius
                circle(at,13.5,DEEP)
                glyph(link,at.x,at.y,17.,RED if link=="claw" else AU if epic else JADE)
        specimen(species,x,z,area,end)
    elif listing=="Herds":
        if ranch.current in w.stock.introduced:species=ranch.current
        ranch.sheet(self,m,z,cols,x,area,end)
    elif listing=="Nests":
        var h=64.
        var limit=maxi(4,floori((end-z-56.)/h))
        cap("Nesting sites",m,z+6,AU)
        page_arrows(m+cols,z-2,limit,w.ranges.dens.size())
        for i in range(top,mini(w.ranges.dens.size(),top+limit)):
            var id=w.ranges.dens.keys()[i]
            var a=w.ranges.dens[id]
            var known=id in w.p.visits
            var chosen=selected_den==id
            var at=z+52.+(i-top)*h
            var hover0=hit("range:"+id,Rect2(m,at,cols,h-5.))
            slab(m,at,cols,h-5.,OLIVE if chosen or hover0 else DARK,AU if chosen else EDGE,3)
            var col=JADE if known else FAINT
            glyph("home" if id in w.p.shelters else "heart" if w.Shelters.trusted(w.p,id) else "nest",m+30.,at+28,26,col)
            align_text(a.title if known else "Wild nest",m+59.,at+5.,17,IV)
            var extra=w.fauna[a.kind].name+"   ·   " if known else ""
            align_text(extra+Wild.book.regions[Wild.habitat(a.pos)].name,m+59.,at+29.,15,MUTED,BODY)
            if id in w.ranges.available_jobs:
                var job=Wild.RangeBook.INCIDENTS[w.ranges.available_jobs[id]]
                glyph(job.icon,m+cols-163.,at+28.,17.,AU)
                align_text(job.title,m+cols-17.,at+18.,14,AU,NUM,2)
            else:align_text("Quiet",m+cols-17.,at+18.,14,MUTED,NUM,2)
        den_profile(selected_den,x,z,area,end)
    elif listing=="Studies":journal.guide(self,m,z,cols,x,area,end)
    else:
        cap("Recent encounters",m,z+5,AU)
        var room=floori((end-z-67.)/63.)
        page_arrows(m+cols,z-3.,room,w.p.records.size())
        if w.p.records.is_empty():
            paragraph("The first time you discover an animal, a nest or a new region, a record of your visit will appear here.",m,z+64.,cols-64.)
        for i in range(top,mini(top+room,w.p.records.size())):
            var a=w.p.records[i]
            var y=z+52.+(i-top)*63.
            glyph(a.icon,m+16.,y+21.,23.,AU)
            align_text(fit(a.label,cols-51.,16),m+46.,y,16,IV)
            align_text("Day %d   ·   "%a.day+Wild.book.regions[a.habitat].name,m+46.,y+23,14,FAINT,BODY)
            line(m,y+53.,cols)
        lifetime(x,z+4.,area,end)

func specimen(id:String,x:float,y:float,span:float,end:float):
    var a=w.stock.profile(id)
    var known=w.stock.recorded(w,id)
    var bond=id in w.p.friendships
    var active_ally=w.has(id)
    var col=JADE if bond else AU if known else MUTED
    var species_name=a.name if known else "Unknown species"
    var temper=a.get("role",a.temper)
    var item="In your pack" if active_ally else "Bonded" if bond else temper.capitalize() if known else "Unrecorded"
    var biome=Wild.book.regions[a.habitat].name
    var created=id in w.stock.introduced
    var epic=id==w.epic.ID
    if not known:viewer.clear()
    var space=span-144. if known else span
    var title_size=31
    while title_size>20 and width(species_name,title_size)>space:title_size-=1
    align_text(fit(species_name,space,title_size),x,y-5.,title_size,IV if known else DUST)
    align_text(item,x,y+37.,16,col)
    if created:
        chip("herd_edit","Edit herd",x+span-134.,y,134.,40.,"pencil","pill" if w.can_edit else "off",15)
    elif known:
        chip("sculpt_wild","Edit species",x+span-134.,y,134.,40.,"pencil","pill" if w.can_edit else "off",14,"Reshape this species across the island. The change stays in this save.")
    var reserve=364. if created else 312. if epic else 328. if known else 277.
    var h=clampf(end-y-64.-reserve,141.,minf(473.,.667*span))
    var z=y+61.
    var frame=Rect2(x,z,span,h)
    if known:
        var tone=Color("263437").lerp(Color(a.color),.062)
        slab(x,z,span,h,tone,K.CLEAR,19)
    viewer.draw(self,id,frame,known)
    z+=h+20.
    if id==w.epic.ID:
        a=a.duplicate()
        a.health=w.epic.max_hp if w.epic.active else 410.+22.*w.rank
        a.power=34
        biome="Longwater   ·   "+("Calmed" if w.epic.victory=="calm" else "Defeated" if w.epic.settled else "Epic")
    var stats=[["heart",str(int(a.health))+" health"],["bite",str(int(a.power))+(" spit" if id==w.epic.ID else " bite")],["voice",str(int(a.notes))+" notes"]]
    for i in 3:
        var left=x+i*span/3.
        var melody=i==2 and known and id in w.p.cadences
        glyph("music" if melody else stats[i][0],left+10.,z+12.,19.,AU if melody else col)
        align_text("In rhythm" if melody else stats[i][1] if known else "Unknown",left+28.,z,15,AU if melody else DUST)
    z+=36.
    line(x,z,span)
    glyph("pin",x+8,z+28.,18.,AU)
    align_text(biome,x+28.,z+17.,16,IV)
    if created:chip("herd_pin","Find nest",x+span-141.,z+9.,141.,39.,"nest","",14)
    z+=49.
    var text=a.description if known else "A creature lives in "+biome+". Follow its range and approach slowly to record its appearance, habits and call."
    z=paragraph(text,x,z,span,15,DUST,21.,BODY)
    if known and id==w.epic.ID:
        var hint="Find Longwater" if w.epic.cooling<=0. else "Longwater   ·   Returns in %d s"%ceili(w.epic.cooling)
        chip("crossing",hint,x,end-49.,span,46.,"target","main")
        return
    if created:
        chip("site","Move nesting ground",x,end-106.,span-54.,44.,"map","" if w.can_edit else "off")
        chip("retire","",x+span-44.,end-106.,44.,44.,"delete","" if w.can_edit else "off",16,"Archive herd")
    elif known and end-z>104.:
        z+=12.
        glyph("paw",x+10.,z+10.,18.,JADE)
        paragraph("Pack gift   ·   "+a.gift,x+30.,z,span-32.,15,JADE,20.,NUM)
    if known:
        var available=w.battle<=0 and w.trial.is_empty() and w.duet.is_empty()
        chip("call","Track",x,end-49.,span*.411,46.,"target","")
        var btn="Rest" if active_ally else "Recruit" if bond else "Befriend first"
        if bond and not active_ally and w.party.size()>=w.pack_limit:btn="Swap into pack"
        chip("recruit",btn,x+span*.411+10.,end-49.,span*.589-10.,46.,"paw","main" if bond and available else "off")
    else:
        chip("habitat","Find habitat",x,end-49.,span,46.,"map","main")

func den_profile(id:String,x:float,y:float,span:float,end:float):
    var a=w.ranges.dens[id]
    var known=id in w.p.visits
    var k=w.fauna[a.kind]
    var bond="Shelter" if id in w.p.shelters else "Trusted" if w.Shelters.trusted(w.p,id) else ""
    cap(a.variant+("   ·   "+bond if bond else "") if known else "Unvisited",x,y,JADE)
    align_text(a.title if known else "Wild nest",x,y+26.,30,IV,TITLE)
    var h=clampf((end-y)*.345,145.,272.)
    image(w.stock.plate(a.kind),x,y+66.,span,h,Color.WHITE if known else Color("091617"))
    var t=y+h+83.
    var desc=Wild.RangeBook.DEN_INFO[a.variant] if known else "The nest is quiet from here. Move closer to see who raised this clutch."
    var title=k.name+"   ·   " if known else ""
    align_text(title+Wild.book.regions[Wild.habitat(a.pos)].name,x,t,16,IV)
    t=paragraph(desc,x,t+31.,span,16,DUST,22.,BODY)
    t+=16.
    line(x,t,span)
    if id in w.ranges.available_jobs:
        var job=Wild.RangeBook.INCIDENTS[w.ranges.available_jobs[id]]
        glyph(job.icon,x+11.,t+31.,22.,AU)
        align_text(job.title+"   ·   +%d DNA"%w.ranges.payment(w,w.ranges.available_jobs[id],not id+"_"+w.ranges.available_jobs[id] in w.p.stories),x+32.,t+20.,17,AU)
        paragraph(controls(job.task),x,t+51.,span,15,DUST,21.,BODY)
    else:align_text("The brood is resting.",x,t+16.,16,FAINT,BODY)
    chip("nest","Show on map",x,end-49.,span*.518,46.,"map","main")
    chip("resident","Species",x+span*.518+10.,end-49.,span*.482-10.,46.,"paw","" if known else "off")

func lifetime(x:float,y:float,span:float,end:float):
    cap("Your lineage",x,y,JADE)
    align_text(w.player.name,x,y+23.,32,IV,TITLE)
    var a=w.p
    var hours=int(a.elapsed/3600.)
    var minutes=int(fmod(a.elapsed,3600.)/60.)
    var rows=[
        ["day","Time exploring","%d h %d m"%[hours,minutes]],
        ["route","Distance travelled",("%.2f km"%(a.distance*.001)) if a.distance>1000. else ("%d m"%a.distance)],
        ["dna","Lifetime DNA",str(int(a.earned))],
        ["paw","Species bonded",str(w.Journal.bonds(a))],
        ["claw","Prey hunted",str(int(a.defeated))],
        ["fish","Opalfins caught",str(int(a.catches))],
        ["egg","Nests fed",str(a.kin.size())],
        ["trophy","Nest encounters",str(int(a.events))],
        ["wind","Longest glide","%.1f m"%a.longestGlide],
        ["waves","Fastest tide run","%.2f s"%a.bestTime if a.bestTime else "Unrun"],
        ["sing","Calls echoed",str(int(a.songs))]]
    var h=minf(58.,(end-y-101.)/rows.size())
    for i in rows.size():
        var row=rows[i]
        var t=y+91.+h*i
        glyph(row[0],x+11.,t+h*.474,19.,JADE)
        align_text(row[1],x+39.,t+h*.474-12.,16,DUST,BODY)
        align_text(row[2],x+span-4.,t+h*.474-12.,17,IV,NUM,2)
        line(x,t+h,span)


const PATH_HINTS={
    "discover":"Approach unfamiliar animals as you travel.",
    "fossil":"Press Q to find a spiral, then E to dig.",
    "events":"Press E at a wild nest to offer help.",
    "practice":"Press V to fit a move, then X to use it in the wild."}

func journey():
    var m=maxf(clampf(dims.x*.045,30.,95.),(dims.x-1570.)*.5)
    var span=dims.x-2.*m
    var rail=clampf(span*.283,308.,392.)
    var x=m+rail+clampf(span*.054,38.,86.)
    var area=dims.x-x-m
    var start=clampf(dims.y*.122,100.,149.)
    var bottom=dims.y-clampf(.042*dims.y,23.,62.)
    var items=Wild.book.chapters
    var details=items[chapter]
    var ended=chapter<int(w.p.stage)
    var prior=w.p.duplicate(true)
    prior.stage=chapter
    var list=Journal.goals(prior,w.player.owned,w.fossil_count) if ended else w.journal
    var h=minf((bottom-start-131.)/items.size(),102.)
    align_text("Your journey",m,start+5.,29,IV)
    for i in items.size():
        var chosen=i==chapter
        var cleared=i<w.p.stage
        var now=i==w.p.stage
        var ink=AU if now else JADE if cleared else GREY
        var z=start+63.+h*i
        var pt=Vector2(m+23.,z+h*.5)
        var hot=hit("chapter:"+str(i),Rect2(m-2.,z,rail+2.,h-3.)) if now or cleared else false
        if i<items.size()-1:
            draw_line(pt+Vector2.DOWN*18.,pt+Vector2.DOWN*(h-18.),JADE if cleared else EDGE,1.5,true)
        if hot or chosen:
            slab(m+52.,z+1.,rail-52.,h-3.,Color("3c3830") if chosen and now else Color("283739"),K.CLEAR,15)
        if cleared:
            circle(pt,15.,JADE)
            glyph("check",pt.x,pt.y,18.,DEEP)
        elif now:
            arc(pt,14.5,AU,1.,2.)
            circle(pt,7.5,AU)
        else:glyph("lock",pt.x,pt.y,18.,GREY)
        var sub="After the journey" if i>=6 else "Level %d   ·   "%(i+1)+Wild.book.levelNames[i]
        align_text(sub,m+69.,pt.y-24.,14,ink,NUM)
        align_text(items[i].title,m+69.,pt.y-3.,18,IV if cleared or now else Color("a0afae"))
        if chosen:glyph("next",m+rail-19.,pt.y,18.,ink)
    chip("toggle","Directions on" if w.guiding else "Show directions",m,bottom-48.,rail,48.,"compass" if w.guiding else "hidden","active" if w.guiding else "pill")
    var hero=clampf(dims.y*.23,165.,275.)
    var story_pic=family_plate() if chapter==6 else Wild.plate("journey-"+str(chapter))
    var moment=chapter if ended else -1 if chapter==0 else -2
    var record=w.memories.entries.get(moment)
    if record and record.photo:
        if ended and list.size()<=3:hero=clampf(dims.y*.303,173.,365.)
        if moment not in cards:cards[moment]=w.memories.print_texture(record.photo)
        if cards[moment]:story_pic=cards[moment]
    inset(story_pic,Rect2(x,start,area,hero),21.,Vector2(.5,.49 if chapter==6 else .381 if record and record.photo else .46),.81 if record else .87)
    if record:
        var caption="Hatching" if moment==-1 else "Level %d"%int(moment+1)
        var title=record.name+"     ·     "+caption
        var key="milestone:"+str(moment)
        var pill=minf(width(title,15,NUM)+81.,area-188.)
        var rect=Rect2(x+18.,start+15.,pill,39.)
        var hot=hit(key,rect,"View this animal in the builder\n"+w.memories.location(record))
        var ink=JADE if hot else IV
        slab(rect.position.x,rect.position.y,pill,39.,Color("132a2bf9") if hot else Color("101a1beb"),Color(JADE,.79) if hot else Color(IV,.21),20)
        glyph("dna",x+40.,start+34.,19.,JADE)
        align_text(title,x+57.,start+24.,15,ink)
        glyph("next",rect.end.x-21.,start+34.,15.,ink)
    if details.reward>0:
        var pos=Vector2(x+area-139.,start+16.)
        slab(pos.x,pos.y,121.,37.,Color("131d21ea"),K.CLEAR,19)
        glyph("check" if ended else "dna",pos.x+21.,pos.y+18.5,19.,JADE if ended else AU)
        align_text("+%d DNA"%int(details.reward),pos.x+39.,pos.y+8.,16,JADE if ended else AU)
    if record and ended:
        label(details.title,x+26.,start+hero-91.,34,IV,NUM,0,2)
        label(w.memories.location(record),x+27.,start+hero-43.,16,IV,NUM,0,2)
    else:
        label(details.title,x+26.,start+hero-109.,34,IV,NUM,0,2)
        paragraph(details.body,x+27.,start+hero-59.,minf(area-52.,796.),16,IV,22.,BODY,0,2)
    var y=start+hero+18.
    var section="Completed" if ended else "Milestones"
    if chapter==2:section="Discover five species and choose a path" if not ended else "Your path"
    elif chapter==3 and not ended:section="Visit the wild blooms in any order"
    elif chapter==6:section="More to explore"
    align_text(section,x,y+5.,19,IV)
    var available=bottom-y-46.
    # Keep all three alternatives beside the shared discovery goal even
    # on a small display. None of the choices belongs behind a page turn.
    var paths=chapter==2 and not ended
    var max_count=4 if paths else clampi(floori(available/(110. if chapter in [2,6] else 87.)),3,6)
    var gap=minf(131.,available/maxi(1,mini(max_count,list.size())))
    page_arrows(x+area,y,mini(max_count,list.size()),list.size())
    y+=46.
    var chosen_path=false
    for q in list:
        if q.choice and Journal.completed(q):chosen_path=true
    for i in range(top,mini(top+max_count,list.size())):
        var q=list[i]
        var ready=Journal.completed(q)
        var k="track:"+str(i)
        var tracked=w.p.get("tracked_goal",-1)==i and w.guiding and not ended and not ready
        var t=y+gap*(i-top)
        var high=gap-6.
        var clickable=not ready and not ended
        var tip="Open the builder" if q.kind in ["traits","adapt"] else "Find a move to practice" if q.kind=="practice" else "Show on map"
        var hot=clickable and hit(k,Rect2(x,t,area,high),tip)
        var c=JADE if ready else AU if clickable else MUTED
        var bg=Color("2a3c3f") if hot else Color("1b2c2d") if ready else Color("1d292c")
        slab(x,t,area,high,bg,Color(AU,.64) if tracked else K.CLEAR,15)
        var ctr=Vector2(x+38.,t+high*.5)
        circle(ctr,21.,Color(c,.105))
        glyph("check" if ready else q.icon,ctr.x,ctr.y,21.,c)
        if clickable and q.have>0:arc(ctr,21.,c,float(q.have)/maxi(1,q.total),2.1)
        var left=x+76.
        var n_hint=15 if high>=78. else 14
        var directions=controls(PATH_HINTS.get(q.kind,q.hint) if paths and high<110. else q.hint)
        var two_lines=width(directions,n_hint,BODY)>area-106.
        var gift=q.get("gift","") if chapter in [2,6] else ""
        var perk=controls(q.get("perk","")) if gift else ""
        var top_y=ctr.y-(34. if two_lines else 24.)-(11. if perk else .0) if high>=76. else t+5.
        var status="Your path" if q.get("chosen",false) and ready else "Learned later" if ended and not ready and q.get("unlocked",false) else "Done" if ready else "%d / %d"%[q.have,q.total] if clickable else "Skipped"
        var kind="Optional" if q.optional or q.choice and chosen_path and not ready else "Choose one" if q.choice and not ready and q==list[1] else ""
        var right=x+area-24.
        if clickable:
            glyph("compass" if tracked else "next",right,top_y+13.,17.,AU if tracked else IV if hot else MUTED)
            right-=23.
        var n=18 if high>=79. else 17
        var word=align_text(q.label,left,top_y,n,JADE if ready else IV)
        if kind and not ended and not ready:align_text(kind,left+word+14.,top_y+3.,14,MUTED)
        align_text(status,right,top_y+2.,16,c,NUM,2)
        var after=paragraph(directions,left,top_y+27.,area-106.,n_hint,DUST,20. if high>=78. else 18.,BODY,0,2)
        if gift:
            var gain=JADE if q.get("unlocked",false) else AU
            var px=align_text(gift,left,after+2.,14,gain)
            align_text(fit(perk,area-120.-px,14,BODY),left+px+12.,after+2.,14,DUST,BODY)

const SIGN=preload("res://simulation/instincts.gd")
const INSTINCT_TINT=[Color("edc68c"),Color("9acfa8"),Color("95ccdc"),Color("de916e"),Color("dab7ec")]
const WITNESSES=["glint","puffle","grazer","drifter","vesper","mippit","warden","sentinel","zephyr","cinder","redwind","leviathan","solstice","pipkin","brist"]

func instinct_input(key:String):
    if key.begins_with("choice:"):
        note=""
        inspect_ability=key.get_slice(":",1)
        cue.emit("tap")
    elif key=="learn":
        if w.learn(inspect_ability):
            request.emit("learned",inspect_ability)
            note=""
        else:toast(w.instinct_error(inspect_ability))
    elif key=="wayhome":
        show_page("map",{"pos":w.nest.pos,"title":"Home nest","icon":"nest","type":"Change instincts","color":JADE})
    elif key=="journey":show_page("goals")

func instincts():
    var pad=clampf(dims.x*.042,44.,88.)
    var span=minf(1620.,dims.x-2.*pad)
    var start=(dims.x-span)*.5
    var length=minf(1018.,dims.y-124.)
    var y=76.+(dims.y-76.-length)*.5
    var rail=span*.646
    var rw=span-rail
    var right=start+rail
    var tight=length<709.
    var label_size=15 if tight else 17
    var chosen=inspect_ability
    var tier=SIGN.tier(chosen)
    var tint=INSTINCT_TINT[tier]
    var picked=SIGN.INDEX[chosen]
    var trained=w.p.instincts[tier]
    var locked=tier+2>w.rank
    var unspent=0
    for j in w.rank-1:unspent+=int(not w.p.instincts[j])
    align_text("Instincts",start,y+5.,31,IV)
    var state="%d choice"%unspent+("s" if unspent>1 else "")+" available" if unspent else "Level %d   ·   "%w.rank+Wild.book.levelNames[w.rank-1]
    align_text(state,right-44.,y+18.,17,AU if unspent else MUTED,NUM,2)
    align_text("Learn one per level. You can change your choice at home.",start,y+51.,16,FAINT,BODY)
    var top_y=y+99.
    var height=(length-95.)/5.
    var col=(rail-44.+10.)/3.
    for row in 5:
        var learned=w.p.instincts[row]
        var ready=w.rank>=row+2
        var c=JADE if learned else AU if ready else MUTED
        var t=top_y+row*height
        var icon="check" if learned else "sparkles" if ready else "lock"
        glyph(icon,start+9.,t+11.,17.,c)
        var text="Level %d    ·    "%(row+2)+SIGN.STEPS[row]
        align_text(text,start+28.,t,16,c)
        var h=clampf(height-44.,50.,79.)
        for j in 3:
            var id=SIGN.OPTIONS[row][j]
            var info=SIGN.INDEX[id]
            var left=start+col*j
            var box=Rect2(left,t+31.,col-10.,h)
            var hot=hit("choice:"+id,box)
            var selected=id==chosen
            var active_skill=id==learned
            var edge=JADE if active_skill else AU
            var fill=Color("233336") if ready else Color("1a272b")
            if selected or active_skill:fill=Color("263e39") if active_skill else Color("3b372f")
            if hot:fill=fill.lightened(.068)
            slab(left,box.position.y,box.size.x,h,fill,edge if selected else K.CLEAR,15,2)
            var mid=box.get_center()
            var ink=JADE if active_skill else AU if selected else IV if hot or ready else FAINT
            var text_size=label_size
            while text_size>14 and width(info[0],text_size)>box.size.x-64.:text_size-=1
            glyph(info[1],left+28.,mid.y,23.,ink)
            align_text(fit(info[0],box.size.x-61.,text_size),left+51.,mid.y-NUM.get_height(text_size)*.5,text_size,ink)
            if active_skill:
                var pin=box.end-Vector2(12.,h-7.)
                circle(pin,10.5,JADE)
                glyph("check",pin.x,pin.y,14.,DARK)
    var tile_fill=Color("1e2d31")
    slab(right,y,rw,length,tile_fill,K.CLEAR,22)
    var x=right+30.
    var inset=rw-60.
    var center=right+rw*.5
    var animal=WITNESSES[tier*3+SIGN.OPTIONS[tier].find(chosen)]
    var art_height=clampf(length*.408,202.,377.)
    var orbit=Vector2(center,y+art_height*.556)
    for i in 6:circle(orbit,art_height*(.45-.067*i),Color(tint,.029))
    image(w.stock.plate(animal),right+11.,y+17.,rw-22.,art_height)
    var ypos=y+art_height+36.
    var ink=AU if not locked else FAINT
    glyph(picked[1],x+12.,ypos+11.,22.,ink)
    align_text("Level %d   ·   "%(tier+2)+SIGN.STEPS[tier],x+36.,ypos,16,ink)
    align_text(picked[0],x,ypos+31.,30,IV)
    paragraph(controls(picked[2]),x,ypos+85.,inset,17,DUST,24.,BODY)
    var bottom=y+length-82.
    var action="learn"
    var button="Learn "+picked[0]
    var icon="adaptation"
    var skin="main"
    var explain="Free to learn."
    if locked:
        explain="Unlocks at level %d."%(tier+2)
        button="View journey"
        action="journey"
        icon="story";skin=""
    elif chosen==trained:
        explain="Use 5 to call in the wild." if tier==2 else "This instinct is always active."
        button="Learned"
        icon="check";skin="off"
    elif not w.can_edit:
        explain="Learn when the encounter ends."
        button="In danger"
        icon="lock";skin="off"
    elif trained:
        if w.instinct_error(chosen)=="":
            explain="Replaces "+SIGN.INDEX[trained][0]+" at no cost."
            if trained=="alpha" and w.party.size()==w.pack_limit:explain="Your last companion will rest."
            button="Switch to "+picked[0]
            icon="switch";skin="gold"
        else:
            explain="Change "+SIGN.INDEX[trained][0]+" at home."
            button="Show nest on map"
            action="wayhome";icon="nest";skin=""
    align_text(explain,center,bottom-35.,15,FAINT,BODY,1)
    chip(action,button,x,bottom,inset,53.,icon,skin,17)

