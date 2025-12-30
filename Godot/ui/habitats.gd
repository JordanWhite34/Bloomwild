extends RefCounted
# Habitat choices are part of the workshop draft. An edit can be
# previewed and undone without creating a single resident.
const K=preload("res://ui/kit.gd")
const C=preload("res://simulation/colonies.gd")
const STYLE=["Small","Medium","Large"]
const NESTS={"bower":"Bower","ring":"Stone ring","brood":"Spore bed","reef":"Shell reef","eyrie":"Eyrie","lair":"Bone lair"}
const SIGNS=["leaf","shield","bite"]
var data={}
var at=Vector2.ZERO
var starting=false
var archive=-1
var on=false

func setup(e,subject:Dictionary):
    on=subject.has("habits")
    if not on:return
    at=subject.position
    archive=subject.get("archive",-1)
    starting=subject.introducing
    count(e)

func count(e):
    e.family_book.samples=C.draws(e.wild_kind,e.w.state.habits)

func show(e,restore=false):
    if not restore:data=e.w.state.habits.duplicate()
    e.modal="ecology"
    var frame=e.modal_frame(862.,633.)
    var w=804.
    K.text(frame,"Herd behavior",29,14,w-112,51,29,K.IVORY,K.TITLE)
    e.btn(frame,"cancel_modal","",792,20,40,40,"circle","close")
    var stats=C.features(e.w.founder,data)
    var site=Wild.book.regions[Wild.habitat(at)].name
    var sub=site+"    /    %d health    ·    %d bite    ·    %.1f m/s    ·    %d notes"%[stats.health,stats.power,stats.speed,stats.notes]
    K.text(frame,sub,30,64,w,32,16,K.MUTED,K.BOLD)
    K.line(frame,29,110,w)
    K.text(frame,"Temperament",29,121,w,30,16,K.GOLD,K.BOLD)
    for i in 3:
        var habit=C.HABITS.keys()[i]
        e.btn(frame,"territory:temper-"+habit,C.HABITS[habit][0],29+i*271.,159.,262.,40.,"plain",SIGNS[i],habit==data.temper,16)
    K.text(frame,C.HABITS[data.temper][1],29,205,w,42,16,K.IVORY,K.FONT,0,true)
    K.line(frame,29,256,w)
    for i in 2:
        var id="count" if i else "scale"
        var x=29.+i*420.
        K.text(frame,"Herd size" if i else "Adult size",x,270,385.,26,16,K.GOLD,K.BOLD)
        for j in 3:
            var text=["3 adults","5 adults","8 adults"][j] if i else STYLE[j]
            e.btn(frame,"territory:"+id+"-"+str(j),text,x+j*131.,305,123.,39.,"plain","",data[id]==j,15)
    var young="One young animal" if not data.count else "Two young animals"
    var hint="Use Herd to edit the relatives."
    var flight=e.Stock.Lift.evaluate(e.w.founder)
    if flight:
        if flight.soar and flight.support>=e.Stock.Lift.TAKEOFF*maxf(1.,C.METERS[data.scale]):
            hint="Winged adults can circle a clear nest."
        else:hint="Broader, paired wings help adults take off."
    K.text(frame,young+" will live with the adults. "+hint,29,349,w,45,15,K.MUTED,K.FONT,0,true)
    K.line(frame,29,402,w)
    K.text(frame,"Nest construction",29,412,w,29,16,K.GOLD,K.BOLD)
    for i in C.NESTS.size():
        var id=C.NESTS[i]
        var b=e.btn(frame,"territory:nest-"+id,"",29.+i*135.5,453,126.5,84.,"tile","",data.nest==id)
        var art=Wild.plate("nest_"+id)
        if art:K.image(b,art,9,3,108.,51.)
        K.text(b,NESTS[id],3.,52.,120.,27.,15,K.IVORY if data.nest!=id else K.GOLD,K.BOLD,1)
    K.line(frame,29,557,w)
    K.text(frame,"Affects this population only",29,572.,380,43.,16,K.MUTED,K.FONT)
    e.btn(frame,"cancel_modal","Cancel",456.,572.,134,44.)
    e.btn(frame,"territory:keep","Keep changes",602.,572.,230,44.,"primary","check",false,16)

func act(e,value:String):
    if value=="keep":
        e.w.start()
        e.w.state.habits=data.duplicate()
        e.w.commit()
        count(e)
        e.dismiss()
        e.display_stats()
        return
    var key=value.get_slice("-",0)
    if key not in data:return
    var raw=value.get_slice("-",1)
    data[key]=int(raw) if key in ["scale","count"] else raw
    data=C.habits(data)
    show(e,true)

