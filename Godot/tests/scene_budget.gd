extends "res://tests/survey.gd"
# Count submitted triangles before frustum and material culling. -1 on a
# MultiMesh means all instances are drawn, including the surface grasses.
func batch_cost(obj:MultiMeshInstance3D)->int:
    if not obj.visible or not obj.multimesh:return 0
    var m=obj.multimesh
    var count=m.visible_instance_count if m.visible_instance_count>=0 else m.instance_count
    return m.mesh.surface_get_array_index_len(0)/3*count

func range_cost(obj:MeshInstance3D)->int:
    if not obj or not obj.visible:return 0
    var distance=view.cam.position.distance_to(obj.global_transform*obj.get_aabb().get_center())
    if obj.visibility_range_end and distance>obj.visibility_range_end+obj.visibility_range_end_margin:return 0
    if distance<obj.visibility_range_begin-obj.visibility_range_begin_margin:return 0
    return obj.mesh.surface_get_array_index_len(0)/3

func shot(title:String,n=2):
    view.move(.033,true)
    await get_tree().process_frame
    var results={"trees":0,"cast":0,"distant":0,"herbs":0,"supply":0,"locations":0,"fauna":0,"fauna_shadow":0,
        "meadow":0,"streams":0,"sea_life":view.shoals.submitted_triangles,"falls":0}
    var heavy={}
    for grass in view.ground.grasses.nodes:
        results.meadow+=batch_cost(grass)
    for row in view.ground.cascades.batches:
        for obj in row:results.streams+=range_cost(obj)
    for obj in view.ground.cascades.benches:results.streams+=range_cost(obj)
    for row in view.ground.cascades.cataracts.groups:
        for obj in row:results.falls+=range_cost(obj)
    for obj in view.garden.get_children():
        if not obj.visible:continue
        if obj is MeshInstance3D:
            results.locations+=obj.mesh.surface_get_array_index_len(0)/3
        elif obj is MultiMeshInstance3D:
            var tris=batch_cost(obj)
            var group="supply" if obj.name.trim_suffix("_field") in ["sunfruit","meat","berry","fossil"] else "herbs" if obj.name.begins_with("flora_") else "distant" if obj.name.ends_with("_far") or obj.name.ends_with("_vista") or obj.name.ends_with("_sky") else "cast" if obj.name.ends_with("_shade") else "trees"
            results[group]+=tris
            if tris>90000:heavy[obj.name]=tris
    for a in view.actors.visible_animals:
        var beast=view.actors.models[a.id].beast
        if not beast.visible:continue
        var amount=beast.body.mesh.surface_get_array_index_len(0)/3
        results.fauna+=amount
        if beast.body.cast_shadow!=0:results.fauna_shadow+=amount
    print(title,"  ",results,"  ",heavy)

