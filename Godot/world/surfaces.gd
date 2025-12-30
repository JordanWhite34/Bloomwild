extends RefCounted

# Poly Haven CC0 scans are used as detail layers. Albedo is sampled in sRGB
# space to match the biome palette. Lighting is computed in linear space.
const SOURCE={"sward":"leafy_grass","loam":"forest_ground_04","dune":"coast_sand_01",
    "mud":"brown_mud_03","shingle":"brown_mud_rocks_01","strata":"rock_face_04","lichen":"mossy_rock","bark":"bark_willow"}
const MAPS=["diff","normal","arm"]

static func apply(mat:ShaderMaterial,keys:Array):
    for k in keys:
        for part in MAPS:
            var path="res://assets/materials/"+SOURCE[k]+"_"+part+".jpg"
            mat.set_shader_parameter(k+"_"+part,load(path))
