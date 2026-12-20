"""Run inside Blender with trungduyng's Anime Grass V2a demo open."""
from pathlib import Path
from struct import pack

import bpy
import numpy as np

out = Path(__file__).resolve().parents[2] / "game" / "stone"
data = bpy.data
piece = data.objects["GRASSPIECE"].data
ground = data.objects["ground"]
scatter, flowers = ground.modifiers
flowers.show_viewport = False

# Six curved blades and their offset reverse faces. Keep the custom loop
# normals of the fronts. Godot renders both sides of each face.
assert len(piece.vertices) == 72 and len(piece.polygons) == 36
normals = {}
for loop in piece.loops:
    normals.setdefault(loop.vertex_index, piece.corner_normals[loop.index].vector)
points = []
for i in range(0, 36, 6):
    assert [tuple(p.vertices) for p in piece.polygons[i // 2:i // 2 + 3]] == [
        tuple(i + j for j in face) for face in ((3, 4, 1), (0, 5, 2), (2, 5, 4, 3))
    ]
    for vertex in piece.vertices[i:i + 6]:
        x, y, z = vertex.co
        nx, ny, nz = normals[vertex.index]
        points.append(pack("<6f", x, z, -y, nx, nz, -ny))

# Evaluate the demo's actual scatter on a fully covered, level patch. Wind,
# terrain alignment and the distribution mask are applied in game space.
tile = data.meshes.new("Scatter patch")
w = 0.06
tile.from_pydata([(-w,-w,0), (w,-w,0), (w,w,0), (-w,w,0)], [], [(0,1,2,3)])
mask = tile.color_attributes.new("grass", "FLOAT_COLOR", "POINT")
for v in mask.data:
    v.color = (1, 1, 1, 1)
ground.data = tile
inputs = scatter.properties.inputs
inputs.Socket_48.value = 0.0  # Wind Strength
for seed in range(5):
    inputs.Socket_4.value = seed
    ground.update_tag()
    graph = bpy.context.evaluated_depsgraph_get()
    matrices = [i.matrix_world.copy() for i in graph.object_instances
                if i.is_instance and i.object.name == "GRASSPIECE"]
    assert len(matrices) >= 14
    for m in matrices[:14]:
        points.append(pack("<4f", m[0][3], -m[1][3], m[0][0], m[1][0]))

# Sample both wind noise nodes in their native noise coordinates. Overlap
# opposite edges for seamless advection. The shader supplies scale and time.
size, pad = 512, 64
side = size + pad
y, x = np.mgrid[:side, :side] * (16.0 / size)
grid = data.meshes.new("Wind samples")
grid.from_pydata(np.column_stack((x.ravel(), y.ravel(), np.zeros(x.size))), [], [])
ground.data = grid
tree = scatter.node_group
nodes, links = tree.nodes, tree.links
geo = nodes["Group Input"].outputs["Mesh"]
position = nodes["Position.001"].outputs["Position"]
for name, channel in [("Noise Texture.001", "wave"), ("Noise Texture.002", "ripple")]:
    noise = nodes[name]
    noise.inputs["Scale"].default_value = 1.0
    links.new(position, noise.inputs["Vector"])
    store = nodes.new("GeometryNodeStoreNamedAttribute")
    store.data_type = "FLOAT"
    store.domain = "POINT"
    store.inputs["Name"].default_value = channel
    links.new(geo, store.inputs["Geometry"])
    links.new(noise.outputs[0], store.inputs["Value"])
    geo = store.outputs["Geometry"]
links.new(geo, nodes["Group Output"].inputs[0])
ground.update_tag()
evaluated = ground.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
pixels = np.ones((size, size, 4), dtype=np.float32)
t = np.linspace(0, 1, pad, dtype=np.float32)
weight = t*t*(3-2*t)
for index, channel in enumerate(("wave", "ripple")):
    field = np.empty(side*side, dtype=np.float32)
    evaluated.attributes[channel].data.foreach_get("value", field)
    field = field.reshape(side, side)
    for plane in (field, field.T):
        plane[:, :pad] = plane[:, :pad]*weight + plane[:, size:]*(1-weight)
    # Heterogeneous terrain noise is signed, even with Normalize enabled.
    pixels[:, :, index] = 0.5 + 0.5*field[:size, :size]
image = data.images.new("Meadow wind", width=size, height=size, is_data=True)
image.pixels.foreach_set(pixels[::-1].copy().ravel())
image.file_format = "PNG"
image.filepath_raw = str(out / "meadow_wind.png")
image.save()
normal = data.images["grass_normal.png"]
assert normal.colorspace_settings.name == "Non-Color"
(out / "meadow.bin").write_bytes(b"".join(points))
(out / "meadow.png").write_bytes(normal.packed_file.data)
