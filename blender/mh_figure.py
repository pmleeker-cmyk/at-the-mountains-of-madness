"""Assemble a clothed MakeHuman figure (data only, CC0) in Blender."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy, numpy as np, mh_data as mh, math
from mathutils import Vector
TEX=os.path.join(mh.D,'textures/')
BM,BA=mh.load('base.pack'); TM,TA=mh.load('targets.pack')
def target(name):
    o,n,s=TM['targets'][name]; sl=slice(o,o+n)
    idx=np.cumsum(TA['idx'][sl].astype(np.int64))
    d=np.stack([(np.cumsum(TA[a+'lo'][sl].astype(np.int64)|(TA[a+'hi'][sl].astype(np.int64)<<8))&65535).astype(np.uint16).astype(np.int16) for a in 'xyz'],1)*s
    return idx,d
def shape(weights):
    p=BA['positions'].reshape(-1,3).astype(np.float64).copy()
    for k,w in weights.items():
        if w:
            i,d=target(k); np.add.at(p,i,d*w)
    return p
def fit(proxy,p):
    m,A=mh.load(proxy)
    r=A['refs'].reshape(-1,3); w=A['weights'].reshape(-1,3); o=A['offsets'].reshape(-1,3).astype(float)
    sc=np.array([abs(p[a][k]-p[b][k])/d for k,(a,b,d) in enumerate(m['scale'])]) if m.get('scale') else np.ones(3)
    return m,A,(p[r]*w[...,None]).sum(1)+o*sc,r,w
def faces(A,keep=None):
    fv=A['faceVerts']; fu=A['faceUVs']; n=A['faceSizes'] if 'faceSizes' in A else np.full(len(fv)//4,4)
    out=[];uv=[];o=0
    for k in map(int,n):
        f=list(map(int,fv[o:o+k])); u=list(map(int,fu[o:o+k])); o+=k
        g=[(a,b) for j,(a,b) in enumerate(zip(f,u)) if a not in f[:j]]
        if len(g)<3 or (keep is not None and not all(keep[a] for a,_ in g)): continue
        out.append([a for a,_ in g]); uv.append([b for _,b in g])
    return out,uv
SC=0.1
def bl(p,floor=0.0): # MH y-up, z-forward -> Blender z-up, facing -y
    return np.stack([p[:,0],-p[:,2],p[:,1]-floor],1)*SC
def mesh(name,pos,F,U,uvs,mat,smooth=True):
    used=sorted({v for f in F for v in f}); mp={v:i for i,v in enumerate(used)}
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(pos[v]) for v in used],[],[[mp[v] for v in f] for f in F]); 
    l=me.uv_layers.new(name='UVMap'); fl=[tuple(uvs[u]) for f in U for u in f]
    l.data.foreach_set('uv',np.array(fl,dtype=np.float32).ravel())
    me.materials.append(mat); me.shade_smooth() if smooth else None
    ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob); return ob,np.array(used)
def material(name,img,rough=.8,alpha=False,normal=None,color=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=rough
    if img:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img if os.path.isabs(img) else TEX+img,check_existing=True)
        nt.links.new(t.outputs[0],b.inputs['Base Color'])
        if alpha: nt.links.new(t.outputs[1],b.inputs['Alpha'])
    elif color: b.inputs['Base Color'].default_value=(*color,1)
    if normal:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(normal if os.path.isabs(normal) else TEX+normal,check_existing=True); t.image.colorspace_settings.name='Non-Color'
        n=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0],n.inputs['Color']); nt.links.new(n.outputs[0],b.inputs['Normal'])
    return m
def macro(age=.69,muscle=.5,weight=.5,height=.5):
    old=max(0,(age-.5)*2); yg=1-old; W={}
    for a,v in(('young',yg),('old',old)):
        W['macrodetails/caucasian-male-'+a]=v
        for mu,mv in(('averagemuscle',1-abs(muscle-.5)*2),('maxmuscle',max(0,muscle*2-1)),('minmuscle',max(0,1-muscle*2))):
            for we,wv in(('averageweight',1-abs(weight-.5)*2),('maxweight',max(0,weight*2-1)),('minweight',max(0,1-weight*2))):
                k=f'macrodetails/universal-male-{a}-{mu}-{we}'
                if v*mv*wv>0:
                    if k in TM['targets']: W[k]=v*mv*wv
                    else: print('missing',k)
    return W
def scene(cam,look,lens=50,res=(500,900),samples=24,out='o.png'):
    s=bpy.context.scene; c=bpy.data.cameras.new('c'); c.lens=lens; co=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(co); co.location=cam
    co.rotation_euler=(Vector(look)-Vector(cam)).to_track_quat('-Z','Y').to_euler(); s.camera=co
    s.render.engine='CYCLES'; s.cycles.samples=samples; s.cycles.use_denoising=True; s.render.resolution_x,s.render.resolution_y=res; s.render.filepath=out; bpy.ops.render.render(write_still=True)
def lights():
    w=bpy.data.worlds.new('w'); bpy.context.scene.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.35,.38,.42,1); w.node_tree.nodes['Background'].inputs[1].default_value=.6
    for loc,e,col,sz in(((1.6,-2.2,2.4),130,(1,.86,.7),1.2),((-2,-.6,2),60,(.6,.75,1),1),((0,2,2.2),60,(1,.9,.8),1)):
        l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=col; l.size=sz; o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector((0,0,1.1))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
