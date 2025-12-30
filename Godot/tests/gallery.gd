extends Node
# Write current posed species, full deform weights and 4 seconds of
# sample motion from the game for the editable Blender field guide.
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Origin=preload("res://simulation/founders.gd")
const Epic=preload("res://simulation/epic.gd")
const Colossus=preload("res://actors/colossus.gd")
var directory:String
var catalog={}
var hide:Image
var tile:Image
const Samples=preload("res://actors/coat_sample.gd")
const Coat=preload("res://actors/coat_canvas.gd")
var performer:Beast

func _ready():
    directory=OS.get_environment("BLOOM_STAGE")
    if directory.is_empty():directory=ProjectSettings.globalize_path("res://../work")
    DirAccess.make_dir_recursive_absolute(directory)
    hide=load("res://assets/materials/dermis.png").get_image()
    tile=load("res://assets/materials/coat_relief.png").get_image()
    if hide.is_compressed():hide.decompress()
    if tile.is_compressed():tile.decompress()
    performer=Beast.new()
    add_child(performer)
    for id in Origin.KIN:
        emit_model("Frame_"+id,Origin.KIN[id][0],Origin.design(id))
    for id in Origin.Plans.profiles():
        if id!="stalker":emit_model("Blueprint_"+id,Origin.Plans.name_of(id),Origin.Plans.sculpt(id))
    for id in Wild.book.bestiary:
        var entry=Wild.book.bestiary[id]
        emit_model("Species_"+id,entry.name,entry.look)
    emit_model("Epic_"+Epic.ID,Epic.TITLE,Colossus.genome())
    var studies=preload("res://tests/studies_catalog.gd")
    emit_model("Study_mantle","Copper mantle",studies.mantle())
    emit_model("Study_shoal","Shoal diver",studies.shoal())
    emit_model("Study_deepbell","Deepbell",Origin.Plans.sculpt("deepbell"))
    performer.queue_free()
    var out=FileAccess.open(directory.path_join("gallery.json"),FileAccess.WRITE)
    out.store_string(JSON.stringify(catalog))
    out.close()
    print("Exported ",catalog.size()," current animals with weights and animation")
    get_tree().quit()

const Capture=preload("res://actors/animation_data.gd")

func emit_model(key:String,title:String,g:Dictionary):
    var s=Sculpt.new()
    var model=s.run(g,0)
    var r=s.r
    var n=model.verts
    var data=PackedFloat32Array()
    data.resize(13*n)
    var tint=Samples.new()
    var ink=Coat.new()
    if g.marks:ink.update(g.marks)
    tint.setup(r,ink.canvas,hide,tile)
    for i in n:
        var p=s.verts[i]
        var rgba=Vector4(s.atlas[4*i],s.atlas[4*i+1],s.atlas[4*i+2],s.atlas[4*i+3])
        var c=tint.pigment(s.colors[i],p,s.rest[4*i+3],rgba)
        var q=13*i
        data[q]=p.x
        data[q+1]=p.y
        data[q+2]=p.z
        data[q+3]=c.r
        data[q+4]=c.g
        data[q+5]=c.b
        data[q+6]=s.normals[i].x
        data[q+7]=s.normals[i].y
        data[q+8]=s.normals[i].z
        data[q+9]=c.a
        data[q+10]=s.bones[4*i]
        data[q+11]=s.bones[4*i+1]
        data[q+12]=s.weights[4*i+1]
    var idx=s.indices.duplicate()
    for k in range(0,idx.size(),3):
        var p=idx[k+1]
        idx[k+1]=idx[k+2]
        idx[k+2]=p
    var out=FileAccess.open(directory.path_join("Gallery_"+key+".cage"),FileAccess.WRITE)
    out.store_buffer(data.to_byte_array())
    out.store_buffer(idx.to_byte_array())
    out.close()
    var frame=Capture.new().skeleton(r)
    performer.relax()
    performer.install(model)
    var count=Wild.BONE_NAMES.size()+r.joint_count
    var frames=PackedFloat32Array()
    for i in 97:
        Capture.gallery_pose(performer,i)
        for b in count:
            var m=performer.pose[b]
            for axis in [m.basis.x,m.basis.y,m.basis.z,m.origin]:
                frames.append(axis.x)
                frames.append(axis.y)
                frames.append(axis.z)
    out=FileAccess.open(directory.path_join("Gallery_"+key+".pose"),FileAccess.WRITE)
    out.store_buffer(frames.to_byte_array())
    out.close()
    catalog["Gallery_"+key]={"name":title,"group":"plates","n":n,"count":idx.size(),"pigments":"linear","rig":frame,"joints":count}
    print(title," ",n," verts / ",count," joints")
