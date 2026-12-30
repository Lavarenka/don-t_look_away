"""Blender 4.5 -b -t 6 -P tools/foyer_assets.py. Metres, Y up, front +Z.
Build the two static sets, bake short-range ambient occlusion into vertex paint.
"""
import bpy, sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from math import sin, cos, pi, tau, sqrt, exp, atan2
from pathlib import Path
import numpy as np
import random

dest = Path(__file__).resolve().parents[1] / 'models' / 'foyer'
dest.mkdir(exist_ok=True)
X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
wood, dark, gold, black = ('Oak','894c2e'), ('Oak','482518'), ('Brass','b08348'), ('Brass','38312e')
edge, hide = ('Oak','ac7046'), ('Hide','582b21')
def smooth(a,b,t):
    k = max(0,min(1,(t-a)/(b-a)))
    return k*k*(3-2*k)

def start():
    global vs, fs, ids, colors, uv, mats
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(1927)
    vs, fs, ids, colors, uv, mats = [], [], [], [], [], []

def grid(mat,n,m,fn,flip=False,tex=None):
    typ, color = mat
    if typ not in mats:
        mats.append(typ)
    idx = mats.index(typ)
    rgb = tuple((k/255.)**2.2 for k in bytes.fromhex(color))
    base = len(vs)
    for j in range(m+1):
        for i in range(n+1):
            u,v = i/n,j/m
            p = V(fn(u,v))
            vs.append(p)
            colors.append(rgb)
            uv.append(tex(u,v) if tex else (u,v))
            if i*j:
                k = len(vs)-1
                face = (k-n-2,k-n-1,k,k-1)
                fs.append(face[::-1] if flip else face)
                ids.append(idx)

def box(mat,c,d,r=.003,angle=0):
    c=V(c)
    h=V(d)*.5
    r=min(r,min(h)*.75)
    core=h-V((r,r,r))
    for ax in range(3):
        i,j=(ax+1)%3,(ax+2)%3
        for side in [-1,1]:
            def pt(u,v):
                p=V()
                p[ax]=side*h[ax]
                p[i]=(-h[i],-core[i],core[i],h[i])[round(u*3)]
                p[j]=(-h[j],-core[j],core[j],h[j])[round(v*3)]*side
                q=V([max(-core[a],min(core[a],p[a])) for a in range(3)])
                b=q+(p-q).normalized()*r
                return c+V((b.x*cos(angle)-b.y*sin(angle),b.x*sin(angle)+b.y*cos(angle),b.z))
            grid(mat,3,3,pt,tex=lambda u,v:(float(h.x>h.y),0))

def tube(mat,path,r,sides=7):
    p=list(map(V,path))
    frames=[]
    for i,a in enumerate(p):
        w=(p[min(i+1,len(p)-1)]-p[max(0,i-1)]).normalized()
        if i==0:
            b=Z if abs(w.z)<.97 else Y
        b=(b-w*b.dot(w)).normalized()
        frames.append((b,w.cross(b)))
    def pt(u,v):
        i=round(v*(len(p)-1))
        a,b=frames[i]
        return p[i]+r*(a*cos(tau*u)+b*sin(tau*u))
    grid(mat,sides,len(p)-1,pt)

def turn(mat,c,axis,profile,n=20):
    c=V(c)
    a=Z if abs(axis.z)<.95 else X
    b=axis.cross(a)
    def pt(u,v):
        h,r=profile[round(v*(len(profile)-1))]
        return c+axis*h+(a*cos(u*tau)+b*sin(u*tau))*max(.00005,r)
    grid(mat,n,len(profile)-1,pt)

def stud(c,r,mat=gold,n=12):
    turn(mat,c,Z,[(0,r),(.28*r,.94*r),(.55*r,.63*r),(.65*r,0)],n)

def ring(mat,c,r,w,axis=Z,n=24):
    turn(mat,c,axis,[(w*sin(tau*i/6),r+w*cos(tau*i/6)) for i in range(7)],n)

def screw(c,r=.005):
    c=V(c)
    stud(c,r,gold)
    box(black,c+Z*r*.59,(1.62*r,.25*r,.0008),.0001,random.uniform(-2,2))

def frame(mat,c,w,h,s,t):
    for i in [-1,1]:
        box(mat,V(c)+X*i*(w+s)*.5,(s,h+2*s,t))
        box(mat,V(c)+Y*i*(h+s)*.5,(w,s,t))

def export(name):
    print(name,len(vs),'vertices, baking',flush=True)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x,-z,y) for x,y,z in vs],[],fs)
    mesh.update()
    for m in mats:
        mat=bpy.data.materials.new(m)
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',np.asarray(ids,dtype='i'))
    mesh.polygons.foreach_set('use_smooth',np.ones(len(fs),dtype=bool))
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    layer=mesh.uv_layers.new()
    indices=np.empty(len(mesh.loops),dtype='i')
    mesh.loops.foreach_get('vertex_index',indices)
    layer.data.foreach_set('uv',np.array(uv,dtype='f')[indices].ravel())
    tree=BVHTree.FromPolygons([v.co for v in mesh.vertices],fs)
    samples=18
    rays=[]
    for j in range(samples):
        r=sqrt((j+.5)/samples)
        rays.append(V((r*cos(j*2.4),r*sin(j*2.4),sqrt(1-r*r))))
    paint=mesh.color_attributes.new(name='Patina',type='FLOAT_COLOR',domain='POINT')
    mesh.color_attributes.active_color_index=0
    for v in mesh.vertices:
        n=v.normal
        q=Z.rotation_difference(n)
        pos=v.co+n*.001
        occ=0.
        for ray in rays:
            d=tree.ray_cast(pos,q@ray,.147)[3]
            if d is not None:
                occ+=1.-d/.147
        ao=.23+.77*(1.-occ/samples)**2
        paint.data[v.index].color=(*(k*ao for k in colors[v.index]),1)
    mesh.update()
    bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')), export_format='GLB',
        export_vertex_color='ACTIVE', export_yup=True, export_materials='EXPORT',
        export_animations=False,export_cameras=False,export_extras=False)

def seam(mat,fn,r=.0016,n=24):
    tube(mat,[fn(i/n) for i in range(n+1)],r,5)

def coat(short):
    x,length,w,sign=(.325,.897,.19,1) if short else (-.333,1.277,.224,-1)
    wool=('Tweed','753126' if short else '393d42')
    silk=('Tweed','3d1b18' if short else '151824')
    braid=('Tweed','bd7756' if short else '747374')
    lining=('Tweed','502223' if short else '252231')
    collar=('Tweed','874438' if short else '514f49')
    def torso(s,u,t):
        # Each front edge carries its own folds. Gather the neckline at a single hook.
        drape=smooth(.14,.95,t)
        flare=smooth(.56,1,t)
        gape=(.65 if short else .84)*(1-smooth(.04,.39,t))+.32*flare
        gape+=.12*sin(t*5+sign)*s-.095
        a=gape+(pi-gape)*u
        r=w*(.39+.51*smooth(.01,.2,t)-.14*smooth(.18,.42,t)+.25*drape)
        fold=(.024*sin(6*a+.87*sin(4*t)+s*1.6)+.011*cos(10*a+2*t+s)+.006*sin(17*a+sin(9*t)))
        fold*=.25+.75*smooth(.04,.38,t)
        fold+=.012*sin(35*t-6*a+s)*exp(-((t-.32)*6)**2)
        px=x+.038*sign*sin(4*t+.21)+s*(r+.48*fold)*sin(a)
        py=1.834-length*t-(.033*sign*s+.023*sin(4*a+sign))*smooth(.01,.7,t)
        py-=.028*(1-u)**9+.036*sin(a)**2*exp(-((t-.11)*8)**2)
        pz=.196+(.064+.021*sin(pi*t)+fold)*cos(a)+.027*sin(4*t+s*.4)
        pz+=.012*s*(1-u)**8
        return V((px,py,pz))
    # Lining and hook visible inside the open collar.
    def inside(u,v):
        return V((x+(u-.5)*w*(.66+.69*smooth(0,.46,v))+.022*sign*sin(v*2.33),
                  1.829-.55*v-.021*sin(pi*u),.207+.013*sin(11*u+v)+.009*cos(7*v+4*u)))
    grid(('Tweed','573831' if short else '524339'),18,18,inside,True)
    # Inner facing, hanger loop and worn label.
    seam(lining,lambda u:inside(u,0)+Z*.003,.004)
    for side in [-1,1]:
        seam(hide,lambda t:V((x+.036*side*t,1.874-.098*t,.199+.04*t)),.005)
    tag=inside(.5,.177)+Z*.019
    box(('Tweed','987453'),tag,(.049,.023,.003),.001)
    for j in range(2):
        box(lining,tag+Z*.002+Y*(.003-.006*j),(.031-.01*j,.0018,.0009),.0003)
    tube(gold,[(x,1.79,.156),(x,1.864,.154),(x,1.899,.165),(x,1.90,.192),(x,1.87,.21)],.005)
    for s in [-1,1]:
        def front(u,t):
            return torso(s,u,t)
        grid(wool,32,47,front,s>0)
        grid(lining,4,40,lambda u,v:front(.036*u,v)+Z*(.002+.004*sin(pi*u)),s>0)
        seam(braid,lambda v:front(.011,v)+Z*.005,.0012,44)
        seam(wool,lambda u:front(u,.997),.003,44)
        # Standing collar and rolled notched lapels, bound with narrow piping.
        def lapel(u,v):
            width=(.187-.119*v)*(1-.43*exp(-((v-.26)/.035)**2))
            R=front(width*u,.018+.345*v+.063*u*(1-v))
            R.z+=.016+.021*sin(pi*u)*(1-v)+.03*(1-v)
            R.x-=s*.021*(1-u)*(1-v)
            R.y+=.018*(1-u)*(1-v)
            return R
        grid(collar,9,28,lapel,s>0)
        seam(braid,lambda t:lapel(1,t),.0018,28)
        seam(collar,lambda u:lapel(u,0),.004,10)
        def neck(u,v):
            p=front(.019+.916*u,.016+.094*v)
            p.y+=.033*(1-v)-.034*sin(pi*u)-.019*(s==sign)
            p.z+=.01+.047*cos(u*pi/2)+.014*sin(pi*v)
            p.x+=s*.014*sin(u*pi)
            return p
        grid(collar,24,7,neck,s>0)
        seam(braid,lambda u:neck(u,0),.002)
        seam(silk,lambda u:neck(u,1),.003)
        # Diagonal pocket with a separate flap and welt.
        def pocket(u,v):
            return front(.069+.245*u,.587-.073*u+.053*v)+Z*(.009+.012*v)
        grid(collar,14,4,pocket,s>0)
        seam(lining,lambda u:pocket(u,1),.003,16)
        seam(braid,lambda u:pocket(u,.89),.001,16)
        if s==1:
            for j in range(3 if short else 4):
                p=front(.038,.371+j*.111)+Z*.004
                stud(p,.016,black)
                ring(gold,p+.006*Z,.012,.0015,n=14)
                for k in [-1,1]:
                    stud(p+X*k*.003+Z*.009,.0022,braid,6)
        else:
            for j in range(3 if short else 4):
                p=front(.054,.378+j*.111)+Z*.005
                tube(silk,[p-X*.012,p+X*.01],.0022)
        # Flattened, twisted sleeves. Wrinkles accumulate at the inside of the elbow.
        def sleeve(u,v):
            a=u*tau+.9*v*s
            cuff=.012*s*sin(3.5*v)
            h=.625 if short else .758
            reach=.15+.31*smooth(0,.23,v)
            hanging=.355 if s==sign else .17
            cx=x+s*w*(.46+reach+.071*sin(v*pi)-hanging*v*v)+sign*.025
            cy=1.738-v*h-.068*(s==sign)
            cz=.191+.114*v+.039*v*v+.027*sin(4*v+s)-.008*s
            dent=exp(-((v-.57)*5)**2)
            r=.014+.058*smooth(-.01,.18,v)-.032*v
            r+=.009*sin(4*a+v*6)+.008*dent*sin(38*v+4*sin(a)+s)+.004*sin(a*7+3*v)
            r*=.87 if short else 1.
            return V((cx+sin(a)*r,cy+v*(.023*sin(a+.3)+cuff),cz+cos(a)*r*(.84-.41*v)))
        grid(wool,22,33,sleeve,True)
        seam(silk,lambda v:sleeve(.127,v),.0023,33)
        def cuff(u,v):
            return sleeve(u,.893+v*.107)+.005*V((sin(tau*u+.9*s),0,cos(tau*u+.9*s)))
        grid(collar,22,4,cuff,True)
        for t in [.02,.93]:
            seam(lining,lambda u:cuff(u,t),.0024,22)
        grid(silk,22,2,lambda u,v:sleeve(u,1-v*.06)-.008*V((sin(tau*u+.9*s),0,cos(tau*u+.9*s))),False)
        stud(cuff((-.9*s/tau)%1,.54),.009,black)
    if short:
        # A narrow woven scarf, folded twice, with uneven tassels.
        yarn=('Tweed','9c794f')
        stripe=('Tweed','553328')
        def tail(u,v):
            return V((x-.071-.05*sin(v*2.67)+u*.092+.012*sin(9*v),1.75-.606*v+.035*u*v,
                      .348+.011*sin(2*pi*v)+.01*sin(11*u+3*v)+.041*smooth(.46,.79,v)))
        grid(yarn,16,29,tail,True)
        for t in [.73,.786,.81,.925]:
            grid(stripe,16,1,lambda u,v:tail(u,t+.011*v)+Z*.001,True)
        for i in range(18):
            p=tail(i/17,1)
            tube(yarn,[p,p-Y*.017+X*.004,p-Y*random.uniform(.036,.07)+X*random.uniform(-.01,.012)],.0019,4)
        # Fold the scarf over the shoulder towards the back of the collar.
        for s in [-1,1]:
            def wrap(u,v):
                return V((x+s*(.118+.013*sin(pi*u)),1.846-.067*v+.028*sin(pi*u),
                          .28-.147*u+.009*sin(4*pi*v+5*u)))
            grid(yarn,9,8,wrap,s<0)
        for j in range(2):
            def loop(u,v):
                return V((x-.123+.236*u,1.846-.067*v-.072*sin(pi*u)-j*.037+.018*cos(5*u+j),
                          .276+.105*sin(pi*u)+.009*sin(4*pi*v+5*u)+.015*j))
            grid(yarn,25,10,loop,True)
            seam(stripe,lambda u:loop(u,.96),.002)


def hall_tree():
    for k in [-1,0,1]:
        c=V((.464*k,1.159,.019))
        box(dark,c,(.46,1.493,.047))
        box(wood,c+Z*.029,(.375,1.326,.028),.007)
        frame(edge,c+Z*.05,.362,1.319,.012,.016)
        frame(dark,c+Z*.041,.391,1.35,.018,.022)
        for side in [-1,1]:
            turn(wood,c+side*X*.21+Z*.047,Y,[(-.724,.012),(-.693,.017),(.693,.017),(.724,.012)],10)
        for j in [-1,1]:
            box(dark,c+Y*j*.714+Z*.035,(.41,.041,.032))
    for h,w,d,m in [(.37,1.545,.459,dark),(.385,1.57,.464,wood),(.405,1.58,.466,edge),
                     (1.957,1.52,.124,dark),(1.981,1.57,.17,wood),(2.013,1.61,.405,edge),(2.049,1.634,.429,dark)]:
        box(m,(0,h,d*.5),(w,.032 if m!=edge else .012,d),.006)
    for i in range(-2,3):
        c=V((i*.313,1.879,.088))
        stud(c,.041,black)
        ring(gold,c+Z*.018,.033,.004,n=18)
        for side in [-1,1]:
            screw(c+X*side*.026+Z*.023)
        for path in [[(0,.019),(-.043,.06),(-.051,.09),(-.042,.11),(-.014,.119),(.009,.117)],
                     [(.008,.018),(.066,.046),(.081,.073),(.081,.087)]]:
            tube(gold,[c+Y*y+Z*z for y,z in path],.009)
            stud(c+Y*path[-1][0]+Z*path[-1][1],.016)
    for side in [-1,1]:
        for z in [.059,.397]:
            c=V((.692*side,0,z))
            turn(wood,c,Y,[(0,.046),(.019,.049),(.028,.036),(.045,.049),(.084,.037),(.106,.038),(.128,.05),(.147,.047),(.167,.032),(.196,.028),(.281,.043),(.291,.046),(.311,.034),(.34,.045),(.354,.042)],16)
            for y in [.033,.145,.293]:
                ring(gold,c+Y*y,.044,.003,Y,16)
        for h in [.117,.335]:
            box(dark,(side*.695,h,.222),(.066,.049,.386))
        tube(black,[(.697*side,1.714,.04),(.697*side,1.76,.127),(.697*side,1.963,.345),(.697*side,2.02,.365)],.016)
    # One continuous apron at front and back. No duplicate faces under the seat.
    for z in [.035,.401]:
        box(wood,(0,.332,z),(1.41,.061,.056),.005)
    for i in range(5):
        box(wood,(0,.123,.064+.078*i),(1.35,.022,.062),.006)
    box(edge,(0,.313,.431),(1.327,.009,.013))
    for j in range(25):
        stud((.053*(j-12),.343,.43),.006,gold,8)
    # Buttoned leather, welt and nailheads.
    def pad(u,v):
        r=u*7
        s=v*2
        dip=sin(pi*r)**2*sin(pi*s)**2
        side=max(abs(2*u-1)**12,abs(2*v-1)**8)
        return V(((u-.5)*1.504,.469+.011*sin(pi*r)**2+.009*sin(pi*s)**2-.032*dip-.044*side,
                  .073+.37*v))
    box(hide,(0,.422,.258),(1.496,.024,.364),.008)
    grid(hide,70,20,pad,True)
    # Fold the leather under the welt instead of leaving an open lip between studs.
    for side in [0,1]:
        grid(hide,70,1,lambda u,v: pad(u,side).lerp(V(((u-.5)*1.5,.413,.074+.368*side)),v),bool(side))
        grid(hide,20,1,lambda u,v: pad(side,u).lerp(V(((side-.5)*1.5,.413,.074+.368*u)),v),not side)
    for j in range(7):
        for k in range(2):
            turn(hide,pad((j+.5)/7,(k+.5)/2),Y,[(0,.012),(.005,.01),(.007,0)],10)
    for v in [0,1]:
        seam(hide,lambda u:pad(u,v),.005,70)
    for s in [0,1]:
        seam(hide,lambda v:pad(s,v),.005,20)
    for j in range(36):
        stud(((j-17.5)*.041,.425,.443),.0046,gold,7)
    coat(False)
    coat(True)


def plate(c,w,h,index):
    a,b=[(.002,.497),(.502,.763),(.768,.998)][index]
    grid(('Print','ffffff'),4,3,lambda u,v:V(c)+X*w*(u-.5)+Y*h*(.5-v),True,
         lambda u,v:(.003+.994*u,1.-(a+v*(b-a))))

def panel():
    c=V((1.09,1.617,.078))
    enamel=('Enamel','41524d')
    recess=('Enamel','19201d')
    china=('China','998565')
    box(dark,V((1.09,1.617,-.063)),(.419,.563,.118),.009)
    # Riveted mounting flange, enclosure, folded door, vents on the side.
    box(black,c-Z*.072,(.431,.581,.023),.008)
    box(recess,c-Z*.007,(.392,.543,.152),.013)
    box(enamel,c+Z*.077,(.398,.555,.032),.012)
    frame(recess,c+Z*.092,.355,.511,.006,.005)
    frame(enamel,c+Z*.095,.348,.504,.006,.005)
    for s in [-1,1]:
        for t in [-1,1]:
            screw(c+V((.164*s,.24*t,.094)),.006)
        for i in range(6):
            d=c+V((s*.196,.134-i*.023,-.005))
            box(black,d,(.003,.011,.092))
            box(enamel,d+Y*.005,(.011,.006,.095))
        hinge=c+V((-.195,.157*s,.093))
        turn(black,hinge,Y,[(-.049,.011),(.049,.011)])
        for k in [-1,1]:
            turn(gold,hinge+Y*k*.033,Y,[(-.013,.012),(.013,.012)])
    # Oxidation under the upper lip and along the bottom seam.
    rust=('Enamel','7b442b')
    for j in range(50):
        x=random.uniform(-.167,.167)
        y=random.choice([-.247,.246]) + random.uniform(-.005,.005)
        h=random.uniform(.001,.019)
        r=random.uniform(.00045,.0022)
        grid(rust,2,2,lambda u,v:c+V((x+r*(2*u-1)*(1-.99*v),y-h*v,.0936)),True)
    # Varnished Bakelite meter housing, enamel face, needle and adjustment screw.
    d=c+V((0,.105,.106))
    box(black,d,(.29,.184,.042),.014)
    frame(('Brass','866945'),d+Z*.025,.24,.12,.007,.012)
    frame(recess,d+Z*.027,.225,.108,.006,.012)
    plate(d+Z*.026,.231,.113,0)
    p=d+V((0,-.049,.03))
    tube(('Enamel','631d11'),[p,p+V((-.082,.053,.001))],.00145)
    stud(p,.008,black)
    screw(p-Y*.026,.007)
    for s in [-1,1]:
        for t in [-1,1]:
            screw(d+V((.13*s,.074*t,.021)),.0043)
    plate(c+V((0,.222,.095)),.156,.04,1)
    for s in [-1,1]:
        screw(c+V((s*.084,.221,.094)),.004)
    # Porcelain screw fuses in a recessed black bakelite block.
    p=c+V((-.047,-.065,.101))
    box(recess,p,(.218,.126,.02),.008)
    for s in [-1,1]:
        f=p+X*s*.052
        turn(black,f,Z,[(0,.049),(.018,.049),(.027,.043),(.029,0)],24)
        ring(gold,f+Z*.025,.04,.003)
        turn(china,f,Z,[(.027,.034),(.039,.032),(.045,.038),(.064,.037),(.07,.032),(.071,.016),(.068,.014),(.068,0)],32)
        for k in range(16):
            a=tau*k/16
            q=f+V((sin(a)*.037,cos(a)*.037,.046))
            tube(china,[q,q+Z*.017],.0023,5)
        stud(f+Z*.068,.011,black)
        stud(f+Z*.074,.006,('China','732519' if s>0 else 'b28d53'))
    # Toggle and its oval bezel.
    t=c+V((.119,-.058,.095))
    box(black,t,(.067,.114,.018))
    for s in [-1,1]:
        screw(t+Y*.047*s+Z*.009)
    ring(gold,t+Z*.009,.023,.004)
    tube(gold,[t+Z*.009,t+Z*.058-Y*.029],.008)
    tube(black,[t+Z*.037-Y*.018,t+Z*.069-Y*.037],.014)
    for i in range(4):
        p=c+V((-.086,-.166-.019*i,.094))
        box(recess,p,(.131,.012,.005))
        box(enamel,p+V((0,.005,.003)),(.133,.007,.012))
    plate(c+V((.081,-.192,.096)),.132,.046,2)
    for i in [-1,1]:
        p=c+V((i*.065,.265,-.042))
        turn(black,p,Y,[(0,.019),(.032,.018),(.043,.012),(.912,.012)])
        for h in [.03,.318,.696]:
            turn(gold,p+Y*h,Y,[(-.012,.016),(.012,.016)],12)
            box(black,p+Y*h-Z*.013,(.061,.019,.029))

def door_hardware():
    # Mounts are exported in the same coordinate system as the door frame.
    for x,y in [(.28,.786),(.328,.893)]:
        p=V((x,y,-.069))
        turn(black,p,Z,[(-.02,.032),(.004,.032),(.007,.029),(.009,0)],24)
        ring(gold,p+Z*.007,.026,.003)
        turn(gold,p,Z,[(.01,.018),(.016,.019),(.019,.016),(.02,0)])
        for k in range(3):
            a=k*tau/3
            screw(p+V((.022*sin(a),.022*cos(a),.01)),.0033)
    p=V((.313,1.005,-.068))
    box(black,p,(.065,.131,.017),.008)
    box(gold,p+Z*.009,(.057,.115,.007),.005)
    for s in [-1,1]:
        screw(p+V((0,s*.047,.013)),.004)
    ring(black,p+Z*.014,.021,.002)
    stud(p+Y*.009+Z*.013,.008,black)
    box(black,p+V((0,-.008,.014)),(.009,.024,.004))
    eye=V((0,1.538,-.05))
    turn(gold,eye,Z,[(-.085,.022),(0,.025),(.003,.027),(.011,.023),(.015,0)],24)
    ring(black,eye+Z*.013,.015,.003)
    stud(eye+Z*.013,.012,('China','14100c'))

    # Deep mortise plate, entry hole at the far end, sliding bolt with a bail.
    c=V((.278,1.357,-.017))
    box(black,c-Z*.036,(.201,.051,.098),.006)
    box(gold,c+Z*.014,(.199,.051,.013),.006)
    frame(('Brass','674029'),c+Z*.021,.159,.023,.004,.005)
    box(black,c+Z*.022,(.145,.011,.004))
    stud(c+X*.061+Z*.021,.011,black)
    for s in [-1,1]:
        screw(c+X*s*.091+Z*.021,.005)
    start=c-X*.052+Z*.026
    turn(gold,start,Z,[(0,.014),(.006,.015),(.009,.008),(.019,.008),(.021,.003)],18)
    ring(gold,start+Z*.023,.009,.0029,Y,16)

def chain():
    start=V((.226,1.357,.009))
    end=V((.506,1.36,.083))
    box(black,end,(.048,.114,.016),.006)
    box(gold,end+Z*.009,(.043,.101,.008),.003)
    for s in [-1,1]:
        screw(end+Y*s*.036+Z*.013,.006)
    ring(gold,end+Z*.018,.013,.004,Y)
    a=start+Z*.023
    b=end+Z*.021
    # Place links by arc length so gravity does not stretch links near the ends.
    def arch(t):
        return a.lerp(b,t)-Y*(.441*t*(1-t))+Z*(.029*sin(pi*t))
    pts=[arch(i/200) for i in range(201)]
    dist=np.cumsum([0]+[(p-q).length for p,q in zip(pts,pts[1:])])
    links=20
    step=float(dist[-1])/links
    for k in range(links):
        t=np.interp(step*(k+.5),dist,np.arange(201)/200.)
        tangent=(arch(t+.001)-arch(t-.001)).normalized()
        side=tangent.cross(Z).normalized()
        twist=.44+(k%2)*pi/2+.18*sin(6*t)
        up=side*cos(twist)+side.cross(tangent)*sin(twist)
        half=step*.5+.0024
        path=[]
        for j in range(21):
            angle=tau*j/20
            path.append(arch(t)+half*cos(angle)*tangent+.0067*sin(angle)*up)
        tube(('Link','bd945e' if k%3 else '987345'),path,.0026,7)
    casing()


def casing():
    # Recess the back into the plaster. Keep the original chain anchor at z=.083.
    stain=('Oak','573823')
    walnut=('Oak','71452c')
    bead=('Oak','98623b')
    for side in [-1,1]:
        def stile(mat,x,lo,hi,z,w,d,bevel=.003):
            box(mat,(side*x,(lo+hi)*.5,z),(w,hi-lo,d),bevel)
        stile(stain,.520,.005,2.421,-.031,.124,.194,.005)
        stile(walnut,.516,.009,1.909,.067,.091,.017)
        stile(dark,.461,.001,1.91,.038,.026,.084)
        stile(dark,.578,.008,2.411,.067,.022,.026)
        stile(bead,.556,.018,1.905,.072,.013,.021)
        stile(walnut,.477,.008,1.902,.069,.018,.022)
        for x,r,z,mat in [(.466,.006,.079,stain),(.486,.003,.076,bead),
                          (.544,.004,.076,stain),(.561,.007,.079,walnut),(.578,.004,.081,bead)]:
            turn(mat,(side*x,0,z),Y,[(.182,r), (1.904,r)],14)
        # Low stepped plinth and a small fluted capital beneath the lintel.
        for lo,hi,z,w,depth,mat in [(.006,.16,.072,.142,.061,stain),(.16,.178,.081,.143,.049,walnut),
                (.178,.19,.075,.135,.035,bead),(1.812,1.824,.078,.124,.029,walnut),
                (1.824,1.877,.069,.132,.041,stain),(1.877,1.894,.076,.14,.043,walnut),
                (1.894,1.904,.078,.147,.051,bead)]:
            stile(mat,.521,lo,hi,z,w,depth)
        for j in range(-3,4):
            turn(walnut,(side*(.521+.014*j),1.85,.088),Y,[(-.024,.001),(-.02,.005),(.02,.005),(.024,.001)],10)
    # Continuous lintel with a dark recessed field and a turned bead under the crown.
    box(stain,(0,1.952,-.025),(1.202,.098,.202),.005)
    box(walnut,(0,1.95,.074),(1.165,.058,.019),.004)
    for y,w,d,h,m in [(1.912,1.215,.114,.014,dark),(1.921,1.209,.106,.009,bead),
                      (1.979,1.198,.102,.012,dark),(1.990,1.222,.117,.013,walnut),
                      (2.002,1.246,.13,.014,stain)]:
        box(m,(0,y,d/2),(w,h,d),.003)
    for side in [-1,1]:
        turn(bead,(0,1.95+side*.018,.084),X,[(-.569,.0025),(.569,.0025)],10)


if __name__=='__main__':
    if 'fittings' not in sys.argv:
        start()
        hall_tree()
        export('wardrobe')
    if 'wardrobe' not in sys.argv:
        start()
        panel()
        chain()
        export('fittings')
        if 'casing' not in sys.argv:
            start()
            door_hardware()
            export('door_mounts')
