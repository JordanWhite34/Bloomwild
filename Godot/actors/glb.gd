extends RefCounted
# Self-contained binary glTF 2.0. Nothing in the file is executable.
# The skinned mesh and both four-second actions work without an add-on.
const Rig=preload("res://actors/portable_rig.gd")
const Tint=preload("res://actors/coat_sample.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const FLOAT=5126
const USHORT=5123
const UINT=5125
const UBYTE=5121
const JSON_BLOCK=0x4E4F534A
const BINARY_BLOCK=0x004E4942
const RGB=34962
const INDICES=34963
var binary=PackedByteArray()
var nodes=[]
var materials=[]
var views=[]
var access=[]
var skin={}
var primitive=[]
var take={"name":"Field study","samplers":[],"channels":[],"extras":{"fps":24,"chapters":{"Call":0,"Walk":23,"Run":54,"Bite":85}}}
var swim={"name":"Swim","samplers":[],"channels":[],"extras":{"fps":24,"loop":true}}
var rig=Rig.new()
var error=""
var total_vertices=0
var total_faces=0
var weight_loss=.0
var lamps=-1

# A tiny two-dimensional ramp, not an external texture: U carries the
# measured strength, V the falloff from green cores to blue edges.
func radiance_uv(points:PackedVector2Array)->int:
    const N=64
    var strip=Image.create_empty(N,N,false,Image.FORMAT_RGB8)
    for j in N:
        var ink=Color(.041,.388,.618).lerp(Color(.262,1.,.889),float(j)/(N-1))
        for i in N:strip.set_pixel(i,j,(ink*(float(i)/(N-1))).linear_to_srgb())
    var buffer=strip.save_png_to_buffer()
    while binary.size()%4:binary.append(0)
    lamps=views.size()
    views.append({"buffer":0,"byteOffset":binary.size(),"byteLength":buffer.size()})
    binary.append_array(buffer)
    for i in points.size():points[i]=(points[i]*(N-1)+Vector2.ONE*.5)/N
    return array(points.to_byte_array(),points.size(),"VEC2",FLOAT,RGB)

static func vec(v:Vector3)->Array:
    return [v.x,v.y,v.z]
static func quat(q:Quaternion)->Array:
    return [q.x,q.y,q.z,q.w]

func array(bytes:PackedByteArray,count:int,type:String,raw:int,target=0,normalized=false,bounds=[])->int:
    while binary.size()%4:binary.append(0)
    var view={"buffer":0,"byteOffset":binary.size(),"byteLength":bytes.size()}
    if target:view.target=target
    var attr={"bufferView":views.size(),"componentType":raw,"count":count,"type":type}
    if normalized:attr.normalized=true
    if bounds:
        attr.min=bounds[0]
        attr.max=bounds[1]
    views.append(view)
    binary.append_array(bytes)
    access.append(attr)
    return access.size()-1

func motion(node:int,track:Dictionary,name:String,keys:int,clip:Dictionary):
    var size=4 if name=="rotation" else 3
    var data:PackedFloat32Array=track[name]
    var same=true
    for i in range(size,data.size()):
        if absf(data[i]-data[i%size])>.0000005:
            same=false
            break
    if same:
        for j in size:
            if absf(data[j]-nodes[node][name][j])>.0000005:
                same=false
                break
    if same:return
    var index=array(data.to_byte_array(),rig.FRAMES,"VEC"+str(size),FLOAT)
    clip.channels.append({"sampler":clip.samplers.size(),"target":{"node":node,"path":name}})
    clip.samplers.append({"input":keys,"output":index,"interpolation":"LINEAR"})

func skeleton(title:String,stroke:Rig):
    var bind=PackedFloat32Array()
    var bones=[]
    var clock=array(rig.times.to_byte_array(),rig.FRAMES,"SCALAR",FLOAT,0,false,[[0.],[rig.times[-1]]])
    for i in rig.traces.size():
        var track=rig.traces[i]
        var parent=rig.parents[i]
        var info:Transform3D=track.reference
        var node={"name":track.name,"translation":vec(info.origin),"scale":vec(info.basis.get_scale()),
            "rotation":quat(info.basis.orthonormalized().get_rotation_quaternion().normalized())}
        var id=rig.order[i]
        if id>=0:node.extras={"pivot":id,"length":rig.table[id].span}
        nodes.append(node)
        bones.append(i)
        if parent>=0:
            if not nodes[parent].has("children"):nodes[parent].children=[]
            nodes[parent].children.append(i)
        var basis:Transform3D=rig.native[i]
        if id==-1:basis=rig.native[parent]
        var inv=basis.affine_inverse()
        for v in [inv.basis.x,inv.basis.y,inv.basis.z,inv.origin]:
            bind.append(v.x)
            bind.append(v.y)
            bind.append(v.z)
            bind.append(.0)
        bind[-1]=1.
        for key in ["rotation","translation","scale"]:
            motion(i,track,key,clock,take)
            motion(i,stroke.traces[i],key,clock,swim)
    var matrices=array(bind.to_byte_array(),bones.size(),"MAT4",FLOAT)
    skin={"name":title+" • anatomy","inverseBindMatrices":matrices,"joints":bones,"skeleton":0}
    nodes.append({"name":title,"mesh":0,"skin":0})

func surface(s,paint:Image,hide_atlas:Image,tile:Image)->bool:
    var low:Vector3=s.verts[0]
    var high=low
    var n=s.verts.size()
    var swatch=Tint.new()
    swatch.setup(s.r,paint,hide_atlas,tile)
    var ids=PackedByteArray()
    var colors=PackedByteArray()
    var amount=PackedByteArray()
    var uv=PackedVector2Array()
    var types=PackedFloat32Array()
    var charge=s.g.get("markings",{}).get("glow",.0)
    var lights=PackedVector2Array()
    if charge>0.:lights.resize(n)
    var normals=s.normals.duplicate()
    var buckets=[]
    # Split by organ, without changing vertex IDs, to keep eyes glossy
    # and the softer coat matte in a general purpose renderer.
    var names=["Hide","Guard hair","Scale and keratin","Cornea","Horn","Mouth"]
    var rough=[.66,.796,.529,.139,.56,.447]
    for i in names.size():buckets.append(PackedInt32Array())
    ids.resize(n*8)
    colors.resize(n*4)
    amount.resize(n*8)
    uv.resize(n)
    types.resize(n)
    for i in n:
        var q=4*i
        var p:Vector3=s.verts[i]
        low=low.min(p)
        high=high.max(p)
        var normal:Vector3=normals[i]
        if normal.length_squared()<.0000001:normal=Vector3.UP
        if not p.is_finite() or not normal.is_finite():
            error="Invalid surface"
            return false
        normals[i]=normal.normalized()
        var layer=s.rest[q+3]
        var at=Vector4(s.atlas[q],s.atlas[q+1],s.atlas[q+2],s.atlas[q+3])
        var radial=atan2(at.y,at.z)/TAU+.5
        if charge>0.:lights[i]=swatch.radiance(p,layer)
        var c=swatch.pigment(s.colors[i],p,layer,at)
        colors[q]=roundi(clampf(c.r,.0,1.)*255.)
        colors[q+1]=roundi(clampf(c.g,.0,1.)*255.)
        colors[q+2]=roundi(clampf(c.b,.0,1.)*255.)
        colors[q+3]=255
        if layer>.5 and layer<7.5:
            var patch=Rect2(0,0,2048,768) if layer<1.5 else Rect2((roundi(layer)-2)*340,768,340,496)
            uv[i]=(patch.position+Vector2(.6,.6)+(patch.size-Vector2(1.2,1.2))*Vector2(at.x,radial))/Vector2(2048,1264)
        else:uv[i]=Vector2(.5+.5*sin(.484*p.z),.5+.5*sin(.837*p.y+.051*p.x))
        types[i]=3 if layer< -7.5 else 4 if layer< -6.5 else 5 if layer<-.5 else 2 if layer<.5 else (1 if s.g.coatType=="fur" else 2 if s.g.coatType in ["slick","scales"] else 0)
        var one=s.bones[q]
        var two=s.bones[q+1]
        var k=clampi(roundi(s.weights[q+1]*65535.),0,65535)
        if one==two:k=0
        if (k<65535 and one not in rig.keys) or (k>0 and two not in rig.keys):
            error="A weighted joint is missing"
            return false
        if k>=65535:
            one=two
            k=0
        ids.encode_u16(q*2,rig.keys[one])
        if k:ids.encode_u16(q*2+2,rig.keys[two])
        amount.encode_u16(q*2,65535-k)
        amount.encode_u16(q*2+2,k)
    var attr={"POSITION":array(s.verts.to_byte_array(),n,"VEC3",FLOAT,RGB,false,[vec(low),vec(high)]),
        "NORMAL":array(normals.to_byte_array(),n,"VEC3",FLOAT,RGB),
        "COLOR_0":array(colors,n,"VEC4",UBYTE,RGB,true),
        "TEXCOORD_0":array(uv.to_byte_array(),n,"VEC2",FLOAT,RGB),
        "JOINTS_0":array(ids,n,"VEC4",USHORT,RGB),
        "WEIGHTS_0":array(amount,n,"VEC4",USHORT,RGB,true)}
    if charge>0.:attr.TEXCOORD_1=radiance_uv(lights)
    for i in range(0,s.indices.size(),3):
        var a=s.indices[i]
        var b=s.indices[i+1]
        var d=s.indices[i+2]
        # An old line pattern is collapsed in the game shader.
        if s.rest[4*a+3]<-7.5 and s.atlas[4*a+2]>4.5:continue
        if a==b or b==d or a==d:continue
        var slot=int(types[a])
        buckets[slot].append(a)
        buckets[slot].append(d)
        buckets[slot].append(b)
        total_faces+=1
    total_vertices=n
    for i in buckets.size():
        var triangles=buckets[i]
        if triangles.is_empty():continue
        var index=array(triangles.to_byte_array(),triangles.size(),"SCALAR",UINT,INDICES)
        var mat={"name":names[i],"doubleSided":true,"pbrMetallicRoughness":{"metallicFactor":.0,"roughnessFactor":rough[i]}}
        if charge>0. and i<=2:
            mat.emissiveTexture={"index":0,"texCoord":1}
            mat.emissiveFactor=[charge,charge,charge]
        primitive.append({"attributes":attr,"indices":index,"material":materials.size()})
        materials.append(mat)
    return not primitive.is_empty()

func write(path:String,title:String,g:Dictionary,paint:Image=null,hide_atlas:Image=null,tile:Image=null,detector:Callable=Callable())->bool:
    var sculpt=Sculpt.new()
    var model=sculpt.run(g,0,false,true)
    if not model or not rig.trace(model,detector):
        error="The skeleton could not be reconstructed"
        return false
    var stroke=Rig.new()
    if not stroke.trace(model,detector,true) or stroke.order!=rig.order or stroke.parents!=rig.parents:
        error="The swim joints did not match the field skeleton"
        return false
    skeleton(title,stroke)
    if not surface(sculpt,paint,hide_atlas,tile):return false
    var root={"asset":{"version":"2.0","generator":"Bloomwild 1.10"},"scene":0,
        "scenes":[{"name":title,"nodes":[0,nodes.size()-1]}],"nodes":nodes,"skins":[skin],
        "meshes":[{"name":title+" • creature","primitives":primitive}],"animations":[take,swim],
        "accessors":access,"materials":materials,"buffers":[{"byteLength":binary.size()}],"bufferViews":views,
        "extras":{"Bloomwild":{"version":1,"model":g,"name":title}}}
    if lamps>=0:
        root.images=[{"name":"Coldlight","bufferView":lamps,"mimeType":"image/png"}]
        root.samplers=[{"magFilter":9729,"minFilter":9729,"wrapS":33071,"wrapT":33071}]
        root.textures=[{"sampler":0,"source":0}]
    var meta=JSON.stringify(root,"",false,true).to_utf8_buffer()
    while meta.size()%4:meta.append(32)
    while binary.size()%4:binary.append(0)
    var size=28+meta.size()+binary.size()
    var temp=path+".tmp-"+str(Time.get_ticks_usec())
    var fd=FileAccess.open(temp,FileAccess.WRITE)
    if not fd:
        error="Could not create the file"
        return false
    fd.store_32(0x46546C67)
    fd.store_32(2)
    fd.store_32(size)
    fd.store_32(meta.size())
    fd.store_32(JSON_BLOCK)
    fd.store_buffer(meta)
    fd.store_32(binary.size())
    fd.store_32(BINARY_BLOCK)
    fd.store_buffer(binary)
    fd.flush()
    var complete=fd.get_error()==OK and fd.get_position()==size
    fd.close()
    if complete and DirAccess.rename_absolute(temp,path)==OK:return true
    DirAccess.remove_absolute(temp)
    error="Could not finish the file"
    return false

