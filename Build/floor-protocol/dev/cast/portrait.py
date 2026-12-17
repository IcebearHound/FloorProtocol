"""Fit the CC0 sculpt, eyelids, globes, lip motion and skin-to-collar overlap."""
import numpy as np
from geometry import Surface, ease, normals, quads


def eyes():
    u, v = np.meshgrid(np.arange(36)*np.pi/18, np.linspace(-1.56, 1.56, 25))
    normal = np.stack([np.sin(u)*np.cos(v), np.sin(v), np.cos(u)*np.cos(v)], axis=-1).reshape(-1,3)
    tri = quads(25,36,True)
    centres = np.array([[-32.9,0.,121.7],[32.9,0.,121.7]])
    return (normal[None]*12.10+centres[:,None]).reshape(-1,3), np.vstack([tri,tri+len(normal)])


def register(fit, scan, mouth, mid):
    # Register eye spacing, nostril line and lips independently. Only the
    # front of the face uses portrait UVs, never the ears, skull or throat.
    x, y, z = scan.T
    a = abs(x)
    cx, cy, span, nostril, lip = fit.params["landmarks"]
    if fit.slot < 6:
        dims, row = (1536.,1024.), 512.
    elif fit.slot < 22:
        dims, row = (1254.,1254.), 313.5
    else:
        dims, row = (1122.,1402.), 280.4
    offset = row * int(cy/row)
    center = dims[0]/(3 if fit.slot < 6 else 4)
    column = center * int(cx/center)
    pitch = span / 32.9
    dy = np.interp(y,[mouth-52,mouth,-39,mid,100],[lip+pitch*51,lip,nostril,cy,cy-pitch*97])
    if fit.slot >= 22:
        # Auxiliary plates end just below the lip. Spread the remaining
        # diffuse tone over the chin, rather than cutting a dark line
        # immediately below the mouth at the bottom of the tile.
        space = offset + row - 4. - lip
        dy = np.where(y<mouth, lip + space*(1.-np.exp((y-mouth)*pitch/space)), dy)
    # Pull the lash line outward so no printed pupil remains on a lid.
    orbit = ease(13,25,a) * (1.-ease(41,53,a))
    dy += np.sign(mid-y)*pitch*2.4*orbit*(1.-ease(4,13,abs(y-mid)))
    uv = np.column_stack([np.clip(cx+x*pitch,column+6,column+center-6), np.clip(dy,offset+7,offset+row-7)]) / dims
    brow = {"wave":48, "part":55, "fringe":34, "temples":82, "bare":88}.get(fit.params["style"],63)
    if fit.key=='Female_03': brow = 38
    limit = brow - ease(17,58,a)*max(6.,brow-30.)
    mask = (1.-ease(48.,74.,a))*ease(57.,107.,z)*ease(-116,-95,y)*(1.-ease(limit-17.,limit,y))
    if fit.slot == 3:
        # The source fringe crosses the actor's left eyebrow.
        mask *= 1.-ease(12.,30.,x)*ease(18.,28.,y)
    if fit.slot == 2:
        # Carry the beard around the sides of the jaw, not onto the throat.
        chin = ease(-44.,-77.,y)*ease(-121.,-104.,y)*ease(73.,105.,z)*(1.-ease(47.,72.,a))
        mask = np.maximum(mask, chin)
    if fit.slot >= 22:
        mask *= ease(-110.,-77.,y)*ease(-96.,-61.,y+12.*ease(32.,7.,a))
    mask *= ease(3.,19.,center/2 - abs(cx + x*pitch - column - center/2))
    mask *= ease(offset+7,offset+25,dy)*ease(offset+row-4,offset+row-25,dy)
    return uv,mask


def throat(fit, points, z):
    # Preserve the natural throat all the way to the clavicles. The lowest
    # rows taper inside the shirt, attached to the same bone as the collar.
    x,y,depth = points.T
    theta = np.arctan2(x,z-24.)
    socket = fit.socket(theta) - fit.eye
    join = ease(-85.,np.maximum(-153.,socket+6.),y) * (1.-ease(91,108,z))
    spread = ease(-101.,socket,y)
    radius = fit.radius - 6. + (fit.aperture(theta)-fit.radius+6.)*spread**1.55
    tendon = np.exp(-((abs(theta)-.94-.012*(y+118.))/.23)**2)
    radius += 2.*ease(-147.,-103.,y) + 5.*tendon*(1.-spread*.77) + (2.4 if fit.female else 4.6)*np.exp(-(theta/.3)**2-((y+143.)/17.)**2)
    radius -= 18.*ease(socket-2,socket-21,y)
    # The mastoid sits behind the jaw and narrows into the neck above
    # the clavicle. Preserve the jaw line toward the front of the face.
    taper = .50 * ease(-45.,-101.,y) * ease(86.,52.,z)
    x += np.maximum(join,taper)*(radius*np.sin(theta) - x)
    depth += join*(fit.neck_z - fit.head_z + radius*np.cos(theta) - depth)
    wt = fit.rigid(len(points))
    rigid = ease(-141.,-63.,y) + ease(68,105,z)*ease(-138,-109,y)
    rigid = np.clip(rigid,0.,1.)
    lower = ease(-96.,np.maximum(socket+4.,-158.),y) * (1.-ease(85.,106.,z))
    wt[:,fit.head] = rigid*(1.-lower)
    wt[:,fit.neck] = (1.-rigid)*(1.-lower)
    wt[:,fit.chest] = lower
    return wt


def mouth_motion(scan, seam, mouth, tri):
    x, y, z = scan.T
    a = abs(x)
    # Reconstruct the separation between the two actual lip edges. Smooth
    # across the outer cheeks, not through the gap between upper/lower lips.
    high = scan[seam[np.arange(-16,17)]]
    low = scan[seam[56:23:-1]]
    line = (np.interp(x, high[:,0], high[:,1])+np.interp(x, low[:,0], low[:,1]))*.5
    split = ease(line+.16,line-.16,y)
    # A few of the rolled-in vertices pass above or below the opposite
    # edge. Propagate upper/lower membership along actual triangles, not
    # through the other lip, or the cavity tears when the jaw drops.
    split[seam[np.arange(-16,17)]] = 0.
    split[seam[56:23:-1]] = 1.
    known = np.zeros(len(scan),bool)
    known[seam] = True
    edges = tri[:,[0,1,1,2,2,0]].reshape(-1,2)
    for _ in range(4):
        src,dst = edges[known[edges[:,0]] & ~known[edges[:,1]]].T
        count = np.bincount(dst,minlength=len(scan))
        summed = np.bincount(dst,weights=split[src],minlength=len(scan))
        split[dst] = summed[dst]/count[dst]
        known[dst] = True
    radius = ease(23.,2.,a)
    opening = (split*10.5-1.4)*radius*ease(114.,134.,z)*ease(mouth+17,mouth+7,y)
    jaw = 4.*ease(41,102,z)*ease(-128.,-110.,y)
    opening += (jaw-opening)*ease(mouth-5.,mouth-24.,y)
    opening *= ease(58.,35.,a)
    smile = ease(4.,31.,a)*ease(58.,28.,a)*ease(32.,4.,abs(y-mouth))*ease(94,130,z)
    smile += .33*np.exp(-((a-35.)/17.)**2-((y+32.)/14.)**2)*ease(79.,126.,z)
    # Inside the sculpt the lower lip folds back under the upper. Shade it
    # independently of the projected albedo so an open mouth stays dark.
    lip_depth = np.interp(x, high[:,0], high[:,2])
    cavity = ease(114,126,z)*ease(lip_depth+2.,lip_depth-1.,z)*ease(13.,3.,abs(y-line))*ease(24.,11.,a)
    throat = ease(20.,51.,z)*ease(144.,116.,z)*ease(34.,22.,a)*ease(31.,16.,abs(y-mouth))
    return opening,smile,np.maximum(cavity,throat)


def lid_motion(scan, points, mid, fit):
    x,y,z = scan.T
    a = abs(x)
    lid = ease(12.,19.,a)*ease(54.,45.,a)*ease(112.,124.,z)*ease(17.,7.,abs(y-mid))
    # Follow the surface of the cornea to a slightly curved lower lash line.
    u = (a-33.)/14.
    line = mid - 3.6 + 1.1*u + 2.1*u*u
    close = (line*fit.lids - points[:,1] - .36*np.sign(y-mid))*lid
    arc = np.maximum(0., 135.6-z - .038*(a-33.)**2)*lid
    return close,arc


def lashes(face, lids, fit):
    # Fine tapered lash line anchored to the exact lid loops. Inherit both
    # the skin weights and the blink, including in the corner of each eye.
    for ring in lids:
        ids = ring[np.arange(-11,12)]
        side = np.sign(face.p[ids[0],0])
        falloff = np.sin(np.linspace(0.,np.pi,len(ids)))**.6
        p = face.p[ids] + [0.,.15,.9]
        tilt = (np.linspace(0.,1.,len(ids))-.24)*side
        height = (1.16 if fit.female else .8)*falloff
        q = p + np.column_stack((tilt*height, .8*height, 1.75*height))
        tri = quads(2,len(ids)) + len(face.p)
        if side < 0.: tri = tri[:,::-1]
        face.tri = np.vstack([face.tri,tri])
        face.p = np.vstack([face.p,p,q])
        for attr in ("uv","uv2","weights","motion"):
            data = getattr(face,attr)
            setattr(face,attr,np.vstack([data,data[ids],data[ids]]))
        color = np.tile([0.,.6,.5,0.],(len(ids)*2,1))
        face.color = np.vstack([face.color,color])


def upper_teeth(skin, fit, scan, seam):
    # A shallow curved upper dental arch, just visible in the shadow of
    # the upper lip during the open-mouth pose. It never moves with the jaw.
    x = np.linspace(-18.,18.,49)[None,:]
    line = scan[seam[np.arange(-16,17)]]
    center = np.interp(x,line[:,0],line[:,1])
    depth = np.interp(x,line[:,0],line[:,2]) - 6.8
    t = np.linspace(0.,1.,5)[:,None]
    u = abs(x)/8.
    edge = .65*abs(np.cos(u*np.pi))**10 + .97*ease(7.,16.,abs(x))
    y = center-3.5 + edge + 10.*t
    z = depth+.48*np.sin(np.pi*t) - .17*edge
    raw = np.stack([np.broadcast_to(x,y.shape),y,z],axis=-1).reshape(-1,3)
    p = fit.position(fit.transform(raw))
    tri = quads(*y.shape)
    skin.tri = np.vstack([skin.tri,tri+len(skin.p)])
    skin.p = np.vstack([skin.p,p])
    skin.weights = np.vstack([skin.weights,fit.rigid(len(p))])
    skin.uv = np.vstack([skin.uv,np.zeros((len(p),2))])
    skin.uv2 = np.vstack([skin.uv2,raw[:,:2]])
    skin.motion = np.vstack([skin.motion,np.zeros((len(p),4))])
    shadow = (.26+.74*ease(16.,2.,abs(x))) * (.9-.74*ease(0.,.64,t)) * (1.-.23*edge)
    color = np.tile([0.,1.,.69,0.],(len(p),1))
    color[:,1] = shadow.ravel()
    skin.color = np.vstack([skin.color,color])


def face(fit, scans):
    sex = 'F' if fit.female else 'M'
    raw = scans[sex].astype(float)
    tri = scans[sex + '_tri'].astype(int)
    sphere, eye_tri = eyes()
    count = len(raw)
    scan = np.vstack([raw,sphere])
    tri = np.vstack([tri,eye_tri+count])
    points = fit.transform(scan)
    x,y,z = scan.T
    mouth = -67.4 if fit.female else -71.5
    mid = 0.0 if fit.female else -1.1
    # Narrow the aperture without squashing the iris with the eyelid.
    lid = ease(14.,27.,abs(x))*ease(51.,41.,abs(x))*ease(17.,6.,abs(y-mid))*ease(111.,126.,z)
    points[:count,1] += ((.37-1.03*ease(-4.,5.,y))*lid)[:count]
    points[count:,1] = (y[count:]-mid)*fit.scale_y + mid - .6
    uv,mask = register(fit,scan,mouth,mid)
    wt = throat(fit,points,z)
    # The neutral sculpt already contains the shadowing of the helix,
    # eyelids and nostrils. Add the broad shadow of the jaw on the throat.
    ao = np.r_[scans[sex+'_cavity']/255., np.ones(len(sphere))]
    ao = (.09+.91*ao)**1.22
    ao *= 1.-.56*ease(-65.,-112.,y)*ease(-202.,-142.,y)*ease(0.,50.,z)*ease(116.,72.,z)
    ao *= 1.-.21*ease(65.,40.,z)*ease(-30.,-89.,y)
    underside = ease(-.21,-.98,normals(points,tri)[:,1])
    ao *= 1.-.40*ease(-74.,-105.,y)*ease(-149.,-117.,y)*ease(58.,92.,z)*underside
    # Contact darkening where the skin approaches the collar opening.
    angle = np.arctan2(x,z-24.)
    socket = fit.socket(angle) - fit.eye
    neck = ease(-88.,-116.,y)*ease(socket-4.,socket+23.,y)
    ridge = abs(angle)-.94-.012*(y+118.)
    ao *= 1. - neck*(.13*np.exp(-((ridge-.31)/.31)**2)
                     -.064*np.exp(-(ridge/.16)**2)
                     +.11*np.exp(-(angle/.27)**2-((y+156.)/9.)**2))
    ao *= 1.-.36*ease(19.,-6.,y-socket)*ease(108.,72.,z)
    ao *= 1.-.24*ease(86.,40.,z)*ease(43.,79.,abs(x))*ease(-57.,-37.,y)
    opening,smile,cavity = mouth_motion(scan,scans[sex+'_lips'],mouth,tri)
    close,arc = lid_motion(scan,points,mid,fit)
    motion = np.column_stack((close,arc,opening,smile))
    # Approximate arc length along the temples avoids stretching the
    # fine skin variation into lines when viewed from the side.
    surface_x = x + np.sign(x)*np.maximum(0.,96.-z)*.92
    local = np.column_stack((surface_x,y))
    color = np.column_stack((mask,ao,np.zeros(len(scan)),cavity))
    local[count:,0] -= np.sign(x[count:])*32.9
    local[count:,1] -= mid
    color[count:] = [0.,1.,1.,0.]
    motion[count:] = [0.,-.85,0.,0.]
    skin = Surface(fit.position(points),tri,wt,uv,local,np.clip(color,0.,1.),motion)
    lashes(skin,scans[sex+'_lids'],fit)
    upper_teeth(skin,fit,scan,scans[sex+'_lips'])
    return skin
