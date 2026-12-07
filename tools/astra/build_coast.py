"""Original Astra coastal districts. Run from repository root with numpy and trimesh."""
import json
import math
import random
from pathlib import Path

import numpy as np
import trimesh as tm

OUT = Path("assets/models/astra")
rng = random.Random(17)
parts = []
shapes = []
scene = tm.Scene()


def paint(mesh, pos, color):
    mesh.apply_translation(pos)
    rgb = np.array(list(bytes.fromhex(color)))
    shades = np.array([rng.uniform(.96, 1.02) for _ in mesh.vertices])
    mesh.visual.vertex_colors = np.clip(shades[:, None] * rgb, 0, 255).astype("uint8")
    parts.append(mesh)


def box(x, y, z, w, h, d, color, solid=False, tilt=0):
    mesh = tm.creation.box([w, h, d])
    if tilt:
        mesh.apply_transform(tm.transformations.rotation_matrix(tilt, [1, 0, 0]))
    paint(mesh, (x, y, z), color)
    if solid:
        shapes.append([[x, y, z], [w, h, d]])


def beam(a, b, r, col, sides=8):
    paint(tm.creation.cylinder(radius=r, segment=[a, b], sections=sides), (0, 0, 0), col)


def batch(name):
    scene.add_geometry(tm.util.concatenate(parts), node_name=name, geom_name=name)
    parts.clear()


def save(name):
    global scene
    (OUT / (name + ".glb")).write_bytes(scene.export(file_type="glb"))
    scene = tm.Scene()


def house(x, z, width, floors, color, tile, idx):
    h, d = 3.2 * floors, 8
    base = .18
    trim, wood = "e3c998", "315b5b"
    box(x, base, z, width, .15, d, "af976e")
    box(x, h/2+base, z-4, width, h, .3, color, True)
    for side in [-1, 1]:
        box(x+side*(width/2-.12), h/2+base, z, .25, h, d, color, True)
        span = (width-2)/2
        box(x+side*(1+span/2), h/2+base, z+4, span, h, .35, color, True)
        for j in range(floors):
            wx, wy = x+side*width*.32, base+j*3.2+1.55
            box(wx, wy, z+4.21, 1.8, 1.75, .15, trim)
            box(wx, wy, z+4.32, 1.55, 1.48, .1, wood)
            for k in range(6):
                box(wx, wy-.58+k*.23, z+4.4, 1.46, .075, .065, "799282")
            box(wx, wy-.89, z+4.24, 2.05, .13, .4, trim)
        box(x+side*(width/2-.21), h/2+base, z+4.2, .41, h, .38, trim)
    box(x, (h+2.3)/2+base, z+4, 2, h-2.3, .35, color)
    box(x, h+base, z, width+.45, .24, 8.5, trim)
    for side in [-1, 1]:
        box(x,h+.99,z+side*2.19,width+.8,.16,4.7,tile,tilt=side*.34)
        for k in range(math.ceil(width*2)):
            xx=x-width/2+k*.5
            beam([xx,h+1.75,z],[xx,h+.21,z+side*4.42],.075,"a45d42")
    batch("Casa_%d" % idx)
    # Seated-height work surface and shelves occupy actual interior space.
    box(x,1.02,z-2.4,3,.19,1.1,"925f3c",True)
    for dx in [-1.25,1.25]:
        box(x+dx,.6,z-2.4,.16,.85,.7,"664732")
    for y in [.55,1.26,2]:
        box(x-width/2+1,y,z,1.1,.12,3,"97734d")
    batch("Interior_%d" % idx)


def palm(x,z):
    for i in range(7):
        beam([x+i*.08,i*.82,z],[x+(i+1)*.08,(i+1)*.82,z],.23-i*.014,"907653")
    for k in range(10):
        a=k*math.tau/10+rng.uniform(-.12,.12)
        direct=np.array([math.cos(a),0,math.sin(a)])
        side=np.array([-direct[2],0,direct[0]])
        start=np.array([x+.56,5.75,z])
        for j in range(8):
            t=j/8
            p=start+direct*(3.8*t)+[0,math.sin(t*math.pi)*.95-t*.85,0]
            q=p+direct*.5
            beam(p,q,.038,"6e8247",5)
            for s in [-1,1]:
                tip=q+side*s*(.64*(1-t)+.12)+[0,-.36,0]
                mesh=tm.Trimesh([p,q,tip],[[0,1,2],[2,1,0]],process=False)
                paint(mesh,(0,0,0),rng.choice(["647e42","81944b","476c4c"]))


def district(name, lagoon):
    box(0,-.37,0,92,.6,54,"b89e75",True)
    # Through boulevard with two cross streets, waterfront promenade and terminal.
    box(0,-.04,0,92,.08,8,"565657")
    for x in [-25,25]:
        box(x,-.035,-13,7.6,.08,26,"565657")
    for x,w in [(-37,16),(0,42),(37,16)]:
        box(x,.055,-5.7,w,.22,3.4,"c2ae92",True)
        box(x,.08,-4.08,w,.25,.2,"e6d6b1")
    box(0,.05,6.2,92,.22,4.4,"d7c197",True)
    for x in range(-44,45,4):
        box(x,.018,0,1.9,.018,.14,"dec58b")
    for x in [-25,25]:
        for z in np.arange(-3.4,4,.92):
            box(x,.026,z,2.5,.02,.46,"dbd6bb")
    for i in range(380):
        x,z=rng.uniform(-45,45),rng.uniform(4.2,8.2)
        box(x,.169,z,.28,.012,.13,"c1ab88")
    for x in range(-40,42,10):
        palm(x,8.1)
        beam([x-2,0,-5],[x-2,4.8,-5],.095,"606462")
        beam([x-2,4.7,-5],[x-2,5,-3.6],.075,"70746a")
        box(x-2,4.99,-3.52,.4,.13,.65,"d8c599")
    box(0,-.16,17,92,.3,17,"c9af78" if not lagoon else "89956b")
    box(0,-.42,63,240,.2,100,"409897" if not lagoon else "527e76")
    for i in range(140):
        box(rng.uniform(-80,80),-.309,rng.uniform(14,65),rng.uniform(.8,4),.01,.11,"90b9a4")
    for z in [10,13,16,19]:
        for x in [9,12]:
            beam([x,-1,z],[x,1.15,z],.14,"654737")
    for z in np.arange(8.45,20,.31):
        box(10.5,.23,z,3.5,.19,.29,"996c49")
    for x in [-46,46]:
        shapes.append([[x,2,0],[.6,4,55]])
    for z in [-26,22]:
        shapes.append([[0,2,z],[92,4,.5]])
    batch("Avenida")
    if lagoon:
        layout=[(-36,13,1,"b98b65"),(-12,12,2,"a5c7bb"),(4,14,2,"c1a17d"),(36,12,1,"8bafb0")]
    else:
        layout=[(-36,14,1,"b37e59"),(-13,12,2,"e1ab65"),(3,13,1,"8fb5a1"),(36,14,2,"d18868")]
    for i,(x,w,f,c) in enumerate(layout):
        house(x,-11.5,w,f,c,"a75c43" if not lagoon else "767d75",i)
    if not lagoon:
        # Cylindrical cocoa silos and covered conveyor at the port.
        for x in [30,34,38]:
            beam([x,0,-21],[x,7,-21],1.8,"9a9c90",20)
            for y in [1,3,5,7]:
                beam([x,y,-21],[x,y+.1,-21],1.86,"687c79",20)
        box(34,7.8,-21,12,.65,.85,"886b51")
    else:
        # Shaded bus platform on the lagoon-side avenue.
        for x in [-17,-9,-1]:
            beam([x,.2,7],[x,3.1,7],.12,"406e70")
            box(x,.65,6.6,3,.18,.7,"836343",True)
        box(-9,3.18,6.7,19,.23,2.7,"69a3a0",tilt=-.12)
    batch("Terminal")
    save(name)
    Path("data/astra/"+name+".json").write_text(json.dumps(shapes, separators=(",", ":"))+"\n")
    shapes.clear()


district("ilheus",False)
district("maceio",True)
# Compact two-tone field wagon. Front faces local -Z.
box(0,.68,0,1.78,.62,3.8,"859c89")
box(0,1.17,.22,1.58,.67,2.05,"48616b")
box(0,1.56,.22,1.67,.13,2.22,"d7c7a2")
for x in [-.81,.81]:
    for z in [-.73,.2,1.13]:
        box(x,1.19,z,.07,.66,.085,"a7b49d")
    for z in [-1.15,1.19]:
        beam([x-.15,.42,z],[x+.15,.42,z],.39,"353738",16)
        beam([x-.16,.42,z],[x+.16,.42,z],.22,"b2afa1",12)
    box(x*.77,.76,-1.92,.36,.18,.06,"f5d69a")
    box(x*.83,.74,1.92,.26,.19,.05,"bd654f")
box(0,.48,-1.95,1.78,.19,.15,"79796e")
batch("Perua")
save("perua")
# Ground objects, centered about their resting collision volume.
box(0,0,0,.42,.29,.23,"4a5154")
box(0,.16,0,.43,.04,.24,"b0a281")
for x,c in [(-.14,"aa5648"),(.14,"939a96")]:
    beam([x,.17,0],[x,.22,0],.035,c)
batch("Acumulador")
save("bateria")
beam([0,-.19,0],[0,.1,0],.085,"679b9c",12)
beam([0,.1,0],[0,.16,0],.054,"88b2aa",12)
beam([0,.16,0],[0,.2,0],.042,"deb766",12)
beam([0,-.08,0],[0,.03,0],.086,"d3b779",12)
batch("Cantil")
save("agua")
for i in range(3):
    beam([-.19,-.05+i*.04,-.04+i*.05],[.21,-.05+i*.04,-.04+i*.05],.04,"8f7362")
batch("Ferragens")
save("sucata")
