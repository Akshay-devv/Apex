'use strict';
const $=s=>document.querySelector(s);
const remember=(k,v)=>{try{localStorage.setItem(k,v)}catch{}};
const recall=k=>{try{return localStorage.getItem(k)}catch{return null}};
function theme(light){
 document.documentElement.classList.toggle('light',light);
 $('#theme').setAttribute('aria-label',light?'Switch to dark theme':'Switch to light theme');
}
theme(recall('theme')==='light');
$('#theme').onclick=()=>{const light=!document.documentElement.classList.contains('light');theme(light);remember('theme',light?'light':'dark')};
function menu(open){$('nav').classList.toggle('open',open);$('#menu').setAttribute('aria-expanded',String(open))}
$('#menu').onclick=()=>menu(!$('nav').classList.contains('open'));
document.querySelectorAll('nav a').forEach(a=>a.onclick=()=>menu(false));
document.addEventListener('keydown',e=>{if(e.key==='Escape')menu(false)});
document.querySelectorAll('.privacy').forEach(b=>b.onclick=()=>$('dialog').showModal());
const samples=[
 ['PULL A','Swap the next exercise mid-workout and keep the sets you’ve already logged.',['Cable row','35 kg × 12'],['Dumbbell curl','10 kg × 8'],['Hammer curl','7.5 kg × 12']],
 ['BREAKFAST','Copy a meal from an earlier day, then adjust the portions.',['Oats','60 g'],['Eggs','2'],['Milk','200 ml']],
 ['TODAY','Review activity, hydration and sleep alongside your workouts.',['Steps','6,800'],['Water','2.1 L'],['Sleep','8 h 08 m']],
 ['PULL-UPS','Set a goal and track unassisted reps separately from assisted ones.',['Best set','3 reps'],['Target','5 reps'],['To go','2 reps']]
];
const buttons=document.querySelectorAll('#choices button');
buttons.forEach((b,i)=>b.onclick=()=>{
 buttons.forEach((v,j)=>v.setAttribute('aria-pressed',String(i===j)));
 const [title,explain,...items]=samples[i];
 $('#sampleTitle').textContent=title;$('#explain').textContent=explain;
 $('#rows').replaceChildren(...items.map(([a,b])=>{const r=document.createElement('div'),v=document.createElement('strong');v.textContent=b;r.append(a,v);return r}));
});
buttons[0].click();
const repo='Akshay-devv/Apex';
function findRelease(list){
 const options=[];
 for(const release of list){
  if(release.draft||!release.published_at)continue;
  for(const a of release.assets){
   const match=/^APEX-([1-9]\d*)\.apk$/.exec(a.name);
   if(!match||+match[1]<14||a.state!=='uploaded'||!a.size||!/^sha256:[a-f0-9]{64}$/i.test(a.digest))continue;
   const url=new URL(a.browser_download_url);
   if(url.origin!=='https://github.com'||!url.pathname.startsWith('/'+repo+'/releases/download/')||!url.pathname.endsWith('/'+a.name))continue;
   options.push({a,release,build:+match[1]});
  }
 }
 return options.sort((x,y)=>y.build-x.build)[0];
}
const pinnedHash='a7ec09609e5398b403f1af08ae300af5fe052806130975f90b58d7f4be0012d7';
const links=[...document.querySelectorAll('#direct,.navcta,#apk')];
const showDownload=text=>{for(const sel of ['#status','#availability'])$(sel).textContent=text};
let pending=false, localUrl=null;
async function loadApk(){
 const buffers=[];
 let total=0;
 for(let i=0;i<6;i++){
  const response=await fetch('files/apex14-0'+i,{signal:AbortSignal.timeout(120000)});
  if(!response.ok)throw Error('Unavailable');
  const chunk=await response.arrayBuffer();
  if(chunk.byteLength!==(i===5?8502796:10500000))throw Error('Incomplete');
  buffers.push(chunk);total+=chunk.byteLength;
  showDownload('Downloading APEX · '+Math.round(total/61002796*100)+'%');
 }
 showDownload('Checking APEX-14.apk…');
 const apk=new Blob(buffers,{type:'application/vnd.android.package-archive'});
 buffers.length=0;
 const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',await apk.arrayBuffer()));
 if(Array.from(hash,n=>n.toString(16).padStart(2,'0')).join('')!==pinnedHash)throw Error('Checksum');
 return apk;
}
async function download(e){
 e.preventDefault();
 if(pending)return;
 pending=true;
 showDownload('Downloading APEX · 0%');
 try{
  localUrl=URL.createObjectURL(await loadApk());
  for(const el of links){el.href=localUrl;el.download='APEX-14.apk';el.removeEventListener('click',download)}
  showDownload('APEX-14.apk verified. If the download didn’t start, tap Download APK again.');
  $('#apk').click();
 }catch{
  showDownload('Download interrupted or file check failed. Tap Download APK to retry.');
 }finally{pending=false}
}
links.forEach(el=>el.addEventListener('click',download));
$('#hash').textContent=pinnedHash;
async function releases(){
 try{
  const r=await fetch('https://api.github.com/repos/'+repo+'/releases?per_page=100',{cache:'no-store',signal:AbortSignal.timeout(8000)});
  if(!r.ok)return;
  const latest=findRelease(await r.json());
  if(!latest||latest.build<=14||pending||localUrl)return;
  const {a,release,build}=latest;
  for(const el of links){el.removeEventListener('click',download);el.href=a.browser_download_url}
  showDownload('Build '+build+' · '+(a.size/1e6).toFixed(1)+' MB · '+new Date(release.published_at).toLocaleDateString('en-GB',{dateStyle:'medium'}));
  $('#hash').textContent=a.digest.slice(7);
  $('#notes').hidden=false;
  $('#notes').href='https://github.com/'+repo+'/releases/tag/'+encodeURIComponent(release.tag_name);
 }catch{/* Keep the packaged download available. */}
}
releases();
let rating=0;
function rate(n){
 rating=n;
 document.querySelectorAll('#stars button').forEach((b,i)=>{b.classList.toggle('on',i<n);b.textContent=i<n?'★':'☆';b.setAttribute('aria-pressed',String(i+1===n))});
}
for(let i=1;i<=5;i++){
 const b=document.createElement('button');b.type='button';b.setAttribute('aria-label',i+' out of 5');b.onclick=()=>rate(i);$('#stars').append(b)
}
rate(0);
const form=$('#report'),result=$('#result');
form.onsubmit=async e=>{
 e.preventDefault();
 const fields=Object.fromEntries(new FormData(form));
 if(fields.company)return;
 if(!rating){result.textContent='Choose a star rating.';$('#stars button').focus();return}
 if(fields.note.trim().length<5){result.textContent='Please add a little more detail.';return}
 const send=$('#report [type=submit]');
 if(send.disabled)return;
 send.disabled=true;result.textContent='Sending…';
 try{
  const visitor=recall('apexVisitor')||crypto.randomUUID();remember('apexVisitor',visitor);
  const r=await fetch('https://ljhgsampegglwmibojql.supabase.co/rest/v1/rpc/apex_submit_web_feedback',{
   method:'POST',headers:{'Content-Type':'application/json',apikey:'sb_publishable_ICzUcC2FgvKcpwlLVoVhGw_TiRIrRV7'},
   signal:AbortSignal.timeout(15000),
   body:JSON.stringify({visitor,stars:rating,note:fields.note.trim(),topic:fields.topic,contact:fields.contact.trim()})
  });
  if(!r.ok)throw Error();
  const reply=await r.json();
  if(reply==='limited'){result.textContent='Submission limit reached. Please try again in an hour.';return}
  if(reply==='invalid'){result.textContent='Check your message and email and try again.';return}
  if(reply!=='received')throw Error();
  form.reset();rate(0);result.textContent='Thanks! Your feedback reached APEX.';
 }catch{result.textContent='Couldn’t confirm delivery. Your text is still here. Please try again.'}
 finally{send.disabled=false}
};
