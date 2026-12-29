'use strict';
// Three exposures of the same passenger. Only the hands still belong to the
// printed instructions. All animation is baked offline; no camera is used.
const path=require('node:path');
const {createCanvas,loadImage}=require('@napi-rs/canvas');
const {sin,cos,ramp,bump,lerp}=require('./press.cjs');

// The glass and impact plates have different perspective, but the lit eye
// is our pivot in both. Keep the lashes fixed when the gaze changes.
async function plate(file,gain) {
  const src=await loadImage(path.join(__dirname,'plates',file));
  const film=createCanvas(1254,1254);
  const ctx=film.getContext('2d');
  ctx.drawImage(src,0,0,film.width,film.height);
  // The visitor in the pane dissolves into the dark. In the last shot
  // the open mouth runs off the bottom instead, with no visible chin.
  const matte=file==='bed.png'?ctx.createLinearGradient(0,0,1254,0)
    :ctx.createRadialGradient(627,592,374,627,592,625);
  if(file==='bed.png'){
    matte.addColorStop(0,'#0000');matte.addColorStop(.12,'#000');
    matte.addColorStop(.88,'#000');
  }else matte.addColorStop(.66,'#000');
  matte.addColorStop(1,'#0000');
  ctx.globalCompositeOperation='destination-in';
  ctx.fillStyle=matte;ctx.fillRect(0,0,1254,1254);
  ctx.globalCompositeOperation='source-over';
  // Projector exposure, preserving detail in the wet highlights.
  const colour=ctx.getImageData(0,0,1254,1254);
  for(let i=0;i<colour.data.length;i+=4)for(let k=0;k<3;k++){
    const v=colour.data[i+k];
    colour.data[i+k]=v*(1+gain*(1-v/255));
  }
  ctx.putImageData(colour,0,0);
  // Only the inside of the orbit deforms. Sample the original negative
  // every frame, never accumulate resampling damage from the previous one.
  function eye(cx,cy,rx,ry) {
    const x0=cx-rx,y0=cy-ry,w=2*rx,h=2*ry;
    const base=ctx.getImageData(x0,y0,w,h).data;
    const out=ctx.createImageData(w,h);
    out.data.set(base);
    return function shift(dx,dy,veil=0) {
      for(let y=0,i=0;y<h;y++)for(let x=0;x<w;x++,i+=4) {
        const r2=(x/rx-1)**2+(y/ry-1)**2;
        const influence=1-ramp(r2,.1,.94);
        if(!influence)continue;
        const u=x-dx*influence,v=y-dy*influence;
        const a=Math.floor(u),b=Math.floor(v),j=4*(a+b*w);
        const du=u-a,dv=v-b;
        for(let k=0;k<3;k++){
          const top=lerp(base[j+k],base[j+4+k],du);
          const bot=lerp(base[j+w*4+k],base[j+w*4+4+k],du);
          out.data[i+k]=lerp(top,bot,dv)*(1+veil*influence);
        }
        out.data[i+3]=255;
      }
      ctx.putImageData(out,x0,y0);
    };
  }
  return {film,eye};
}

module.exports = async function visitor(a) {
  const {c,p,group,fade,clip,box,oval,dot,line,gradient}=a;
  const [glass,cold,close]=await Promise.all([
    plate('window.png',.27),plate('cold.png',.51),plate('bed.png',.58)
  ]);
  const stare=glass.eye(475,495,81,33);
  const roll=cold.eye(471,495,80,30);
  const watch=close.eye(408,416,104,45);
  const wet='#07171c',shade='#112a2e',cut='#28433f',jade='#476054';
  const wax='#8a9674',leaf='#cabe84',bone='#f0dd9a';
  function hatch(d,x,y,w,h,col,spacing=3,angle=-.64,weight=.58) {
    clip(d,()=>group(x,y,()=>{
      for(let i=-w;i<w;i+=spacing) {
        const s=sin(i*4.2);
        line(i,-h,i+2+s,h,col,weight*(1+.32*s));
      }
    },1,angle));
  }
  function across(from,to,...colors) {
    const g=c.createLinearGradient(from,0,to,0);
    colors.forEach((col,i)=>g.addColorStop(i/(colors.length-1),col));
    return g;
  }

  // The woman never turns to camera. The small catchlight moves inside
  // the lid, stops dead, and remains there while the train moves.
  function face(dx,dy,frost) {
    if(frost<1){
      stare(dx,dy,.26);
      c.drawImage(glass.film,-627,-495);
    }
    if(frost>0){
      roll(dx,dy,.97);
      fade(frost,()=>c.drawImage(cold.film,-627,-495));
    }
  }

  // Condensation belongs to the pane, not to the head. A few drops travel
  // faster than their trails evaporate, even after the tunnel has ended.
  function glassMark(t) {
    const fog=c.createRadialGradient(0,0,10,0,0,126);
    fog.addColorStop(0,'#c4f0f64b');fog.addColorStop(.59,'#bedde31e');fog.addColorStop(1,'#a3c8cf00');
    oval(0,0,137,83,fog);
    for(let n=1;n<=46;n++){
      const x=113*sin(233*n), y=44*cos(127*n)-3;
      const size=(2.1+.9*cos(n))*(1-Math.abs(x)/174)*(.62+.38*sin(n*21));
      const dribble=n%9?0:62*ramp(t,(n%8)*.11,1.85+(n%4)*.12);
      if(dribble>0)line(x,y,x,y+dribble,'#c3f8ef2a',size*.72);
      oval(x,y+dribble,size,size*1.7,'#0112217c');
      dot(x-.31*size,y+dribble-.57*size,size*.46,'#e2ffffaa');
    }
  }

  // All coordinates below are in 24 fps film frames. The lens catches the
  // jaw first; impact drives the camera back, then her near eye fills it.
  // The head and jaw have separate travel, with the jaw lagging by 3 frames.
  function impact(n) {
    const crash=ramp(n,-1,2), recoil=ramp(n,2,6), press=ramp(n,7,16);
    const pin=ramp(n,16,22), smother=ramp(n,22,28);
    const jolt=Math.exp(-n*.21);
    const tremor=sin(n*2.33)*(jolt*29+1.7);
    const reach=.77+.29*crash-.19*recoil+.14*press+1.11*pin+1.5*smother;
    const x=675-37*crash+28*recoil-56*press+24*pin+tremor;
    const y=184-84*crash+33*recoil+44*press+134*pin+16*smother+cos(n*1.78)*(36*jolt+2);
    const angle=-.26+.32*crash-.18*recoil-.07*press+.48*pin+.11*smother;
    const hold=bump(n,3,9,13,16);
    const centre=627-212*pin;
    const jaw=.60+.47*ramp(n,1,6)-.1*hold+.11*ramp(n,9,15);
    watch(-8+12*pin,15*ramp(n,12,14),.24+hold*.46);
    box(0,0,1280,720,'#010307');
    function pass(scale,drift) {
      group(x+drift,y,()=>{
        // The lower lip and slack chin open out of the bottom of the frame.
        c.drawImage(close.film,0,0,1254,827,-centre,-416,1254,827);
        c.drawImage(close.film,0,826,1254,428,-centre,410,1254,428*jaw);
        // Damp locks lag rather than rotating as a rigid part of the face.
        for(let i=0;i<13;i++){
          const a=i<6?213+i*13:764+(i-6)*28;
          const dx=(i<6?1:-1)*(53+cos(i*3)*45);
          const drag=83*sin(n*.61+i*.23)*jolt-98*pin+28*sin(n*.29+i*.89);
          c.beginPath();
          c.moveTo(a-centre,-416);
          c.bezierCurveTo(a-centre+dx,-121,a-centre-dx+drag,119,a-centre+1.4*drag,906);
          c.strokeStyle=i%4?'#020508bc':'#1119297d';
          c.lineWidth=i%3?1.6:3.3;
          c.stroke();
        }
      },scale,angle+.019*sin(n*2.59));
    }
    pass(reach,0);
    // Motion smear on the two accelerations only, never an artificial flash.
    const shutter=.29*bump(n,-1,0,1,3)+.23*bump(n,16,19,20,22);
    if(shutter>0)fade(shutter,()=>pass(reach*.88,-21));
    const vignette=c.createRadialGradient(x-111,y+91,110,607,321,715);
    vignette.addColorStop(0,'#02030900');
    vignette.addColorStop(.72,'#0308152d');
    vignette.addColorStop(1,'#00030bdd');
    box(0,0,1280,720,vignette);
    fade(ramp(n,23,26),()=>box(0,0,1280,720,'#01050a'));
  }
  // Fingers come from behind the lip of the shutter and, on the last
  // impression, from behind the bottom edge of the safety film itself.
  function fingertip(length,turn) {
    group(0,0,()=>{
      const shape='M-12 -8Q-14 10 -10 16L-9 36Q-11 46 -5 50Q4 54 8 46Q11 42 9 35L13 12L10 -9Z';
      p(shape,across(-12,12,shade,wax,wax,jade,wet));
      p('M-9 4Q-8 10 5 12L-8 12L-5 27L-10 34Z',cut);
      p('M-7 35L-6 42Q-5 49 -1 50Q6 48 6 34Q-1 30 -7 35Z',cut);
      p('M-7 36Q-5 31 5 34L2 46L-1 48L-6 46Z',gradient(34,48,jade,'#a6a775','#ded093'));
      p('M-6 43L-5 36L-3 36',leaf,.79);
      for(let k=0;k<3;k++) {
        const y=13+k*2.42;
        p('M-8 '+y+'q6 -1 12 1',cut,.7);
      }
      p('M-6 21L-5 28M-7 30L-3 29',leaf,.86);
      hatch(shape,8,21,7,33,'#0716177a',1.61,-.18,.67);
    },1,turn,length);
  }
  function hook(curl) {
    for(let i=0;i<4;i++) {
      const l=[.77,1.04,1.19,.96][i];
      const x=[-51,-22,10,42][i];
      const turn=(i-1.35)*(.107+.121*curl);
      group(x,-9+3*cos(i+curl),()=>{
        oval(5,22*l,12,31*l,'#00101c96');
        fingertip(l,turn);
      });
    }
  }
  function reach(turn) {
    // A repeat of the cheerful yellow cuff. This hand is taking the slip
    // from below the table, not handing it out from the serving window.
    p('M-70 258L-49 72L-69 27L-57 -11L32 -19L67 39L55 87L79 244Z',wet);
    p('M-64 55L-58 4L-52 -15L42 -6L60 52L40 103L-51 96Z',gradient(-8,103,wax,jade,shade));
    for(let i=0;i<4;i++) {
      const x=-49+29*i, y=[-46,-76,-86,-59][i];
      group(x,8,()=>{
        const m='M-11 6L-8 '+y+'L9 '+y+'L14 9L8 43L0 11L-8 36Z';
        p(m,across(-11,14,wet,wax,jade,cut));
        hatch(m,-1,-10,18,85,'#18312c8a',1.73,.28,.64);
        group(0,y+9,()=>fingertip(.69,.04),-1,0,-1);
        line(-7,y+9,5,y+8,shade,1.7);
        line(-8,-17,2,-19,jade,1.6);
      },1,(i-1.5)*.127+turn*.039*sin(i+2));
    }
    p('M24 3Q26 -36 52 -50L81 -56L89 -42L67 -29Q68 20 47 38L32 45Z',jade);
    p('M38 -26L54 -47L81 -56L90 -41L75 -36L67 -38L49 -18Z',wax);
    p('M54 4L59 -27L70 -32L66 4L43 43Z',cut);
    p('M-61 127L56 103L91 244H-90Z','#ad652e');
    box(-61,73,121,92,'#13474b',14);
    box(-42,79,85,78,'#bfbc8e',12);
    box(-35,86,71,64,'#df9e34',8);
    box(-27,112,53,13,shade,3);
    line(-28,100,-28,130,shade,4);
    line(24,113,24,130,shade,4);
    dot(-18,101,5,bone);
  }
  return {visitor:face,glassMark,impact,hook,reach};
};
