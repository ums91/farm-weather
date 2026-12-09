"""Create reusable, rigged livestock GLBs with idle/walk/graze/drink actions.
Run with Blender: blender --background --python generate_livestock.py
"""
import bpy, math
from mathutils import Vector
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "models"
OUT.mkdir(parents=True, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    # Remove orphaned animation datablocks between species so each GLB exports
    # only its own four clean NLA clips (rather than suffixed duplicate actions).
    for action_data in list(bpy.data.actions):
        bpy.data.actions.remove(action_data)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.armatures, bpy.data.materials):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)

def mat(name, color, rough=0.82):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1)
    bs.inputs["Roughness"].default_value = rough
    return m

def sphere(name, loc, scale, material, bone, arm, groups):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material)
    vg = o.vertex_groups.new(name=bone)
    vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    mod = o.modifiers.new("Livestock skeleton", "ARMATURE")
    mod.object = arm
    o.parent = arm
    groups.append(o)
    return o

def cone(name, loc, radius, depth, material, bone, arm, groups, vertices=12, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=0.0,
                                    depth=depth, location=loc, rotation=rotation)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(material)
    vg = o.vertex_groups.new(name=bone)
    vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    mod = o.modifiers.new("Livestock skeleton", "ARMATURE")
    mod.object = arm
    o.parent = arm
    groups.append(o)
    return o

def make_armature(species, bones):
    data = bpy.data.armatures.new(species + "_Rig")
    arm = bpy.data.objects.new(species + "_Rig", data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in bones:
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = data.edit_bones.get(parent)
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.select_set(False)
    return arm

def action(arm, name, keys, frame_end=48):
    bpy.context.view_layer.objects.active = arm
    arm.animation_data_create()
    act = bpy.data.actions.new(name)
    arm.animation_data.action = act
    for bone_name, channel, samples in keys:
        pb = arm.pose.bones[bone_name]
        pb.rotation_mode = "XYZ"
        for frame, value in samples:
            setattr(pb, channel, value)
            pb.keyframe_insert(data_path=channel, frame=frame, group=bone_name)
    # Blender 5 uses layered Actions; keyframes are inserted into the
    # active action slot automatically. Avoid the removed Action.fcurves API.
    act.use_fake_user = True
    # Store every clip on its own NLA track so all clips survive GLB export.
    arm.animation_data.action = None
    track = arm.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    return act

def export(species, arm, actions):
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    for o in bpy.context.scene.objects:
        if o.parent == arm:
            o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=str(OUT / (species + ".glb")),
        export_format="GLB", use_selection=True, export_animations=True,
        export_nla_strips=True, export_skins=True, export_morph=False,
        export_apply=False, export_yup=True)

def build_cow():
    clear()
    coat=mat("Warm dairy coat",(0.88,.84,.72)); dark=mat("Dark patches",(.13,.12,.10))
    pink=mat("Muzzle",(0.78,.42,.39)); hoof=mat("Hooves",(.12,.10,.08))
    horn=mat("Horns",(.78,.72,.56)); eye=mat("Eyes",(.025,.02,.018))
    bones=[
      ("Root",(0,0,.55),(0,0,1.25),None),("Body",(0,0,1.05),(0,0,1.8),"Root"),
      ("Head",(0,-.78,1.48),(0,-1.18,1.48),"Body"),("Neck",(0,-.42,1.36),(0,-.78,1.48),"Body"),
      ("Tail",(0,.72,1.42),(0,1.25,1.2),"Body")]
    for side in (-1,1):
      for front in (-1,1):
        bones.append((f"Leg_{'F' if front<0 else 'B'}_{'L' if side<0 else 'R'}",(side*.34,front*.48,.95),(side*.34,front*.48,.18),"Body"))
    arm=make_armature("cow",bones); parts=[]
    sphere("Barrel",(0,0,1.2),(.68,1.0,.55),coat,"Body",arm,parts)
    sphere("Shoulder",(0,-.55,1.25),(.55,.5,.55),coat,"Body",arm,parts)
    sphere("Head",(0,-.94,1.53),(.37,.42,.38),coat,"Head",arm,parts)
    sphere("Muzzle",(0,-1.27,1.38),(.30,.20,.19),pink,"Head",arm,parts)
    for x in (-.19,.19):
      sphere("Eye",(x,-1.20,1.72),(.045,.035,.05),eye,"Head",arm,parts)
      sphere("Horn",(x*1.25,-.83,1.88),(.075,.20,.075),horn,"Head",arm,parts)
      sphere("Patch",(x*.8,.1,1.62),(.20,.35,.12),dark,"Body",arm,parts)
    for side in (-1,1):
      for front in (-1,1):
        y=front*.48; x=side*.34; bn=f"Leg_{'F' if front<0 else 'B'}_{'L' if side<0 else 'R'}"
        sphere("Leg",(x,y,.62),(.13,.15,.48),coat,bn,arm,parts)
        sphere("Hoof",(x,y,.17),(.15,.17,.13),hoof,bn,arm,parts)
    sphere("Tail",(0,.94,1.24),(.07,.38,.07),coat,"Tail",arm,parts)
    # Distinct dairy-cow silhouette: soft ears, a fuller udder, teats and facial detail.
    sphere("Ear_L",(-.42,-.88,1.62),(.19,.12,.10),coat,"Head",arm,parts)
    sphere("Ear_R",(.42,-.88,1.62),(.19,.12,.10),coat,"Head",arm,parts)
    udder=mat("Udder",(.78,.48,.43))
    sphere("Udder",(0,.28,.78),(.32,.34,.22),udder,"Body",arm,parts)
    for x in (-.16,.16):
      for y in (.12,.42):
        sphere("Teat",(x,y,.61),(.045,.055,.13),udder,"Body",arm,parts)
    for x in (-.09,.09):
      sphere("Nostril",(x,-1.43,1.39),(.035,.025,.025),dark,"Head",arm,parts)
    action(arm,"Idle",[
      ("Body","rotation_euler",[(1,(0,0,0)),(24,(.015,0,0)),(48,(0,0,0))]),
      ("Head","rotation_euler",[(1,(0,0,0)),(18,(.04,0,0)),(36,(-.03,0,0)),(48,(0,0,0))]),
      ("Tail","rotation_euler",[(1,(0,0,0)),(12,(.0,.25,0)),(24,(0,-.2,0)),(36,(0,.2,0)),(48,(0,0,0))])])
    walk_keys=[]
    for bn, phase in [("Leg_F_L",0),("Leg_B_R",0),("Leg_F_R",math.pi),("Leg_B_L",math.pi)]:
      walk_keys.append((bn,"rotation_euler",[(1,(.30*math.cos(phase),0,0)),(13,(-.30*math.cos(phase),0,0)),(25,(.30*math.cos(phase),0,0)),(37,(-.30*math.cos(phase),0,0)),(49,(.30*math.cos(phase),0,0))]))
    action(arm,"Walk",walk_keys)
    action(arm,"Graze",[
      ("Head","rotation_euler",[(1,(0,0,0)),(18,(.48,0,0)),(34,(.5,0,0)),(48,(0,0,0))]),
      ("Neck","rotation_euler",[(1,(0,0,0)),(18,(.18,0,0)),(34,(.18,0,0)),(48,(0,0,0))])])
    action(arm,"Drink",[
      ("Head","rotation_euler",[(1,(0,0,0)),(18,(.72,0,0)),(36,(.72,0,0)),(48,(0,0,0))])])
    export("cow",arm,parts)

def build_small(species, coat_color, body_scale, ear_scale, tail_scale, bird=False):
    clear()
    coat=mat(species.title()+" coat",coat_color); dark=mat("Eyes",(.025,.02,.018))
    hoof=mat("Hooves",(.16,.12,.09)); pink=mat("Nose",(0.72,.42,.38))
    bones=[("Root",(0,0,.25),(0,0,.85),None),("Body",(0,0,.55),(0,0,1.0),"Root"),
           ("Head",(0,-.35,.75),(0,-.65,.75),"Body"),("Tail",(0,.42,.72),(0,.8,.72),"Body")]
    for side in (-1,1):
      for front in (-1,1):
        bones.append((f"Leg_{'F' if front<0 else 'B'}_{'L' if side<0 else 'R'}",
                      (side*.18,front*.22,.48),(side*.18,front*.22,.08),"Body"))
    arm=make_armature(species,bones); parts=[]
    sphere("Body",(0,0,.65),body_scale,coat,"Body",arm,parts)
    sphere("Head",(0,-.42,.86),(.25,.27,.25),coat,"Head",arm,parts)
    for x in (-.13,.13):
      sphere("Eye",(x,-.64,.97),(.035,.03,.04),dark,"Head",arm,parts)
      sphere("Ear",(x*1.7,-.4,1.08),ear_scale,coat,"Head",arm,parts)
    sphere("Nose",(0,-.68,.78),(.12,.06,.09),pink,"Head",arm,parts)
    sphere("Tail",(0,.55,.73),tail_scale,coat,"Tail",arm,parts)
    for side in (-1,1):
      for front in (-1,1):
        bn=f"Leg_{'F' if front<0 else 'B'}_{'L' if side<0 else 'R'}"
        x=side*.18; y=front*.22
        sphere("Leg",(x,y,.28),(.07,.08,.25),coat,bn,arm,parts)
        sphere("Hoof",(x,y,.07),(.08,.09,.07),hoof,bn,arm,parts)
    # Species-specific silhouette details keep the flock readable at the elevated camera.
    if species == "sheep":
      fleece=mat("Dense fleece",(.94,.91,.82),.96)
      for x in (-.28,0,.28):
        for y in (-.38,-.12,.16,.4):
          for z in (.48,.72,.91):
            if (x==0 and y in (-.12,.16)) or (z==.91 and abs(x)>.1): continue
            sphere("Wool curl",(x,y,z),(.14,.16,.14),fleece,"Body",arm,parts)
      sphere("Forelock",(0,-.56,1.04),(.18,.15,.13),fleece,"Head",arm,parts)
    elif species == "goat":
      horn_mat=mat("Keratin horns",(.72,.65,.48),.58)
      cone("Horn_L",(-.16,-.38,1.22),.085,.42,horn_mat,"Head",arm,parts,12,(-.18,-.18,-.28))
      cone("Horn_R",(.16,-.38,1.22),.085,.42,horn_mat,"Head",arm,parts,12,(-.18,.18,.28))
      sphere("Goat beard",(0,-.52,.57),(.10,.12,.20),coat,"Head",arm,parts)
      sphere("Muzzle",(0,-.67,.78),(.14,.09,.10),pink,"Head",arm,parts)
    elif species == "chicken":
      beak=mat("Beak",(.91,.53,.12),.55); comb=mat("Comb",(.68,.12,.12),.62)
      sphere("Left wing",(-.27,.02,.72),(.12,.31,.19),coat,"Body",arm,parts)
      sphere("Right wing",(.27,.02,.72),(.12,.31,.19),coat,"Body",arm,parts)
      cone("Beak",(0,-.69,.86),.10,.22,beak,"Head",arm,parts,8,(math.pi/2,0,0))
      for j in range(3):
        sphere("Comb",(0,-.43+j*.02,1.10+j*.035),(.07,.075,.12),comb,"Head",arm,parts)
      sphere("Wattle",(0,-.64,.66),(.055,.06,.10),comb,"Head",arm,parts)
      for x in (-.12,.12):
        sphere("Eye highlight",(x,-.64,1.0),(.018,.016,.02),mat("Eye glint",(.98,.94,.78)),"Head",arm,parts)
    elif species == "pig":
      snout=mat("Snout",(.82,.48,.45),.68)
      sphere("Snout",(0,-.70,.79),(.19,.105,.15),snout,"Head",arm,parts)
      for x in (-.07,.07):
        sphere("Nostril",(x,-.79,.80),(.028,.018,.045),dark,"Head",arm,parts)
      for x in (-.17,.17):
        sphere("Floppy ear",(x,-.37,1.13),(.13,.11,.22),coat,"Head",arm,parts)
    action(arm,"Idle",[
      ("Body","rotation_euler",[(1,(0,0,0)),(24,(.02,0,0)),(48,(0,0,0))]),
      ("Head","rotation_euler",[(1,(0,0,0)),(18,(.08,0,0)),(34,(-.05,0,0)),(48,(0,0,0))]),
      ("Tail","rotation_euler",[(1,(0,0,0)),(12,(0,.28,0)),(24,(0,-.25,0)),(36,(0,.2,0)),(48,(0,0,0))])])
    action(arm,"Walk",[
      ("Leg_F_L","rotation_euler",[(1,(.32,0,0)),(13,(-.32,0,0)),(25,(.32,0,0)),(37,(-.32,0,0)),(49,(.32,0,0))]),
      ("Leg_B_R","rotation_euler",[(1,(.32,0,0)),(13,(-.32,0,0)),(25,(.32,0,0)),(37,(-.32,0,0)),(49,(.32,0,0))]),
      ("Leg_F_R","rotation_euler",[(1,(-.32,0,0)),(13,(.32,0,0)),(25,(-.32,0,0)),(37,(.32,0,0)),(49,(-.32,0,0))]),
      ("Leg_B_L","rotation_euler",[(1,(-.32,0,0)),(13,(.32,0,0)),(25,(-.32,0,0)),(37,(.32,0,0)),(49,(-.32,0,0))])])
    action(arm,"Graze" if not bird else "Peck",[
      ("Head","rotation_euler",[(1,(0,0,0)),(14,(.48,0,0)),(25,(.5,0,0)),(36,(.1,0,0)),(48,(0,0,0))])])
    action(arm,"Drink",[
      ("Head","rotation_euler",[(1,(0,0,0)),(18,(.58,0,0)),(36,(.58,0,0)),(48,(0,0,0))])])
    export(species,arm,parts)

def build_sheep():
    build_small("sheep",(.88,.84,.75),(.46,.62,.42),(.11,.18,.12),(.07,.18,.07))

def build_goat():
    build_small("goat",(.55,.38,.23),(.34,.48,.36),(.08,.24,.07),(.06,.22,.06))

def build_pig():
    build_small("pig",(.83,.55,.49),(.43,.55,.36),(.14,.18,.08),(.055,.20,.055))

def build_chicken():
    build_small("chicken",(.82,.78,.67),(.30,.38,.36),(.08,.14,.06),(.06,.13,.06),True)

if __name__ == "__main__":
    build_cow()
    build_sheep()
    build_goat()
    build_pig()
    build_chicken()
    print("Generated cow, sheep, goat, pig and chicken rigged GLB assets.")
