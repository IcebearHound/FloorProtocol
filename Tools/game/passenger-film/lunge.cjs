'use strict';
// A single locked view from the pillow. Coordinates are millimetres in
// camera space: +z points toward the far wall, +y down. No camera dolly.
const {sin,cos,ramp,bump,lerp}=require('./press.cjs');
const focal=775,axis=322;
const project=([x,y,z])=>[640+x*focal/Math.max(40,z),axis+y*focal/Math.max(40,z)];
const atBed=(x,y,z)=>[(x-640)*z/focal,(y-axis)*z/focal,z];
const between=(a,b,t)=>a.map((v,i)=>lerp(v,b[i],t));

// Shape-preserving tangents: planted fingers stay put when keys repeat,
// but a fast pass through neighbouring poses does not stop at every key.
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

// Anchors are hits on the blanket, not points on the moving shoulders.
const holds=[503,948];
function hem(x,time) {
  const [left,right]=time.weight;
  return 443-29*sin((x-117)*.0051)+12*sin(x*.013)
    +22*left*Math.exp(-(((x-holds[0])/76)**2))
    +24*right*Math.exp(-(((x-holds[1])/77)**2))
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
  const first=cut.insert[0], lunge=cut.launch-first, contact=cut.contact-first;
  const right=n-(cut.brace[0]-first),left=n-(cut.brace[1]-first);
  const k=n-lunge,h=n-contact;
  return {n,k,h,left,right,
    weight:[ramp(left,-2,5)*(1-ramp(k,3,7)),ramp(right,-2,5)*(1-ramp(k,-1,3))],
    buckle:bump(k,1,8,11,17),press:ramp(k,-4,12),
    drop:ramp(k,-17,-10),
    shock:bump(h,-1,.3,1,5),
    dark:ramp(h,14,18)
  };
}

module.exports=function lunge(a,cut){
  const {p,box,group,line,oval,dot,fade,clip,swift}=a;
  const mask=require('./mask.cjs')(a,project);
  const ink='#030e16',deep='#071c26',shadow='#103138',edge='#285257',lit='#628981';
  const gold='#754c2b',amber='#3e2e27',umber='#1d1d1f',sun='#f1b743';
  const bone='#799582',skin='#486f62',dusk='#204142';
  const point=xy=>xy.join(' ');
  const path=(...xy)=>'M'+xy.map(point).join('L')+'Z';
  function shoulders(k){
    // Chest centre, angle of the clavicles, twist. The spine goes past
    // the rail well after the wrists, and lags the head on contact.
    const [x,y,z,roll,twist]=pose(k,[
      [-40,124,350,1120,.06,.25],[-25,130,134,1040,-.06,.14],
      [-13,84,2,884,-.18,-.20],[-6,65,-19,841,-.16,-.23],
      [0,113,29,902,-.19,-.31],[6,7,-43,689,.10,.15],
      [11,-27,-19,433,.18,.29],[15,12,17,359,.09,.22],
      [19,6,-11,372,.02,.06],[25,-6,-32,306,-.12,-.26]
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

  function arm(time,torso,i) {
    const s=i?1:-1,age=i?time.right:time.left,t=time.k-(i?0:3.5);
    const weight=time.weight[i];
    const x=holds[i]+(i?-3:4)*weight*bump(time.k,-24,-8,-6,0);
    const y=hem(x,time),rise=ramp(age,-9,-2),grip=ramp(age,-2,4);
    const release=ramp(t,-1,4),catchLens=ramp(t,3,10),fold=ramp(t,6,12);
    const shoulder=torso.locate(165*s,6);
    const elbow=pose(t,[
      [-36,66+s*262,288,874],[-26,55+s*290,215,837],[-11,52+s*313,86,788],
      [-2,72+s*314,87,749],[5,6+s*318,51,548],[10,10+s*314,88,363],
      [15,s*304,107,238],[26,s*243,71,170]
    ]);
    const root=atBed(x+7*s*(1-grip),y+55-93*rise+29*grip,642);
    const snatch=pose(t,[
      [-2,root[0],root[1],root[2]],
      [3,14+210*s,29-51*s,526],[7,17+213*s,-46-78*s,295],
      [11,s*177,21-61*s,153],[15,s*201,13-93*s,114],
      [20,s*191,3-87*s,89],[26,s*180,-80*s,74]
    ]);
    const wrist=between(root,snatch,release);
    function upper() {
      sleeve(shoulder,elbow,59,52,false);
      sleeve(elbow,wrist,53,42,true);
      const [u,v]=project(wrist),scale=focal/wrist[2];
      // A cuff rolls over the far edge first. The fingers don't exist on
      // our side of the quilt until the hand is high enough to hook over.
      group(u,v,()=>{
        oval(0,0,43,32,ink);
        oval(0,-4,41,26,amber);
        p('M-36 -13Q-27 -35 4 -29L32 -21L7 -24L-16 -16L-22 -10Z',gold);
        p('M-38 -6Q-17 -24 20 -21L42 -4L34 17L-33 23Z',deep);
      },s*scale,s*.16,scale);
    }
    return {upper,age,s,wrist,grip,release,catchLens,fold,t};
  }

  // A finger folds at both knuckles. The first row of joints flattens on
  // contact with the blanket; during the dive they reach over the lens.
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

  function hand(arm,i) {
    const {age,s,wrist,grip,release,catchLens,fold,t}=arm;
    if(age<=-6)return;
    const [x,y]=project(wrist),size=focal/wrist[2],hook=ramp(age,-6,-1);
    const flex=release*(1-.78*fold);
    const scoop=bump(t,1,5,6,10);
    // The leading knuckle comes closer than the wrist as she reaches.
    // Foreshortening hides the back of the wristband during the turn.
    const palm=1/(1-(51*flex+43*fold)/Math.max(123,wrist[2]));
    group(x,y,()=>{
      // The palm rolls toward us over the cuff, then flattens under load.
      // The thumb and index are the last things to leave the mattress.
      const back='M-28 -11Q-13 -16 27 -14Q25 4 35 25L32 48L-19 59L-39 36Q-48 26 -26 4Z';
      p(back,ink,7);p(back,skin);
      p('M-25 -7L-15 17L-23 38L-3 9L-8 39L8 21L6 35L24 24L19 4L36 30L30 46L-21 56L-38 33Z',dusk);
      p('M-24 1L-16 3L-30 24L-35 25ZM-9 14L-15 37L-23 33ZM5 8L4 29L-1 31Z',bone);
      for(let j=3;j>=0;j--){
        const curl=ramp(age,-1.6+j*.62,4+j*.57)*(.67-.59*release)+(.64+.08*j)*fold;
        const extend=ramp(age,-5+j*.41,.35+j*.36);
        const angle=[.127,.035,-.013,-.092][j]+(.123*flex-.026*grip)*(1.51-j)+.06*sin(t*1.2+j)*scoop;
        const knuckle=1+(palm-1)*[.91,1,.83,.74][j];
        group(-22+16.4*j,[36,39,36,30][j],()=>{
          digit([57,68,64,54][j],8.61-j*.51,curl,
            [.016,-.013,-.058,-.11][j]-(.081+.064*j)*fold-.18*scoop);
        },knuckle,angle,knuckle*(.24+.76*extend)*(1+.28*scoop-.33*fold));
      }
      group(-33,19,()=>{
        digit(47,10,.67*grip-.32*flex,.18+.16*fold);
      },1+.47*(palm-1),.66+.27*flex-.28*fold);
      if(i){
        group(0,-13+3*scoop,()=>{
          box(-35,-13,70,26,ink,5);box(-27,-20,54,39,edge,9);
          box(-22,-17,44,33,'#c39650',7);box(-18,-13,36,26,'#985927',4);
          line(-11,-6,-11,6,ink,2);line(10,-1,10,6,ink,2);
          box(-10,-1,20,5,ink);dot(-5,-5,3,sun);
          p('M-20 -13H15L-16 -4Z','#ffcf764d');
          fade(.87*release,()=>box(-35,-20,70,40,deep,8));
        },.94-.13*scoop,-.068-.6*scoop,.94-.63*release);
      } else {
        line(-28,-9,24,-13,ink,11);
        line(-28,-12,24,-16,edge,3);
      }
    },s*size,s*(.18-.14*grip+.29*release+.63*catchLens+.47*fold-.28*scoop),
      size*hook*(.83-.12*scoop+.13*fold));
  }

  function draw(time,blanket) {
    const {k,n}=time;
    if(time.right<=-10)return blanket(time);
    // The brow first appears from under the top edge of the quilt, not
    // by changing opacity. Rotations below are yaw, pitch and roll.
    const head=pose(k,[
      [-48,133,378,1068,-.19,.72,.26],[-35,153,308,982,-.22,.73,.27],
      [-27,127,186,914,-.23,.72,.27],[-17,85,60,805,-.15,.55,.29],
      [-11,70,-16,748,-.16,.3,.24],[-6,86,-30,712,-.10,.18,.16],
      [-1,103,-3,764,-.19,.31,.225],[2,84,-39,689,-.14,.15,.13],
      [6,15,-85,499,.03,-.11,-.08],[9,-19,-69,313,.19,-.10,-.23],
      [12,-12,-31,206,.20,.07,-.21],[14,4,-27,198,.105,.13,-.09],
      [17,16,-39,233,-.14,.14,.04],[20,10,-32,222,-.18,.08,.11],
      [24,2,-33,180,-.10,-.08,.14],[28,-6,-52,105,.06,-.15,.04]
    ]);
    const torso=shoulders(k),arms=[arm(time,torso,0),arm(time,torso,1)];
    jacket(torso,head);
    arms.forEach(v=>v.upper());
    blanket(time);
    if(k<0){
      const rim=seam(time,142*ramp(k,-11,0));
      clip(rim+'V-220H-90Z',()=>mask(head,time));
    }else mask(head,time);
    arms.forEach(hand);
  }
  return {pose:n=>motion(n,cut),draw,hem,seam,holds};
};
