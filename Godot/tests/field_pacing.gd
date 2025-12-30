extends "res://tests/streaming.gd"
const Beast=preload("res://actors/beast.gd")
const Coat=preload("res://actors/coat_canvas.gd")

func phases():
    # A horizontal pan reveals 35 animals at once. Subsequent frames
    # should never have to animate all 35 far bodies in lockstep.
    const TOTAL=35
    for hz in [30,60,90,120]:
        var due=[]
        var counts=[]
        var peak=0
        for i in TOTAL:
            due.append(Shapes.next_pose(.0,7./60.,(float(i)+.5)/TOTAL))
            counts.append(0)
        for step in range(1,hz*7+1):
            var solves=0
            var now=float(step)/hz
            for i in TOTAL:
                if due[i]>now:continue
                solves+=1
                counts[i]+=1
                due[i]=Shapes.next_pose(now,7./60.,(float(i)+.5)/TOTAL)
            peak=maxi(peak,solves)
        print("Herd at ",hz," Hz: peak ",peak," of ",TOTAL," solves in one frame")
        check(peak<=ceili(TOTAL*60./(7.*hz))+1,"evenly phased far animals")
        check(counts.min()==60 and counts.max()==60,"preserved pose rate")
    check(Shapes.next_pose(10.,.0,.25)==10.,"close subjects always ready")

func _ready():
    phases()
    var w=World.new()
    var s=w.stock
    var opt=Shapes.new()
    var actor=Beast.new()
    add_child(actor)
    var coats={}
    for kind in ["reed","tallow","tor"]:
        check(opt.choose(s,kind,1,0)==2,"on a cold pan start with this exact silhouette")
        opt.pump(s)
        check(opt.rig_thread!=null and opt.native_job.kind==kind,"parallel skeleton fit")
        check(warm(opt,s),"complete native worker")
        var high=opt.exact(s,kind,1)
        var marks=s.member(kind,0).marks
        check(high.rig.g==s.member(kind,0) and high.lod==1,"match the authored recipe")
        check(high.mesh.get_meta("blueprint","")==Wild.recipe_key(high.rig.g),"body signature")
        actor.install(high)
        actor.animate(5.)
        var atlas=actor.canvas
        check(atlas and atlas.shared and atlas.painted,"herd owns an immutable coat")
        check(atlas.texture and atlas.committed==marks,"coat uploaded before first draw")
        var studio=Coat.new()
        studio.update(marks)
        check(atlas.canvas.get_data()==studio.canvas.get_data(),"pixel identical to live paint")
        coats[kind]=[atlas,studio.canvas.get_data()]
        opt.request(s,kind,2,1,-2.)
        opt.pump(s)
        check(opt.rig_thread!=null,"start asynchronous relative")
        var relative=opt.exact(s,kind,2,1)
        check(not opt.rig_thread and not opt.native and not opt.native_job,"photo mode joins active job")
        actor.install(relative)
        check(actor.canvas==atlas,"siblings share only identical markings")
        check(relative.rig.g==s.member(kind,1),"sibling retains own build")
    check(opt.native_ready==6 and opt.coat_uploads==3,"one atlas per paint layout")
    var clean=opt.exact(s,"puffle",2)
    actor.install(clean)
    check(not actor.canvas and actor.material.get_shader_parameter("ink_texture")==null,"no colour transfer to a bare animal")
    for value in coats.values():
        check(value[0].canvas.get_data()==value[1],"body swap left first animal intact")
    opt.request(s,"puffle",1,0,-1.)
    opt.pump(s)
    if not "puffle" in w.p.seen:w.p.seen.append("puffle")
    var variant=Founder.design("veil").duplicate(true)
    variant.marks=s.member("tor",0).marks.duplicate(true)
    variant.marks[0].ink="#375361"
    check(s.assign(w,"puffle",variant),"redress a resident while loading")
    check(warm(opt,s) and opt.obsolete==1,"never publish former anatomy")
    opt.request(s,"puffle",2,0,-1.)
    opt.pump(s)
    check(opt.thread!=null,"custom paint uses the sculpt worker")
    check(warm(opt,s),"complete a hand-painted replacement")
    var altered=opt.exact(s,"puffle",2)
    actor.install(altered)
    check(actor.canvas.shared and actor.canvas!=coats.tor[0],"new ink makes a new atlas")
    check(actor.canvas.committed==variant.marks and opt.coat_uploads==4,"updated phenotype")
    opt.request(s,"skerry",2,1,-3.)
    opt.pump(s)
    check(opt.rig_thread!=null,"shutdown during a fit")
    opt.stop()
    check(not opt.rig_thread and not opt.native and not opt.thread and not opt.pending,"stop drains both workers")
    print("Native ready ",opt.native_ready,"; main-thread fallback builds ",opt.total,", fit and pigment peak ",opt.longest_fit," us; publish ",opt.max_publish," us")
    print("Field pacing ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))
