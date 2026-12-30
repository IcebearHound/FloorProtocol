// Three physical orientation plans and one press sheet. No OS text, network
// fonts or per-sign SubViewports. Pass GAME, the JSON drawing and temp folder.
'use strict';
const fs = require('fs'), path = require('path');
const { createCanvas, GlobalFonts } = require('@napi-rs/canvas');
const [game,drawing,temp] = process.argv.slice(2);
const levels=JSON.parse(fs.readFileSync(drawing,'utf-8'));
const dir=path.resolve(__dirname,'../../../Build/floor-protocol/assets/clinic_2013');
for (const [name,file] of [['Hei','NotoSansCJKsc-Regular.otf'],['Song','NotoSerifSC-Variable.ttf'],['Index','Oswald-Variable.ttf']]) {
  if(!GlobalFonts.registerFromPath(path.join(game,'assets/fonts',file),name)) throw Error(file);
}
const sheet=createCanvas(3072,2816);
let ctx=sheet.getContext('2d');
const uv={}, cut=[], chalk='#fffbed', navy='#15425a', jade='#166760', old='#7c2c28', yellow='#f4c270';
const rect=(x,y,w,h,c)=>{ctx.fillStyle=c;ctx.fillRect(x,y,w,h)};
function type(text,x,y,size,color=chalk,font='Hei',style='bold',align='center',max=3000) {
  ctx.fillStyle=color;
  ctx.font=style+' '+size+'px '+font;
  ctx.textAlign=align;
  ctx.textBaseline='middle';
  const width=ctx.measureText(text).width;
  ctx.save();ctx.translate(x,y);ctx.scale(Math.min(1,max/width),1);ctx.fillText(text,0,0);ctx.restore();
}
function box(x,y,w,h,col,stroke=2) {
  ctx.strokeStyle=col;ctx.lineWidth=stroke;ctx.strokeRect(x,y,w,h);
}
function emblem(x,y,r,c) {
  ctx.strokeStyle=c;ctx.lineWidth=r*.092;
  ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.stroke();
  rect(x-.217*r,y-.731*r,r*.434,r*1.462,c);
  rect(x-.731*r,y-.217*r,r*1.462,r*.434,c);
}
function label(k,w,h,bg,fn){cut.push({k,w,h,bg,fn});}
const floorNames=['门急诊','医技 · 保健','康复病区'];
const titles=['OUTPATIENT   /   EMERGENCY','DIAGNOSTICS   /   FAMILY HEALTH','INPATIENT   /   REHABILITATION'];
// Optional third column: matching row on this floor's vinyl print.
const info=[
  [
    ['挂号收费','入口左侧',0],['西药房','入口右侧',1],['院内电话','挂号窗口旁'],['收货处','急诊入口旁'],
    ['全科 / 换药','101 — 103',4],['抢救 / 输液','104 · 105',2],['留观区','06 床',2]
  ],[
    ['中医科','201',3],['针灸理疗','202',3],['妇幼保健','203',2],['健康档案','204'],
    ['采血 / 检验','205 · 206',1],['B 超检查','207',0],['心电图','208',0]
  ],[
    ['护士站','正对楼梯'],['11—12床','右前方',3],['13—15床','左前方',2],['16—18床','左后方',0],
    ['康复训练室','右后方',1],['病房电话','右侧红椅旁'],['家属等候','医梯旁']
  ]
];
function plan(a,w,h){
  const n=a.index, ink=[jade,navy,'#496550'][n];
  rect(0,0,w,99,ink);rect(0,94,w,5,'#c89e57');
  type((n+1)+'F',66,48,69,chalk,'Index');
  type(floorNames[n]+'  平面示意图',142,38,38,chalk,'Hei','bold','left');
  type(titles[n],144,73,18,'#e0eedb','Index','normal','left');
  emblem(w-284,48,25,chalk);
  type('槐荫社区医院',w-239,47,30,chalk,'Song','bold','left');
  // Every map is heads-up at its mounting. After the return flight,
  // the two upper maps face the opposite direction to the street map.
  const [,hereX,hereZ,face]=a.signs.find(([key])=>key===['index','two','three'][n]);
  const sign=face===2?-1:1, scale=24.6, px=x=>329+sign*scale*x, pz=z=>374+sign*scale*z;
  const floorRect=(x,z,dx,dz,c)=>rect(px(x)-dx*scale/2,pz(z)-dz*scale/2,dx*scale,dz*scale,c);
  floorRect(0,0,24,20,'#faf7eb');
  const colors=['#beddd2','#c9dbe3','#f5c8ae','#eae0bb','#deded0'];
  for(const [,x,z,width,depth,k] of a.rooms) floorRect(x,z,width,depth,colors[k]);
  // The arrowheads aim at the same openings as the physical vinyl.
  for(const {tint,paths} of a.routes) for(const path of paths) {
    const [x,z]=path[0];
    ctx.save();ctx.lineWidth=3.5;ctx.lineCap='round';ctx.lineJoin='round';
    ctx.strokeStyle=ctx.fillStyle='#'+tint;
    ctx.beginPath();ctx.moveTo(px(x),pz(z));
    for(const [u,v] of path.slice(1))ctx.lineTo(px(u),pz(v));
    ctx.stroke();
    const [[p,q],[u,v]]=path.slice(-2);
    ctx.translate(px(u),pz(v));ctx.rotate(Math.atan2(sign*(v-q),sign*(u-p)));
    ctx.beginPath();ctx.moveTo(5,0);ctx.lineTo(-7,-5.5);ctx.lineTo(-7,5.5);ctx.fill();
    ctx.restore();
  }
  // Mark the real heads and foot numbers, not symbolic hotel rooms.
  if(n===2)for(const [x,z,no,q] of a.beds) {
    const dx=q===1?13:25,dz=q===1?25:13;
    rect(px(x)-dx,pz(z)-dz,2*dx,2*dz,'#e7f3e9');
    box(px(x)-dx,pz(z)-dz,2*dx,2*dz,'#62978e',1.5);
    ctx.save();ctx.translate(px(x),pz(z));ctx.rotate((face-q)*Math.PI/2);
    rect(16,-10,6,20,'#8ab9aa');ctx.restore();
    type(String(no),px(x),pz(z)-1,16,jade,'Index');
  }
  const {half,front,turn,rear,count}=a.core;
  const step=(front-turn)/count;
  for(const s of [-1,1]){
    const x=s*half*.5;
    for(let i=0;i<=count;i++)floorRect(x,front-i*step,half-.088,.056,'#82918d');
    const climb=s<0;
    if((climb && n<2)||(!climb && n>0)){
      floorRect(x,(front+turn)/2,1.712,1.186,'#f3f1dd');
      type(climb ? '上楼':'下楼',px(x),pz((front+turn)/2),17,navy);
    }else floorRect(x,front,half,.153,navy);
  }
  floorRect(0,(front+turn)/2,.12,front-turn,navy);
  type('楼梯',px(0),pz((turn+rear)/2),22,navy);
  for(const [m,c,min,max,voids] of a.walls) {
    let start=min;
    for (const [u,v,sill] of [...voids,[max,max,0]]) {
      const mid=(start+u)/2;
      if(m==='x') floorRect(c,mid,.147,u-start,navy);
      else floorRect(mid,c,u-start,.147,navy);
      if(sill) {
        if(m==='x') floorRect(c,(u+v)/2,.066,v-u,jade);
        else floorRect((u+v)/2,c,v-u,.066,jade);
      }
      start=v;
    }
  }
  box(px(-12*sign),pz(-10*sign),24*scale,20*scale,navy,5);
  if(!n) {
    floorRect(0,10,3.78,.39,'#faf7eb');
    type('▲  正门',px(0),pz(9.317),22,old);
  }
  for (const [name,x,z,width,d,k] of a.rooms) {
    if(name==='楼梯')continue;
    // Keep numbers off jambs and toilets. 105 has a reentrant corner
    // at the prep hatch; the treatment portion of 103 wraps the stairs.
    const match=name.match(/^(\d{3}) (.+)$/);
    const text=match ? match[2]:name;
    const y=name.startsWith('105 ') ? z-1.16:
      n===2&&name.endsWith('床') ? (z>0?5.636:-5.827):z;
    const offset=name.startsWith('105 ') ? 1.52:0;
    const labelWidth=width*scale-9-2*Math.abs(offset)*scale;
    const size=Math.min(23,Math.max(16,Math.floor(labelWidth/text.length)));
    const color=k===2?old:navy;
    if(match)type(match[1],px(x+offset),pz(y)-13,22,color,'Index');
    type(text,px(x+offset),pz(y)+(match?12:0),size,color,'Hei','bold','center',labelWidth);
  }
  const phone=n===0 ? a.stations.five_medical_phone : a.stations.five_visit_relay;
  if(n===1){
    floorRect(.79,3.55,2.45,.224,old);
    type('建档窗口',px(.79),pz(2.79),16,old);
  } else if(n===2){
    type('病房电话',px(-6.963),pz(1.237),17,old,'Hei','bold','center',78);
  }
  if(phone){
    ctx.fillStyle=old;ctx.beginPath();ctx.arc(px(phone[0][0]),pz(phone[0][2]+(n===0?1.26:0)),6,0,Math.PI*2);ctx.fill();
  }
  ctx.fillStyle=old;ctx.beginPath();ctx.arc(px(hereX),pz(hereZ),7,0,Math.PI*2);ctx.fill();
  type('您在此处',px(hereX)+(n===0?-15:0),pz(hereZ)+20,16,old,'Hei','bold','center',64);
  rect(653,127,309,42,ink);
  type(n===2?'站在楼梯口，面向护士站':'科室索引',669,147,23,chalk,'Hei','bold','left');
  for (const [i,[name,no,route]] of info[n].entries()) {
    if(route!==undefined)rect(656,188+i*50,6,25,'#'+a.routes[route].tint);
    type(name,672,200+i*50,23,navy,'Hei','bold','left');
    type(no,957,200+i*50,21,ink,'Hei','normal','right');
    rect(658,225+i*50,303,1,'#92aa9e');
  }
  type('医用电梯检修停用',660,562,22,old,'Hei','bold','left');
  type('行动不便请联系护士',660,596,21,navy,'Hei','normal','left');
  rect(31,h-18,w-62,3,ink);
}

for(const [i,key] of ['index','two','three'].entries()) label(key,990,650,'#f2f1e5',(w,h)=>plan(levels[i],w,h));
// The three issued signs plus a measured section for reviewing the
// relationship of their entrances. The proof never goes in the game atlas.
function section(core){
  const {front,turn,rear,count,rise}=core;
  const m=60, half=count*rise, start=205, bend=start+(front-turn)*m, end=bend+(turn-rear)*m;
  const shade='#795135', brass='#b48242';
  rect(0,0,990,99,shade);rect(0,94,990,5,'#c89e57');
  type('B01',66,47,55,chalk,'Index');
  type('楼梯间  侧剖面',142,38,38,chalk,'Hei','bold','left');
  type('STAIR SECTION',144,73,18,'#f1ebd8','Index','normal','left');
  type('槐荫社区医院',751,47,30,chalk,'Song','bold','left');
  emblem(706,48,25,chalk);
  const y=h=>568-m*h;
  const step=(bend-start)/count;
  const flight=(k)=>{
    const x=k%2?bend:start, s=k%2?-1:1;
    const colour=k%2?jade:navy;
    const first=y(k*half), last=y((k+1)*half);
    ctx.beginPath();ctx.moveTo(x,first);
    for(let i=0;i<count;i++){
      const next=x+(i+.5)*step*s;
      ctx.lineTo(next,first-i*rise*m);
      ctx.lineTo(next,first-(i+1)*rise*m);
    }
    ctx.lineTo(x+(bend-start)*s,last);
    ctx.lineTo(x+(bend-start)*s,last+12);
    ctx.lineTo(x,first+12);
    ctx.closePath();ctx.fillStyle=colour;ctx.fill();
    ctx.save();
    ctx.translate((start+bend)/2,(first+last)/2-18);
    ctx.rotate(Math.atan2(-half*m,s*(bend-start)));
    ctx.fillStyle=brass;ctx.fillRect(-38,-2,66,4);
    ctx.beginPath();ctx.moveTo(22,-8);ctx.lineTo(42,0);ctx.lineTo(22,8);ctx.fill();ctx.restore();
  };
  for(let i=0;i<4;i++)flight(i);
  for(let i=0;i<3;i++){
    const left=y(i*2*half);
    const col=[jade,navy,'#496550'][i];
    rect(43,left,start-43,12,col);
    type((i+1)+'F',47,left-25,35,col,'Index','bold','left');
    type(floorNames[i],96,left-20,20,col,'Hei','bold','left',101);
    if(i===2) break;
    const right=y((i*2+1)*half);
    rect(bend,right,end-bend,12,shade);
    type('转身',.5*(bend+end),right-22,22,shade);
    type('+'+((i*2+1)*half).toFixed(2)+' m',.5*(bend+end),right+30,17,shade,'Index');
  }
  const ticks=[start,bend,end];
  rect(start,607,end-start,2,brass);
  for(const x of ticks)rect(x,601,2,14,brass);
  for(let i=0;i<2;i++){
    const x=(ticks[i+1]+ticks[i])/2;
    rect(x-38,595,76,25,'#f2f1e5');
    type(((ticks[i+1]-ticks[i])/m).toFixed(2)+' m',x,606,18,shade,'Index');
  }
  rect(593,127,366,42,shade);
  type('面向楼梯',609,147,23,chalk,'Hei','bold','left');
  const rows=[
    ['一楼','左侧上楼，右侧是消火栓'],
    ['二楼','左侧上楼，右侧下楼'],
    ['三楼','左侧有护栏，从右侧下楼']
  ];
  for(const [i,[site,how]] of rows.entries()){
    type(site,599,208+54*i,22,shade,'Hei','bold','left');
    type(how,667,208+54*i,22,navy,'Hei','normal','left',288);
    rect(597,235+54*i,358,1,'#aaa389');
  }
  const sizes=[
    ['层高',(2*half).toFixed(2)+' m'],['每层','两段，各 '+count+' 级'],
    ['踏步高 / 宽',Math.round(rise*1000)+' / '+Math.round(step/m*1000)+' mm'],
    ['转角平台进深',(turn-rear).toFixed(2)+' m']
  ];
  for(const [i,[what,how]] of sizes.entries()){
    type(what,600,395+i*55,22,shade,'Hei','bold','left');
    type(how,953,395+i*55,22,navy,'Hei','normal','right');
  }
  rect(31,632,928,3,shade);
}
function proofMaps(){
  const proof=createCanvas(990,650), drawing=createCanvas(2034,1354), paper=drawing.getContext('2d');
  const atlas=ctx;
  paper.fillStyle='#d4d2c4';paper.fillRect(0,0,drawing.width,drawing.height);
  ctx=proof.getContext('2d');
  for(let i=0;i<4;i++){
    rect(0,0,990,650,'#f2f1e5');
    if(i<3) plan(levels[i],990,650);
    else section(levels[0].core);
    paper.drawImage(proof,18+(i%2)*1008,18+Math.floor(i/2)*668);
  }
  fs.writeFileSync(path.join(temp,'b01.png'),drawing.toBuffer('image/png'));
  ctx=atlas;
}
proofMaps();
label('wards',622,432,'#ebe9d7',(w,h)=>{
  rect(0,0,w,74,jade);emblem(48,38,24,chalk);
  type('槐荫社区医院  楼层索引',98,38,34,chalk,'Hei','bold','left');
  for(let i=0;i<3;i++){
    const y=140+108*i;
    rect(26,y-43,78,79,[old,navy,jade][i]);
    type((3-i)+'F',65,y-4,48,chalk,'Index');
    type(i===0?'住院部 · 康复病区':floorNames[2-i],128,y-20,32,jade,'Hei','bold','left');
    type(['护士站　11—18床　康复训练室','采血　检验　心电　B超　中医　妇幼','挂号收费　全科　抢救　输液　药房'][i],129,y+16,22,navy,'Hei','normal','left');
    rect(25,y+47,w-50,2,'#a9bbaa');
  }
});
label('hours',642,392,'#efece1',(w,h)=>{
  rect(0,0,w,72,navy); type('门 诊 服 务 时 间',w/2,34,36);
  for(const [i,[txt,when]] of [['普通门诊','8:00 — 12:00    14:00 — 17:00'],['抽血时间','周一至周六     8:00 — 10:00'],['急诊值班','夜间请按铃联络值班人员'],['取药须知','请凭收费单在药房窗口取药']].entries()) {
    let y=118+i*72;
    type(txt,27,y,29,i===2?old:jade,'Hei','bold','left');
    type(when,205,y,26,navy,'Hei','normal','left',412);
    rect(22,y+33,w-44,1,'#98b1a4');
  }
});
const rooms={
  101:['全科一诊室','GENERAL PRACTICE'],102:['全科二诊室','GENERAL PRACTICE'],
  103:['注射换药室','TREATMENT'],104:['抢救室','RESUSCITATION'],105:['输液厅','INFUSION'],
  201:['中医科','CHINESE MEDICINE'],202:['针灸理疗室','PHYSIOTHERAPY'],203:['妇幼保健室','MATERNAL & CHILD HEALTH'],
  204:['健康档案室','HEALTH RECORDS'],205:['采血室','BLOOD COLLECTION'],206:['检验科','LABORATORY'],
  207:['B 超室','ULTRASOUND'],208:['心电图室','E C G'],
  staff:['工作人员','STAFF ONLY'], clean:['保洁间','HOUSEKEEPING'],wc:['卫生间','TOILET'],prep:['配液室','PREPARATION'],
  dirty:['污洗间','UTILITY'],nursery:['母婴室','NURSING ROOM'],linen:['被服间','CLEAN LINEN'],
  soiled:['污物间','DIRTY UTILITY'],treat:['治疗室','TREATMENT'],duty:['值班室','ON CALL']
};
for(const [k,[name,en]] of Object.entries(rooms)){
  const c=k==='104'?old:k.startsWith('2')?navy:jade;
  label(k,408,88,'#f6f6eb',(w,h)=>{
    rect(0,h-5,w,5,c);rect(0,0,105,h,c);
    if(!isNaN(+k)) type(k,52,42,47,chalk,'Index');
    else if(k==='wc') type('WC',52,42,45,chalk,'Index');
    else emblem(52,41,25,chalk);
    type(name,254,29,40,c,'Hei','bold','center',284);
    type(en,254,65,19,c,'Index','normal','center',278);
  });
}
const guide={
  ascending:['上 楼　→','UP'],descending:['←　下 楼','DOWN'],
  one:['全科诊室　换药室','GENERAL PRACTICE'],
  north2:['←  采血 · 检验      心电 · B超  →','LABORATORY                         ECG   /   ULTRASOUND'],
  south2:['← 妇幼保健　 ↑ 204　 中医理疗 →','FAMILY HEALTH       RECORDS             TCM'],
  south3:['← 13—18床','康复病区','11—12床 →'],
  north3:['← 康复训练室','楼梯','16—18床 →'],
  lift:['←  医用电梯','HOSPITAL LIFT'],lift_back:['医用电梯  →','HOSPITAL LIFT'],discharge:['请出示收费单','PAYMENT RECEIPT'],
  vista:['槐 荫 社 区 医 院','HUAIYIN   COMMUNITY   HOSPITAL'],silent:['夜 间 急 诊','NIGHT SERVICE'],
};
for(const [k,[s,e,t]] of Object.entries(guide)){
  const c=k==='silent'?old:k==='ascending'?jade:navy;
  const wide=k.startsWith('south')||k.startsWith('north');
  label(k,wide?832:584,92,c,(w,h)=>{
    rect(0,h-5,w,5,yellow);
    if(t) {
      rect(293,0,246,h-5,jade);
      type(e,w/2,42,49,chalk,'Hei','bold','center',219);
      type(s,147,42,43,chalk,'Hei','bold','center',268);
      type(t,w-147,42,43,chalk,'Hei','bold','center',268);
      return;
    }
    type(s,w/2,30,44,chalk,'Hei','bold','center',w-28);
    type(e,w/2,69,20,'#dddcc7','Index','normal','center',w-24);
  });
}
for(const [k,s,color] of [['quiet','请　保　持　安　静',navy],['bio','非工作人员请勿入内',old],
 ['closed','电梯检修　暂停使用',old],['attendant','夜间值班　请按铃',old],['wash','洗　手　处',jade],
 ['bay06','留观区　06',old],['samplebin','医疗废物',old],['trash','生活垃圾',navy],
 ['local','院 内 专 用',navy],['receipt','药房收货',old],['order','请凭单取药',jade],
 ['pharmacist','值班药师　陈',navy],['notes','住院病历',jade],['rack','健康教育资料',jade],['automatic','自动门　请勿倚靠',old]]) {
  label(k,356,78,'#f5f0db',(w,h)=>{
    box(4,4,w-8,h-8,color,3);
    type(s,w*.5,38,41,color,'Hei','bold','center',w-32);
  });
}
for(let no of [1,2,3,4,5,11,12,13,14,15,16,17,18]) {
  label('b'+no,123,80,no>10?jade:navy,(w,h)=>{
    type(('0'+no).slice(-2),w/2,37,64,chalk,'Index');
    box(3,3,w-6,h-6,'#dee8d9',2);
  });
}
label('hydrant',237,128,old,(w,h)=>{
  type('消 火 栓',w/2,37,43,chalk);
  type('火 警  119',w/2,91,30,'#f3dfcb');
});
const drawerNames=('白术 茯苓 当归 白芍 山药 陈皮 甘草 黄芪 党参 丹参 远志 桂枝 白芷 连翘 桔梗 柴胡 苦参 杜仲 夏枯草 苏叶 葛根 川芎 沉香 金银花 百合 杏仁 菊花 紫苏 藿香 陈艾 茯神 桃仁 大枣 茶叶 半夏 丹皮 山楂 桑叶 薄荷 厚朴 黄芩 玉竹 莲子 枸杞 麦冬 栀子 红花 砂仁 川贝').split(' ');
drawerNames.forEach((s,i)=>label('herb'+i,81,32,'#dfcb9b',(w,h)=>type(s,w/2,15,26,'#442818','Song','bold','center',w-6)));
label('directory',359,186,'#f1ebd1',(w,h)=>{
  rect(0,0,w,41,jade);type('院 内 分 机 表',w/2,20,28,chalk);
  for(const [i,word] of ['04　换药室','05　西药房','06　留观区','07　停　用'].entries()){
    const yy=73+65*Math.floor(i/2),xx=(i%2)*170+93;
    type(word,xx,yy,27,i===3?old:navy,'Hei','normal','center',148);
    rect(xx-74,yy+23,148,2,'#b6aca1');
    if(i===3) rect(xx-69,yy,138,3,old);
  }
});
const calls=['请  006  号    到  101  诊室  就诊','请  006  号家属   到留观区','006  号家属   请接三楼电话','006  号    正 在 通 话','请  006  号    来认领  006  号'];
for (const [i,copy] of calls.entries()) label('queue'+i,816,105,'#141917',(w,h)=>{
  type(copy,w/2,50,56,'#ff562b','Hei','bold','center',w-24);
  for(let x=0;x<w;x+=4) rect(x,0,1,h,'rgba(21,18,10,.51)');
  for(let y=0;y<h;y+=4) rect(0,y,w,1,'rgba(21,18,10,.55)');
});
label('records',412,267,'#c1d7c6',(w,h)=>{
  rect(0,0,w,35,'#206968');type('槐荫社区医院    门诊工作站',14,18,17,chalk,'Hei','normal','left');
  rect(5,43,91,h-46,'#56877b');
  for(let i=0;i<5;i++)type(['病人列表','门诊记录','检验申请','处方管理','退出系统'][i],50,64+i*28,15);
  type('就诊序号：006',117,65,23,navy,'Hei','bold','left');
  for(let i=0;i<7;i++) {
    rect(106,94+i*23,296,21,i%2?'#c4e4d7':'#e7f1e4');
    type(['编号       状态         科室','004         完成        101','005         完成        102','006         候诊        101','007         候诊        102','008         复诊        101','009         挂号        102'][i],114,105+i*23,16,i===3?old:navy,'Hei','normal','left');
  }
});
function wave(w,h,paper) {
  const c=paper?'#803c3a':'#a3ffba';
  for(let i=0;i<w;i+=8) rect(i,0,1,h,paper?'#eec5b3':'#1a3832');
  for(let i=0;i<h;i+=8) rect(0,i,w,1,paper?'#eec5b3':'#1a3832');
  for(let j=0;j<3;j++){
    const y=h*(.26+.303*j);
    ctx.beginPath();
    for(let i=0;i<w*.79;i++) {
      const s=(i*1.3)%92;
      const d=Math.exp(-Math.pow((s-33)/5.1,2))*.12-Math.exp(-Math.pow((s-47)/2,2))*.21+
        Math.exp(-Math.pow((s-50)/1.59,2))*.94-Math.exp(-Math.pow((s-53)/2.41,2))*.3+Math.exp(-Math.pow((s-71)/6,2))*.19;
      ctx.lineTo(i,y-(d+.019*Math.sin(i/9+j))*h*.21);
    }
    ctx.lineWidth=2;ctx.strokeStyle=c;ctx.stroke();
    type(['76','98','16'][j],w*.89,y-15,40,c,'Index');
  }
}
label('pulse',377,236,'#071511',(w,h)=>wave(w,h,false));
label('trace',345,210,'#fbedda',(w,h)=>wave(w,h,true));
// Fixed order + gutters keep mip filtering from bleeding a neighbour's text.
rect(0,0,sheet.width,sheet.height,'#376162');
cut.sort((a,b)=>b.h-a.h || b.w-a.w);
let x=5,y=5,shelf=0;
for(const tile of cut) {
  const {k,w,h,bg,fn}=tile;
  if(x+w+5>sheet.width){y+=shelf+10;x=5;shelf=0;}
  if(y+h+5>sheet.height) throw Error([k,x,y,h].join(':'));
  ctx.save();ctx.translate(x,y);rect(-5,-5,w+10,h+10,bg);
  ctx.beginPath();ctx.rect(0,0,w,h);ctx.clip();fn(w,h);ctx.restore();
  uv[k]=[(x+.5)/sheet.width,(y+.5)/sheet.height,(x+w-.5)/sheet.width,(y+h-.5)/sheet.height];
  x+=w+10;shelf=Math.max(h,shelf);
}
fs.writeFileSync(path.join(dir,'enamel.png'),sheet.toBuffer('image/png'));
fs.writeFileSync(path.join(temp,'type.json'),JSON.stringify(uv));
console.log(Object.keys(uv).length,'plates, last baseline',y+shelf);

// Separate, linear contact field: one 5 cm penumbra per real support,
// one channel per deck. The moving D3 cot/locker carry their own shadows.
const ppm=48, sw=ppm*24, sh=ppm*20, field=createCanvas(sw,sh);
const fc=field.getContext('2d'), raster=fc.createImageData(sw,sh);
const clamp=(x,lo,hi)=>Math.min(Math.max(x,lo),hi);
for(let i=3;i<raster.data.length;i+=4) raster.data[i]=255;
for(const level of levels) {
  function shade(x,z,w,d,sigma,density) {
    const u=(x+12)*ppm, v=(z+10)*ppm, r=w*ppm*.5, s=d*ppm*.5, a=sigma*ppm;
    const x0=clamp(Math.floor(u-r-3*a),0,sw),x1=clamp(Math.ceil(u+r+3*a),0,sw);
    const y0=clamp(Math.floor(v-s-3*a),0,sh),y1=clamp(Math.ceil(v+s+3*a),0,sh);
    for(let j=y0;j<y1;j++)for(let i=x0;i<x1;i++) {
      const dx=Math.max(Math.abs(i+.5-u)-r,0), dz=Math.max(Math.abs(j+.5-v)-s,0);
      const value=density*Math.exp(-(dx*dx+dz*dz)/(2*a*a));
      const k=4*(j*sw+i)+level.index;
      raster.data[k]=255-(255-raster.data[k])*(1-value);
    }
  }
  for(const [x,z,w,d,h,y,k] of [...level.solids,...level.retained]) {
    if(y>0 || k==='shaft' || (k==='live' && z<2)) continue;
    if(k==='wall') {shade(x,z,w,d,.106,.61); continue;}
    if(['bed','plinth','walker','chair','stool','redchair','recliner','exam','waiting','trolley','drip','shortseat','desk','workstation'].includes(k)) {
      shade(x,z,w*.62,d*.62,k==='drip'?.092:.168,k==='drip'?.19:.55);
      if(!['stool','drip'].includes(k)) for(const side of [-1,1])for(const end of [-1,1]) {
        shade(x+side*w*.386,z+end*d*.37,.04,.04,.057,.51);
      }
    } else shade(x,z,w*.941,d*.941,.081,.74);
  }
}
fc.putImageData(raster,0,0);
fs.writeFileSync(path.join(dir,'contact.png'),field.toBuffer('image/png'));
