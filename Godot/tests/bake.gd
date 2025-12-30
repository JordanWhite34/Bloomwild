extends Node
const Sculpt=preload("res://actors/sculpt.gd")
const Catalog=preload("res://simulation/founders.gd")
const Stock=preload("res://simulation/stock.gd")
func _ready():
    var start=Time.get_ticks_msec()
    var stock=Stock.new()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/population"))
    var boss_only="--epic" in OS.get_cmdline_user_args()
    for id in Catalog.KIN:
        if boss_only:break
        var recipe=Catalog.design(id)
        var body=Sculpt.new().run(recipe,0)
        body.mesh.set_meta("blueprint",Wild.recipe_key(recipe))
        var dest="res://art/population/founder_"+id+".res"
        var result=ResourceSaver.save(body.mesh,dest,ResourceSaver.FLAG_COMPRESS)
        if result!=OK:push_error(error_string(result));get_tree().quit(1);return
        print("Founder  ",id," ",body.verts," vertices")
    if "--founders" in OS.get_cmdline_user_args():
        get_tree().quit()
        return
    for id in Wild.book.bestiary.keys()+[stock.Epic.ID,"deepbell"]:
        if boss_only and id!=stock.Epic.ID:continue
        for build in (1 if id in [stock.Epic.ID,"deepbell"] else 3):
            var recipe=preload("res://simulation/templates.gd").sculpt(id) if id=="deepbell" else stock.member(id,build)
            var counts=[]
            for level in [2,1,0]:
                var result=Sculpt.new().run(recipe,level)
                result.mesh.set_meta("blueprint",Wild.recipe_key(recipe))
                var name_id=id+"_"+str(level)+("_relative"+str(build) if build else "")
                var file="res://art/population/"+name_id+".res"
                var err=ResourceSaver.save(result.mesh,file,ResourceSaver.FLAG_COMPRESS)
                if err!=OK:push_error(error_string(err));get_tree().quit(1);return
                counts.append(result.polys)
            print(id,"  ",build,"   ",counts)
    print("Population meshes ready in ",Time.get_ticks_msec()-start," ms")
    get_tree().quit()
