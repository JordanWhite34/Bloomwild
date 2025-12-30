extends Node
# Time a cold write with a heavily painted family, then mutate the player,
# other animals and their milestones while that snapshot is still in flight.
const A=preload("res://simulation/archive.gd")
const Writer=preload("res://simulation/autosave.gd")
const Field=preload("res://simulation/sculpt_field.gd")
const Design=A.Design
const World=A.World
var failed=0
var checks=0

func verify(ok,what:String):
    checks+=1
    if ok:return
    failed+=1
    push_error("Safekeeping "+what)

func dense_model()->Dictionary:
    var rng=RandomNumberGenerator.new()
    rng.seed=14731
    var g=Wild.book.base.duplicate(true)
    var surface=Field.new()
    for i in Field.COUNT:
        var raw=PackedByteArray()
        raw.resize(Field.SIZE)
        for j in range(0,Field.SIZE,4):raw.encode_u32(j,rng.randi())
        surface.sheets.append(raw)
    surface.save(g)
    g.marks=[]
    var remaining=Design.LIMIT_COORDS
    for stroke in Design.LIMIT_MARKS:
        var points=[]
        for i in mini(100,remaining):
            points.append(rng.randf())
            remaining-=1
        if points:g.marks.append({"points":points,"ink":"#161211","brush":"solid","mirrored":true,"size":.043,"strength":.4,"surface":0})
    return Design.clean(g)

func read_slot(n=1,backup=false):
    return Design.read_json(A.filename(n)+(".backup" if backup else ""),A.MAX_BYTES)

func run():
    var w=World.new()
    var writer=Writer.new()
    w.player.name="Juniper"
    w.player.dna=533
    w.record("starting","egg")
    w.memories.mark(w,-1)
    w.save()
    var before=Time.get_ticks_usec()
    verify(writer.begin(w,1),"scheduling a write")
    var regular=Time.get_ticks_usec()-before
    verify(not w.save_pending and writer.active() and not writer.begin(w,2),"one owner")
    w.save()
    w.player.name="Pine"
    w.p.eaten=9
    w.player.dna=258
    w.memories.entries[-1].name="Boulder"
    w.record("new find","nest")
    verify(writer.finish() and w.save_pending,"never discard a newer request")
    var data=read_slot()
    verify(data and data.player.name=="Juniper" and data.player.dna==533 and data.progress.eaten==0 and data.history[0].label=="starting" and data.memories["-1"].name=="Juniper","no mutable objects in worker")
    w.down=true
    verify(not writer.begin(w,2) and not writer.active(),"rescue waits for revival")
    w.down=false
    var pinned=FileAccess.get_file_as_bytes(A.filename(1))
    verify(writer.begin(w,1) and writer.finish() and FileAccess.get_file_as_bytes(A.filename(1)+".backup")==pinned,"backup is exact")
    verify(read_slot().player.name=="Pine" and not read_slot(2),"independent slots")
    var last=FileAccess.get_file_as_bytes(A.filename(1))
    verify(not A.commit(A.filename(1),A.pack(w),64) and FileAccess.get_file_as_bytes(A.filename(1))==last and FileAccess.get_file_as_bytes(A.filename(1)+".backup")==pinned,"size guard precedes replacement")
    verify(not A.commit(A.filename(1),{}) and FileAccess.get_file_as_bytes(A.filename(1))==last,"bad data cannot rotate backup")
    for i in 8:
        w.player.dna=50+i
        verify(writer.begin(w,2),"serial write")
        w.player.dna=900
        if i%2:
            while writer.in_progress():await get_tree().process_frame
        verify(writer.finish() and read_slot(2).player.dna==50+i,"serial finish")
        if i:verify(read_slot(2,true).player.dna==49+i,"prior serial state")
    var prior=Wild.save_dir
    Wild.save_dir+="absent/"
    verify(writer.begin(w,2) and not writer.finish() and not writer.active(),"disk error propagated")
    Wild.save_dir=prior
    verify(read_slot(2).player.dna==57,"previous file retained")
    # Reproduce more than the old read cap with valid art on ordinary
    # wild families. Keep the expensive fixture out of campaign data.
    var g=dense_model()
    verify(g.get("relief",{}).size()==7 and g.marks.size()==Design.LIMIT_MARKS,"full relief and paint")
    var thumb=Image.create_empty(180,96,false,Image.FORMAT_RGB8)
    thumb.fill(Color("#923a15"))
    var card=A.Studies.print_photo(thumb)
    w.p.level=6
    w.p.stage=6
    w.p.finished=true
    w.p.seen=Wild.book.species.duplicate()
    w.player.model=g.duplicate(true)
    w.player.name="Sun"
    for i in 6:
        w.memories.mark(w,i)
        w.memories.entries[i].photo=card
    var ids=Wild.book.species.slice(0,12)
    for id in ids:
        w.stock.drawings[id]=g
        w.stock.families[id]={"1":g,"2":g}
    var row=ids[0]
    var ink=g.marks[0].ink
    before=Time.get_ticks_usec()
    verify(writer.begin(w,3),"large handoff")
    var heavy=Time.get_ticks_usec()-before
    g.marks[0].ink="#ffffff"
    w.memories.entries[1].photo=""
    w.stock.drawings.erase(row)
    w.p.records.clear()
    w.player.model.marks=[]
    verify(writer.finish(),"large write")
    var f=FileAccess.open(A.filename(3),FileAccess.READ)
    if not f:verify(false,"long file not written");return
    var bytes=f.get_length()
    f.close()
    verify(bytes>13500000 and bytes<A.MAX_BYTES,"old limit exceeded")
    print("Save handoff ",regular," us normally, ",heavy," us at ",bytes," bytes. Disk complete ",Time.get_ticks_usec()-before," us")
    verify(A.overview(3).name=="Sun","large slot preview")
    var restored=A.resume(3)
    verify(restored!=null,"large slot restores")
    if restored:
        verify(restored.player.name=="Sun" and restored.player.model.marks.size()==Design.LIMIT_MARKS and restored.p.records,"live player isolated")
        verify(restored.memories.entries[1].photo==card and restored.memories.entries[3].model.relief==g.relief,"habitat pictures and anatomy independent")
        verify(restored.stock.drawings.has(row) and restored.stock.drawings[row].marks[0].ink==ink and restored.stock.families[row]["1"].marks[0].ink==ink,"founders and relatives isolated")
    verify(not FileAccess.file_exists(A.filename(3)+".writing"),"no leftover staging file")
    var shelf=[]
    for j in Design.MAX_DESIGNS:shelf.append({"name":"Layer "+str(j),"model":g,"preview":""})
    verify(Design.write_designs(shelf),"full shelf saves")
    var designs=Design.read_designs()
    verify(designs.size()==32 and designs[31].model.relief==g.relief and designs[0].model.marks.size()==Design.LIMIT_MARKS,"full shelf loads")

func _ready():
    var tmp=DirAccess.create_temp("bw-safekeeping-")
    if not tmp:
        verify(false,"private temp directory")
    else:
        var prior=Wild.save_dir
        Wild.save_dir=tmp.get_current_dir().trim_suffix("/")+"/"
        await run()
        Wild.save_dir=prior
    print("Safekeeping ",checks," checks, ",failed," failures")
    get_tree().quit(int(failed>0))

