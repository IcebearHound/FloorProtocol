'use strict';
// Original, silent picture negative + PA mix -> the campaign's native Theora print.
// node bake.cjs PROJECT FFMPEG MIX.wav  or  node bake.cjs PROJECT --frame N OUTPUT.png
process.env.DISABLE_SYSTEM_FONTS_LOAD='1';
const fs=require('node:fs');
const path=require('node:path');
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const {press,ink,night,paper,teal,mint,gold,sea,ramp}=require('./press.cjs');
const cut=require('./cut.json');
const [project,command,source,out]=process.argv.slice(2);
const fps=24;
const a=press(project);
Object.assign(a,require('./cast.cjs')(a));
const draw=[...require('./commute.cjs')(a),...require('./ward.cjs')(a)];
const {frame,c,mask,box,center,mark}=a;
const start=[0];
for(const scene of cut)start.push(start.at(-1)+scene.frames);
const length=start.at(-1);
if(cut.length!==draw.length)throw Error('Cut and reel differ');
console.log('Frames:',start.join(' '),'seconds:',length/fps,'meal:',start[5]/fps,cut[5].frames/fps);

function caption(index,n) {
  // Keep type ahead of the grain; leave room for the player's brief skip hint.
  const line=cut[index].captions.findLast(([time])=>n>=time*fps)[1];
  box(0,612,1280,108,night);
  box(0,612,1280,5,teal);
  box(0,612,1280*(start[index]+n)/length,5,gold);
  mark(86,668,.8,mint);
  box(144,644,2,47,sea);
  c.font='37px Hei';
  if(c.measureText(line).width>895)throw Error('Break the caption: '+line);
  center(line,640,666,37,paper,.93);
}

function expose(frameNumber) {
  if(frameNumber<0||frameNumber>=length) throw Error('Frame outside the gate');
  const index=start.findLastIndex(at=>at<=frameNumber);
  const n=frameNumber-start[index], duration=cut[index].frames;
  const next=()=>draw[index](n/duration);
  c.clearRect(0,0,1280,720);
  // Transition on a passing mullion, a sheet of carbon paper and the dormitory jamb.
  if([1,3,6].includes(index) && n<9) {
    draw[index-1](1);
    const edge=1300-1370*ramp(n+.32,0,9);
    mask(edge,0,1390,620,0,next);
    box(edge,0,65,614,index===3?paper:ink);
    box(edge+10,0,5,614,index===3?sea:mint);
    box(edge+48,0,3,614,index===3?sea:mint);
  } else next();
  caption(index,n);
  // The last plate has ink on both sides of the subtitle bar.
  if(draw[index].front) draw[index].front(n/duration);
}

async function bake() {
  const dest=out || path.join(project,'assets','five-day','arrival','safe07.ogv');
  fs.mkdirSync(path.dirname(dest),{recursive:true});
  // Only replace the old print after the encoder has written the final page.
  const output=dest+'.part';
  const child=spawn(command,['-y','-nostdin','-hide_banner','-loglevel','warning','-xerror',
    '-filter_threads','2','-f','rawvideo','-pix_fmt','rgba','-s','1280x720','-r','24','-i','pipe:0',
    '-i',source,'-map','0:v','-map','1:a','-map_metadata','-1',
    '-c:v','libtheora','-pix_fmt','yuv420p','-q:v','8','-g','48',
    '-c:a','libvorbis','-ar','48000','-q:a','5','-f','ogg',output],
    {stdio:['pipe','ignore','inherit'],windowsHide:true});
  const done=once(child,'close');
  let error;
  child.stdin.on('error',e=>{error=e;});
  try {
    for(let i=0;i<length;i++) {
      expose(i);
      if(error)throw error;
      // Copy *before* reusing the Skia surface; wait for backpressure.
      if(!child.stdin.write(Buffer.from(frame.data())))await once(child.stdin,'drain');
      if(i%120===0) console.log(i+'/'+length);
    }
  } finally { child.stdin.end(); }
  const [status]=await done;
  if(status||error)throw error||Error('Encoder failed ('+status+')');
  fs.renameSync(output,dest);
  console.log(dest,fs.statSync(dest).size,'bytes');
}

async function run() {
  Object.assign(a,await require('./visitor.cjs')(a));
  if(command==='--frame') {
    expose(Number(source)); fs.writeFileSync(out,frame.toBuffer('image/png'));
  } else await bake();
}
run().catch(err=>{console.error(err);process.exitCode=1;});
