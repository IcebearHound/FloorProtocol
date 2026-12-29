'use strict';
// A few fingers under the shutter and the same wrist at the meal hatch.
// Save the first look at their owner for the uninterrupted shot in the bunk.
const {sin,cos}=require('./press.cjs');

module.exports = function visitor(a) {
  const {c,p,group,box,oval,dot,line,gradient}=a;
  const wet='#07171c',shade='#112a2e',cut='#28433f',jade='#476054';
  const wax='#8a9674',leaf='#cabe84',bone='#f0dd9a';
  function across(from,to,...colors) {
    const g=c.createLinearGradient(from,0,to,0);
    colors.forEach((col,i)=>g.addColorStop(i/(colors.length-1),col));
    return g;
  }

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
  return {hook,reach};
};
