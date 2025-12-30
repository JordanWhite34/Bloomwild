"""Render all mount thumbnails from Anatomy.blend in Cycles.
blender -b Anatomy.blend --python render_details.py
"""
import bpy, math
from pathlib import Path
from mathutils import Vector, Matrix
sc=bpy.context.scene
output=Path(__file__).parent.parent/'Godot'/'assets'/'plates'
sc.render.engine='CYCLES'
sc.render.film_transparent=True
sc.render.image_settings.file_format='WEBP'
sc.render.image_settings.color_mode='RGBA'
sc.render.image_settings.quality=97
sc.cycles.samples=29
sc.cycles.use_denoising=False
sc.render.resolution_x=sc.render.resolution_y=192
sc.render.resolution_percentage=100
sc.view_settings.exposure=.63
cam=sc.camera
cam.data.type='ORTHO'
out=Vector((4,-6,1.75))
cam.location=out
cam.rotation_euler=(-out).to_track_quat('-Z','Y').to_euler()
for o in sc.objects:
    if o.type=='MESH':o.hide_render=True
for o in sc.objects:
    code=o.get('export_key','')
    if not code.startswith('detail_'):continue
    o.hide_render=False
    o.location=Vector((0.,0.,0.))
    bpy.context.view_layer.update()
    projected=[cam.matrix_world.inverted()@o.matrix_world@v.co for v in o.data.vertices]
    a=[min(v[i] for v in projected) for i in range(3)]
    b=[max(v[i] for v in projected) for i in range(3)]
    target=Vector([.5*(a[i]+b[i]) for i in range(3)])
    o.location=-(cam.matrix_world@target)
    cam.data.ortho_scale=max(b[0]-a[0],b[1]-a[1])*1.107
    sc.render.filepath=str(output/(code.replace('_','-')+'.webp'))
    bpy.ops.render.render(write_still=True)
    o.hide_render=True

