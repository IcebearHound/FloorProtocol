// Line 7's two-colour print, with one very warm spot colour. Logical film gate: 1280 × 720.
'use strict';
const {createCanvas, Path2D, GlobalFonts} = require('@napi-rs/canvas');
const path = require('node:path');

const ink='#102f39', blue='#194853', mid='#286469', sea='#00716b', teal='#169486', mint='#80cfb8';
const paper='#fff5d9', pale='#fffaf0', gold='#ffbc41', warm='#f88038', red='#d94632';
const skin='#ffc592', blush='#eb8860', night='#092733';
const pi=Math.PI, {sin,cos}=Math;
const unit=x=>Math.max(0,Math.min(1,x));
const ease=x=>unit(x)**2*(3-2*unit(x));
const ramp=(x,a,b)=>ease((x-a)/(b-a));
const lerp=(a,b,t)=>a+(b-a)*t;
const bump=(t,a,b,c,d)=>ramp(t,a,b)*(1-ramp(t,c,d));

function press(project,scale=1) {
  for(const [family,file] of Object.entries({Hei:'NotoSansCJKsc-Regular.otf',Song:'NotoSerifSC-Variable.ttf',DIN:'Oswald-Variable.ttf'}))
    if(!GlobalFonts.registerFromPath(path.join(project,'assets','fonts',file),family)) throw Error(file);
  const frame=createCanvas(1280*scale,720*scale), c=frame.getContext('2d');
  c.scale(scale,scale);
  c.lineCap='round'; c.lineJoin='round';

  function group(x,y,fn,s=1,angle=0,sy=s) {
    c.save(); c.translate(x,y); c.rotate(angle); c.scale(s,sy); fn(); c.restore();
  }
  function fade(alpha,fn) {
    if(alpha<=0)return;
    c.save(); c.globalAlpha*=Math.min(alpha,1); fn(); c.restore();
  }
  function clip(d,fn) {
    c.save(); c.clip(new Path2D(d)); fn(); c.restore();
  }
  function mask(x,y,w,h,rad,fn) {
    c.save(); c.beginPath(); c.roundRect(x,y,w,h,rad); c.clip(); fn(); c.restore();
  }
  function pathInk(d,col,line=0) {
    const p=new Path2D(d);
    if(line) { c.strokeStyle=col; c.lineWidth=line; c.stroke(p); }
    else { c.fillStyle=col; c.fill(p); }
  }
  function box(x,y,w,h,col,r=0,width=0) {
    if(!r&&!width) { c.fillStyle=col; c.fillRect(x,y,w,h); return; }
    c.beginPath(); c.roundRect(x,y,w,h,r);
    if(width) { c.strokeStyle=col; c.lineWidth=width; c.stroke(); }
    else { c.fillStyle=col; c.fill(); }
  }
  function line(x,y,a,b,col,width=2) {
    c.strokeStyle=col; c.lineWidth=width; c.beginPath(); c.moveTo(x,y); c.lineTo(a,b); c.stroke();
  }
  function oval(x,y,w,h,col,width=0) {
    c.beginPath(); c.ellipse(x,y,w,h,0,0,pi*2);
    if(width){ c.lineWidth=width; c.strokeStyle=col; c.stroke(); }
    else { c.fillStyle=col; c.fill(); }
  }
  function dot(x,y,r,col,width=0){oval(x,y,r,r,col,width);}
  function gradient(y,end,...colors) {
    const g=c.createLinearGradient(0,y,0,end);
    colors.forEach((col,i)=>g.addColorStop(i/(colors.length-1),col));
    return g;
  }
  function type(text,x,y,size,col,opts={}) {
    const {face='Hei',align='left',bold=0,space=0}=opts;
    c.font=size+'px '+face;
    c.textAlign=align; c.textBaseline='middle';
    c.fillStyle=col; c.strokeStyle=col;
    if(bold)c.lineWidth=bold;
    const glyph=(s,xx)=>{ if(bold)c.strokeText(s,xx,y); c.fillText(s,xx,y); };
    if(!space) {glyph(text,x); return;}
    const advance=[...text].map(ch=>c.measureText(ch).width+space);
    const width=advance.reduce((a,b)=>a+b,0)-space;
    let xx=x-width*({left:0,center:.5,right:1}[align]);
    c.textAlign='left';
    [...text].forEach((ch,i)=>{glyph(ch,xx);xx+=advance[i];});
  }
  const center=(txt,x,y,size,col,bold=0,face='Hei',space=0)=>type(txt,x,y,size,col,{align:'center',bold,face,space});
  const num=(txt,x,y,size,col,bold=1)=>center(txt,x,y,size,col,bold,'DIN');
  function dots(x,y,w,h,col,step=10,radius=2) {
    c.fillStyle=col; c.beginPath();
    for(let j=0;j*step<h;j++)
      for(let i=0;i*step<w;i++) {
        const a=x+(i+(j%2)/2)*step, b=y+j*step;
        c.moveTo(a+radius,b); c.arc(a,b,radius,0,2*pi);
      }
    c.fill();
  }
  function arrow(x,y,s,col,rot=0) {
    group(x,y,()=>pathInk('M-32 -6H4V-23L32 0L4 23V6H-32Z',col),s,rot);
  }
  function rivet(x,y,r=4,col=mid) {
    dot(x,y,r,col); line(x-r*.6,y+r*.4,x+r*.6,y-r*.4,'#ffffff70',r*.38);
  }
  // The forked tail also appears on the train, luggage tag, envelope and crockery.
  function swift(x,y,s,col,beat=0) {
    group(x,y,()=>{
      pathInk('M-35 -9L-10 -5Q7 -16 16 -6L26 -3L16 -1Q13 9 -11 4L-32 12L-22 1Z',col);
      group(0,-2,()=>pathInk('M8 1Q-1 -22 -57 -23Q-25 -16 -17 -3L-28 -4Q-12 9 8 1Z',col),1,beat*.32);
      pathInk('M9 -2Q4 15 -28 23L-10 1Z',col);
    },s);
  }
  function mark(x,y,s,col) {
    group(x,y,()=>{
      pathInk('M-38 2L0 -27L38 2M-28 3V27H28V3',col,6);
      swift(6,5,.49,col);
    },s);
  }
  function enamel(x,y,w,h,col) {
    box(x+5,y+9,w,h,'#08233138',12); box(x,y,w,h,col,10);
    box(x+6,y+6,w-12,h-12,paper,6,1.7);
    for(const i of [x+17,x+w-17]) for(const j of [y+17,y+h-17]) rivet(i,j,3.7,'#ffffff88');
  }
  function lamp(x,y,r,lit=true) {
    dot(x,y,r+5,night); dot(x,y,r+2,mid);
    if(lit) dot(x,y,r*2.45,'#ffcc4833');
    dot(x,y,r,lit?gold:ink); dot(x-r*.21,y-r*.28,r*.43,lit?pale:blue);
  }
  function ticks(x,y,length,step,col,horizontal=true) {
    for(let i=0;i<length;i+=step) {
      const len=i%(step*5)===0?14:7;
      if(horizontal) box(x+i,y,2,len,col); else box(x,y+i,len,2,col);
    }
  }
  function check(x,y,r,col,v=1) {
    if(v<=0)return;
    group(x,y,()=>{
      line(-12,0,-12+9*unit(v*3),9*unit(v*3),col,5);
      if(v>1/3)line(-3,9,-3+17*(v*1.5-.5),9-20*(v*1.5-.5),col,5);
    },r/14);
  }
  return {frame,c,group,fade,clip,mask,p:pathInk,box,line,oval,dot,gradient,type,center,num,dots,arrow,rivet,
    swift,mark,enamel,lamp,ticks,check};
}
module.exports={press,ink,blue,mid,sea,teal,mint,paper,pale,gold,warm,red,skin,blush,night,
  pi,sin,cos,unit,ease,ramp,lerp,bump};
