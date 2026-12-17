"""Retarget the neutral palm to each skin's wrist and its own finger binds."""
import numpy as np
from geometry import ease, normals, unit


def hand_limit(fit):
    # Three rigs carry lower stray hand weights up their jacket sleeves.
    return .09 if fit.key in ("Male_35", "Male_38", "Male_40") else .045


def cuffs(fit,p,f,w):
    """Remove the old mitts at the last complete forearm loop."""
    _, ids = np.unique(p.round(2),axis=0,return_inverse=True)
    ids = ids.ravel()
    keep = np.ones(len(f),bool)
    rings = np.zeros((len(p),2))
    for col,side in enumerate(("lefthand","righthand")):
        slots = [j for j,(_,_,_,name) in enumerate(fit.joints) if side in name.lower()]
        outside = (w[:,slots].sum(1)>hand_limit(fit))[f].all(1)
        ring = np.intersect1d(ids[f[outside]],ids[f[~outside]])
        assert len(ring)==6, (fit.key,side,len(ring))
        rings[np.isin(ids,ring),col] = 1.
        keep &= ~outside
    return keep,rings


def bridge(a,b):
    # Sew two loops with different edge counts in angular order.
    triangles = []
    i = j = 0
    while i<len(a) or j<len(b):
        x,y = a[i%len(a)], b[j%len(b)]
        if (i+1)*len(b) <= (j+1)*len(a):
            i += 1
            triangles.append((x,a[i%len(a)],y))
        else:
            j += 1
            triangles.append((x,b[j%len(b)],y))
    return np.array(triangles)


def forearm(mesh, ids, elbow, centre, basis, wrist, radius, sleeve):
    """Continue the palm section up the bare wrist; don't leave a sleeve flare."""
    # Keep the existing elbow but blend into the actual outline of this palm.
    q = (mesh.p[ids]-centre) @ basis.T
    offset = (elbow-centre) @ basis.T
    t = np.clip(q[:,1]/offset[1], 0., 1.)
    centreline = t[:,None]*offset
    lateral = q - centreline
    a = np.arctan2(lateral[:,2],lateral[:,0])
    b = np.arctan2(wrist[:,2],wrist[:,0])
    blend = np.interp(a, b, np.hypot(wrist[:,0],wrist[:,2]), period=np.pi*2)
    # The brachioradialis reaches its fullest just before the elbow.
    fore = ease(-.11,.81,t)
    breadth = radius + 2.7*np.sin(2.*a-1.) + 2.6*np.cos(a)
    distance = blend*(1.-fore) + breadth*fore + 1.1
    curve = 1.-ease(.64,1.04,t)
    curve *= ease(sleeve-30.,sleeve-84.,-q[:,1])
    desired = np.column_stack([np.cos(a)*distance, lateral[:,1], np.sin(a)*distance])
    q += curve[:,None]*(desired-lateral)
    mesh.p[ids] = q @ basis + centre


def attach(fit,mesh,rings,original,weights,sculpt,x_coords):
    sex = 'F' if fit.female else 'M'
    for col,side in enumerate(('left','right')):
        sign = 1. if col==0 else -1.
        hand = next(j for j,row in enumerate(fit.joints) if row[0]==side+'_hand')
        origin = np.array([x_coords[hand], *fit.joints[hand][1:3]])
        binds = [j for j,row in enumerate(fit.joints) if side+'hand' in row[3].lower()]
        on_hand = weights[:,binds].sum(1)>hand_limit(fit)
        target,wt = original[on_hand],weights[on_hand]
        cuff = np.where(rings[:,col]>.99)[0]
        pos,idx = np.unique(mesh.p[cuff].round(2),axis=0,return_index=True)
        old = cuff[idx]
        centre = pos.mean(0)
        distal = target[np.argsort(np.linalg.norm(target-origin,axis=1))[-8:]].mean(0)
        length = np.linalg.norm(distal-centre)
        axis = unit(distal-centre)
        outward = unit(np.cross([0.,0.,1.],axis))*sign
        span = np.cross(axis,outward)*sign
        basis = np.stack((outward,axis,span))
        # Straighten the diagonal sleeve cuts and leave a little play at the
        # wrist. Both sides of the seam share the exact same animated points.
        q = (mesh.p[cuff]-centre)@basis.T
        q[:,1] = np.clip(q[:,1]*.38,-5.,5.)
        exposed = fit.params.get("sleeve",0.)
        if exposed:
            arm = [j for j,row in enumerate(fit.joints)
                   if row[0] in (side+'_arm',side+'_forearm') or j in binds]
            ids = np.flatnonzero(mesh.weights[:,arm].sum(1)>.48)
            margin = exposed-np.linalg.norm(mesh.p[ids]-origin,axis=1)
            # The projected cuff edge is independent of the pixelated line
            # painted into the old atlas. Only fabric accepts a wardrobe dye.
            mesh.color[ids,1] = np.clip(.5+margin/284.,0.,1.)
            mesh.color[ids,0] = 1.-ease(-8.,5.,margin)
        mesh.p[cuff] = q@basis + centre

        u,v,s = sculpt[sex+'_palm'].astype(float).T
        t = np.clip(v/(215. if fit.female else 222.),0.,1.)
        wrist = sculpt[sex+'_wrist'].astype(int)
        back = (-8. if fit.female else 3.)*ease(.0,.45,t)
        depth = (u-back)*.99 - 9.*ease(.57,.98,t)
        # Bring the spread fingers together without narrowing each digit.
        finger = np.digitize(s,[-24,5,34] if fit.female else [-24,3,30])
        tips = np.array([179,205,215,198] if fit.female else [191,215,222,204])[finger]
        axes = np.array([-46,-6,25,60] if fit.female else [-53,-8,23,53])[finger]
        centres = axes - (tips-v)*np.array([-.18,.03,.13,.23])[finger]
        width = s*(1.-.11*ease(.23,.61,t))
        closing = ease(.57,.89,t)
        width += closing*(s-centres*.42-width)
        depth -= closing*np.array([6.,4.,1.,0.])[finger]
        extent = np.clip(length,161.,192. if fit.female else 208.)
        local = np.column_stack([depth,t*(extent-13.)+13.,width])
        if exposed:
            joint = next(j for j,row in enumerate(fit.joints) if row[0]==side+'_forearm')
            elbow = np.array([x_coords[joint], *fit.joints[joint][1:3]])
            forearm(mesh,ids,elbow,centre,basis,local[wrist],39. if fit.female else 44.,exposed)
        p = local@basis+centre
        # Interpolate original skin weights (including individual finger
        # chains when the source has them), not a second hand skeleton.
        d2 = ((p[:,None,:]-target[None,:,:])**2).sum(2)
        near = np.argpartition(d2,4,axis=1)[:,:4]
        blend = 1./(19.+np.take_along_axis(d2,near,axis=1))
        w = np.einsum("ij,ijk->ik",blend/blend.sum(1)[:,None],wt[near])
        count = len(mesh.p)
        fingers = sculpt[sex+'_fingers'].astype(int) + count
        if sign<0: fingers = fingers[:,::-1]
        def ordered(ids,xy):
            theta = np.arctan2(xy[:,2],xy[:,0])
            return ids[np.argsort(theta)]
        a = ordered(old, (mesh.p[old]-centre)@basis.T)
        b = ordered(wrist+count, local[wrist])
        mesh.p = np.vstack([mesh.p,p])
        shift = np.argmin(np.linalg.norm(mesh.p[b]-mesh.p[a[0]],axis=1))
        # Duplicate only the cuff for a sharp sleeve/skin material boundary.
        cuff_ids = count + len(p) + np.arange(len(a))
        seam = bridge(cuff_ids,np.roll(b,-shift))
        if sign<0: seam = seam[:,::-1]
        mesh.tri = np.vstack([mesh.tri,seam,fingers])
        mesh.weights = np.vstack([mesh.weights,w])
        uv = np.column_stack([s-centres,tips-v])
        mesh.uv = np.vstack([mesh.uv,uv])
        mesh.uv2 = np.vstack([mesh.uv2,np.column_stack([width,-1.-v.clip(min=0.)])])
        ao = .23+.77*sculpt[sex+'_shade']/255.
        color = np.zeros((len(t),4))
        wrist_shade = (.92 if fit.cut=="tank" else .98) if exposed else .46
        color[:,1] = wrist_shade + (.985*ao-wrist_shade)*ease(.01,.23,t)
        color[:,2] = .25
        color[:,3] = ease(.60,.76,t)*ease(.05,.63,normals(p,fingers-count)@outward)
        mesh.color = np.vstack([mesh.color,color])
        mesh.p = np.vstack([mesh.p,mesh.p[a]])
        mesh.weights = np.vstack([mesh.weights,mesh.weights[a]])
        mesh.uv = np.vstack([mesh.uv,np.zeros((len(a),2))])
        mesh.uv2 = np.vstack([mesh.uv2,np.tile([0.,-1.],(len(a),1))])
        mesh.color = np.vstack([mesh.color,np.tile([0.,wrist_shade,.25,0.],(len(a),1))])
    mesh.normal = normals(mesh.p,mesh.tri,True)
