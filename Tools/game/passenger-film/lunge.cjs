'use strict';
// A single locked view from the pillow. Coordinates are millimetres in
// camera space: +z points toward the far wall, +y down. No camera dolly.
const {sin,cos,ramp,bump,lerp}=require('./press.cjs');
const focal=775,axis=322;
const project=([x,y,z])=>[640+x*focal/Math.max(40,z),axis+y*focal/Math.max(40,z)];

// Shape-preserving tangents let a rapid move pass through the keyed poses.
function pose(frame,keys) {
  const i=keys.findLastIndex(k=>k[0]<=frame);
  if(i<0)return keys[0].slice(1);
  if(i===keys.length-1)return keys[i].slice(1);
  const a=keys[i],b=keys[i+1],span=b[0]-a[0],t=(frame-a[0])/span;
  return a.slice(1).map((v,index)=>{
    const j=index+1;
    function slope(k) {
      const prev=keys[k-1],here=keys[k],next=keys[k+1];
      if(!prev||!next)return 0;
      const u=(here[j]-prev[j])/(here[0]-prev[0]),w=(next[j]-here[j])/(next[0]-here[0]);
      return u*w<=0?0:2*u*w/(u+w);
    }
    return lerp(v,b[j],t*t*(3-2*t))+t*(1-t)*span*((1-t)*slope(i)-t*slope(i+1));
  });
}

function hem(x,time) {
  return 443-29*sin((x-117)*.0051)+12*sin(x*.013)
    +time.buckle*(36*sin(x*.009+2.6)-12)
    +time.press*(261*Math.exp(-(((x-666)/321)**2))+39);
}

function seam(time,offset) {
  let d='';
  for(let x=-90;x<=1390;x+=10) {
    const y=hem(x,time)+offset*(1+.16*sin(x*.017));
    d+=(d?'L':'M')+x+' '+y;
  }
  return d;
}

function motion(n,cut){
  // k=0 is the first visible frame of the attack. Do not telegraph it
  // through the quilt, the ticket or the camera on the preceding frame.
  const frame=cut.insert[0]+n,k=frame-cut.launch,h=frame-cut.contact;
  return {n,k,h,
    buckle:bump(k,0,2,4,9),press:ramp(k,0,5),
    drop:ramp(frame,cut.launch,cut.contact),
    shock:bump(h,-1,.3,1,5),
    dark:ramp(frame,cut.insert[1]-7,cut.insert[1]-5)
  };
}

module.exports=function lunge(a,cut){
  const {p,group,line,oval,dot,clip,swift}=a;
  const mask=require('./mask.cjs')(a,project);
  const ink='#030e16',deep='#071c26',shadow='#103138',edge='#285257',lit='#628981';
  const gold='#754c2b',amber='#3e2e27',umber='#1d1d1f';
  const bone='#799582',skin='#486f62',dusk='#204142';
  const point=xy=>xy.join(' ');
  const path=(...xy)=>'M'+xy.map(point).join('L')+'Z';
  function shoulders(k){
    // Chest centre, angle of the clavicles, twist. The head hits first.
    const [x,y,z,roll,twist]=pose(k,[
      [-1,118,108,640,-.29,-.28],[0,90,78,577,-.21,-.18],
      [2,23,-3,480,.08,.11],[4,-13,-21,410,.2,.34],
      [7,4,8,336,.12,.18],[13,9,-3,307,-.08,-.14]
    ]);
    const locate=(u,v,d=0)=>[x+u*cos(twist)-v*sin(roll),y+v+u*sin(roll),z+u*sin(twist)+v*.47+d];
    return {locate,z};
  }

  function jacket({locate,z},head) {
    const xy=(...args)=>project(locate(...args));
    const chest=xy(0,225),neck=xy(0,-52),s=focal/z;
    const back=project([head[0],head[1]+70,head[2]+104]);
    p(path([back[0]-52*s,back[1]-24*s],[back[0]+52*s,back[1]-24*s],
      xy(52,63),xy(-58,61)),shadow);
    p(path(xy(-213,12),xy(-178,-44),xy(-110,-60),xy(-65,-65),neck,xy(98,-60),xy(187,-42),
      xy(211,32),xy(185,95),xy(156,812),xy(-189,816),xy(-188,98)),ink);
    p(path(xy(-208,11),xy(-172,-39),xy(-98,-53),xy(-5,-2),xy(67,-54),
      xy(180,-37),xy(198,34),xy(165,98),xy(150,803),xy(-169,806)),amber);
    p(path(xy(-179,-9),xy(-118,-41),xy(-79,-41),xy(-15,23),xy(-114,22),
      xy(-96,52),xy(-154,35),xy(-176,64)),gold);
    p(path(xy(26,4),xy(59,-46),xy(166,-16),xy(122,18),xy(108,70),xy(81,39),xy(97,167),
      xy(66,144),chest,xy(-152,216),xy(-119,80),xy(-156,65)),umber);
    p(path(xy(-113,-37),xy(-54,-69),xy(-2,-2),xy(-63,51)),lit);
    p(path(xy(79,-57),xy(126,-34),xy(43,61),xy(1,1)),edge);
    p(path(xy(105,-55),xy(181,-38),xy(194,1),xy(164,-18),xy(114,-14)),gold);
    p(path(xy(-152,4),xy(-119,117),xy(-127,104),xy(-126,188),xy(-166,78)),umber);
    p(path(xy(-161,73),xy(-46,112),xy(-95,108),xy(-47,147),xy(-149,110)),amber);
    p(path(xy(-173,169),xy(-86,201),xy(-129,172),xy(58,221),xy(158,153),
      xy(147,599),xy(-161,563)),umber);
    p(path(xy(-176,171),xy(-55,282),xy(34,268),xy(-52,287),xy(59,302),xy(118,246),
      xy(95,377),xy(139,320),xy(150,802),xy(-169,806)),ink);
    p(path(xy(-164,-32,-26),xy(-137,-38,-26),xy(161,327,-23),xy(133,340,-23)),deep);
    p(path(xy(-148,-33,-28),xy(-143,-34,-28),xy(149,333,-26),xy(144,335,-26)),edge);
    group(...xy(117,52,-19),()=>swift(0,0,.58,ink),s);
    for(let i=0;i<4;i++)dot(...xy(0,i*48+31),5*s,ink);
  }

  // Each sleeve joins an articulated shoulder, elbow and wrist. Both ends
  // project separately so a hand moving toward us can overtake its elbow.
  function sleeve(start,end,r0,r1,forearm){
    const A=project(start),B=project(end),dx=B[0]-A[0],dy=B[1]-A[1];
    const w0=r0*focal/start[2],w1=r1*focal/end[2],len=Math.hypot(dx,dy);
    group(...A,()=>{
      const at=(x,u)=>point([x*lerp(w0,w1,u),len*u]);
      const shape='M'+at(-1,0)+'C'+at(-1.07,.31)+' '+at(-.81,.43)+' '+at(-.93,.56)
        +'Q'+at(-1.23,.61)+' '+at(-.92,.7)+'Q'+at(-1.06,.81)+' '+at(-.85,1)
        +'L'+at(.88,1)+'Q'+at(1.2,.74)+' '+at(.9,.65)+'Q'+at(1.14,.51)+' '+at(1,0)
        +'C'+point([w0,-1.26*w0])+' '+point([-w0,-1.17*w0])+' '+at(-1,0)+'Z';
      p(shape,ink,Math.min(w0,w1)*.127);
      p(shape,amber);
      clip(shape,()=>{
        p('M'+at(-1,0)+'Q'+point([-.81*w0,-w0*.78])+' '+point([.08*w0,-w0*.92])
          +'L'+at(-.53,.21)+'L'+at(-.41,.16)+'L'+at(-.96,.54)+'L'+at(-.99,.17)+'Z',gold);
        p('M'+point([.13*w0,-.92*w0])+'Q'+at(.44,.22)+' '+at(-.62,.36)
          +'L'+at(.15,.31)+'L'+at(-.49,.49)+'L'+at(.26,.44)+'L'+at(-.91,.71)
          +'L'+at(-.33,.69)+'Q'+at(-.14,.84)+' '+at(-.76,1)+'L'+at(1,1)
          +'L'+at(1.31,.1)+'L'+point([w0,-w0])+'Z',umber);
        p('M'+at(-1,.56)+'Q'+at(-.66,.62)+' '+at(-.15,.51)
          +'L'+at(-.99,.72)+'Z',gold);
        p('M'+at(.93,.72)+'Q'+at(-.14,.81)+' '+at(-.81,.82)
          +'Q'+at(-.04,.91)+' '+at(.92,.81)+'Z',ink);
        if(forearm){
          p(path([-w1,len-.61*w1],[w1,len-.4*w1],[w1,len],[-w1,len]),deep);
          line(-.92*w1,len-.65*w1,.8*w1,len-.43*w1,gold,.082*w1);
        }
      });
    },1,Math.atan2(-dx,dy));
  }

  // Both arms are already travelling past the lens when she enters the
  // shot. One sweeps high, the other low, slightly later than the first.
  function arm(time,torso,i) {
    const s=i?1:-1,t=time.k-(i?0:1.5);
    const shoulder=torso.locate(165*s,6);
    const elbow=pose(t,[
      [-2,71+s*297,129,589],[1,26+s*331,71,426],
      [4,s*315,37,308],[9,s*273,62,212]
    ]);
    const wrist=pose(t,[
      [-2,74+189*s,126-32*s,386],[0,39+191*s,25-69*s,314],
      [2,15+203*s,-20-77*s,224],[4,s*197,17-70*s,144],
      [7,s*202,15-109*s,115],[13,s*178,-95*s,83]
    ]);
    function upper() {
      sleeve(shoulder,elbow,59,52,false);
      sleeve(elbow,wrist,53,42,true);
      const [u,v]=project(wrist),scale=focal/wrist[2];
      group(u,v,()=>{
        oval(0,0,43,32,ink);
        oval(0,-4,41,26,amber);
        p('M-36 -13Q-27 -35 4 -29L32 -21L7 -24L-16 -16L-22 -10Z',gold);
        p('M-38 -6Q-17 -24 20 -21L42 -4L34 17L-33 23Z',deep);
      },s*scale,s*.16,scale);
    }
    return {upper,s,wrist,t};
  }

  // Foreshorten the fingers as each knuckle turns toward the viewer.
  function digit(length,w,curl,hook) {
    const knuckle=length*(.43-.09*curl),tip=length*(1-.35*curl),bend=hook*length;
    const d=(u,v)=>point([u*w+bend*v*v,tip*v]);
    const outline='M'+d(-.94,0)+'Q'+d(-1.25,.32)+' '+d(-.92,.48)
      +'Q'+d(-.88,.63)+' '+d(-.77,.91)+'Q'+d(-.64,1.04)+' '+d(.055,1)
      +'Q'+d(.55,.99)+' '+d(.59,.88)+'Q'+d(.54,.83)+' '+d(.82,.59)
      +'Q'+d(1.21,.37)+' '+d(.88,0)+'Z';
    p(outline,ink,3.35);p(outline,skin);
    p('M'+d(.9,0)+'Q'+d(.91,.24)+' '+d(.78,.44)+'L'+d(.54,.89)
      +'L'+d(-.62,.89)+'L'+d(-.42,.68)+'L'+d(.09,.51)+'L'+d(-.7,.41)
      +'L'+d(.05,.43)+'Z',dusk);
    p('M'+d(-.94,.12)+'Q'+d(-.69,-.12)+' '+d(-.28,.08)
      +'L'+d(-.65,.36)+'L'+d(-.88,.4)+'Z',bone);
    p('M'+d(-.83,.77)+'Q'+d(-.6,.67)+' '+d(.46,.71)+'Q'+d(.66,.97)+' '
      +point([bend*(1+.32*curl)-.57*w,tip+5+10*curl])+'Q'+d(-.28,.89)+' '+d(-.83,.77)+'Z',ink);
    p('M'+d(-.75,.78)+'Q'+d(-.63,.69)+' '+d(.09,.74)+'L'+d(-.44,.88)+'Z',skin);
    line(-.69*w,knuckle,.24*w,knuckle-1,deep,1.28);
  }

  function hand({s,wrist,t}) {
    const [x,y]=project(wrist),size=focal/wrist[2];
    const fold=ramp(t,0,4),scoop=1-ramp(t,-1,2),flex=1-.78*fold;
    const palm=1/(1-(51*flex+43*fold)/Math.max(123,wrist[2]));
    group(x,y,()=>{
      const back='M-28 -11Q-13 -16 27 -14Q25 4 35 25L32 48L-19 59L-39 36Q-48 26 -26 4Z';
      p(back,ink,7);p(back,skin);
      p('M-25 -7L-15 17L-23 38L-3 9L-8 39L8 21L6 35L24 24L19 4L36 30L30 46L-21 56L-38 33Z',dusk);
      p('M-24 1L-16 3L-30 24L-35 25ZM-9 14L-15 37L-23 33ZM5 8L4 29L-1 31Z',bone);
      for(let j=3;j>=0;j--){
        const curl=.08+(.64+.08*j)*fold;
        const angle=[.127,.035,-.013,-.092][j]+(.123*flex-.026)*(1.51-j)+.06*sin(t*1.2+j)*scoop;
        const knuckle=1+(palm-1)*[.91,1,.83,.74][j];
        group(-22+16.4*j,[36,39,36,30][j],()=>{
          digit([57,68,64,54][j],8.61-j*.51,curl,
            [.016,-.013,-.058,-.11][j]-(.081+.064*j)*fold-.18*scoop);
        },knuckle,angle,knuckle*(1+.28*scoop-.33*fold));
      }
      group(-33,19,()=>{
        digit(47,10,.67-.32*flex,.18+.16*fold);
      },1+.47*(palm-1),.66+.27*flex-.28*fold);
      line(-28,-9,24,-13,ink,11);
      line(-28,-12,24,-16,s>0?gold:edge,3);
    },s*size,s*(.48+.46*ramp(t,-1,3)+.42*fold-.21*scoop),size*(.83-.12*scoop+.13*fold));
  }

  function draw(time,blanket) {
    const {k}=time;
    if(k<0)return blanket(time);
    // Start mid-flight. Four frames carry the face from the lower right
    // across the pillow. It never backs away to make a second pass.
    const head=pose(k,[
      [-1,88,92,430,-.29,.15,.33],[0,51,33,346,-.19,.09,.18],
      [1,19,-12,296,-.09,-.06,.04],[2,-7,-42,242,.11,-.12,-.15],
      [4,-13,-18,182,.21,.09,-.23],[6,3,-14,172,.086,.15,-.10],
      [9,14,-18,165,-.13,.08,.09],[14,9,-23,151,-.16,-.02,.18],
      [18,5,-28,149,-.17,-.06,.20]
    ]);
    const torso=shoulders(k),arms=[arm(time,torso,0),arm(time,torso,1)];
    jacket(torso,head);
    blanket(time);
    arms.forEach(v=>v.upper());
    mask(head,time);
    arms.forEach(hand);
  }
  return {pose:n=>motion(n,cut),draw,hem,seam};
};
