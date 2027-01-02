import bpy, sys, math, json, os, collections, bmesh
import numpy as np
from mathutils import Vector
from math import sqrt

source, dest, variant = sys.argv[-3:]
old=variant=='artesanal'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
def groups(o):
    coords=[o.matrix_world@v.co for v in o.data.vertices]
    parent=list(range(len(coords)))
    def root(x):
        while parent[x]!=x: parent[x]=parent[parent[x]]; x=parent[x]
        return x
    def join(x,y):
        a,b=root(x),root(y)
        if a!=b:parent[b]=a
    seen={}
    for i,c in enumerate(coords):
        k=tuple(round(x,5) for x in c)
        if k in seen:join(i,seen[k])
        else:seen[k]=i
    for e in o.data.edges:join(*e.vertices)
    g=collections.defaultdict(list)
    for i in range(len(coords)):g[root(i)].append(i)
    return sorted(g.values(),key=len,reverse=True)
def plane(c):
    return np.array([-c.x,-c.y,c.z] if old else [-c.y,c.x,c.z])
def center(o,ids):
    return np.mean([plane(o.matrix_world@o.data.vertices[i].co) for i in ids],axis=0)
rod=next(o for o in objs if 'rod_0' in o.name) if old else objs[0]
g=groups(rod)
shaft=np.array([plane(rod.matrix_world@rod.data.vertices[i].co) for i in g[0]])
# Robustly estimate the centerline by aggregating narrow longitudinal slices.
smin,smax=shaft[:,1].min(),shaft[:,1].max()
points=[]
for a,b in zip(np.linspace(smin,smax,43)[:-1],np.linspace(smin,smax,43)[1:]):
    p=shaft[(shaft[:,1]>=a)&(shaft[:,1]<=b)]
    if len(p)>4:points.append([(a+b)/2,(p[:,2].min()+p[:,2].max())/2])
points=np.array(points)
poly=np.polynomial.Polynomial.fit(points[:,0],points[:,1],5 if old else 3)
dpoly=poly.deriv()
s_grid=np.linspace(smin-.05,smax+.05,3000)
d=np.sqrt(1+dpoly(s_grid)**2)
arc=np.r_[0,np.cumsum((d[1:]+d[:-1])*.5*np.diff(s_grid))]
grip=.095 if old else -.81
grip_arc=np.interp(grip,s_grid,arc)
scale=2.05/(np.interp(smax,s_grid,arc)-np.interp(smin,s_grid,arc)) if old else 1.
xcenter=(shaft[:,0].min()+shaft[:,0].max())/2
def transform(p, anchor=None):
    x,s,z=p
    if anchor is None:
        u=float(s)
        # closest section in the curve plane, preserving the radius and UVs
        for _ in range(5):
            slope=dpoly(u)
            u-=((u-s)+(poly(u)-z)*slope)/(1+slope*slope+(poly(u)-z)*dpoly.deriv()(u))
    else:u=anchor
    slope=dpoly(u); norm=sqrt(1+slope*slope)
    y=np.interp(u,s_grid,arc)-grip_arc+((s-u)+(z-poly(u))*slope)/norm
    h=((z-poly(u))-(s-u)*slope)/norm
    return Vector(((x-xcenter)*scale,y*scale,h*scale))
def god(v):return [round(v.x,7),round(v.z,7),round(-v.y,7)]
guide_centers=[]; crank_center=None; spool_center=None
specs=[]
if old:
    for o in objs:
        nm=o.name
        gs=groups(o)
        if 'MetalSquare3' in nm:
            # Three ring openings, including two small tip fittings.
            for i in [1,3,2]:
                c=center(o,gs[i]); guide_centers.append(transform(c,c[1]))
        if 'RoleStaff' in nm:
            # crank axis intersects the reel hub, not the crank handle
            c=center(o,list(range(len(o.data.vertices))))
            crank_center=transform(np.array([c[0],.248,.010]),.248)
        if nm=='LowPolyRod_Role_0':
            c=center(o,list(range(len(o.data.vertices))))
            spool_center=transform(np.array([c[0],.248,.003]),.248)
        for i,ids in enumerate(gs):
            c=center(o,ids)
            if 'Rope' in nm and i==0: continue
            tag='shaft' if o==rod else ('crank' if 'RoleStaff' in nm or 'HandStaff' in nm else ('guide' if 'MetalSquare' in nm else 'grip'))
            a=None if tag=='shaft' else (.248 if ('Role' in nm or 'HandStaff' in nm or 'Rope' in nm or 'MetalLong' in nm) else (grip if 'Bandage' in nm else c[1]))
            specs.append((o,ids,tag,a))
else:
    for i in [29,30,31,32,33,34,28,17]:
        c=center(rod,g[i]);guide_centers.append(transform(c,c[1]))
    crank_center=transform(np.array([-.005,-.6108,.0812]),-.59)
    spool_center=transform(np.array([.005,-.57,.1]),-.59)
    for i,ids in enumerate(g):
        if i in [3,15,16,20,21,22,26]:continue
        c=center(rod,ids)
        tag='shaft' if i==0 else ('crank' if i in [23,24,27] else ('guide' if i in list(range(8,15))+[17]+list(range(28,35)) else 'grip'))
        a=None if tag=='shaft' else (c[1] if tag=='guide' or i in [4,5,6,7] else -.59)
        specs.append((rod,ids,tag,a))
# Collect transformation and tag per vertex, bake coordinates in asset local space.
info={}
for o,ids,tag,a in specs:
    world=o.matrix_world.copy()
    for i in ids:info.setdefault(o,{})[i]=(transform(plane(world@o.data.vertices[i].co),a),tag,a)
mesh_objects=[]
for o in objs:
    if o not in info:
        bpy.data.objects.remove(o,do_unlink=True);continue
    o.parent=None; o.matrix_world.identity()
    # use bmesh custom original ID to preserve mapping after deleting unwanted geometry
    bm=bmesh.new();bm.from_mesh(o.data)
    bm.verts.ensure_lookup_table()
    layer=bm.verts.layers.int.new('original_id')
    for v in bm.verts:v[layer]=v.index
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v[layer] not in info[o]],context='VERTS')
    tags=[]
    for v in bm.verts:
        v.co=info[o][v[layer]][0]
    bm.verts.index_update()
    tags=[None]*len(bm.verts)
    for v in bm.verts: tags[v.index]=info[o][v[layer]]
    bm.verts.layers.int.remove(layer)
    bm.to_mesh(o.data);bm.free();o.data.update()
    mesh_objects.append((o,tags))
    # ensure transform identity after clearing parent
    o.matrix_world.identity()
for o in list(bpy.context.scene.objects):
    if o.type!='MESH':bpy.data.objects.remove(o,do_unlink=True)
# straight rod flexible section starts just above reel, exact grip remains fixed
flex_start=transform(np.array([xcenter,.34 if old else -.43,poly(.34 if old else -.43)]))[1]
tip=transform(np.array([xcenter,smax,poly(smax)]))[1]
butt=transform(np.array([xcenter,smin,poly(smin)]))[1]
guide_centers.sort(key=lambda v:v.y)
N=12
heads=np.linspace(flex_start,tip,N+1)
arm=bpy.data.armatures.new('RodSkeleton'); rig=bpy.data.objects.new('RodRig',arm)
bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig
rig.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
b=arm.edit_bones.new('Grip');b.head=(0,butt,0);b.tail=(0,flex_start,0)
prev=b
for i in range(N):
    b=arm.edit_bones.new('Flex_%02d'%i);b.head=(0,heads[i],0);b.tail=(0,heads[i+1],0);b.parent=prev;b.use_connect=True;prev=b
b=arm.edit_bones.new('Crank');b.head=crank_center;b.tail=crank_center+Vector((0,.055,0));b.parent=arm.edit_bones['Grip']
bpy.ops.object.mode_set(mode='OBJECT')
# Linear interpolation between joint origins. Use constant guide weight shared with shaft at its attachment.
names=['Grip']+['Flex_%02d'%i for i in range(N)]
def weights(y,tag):
    if tag=='crank':return [('Crank',1)]
    if tag=='grip' or y<=flex_start:return [('Grip',1)]
    p=(y-flex_start)/(tip-flex_start)*N
    i=int(p); w=p-i
    # first interval interpolates Grip->Flex_00, last interval is Flex_10->Flex_11
    i=max(0,min(N-1,i));w=max(0,min(1,w)) if p<N else 1.
    return [(names[i],1-w),(names[i+1],w)]
for o,tags in mesh_objects:
    o.parent=rig
    o.matrix_parent_inverse.identity()
    mod=o.modifiers.new('Rod skin','ARMATURE');mod.object=rig
    vg={n:o.vertex_groups.new(name=n) for n in [*names,'Crank']}
    # All vertices of a given rigid guide use same skinning weights at its longitudinal center.
    by_anchor={}
    for i,(co,tag,a) in enumerate(tags):
        y=co.y
        if tag=='guide':
            if a not in by_anchor:by_anchor[a]=transform(np.array([xcenter,a,poly(a)]),a).y
            y=by_anchor[a]
        for n,w in weights(y,tag):
            if w>1e-6:vg[n].add([i],float(w),'REPLACE')
# Add locator metadata: position + weights for exactly same skin deformation as the mesh.
def marker(v,tag):
    return {'position':god(v),'weights':[[n,round(w,7)] for n,w in weights(v.y,tag) if w>1e-6]}
meta={'name':'Artesanal' if old else 'Esportiva','length':round(tip-butt,4),'flex_start':round(flex_start,5),'tip':round(tip,5),
      'spool':marker(spool_center,'grip'),'guides':[marker(v,'guide') for v in guide_centers],
      'source_license':'CC BY 4.0' if old else 'CC0 1.0'}
# Save Blender editable source (pack textures).
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(dest,'source',variant+'.blend'))
bpy.ops.export_scene.gltf(filepath=os.path.join(dest,'assets',variant+'.glb'),export_format='GLB',export_apply=False,export_skins=True,export_animations=False)
with open(os.path.join(dest,'assets',variant+'.json'),'w') as f:json.dump(meta,f,indent=2)
print('OUTPUT',json.dumps(meta))
