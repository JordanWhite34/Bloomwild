"""Make or verify Chert.blend from the shipped Physika motion cache.
blender -b --factory-startup --python-exit-code 1 -P Blender/chert_studio.py
blender -b Blender/Chert.blend --python-exit-code 1 -P Blender/chert_studio.py -- verify
"""
import bpy
import math
import numpy as np
import sys

from pathlib import Path
from mathutils import Quaternion, Vector
from struct import unpack


BASE = Path(__file__).resolve().parent
DATA = BASE.parent/"Godot/art/chert.dat"
NAMES = ["Talus", "Gravel", "Silt"]
ROWS = [0, -5.67, 5.67]
FPS = 40


def up(p):
    return p[:, [0, 2, 1]] * (1., -1., 1.)


def geo(stream):
    n, = unpack("<I", stream.read(4))
    def f(k):
        return np.frombuffer(stream.read(k*n*4), "<f4").reshape(-1, k)
    v, normal, a, b = f(3), f(3), f(2), f(2)
    return up(v), up(normal), up(np.c_[a, b[:, 0]]), b[:, 1]


def read():
    with DATA.open("rb") as stream:
        tag, batch, pieces, rate, ticks, height = unpack("<4s4If", stream.read(24))
        assert (tag, batch, pieces, rate, ticks) == (b"BWC2", 3, 16, 40, 97)
        parent = geo(stream)
        shots = []
        for i in range(batch):
            rattle = unpack("<II", stream.read(8))
            bits = []
            for j in range(pieces):
                surfaces = geo(stream)
                curve = np.frombuffer(stream.read(ticks*32), "<f4").reshape(ticks, 8)
                xyz = up(curve[:, :3])
                xyz[:, 0] += ROWS[i]
                rot = np.c_[curve[:, 6], up(curve[:, 3:6])]
                bits.append((surfaces, xyz, rot))
            shots.append((rattle, bits))
        assert not stream.read()
    return parent, shots


def hue(name, tint, roughness=.41):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*tint, 1)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    link = m.node_tree.links.new
    stone = nodes.get("Principled BSDF")
    stone.inputs["Base Color"].default_value = (*tint, 1.)
    stone.inputs["Roughness"].default_value = roughness
    stone.location = (210, 40)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-460, 60)
    noise.inputs["Scale"].default_value = 16.
    noise.inputs["Detail"].default_value = 6.
    noise.inputs["Roughness"].default_value = .625
    source = nodes.new("ShaderNodeAttribute")
    source.location = (-710, 60)
    source.attribute_name = "Chert"
    link(source.outputs["Vector"], noise.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.location = (-190, 190)
    for stop, k, tone in zip(ramp.color_ramp.elements, (.31, .698), (.527, 1.483)):
        stop.position = k
        stop.color = tuple(c*tone for c in tint)+(1.,)
    link(noise.outputs["Fac"], ramp.inputs["Fac"])
    link(ramp.outputs["Color"], stone.inputs["Base Color"])
    relief = nodes.new("ShaderNodeBump")
    relief.location = (-146, -149)
    relief.inputs["Distance"].default_value = .013
    relief.inputs["Strength"].default_value = .257
    link(noise.outputs["Fac"], relief.inputs["Height"])
    link(relief.outputs["Normal"], stone.inputs["Normal"])
    return m


def gem(name, data, collection, mats):
    v, normals, p, exposed = data
    indices = np.arange(len(v)).reshape(-1, 3)[:, [0, 2, 1]]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(v.tolist(), [], indices.tolist())
    mesh.update()
    for m in mats:
        mesh.materials.append(m)
    # The local chert values coincide across every fracture plane.
    atlas = mesh.attributes.new("Chert", "FLOAT_VECTOR", "POINT")
    atlas.data.foreach_set("vector", np.asarray(p, dtype="f4").ravel())
    for j, poly in enumerate(mesh.polygons):
        poly.material_index = int(exposed[3*j]>.5)
        poly.use_smooth = True
    mesh.normals_split_custom_set_from_vertices(normals.tolist())
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def studio():
    original, shots = read()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    stage = bpy.context.scene
    stage.name = "Chert • Longwater"
    stage.render.fps = FPS
    stage.frame_end = len(shots[0][1][0][1])
    stage.unit_settings.system = "METRIC"
    stage.world = bpy.data.worlds.new("Rain in the highlands")
    stage.world.color = (.101, .127, .146)
    stage.render.engine = "CYCLES"
    stage.cycles.samples = 16
    stage.render.resolution_x, stage.render.resolution_y = 1440, 900
    stage.render.resolution_percentage = 100
    stage.view_settings.look = "AgX - Medium High Contrast"
    patina = hue("River rind", (.126, .109, .081))
    fresh = hue("New fault", (.231, .171, .113), .283)
    wet = [hue("Wet rind", (.064, .061, .058), .247), hue("Wet seam", (.143, .114, .095), .227)]
    reference = bpy.data.collections.new("Whole cobble")
    stage.collection.children.link(reference)
    ref = gem("Profile", original, reference, (patina, fresh))
    ref.location = (0., 0., .646)
    reference.hide_viewport = True
    reference.hide_render = True
    for i, (rattle, bits) in enumerate(shots):
        name = NAMES[i]
        group = bpy.data.collections.new(name)
        stage.collection.children.link(group)
        for j, (surface, xyz, rot) in enumerate(bits):
            obj = gem(f"{name} {j:02d}", surface, group, wet if i==2 else (patina, fresh))
            obj.rotation_mode = "QUATERNION"
            obj["Impact sound"] = bool(j==rattle[1])
            for k, (point, q) in enumerate(zip(xyz, rot), 1):
                obj.location = point
                obj.rotation_quaternion = Quaternion(q).normalized()
                obj.keyframe_insert(data_path="location", frame=k)
                obj.keyframe_insert(data_path="rotation_quaternion", frame=k)
            for channel in obj.animation_data.action.fcurves:
                for key in channel.keyframe_points:
                    key.interpolation = "LINEAR"
        stage.timeline_markers.new(name+" • bounce", frame=rattle[0]+1)
    stage.timeline_markers.new("Impact", frame=2)
    stage.timeline_markers.new("Settled", frame=88)
    bpy.ops.mesh.primitive_plane_add(size=120, location=(0., 0., -.004))
    ground = bpy.context.object
    ground.name = "Reference floor"
    ground.data.materials.append(hue("Slate ground", (.083, .094, .097), .754))
    for point, energy, size, color in [((-3., -3., 6.), 1254., 5., (1., .88, .704)),
                                       ((3., 4., 2.), 742., 3., (.751, .847, 1.)),
                                       ((-2.4, 3.5, 4.1), 804., 2.1, (1., .97, .84))]:
        bpy.ops.object.light_add(type="AREA", location=point)
        lamp = bpy.context.object
        lamp.rotation_euler = (Vector((0., .55, .0))-lamp.location).to_track_quat("-Z", "Y").to_euler()
        lamp.data.energy, lamp.data.size, lamp.data.color = energy, size, color
        lamp.hide_set(True)
    for n, x in enumerate(ROWS):
        bpy.ops.object.camera_add(location=(x+2.02, -5.87, 1.817))
        cam = bpy.context.object
        cam.name = NAMES[n]+" • impact"
        cam.rotation_euler = (Vector((x, .521, .361))-cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = 53.
        cam.data.clip_start = .023
        if n==0:stage.camera = cam
        cam.hide_set(True)
    stage.frame_set(10)
    for workspace in bpy.data.screens:
        for area in workspace.areas:
            if area.type!="VIEW_3D":
                continue
            v = area.spaces.active
            v.region_3d.view_perspective = 'CAMERA'
            v.overlay.show_overlays = False
            v.shading.color_type = 'MATERIAL'
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = bpy.data.objects["Talus 00"]
    stage["Dynamics"] = "Physika 0.4.2 • 40 Hz • 17.47 m/s²"
    stage["Directions"] = "Camera view shows Talus. Set the Gravel or Silt camera active to preview each variation. Whole cobble is a hidden reference. All fragments use linear keys."
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/"Chert.blend"), compress=True)


def verify():
    _, takes = read()
    error = 0.
    samples = 0
    for frame in range(1, 98):
        bpy.context.scene.frame_set(frame)
        for n, (_, bits) in enumerate(takes):
            for j, (mesh, positions, rotations) in enumerate(bits):
                obj = bpy.data.objects[f"{NAMES[n]} {j:02d}"]
                assert len(obj.data.vertices) == len(mesh[0])
                m = obj.matrix_world
                diff = (m.translation - Vector(positions[frame-1])).length
                det = abs(1.-abs(m.to_quaternion().dot(Quaternion(rotations[frame-1]))))
                error = max(error, diff, det)
                samples += 1
    print("Chert", samples, "transforms • maximum drift", error)
    assert samples == 4656 and error < .00001


if __name__ == "__main__":
    if "verify" in sys.argv:
        verify()
    else:
        studio()

