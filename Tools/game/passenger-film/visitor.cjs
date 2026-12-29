'use strict';
// The other plate. Its registration marks are the commuter's two hair slides.
// Nothing in this impression is taken from a photograph or the player's camera.
const {createCanvas}=require('@napi-rs/canvas');
const {pi,sin,cos,ramp,lerp}=require('./press.cjs');

module.exports = function visitor(a) {
  const {c,p,group,fade,clip,box,oval,dot,line,gradient}=a;
  const voidInk='#030a10',wet='#07171c',shade='#112a2e',cut='#28433f',jade='#476054';
  const wax='#8a9674',leaf='#cabe84',bone='#f0dd9a';
  // This is the same screen-printed face at three scales. Set dirt in its
  // own coordinates so the features can move without the skin boiling.
  const grain=createCanvas(784,852), g=grain.getContext('2d');
  let seed=820;
  function noise() {
    seed=(Math.imul(1664525,seed)+1013904223)>>>0;
    return seed/4294967296;
  }
  for(let n=0;n<63000;n++) {
    g.fillStyle=n%3?'#010a0f35':'#fed68936';
    g.fillRect(noise()*784,noise()*852,noise()*2+.4,noise()*2+.6);
  }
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

  // A thin breathing lid over the iris, but no blink. The glance is
  // independent of the head: the nearer eye finds the lens first.
  function eye(side,look,down,open,iris) {
    const left=side<0;
    group(side*38,left?0:-3,()=>{
      const rim='M-26 7Q-18 -20 1 -18Q20 -18 25 1Q15 16 -3 15Q-15 15 -26 7Z';
      const socket='M-30 11Q-37 -13 -24 -27Q-7 -37 12 -33Q35 -27 34 -3L28 12Q19 25 -4 22L-18 17Z';
      p(socket,wet);
      p('M-24 9C-31 -16 -9 -30 12 -22Q29 -16 28 2Q22 20 -4 18Z',voidInk);
      p('M-27 -22Q-21 -31 7 -34Q26 -33 34 -24Q8 -30 -26 -16Z',voidInk);
      for(let i=0;i<10;i++) {
        let x=i*4-21;
        line(x,-26-4*cos(i*.36-1.44),x+4,-32-4*cos(i*.36-1.44),wet,.57);
      }
      p('M-22 -14Q-4 -36 21 -16',cut,.91);
      p('M-18 -15Q-3 -29 21 -10',shade,.76);
      const top=-13.1*open,low=12.8*open;
      const slit='M-23 5C-16 '+top+' 0 '+(top-8)+' 14 '+(top+4)+'Q21 '+(top+8)+' 23 0Q17 '+low+' -3 '+low+'Q-14 '+low+' -23 5Z';
      clip(slit,()=>{
        box(-25,-24,50,51,gradient(-15,14,cut,left?'#ede3b6':'#c5cca7',left?'#acb198':'#7d907f'));
        for(let i=0;i<4;i++) {
          const yy=i*2;
          p('M23 1L17 '+yy+'L15 '+(yy-1.2)+'L9 '+(yy+1),'#723a2c88',.4);
        }
        group((left?-.4:.6)+look*side,down+.1,()=>{
          dot(0,0,11.95,shade);
          dot(0,0,11,voidInk);
          dot(0,0,9.9,'#152a26');
          for(let i=0;i<42;i++){
            const j=i*2*pi/42;
            line(6*cos(j),6*sin(j),10.1*cos(j),10.1*sin(j),i%3?'#4b604961':'#90946a83',.5);
          }
          dot(0,0,7.21,'#000508');
          dot(-3.9*side,-4.1,1.8,'#fff9d9');
          box(-1.1*side,-5,.8,1.4,'#d6ebc8');
          dot(3.9*side,5,.59,'#a7aea1');
        },iris);
        p('M-24 -20H24V3Q7 -15 -25 5Z','#13232768');
      });
      p(slit,'#080f13',1.23);
      p('M-19 9Q-1 21 19 7',left?wax:jade,.8);
      p('M-17 14Q-4 26 15 16Q24 12 30 5Q24 24 9 28Q-8 34 -17 14Z',shade);
      p('M-12 20Q5 30 22 15',cut,.89);
      p('M-10 27Q12 36 29 12',wet,.6);
      for(let i=0;i<7;i++)line(18+i*1.16,8-i*.8,26+i*.73,4-i*1.38,voidInk,.51);
      hatch(rim,8,22,30,8,'#0a171658',2.25,.25);
      group(0,0,()=>p('M-17 12Q-5 19 5 14',left?leaf:wax,.41));
    },side,left?.055:-.09,1);
  }

  function mouth(smile,jaw) {
    // The enamel is always behind a moving lip, never painted on the skin.
    group(-2,63,()=>{
      const w=30+20*smile,tip=-4-13*smile,deep=4+5*smile+24*jaw;
      const lip='M'+(-w)+' '+tip+'C-27 -4 -13 -4 -4 -3L1 -2Q19 -3 '+w+' '+(tip-4)+'C'+(w-12)+' 1 15 '+(deep+2)+' -2 '+deep+'Q-30 '+(deep-1)+' '+(-w)+' '+tip+'Z';
      const soft='M'+(-w-7)+' '+(tip-5)+'Q-34 0 -22 '+(deep+2)+'Q3 '+(deep+18)+' 28 '+deep+'Q40 -2 '+(w+7)+' '+(tip-11)+'L'+w+' '+(tip-3)+'Q14 -7 -2 -7Q-23 -9 '+(-w-7)+' '+(tip-5)+'Z';
      p(soft,'#223532');
      hatch(soft,0,16,66,46,'#0714199c',1.5,-.5,.63);
      p(lip,'#010609');
      clip(lip,()=>{
        for(let i=-6;i<=6;i++){
          const x=i*7.08-1.5;
          const h=5.6+.71*cos(17*i)-Math.abs(i)*.21-smile*x*x/165;
          group(x,h,()=>{
            p('M-3.29 -14L3.42 -14L3.18 -1Q3.13 .1 1 .3L-3.21 -.21Z',gradient(-11,0,voidInk,cut,Math.abs(i)>3?jade:'#adb18a'));
            if(Math.abs(i)<3)line(-2.5,-1.14,1.7,-1,leaf,.53);
          },1,sin(i*76)*.16);
          if(jaw>.19)group(x,deep-3+x*x/240+sin(i),()=>{
            box(-3,0,5.9,11,gradient(0,6,wax,cut,shade),1.48);
          },1,-.13*sin(i*41));
        }
        p('M-49 -28H46V-4Q10 7 -46 -7Z','#04131844');
      });
      p('M'+(-w)+' '+tip+'Q-27 -8 -8 -4M-1 -3Q18 -4 '+w+' '+(tip-4),voidInk,1.1);
      p('M-22 '+(deep+2)+'Q-7 '+(deep+6)+' 6 '+(deep+3),'#778265',1.04);
      p('M-17 '+(deep+8)+'Q-9 '+(deep+14)+' 16 '+(deep+9),wet,.96);
      for(let i=0;i<2;i++)group(i?w:-w,tip-(i?4:0),()=>{
        p('M-8 5Q6 -6 6 -14Q10 -5 2 3L-2 12Z',wet);
        p('M4 3Q10 0 11 -13',shade,.75);
      },i?1:-1,0,1);
    },1,-.061);
  }
  function face({smile=0,jaw=0,look=0,down=0,open=.96,air=0,iris=1}={}) {
    // Back of the bob and the unlit side of the jaw.
    p('M-128 143L-120 -41C-118 -163 -26 -161 27 -153C90 -152 114 -94 114 -44L129 111Q93 104 69 125L53 94L32 124L-23 138L-86 101L-92 128Z',voidInk);
    p('M-82 19C-116 0 -99 54 -80 55L-61 47Z',shade);
    const base='M-84 -49C-89 -123 -45 -134 12 -130Q93 -124 87 -44L84 33Q70 86 23 117C13 124 -7 132 -23 121Q-53 98 -75 53Z';
    p(base,across(-83,74,shade,'#9e9b70','#70856a','#536b5d',shade));
    clip(base,()=>{
      p('M-100 -64L-63 -49L-51 -31L-75 9L-54 39L-68 35L-26 94L-4 102L-15 130H-101Z',cut);
      p('M-75 -54Q-40 -77 -1 -79L9 -51L26 -46L-6 -49L-18 -41L-64 -29L-77 -18Z','#a9a979');
      p('M4 -46Q19 -19 8 13L19 38L9 45L1 41L-4 57L11 53Q69 37 58 10L82 -57L101 83L0 149Q-3 117 24 94L0 97L-13 90L9 81Z',cut);
      p('M79 -33L54 -41L16 -36L20 -20L28 -18Q69 -24 64 7Q53 23 23 31L35 29L68 14L61 33L37 46L51 41L53 59Q50 87 14 107L47 108L99 79Z',shade);
      p('M77 10L56 33L78 22Q58 45 51 49L66 41L57 60L42 86L79 71Z',wet);
      p('M-70 6Q-44 25 -24 23L-36 37L-58 36L-43 49L-69 35Z','#abb381');
      p('M-63 34L-34 53L-26 76L-13 99L-35 82L-43 65Z',jade);
      p('M-70 44L-47 64L-38 81L-19 105Q-35 100 -63 75Z',shade);
      p('M-25 95Q-8 103 18 99L13 111Q-1 121 -13 113Z','#85906a');
      // Oblique parallel cuts in the cheek, temple, and nasolabial folds.
      hatch('M-95 -7L-65 17L-51 45L-34 64L-37 100L-85 72Z',-60,43,65,81,'#061418a5',2.4,-.68,.9);
      hatch('M90 -48L47 -1L29 34L48 43L32 60L13 104L61 102L94 61Z',48,39,60,108,'#081614cf',1.84,.38,.88);
      hatch('M4 17L25 28L31 50L4 55L-13 49Z',5,37,34,44,'#111e1b88',1.41,.44,.51);
      hatch('M5 -46L22 -29L12 2L-1 8L-4 -15Z',0,-23,40,70,'#0015208a',2.1,.32);
      for(let i=0;i<4;i++)p('M-52 '+(-37-i*5)+'Q-6 '+(-46-i*6)+' 41 '+(-40-i*6),'#0a171848',.77);
      for(let i=0;i<4;i++)p('M-62 '+(18+i*4)+'Q-55 '+(27+i*4)+' -29 '+(32+i*2.5),'#394332a9',.65);
      p('M-21 38Q-36 43 -39 59M-18 39Q-27 43 -32 49M20 35L39 45M-45 66Q-44 78 -31 86',shade,1.1);
      // Nose, one edge picked up by the slit in the door.
      p('M-10 -15L-7 -4L-14 26L-21 34L-10 40L5 38L3 31L-6 22L-3 -15Z','#a4a579');
      p('M-10 4Q-12 26 -19 30L-12 34L-8 31L-10 28Z','#d9c684');
      p('M-21 30Q-25 42 -15 41Q-9 41 -5 45Q1 46 7 41L19 37L9 31L2 5L3 29L5 35L-7 40L-14 35L-18 37Z',shade);
      p('M-18 38Q-15 35 -9 40L-15 40Z',voidInk);
      p('M4 41Q7 34 17 35L14 39Z',voidInk);
      p('M-12 45L-15 51L-5 53M-18 46L-24 55',cut,.8);
      p('M-10 46Q-12 55 -8 57',wax,1.65);
      mouth(smile,jaw);
      for(const i of [-1,1])eye(i,look*(i<0?.92:1),down,open,iris);
      c.drawImage(grain,-101,-77,214,221);
    });
    // A heavy fringe and two recognisable hair slides from the sunny shot.
    p('M-98 136L-117 -47Q-100 -160 -28 -152Q53 -157 76 -125Q110 -102 112 -16L133 121L83 100L79 110L71 30L68 -27L53 -53L30 -60L52 -44Q27 -46 1 -77L11 -50L-17 -89Q-21 -54 -68 -39L-74 31Z',voidInk);
    p('M-113 -37Q-104 -133 -17 -144Q-66 -126 -83 -97Q-46 -129 -22 -128Q-78 -100 -95 -52L-98 -18L-106 -12Z',shade);
    p('M-77 -51Q-60 -94 -19 -102Q-51 -84 -54 -70L-23 -93L-35 -66L-24 -73Z',wet);
    for(let i=0;i<25;i++) {
      const x=i*3;
      p('M'+(-39+x*1.13)+' -141 Q'+(-119+x)+' -114 '+(-94+x*.89)+' '+(-25-i*.7),i%3?'#233d3f70':'#49665983',i%6?.52:1.23);
    }
    for(let i=0;i<19;i++) {
      const x=i*3;
      p('M'+(-53+x)+' -149 Q'+(67+x)+' -132 '+(57+x*1.08)+' '+(-38+i*3),'#25424467',.72);
    }
    for(let i=0;i<23;i++) {
      const x=i*2.7, w=sin(i*49)*8+air;
      p('M'+(-93+x)+' -93Q'+(-112+x*.73)+' -12 '+(-77+x*.61+w)+' '+(132-i*4),i<10?'#4568676e':'#021011cc',i%4?.53:1.32);
      p('M'+(103-x)+' -90Q'+(91-x*.66)+' 17 '+(97-x*.55-w)+' '+(111-i*2),i%3?'#010b10d6':'#183a3882',i%5?.64:1.64);
    }
    for(const x of [-10,3,14,-35])p('M'+(x+13)+' -104Q'+(x-33)+' -33 '+(x-5+air)+' '+(x+18),'#000b0fbc',.61);
    for(let i=0;i<2;i++)group(-86+5*i,-57+12*i,()=>{
      line(-15,0,15,0,voidInk,7);
      line(-15,0,15,0,i?'#bd8431':'#a44c25',5.8);
      line(-15,-1,13,-1,i?'#ffcd51':'#f68b36',3);
      line(-15,-2,-8,-2,bone,.92);
    },1,-.72);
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
  return {visitor:face,hook,reach};
};
