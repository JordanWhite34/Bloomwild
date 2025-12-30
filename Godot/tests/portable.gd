extends Node
const Stage=preload("res://actors/portable_rig.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Origin=preload("res://simulation/founders.gd")
const Epic=preload("res://actors/colossus.gd")
const GLB=preload("res://actors/glb.gd")
var checks=0
var failures=0

func check(test:bool,msg:String):
    checks+=1
    if not test:
        failures+=1
        printerr("FAILED ",msg)

const MOMENTS=[0,8,19,38,51,72,89,96]
var native=PackedFloat32Array()
func record(j:int,poses):
    if j not in MOMENTS:return
    for pose in poses:
        for v in [pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]:
            native.append(v.x)
            native.append(v.y)
            native.append(v.z)

func _ready():
    var args=OS.get_cmdline_user_args()
    var cases={"ash":Origin.design("stalker"),"piper":Origin.design("piper"),"epic":Epic.genome(),
        "glider":Origin.Plans.sculpt("zephyr"),"brute":Origin.Plans.sculpt("brute")}
    for id in Origin.KIN:
        if not cases.has(id) and id!="stalker":cases[id]=Origin.design(id)
    for id in Wild.book.bestiary:
        if "all" in args or id in args:cases[id]=Wild.book.bestiary[id].look
    var d=Origin.design("stalker")
    for type in ["pincer","strider","jaws","membrane","eyes"]:
        var part=Origin.Design.ornament(type,true,d.decorations.size())
        d.decorations.append(part)
    cases["composite"]=Origin.Design.clean(d)
    cases["diver"]=preload("res://tests/studies_catalog.gd").shoal()
    cases["deepbell"]=Origin.Plans.sculpt("deepbell")
    if "mantle" in args:
        cases["mantle"]=preload("res://tests/studies_catalog.gd").mantle()
    if "coldlight" in args:
        var lamp=Origin.design("stalker").duplicate(true)
        lamp.markings={"glow":.79,"offset":-.164,"mask":-.69,"bib":.5}
        cases.coldlight=lamp
    for id in cases:
        if "quick" in args and not id in args:continue
        if "emit" in args:
            var folder=OS.get_environment("BLOOM_STAGE")
            if folder.is_empty():folder=Wild.save_dir
            var path=folder.path_join(id+".glb")
            var t0=Time.get_ticks_msec()
            var export_job=GLB.new()
            var hide=load("res://assets/materials/dermis.png").get_image()
            var tile=load("res://assets/materials/coat_relief.png").get_image()
            if hide.is_compressed():hide.decompress()
            if tile.is_compressed():tile.decompress()
            native.clear()
            var ok=export_job.write(path,"Ash stalker" if id=="ash" else id.capitalize(),cases[id],null,hide,tile,record)
            if ok:
                var capture=FileAccess.open(folder.path_join(id+".motion"),FileAccess.WRITE)
                capture.store_buffer(native.to_byte_array())
                capture.close()
            check(ok,id+" GLB "+export_job.error)
            print("Saved ",id," ",ok," ",Time.get_ticks_msec()-t0," ms, ",export_job.total_vertices," points, ",export_job.total_faces," faces.")
            if not "check" in args:continue
        var s=Sculpt.new()
        var form=s.run(cases[id],0,false,true)
        var rig=Stage.new()
        var t=Time.get_ticks_msec()
        var success=rig.trace(form)
        check(success,"animation "+id)
        var complete=true
        for i in s.bones.size():
            if s.weights[i]>.0 and s.bones[i] not in rig.keys:
                printerr("No binding ",s.bones[i]," on ",id," #",i)
                complete=false
                break
        check(complete,"weights "+id)
        check(rig.times.size()==97,"frames "+id)
        var stroke=Stage.new()
        check(stroke.trace(form,Callable(),true) and stroke.order==rig.order and stroke.parents==rig.parents,"swim skeleton "+id)
        check(stroke.peak<.025,"swim drift "+id)
        var closed=true
        for tr in stroke.traces:
            for field in ["scale","translation","rotation"]:
                var data:PackedFloat32Array=tr[field]
                var step=4 if field=="rotation" else 3
                var flip=-1. if field=="rotation" and absf(data[3]-data[-1])>.16 else 1.
                for j in step:
                    if absf(data[j]-flip*data[j-step])>.001:closed=false
        check(closed,"swim loop "+id)
        if "bones" in args:print("Residuals ",rig.peaks)
        if id in ["littoral","skerry"]:check(rig.peak<.00008,"tail contact shear "+id)
        check(rig.peak<.025,"residual "+id)
        print(id,"   ",form.verts," vertices, ",rig.order.size()," joints, max basis drift ",rig.peak,"   ",Time.get_ticks_msec()-t,"ms")
    print("Transfer ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)

