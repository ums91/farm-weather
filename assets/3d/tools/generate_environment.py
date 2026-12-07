"""Generate the first reusable GLB environment props for the farm.

Requires: python -m pip install trimesh numpy
Scale: 1 Blender-style unit = 1 metre. Each output is an independent GLB.
"""
from pathlib import Path
import math
import numpy as np
import trimesh

ROOT = Path(__file__).resolve().parents[1] / "models"
ROOT.mkdir(parents=True, exist_ok=True)


def material(name, rgb, roughness=0.82):
    return trimesh.visual.material.PBRMaterial(
        name=name, baseColorFactor=[*rgb, 255],
        metallicFactor=0.0, roughnessFactor=roughness
    )


def box(extents, position, color, name):
    mesh = trimesh.creation.box(extents=extents)
    mesh.apply_translation(position)
    mesh.visual.material = material(name, color)
    mesh.metadata["name"] = name
    return mesh


def cylinder(radius, height, position, color, name, sections=24):
    mesh = trimesh.creation.cylinder(radius=radius, height=height, sections=sections)
    mesh.apply_translation(position)
    mesh.visual.material = material(name, color)
    mesh.metadata["name"] = name
    return mesh


def save(name, parts):
    scene = trimesh.Scene()
    for index, mesh in enumerate(parts):
        scene.add_geometry(mesh, node_name=f"{name}_{index}",
                           geom_name=mesh.metadata.get("name", f"part_{index}"))
    scene.export(ROOT / f"{name}.glb")


def terrain():
    nx, ny = 36, 28
    xs, ys = np.linspace(-8, 8, nx), np.linspace(-6, 6, ny)
    vertices = []
    for y in ys:
        for x in xs:
            z = 0.08 * math.sin(x * 0.34) * math.cos(y * 0.42)
            z += 0.035 * math.sin(y * 0.9 + x * 0.2)
            vertices.append([x, y, z])
    faces = []
    for j in range(ny - 1):
        for i in range(nx - 1):
            a = j * nx + i
            faces.extend([[a, a + 1, a + nx + 1], [a, a + nx + 1, a + nx]])
    mesh = trimesh.Trimesh(vertices=vertices, faces=faces, process=True)
    mesh.visual.vertex_colors = np.tile([92, 139, 72, 255], (len(vertices), 1))
    save("terrain_patch", [mesh])


def barn():
    parts = [box((3.2, 2.5, 2.0), (0, 0, 1), (151, 48, 39), "red_siding")]
    for side in (-1, 1):
        roof = box((1.85, 2.85, 0.18), (side * 0.82, 0, 2.18),
                   (65, 54, 48), "roof_panel")
        angle = math.radians(side * 31)
        transform = trimesh.transformations.rotation_matrix(angle, [0, 1, 0],
                                                              point=[side * 0.82, 0, 2.18])
        roof.apply_transform(transform)
        parts.append(roof)
    parts.extend([
        box((1.05, 0.08, 1.35), (0, -1.27, 0.72), (239, 226, 198), "door_left"),
        box((1.05, 0.08, 1.35), (0, -1.27, 0.72), (239, 226, 198), "door_right"),
        box((3.35, 0.12, 0.16), (0, -1.32, 1.96), (239, 226, 198), "front_trim")
    ])
    for x, angle in [(-0.5, 42), (0.5, -42)]:
        brace = box((0.10, 0.06, 1.45), (x, -1.33, 0.72), (151, 48, 39), "door_brace")
        brace.apply_transform(trimesh.transformations.rotation_matrix(
            math.radians(angle), [0, 1, 0], point=[x, -1.33, 0.72]))
        parts.append(brace)
    save("red_barn", parts)


def silo():
    parts = [cylinder(.72, 2.8, (0, 0, 1.4), (163, 171, 164), "galvanized_body", 32)]
    roof = trimesh.creation.cone(.76, .55, sections=32)
    roof.apply_translation([0, 0, 3.07])
    roof.visual.material = material("silo_roof", (91, 103, 99))
    parts.extend([roof, cylinder(.78, .10, (0, 0, 2.82),
                                (117, 128, 121), "silo_rim", 32)])
    for z in np.linspace(.3, 2.5, 10):
        parts.append(box((.06, .08, .07), (.73, -.05, z), (65, 72, 69), "ladder_rung"))
    parts.append(box((.06, .08, 2.35), (.76, -.05, 1.35),
                     (65, 72, 69), "ladder_rail"))
    save("grain_silo", parts)


def tree():
    parts = [cylinder(.22, 1.8, (0, 0, .9), (105, 75, 48), "trunk", 16)]
    clusters = [
        (-.32, 0, 2.0, .85, (59, 105, 52)),
        (.30, .06, 2.12, .90, (72, 124, 57)),
        (0, -.22, 2.55, .82, (83, 137, 63)),
        (0, .22, 2.9, .55, (96, 148, 69))
    ]
    for index, (x, y, z, radius, color) in enumerate(clusters):
        crown = trimesh.creation.icosphere(subdivisions=2, radius=radius)
        crown.apply_translation([x, y, z])
        crown.visual.material = material(f"foliage_{index}", color)
        parts.append(crown)
    save("deciduous_tree", parts)


def fence():
    parts = [box((.16, .16, 1.15), (x, 0, .58), (194, 166, 116), "fence_post")
             for x in (-1.5, 0, 1.5)]
    parts.extend([
        box((3.1, .12, .13), (0, -.02, .42), (215, 190, 139), "lower_rail"),
        box((3.1, .12, .13), (0, -.02, .88), (215, 190, 139), "upper_rail")
    ])
    save("fence_section", parts)


def pond():
    bank = trimesh.creation.annulus(r_min=1.55, r_max=2.05, height=.12, sections=64)
    bank.apply_scale([1.35, .72, 1])
    bank.apply_translation([0, 0, .08])
    bank.visual.material = material("muddy_shore", (116, 104, 69))
    water = trimesh.creation.cylinder(radius=1.58, height=.025, sections=64)
    water.apply_scale([1.35, .72, 1])
    water.apply_translation([0, 0, .14])
    water.visual.material = material("pond_water", (63, 137, 157), .28)
    save("pond", [bank, water])


if __name__ == "__main__":
    terrain()
    barn()
    silo()
    tree()
    fence()
    pond()
    print(f"Generated six independent GLB assets in {ROOT}")
