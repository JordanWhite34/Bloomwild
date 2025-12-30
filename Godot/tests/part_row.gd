extends Node
const Sequence=preload("res://simulation/part_row.gd")
const Bench=preload("res://simulation/atelier.gd")
const F=preload("res://simulation/founders.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const D=Sequence.D
var tested=0
var failed=0
var stations=0
var attached=0

func verify(ok:bool,what:String):
    tested+=1
    if ok:return
    if failed<10:push_error("Fitting "+what)
    failed+=1

func order(g:Dictionary):
    var w=Bench.new({"name":"Veyr","model":g,"dna":30,"owned":Wild.book.defaultParts},1)
    return w

func positions(id:String):
    var g=F.design(id)
    g.decorations=[]
    var root=D.ornament("spikes",true,0)
    var loc=Vector2(.791,.481)
    root.u=loc.x
    root.angle=loc.y
    g.decorations=[root]
    var row=Sequence.new()
    var zones=D.Parts.anatomy_zones(g)
    var names=["spikes","armor","plates","gems","horns","web","stalk","feather","gills","flowers","tendril"]
    var all=0
    for zone in zones:
        if zone.ends_with("1") or zone.ends_with("3") or zone.ends_with("5"):continue
        root.type=names[all%names.size()]
        if not root.type in D.Parts.OPTIONS:root.type="plates"
        root.zone=zone
        var seed=D.clean(g)
        verify(row.setup(seed,0),id+" "+zone)
        for style in row.STYLES:
            row.preset(style)
            var hint=id+" "+zone+" "+style
            if not row.ready():print("Too tight ",hint," ",row.total," ",row.closest," ",row.chain.size())
            verify(row.ready(),hint+" valid")
            var m=row.draft
            var rig=Sequence.Shape.new(m)
            verify(m.decorations.size()==row.amount and row.chain.size()==row.amount,hint+" number")
            var saved=D.clean(m)
            verify(saved.decorations==m.decorations,hint+" persist")
            for i in row.chain.size():
                stations+=1
                var part=m.decorations[i]
                var at=rig.point_on(part.zone,part.u,part.angle)
                for t in rig.mounts[i]:
                    verify(t.is_finite() and t.basis.determinant()>.989,hint+" frame")
                verify(rig.mounts[i][0].origin.distance_to(at)<.0004,hint+" rooted")
                verify(rig.mounts[i].size()==2,hint+" paired")
                verify(part.zone==zone and part.type==root.type,hint+" type")
                if i>0:
                    verify(part.size<=m.decorations[i-1].size+.0001,hint+" taper")
            row.set_parameter("count",32.)
            row.set_parameter("size",.01)
            row.set_parameter("lean",999.)
            verify(row.draft.decorations.size()==32 and row.ready()==(row.closest>.0005),hint+" count or protected spacing")
            verify(row.draft.decorations.back().size>=.151 and row.draft.decorations.back().tilt<=1.414,hint+" safe")
        all+=1
    print(id,"  ",all," zones")

func armor():
    var w=order(F.design("stalker"))
    w.ornaments.clear()
    w.add("horns",false,{"zone":"body","angle":.0,"u":.75})
    var row=Sequence.new()
    var surface=Sculpt.new().run(w.draft.duplicate(true),0,false,true)
    verify(row.setup(w.draft,w.picked),"armor setup")
    row.surfaces(surface)
    verify(row.mounts.has("body") and row.mounts.has("tail"),"armor index")
    var start=w.draft.duplicate(true)
    for area in ["body","tail"]:
        verify(row.move_end({"zone":area,"angle":.0,"u":.789},true),"set start")
        verify(row.move_end({"zone":area,"angle":.0,"u":.226},false),"set end")
        verify(row.ready(),"root on "+area)
        var cols=0
        var clean=D.clean(row.draft)
        var hi=Sculpt.new().run(clean,0,false,true)
        var low=Sculpt.new().run(clean,2,false,true)
        for i in row.chain:
            var part=clean.decorations[i]
            if not part.get("site"):continue
            cols+=1
            var up=hi.rig.mounts[i][0].origin
            var other=low.rig.mounts[i][0].origin
            verify(up.is_finite() and up.distance_to(other)<.005,"moves between detail levels")
        attached+=cols
        print(area,"  ",cols," / ",row.amount," shield contacts")
        verify(cols>=3,"on surface "+area)
    verify(start==w.draft,"no edits")

func nested():
    var w=order(F.design("stalker"))
    w.ornaments.clear()
    w.add("horns",true)
    var child=D.ornament("barbs",false,1)
    child.site={"parent":0,"flip":false,"at":[.0,.5,.1],"normal":[1.,.0,.0],"axis":[.0,.0,1.],"weights":[.0,.0,.0]}
    w.ornaments.append(child)
    var root=D.ornament("lure",true,2)
    root.site=child.site.duplicate(true)
    root.site.parent=1
    w.ornaments.append(root)
    var row=Sequence.new()
    var start=w.draft.duplicate(true)
    var money=w.price
    var old_prior=w.prior.size()
    verify(row.setup(w.draft,0),"nested")
    verify(row.bundle.size()==3 and row.capacity==10,"group budget")
    row.set_parameter("count",32)
    row.set_parameter("lean",-15.)
    row.set_parameter("timing",300.)
    verify(row.ready() and row.draft.decorations.size()==30,"limit preserves groups")
    verify(w.draft==start,"uncommitted")
    verify(row.keep(w),"apply")
    verify(w.prior.size()==old_prior+1 and w.price==money,"one edit and same price")
    var copy=w.draft.duplicate(true)
    verify(not row.keep(w),"discard stale preview")
    for i in row.chain:
        var a=w.ornaments[i+1]
        var b=w.ornaments[i+2]
        verify(a.site.parent==i and b.site.parent==i+1,"renumbered")
        verify(a.site.at==child.site.at and not a.mirrored and b.mirrored,"child pose")
    for level in [1,2]:
        var shape=Sculpt.new().run(D.clean(copy),level,false,true)
        verify(shape.rig.mounts.size()==30,"group rig")
        for part in shape.rig.mounts:
            for fit in part:verify(fit.is_finite(),"carrier")
    verify(not row.setup(w.draft,0),"no room")
    w.undo()
    verify(w.draft==start,"single undo")
    w.undo(true)
    verify(w.draft==copy,"single redo")
    verify(row.setup(w.draft,29),"nested tip")
    verify(row.draft.decorations[29].site.parent==28 and not row.draft.decorations[30].get("site"),"do not orphan seed")
    verify(row.move_end({"zone":"tail","angle":.63,"u":.773},false),"continue onto the tail")
    verify(row.draft.decorations[29].site.parent==28,"crossing keeps the parented anchor")
    verify(not row.move_end({"zone":"leg0","angle":.63,"u":.773},false),"do not jump to a limb")
    verify(row.move_end({"zone":"tail","angle":.63,"u":.773},true),"new zone")
    row.move_end({"zone":"tail","angle":.63,"u":.773},false)
    verify(not row.ready() and not row.keep(w) and w.draft==copy,"identical endpoints cancel safely")

func midline():
    var g=F.design("stalker")
    var mark=D.ornament("horns",true,0)
    mark.zone="body"
    mark.angle=.0
    mark.u=.853
    g.decorations=[mark]
    var row=Sequence.new()
    verify(row.setup(D.clean(g),0),"midline")
    verify(row.ready() and row.centered==row.amount,"single crest")
    for item in row.draft.decorations:verify(not item.mirrored,"only one mount at seam")
    row.preset("Ring")
    verify(row.ready() and row.centered==1 and row.draft.decorations.back().mirrored,"pair next to seam")
    row.move_end({"zone":"body","angle":.488,"u":.66},true)
    row.move_end({"zone":"body","angle":-.488,"u":.66},false)
    verify(not row.ready(),"coincident reflections excluded")
    row.mirrored=false
    row.grow()
    verify(row.ready(),"independent left and right allowed")
    row.mirrored=true
    row.move_end({"zone":"leg0","angle":.0,"u":.8},true)
    row.preset("Crest")
    verify(row.ready() and row.centered==0,"leg has a distinct opposite side")
    for item in row.draft.decorations:verify(item.mirrored,"both legs receive the piece")

func cross_sections(id:String):
    var g=F.design(id)
    var spike=D.ornament("horns",false,0)
    spike.zone="head"
    spike.angle=.304
    spike.u=.576
    g.decorations=[spike]
    var row=Sequence.new()
    verify(row.setup(D.clean(g),0),"crossing "+id)
    row.preset("Spine")
    verify(row.ready() and row.end_zone=="tail" and row.tip.x<.2,id+" spine preset")
    row.set_parameter("size",1.)
    row.set_parameter("count",25.)
    verify(row.ready(),id+" 25 along the spine")
    var report={}
    var prev=INF
    var last=row.skin(0.)
    for i in row.chain.size():
        var item=row.draft.decorations[row.chain[i]]
        var u=row.AXIS.find(item.zone)+item.u
        report[item.zone]=true
        verify(u<prev,id+" socket order")
        var pt=row.rig.point_on(item.zone,item.u,item.angle)
        verify(pt.distance_to(row.skin(row.parameter(i/24.)))<.00001,id+" guide follows socket")
        if i>0:verify(pt.distance_to(last)<row.total/24.*1.1,id+" gap across seam")
        last=pt
        prev=u
    verify(report.has("head") and report.has("tail") and report.has("body"),id+" regions")
    verify(D.clean(row.draft).decorations==row.draft.decorations,id+" across regions survives reload")
    verify(row.move_end({"zone":"body","u":.201,"angle":.674},true) and row.end_zone=="tail",id+" move start across seam")
    verify(row.move_end({"zone":"head","u":.72,"angle":1.27},false) and row.ready(),id+" reverse")
    verify(row.region(1.)=="head" and row.region(.0)=="body",id+" handles land")
    row.preset("Crest")
    verify(row.zone==row.end_zone and row.zone=="body",id+" return to one section")
    var moved=row.move_end({"zone":"leg0","u":.7,"angle":.51},true)
    if not "leg0" in D.Parts.anatomy_zones(row.before):
        verify(not moved and row.zone=="body",id+" cannot fit on absent legs")
        return
    verify(moved and row.zone==row.end_zone,id+" local on leg")
    var prior=row.draft.duplicate(true)
    row.preset("Spine")
    verify(prior==row.draft,id+" leg is separate")

func _ready():
    midline()
    for id in F.KIN:cross_sections(id)
    for id in F.KIN:positions(id)
    armor()
    nested()
    print(stations," roots, ",attached," seated on armor")
    print("Part rows ",tested," checks, ",failed," failures")
    get_tree().quit(1 if failed else 0)

