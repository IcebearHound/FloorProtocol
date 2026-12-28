// 槐荫里灯片 · two four-up press sheets plus moving ink, in reading order.
// Optional rebake from this directory: npm install --no-save --no-package-lock @napi-rs/canvas@1.2.1
// node bake-street-ads.cjs <path to Build/floor-protocol>
// Node 24.16.0. The game imports the finished prints, not this tool.
const { createCanvas, Path2D, GlobalFonts } = require('@napi-rs/canvas');
const fs = require('node:fs');
const path = require('node:path');
const assets = path.resolve(process.argv[2], 'assets');
for (const [family, file] of Object.entries({
  Song:'NotoSerifSC-Variable.ttf', Hei:'NotoSansCJKsc-Regular.otf', Narrow:'Oswald-Variable.ttf'
})) {
  if (!GlobalFonts.registerFromPath(path.join(assets, 'fonts', file), family)) throw Error(file);
}

const cream='#fff2cc', navy='#102f3b', red='#cc3623', gold='#ffbf43', jade='#006457', pi=Math.PI;
let c, seed=742;
function rand() {
  seed = (Math.imul(1664525,seed)+1013904223)>>>0;
  return seed/4294967296;
}
function group(x,y,angle,draw,sx=1,sy=sx) {
  c.save(); c.translate(x,y); c.rotate(angle); c.scale(sx,sy); draw(); c.restore();
}
function wash(a,b,from=0,to=900) {
  const g=c.createLinearGradient(0,from,0,to); g.addColorStop(0,a); g.addColorStop(1,b); return g;
}
function box(x,y,w,h,ink) {
  c.fillStyle=ink; c.fillRect(x,y,w,h);
}
function pathInk(d,ink,weight=0) {
  const line=new Path2D(d);
  if (weight) { c.strokeStyle=ink; c.lineWidth=weight; c.stroke(line); }
  else { c.fillStyle=ink; c.fill(line,'evenodd'); }
}
function oval(x,y,w,h,ink,line=0) {
  c.beginPath(); c.ellipse(x,y,w,h,0,0,pi*2);
  if (line) { c.lineWidth=line; c.strokeStyle=ink; c.stroke(); }
  else { c.fillStyle=ink; c.fill(); }
}
function round(x,y,r,ink,line=0) { oval(x,y,r,r,ink,line); }
function type(text,x,y,size,color,face='Song',width=0,space=0) {
  c.font='bold '+size+'px '+face;
  c.textAlign='center'; c.textBaseline='middle';
  c.lineWidth=width; c.strokeStyle=color; c.fillStyle=color;
  const glyphs=[...text];
  if (!space) {
    if(width) c.strokeText(text,x,y);
    c.fillText(text,x,y); return;
  }
  glyphs.forEach((ch,i)=>{
    const left=x+(i-(glyphs.length-1)/2)*(size+space);
    if(width)c.strokeText(ch,left,y);
    c.fillText(ch,left,y);
  });
}
function bar(text,y,ink=cream) {
  for(const x of [54,440])box(x,y-1,106,2,ink);
  type(text,300,y,21,ink,'Hei',.4,5);
}
function glint(x,y,r,color=cream) {
  group(x,y,0,()=>pathInk('M0 -27 Q1 -2 18 0 Q1 1 0 27 Q-1 1 -18 0 Q-1 -2 0 -27Z',color),r/27);
}
function rays(x,y,count,ink) {
  for(let i=0;i<count;i++)group(x,y,i*2*pi/count,()=>pathInk('M0 0 L-55 -1000 H55 Z',ink));
}
function dots(x,y,w,h,color,spacing=9) {
  for(let row=0;row<h;row+=spacing)
    for(let col=0;col<w;col+=spacing) round(x+col+row%(2*spacing)/2,y+row,(1-row/h)*spacing*.34,color);
}
function umbrella(x,y,s,coat) {
  group(x,y,0,()=>{
    pathInk('M-16 -69L-19 -8L-26 -3L-25 0H-6L-1 -64M3 -66L9 -1L24 -1L19 -9L16 -69',navy);
    pathInk('M-27 -147 Q-42 -131 -48 -83 L-37 -80 L-25 -118 L-39 -53 L44 -53 L27 -124 L39 -86 L48 -88 Q40 -145 23 -147Z',coat);
    pathInk('M-23 -139L-15 -70L-20 -53H42L32 -83L23 -144Z','#14303f42');
    pathInk('M-33 -136Q0 -128 27 -136 M-30 -106Q0 -100 30 -106',navy,3);
    oval(0,-148,23,28,navy);
    box(-2,-228,4,58,navy);
    pathInk('M-102 -157 Q-93 -206 0 -219 Q82 -211 103 -157 Q76 -168 52 -157 Q20 -166 0 -157 Q-20 -166 -52 -157 Q-75 -166 -102 -157','#9d2325');
    pathInk('M-102 -157Q-81 -211 0 -219 Q-46 -199 -52 -157 Q-74 -167 -102 -157M0 -219 Q47 -204 52 -157 Q28 -166 0 -157 Z','#ff5c36');
    pathInk('M-52 -157Q-46 -202 0 -219 V-157 Q-23 -166 -52 -157 M0 -219 Q100 -209 103 -157 Q74 -168 52 -157 Q41 -199 0 -219','#df3021');
    pathInk('M-91 -176 Q-67 -207 -11 -216',cream,2.5);
  },s);
}

function rain() {
  box(0,0,600,900,wash('#123849','#59ada0',0,510));
  round(318,408,184,'#fde2a3');
  for(let i=0;i<21;i++) {
    const x=i*31-21, y=303+rand()*115-Math.abs(x-257)*.35;
    box(x,y,46,540-y,'#417c77');
    for(let j=0;j<4;j++)box(x+6,y+11+23*j,11,15,'#96c5a1');
  }
  for(const side of [-1,1])group(300,0,0,()=>{
    pathInk('M88 512V334L158 306V240L238 197V130L300 101V540Z','#195361');
    for(let i=0;i<7;i++) {
      const x=104+i*30,y=364-21*i;
      for(let j=0;j<4;j++)box(x,y+j*(24+i*4),14,14+i*2,rand()<.27?'#fac579':'#387779');
    }
    pathInk('M141 523V409L300 351V527Z',navy);
    for(let i=0;i<9;i++) box(148+i*19,417-i*5,11,68+i*4,i%3?'#dd8642':'#ffca74');
    pathInk('M150 507V278H202 M0 299Q91 319 150 285Q221 266 318 180 M179 284L311 246',navy,4);
    round(201,283,9,cream);
  },side,1);
  box(0,506,600,394,wash('#f2cea5','#124551',506,829));
  for(let i=0;i<118;i++) {
    const x=rand()*600;
    box(x,506,3+rand()*7,45+rand()*220,x<146||x>448?'#0a485345':'#f9dda233');
  }
  umbrella(251,531,1.32,'#ffd582');
  group(0,966,0,()=>{ c.globalAlpha=.81; umbrella(251,531,1.32,'#ffd582');  },1,-.82);
  for(let i=0;i<198;i++) box(rand()*620-20,512+rand()*314,rand()*77+8,rand()*4+.8,i%3?'#fbdfac80':'#16445273');
  for(let i=0;i<290;i++) {
    const x=rand()*620, y=rand()*708;
    pathInk('M'+x+' '+y+'l-7 29','#d0e8d061',1+rand());
  }
  type('双燕雨具',300,103,98,cream,'Song',2.1,8);
  type('一 路 有 伴',300,183,32,cream,'Hei',.7);
  bar('防风长柄伞',843);
}

function laundry() {
  const cyan='#007f93', blue='#114664';
  box(0,0,600,900,wash('#b5e7db','#62c3c9'));
  dots(0,4,600,320,'#4faab750');
  for(let i=0;i<85;i++) {
    const x=rand()*600,y=150+rand()*707,r=5+rand()*33;
    round(x,y,r,'#fffef166'); round(x,y,r,cream,1.7);
    round(x-r*.39,y-r*.53,r*.15,cream);
  }
  group(298,117,-.093,()=>{
    for(const [dx,dy,col,sw] of [[5,10,blue,10],[0,0,cream,9],[0,0,cyan,3]])
      type('自助洗衣',dx,dy,109,col,'Hei',sw,6);
  });
  group(300,446,-.11,()=>{
    for(const [r,col] of [[223,blue],[216,'#fdfce9'],[196,'#a0c4be'],[185,'#729597'],[171,blue],[151,cyan]])round(0,0,r,col);
    round(0,0,179,'#c9e2d8',6);
    c.save(); c.beginPath(); c.arc(0,0,151,0,2*pi); c.clip();
    box(-156,-158,312,310,wash('#122e51','#49b4bf',-140,120));
    pathInk('M-164 47Q-54 -19 9 42T168 10V154H-164Z','#1f8fa0');
    pathInk('M-165 51Q-61 108 23 49T165 41V175H-170Z','#60dbcf');
    for(let i=0;i<85;i++) {
      const x=rand()*305-150,y=77-30*Math.sin(x/67)+rand()*76;
      round(x,y,rand()*21+1,i%4?'#b8e3d8':'#fffee5');
    }

    pathInk('M-159 -46L-24 -163H9L-156 -10ZM-142 1L29 -154H44L-145 21Z','#dcfff23b');
    c.restore();
    pathInk('M-172 -70 A186 186 0 0 1 113 -147 M181 37 A184 184 0 0 1 110 148',cream,6);
    box(163,-42,43,86,blue);box(169,-38,32,73,'#aacbc2');
  });
  for (const [x,y,r] of [[98,360,38],[508,568,53],[447,248,23],[75,604,24]])glint(x,y,r);
  pathInk('M0 761Q153 682 322 707T600 670V900H0Z',cyan);
  type('不留痕迹',300,789,60,cream,'Song',1.4,12);
  bar('单桶独洗',856);
}

function orange(x,y,r) {
  group(x,y,rand(),()=>{
    round(4,9,105,'#a52b16'); round(0,0,104,'#ff8b16');round(0,0,96,cream);
    for(let j=0;j<10;j++)group(0,0,j*pi/5,()=>{
      pathInk('M-3 -8L-25 -78Q-1 -92 25 -78L3 -8Z',j%2?'#ff9b14':'#f67d0c');
      for(let i=0;i<4;i++)box(i*6-9,-73+rand()*20,1.6,rand()*28,'#ffda65');
    });
  },r/100);
}
function soda() {
  box(0,0,600,900,'#045647'); rays(325,417,25,'#07715b');
  round(304,476,246,'#f2cc6b'); round(304,476,230,'#ffae27');
  for(let i=0;i<63;i++){
    const r=rand()*7+2,x=rand()*540+30,y=rand()*542+198;
    round(x,y,r,cream,2);round(x-2,y-2,1,cream);
  }
  orange(154,562,144); orange(485,624,118);
  group(310,505,.195,()=>{
    const shape='M-39 -280H39L43 -255Q53 -249 45 -239L53 -151 C58 -110 100 -101 102 -39L102 230Q103 265 76 268H-76Q-103 265 -102 230L-102 -39C-100 -101 -58 -110 -53 -151L-45 -239Q-53 -249 -43 -255Z';
    pathInk(shape,wash('#ec6515','#ae2116',-155,237));
    pathInk(shape,'#632615',10);pathInk(shape,cream,4);
    pathInk('M-30 -232L-34 -159Q-35 -115 -56 -92L67 -92Q42 -130 45 -160L39 -232Z','#942a10');
    pathInk('M-71 -55Q-33 -109 29 -101Q82 -97 82 -14V223Q-2 258 -87 227Z','#ff8811');
    pathInk('M-81 -34V203 M-30 -220L-34 -153 M-43 -133L-58 -107',cream,9);
    box(-50,-296,100,25,red);
    for(let x=-49;x<=47;x+=8)box(x,-294,3,24,gold);
    box(-51,-297,102,4,cream);
    for(let j=0;j<74;j++){
      const x=rand()*146-70,y=rand()*280-53;
      round(x,y,1+rand()*5,'#ffd451',1.5);
    }
    pathInk('M-96 10Q0 -18 96 10V118Q0 155 -96 118Z','#fbe39e');
    pathInk('M-96 19Q0 -9 96 19V110Q0 147 -96 110Z',red);
    type('小满',0,63,73,cream,'Song',2);
    type('XIAOMAN',0,111,18,cream,'Narrow',0,1);
    umbrella(7,242,.465,'#65361a');
    box(74,-44,6,252,'#fff3ad99');
    for(let j=0;j<10;j++)box(-82+18*j,219,5,28,'#fbd36d59');
    glint(-74,-49,45);
  });
  orange(125,712,81);
  for(const i of [0,1])group(202,739,.7+i,()=>{
    pathInk('M0 0Q22 -84 135 -59Q97 12 0 0Z',jade);
    pathInk('M0 0Q26 -39 120 -55','#71b747',4);
  });
  type('小满汽水',300,104,106,'#c43e1b','Song',6,6);
  type('小满汽水',297,99,106,cream,'Song',2.6,6);
  type('橘子味  ·  冰镇更好喝',300,174,28,cream,'Hei',1);
  bar('六一二便利店',845);
}

function noodles() {
  const lacquer='#ad2517', shadow='#8a4828';
  box(0,0,600,900,wash('#f6ce6a','#e79440'));
  for(let i=-70;i<950;i+=44)pathInk('M0 '+i+'l600 -51','#ffe2a131',3);
  dots(10,170,600,265,'#c5773440');
  type('邻里餐馆',300,83,91,lacquer,'Song',2,9);
  bar('热汤牛肉面',164,lacquer);
  // The empty place on the far side of the table casts the second shadow.
  pathInk('M601 175 L538 207Q509 187 474 216L408 242 Q399 254 424 258L441 256Q427 268 433 285L465 315Q489 326 511 307L605 260Z',shadow);
  pathInk('M516 191L348 387M463 182L329 373',shadow,9);
  oval(266,523,220,220,shadow);
  round(304,472,216,'#f8eed0');round(304,472,207,navy,5);
  round(304,472,185,'#dfb77b');
  round(304,472,180,'#86331c');
  group(304,472,0,()=>{
    for(let i=0;i<40;i++)group(0,0,pi*i/20,()=>pathInk('M-9 -194L-4 -201H5L9 -194Z',navy));
    for(let i=0;i<28;i++)group(0,0,i*.387,()=>{
      const bend=rand()*140;
      pathInk('M-122 47 C-170 -74 -12 '+bend+' 25 -64 Q50 -160 101 -111 T109 21 Q63 112 -25 118',i%2?'#ffcc62':'#eda341',6);
    });
    for(let i=0;i<4;i++)group(-90+i*26,-77+i*32,.45,()=>{
      oval(0,0,71,30,'#732c19'); oval(0,-7,66,28,'#bc552a');
      pathInk('M-52 0Q-32 -21 4 -11T48 -12 M-39 -21Q-12 -29 17 -21','#eb9252',5);
    });
    for(let i=0;i<41;i++){
      const a=rand()*6.28,r=40+rand()*109;
      group(r*Math.sin(a),r*Math.cos(a),a,()=>box(-5,-6,9,18,i%2?'#3d723d':'#9fb823'));
    }
    group(78,-51,-.23,()=>{
      oval(0,0,64,51,cream);round(11,2,33,'#ed7219');round(17,-3,22,'#faa424');
      oval(17,-12,10,4,cream);
    });
  });
  group(289,457,0,()=>{
    for(let a=0;a<3;a++)pathInk('M'+(a*60-115)+' -82c77 -80 -51 -106 8 -179','#fff5d66b',12);
  });
  for(let j=0;j<2;j++)group(313+18*j,562,-.71-j*.07,()=>{
    box(-13,9,7,349,'#60231066');box(-4,0,8,374,navy);
    box(-5,152,11,224,lacquer);box(-3,152,2.5,224,'#f27833');
    for(let i of [257,265,345,353])box(-5,i,11,4,gold);
  });
  group(181,797,-.08,()=>{
    box(-124,-50,248,100,lacquer);box(-117,-44,234,88,cream);box(-115,-42,230,84,lacquer);
    type('一人食',0,-5,58,cream,'Song',2,7);
  });
}

function parcel() {
  const teal='#075258', brick='#a32e1b';
  box(0,0,600,900,'#ffe6ab');
  dots(0,0,600,430,'#eabf6a');
  pathInk('M0 492L600 256V900H0Z',teal);
  for(let i=0;i<5;i++)group(0,487+i*46,-.375,()=>box(0,0,700,i%2?2:8,'#eda846'));
  group(300,114,-.075,()=>{
    type('槐荫速递',0,5,104,cream,'Hei',10,3);
    type('槐荫速递',0,5,104,teal,'Hei',4,3);
    type('预约到家',0,105,42,brick,'Song',1,14);
    for(const x of [-220,122])for(let i=0;i<3;i++)box(x,95+12*i,98-i*10,4,brick);
  });
  pathInk('M66 411L300 309L534 383V622L286 744L66 655Z',navy,10);
  pathInk('M66 408L300 309L534 383L288 508Z','#fed891');
  pathInk('M66 408L288 508V744L66 655Z','#df8f44');
  pathInk('M288 508L534 383V622L288 744Z','#b76431');
  pathInk('M157 366L214 346L439 430V504L383 531V457Z','#fff0bb');
  pathInk('M159 366L431 348L406 481Z','#55342266');
  pathInk('M151 383L400 346L151 451Z',navy);
  pathInk('M66 408L155 350L395 345L151 414Z','#ffe6b1');
  pathInk('M66 408L155 350L395 345','#b65926',3);
  // Fingertips clutching the near lip, partly under the top flap.
  group(192,407,-.398,()=>{
    for(const [x,h] of [[0,26],[23,37],[46,34],[69,22]]){
      oval(x+2,7,11,h*.6,'#8e481d');
      oval(x,1,10,h*.64,'#eb9664');
      oval(x,h*.34,6.7,7,'#ffd3a1');
      box(x-7,-5,13,1.4,'#c06244');
    }
  });
  group(108,480,.356,()=>{
    box(-8,-10,156,134,cream);
    type('槐荫里   101',69,17,21,teal,'Hei',.65);
    for(let x=8;x<132;x+=5)box(x,41,1+rand()*3,49,navy);
    type('0 7   0 7   0 7',68,104,17,navy,'Narrow');
  });
  group(443,572,-.422,()=>{round(0,0,47,'#732f23',3);type('轻 放',0,-4,23,'#732f23','Hei',1);});
  type('本人签收',300,788,58,cream,'Song',2,17);
  bar('槐荫驿站',855,gold);
}

function optics() {
  const ink='#193950';
  box(0,0,600,900,wash('#d9e6cb','#fff5cf'));
  for(let i=0;i<16;i++) {
    const x=i*42;
    box(x,540,27,240,'#43988219');
  }
  type('明光眼镜',300,114,104,ink,'Song',3,5);
  bar('槐荫里店',201,jade);
  for(let i=0;i<5;i++)group(142+79*i,286,(i%4)*pi/2,()=>type('E',0,0,51,jade,'Hei',4));
  // Two views of precisely the same flat.
  group(0,129,0,()=>{
    pathInk('M0 313L50 296 M550 296L600 313 M253 318 Q300 296 347 318',ink,29);
    pathInk('M0 309L50 292 M550 292L600 309 M253 314 Q300 292 347 314','#b28a43',6);
    for(const x of [157,443])group(x,334,0,()=>{
      round(0,0,135,ink); round(0,0,127,'#ecbd6e',4);
      c.save(); c.beginPath(); c.arc(0,0,119,0,2*pi); c.clip();
      box(-120,-120,240,240,'#58aba6');
      box(-117,-84,234,210,'#e1a35d');
      for(let y=-83;y<124;y+=82) {
        box(-122,y,244,6,'#a55434');
        box(-122,y+6,244,4,cream);
        for(let j=-1;j<=1;j++){
          const l=j*77-26;
          box(l-3,y+16,58,58,'#fbd591'); box(l,y+20,52,51,jade);
          box(l+4,y+23,44,45,'#82bcb0'); box(l+24,y+20,4,51,jade);
          box(l-6,y+69,64,5,cream);
        }
      }
      box(-44,8,88,76,'#fbd591'); box(-39,12,78,68,jade);
      box(-35,16,70,60,'#ffdc83'); box(-46,78,92,7,cream);
      pathInk('M-142 -24L-24 -139H5L-135 7ZM-139 22L19 -131H35L-126 32Z','#fff8ce7a');
      c.restore();
    });
    glint(60,243,38);glint(558,383,27);
  });
  type('看得更清',300,700,61,ink,'Song',1.9,15);
  box(0,784,600,116,jade);bar('专业验光配镜',835);
}

const keyway='M-63 -55H63L82 -36V46L56 74H28V152L12 166L28 186V208L15 219L28 232V290L6 313L-26 289V74H-56L-82 46V-36Z M-38 -26V-3H38V-26Z';
function locks() {
  box(0,0,600,900,wash('#ffdd88','#f39a3d'));
  pathInk('M-10 154L610 414V920H-10Z','#ce4121');
  dots(1,390,600,488,'#96211654',8);
  type('安家锁业',300,101,101,navy,'Hei',3,6);
  type('入户换锁  ·  原厂配匙',300,196,27,navy,'Hei',1);
  group(365,349,.12,()=>{
    pathInk(keyway,'#662821');
  });
  group(199,313,.34,()=>{
    round(0,-31,69,navy,9);
    round(0,-31,69,cream,4);
    group(7,9,0,()=>pathInk(keyway,'#a04d25'));
    pathInk(keyway,cream);pathInk(keyway,navy,5);
    pathInk('M-72 -22V39L-52 60H51L72 39V-22H46V5H-45V-22Z',gold);
    type('安家',0,30,32,navy,'Song',1.4);
    box(-22,80,10,206,'#e3a841');box(-7,80,3,206,'#b47e2d');
    glint(-78,-20,49);
  });
  type('一户一钥',301,746,81,cream,'Song',3,12);
  bar('上门服务',843,gold);
}

function pizza() {
  const dark='#123a3c';
  box(0,0,600,900,dark);
  for(let row=0;row<3;row++)for(let i=0;i<16;i++)
    box(i*40,806+row*40,40,40,(i+row)%2?red:cream);
  for(let i=0;i<56;i++)round(rand()*600,rand()*781,rand()*3.1,'#ffda82');
  type('小满披萨',300,90,102,red,'Song',7,4);
  type('小满披萨',300,84,102,cream,'Song',1.7,4);
  type('现揉面团   ·   芝士加倍',300,183,28,cream,'Hei',1);
  group(302,452,0,()=>{
    round(2,8,231,'#7d251d');round(0,0,231,cream);round(0,0,221,red);
    round(0,0,211,'#a7481f');round(0,-4,204,'#f59831');round(0,-4,190,'#fa6727');
    round(0,-4,182,'#ffca58');
    for(let j=0;j<355;j++) {
      const r=Math.sqrt(rand())*197;
      group(0,-4,rand()*2*pi,()=>oval(0,r,2+rand()*6,1+rand()*4,j%2?'#dd611994':'#fff2ad99'));
    }
    for(let j=0;j<13;j++)group(0,0,j*2*pi/13,()=>{
      group(0,-144,-j*2*pi/13,()=>{
        round(0,2,29,'#bb4516');round(0,-1,27,'#be2818');
        type(String(j||13),0,-2,34,cream,'Narrow',1);
      });
      if(j%2) {
        round(0,-86,12,'#452c28',9);
        pathInk('M9 -64Q-23 -75 -6 -50Q-2 -46 9 -64',jade);
      }
      pathInk('M0 0L44 -179','#c95f25',2);
    });
    for(const a of [.014,-.52])group(0,0,a,()=>{
      pathInk('M0 24V-100',dark,9);
      pathInk('M-12 -85L0 -111L12 -85Z',dark);
    });
    round(0,0,14,dark);round(0,0,6,gold);
  });
  glint(74,265,31);glint(510,606,41);
  type('多享一小时',300,742,56,'#ffd582','Song',1.4,6);
}

// Each moving exposure uses exactly the same coordinates as the fixed ink.
function follower() {
  group(0,966,0,()=>{ c.globalAlpha=.84; umbrella(422,525,1.02,navy); },1,-.82);
  for(let j=0;j<18;j++)box(347+rand()*125,560+rand()*141,26+rand()*52,2,'#ffeeba56');
}
function hand() {
  group(300,446,-.11,()=>{
    group(12,-11,.17,()=>{
      const mist='#c3f9e06b';
      pathInk('M-43 -14Q-25 -33 23 -30Q50 -24 45 4L39 39Q36 72 5 68Q-33 64 -36 41Q-47 24 -43 -14Z',mist);
      for(const [x,y,a,h] of [[-36,-56,-.25,41],[-10,-73,-.11,49],[18,-65,.13,38],[43,-46,.32,33],[-59,10,-.8,39]])
        group(x,y,a,()=>{oval(0,0,9,h,mist); oval(0,-h+8,8,9,'#bafbe826');});
      pathInk('M-31 13Q-3 1 25 9 M-14 26Q22 42 24 56','#14648670',2);
    });
  });
}
function watcher() {
  group(443,498,0,()=>{
    pathInk('M-17 46L-16 31Q-15 25 -6 23L-6 17H6V23Q15 25 16 31L17 46Z',navy);
    oval(0,14,9,12,navy);
    box(-5,14,2,1.5,cream);box(3,14,2,1.5,cream);
  },1.47);
}
function spare() {
  group(365,349,.12,()=>pathInk(keyway,'#662821'));
}

function press(name,artists,transparent=false) {
  const width=transparent?384:600;
  const height=width*1.5;
  const sheet=createCanvas(width*2,height*2);
  c=sheet.getContext('2d');
  c.lineJoin='round'; c.lineCap='round';
  artists.forEach((draw,i)=>{
    group(i%2*width,(i>>1)*height,0,()=>{
      c.beginPath(); c.rect(0,0,600,900); c.clip(); draw();
      if(!transparent) {
        // Ink flecks and a narrow falloff where the frame shadows the diffuser.
        for(let j=0;j<3800;j++)box(rand()*600,rand()*900,rand()*2.7,rand()*1.6,j%2?'#ffebc951':'#6331203b');
        for(let n=0;n<16;n++){
          c.strokeStyle='rgba(31,17,8,'+(.041*(1-n/16))+')';c.lineWidth=2;
          c.strokeRect(n,n,600-2*n,900-2*n);
        }
      }
    },width/600);
  });
  if(!transparent) {
    const ink=c.getImageData(0,0,sheet.width,sheet.height);
    for(let i=0;i<ink.data.length;i+=4) {
      const grit=(rand()+rand()-1)*18;
      for(let j=0;j<3;j++)ink.data[i+j]+=grit;
    }
    c.putImageData(ink,0,0);
  }
  const out=path.join(assets,'fieldwork',name);
  if (transparent) fs.writeFileSync(out+'.png',sheet.toBuffer('image/png'));
  else fs.writeFileSync(out+'.webp',sheet.toBuffer('image/webp',94));
}
press('street_trade',[noodles,soda,pizza,parcel]);
press('street_glass',[rain,laundry,optics,locks]);
press('street_ghost',[follower,hand,watcher,spare],true);
