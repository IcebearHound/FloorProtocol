"""Packing for the optical puppets. One indexed surface per movable part.
All design coordinates are millimetres, +Y up, +Z towards the visitor.
"""
import json
import struct
import numpy as np
from math import pi
from mathutils.bvhtree import BVHTree

SKIN, LIP, HORN, PITH, THREAD, HAIR, EYE, GLINT, SACK, GOLD, TAPE, CORD, NAIL, INK = range(14)
X,Y,Z=np.eye(3)


def unit(a):
    return a/np.maximum(1.e-10,np.linalg.norm(a,axis=-1,keepdims=True))


def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2.*t)


def mix(a,b,t):
    return np.asarray(a)+(np.asarray(b)-np.asarray(a))*np.asarray(t)[...,None]


def shade(c,k):
    return np.asarray(c)*np.asarray(k)[...,None]


def blot(x,y,r,s):
    return np.exp(-np.square(x/r)-np.square(y/s))


def tint(p,amplitude=1.):
    x,y,z=p.T
    return (np.sin(.188*x+.23*z+np.cos(y*.179))*.5+np.sin(.412*y-.23*x+.303*z)*.24+
            np.cos(.4*x+.276*y+z*.62)*.16+np.cos(x*3.11+y*1.53-z*1.96)*.10)*amplitude


def norms(p,f):
    m=p[f]
    n=np.cross(m[:,1]-m[:,0],m[:,2]-m[:,0])
    a=np.column_stack([np.bincount(f.ravel(),v.repeat(3),minlength=len(p)) for v in n.T])
    return unit(a)


def occlusion(p,f,radius=24.,samples=18):
    # Sample short rays in the normal hemisphere. This stays on the model,
    # including in rooms where monster shadows are deliberately disabled.
    bvh=BVHTree.FromPolygons(p.tolist(),f.tolist(),all_triangles=True)
    n=norms(p,f)
    u=unit(np.cross(n,[.257,.632,.806]))
    v=np.cross(n,u)
    start=(p+n*.085).tolist()
    result=np.zeros(len(p))
    for i in range(samples):
        q=(i+.5)/samples
        theta=2.399963*i
        toward=np.sqrt(1.-q)*n+np.sqrt(q)*(np.cos(theta)*u+np.sin(theta)*v)
        for j,(a,b) in enumerate(zip(start,toward.tolist())):
            distance=bvh.ray_cast(a,b,radius)[3]
            if distance is not None:
                result[j]+=1./(1.+(distance/(radius*.54))**2)
    return 1.-.81*result/samples


def compact(p,f):
    take,indices=np.unique(f.ravel(),return_inverse=True)
    return p[take],indices.reshape(-1,3),take


def grid(n,m,wrap=True):
    rows=np.arange(n*m).reshape(n,m)
    a=rows[:-1] if wrap else rows[:-1,:-1]
    b=np.roll(rows[:-1],-1,axis=1) if wrap else rows[:-1,1:]
    return np.stack((a,b,b+m,a,b+m,a+m),axis=-1).reshape(-1,3)


def spline(points,t):
    a=np.asarray(points,float)
    w=t*(len(a)-1)
    i=np.minimum(w.astype(int),len(a)-2)
    t=(w-i)[:,None]
    a=np.vstack([2*a[0]-a[1],a,2*a[-1]-a[-2]])
    b,c,d,e=(a[i+k] for k in range(4))
    return c+.5*t*((d-b)+t*((2*b-5*c+4*d-e)+t*(3*(c-d)+e-b)))


def pipe(points,radius,m,flat=1.):
    path=np.asarray(points,float)
    tangent=unit(np.gradient(path,axis=0))
    # Parallel transport avoids an axial flip on the way around an eyelid.
    side=[unit(np.cross(tangent[0],np.eye(3)[np.argmin(abs(tangent[0]))]))]
    for d in tangent[1:]:
        side.append(unit(side[-1]-np.dot(side[-1],d)*d))
    s=np.arange(m)*(2*pi/m)
    x,y=np.array(side),np.cross(tangent,side)
    ring=x[:,None]*np.cos(s)[None,:,None]+y[:,None]*np.sin(s)[None,:,None]*flat
    return (path[:,None]+np.asarray(radius)[...,None,None]*ring).reshape(-1,3)


class Clay:
    def __init__(self):
        self.parts=[]
        self.count=0

    def add(self,p,f,c,kind,delta=None):
        p=np.asarray(p,dtype=float).reshape(-1,3)
        if delta is None: delta=np.zeros_like(p)
        self.parts.append((p,np.asarray(f)+self.count,np.broadcast_to(c,p.shape),
                           np.broadcast_to(kind,len(p)),np.broadcast_to(delta,p.shape)))
        self.count+=len(p)

    def cord(self,points,radius,color,kind=THREAD,m=6,flat=1.,offset=None):
        n=len(points)
        p=pipe(points,radius,m,flat)
        tint=np.broadcast_to(color,(n,3)).repeat(m,axis=0)
        d=None if offset is None else np.broadcast_to(offset,(n,3)).repeat(m,axis=0)
        self.add(p,grid(n,m),tint,kind,d)

    def oval(self,at,rad,color,kind,m=14,n=10,offset=None):
        a,b=np.meshgrid(np.arange(m)*2*pi/m,np.linspace(-pi*.4999,pi*.4999,n))
        ring=np.stack((np.cos(b)*np.sin(a),np.sin(b),np.cos(b)*np.cos(a)),axis=2)
        p=np.asarray(at)+ring.reshape(-1,3)*rad
        self.add(p,grid(n,m),color,kind,offset)

    def layers(self):
        return [np.concatenate(v,axis=0) for v in zip(*self.parts)]


class Glb:
    def __init__(self):
        self.blob=bytearray()
        self.data={
            "asset":{"version":"2.0","generator":"Floor Protocol / creature workshop",
                     "copyright":"Human Base Meshes 1.4.1: Dan Ulrich, Paul Kotelevets / Blender Studio CC0. Character design, sculpts & surface: Floor Protocol."},
            "scenes":[{"nodes":[0]}],"scene":0,
            "nodes":[{"name":"Anatomy","children":[]}],"meshes":[],"accessors":[],"bufferViews":[],
            "materials":[{"name":"Patina","doubleSided":True,
                          "pbrMetallicRoughness":{"metallicFactor":0.,"roughnessFactor":.63}}]}

    def block(self,values,fmt,kind,normalized=False,bounds=False):
        a=np.ascontiguousarray(values,dtype=fmt)
        row={"buffer":0,"byteOffset":len(self.blob),"byteLength":a.nbytes}
        self.blob.extend(a.tobytes())
        self.blob.extend(bytes((-len(self.blob))%4))
        acc={"bufferView":len(self.data["bufferViews"]),"componentType":{"f":5126,"B":5121,"H":5123,"I":5125}[fmt],"count":len(a),"type":kind}
        if normalized: acc["normalized"]=True
        if bounds: acc.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        self.data["bufferViews"].append(row)
        self.data["accessors"].append(acc)
        return len(self.data["accessors"])-1

    def insert(self,name,part):
        p,f,c,kind,d=part.layers()
        normals=norms(p if name=="Wrist" or getattr(part,"transfer",False) else p+.38*d,f)
        # UV channels store a three-axis corrective pose and surface family.
        # Keep the vertex colour stride four-byte aligned, as required by glTF.
        rgba=np.column_stack((np.rint(255.*np.clip(c/255.,0.,1.)**2.2),np.full(len(c),255)))
        normals[np.linalg.norm(normals,axis=1)<.5]=Z
        attributes={"POSITION":self.block(p*.001,"f","VEC3",bounds=True),
                    "NORMAL":self.block(normals,"f","VEC3"),
                    "COLOR_0":self.block(rgba,"B","VEC4",True),
                    "TEXCOORD_0":self.block(.5+d[:,:2]/512.,"f","VEC2"),
                    "TEXCOORD_1":self.block(np.column_stack((.5+d[:,2]/512.,kind/32.)),"f","VEC2")}
        indices=self.block(f.ravel(),"H" if len(p)<65535 else "I","SCALAR")
        entry={"name":name,"primitives":[{"attributes":attributes,"indices":indices,"material":0}]}
        self.data["nodes"][0]["children"].append(len(self.data["nodes"]))
        self.data["nodes"].append({"name":name,"mesh":len(self.data["meshes"])})
        self.data["meshes"].append(entry)
        print("CAST",name,len(p),"vertices",len(f),"triangles")

    def write(self,path):
        self.data["buffers"]=[{"byteLength":len(self.blob)}]
        text=json.dumps(self.data,separators=(',',':')).encode()
        text+=b' '*((-len(text))%4)
        with path.open("wb") as out:
            out.write(struct.pack("<4s4I",b"glTF",2,28+len(text)+len(self.blob),len(text),0x4e4f534a))
            out.write(text)
            out.write(struct.pack("<I4s",len(self.blob),b"BIN\x00"))
            out.write(self.blob)
