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
    # Flat architectural faces preserve cornices and projected paint at grazing angles.
    mesh.unmerge_vertices()
    mesh.vertex_normals = np.repeat(mesh.face_normals, 3, axis=0)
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
    batch("Paredes_%d" % idx)
    for side in [-1, 1]:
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
    # Cornices, shutters and cracked render patches break up long expanses of plaster.
    for yy in [2.78, h+.14]:
        box(x,yy,z+4.19,width+.42,.16,.27,trim)
    # Keep doorway walkable (foundation, lintel and trim visually frame it).
    for side in [-1,1]:
        box(x+side*1.1,1.42,z+4.18,.21,2.48,.38,"936f50")
    if floors > 1:
        box(x,3.37,z+4.49,3.9,.22,.95,trim)
        for k in range(11):
            box(x-1.75+k*.35,3.95,z+4.92,.07,.97,.07,wood)
        box(x,4.42,z+4.92,3.7,.09,.09,wood)
        box(x,4.46,z+4.22,1.5,2.0,.12,"506c69")
    for j in range(10):
        anchor=x+rng.choice([-1,1])*rng.uniform(2,width*.48)
        length=rng.randint(2,12)
        for k in range(length):
            leaf=tm.creation.icosphere(subdivisions=0,radius=1)
            leaf.apply_scale([.17,.24,.08])
            paint(leaf,[anchor+math.sin(k*.6)*.18,h-.22*k,z+4.52],rng.choice(["53744b","667b45","758451"]))
    batch("Casa_%d" % idx)
    # Seated-height work surface and shelves occupy actual interior space.
    box(x,1.02,z-2.4,3,.19,1.1,"925f3c",True)
    for dx in [-1.25,1.25]:
        box(x+dx,.6,z-2.4,.16,.85,.7,"664732")
    for y in [.55,1.26,2]:
        box(x-width/2+1,y,z,1.1,.12,3,"97734d")
    for col in range(5):
        for row in range(2):
            bx=x-width/2+1.1
            if idx == 0:
                sack=tm.creation.icosphere(subdivisions=1,radius=1)
                sack.apply_scale([.32,.46,.4])
                paint(sack,[bx+row*.52,.6,z-1+col*.52],"a78859")
            else:
                box(bx, .78+row*.7,z-1.2+col*.48,.35,.32,.35,["746956","b8a682","a56646"][col%3])
    if idx==1:
        box(x+2.5,.56,z-.8,1.25,.5,2.5,"a5b7a2",True)
        box(x+2.5,.9,z-1.54,1,.18,.48,"d0c9b0")
    batch("Interior_%d" % idx)


def palm(x,z):
    for i in range(7):
        beam([x+i*.08,i*.82,z],[x+(i+1)*.08,(i+1)*.82,z],.23-i*.014,"907653")
    for k in range(10):
        a=k*math.tau/10+rng.uniform(-.12,.12)
        direct=np.array([math.cos(a),0,math.sin(a)])
        side=np.array([-direct[2],0,direct[0]])
        start=np.array([x+.56,5.75,z])
        for j in range(14):
            t=j/14
            p=start+direct*(3.8*t)+[0,math.sin(t*math.pi)*.95-t*.85,0]
            q=p+direct*.27
            beam(p,q,.038,"6e8247",5)
            for s in [-1,1]:
                tip=q+side*s*(.64*(1-t)+.12)+[0,-.36,0]
                mesh=tm.Trimesh([p,p+direct*.092,tip],[[0,1,2],[2,1,0]],process=False)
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
    # Sagging service lines run along the boulevard; broken pavement and utility covers.
    for x in range(-42,38,10):
        for line in range(2):
            a=[x,4.52+line*.18,-5]
            mid=[x+5,4.12+line*.18,-5.05]
            b=[x+10,4.52+line*.18,-5]
            beam(a,mid,.019,"494641",5)
            beam(mid,b,.019,"494641",5)
    for z in [-3.65,3.65]:
        for x in range(-43,45,7):
            box(x,.019,z,.75,.023,.24,"353d3e")
            for k in range(5):
                box(x-.28+k*.14,.032,z,.035,.01,.2,"797b70")
    for x in [-29,21]:
        beam([x,0,-4.4],[x,3.7,-4.4],.088,"747873")
        box(x,3.55,-4.35,.34,1.0,.26,"4c4b43")
        for k,c in enumerate(["ba6548","ad9956","86a575"]):
            beam([x,3.85-k*.3,-4.29],[x,3.85-k*.3,-4.15],.102,c)
    for i in range(28):
        x,z=rng.uniform(-44,44),rng.choice([-1,1])*rng.uniform(3,4)
        for j in range(4):
            box(x+j*.16,.024,z+math.sin(j)*.1,.23,.01,.052,"3f4644",tilt=0)
    box(0,-.16,17,92,.3,17,"c9af78" if not lagoon else "89956b")
    box(0,-.42,63,240,.2,100,"409897" if not lagoon else "527e76")
    for i in range(140):
        box(rng.uniform(-80,80),-.309,rng.uniform(14,65),rng.uniform(.8,4),.01,.11,"90b9a4")
    for z in [10,13,16,19]:
        for x in [9,12]:
            beam([x,-1,z],[x,1.15,z],.14,"654737")
    for z in np.arange(8.45,20,.31):
        box(10.5,.23,z,3.5,.19,.29,"996c49")
    shapes.append([[10.5,.19,14],[3.5,.2,12]])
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
# Utility aircraft with tapered fuselage, high wing, empennage and fixed landing gear.
def oval(pos, size, color):
    mesh=tm.creation.icosphere(subdivisions=2,radius=1)
    mesh.apply_scale(size)
    paint(mesh,pos,color)


oval([0,1.14,0],[.7,.7,2.8],"c7c6ae")
oval([0,1.59,-.38],[.56,.51,1.1],"446977")
oval([0,1.97,-.13],[4.3,.13,.68],"d4c7a2")
oval([0,1.29,2.05],[1.54,.09,.43],"b67f53")
oval([0,1.7,2.24],[.08,.79,.51],"aa7750")
beam([0,1.13,-2.63],[0,1.13,-2.93],.2,"6b7372")
box(0,1.13,-2.9,2.1,.13,.06,"5a5148")
for x in [-.77,.77]:
    beam([x,.25,0],[x*.6,1,0],.07,"7e8680")
    beam([x-.1,.29,0],[x+.1,.29,0],.28,"393f3d",12)
    beam([x*.65,.95,-.1],[x*3.8,1.92,-.1],.06,"87958e")
batch("Aeronave")
save("aviao")

# Condensed aerial route, origin and destination aerodromes along the Atlantic coast.
box(0,-1.5,0,460,1.6,720,"559b9c")
for z in [0,-365]:
    box(0,-.42,z,110,.82,148,"87915f")
    box(0,.005,z,14,.04,122,"53595a")
    for d in range(-54,55,6):
        box(0,.035,z+d,.24,.025,3,"e6e1c6")
    for x in [-5,-3,-1,1,3,5]:
        for sign in [-1,1]:
            box(x,.035,z+sign*54,.62,.025,5,"e2dcbc")
    for x in [18,33]:
        box(x,2,z,12,4,16,"b3a383")
        for side in [-1,1]:
            box(x,4.82,z+side*4.2,13,.22,8.6,"9f7355",tilt=side*.19)
        box(x,1.62,z+8.1,8,3.15,.18,"566966")
    for x in [-39,-28,42]:
        for d in [-35,-12,28]:
            palm(x,z+d)
for i in range(65):
    x,z=rng.uniform(-140,-55),rng.uniform(-400,30)
    oval([x,-6,z],[rng.uniform(12,28),rng.uniform(10,23),rng.uniform(14,36)],rng.choice(["758858","85925f","71875d"]))
batch("Corredor")
save("aerodromos")

def inland(name,rural):
    soil="847449" if rural else "aaa389"
    box(0,-.36,-2,92,.62,54,soil,True)
    # Two lanes cross a drainage channel on a short bridge.
    box(0,-.035,0,92,.08,7,"625950",True)
    for x in [-25,25]:
        box(x,-.02,-10,6,.10,31,"7e7567")
    box(0,.025,-5.35,92,.16,3.2,"b7aa8f",True)
    box(0,.015,9,89,.15,4.2,"beaf93",True)
    for i in range(-42,45,5):
        box(i,.02,0,2,.015,.16,"d7bd83")
    box(20,.04,14,3,.08,23,"698e80")
    box(20,.18,9,6,.3,4.5,"a39c85",True)
    for side in [-1,1]:
        for i in [-2.6,0,2.6]:
            box(20+i,.72,9+side*2.15,.19,1.1,.19,"898575",True)
        box(20,1.23,9+side*2.15,5.5,.12,.16,"665e52")
    for x in [-46,46]:
        shapes.append([[x,2,-2],[.6,4,54]])
    for z in [-28,23]:
        shapes.append([[0,2,z],[92,4,.5]])
    batch("Via")
    for i,(x,w,f,c) in enumerate([(-36,13,1,"ba9e6f"),(-13,12,1,"d6c096"),
                                    (3,13,2,"b4bcab"),(36,13,2,"a6a69a")]):
        house(x,-11.5,w,f,c,"916a4f" if rural else "827d70",i)
    if rural:
        # Cultivated rows, spreading shade trees and low knolls beyond the clearing.
        for x in range(-40,40,6):
            for z in [14,19]:
                h=rng.uniform(1.8,2.5)
                beam([x,0,z],[x+.12,h,z],.17,"79624c")
                oval([x,h+.56,z],[1.55,1.15,1.5],"657e49")
                for dx in [-.23,.27]:
                    oval([x+dx,h*.72,z+.18],[.1,.26,.11],"ae8543")
                shapes.append([[x,.8,z],[.45,1.6,.45]])
        for x in range(-60,70,14):
            oval([x,-1,-35],[14,rng.uniform(3,7),6],"768759")
    else:
        # University portico, raised laboratory services and parking court.
        for x in np.arange(-19,-6,2.6):
            beam([x,.15,-6.2],[x,3.3,-6.2],.18,"b4b3a2",10)
        box(-13,3.45,-6.8,15,.38,2.8,"c3bb9c")
        for x in range(-41,-22,3):
            box(x,.025,15,.11,.035,5,"cfbe9d")
        for x in [-37,-27,-17,-7,3,15,29,39]:
            palm(x,20)
        for x in [-12,-6,0]:
            box(x,.63,7,2,.18,.65,"947958",True)
        for x in [28,32,36,40]:
            beam([x,0,-21],[x,4.6,-21],.85,"929c95",14)
            beam([x,4.6,-21],[x,4.6,-17],.17,"78948d")
    batch("Paisagem")
    save(name)
    Path("data/astra/"+name+".json").write_text(json.dumps(shapes,separators=(",",":"))+"\n")
    shapes.clear()


inland("ilheus_interior",True)
inland("maceio_interior",False)
# Dormant estuary animal: scaled quadruped with overlapping mineral plates.
oval([0,.59,0],[.48,.47,.76],"7b785b")
oval([0,.62,.63],[.32,.31,.37],"91795b")
for z in [-.49,-.18,.12,.4]:
    oval([0,.88,z],[.49,.21,.21],"849181")
for side in [-1,1]:
    for z in [-.43,.37]:
        oval([side*.32,.26,z],[.14,.26,.17],"675d4b")
    oval([side*.24,.75,.85],[.05,.046,.035],"242d28")
oval([0,.39,-.78],[.15,.14,.47],"857e65")
batch("Couracado")
save("couracado")

# Field supplies and archive case, shared across the coast and inland districts.
box(0,0,0,.39,.23,.22,"ddd1ac")
box(0,.124,0,.065,.009,.18,"aa5d51")
box(0,.125,0,.17,.01,.06,"aa5d51")
beam([-.11,.14,0],[-.11,.22,0],.016,"716f62")
beam([.11,.14,0],[.11,.22,0],.016,"716f62")
beam([-.11,.22,0],[.11,.22,0],.017,"716f62")
batch("Estojo")
save("estojo")
box(0,0,0,.32,.055,.42,"92704d")
box(0,.032,0,.29,.015,.39,"dbcaa5")
for i in range(4):
    box(0,.042,-.11+i*.056,.2,.005,.014,"686b61")
batch("Caderno")
save("documento")
box(0,0,0,.31,.05,.21,"54725c")
for x in [-.105,0,.105]:
    box(x,.055,0,.065,.075,.108,"494f4a")
    for z in [-.07,.07]:
        box(x,.03,z,.05,.014,.04,"b9b394")
batch("Circuito")
save("placa")
beam([-.2,0,0],[.13,0,0],.035,"777e7a")
for z in [-.06,.06]:
    beam([.11,0,0],[.21,0,z],.041,"8b9690")
    beam([.21,0,z],[.27,0,z],.032,"8b9690")
batch("Ferramenta")
save("ferramenta")
beam([0,-.095,0],[0,.095,0],.092,"b89668",16)
for y in [-.095,.09]:
    beam([0,y,0],[0,y+.016,0],.096,"b1b7a6",16)
batch("Lata")
save("alimento")
oval([0,0,0],[.2,.11,.31],"7c7f65")
box(0,.09,.08,.29,.08,.19,"8b896a")
for x in [-.095,.095]:
    box(x,.099,-.02,.035,.035,.45,"605d4d")
batch("Bolsa")
save("bolsa")
beam([-.31,0,0],[.31,0,0],.047,"747d79",10)
batch("Cano")
save("cano")
box(-.19,0,0,.17,.065,.078,"755841")
blade=tm.Trimesh([[-.1,0,-.043],[-.1,0,.062],[.3,0,.012],[.18,.023,.046]],
                  [[0,1,3],[0,3,2],[1,2,3],[0,2,1]],process=False)
paint(blade,[0,0,0],"a5aaa0")
batch("Lamina")
save("lamina")
box(0,0,0,.38,.09,.075,"687571")
box(-.115,-.08,0,.094,.16,.07,"685b4e")
batch("Equipamento")
save("arma_curta")

for x in [-.5,.5]:
    for z in [-.5,.5]:
        oval([x,.14,z],[.28,.16,.23],"787a6a")
for i in range(3):
    a=i*math.tau/3
    beam([math.sin(a)*.45,.12,math.cos(a)*.45],[0,.83,0],.1,"795a3b")
oval([0,.49,0],[.23,.38,.23],"e3a453")
batch("Fogueira")
save("fogueira")
box(0,.15,0,2.4,.28,1.4,"86674c")
for x in [-.8,-.3,.3,.8]:
    for z in [-.4,.1,.45]:
        oval([x,.4,z],[.25,.22,.19],"62824d")
batch("Canteiro")
save("horta")
for x in [-.56,.56]:
    beam([x,0,0],[x,1.35,0],.3,"7d9b99",12)
beam([-.55,1.06,0],[.56,1.06,0],.065,"b18c67")
batch("Filtros")
save("filtros")
for x in [-.62,.62]:
    for z in [-.42,.42]:
        box(x,.54,z,.09,1.08,.09,"736855")
box(0,1.02,0,1.7,.16,1.12,"997b55")
box(-.31,1.29,0,.5,.38,.4,"647976")
beam([.18,1.2,.18],[.64,1.2,.18],.065,"777f73")
batch("Bancada")
save("bancada")
