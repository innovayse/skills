"""Start scene: subject, material, camera, three lights, ground, preview render, .blend.

Run: blender-run.py --factory-startup scene-template.py -- OUTPUT_FOLDER
It empties the scene in memory, so never give it the person's file. It refuses to replace files.
"""
import math
import os
import re
import sys

import bpy
from mathutils import Vector

# Settings
NAME = "scene"
SUBJECT = "monkey"            # monkey, cube, sphere, torus
COLOR = (0.80, 0.25, 0.03, 1.0)  # linear RGBA, not sRGB
ROUGHNESS = 0.4
METALLIC = 0.0
GROUND_COLOR = (0.35, 0.35, 0.35, 1.0)
WORLD_COLOR = (0.05, 0.05, 0.06, 1.0)
WIDTH, HEIGHT = 1920, 1080
PREVIEW = True                # True: small and fast; False: full size
ENGINE = "CYCLES"             # or "EEVEE" (needs a graphics device)
CAMERA_DIRECTION = (1.0, -1.4, 0.7)
LENS = 70.0
TURNTABLE_FRAMES = 0          # more than 0 adds one full turn of the subject


def output_folder():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = os.path.abspath(args[0] if args else ".")
    os.makedirs(folder, exist_ok=True)
    return folder


def new_path(folder, suffix):
    path = os.path.join(folder, NAME + suffix)
    if os.path.exists(path):
        raise FileExistsError(path + " exists; change NAME")
    return path


def node_of(tree, kind):
    """Find a node by type: names change with the interface language."""
    return next(node for node in tree.nodes if node.type == kind)


def set_input(node, names, value):
    """Set the first socket that exists; several sockets were renamed in 4.0."""
    for name in names:
        socket = node.inputs.get(name)
        if socket is not None:
            socket.default_value = value
            return
    print("no socket among", names)


def material(name, color, roughness, metallic=0.0):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = node_of(mat.node_tree, "BSDF_PRINCIPLED")
    set_input(bsdf, ("Base Color",), color)
    set_input(bsdf, ("Roughness",), roughness)
    set_input(bsdf, ("Metallic",), metallic)
    set_input(bsdf, ("Specular IOR Level", "Specular"), 0.5)
    return mat


def pick_engine(scene, wanted):
    """Read the engines this version offers; EEVEE's identifier differs between versions."""
    prop = bpy.types.RenderSettings.bl_rna.properties["engine"]
    engines = [item.identifier for item in prop.enum_items]
    try:
        scene.render.engine = "?"  # the error text lists engines that enum_items leaves out
    except TypeError as error:
        engines += re.findall(r"'([A-Z0-9_]+)'", str(error))
    match = [engine for engine in engines if wanted in engine]
    if not match:
        raise RuntimeError("no engine like %s in %s" % (wanted, engines))
    scene.render.engine = match[0]


def aim(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_object(scene, name, data, location, target):
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = location
    aim(obj, target)
    return obj


def fcurves(obj):
    """Curves of an object's action, with or without slots."""
    data = obj.animation_data
    action = data.action
    if getattr(data, "action_slot", None) is not None:
        for layer in action.layers:
            for strip in layer.strips:
                bag = strip.channelbag(data.action_slot)
                if bag:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


def main():
    folder = output_folder()
    png = new_path(folder, "-preview.png" if PREVIEW else ".png")
    blend = new_path(folder, ".blend")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    add = {"monkey": bpy.ops.mesh.primitive_monkey_add,
           "cube": bpy.ops.mesh.primitive_cube_add,
           "sphere": bpy.ops.mesh.primitive_uv_sphere_add,
           "torus": bpy.ops.mesh.primitive_torus_add}[SUBJECT]
    add()
    subject = bpy.context.active_object
    subject.name = "subject"
    if SUBJECT != "cube":
        for polygon in subject.data.polygons:
            polygon.use_smooth = True
    subject.data.materials.append(material("subject", COLOR, ROUGHNESS, METALLIC))

    bpy.context.view_layer.update()
    corners = [subject.matrix_world @ Vector(c) for c in subject.bound_box]
    center = sum(corners, Vector()) / 8
    radius = max((c - center).length for c in corners)

    bpy.ops.mesh.primitive_plane_add(size=radius * 40,
                                     location=(center.x, center.y, min(c.z for c in corners)))
    ground = bpy.context.active_object
    ground.name = "ground"
    ground.data.materials.append(material("ground", GROUND_COLOR, 0.8))

    lens = bpy.data.cameras.new("camera")
    lens.lens = LENS
    half = math.atan(math.tan(lens.angle / 2) * min(WIDTH, HEIGHT) / max(WIDTH, HEIGHT))
    distance = radius / math.sin(half) * 1.1
    place = center + Vector(CAMERA_DIRECTION).normalized() * distance
    scene.camera = add_object(scene, "camera", lens, place, center)

    # name, direction, power for a subject of radius 1, size
    for name, direction, power, size in (("key", (-0.6, -1.0, 1.0), 400, 2.0),
                                         ("fill", (1.2, -0.6, 0.3), 120, 4.0),
                                         ("rim", (0.3, 1.0, 0.9), 300, 1.0)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = power * radius ** 2
        light.size = size * radius
        add_object(scene, name, light,
                   center + Vector(direction).normalized() * radius * 4, center)

    world = bpy.data.worlds.new("world")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    set_input(node_of(world.node_tree, "BACKGROUND"), ("Color",), WORLD_COLOR)

    if TURNTABLE_FRAMES > 0:
        scene.frame_start, scene.frame_end = 1, TURNTABLE_FRAMES
        for frame, angle in ((1, 0.0), (TURNTABLE_FRAMES + 1, math.tau)):
            subject.rotation_euler.z = angle
            subject.keyframe_insert("rotation_euler", index=2, frame=frame)
        for curve in fcurves(subject):
            for point in curve.keyframe_points:
                point.interpolation = "LINEAR"
        scene.frame_set(1)

    pick_engine(scene, ENGINE)
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 24 if PREVIEW else 256
        scene.cycles.use_denoising = True
    elif hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16 if PREVIEW else 64
    scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
    scene.render.resolution_percentage = 33 if PREVIEW else 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = png
    bpy.ops.render.render(write_still=True)
    print("WROTE " + png)

    bpy.ops.wm.save_as_mainfile(filepath=blend, copy=True)
    print("WROTE " + blend)


main()
