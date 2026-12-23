# bpy calls by task

Blender's Python changes between versions. Read the version from the runner's JSON, and when a call fails list what exists (`dir(bpy.ops.wm)`, `obj.bl_rna.properties.keys()`, `bpy.ops.wm.stl_export.get_rna_type().properties.keys()`) instead of guessing again.

## Look before editing

```python
import bpy
for o in bpy.context.scene.objects:
    print(o.name, o.type, tuple(o.location), tuple(o.dimensions),
          [m.type for m in o.modifiers], [s.name for s in o.material_slots])
r = bpy.context.scene.render
print(r.engine, r.resolution_x, r.resolution_y, bpy.context.scene.camera)
```

## Modelling and modifiers
- Primitives: `bpy.ops.mesh.primitive_cube_add(size=2, location=(0, 0, 0))`, also `_uv_sphere_`, `_ico_sphere_`, `_cylinder_`, `_cone_`, `_torus_`, `_plane_`, `_monkey_`. The new object is `bpy.context.active_object`.
- Exact shape: `mesh = bpy.data.meshes.new("m"); mesh.from_pydata(vertices, edges, faces); mesh.update()`, then `bpy.data.objects.new("o", mesh)` and `bpy.context.collection.objects.link(obj)`. Edit operations: the `bmesh` module.
- Modifiers: `m = obj.modifiers.new("bevel", "BEVEL")`; `BEVEL` has `width`, `segments`; `SUBSURF` `levels`, `render_levels`; `SOLIDIFY` `thickness`; `ARRAY` `count`, `relative_offset_displace` (in 5.x this is the legacy array; one added by hand may show as type `NODES`); `MIRROR` `use_axis`; `BOOLEAN` `operation`, `object`.
- Apply: `bpy.context.view_layer.objects.active = obj`, then `bpy.ops.object.modifier_apply(modifier=m.name)`.
- After moving things, `bpy.context.view_layer.update()` before reading `matrix_world`.

## Materials
- `mat = bpy.data.materials.new("m")`; the shader is `next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")` (set `mat.use_nodes = True` first if `node_tree` is `None`).
- Inputs `Base Color`, `Roughness`, `Metallic`, `Alpha`, `IOR`. From 4.0: `Specular IOR Level`, `Transmission Weight`, `Coat Weight`, `Sheen Weight`, `Subsurface Weight`, `Emission Color`, `Emission Strength`.
- Image texture: `t = nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(path)`, then `mat.node_tree.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])`.
- Colors on sockets are linear: convert each sRGB channel `c` (0-1) with `c/12.92 if c <= 0.04045 else ((c+0.055)/1.055)**2.4`.

## Text

```python
curve = bpy.data.curves.new("title", "FONT")
curve.body = "Բարև, Привет"
curve.font = bpy.data.fonts.load("/full/path/to/font.ttf")
curve.align_x, curve.align_y = "CENTER", "CENTER"
curve.size, curve.extrude, curve.bevel_depth = 1.0, 0.1, 0.01
obj = bpy.data.objects.new("title", curve)
bpy.context.collection.objects.link(obj)
obj.rotation_euler.x = 1.5708  # stand it up, facing -Y
```

- Armenian and Russian: always load a font file that has the letters; do not rely on the built-in font. Find one with `fc-list :lang=hy file` (Linux), in `/System/Library/Fonts` (macOS, for example `Supplemental/Mshtakan.ttc` for Armenian) or `C:\Windows\Fonts` (Windows, for example `sylfaen.ttf`). Check the render: missing letters show as boxes or nothing.
- `bpy.data.fonts.load` needs the file at render time; `bpy.ops.file.pack_all()` puts it inside the .blend (check the font's license before sharing).

## Lights and camera
- `light = bpy.data.lights.new("l", "AREA")` (`POINT`, `SUN`, `SPOT`); `light.energy` (watts; `SUN` is W/m2, so a few units), `light.color`, `light.size` for area.
- Camera: `cam = bpy.data.cameras.new("c")`; `cam.lens`, `cam.type = "ORTHO"` with `cam.ortho_scale`, `cam.dof.use_dof`, `cam.dof.focus_object`, `cam.dof.aperture_fstop`. Set `scene.camera`.
- Aim: `obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()`, or a `TRACK_TO` constraint.

## Animation
- `scene.frame_start`, `scene.frame_end`, `scene.render.fps`; `obj.keyframe_insert("location", frame=1)` after setting the value.
- Curves: before 4.4 `action.fcurves`; from 4.4 actions have slots and curves sit in `action.layers[].strips[].channelbag(slot).fcurves`; 5.0 removed `action.fcurves` (the helper in the template handles both).

## Import and export

| Format | Import | Export |
|---|---|---|
| glTF/GLB | `bpy.ops.import_scene.gltf(filepath=p)` | `bpy.ops.export_scene.gltf(filepath=p, export_format="GLB", use_selection=False)` |
| FBX | `bpy.ops.import_scene.fbx(filepath=p)` | `bpy.ops.export_scene.fbx(filepath=p, use_selection=False)` |
| OBJ | `bpy.ops.wm.obj_import(filepath=p)` | `bpy.ops.wm.obj_export(filepath=p, export_selected_objects=False)` |
| STL (4.1+) | `bpy.ops.wm.stl_import(filepath=p)` | `bpy.ops.wm.stl_export(filepath=p, export_selected_objects=False)` |
| STL (older) | `bpy.ops.import_mesh.stl(filepath=p)` | `bpy.ops.export_mesh.stl(filepath=p, use_selection=False)` |
| USD | `bpy.ops.wm.usd_import(filepath=p)` | `bpy.ops.wm.usd_export(filepath=p, selected_objects_only=False)` |

- Exporters replace an existing file without asking: check `os.path.exists(p)` first.
- After an import, compare `obj.dimensions`: units differ between programs. STL has no units (printing tools read millimetres).
- From another .blend: `with bpy.data.libraries.load(p, link=False) as (src, dst): dst.objects = src.objects`, then link each object to a collection.

## Rendering
- Still: `scene.render.filepath = p; bpy.ops.render.render(write_still=True)`. Transparent background: `scene.render.film_transparent = True` with PNG `color_mode = "RGBA"`.
- Animation: render PNG frames (`filepath = "/dir/frame_"`, `bpy.ops.render.render(animation=True)`), so a stop loses only one frame and `frame_start` can resume it.
- Video from Blender: `image_settings.file_format = "FFMPEG"` (5.0+ needs `image_settings.media_type = "VIDEO"` first, and `"IMAGE"` again before a PNG), `scene.render.ffmpeg.format = "MPEG4"`, `scene.render.ffmpeg.codec = "H264"`.
- Cycles on the graphics card (check that it worked in the log):

```python
p = bpy.context.preferences.addons["cycles"].preferences
p.compute_device_type = "METAL"  # or "OPTIX", "CUDA", "HIP", "ONEAPI"
getattr(p, "refresh_devices", getattr(p, "get_devices", None))()  # get_devices is deprecated
for d in p.devices: d.use = True
bpy.context.scene.cycles.device = "GPU"
```

## Batch
- One run per file, each on its own `--copy-to` or writing only exports, so one failure stops one file. Print `WROTE <path>` for every output and report the files that failed.
