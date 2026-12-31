"""Comb fitted caps and tapered, curved locks in standing millimetres."""
import numpy as np
from geometry import Surface, ease, quads, unit

rad = np.deg2rad


def direction(lon, elev):
    lon, elev = np.broadcast_arrays(lon,elev)
    return np.stack((np.sin(lon)*np.cos(elev), np.sin(elev), np.cos(lon)*np.cos(elev)), axis=-1)


def across(u, v):
    # Great circles from a parting, front to back over the crown.
    u, v = np.broadcast_arrays(u,v)
    return np.stack((np.sin(u), np.cos(u)*np.cos(v), np.cos(u)*np.sin(v)), axis=-1)


class Scalp:
    """Low-frequency skull radius indexed by azimuth and elevation."""
    def __init__(self, raw):
        x,y,z = (raw-[0.,14.,45.]).T
        h = np.hypot(x,z)
        a = np.arctan2(abs(x),z)
        # Do not let projecting ears, shoulders or cheekbones affect the cap.
        ok = (y>-96.) & ((a>1.9)|(y>-.5)|(abs(x)<77.)) & ((a>1.01)|(y>-3.))
        ok &= (a<1.33)|(a>2.04)|(y>0.)
        xyz = np.column_stack((abs(x[ok]), y[ok], z[ok]))
        r = np.linalg.norm(xyz,axis=1)
        guide = unit(xyz)
        lon, lat = np.meshgrid(np.linspace(0.,np.pi,61),np.linspace(-np.pi/3.,np.pi/2.,51))
        d = direction(lon,lat).reshape(-1,3)
        # Average a handful of neighbours and clamp the nape where the base
        # of the sculpt continues into the shoulders.
        distances = []
        for sample in np.array_split(d,32):
            cost = 1. - np.einsum('ik,jk->ij', sample, guide)
            ids = np.argpartition(cost,5,axis=1)[:,:6]
            weight = 1. / (.0025 + np.take_along_axis(cost,ids,axis=1))**2
            distances.extend((r[ids]*weight).sum(1)/weight.sum(1))
        radius = np.array(distances).reshape(lon.shape)
        radius = np.minimum(radius, 105.)
        radius[lat<-.48] = np.maximum(radius[lat<-.48], 79.)
        for _ in range(2):
            pad = np.pad(radius,1,mode='edge')
            radius = (4.*radius+pad[:-2,1:-1]+pad[2:,1:-1]+pad[1:-1,:-2]+pad[1:-1,2:])*.125
        self.table = radius

    def radius(self, a, b):
        u = np.minimum(abs(a)*60/np.pi,59.999)
        v = np.clip(20.+b*60/np.pi,0.,49.999)
        i, j = u.astype(int), v.astype(int)
        s, t = u-i, v-j
        top = (1.-s)*self.table[j,i] + s*self.table[j,i+1]
        low = (1.-s)*self.table[j+1,i] + s*self.table[j+1,i+1]
        return top*(1.-t) + low*t


class Comb:
    def __init__(self, fit, skull):
        self.fit = fit
        self.style = {"pony":"bun","long":"bob","curly":"part"}.get(fit.params["style"],fit.params["style"])
        self.skull = skull
        self.close_part = fit.params.get("close_part", False)
        self.random = np.random.default_rng(sum((i+1)*ord(c) for i,c in enumerate(fit.key)))
        self.chunks = []
        self.centre = np.array([0., 14.*fit.scale_y, 0.])
        self.scale = np.array([fit.scale_x,fit.scale_y,fit.depth])
        self.top = dict(silver=14., bun=7., wave=11., part=16., crop=5., temples=5.,
                        bob=14., sweep=11., fringe=14.)[self.style]
        self.part = rad(dict(silver=17., bun=4., part=-3., bob=-7., sweep=25.).get(self.style,0.))
        if self.close_part and self.style=='part':
            self.part = rad(9.)

    def line(self, a):
        k = np.degrees(abs(a))
        y = np.interp(k,[0,12,26,38,50,58,64,72,76,80,84,90,98,104,111,119,129,145,180],
                       [30,32,30,25,17,10,3,-12,-16,-14,-4,0,0,-4,-14,-30,-43,-48,-51])
        if self.style in ('crop','sweep','silver'):
            y += 3.5*(1.-ease(36.,60.,k))
        if self.style=='temples':
            y += 4.*(1.-ease(55,77,k))
        return rad(y + .7*np.sin(11*a) + .45*np.sin(25*a))

    def coverage(self, a, b):
        # The same boundary controls the sweep, follicle tint and cap.
        degrees = np.degrees(abs(a))
        low = self.line(a)
        if self.style=='temples':
            edge = np.minimum(b-low,self.temple_limit(a)-b)
            return np.minimum(edge, rad(degrees-65.))
        return b-low

    def temple_limit(self,a):
        return rad(np.interp(np.degrees(abs(a)),[63,72,85,98,110,150,180],[6,17,30,42,44,27,21]))

    def roots(self, raw, skin):
        x,y,z = (raw-[0.,14.,45.]).T
        a = np.arctan2(x,z)
        b = np.arctan2(y,np.hypot(x,z))
        depth = self.coverage(a,b)*88.
        # Contact shadow extends just beyond the fine edge of the hairline.
        near = ease(-18.,4.,depth)*ease(90.,75.,abs(x))
        skin.color[:len(x),1] *= 1. - .52*near
        skin.color[:len(x),2] = .29*ease(-7.,4.,depth)*near

    def at(self, d, extra=0.):
        a = np.arctan2(d[...,0],d[...,2])
        b = np.arcsin(np.clip(d[...,1],-1.,1.))
        r = self.skull.radius(a,b)
        volume = self.top*(.53+.47*ease(.05,.8,b))
        if self.style in ('part','bun','silver','sweep','bob'):
            part = np.arcsin(d[...,0])-self.part
            volume -= 3.*np.exp(-(part/.07)**2)*ease(-.52,0.,d[...,2])
        rise = ease(-.025,.31,self.coverage(a,b))
        rr = r + .8 + rise*volume + extra
        return self.centre + d*self.scale*rr[...,None]

    def cap(self):
        narrow = self.style=='temples'
        lon = np.linspace(rad(65) if narrow else -np.pi, rad(295) if narrow else np.pi,89)
        lon = (lon+np.pi)%(2.*np.pi)-np.pi
        low = self.line(lon)
        high = self.temple_limit(lon) if narrow else np.pi*.5
        t = np.linspace(0.,1.,23)[:,None]
        lat = low + (high-low)*t
        d = direction(lon, lat)
        extra = -4.5*(1.-ease(0.,.08,t))
        if narrow: extra = extra - 3.*ease(.88,1.,t)
        p = self.at(d,extra)
        tint = np.broadcast_to(.26 + .13*ease(.0,.35,t),lat.shape)
        if self.close_part:
            # The narrow reveal is under the over-comb, never a bright
            # strip of bare cap between two rows of dark cut ends.
            distance = np.arcsin(d[...,0])-self.part
            tint = tint*(1.-.405*np.exp(-(distance/.174)**2)*ease(-.65,-.18,d[...,2]))
            if self.style=='silver':
                tint *= .83-.06*(1.-ease(.0,.24,t))
        uv = np.stack((np.broadcast_to(np.arange(89)*5,lat.shape),lat),axis=-1)
        self.chunks.append((p.reshape(-1,3), quads(23,89), d.reshape(-1,3),
                            uv.reshape(-1,2), np.zeros((d.size//3,2)),tint.ravel()))

    def locks(self, path, up, width, shade=1., fine=False, parted=False):
        # Shape the strip around a curved spine; the width, fibre direction,
        # combing variation and the soft dark roots move with the head.
        n, rows = path.shape[:2]
        # Fair the spines before sweeping the ribbons. Sampling the ear
        # notch directly would give every lock the same angular kink.
        for _ in range(3):
            path[:,1:-1] = .5*path[:,1:-1]+.25*(path[:,:-2]+path[:,2:])
        tangent = unit(np.gradient(path,axis=1))
        side = unit(np.cross(tangent, up))
        normal = unit(np.cross(side,tangent)*.47 + up*.53)
        if parted:
            # Share the head's broad light roll across adjacent ribbons.
            # Keep the smaller lifts but not a hard hinge at each knot.
            normal = unit(.68*up+.32*normal)
            for _ in range(2):
                normal[:,1:-1] = unit(normal[:,:-2]+2.*normal[:,1:-1]+normal[:,2:])
        t = np.linspace(0.,1.,rows)[None,:,None]
        u = np.linspace(-1.,1.,2 if fine else 3)[None,None,:]
        half = np.asarray(width).reshape(-1,1,1)*.5
        fade = (1.-ease(.31,1.024,t))**.62
        span = half*(.16+.84*ease(0.,.23,t))*fade
        if parted and not fine:
            span = half*(.38+.62*ease(0.,.20,t))*fade
        p = path[:,:,None,:] + (span*u)[...,None]*side[:,:,None,:]
        p -= (span*.21*u*u)[...,None]*normal[:,:,None,:]
        ns = unit(normal[:,:,None,:]+.33*u[...,None]*side[:,:,None,:])
        offset = self.random.uniform(0.,120.,(n,1,1))
        s = offset + half*u + .2*np.sin(t*7.+offset)
        uv = np.stack([s,np.broadcast_to(t,s.shape)],axis=-1)
        edges = np.stack([np.broadcast_to(u,s.shape),np.full_like(s,1. if fine else .55)],axis=-1)
        color = self.random.uniform((.39 if fine else .36),(.61 if fine else .53),(n,1,1))*shade
        color = color*(.74+.26*ease(.01,.38,t))*(1.-(.045 if fine else .15)*u*u)
        tri = quads(rows,u.size) + np.arange(n)[:,None,None]*(rows*u.size)
        self.chunks.append((p.reshape(-1,3),tri.reshape(-1,3),ns.reshape(-1,3),
                            uv.reshape(-1,2),edges.reshape(-1,2),color.ravel()))

    def sides(self):
        # Stagger two combs from the parietal ridge over the ear and down to
        # the nape. Leave the entire helix exposed for the short styles.
        for layer in range(3):
            n = 48 if layer!=2 else 95
            t = np.linspace(0.,1.,15)[None,:]
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            start = rad(70. if self.style=='temples' else 67.)
            end = np.linspace(start,2*np.pi-start,n)[:,None] + .04*toss()
            hand = np.sign(np.sin(end))
            a = end - hand*.15*(1.-t) + .063*toss()*np.sin(np.pi*t)
            rim = self.line((end+np.pi)%(2.*np.pi)-np.pi)
            b1 = rim + [.19,.07,-.015][layer] + toss()*.061
            b0 = np.minimum(1.16,b1 + .72 + .11*toss() + (.49 if layer==0 else 0.))
            if self.style=='temples':
                a = end + hand*.19*(1.-t) + .072*toss()*np.sin(np.pi*t)
                high = self.temple_limit((end+np.pi)%(2.*np.pi)-np.pi)
                b0 = high + toss()*.04
                b1 = np.minimum(b1,high-.11)
            b = b0*(1.-t)+b1*t
            d = direction(a,b)
            amp = np.where(np.abs(np.sin(a))>.93,.62,1.)
            high = (2.5+3.*self.top/12.+toss()*1.7)*np.sin(t*np.pi)
            extra = amp*high*(1. - .65*ease(.2,.8,b)) + (.8 if layer==2 else -1.)
            shade = 1.
            if self.style=='silver':
                extra += (3.5+1.4*toss())*np.sin(2.1*np.pi*t-.52*toss())
                a += .105*np.sin(1.8*np.pi*t+.4*toss()+1.7*a)
                if self.close_part:
                    # Keep the temple wisps in contact as the wave
                    # curls over the sideburn.
                    temple = 1.-ease(1.17,1.52,np.minimum(end,2.*np.pi-end))
                    shade = (1.-.26*temple)[...,None]
                    if layer==2:
                        extra -= 7.*temple
                d = direction(a,b)
            extra -= 6.*(1.-ease(0.,.22,t))
            self.locks(self.at(d,extra),d,([16.,12.,2.0][layer])*(1.+.43*toss()),shade,fine=layer==2)

    def crown(self):
        # Short crop and forward-swept waves. Alternate curl length across
        # the brow so that a row of tips never forms a straight fringe.
        t = np.linspace(0.,1.,12)[None,:]
        for layer in range(5):
            n = 29 if layer!=4 else 74
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            u0 = np.linspace(-1.10,1.10,n)[:,None] + .034*toss()
            finish = [-.10,.38,.72,.96,1.01][layer] + .08*toss()
            curl = self.style!='crop'
            if layer>=3:
                finish += (.15+.098*toss() if curl else -.02) - .024*abs(u0)
                if self.style=='fringe': finish += .08
            v = finish - (.76+.2*toss())*(1.-t)
            swing = (.14+.04*toss()) if curl else .035
            u = u0 + .06*toss()*t + swing*np.sin(t*4.75+u0*3.+.18*toss())
            d = across(u,v)
            peak = (9. if curl else 3.4) + 2.1*toss()
            extra = peak*np.sin(t*np.pi) + (1.3 if layer==4 else -1.)
            extra -= 3.*(1.-ease(0.,.25,t))
            if curl: extra += 3.3*np.sin(t*7.6+u0*7.+.4*toss())
            elif layer>=3: extra -= ease(.66,.98,t)*2.
            self.locks(self.at(d,extra),d,[19,18,16,10,2.8][layer]*(1.+.34*toss()),fine=layer==4)

    def dress_part(self, hand, layer, lane, start, t, u, v, extra):
        # Space the roots along the part rather than letting a random
        # pair take the same path and leave an open notch at the brow.
        phase = lane*18. + hand*1.71 + layer*1.35
        u -= .052*np.sin(7.*t+start)
        v += .67*(lane-start)*(1.-ease(.13,.36,t))
        front = ease(.18,.91,lane)
        if self.style=='part':
            # One long fall across the forehead and a short return
            # over the opposite temple, rather than mirrored curtains.
            sweep = .295 if hand<0 else .068
            brow = lane-.48*t*t-.05*(1.-t)+sweep*np.sin(np.pi*t)
            brow += .033*np.sin(phase+3.6*t)*np.sin(np.pi*t)
            v += .92*front*(brow-v)
        else:
            # The grey wave rolls into the roots in several courses.
            v += front*(.11+.06*np.sin(phase*.62+3.*t))*np.sin(np.pi*t)
        if layer!=1:
            # Rise through the cap within a few mm of the part, then
            # gradually join the longer arc. The two sides interleave.
            part = self.part+.019*np.sin(4.5*lane)+.012*np.sin(phase)+.062*ease(.2,.92,lane)
            lift = part+hand*((.58+.09*np.sin(phase))*t-.029)
            u += (lift-u)*(1.-ease(0.,.29,t))
            root = -1.62+.58*np.cos(phase)+.47*layer+52.*t
            extra += (root-extra)*(1.-ease(.065,.27,t))
        else:
            # This course originates a quarter radian farther out.
            # Keep its short, shaded roots under the long surface wave.
            extra -= 7.*(1.-ease(.19,.45,t))
        # Hold the curl on the skull. An airborne tube at the far
        # temple reads as a gap when the key light comes from behind.
        extra *= 1.-(.57+.23*hand)*front*ease(.03,.29,t)
        # Set the fine layer into the wave rather than tracing a loose
        # second silhouette above it. Tuck the far ends over the ear.
        crown = (1.-front)*np.sin(np.pi*t)
        extra -= crown*([1.4,4.2,4.3][layer]+.43*extra)
        extra -= 4.5*crown*(1.-ease(-.58,-.29,lane))
        extra -= 4.3*ease(.61,.96,t)
        if layer==0:
            # Fair neighbouring guides across the crown. Independent
            # bends can otherwise trade places, opening a slot between
            # two bundles. Keep the outside guides on their own arcs.
            cross = 1.-ease(.35,.63,t)
            for _ in range(2):
                v[1:-1] += .24*cross*(v[:-2]+v[2:]-2.*v[1:-1])
            # Support the sweep above the cap through the trough of
            # each wave. Leave the part itself and the temple ends free.
            fullness = ease(.035,.16,t)*(1.-ease(.32,.54,t))
            fullness = fullness*ease(-.41,.03,lane)*(1.-.45*front)
            extra += fullness*np.maximum(5.4-extra,0.)
        elif layer==2:
            # Let individual tips graze the wave, away from the crown
            # silhouette and part. No second layer floating above it.
            wisp = ease(.12,.27,t)*(1.-ease(.45,.62,t))
            extra += wisp*ease(.03,.26,lane)*(1.4+.53*np.sin(phase))
        return u,v,extra

    def forelocks(self, hand, layer, t, path, up, width):
        # Re-use the front of the inner course and its wisps. Each pair
        # gives the azimuth and elevation of a tip sliding down the skull,
        # not a screen-space cut across the whole front of the wave.
        if self.style=='silver':
            tips = [(-1.08,.235),(-.81,.365),(-.57,.497),(-.38,.565),(-.14,.536),(.09,.595)]
            if hand>0: tips = [(1.12,.22),(.97,.323),(.715,.387),(.525,.478),(.345,.554)]
        else:
            tips = [(-1.11,.19),(-.93,.267),(-.68,.225),(-.55,.332),(-.36,.297),(-.16,.397)]
            if hand>0: tips = [(1.11,.22),(.96,.307),(.77,.258),(.57,.306),(.39,.421)]
        fine = layer==2
        n = len(tips)*(3 if fine else 1)
        lon, lat = np.repeat(tips,3 if fine else 1,axis=0).T[:,:,None]
        seed = np.arange(n)[:,None]*2.38+hand
        if fine:
            lon += .044*np.sin(seed)
            lat -= .038+.054*np.cos(seed*.79)
        # Lift off the parting, then curl back towards the temple. The
        # shorter side follows the head instead of hovering over the ear.
        a0 = self.part+.06+.24*lon+.033*np.sin(seed)
        b0 = .88+.094*np.cos(seed*.53)
        wave = np.sin(np.pi*t)
        a = a0+(lon-a0)*t+(.058+.026*np.cos(seed))*hand*wave
        b = b0+(lat-b0)*t+(.056+.045*np.cos(seed))*wave
        d = direction(a,b)
        lift = (3.6+.92*np.cos(seed)+.85*fine)*wave + 2.4*t - 1.7*(1.-t)
        # Arcs that split from the wave near the part emerge late;
        # don't draw a line straight across the sweep above them.
        cover = ease(.0,.23,self.coverage(a,b))
        lift -= (4.6 if hand>0 else 3.2)*cover
        lift -= 3.*(1.-ease(.13,.47,abs(lon-self.part)))*(1.-ease(.55,.95,t))
        path[-n:] = self.at(d,lift)
        up[-n:] = d
        width[-n:] = (2.1 if fine else 9.6)*(1.+.24*np.sin(seed))

    def parted(self):
        for hand in (-1.,1.):
            for layer in range(3):
                n = 29 if layer<2 else 64
                toss = lambda: self.random.uniform(-1.,1.,(n,1))
                t = np.linspace(0.,1.,19)[None,:]
                lane = np.linspace(-.58,.943,n)[:,None]
                start = lane + .06*toss()
                front = ease(.13,1.02,start)
                u0 = self.part + .05*toss()
                u1 = hand*(1.33+.12*toss())
                if layer==1: u0 += hand*.24
                u = u0+(u1-u0)*(t**.93)
                curl = .12 if self.style!='part' else .32
                v = start - .55*t**2 + (curl*front+.086*toss())*np.sin(np.pi*t)
                extra = 2.5 + (4.+self.top*.33+2.7*toss())*np.sin(np.pi*t)
                if self.style=='bun':
                    v = start - (1.4+.13*toss())*t**2 + .062*np.sin(np.pi*t)
                    extra *= .54
                if self.style in ('silver','part'):
                    wave = np.sin(3.81*np.pi*t+start*3.+.45*toss())
                    extra += (5.9+1.3*toss())*wave
                    v += (.21 if self.style=='part' else .04)*front*np.sin(2.44*t)
                    u += .08*np.sin(7.*t+start)
                    if self.style=='silver':
                        v -= .11*front + .075*np.sin(5.1*t)*front + .115*wave
                        extra += 1.4*wave + 2.8*front*np.sin(3.7*t)
                        if self.close_part:
                            # Full amplitude folds the shorter side back on itself.
                            v += .079*wave
                            extra -= 3.15*wave
                extra -= 6.5*(1.-ease(0.,.22,t))
                # Break up the lower outline of the over-comb with smaller,
                # uneven locks instead of one straight shelf over the brow.
                if layer==2:
                    extra += (1.4+1.70*toss())*np.sin(np.pi*t)
                    v += front*(.039+.031*toss())*np.sin(3.7*t)
                else:
                    v -= front*.045*(1.-t)
                v += front*toss()*.037*np.sin(np.pi*t)
                if self.close_part:
                    u,v,extra = self.dress_part(hand,layer,lane,start,t,u,v,extra)
                d = across(u,v)
                path = self.at(d,extra)
                width = [15.,11.,1.6][layer]*(1.+.38*toss())
                shade = 1.
                if self.close_part:
                    if layer:
                        self.forelocks(hand,layer,t,path,d,width)
                    else:
                        width[1:-1] = np.maximum(width[1:-1],14.)
                    # Shade from the shared part instead of restarting
                    # the dark band at each buried strip's own root.
                    silver = self.style=='silver'
                    distance = abs(np.arcsin(d[...,0])-self.part)
                    root = 1.-ease(.03,.38,distance)
                    tone = ([.84,.77,.72] if silver else [.95,.92,.84])[layer]
                    tone += .085*np.sin(20.*lane+hand+layer)
                    shade = (tone*(1.-(.16 if silver else .08)*root))[...,None]
                self.locks(path,d,width,shade,fine=layer==2,parted=self.close_part)

    def hairline(self):
        # Short wisps comb up from the forehead, across the edge of the
        # part and from the sideburns. Vary density instead of a hard cut.
        n = 194
        toss = lambda: self.random.uniform(-1.,1.,(n,1))
        t = np.linspace(0.,1.,9)[None,:]
        if self.style=='temples':
            a0 = np.linspace(1.18,5.1,n)[:,None] + .06*toss()
            a0 = (a0+np.pi)%(2.*np.pi)-np.pi
            b0 = self.temple_limit(a0) + .04*toss()
            a = a0 + (.33+.21*toss())*t*np.sign(a0)
            b = b0 + .09*np.sin(np.pi*t) - .45*t**2
        else:
            a0 = np.linspace(-1.48,1.48,n)[:,None] + .035*toss()
            spread = .05 if self.style in ('bun','sweep') else .073
            b0 = self.line(a0) + spread*toss()
            a = a0 + (.31+.084*toss())*t*np.tanh((a0-self.part)*7.)
            b = b0 + (.32+.064*toss())*t + .055*np.sin(2.5*t)
        extra = -2.+(6.+1.5*toss())*ease(.0,.37,t)+3.*np.sin(np.pi*t)-4.*ease(.5,.89,t)
        shade = 1.
        if self.close_part:
            # Nest the fine growth under the forelocks, combed in the
            # same direction. End each wisp on its own stretch of brow.
            # Stop at the temple. Keep the sideburns swept back over
            # the ear instead of turning them forwards into the face.
            brow = np.abs(a0[:,0])<1.17
            end = a0[brow]
            offset = end-self.part
            span = np.clip(abs(offset),.24,.42+.088*np.cos(15.*end))
            a[brow] = end-np.sign(offset)*span*(1.-t)
            high = self.line(a[brow,:1])+.14
            b[brow] = high+(b0[brow]-high)*t+.034*np.sin(np.pi*t)
            extra[brow] = .58*extra[brow]-1.6*(1.-t)-5.*(1.-ease(.05,.29,abs(offset)))
            shade = .64 if self.style=='silver' else np.where(brow[:,None,None],.75,1.)
        d = direction(a,b)
        self.locks(self.at(d,extra),d,1.16+.57*toss(),shade,fine=True)

    def tendrils(self):
        # Loose short strands in front of each ear soften the pulled-back bun.
        for side in (-1.,1.):
            n = 18
            t = np.linspace(0.,1.,13)[None,:]
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            wave = np.sin(t*6.45 + toss()*.48)
            a = side*(.92+.083*toss()+.29*t+.075*wave)
            b = .44+.064*toss() - (.71+.126*toss())*t
            d = direction(a,b)
            extra = 1.+(4.+1.35*toss())*t + 2.4*wave
            self.locks(self.at(d,extra),d,1.04+.52*toss(),fine=True)

    def knot(self):
        # Low chignon, coiled around an offset axis at the occiput.
        n = 63
        toss = lambda: self.random.uniform(-1.,1.,(n,1))
        t = np.linspace(0.,1.,15)[None,:]
        a = np.linspace(0.,2.*np.pi,n)[:,None] + 1.85*t + .1*toss()
        b = -1.24 + 2.84*t
        d = np.stack((np.sin(a)*np.cos(b),np.cos(a)*np.cos(b),-np.broadcast_to(np.sin(b),a.shape)),axis=-1)
        centre = [2.,-26.,-90.]
        p = d*np.array([45.,41.,37.])*(1.+toss()[:,:,None]*.055)+centre
        self.locks(p,d,12.+4.*toss())
        # Wisps taper into the temple, rather than straight lines on the cheek.
        n = 13
        s = np.where(np.arange(n)[:,None]<6.,-1.,1.)
        b0 = .57+.035*toss()
        a = s*(.77+.025*toss()+.56*t**.93+.043*np.sin(5.*t+1.8*toss()))
        d = direction(a,b0-(.99+.14*toss())*t)
        extra = (8.+3.2*toss())*np.sin(t*2.5)+4.*t
        self.locks(self.at(d,extra),d,.72+.32*toss(),fine=True)

    def ponytail(self):
        # Bound high at the back, then falling in a single curved fan.
        for layer in range(2):
            n = 54 if layer else 37
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            t = np.linspace(0.,1.,19)[None,:]
            a = np.linspace(-np.pi,np.pi,n,endpoint=False)[:,None]+.14*toss()+.72*t
            length = (182.+23.*toss())*t**1.49
            d = np.stack([np.cos(a),.2*np.sin(a),np.sin(a)],axis=-1)
            centre = np.stack([6.*np.sin(6.*t+a*.08),42.-length,
                               -77.-41.*np.sin(t*2.53)+.1*toss()],axis=-1)
            radius = 21.+7.*np.cos(4.*t)-9.*np.exp(-((t-.3)/.089)**2)+4.*toss()+1.5*layer
            self.locks(centre+d*radius[:,:,None],unit(d),(2. if layer else 14.)*(1.+.27*toss()),fine=bool(layer))

    def bob(self):
        for layer in range(2):
            n = 60 if not layer else 110
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            t = np.linspace(0.,1.,16)[None,:]
            a = np.linspace(.98,5.3,n)[:,None]+.06*toss() + .085*toss()*np.sin(5.*t)
            d = direction(a,1.07-1.10*ease(0.,.61,t))
            p = self.at(d,2.+3.*layer+toss()*2.)
            if self.fit.params["style"]=="long":
                p[:, :, 1] -= (237.+26.*toss())*t**1.87
                p[:, :, 2] += (24.*np.sin(4.*t+a)+55.*ease(1.4,.8,abs(a)))*t**2
                p[:, :, 0] += 13.*np.sin(a)*t**1.2
            else:
                p[:, :, 1] -= (149.+14.*toss())*t**2
            p += d*(17.*np.sin(t*np.pi)-5.*ease(.81,1.,t))[...,None]
            self.locks(p,d,(3. if layer else 19.)*(1.+.47*toss()),fine=layer==1)

    def curls(self):
        for layer in range(2):
            n = 58 if layer else 62
            toss = lambda: self.random.uniform(-1.,1.,(n,1))
            t = np.linspace(0.,1.,19)[None,:]
            start = np.linspace(.89,5.4,n)[:,None]+.09*toss()
            phase = (t*15.+4.*toss())*(1.+.12*toss())
            d = direction(start+.145*np.sin(phase),1.02-1.31*ease(0.,.61,t))
            p = self.at(d,7.+3.*layer+toss()*4.+12.*np.cos(phase))
            p[:,:,1] -= (90.+32.*toss())*t**1.4
            self.locks(p,d,(3. if layer else 22.)*(1.+.44*toss()),fine=bool(layer))

    def finish(self):
        self.cap()
        self.sides()
        crown_start = len(self.chunks)
        if self.style in ('crop','wave','fringe'):
            self.crown()
        elif self.style!='temples':
            self.parted()
        crown_end = len(self.chunks)
        self.hairline()
        if self.fit.params['style']=='curly': self.curls()
        if self.fit.params['style']=='pony': self.ponytail()
        elif self.style=='bun': self.knot()
        if self.style=='bob': self.bob()
        if self.fit.params['style']=='bun': self.tendrils()
        parts = list(zip(*self.chunks))
        p,n,uv,uv2,tint = (np.concatenate(parts[i]) for i in (0,2,3,4,5))
        offsets = np.cumsum([0]+[len(a) for a in parts[0]])
        tri = np.vstack([f+start for f,start in zip(parts[1],offsets)])
        color = np.column_stack([tint,np.ones((len(p),3))])
        if self.close_part:
            # Mark only the corrected over-comb for continuous lighting
            # across both faces of the curled strips (cast_locks).
            color[offsets[crown_start]:offsets[crown_end],1] = 0.
        weights = self.fit.rigid(len(p))
        follow = .80*ease(-101.,-224.,p[:,1])
        weights[:,self.fit.head] -= follow
        weights[:,self.fit.chest] += follow
        return Surface(self.fit.position(p),tri,weights,uv,uv2,color,normal=n)
