extends "res://tests/editor.gd"
const Recipe=preload("res://simulation/designs.gd")
const Founder=preload("res://simulation/founders.gd")
var checks=0
var failures=0
func check(it:bool,note:String):
    checks+=1
    if not it:
        failures+=1
        printerr("FAILED ",note)

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    e=Editor.new()
    add_child(e)
    var model=Founder.design("stalker")
    model.markings={"glow":.62,"bib":.773}
    var item=Recipe.ornament("eyes",true,0)
    model.decorations.append(item)
    model.marks.append({"points":[.16,.63,.24,.69,.35,.74,.5,.72],"ink":"#CCA377","brush":"scar","mirrored":true,"size":.031,"strength":.986,"surface":0})
    e.setup({"model":Recipe.clean(model),"name":"Amber ridge","owned":Wild.book.defaultParts,"dna":90},1)
    e.s.stopped=true
    await capture("transfer-animal")
    e.act("library")
    await capture("transfer-window")
    var path=ProjectSettings.globalize_path(Wild.save_dir.path_join("Amber ridge.glb"))
    var before=e.w.current_record().duplicate(true)
    e.export_rig(path,before)
    check(e.worker!=null or FileAccess.file_exists(path),"worker launched")
    e.w.moniker="After capture"
    e.w.draft.form.coat="#B1AF77"
    while e.worker:
        if not graphics:
            OS.delay_msec(82)
        await get_tree().process_frame
    check(FileAccess.file_exists(path),"crew transfer")
    check(e.message.begins_with("Saved "),"confirmation")
    var binary=FileAccess.get_file_as_bytes(path)
    var json_size=binary.decode_u32(12)
    var spec=JSON.parse_string(binary.slice(20,20+json_size).get_string_from_utf8())
    check(spec.images.size()==1 and spec.images[0].mimeType=="image/png","self-contained light curve")
    var v=spec.bufferViews[spec.images[0].bufferView]
    var start=28+json_size+int(v.byteOffset)
    var tex=Image.new()
    check(tex.load_png_from_buffer(binary.slice(start,start+int(v.byteLength)))==OK and tex.get_pixel(63,63).g>.92 and tex.get_pixel(0,21).g==.0,"coldlight map")
    var lit=false
    for mat in spec.materials:
        if mat.has("emissiveTexture"):
            lit=true
            check(mat.emissiveTexture.texCoord==1 and absf(mat.emissiveFactor[1]-.62)<.001,"independent light")
    check(lit and spec.meshes[0].primitives[0].attributes.has("TEXCOORD_1"),"secondary UV")
    var loaded=Recipe.design_from(path)
    check(loaded.get("name")=="Amber ridge","name")
    var agreed=JSON.stringify(loaded.get("model"),"",true)==JSON.stringify(Recipe.clean(before.model),"",true)
    if not agreed:
        for k in before.model:
            if JSON.stringify(before.model[k],"",true)!=JSON.stringify(loaded.get("model",{}).get(k),"",true):printerr("Mismatch ",k)
    check(agreed,"full editable model with paint")
    e.import_design(path)
    check(e.w.moniker==before.name,"loaded into atelier")
    check(e.w.draft.form.coat==before.model.form.coat and e.w.draft.form.coat!="#B1AF77","original palette")
    check(e.w.draft.marks.size()==1,"mark")
    check(e.w.draft.decorations.size()==before.model.decorations.size(),"extra parts")
    var short_file=path.get_base_dir().path_join("damaged.GLB")
    var native=FileAccess.get_file_as_bytes(path)
    for cut in [0,15,42,native.size(),native.size()]:
        var file=FileAccess.open(short_file,FileAccess.WRITE)
        var raw=native.slice(0,cut)
        if cut==native.size():
            if checks%2:raw.encode_u32(12,4294967292)
            else:raw.encode_u32(4,1)
        file.store_buffer(raw)
        file.close()
        check(Recipe.design_from(short_file).is_empty(),"refuse corrupt file")
    check(Recipe.write_json(short_file,loaded) and Recipe.design_from(short_file).is_empty(),"refuse a fake header")
    for file in [path,short_file]:DirAccess.remove_absolute(file)
    print("Animated export ",checks," checks, ",failures," failures")
    get_tree().quit(0 if failures==0 else 1)

