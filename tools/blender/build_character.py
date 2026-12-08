"""Genera el personaje base low-poly original de CTA: New Origins.

Uso:
  blender --background --python tools/blender/build_character.py -- <salida.glb>

El modelo mira a -Y en Blender (que el exportador glTF convierte a +Z en Godot),
tiene los pies en z=0 y mide ~1,72 m. Los nodos conservan los nombres que usa
`character_viewport.gd` para animar: Torso, HeadPivot, LeftArmPivot,
RightArmPivot, LeftLegPivot, RightLegPivot y accesorios Cap/Bag/Badge/Apron.
"""

import math
import os
import sys

import bpy


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name: str, color: tuple[float, float, float], roughness: float = 0.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_box(name: str, size, loc, material, bevel: float = 0.02, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    obj.data.materials.append(material)
    return obj


def add_cone(name: str, radius_top: float, radius_bottom: float, depth: float,
             loc, material, vertices: int = 10):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices, radius1=radius_top, radius2=radius_bottom,
        depth=depth, location=loc,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def add_sphere(name: str, radius: float, loc, material, scale=(1.0, 1.0, 1.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=16, ring_count=10, radius=radius, location=loc,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def add_empty(name: str, loc):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.08
    obj.location = loc
    bpy.context.scene.collection.objects.link(obj)
    return obj


def parent_keep(child, parent) -> None:
    child.parent = parent
    child.matrix_parent_inverse = parent.matrix_world.inverted()


def build() -> None:
    clear_scene()
    shirt = make_material("Shirt", (0.30, 0.45, 0.62))
    pants = make_material("Pants", (0.19, 0.21, 0.25))
    skin = make_material("Skin", (0.76, 0.60, 0.48))
    hair = make_material("Hair", (0.16, 0.12, 0.09))
    shoes = make_material("Shoes", (0.10, 0.10, 0.12))
    accent = make_material("Accent", (0.55, 0.18, 0.16))

    # Torso: caja con bevel; el pecho separado ensancha los hombros.
    torso = add_box("Torso", (0.38, 0.22, 0.62), (0.0, 0.0, 1.11), shirt, 0.05)
    add_box("Chest", (0.44, 0.24, 0.26), (0.0, 0.0, 1.30), shirt, 0.05)
    add_box("Hips", (0.34, 0.22, 0.18), (0.0, 0.0, 0.80), pants, 0.04)

    # Cabeza y pelo. El pivote permite girar la cabeza sin mover el cuerpo.
    head_pivot = add_empty("HeadPivot", (0.0, 0.0, 1.55))
    head = add_sphere("Head", 0.14, (0.0, 0.0, 1.55), skin, (1.0, 0.95, 1.10))
    hair_obj = add_sphere("Hair", 0.145, (0.0, 0.01, 1.61), hair, (1.0, 1.0, 0.72))
    nose = add_box("Nose", (0.04, 0.06, 0.05), (0.0, -0.14, 1.54), skin, 0.01)
    band = add_box("FaceBand", (0.16, 0.03, 0.04), (0.0, -0.135, 1.57), accent, 0.005)
    cap = add_box("Cap", (0.30, 0.30, 0.06), (0.0, 0.0, 1.70), accent, 0.02)
    brim = add_box("CapBrim", (0.20, 0.12, 0.03), (0.0, -0.16, 1.68), accent, 0.01)
    for obj in (head, hair_obj, nose, band, cap, brim):
        parent_keep(obj, head_pivot)

    # Brazos y manos.
    for side, x in (("Left", -0.26), ("Right", 0.26)):
        pivot = add_empty(side + "ArmPivot", (x, 0.0, 1.40))
        arm = add_cone(side + "Arm", 0.065, 0.05, 0.52, (x, 0.0, 1.14), shirt)
        hand = add_sphere(side + "Hand", 0.06, (x, 0.0, 0.86), skin)
        parent_keep(arm, pivot)
        parent_keep(hand, pivot)

    # Piernas más cortas que el placeholder anterior (cadera 0.80, pie 0.0).
    for side, x in (("Left", -0.11), ("Right", 0.11)):
        pivot = add_empty(side + "LegPivot", (x, 0.0, 0.80))
        leg = add_cone(side + "Leg", 0.085, 0.065, 0.72, (x, 0.0, 0.44), pants)
        shoe = add_box(side + "Shoe", (0.15, 0.26, 0.10), (x, -0.04, 0.05), shoes, 0.02)
        parent_keep(leg, pivot)
        parent_keep(shoe, pivot)

    # Accesorios que Godot activa/desactiva por variante de NPC.
    bag = add_box("Bag", (0.16, 0.10, 0.22), (0.26, 0.02, 0.95), accent, 0.02)
    strap = add_box("BagStrap", (0.04, 0.02, 0.40), (0.20, -0.11, 1.18), accent, 0.005,
                    rotation=(0.0, math.radians(20.0), 0.0))
    badge = add_box("Badge", (0.05, 0.02, 0.06), (-0.12, -0.13, 1.28), accent, 0.005)
    apron = add_box("Apron", (0.28, 0.02, 0.34), (0.0, -0.13, 1.02), accent, 0.005)
    for obj in (bag, strap, badge, apron):
        parent_keep(obj, torso)


def export(path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_animations=False,
    )
    print("[build_character] exported", path)


def main() -> None:
    argv = sys.argv
    out = "char_base.glb"
    if "--" in argv:
        extra = argv[argv.index("--") + 1:]
        if extra:
            out = extra[0]
    build()
    export(out)


if __name__ == "__main__":
    main()
