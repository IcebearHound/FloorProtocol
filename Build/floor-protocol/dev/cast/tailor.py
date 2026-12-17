"""Retain the fitted body below the neck loop, including the original finger binds."""
import numpy as np
import hand
from geometry import Surface, ease, normals, quads


def neckline(fit, p, tri):
    # FBX duplicates vertices along UV seams. Follow one closed edge ring on
    # the welded topology, then flood from the feet to discard hair as well.
    v, ids = np.unique(p.round().astype(int), axis=0, return_inverse=True)
    ids = ids.ravel()
    marks = fit.params["ring"]
    ring = []
    radius = fit.params.get("rad",55)
    for i in range(2 * (len(marks)-1)):
        j = min(i, 2*(len(marks)-1)-i)
        x = (radius*np.sin(j*np.pi/4) if j < 4 else 8 if j == 4 and len(marks)==6 else 0)
        if i >= len(marks):
            x = -x
        possible = np.where((v[:, 1]==marks[j]) & (abs(v[:, 0]-x)<21))[0]
        ring.append(possible[np.argmin(abs(v[possible, 0]-x))])
    edges = ids[tri]
    linked = [set() for _ in v]
    for a,b,c in edges:
        linked[a].update([b,c]); linked[b].update([a,c]); linked[c].update([a,b])
    assert len(set(ring))==len(ring) and all(y in linked[x] for x,y in zip(ring,ring[1:]+ring[:1])), fit.key
    todo = {np.argmin(v[:, 1])}
    visited = set()
    border = set(ring)
    while todo:
        i = todo.pop()
        visited.add(i)
        todo.update(linked[i] - border - visited)
    keep = np.isin(edges, list(visited | border)).all(1)
    assert not keep[tri[:, 0] == p[:, 1].argmax()].any()
    assert np.isin(edges[keep],ring).sum(1).tolist().count(2)==len(ring)
    mask = np.full(len(v), -1.)
    mask[ring] = np.arange(len(ring)) * (np.pi*2/len(ring))
    return keep, mask[ids]


def subdivide(p, tri, attrib, step, exposed):
    # Split all edges once, then refine the shoulders and exposed arms.
    # Share edge midpoints across both triangles so animated seams stay closed.
    rows = tri[:, [0,1,1,2,2,0]].reshape(-1,2)
    edges, inverse = np.unique(np.sort(rows,axis=1), axis=0, return_inverse=True)
    chosen = np.ones(len(edges), bool)
    if step:
        shoulder = p[edges,1].mean(1)>1330
        arm = exposed & (abs(p[edges,0]).mean(1)>213.) & (p[edges,1].mean(1)>880.)
        chosen = shoulder | arm
    lookup = np.full(len(edges), -1)
    lookup[chosen] = np.arange(chosen.sum()) + len(p)
    mid = lookup[inverse].reshape(-1, 3)
    parts = []
    for k in range(3):
        a,b,c = np.roll(tri,-k,axis=1).T
        u,v,w = np.roll(mid,-k,axis=1).T
        def push(mask, *values):
            parts.append(np.stack(values, axis=1)[mask].reshape(-1,3))
        if not k:
            push((mid<0).all(1), a,b,c)
            push((mid>=0).all(1), a,u,w, u,b,v, w,v,c, u,v,w)
        push((u>=0)&(v<0)&(w<0), a,u,c, u,b,c)
        push((u>=0)&(v>=0)&(w<0), a,u,c, u,b,v, u,v,c)
    tri = np.concatenate(parts)
    def split(arr):
        return np.concatenate([arr, arr[edges[chosen]].mean(axis=1)])
    p = split(p)
    attrib = split(attrib)
    _, ids = np.unique(np.round(p,2), axis=0, return_inverse=True)
    ids = ids.ravel()
    lap = np.zeros_like(p)
    for v in tri.T:
        np.add.at(lap, ids[v], p[tri].sum(axis=1) - 3.*p[v])
    lap = lap[ids] / np.maximum(2.*np.bincount(ids[tri].ravel())[ids,None],1.)
    strength = .30*ease(5,75,p[:,1]) + .17*ease(1300,1500,p[:,1])
    if step:
        upper = ease(1330,1390,p[:,1])
        if exposed: upper = np.maximum(upper, ease(213,259,abs(p[:,0]))*ease(880,940,p[:,1]))
        strength *= upper
    p += lap*strength[:,None]
    return p, tri, attrib


def body(fit, source, sculpt):
    p = np.array(source["p"])
    tri = np.array(source["tri"]).reshape(-1,3)[:,::-1]
    uv = np.array(source["uv"])
    binds = np.array(source["binds"]).reshape(len(p),-1)
    w = np.zeros((len(p),len(fit.joints)))
    np.add.at(w,(np.arange(len(p))[:,None],binds),np.array(source["w"]).reshape(binds.shape))
    keep, t = neckline(fit,p,tri)
    forearms, wrists = hand.cuffs(fit,p,tri,w)
    keep &= forearms
    points, weights = p,w
    ids, tri = np.unique(tri[keep],return_inverse=True)
    tri = tri.reshape(-1,3)
    p, uv, t, w = p[ids], uv[ids], t[ids], w[ids]
    edge = t>=0
    x,y,z = p.T
    # Give the rim room even on the old vertical neck strips.
    below = ~edge & (y>fit.eye-219) & (abs(x)<119)
    d = np.hypot(x,z-fit.neck_z)
    angle = np.arctan2(x, z-fit.neck_z)
    y[below] = np.minimum(y[below], fit.socket(angle[below])-13.)
    push = np.maximum(0, fit.aperture(angle[below])+20.-d[below])
    x[below] += push*np.sin(angle[below])
    z[below] += push*np.cos(angle[below])
    opening = fit.aperture(t[edge])-4.
    x[edge] = opening*np.sin(t[edge])
    z[edge] = fit.neck_z+opening*np.cos(t[edge])
    y[edge] = fit.socket(t[edge])
    w[edge | below] = fit.rigid((edge|below).sum(),fit.chest)
    attrib = np.column_stack((uv, edge.astype(float), wrists[ids], w))
    for step in range(2):
        p,tri,attrib = subdivide(p,tri,attrib,step,"sleeve" in fit.params)
    x,y,z = p.T
    angle = np.arctan2(x, z-fit.neck_z)
    rim = attrib[:,2]
    # Smooth the eight-sided ring to a circular aperture, curling into the skin.
    arc = np.hypot(x,z-fit.neck_z)
    frac = ease(.36,.98,rim)
    aperture = fit.aperture(angle)
    dist = np.where(y>fit.eye-225, np.maximum(arc, aperture+15*(1-rim)), arc)
    dist = dist*(1-frac) + (aperture-4.+(1-rim)*36)*frac
    p[:,0] = np.sin(angle)*dist
    p[:,2] = fit.neck_z+np.cos(angle)*dist
    p[:,1] += frac*(fit.socket(angle) - y - (1.-rim)*10.)
    # Roll the shoulder down from the trapezius before the sleeve starts.
    slope = ease(fit.eye-217.,fit.eye-139.,y)*ease(215.,70.,abs(x))*(1.-rim)
    y += slope * (np.sin(angle)**2)*13.
    # Relax the outer deltoid: the old bind poses put some upper arms
    # level with the collar, producing square or even raised shoulders.
    shoulder = ease(fit.eye-347.,fit.eye-174.,y) * ease(105.,231.,abs(x))
    y -= shoulder*21.
    # Leave a shallow saddle between the trapezius and the deltoid.
    cap = np.exp(-((abs(x)-162.)/45.)**2)*ease(fit.eye-266.,fit.eye-175.,y)
    y += cap*(6. if fit.female else 5.)
    outer = abs(abs(x)-136.)<17.
    high = y[outer].max() - fit.eye
    roll = np.clip(high + 151.,-8.,13.)
    y -= roll*ease(81.,160.,abs(x))*ease(fit.eye-305.,fit.eye-148.,y)
    x *= 1.-.028*shoulder
    w = attrib[:,5:]
    cloth = np.array([tag in ('hips','spine','chest','left_thigh','right_thigh','left_shin','right_shin','left_arm','right_arm','left_forearm','right_forearm') or "shoulder" in name.lower()
                      for tag,_,_,name in fit.joints])
    stain = (w[:,cloth].sum(1)>.5).astype(float)
    front = ease(-3.,45.,z-fit.neck_z)*(1.-ease(128.,197.,abs(x)))
    front *= ease(fit.eye-627.,fit.eye-502.,y)
    projection = np.column_stack([x,fit.eye-y])
    shadow = .92 - .33*ease(34.,0.,dist-aperture)*ease(fit.eye-250.,fit.eye-184.,y)
    # On the body G is reserved for the signed distance to the cuff;
    # on the rolled collar and hands it carries their contact shadows.
    colors = np.column_stack((stain, np.zeros_like(rim), shadow, front))
    mesh = Surface(p,tri,w,attrib[:,:2],projection,colors,normal=normals(p,tri,True))
    hand.attach(fit,mesh,attrib[:,3:5],points,weights,sculpt,source['joint_x'])
    return mesh if fit.cut == 'tank' else sew(fit, mesh)


def seat(fit, body, angles, widths):
    # Project the free hem of a fold onto the actual upper torso. Work in a
    # radial section: dR - dY stays constant along the outward/upward ray.
    result = []
    p = body.p - [0.,fit.eye,fit.neck_z]
    tri = body.tri[p[body.tri,1].max(1)>-292.]
    x, y, z = p[tri].transpose(2,1,0)
    for theta, length in zip(angles,widths):
        s,c = np.sin(theta),np.cos(theta)
        d = fit.aperture(theta) - (fit.socket(theta)-fit.eye) + length
        radius = s*x + c*z
        u0,u1,u2 = x*c-z*s
        v0,v1,v2 = radius-y-d
        a,b,c = u1*v2-u2*v1,u2*v0-u0*v2,u0*v1-u1*v0
        den = a+b+c
        inside = ((a>=0.)&(b>=0.)&(c>=0.))|((a<=0.)&(b<=0.)&(c<=0.))
        ids = inside & (abs(den)>.00001)
        r = ((radius[0]*a+radius[1]*b+radius[2]*c)[ids]/den[ids]).max()
        result.append((r+3.,r-d+3.+fit.eye))
    return np.array(result).T


def collar(fit,body):
    # A rolled rib/stand around the full neckline and, on tailored outfits,
    # a pair of deep turned edges with the grain running along the fold.
    stand = fit.cut=='stand'
    tall = fit.cut in ('shirt','polo','uniform','check','coat')
    a = np.linspace(-np.pi,np.pi,73)[None,:]
    height = 6. if not tall else 12.
    if stand: height = 3.+13.*ease(.0,.43,abs(a))
    if tall:
        height = 6.+15.*ease(.05,.53,abs(a))
        if fit.cut=="coat" or fit.slot==4: height = 7.
    h = np.array([.3,.84,1.,.98,.71,.14,-.35,-1.1,-1.9])[:,None]
    d = np.array([-7.,-3.,1.,3.,6.,11.,14.,16.,17.])[:,None]
    if stand: d = d*.71-2.
    elif tall: d -= 2.
    r = fit.aperture(a) + d - (height-6.)*.24*np.maximum(h,0.)
    y = fit.socket(a) + h*np.where(h>0.,height,np.minimum(height,7.))
    # Where the shoulder slopes away at the nape, curl the lower edge
    # back under the stand so it can't hover behind a rounded back.
    back = ease(1.35,2.7,abs(a))
    r -= back*(2. + 11.*ease(.51,-1.9,h))
    y -= back*15.*ease(.12,-1.9,h)
    shade = np.interp(h,[-2.,-.5,.1,.75,1.],[.36,.71,.96,.86,1.])
    shade[:2] *= .55
    yield band(fit,a,r,y,shade,False)
    if not tall: return
    coat = fit.cut=='coat'
    open_neck = coat or fit.slot==4
    start = .65 if coat else .60 if open_neck else .29
    angle = np.linspace(start,np.pi,47)
    corner = np.clip(1.-(angle-start)/1.22,0.,1.)**1.56
    height = 20.+5.*np.cos(angle)
    height -= (15. if coat else 11. if open_neck else 5.)*corner
    tip = angle + (.28 if coat else .19)*corner
    length = 29.+12.*np.cos(angle)+(57. if open_neck else 78.)*corner
    if fit.cut=='check': length += 8.*corner
    inner = fit.aperture(angle)-5.+5.*corner
    t = np.linspace(0.,1.,12)[:,None]
    for side in [1.,-1.]:
        r1,y1 = seat(fit,body,tip*side,length)
        a = side*(angle+(tip-angle)*t**1.02)
        shoulder = np.sin(np.pi*t)
        r = inner + (r1-inner)*t + 6.*shoulder
        y = fit.socket(angle)+height
        y = y+(y1-y)*t + 4.*shoulder
        shade = .91+.08*np.cos(t*4.)
        # Roll the inner edge underneath itself, away from the open chest.
        turn = 1.-ease(start,start+.26,angle)
        r = np.vstack([inner-8.+turn*7.,inner-2.+turn*2.,r,r[-1]-1.5,r[-1]-5.])
        y = np.vstack([y[0]-height-8.,y[0]-3.,y,y[-1]-2.,y[-1]-6.])
        a = np.vstack([a[0]+side*.13*turn,a[0]+side*.025*turn,a,a[-1],a[-1]])
        shade = np.vstack([.45,.74,shade,.54,.25])
        if side < 0.: a,r,y = a[:,::-1],r[:,::-1],y[:,::-1]
        yield band(fit,a,r,y,shade,True)


def band(fit,a,r,y,shade,fold):
    x = r*np.sin(a)
    z = fit.neck_z+r*np.cos(a)
    p = np.stack([x,y,z],axis=2)
    tri = quads(*x.shape)[:,::-1]
    # The second coordinate is distance from the exposed edge, in mm.
    steps = np.linalg.norm(np.diff(p,axis=0),axis=2)
    steps = np.vstack((np.zeros_like(steps[:1]),np.cumsum(steps,axis=0)))
    along = a*fit.radius
    uv = np.stack([np.broadcast_to(along,x.shape),abs(steps-steps[-3 if fold else 2])],axis=2)
    uv2 = np.stack([x,fit.eye-y],axis=2)
    colors = np.stack([np.ones_like(x),np.broadcast_to(shade,x.shape),np.zeros_like(x),np.full_like(x,float(fold))],axis=2)
    return p.reshape(-1,3),tri,uv.reshape(-1,2),uv2.reshape(-1,2),colors.reshape(-1,4)


def sew(fit,mesh):
    for p,f,uv,proj,color in list(collar(fit,mesh)):
        mesh.tri = np.vstack([mesh.tri,f+len(mesh.p)])
        mesh.p = np.vstack([mesh.p,p])
        mesh.normal = np.vstack([mesh.normal,normals(p,f,True)])
        mesh.uv = np.vstack([mesh.uv,uv])
        mesh.uv2 = np.vstack([mesh.uv2,proj])
        mesh.color = np.vstack([mesh.color,color])
        mesh.weights = np.vstack([mesh.weights,fit.rigid(len(p),fit.chest)])
    return mesh
