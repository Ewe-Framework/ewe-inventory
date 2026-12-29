'use strict'
const $=id=>document.getElementById(id)
const panels=$('panels'),tip=$('tip')
const icons={hat:57582,mask:57802,earring:58242,necklace:57922,wrist:57773,watch:57773,
 bracelet:58181,glasses:57869,armour:57688,backpack:58056,main:57516,secondary:57728,
 cellphone:57699,laptop:57805,sim_card:57514,apple:58190,cash:57426,paperclip:57645,
 ammo_9mm:58181,ammo_rifle:58181,water:57641,sim:57514,muzzle:57728}
const tones={apple:'#ff8982',water:'#79c8fc',cash:'#65dfae',main:'#ffc477',secondary:'#ffc477',
 ammo_9mm:'#ffd18f',ammo_rifle:'#ffd18f',backpack:'#87d4c2',armour:'#8cbafe'}
let state,t,drag,openIds=[],lastPointer
function el(tag,parent,cls,text){
 const n=document.createElement(tag)
 if(cls)n.className=cls
 if(text!=null)n.textContent=text
 if(parent)parent.append(n)
 return n
}
const icon=(p,k)=>el('i',p,'',String.fromCodePoint(icons[k]||k||57641))
const post=(name,data={})=>fetch('https://'+GetParentResourceName()+'/'+name,{
 method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})
function button(parent,text,fn){const n=el('button',parent,'',text);n.onclick=fn;return n}
function float(n,x,y){
 n.hidden=false
 n.style.left=Math.max(5,Math.min(innerWidth-n.offsetWidth-8,x))+'px'
 n.style.top=Math.max(5,Math.min(innerHeight-n.offsetHeight-8,y))+'px'
}
const values=o=>Object.values(o||{})
let pending
async function shared(kind,data){
 if(pending||document.body.hidden)return false
 const request={kind,data},view=state
 pending=request
 tip.hidden=true
 document.body.classList.add('busy')
 document.body.classList.toggle('dimmed',kind!=='context')
 try{
  const {value}=await (await post('shared',request)).json()
  if(pending!==request||!value)return false
  if(view.personal.id!==state.personal.id||view.personal.rev!==state.personal.rev||
     view.external?.id!==state.external?.id||view.external?.rev!==state.external?.rev||view.admin!==state.admin){
   post('error',{code:'STALE'})
   return false
  }
  return value
 }catch{
  if(pending===request)post('error',{code:'FAILED'})
  return false
 }finally{
  if(pending===request)release()
 }
}
function release(){
 pending=null
 document.body.classList.remove('busy','dimmed')
}
function metadata(v){
 return Object.entries(v.meta||{}).sort(([a],[b])=>Number(a==='serial')-Number(b==='serial')).map(([key,value])=>{
  const label=key.replace(/([a-z])([A-Z])/g,'$1 $2').replace(/[_-]+/g,' ')
  const percent=['battery','armour','durability'].includes(key)&&typeof value==='number'&&value>=0&&value<=100?value:undefined
  const text=percent!=null?value+'%':key==='expires'?new Date(value*1000).toLocaleString():typeof value==='object'?JSON.stringify(value):String(value)
  return {key,label:label.charAt(0).toUpperCase()+label.slice(1),value:text,percent}
 })
}
function itemInfo(v){
 tip.replaceChildren()
 const title=el('div',tip,'itemTitle')
 el('strong',title,'',v.label)
 if(v.qty>1)el('span',title,'quantity','×'+v.qty)
 el('small',title,'',v.w+' × '+v.h)
 const description=v.missing?t.unavailable:v.description
 if(description)el('p',tip,'',description)
 const entries=metadata(v)
 if(!entries.length)return
 const rows=el('dl',tip,'itemMeta')
 for(const {key,label,value,percent} of entries.slice(0,5)){
  el('dt',rows,'',label)
  const field=el('dd',rows)
  if(percent!=null){
   const bar=el('span',field,'meter')
   bar.style.setProperty('--level',percent+'%')
   bar.style.setProperty('--fill',percent<=20?'#ff858b':percent<=45?'#ffc477':'#65dfae')
  }
  const text=key==='serial'&&value.length>16?value.slice(0,6)+'…'+value.slice(-7):value
  el('span',field,key==='serial'?'serial':'',text)
 }
 if(entries.length>5)el('small',tip,'more','+'+(entries.length-5)+' · '+t.inspect)
}
function inspect(v,e){
 if(drag||pending)return
 if(tip.hidden)itemInfo(v)
 tip.hidden=false
 const x=e.clientX+16,y=e.clientY+14
 float(tip,x+tip.offsetWidth>innerWidth-8?e.clientX-tip.offsetWidth-16:x,
  y+tip.offsetHeight>innerHeight-8?e.clientY-tip.offsetHeight-14:y)
}
function number(label,max,value){
 return {label,type:'number',min:1,max,step:1,value,required:true}
}
async function splitStack(v,done){
 const result=await shared('input',{title:t.split,message:v.label,fields:[number(t.amount,v.qty-1,Math.floor(v.qty/2))]})
 if(result)done(result[0])
}
async function discard(ctx,op){
 const {v}=ctx
 const data={title:t[op],message:v.label,confirm:t[op]}
 if(v.qty===1){
  if(await shared('alert',data))action(ctx,op,{qty:1})
 }else{
  const result=await shared('input',{...data,fields:[number(t.amount,v.qty,v.qty)]})
  if(result)action(ctx,op,{qty:result[0]})
 }
}
function action(ctx,op,data={}){
 post('action',{op,id:ctx.v?.id,external:ctx.ext,rev:ctx.root.rev,...data})
}
function move(ctx,dest,data={}){
 action(ctx,'move',{toExternal:dest.ext,toRev:dest.root.rev,
 container:dest.g===dest.root?undefined:dest.g.id,...data})
}
function dest(root,g=root){return {root,g,ext:root===state.external}}
function quick(ctx){
 if(state.external)return move(ctx,dest(ctx.ext?state.personal:state.external))
 const bag=values(state.personal.items).find(v=>v.slot==='backpack')?.inside
 if(ctx.g!==ctx.root||ctx.v.slot)return move(ctx,dest(state.personal))
 if(bag)return move(ctx,dest(state.personal,bag))
 if(ctx.v.equip)move(ctx,dest(state.personal),{slot:ctx.v.equip})
}
function openInside(ctx){
 if(!openIds.includes(ctx.v.id))openIds.push(ctx.v.id)
 render()
}
function primary(ctx){
 const v=ctx.v
 if(ctx.ext)return v.inside?openInside(ctx):quick(ctx)
 if(v.equip)return move(ctx,dest(ctx.root),v.slot?{}:{slot:v.equip})
 if(v.usable&&!state.admin)return action(ctx,'use')
 if(v.inside)openInside(ctx)
}
async function context(ctx,e){
 const v=ctx.v,items=[],handlers=[]
 const add=(label,icon,fn)=>{
  handlers.push(fn)
  items.push({id:handlers.length,label,icon})
 }
 if(v.inside)add(t.open,'package-open',()=>openInside(ctx))
 if(!ctx.ext){
  if(v.equip)add(v.slot?t.unequip:t.equip,'shirt',()=>primary(ctx))
  if(!state.admin){
   if(v.usable)add(t.use,'hand',()=>action(ctx,'use'))
   for(const label of values(v.actions))add(label,'zap',()=>action(ctx,'use',{action:label}))
   add(t.give,'user-plus',async()=>{
    const result=await shared('input',{title:t.give,message:v.label,fields:[number(t.player,65535),number(t.amount,v.qty,v.qty)]})
    if(result)action(ctx,'give',{target:result[0],qty:result[1]})
   })
   add(t.drop,'arrow-down',()=>discard(ctx,'drop'))
  }else add(t.remove,'trash-2',()=>discard(ctx,'remove'))
 }
 if(v.qty>1)add(t.split,'split',()=>splitStack(v,qty=>{
  const g=ctx.g
  for(let y=1;y<=g.h;y++)for(let x=1;x<=g.w;x++){
   if(free(g,x,y,v.w,v.h))return move(ctx,ctx,{x,y,qty})
  }
  post('error',{code:'FULL'})
 }))
 if(state.external||ctx.g!==ctx.root||values(ctx.root.items).some(x=>x.slot==='backpack'))add(t.transfer,'arrow-right-left',()=>quick(ctx))
 add(t.inspect,'search',()=>shared('alert',{
  title:v.label,message:v.missing?t.unavailable:v.description,
  details:[{label:t.amount,value:v.qty+' · '+v.w+' × '+v.h},...metadata(v)],cancel:false,confirm:t.close
 }))
 const id=await shared('context',{title:v.label,icon:icons[v.equip||v.name]||57641,items,anchor:{x:e.clientX/innerWidth,y:e.clientY/innerHeight}})
 if(id)handlers[id-1]?.()
}
function tile(parent,v,c){
 const n=el('div',parent,'tile'+(v.r?' rotated':''))
 const ctx={...c,v}
 n.ctx=ctx
 n.style.setProperty('--tone',tones[v.equip||v.name]||'#b6a6ff')
 if(!v.slot){
  for(const [k,val] of Object.entries({x:v.x-1,y:v.y-1,a:v.r?v.h:v.w,b:v.r?v.w:v.h}))n.style.setProperty('--'+k,val)
 }
 const key=v.equip||v.name
 if(v.image){
  const img=el('img',n)
  img.draggable=false
  img.onerror=()=>{img.remove();icon(n,icons[key]||57641)}
  img.src=v.image.startsWith('https://cfx-nui-')?v.image:'images/'+encodeURIComponent(v.image)
 }else icon(n,icons[key]||57641)
 el('b',n,'',v.label)
 if(v.qty>1||v.meta.ammunition!=null)el('em',n,'',v.qty>1?'×'+v.qty:v.meta.ammunition)
 const level=v.meta.armour??v.meta.durability
 if(level!=null)el('u',n).style.width=Math.min(100,level)+'%'
 n.onpointermove=e=>inspect(v,e)
 n.onpointerleave=()=>tip.hidden=true
 n.oncontextmenu=e=>{e.preventDefault();context(ctx,e)}
 n.ondblclick=e=>{if(!e.shiftKey&&!e.ctrlKey)primary(ctx)}
 n.onpointerdown=e=>{
  if(e.button!==0)return
  tip.hidden=true
  if(e.shiftKey)return quick(ctx)
  drag={ctx,n,start:e,r:!!v.r,split:e.ctrlKey&&v.qty>1}
 }
}
function slots(parent,c,entries){
 const wrap=el('div',parent,'slots')
 for(const [key,label] of entries){
  const n=el('div',wrap,'slot'+(entries.length===1||['backpack','main','secondary'].includes(key)?' wide':''))
  n.dest=c;n.slot=key
  const v=values(c.g.items).find(v=>v.slot===key)
  if(v){
   tile(n,v,c)
   continue
  }
  icon(n,icons[key]||57641);el('span',n,'',label)
  if(['main','secondary'].includes(key))el('kbd',n,'',key==='main'?1:2)
 }
}
function heading(parent,label,g,k){
 const h=el('h2',parent)
 icon(h,k);el('span',h,'',label)
 if(g?.w){
  const count=values(g.items).reduce((s,v)=>s+(v.slot?0:v.w*v.h),0)
  el('small',h,'',count+' / '+g.w*g.h)
 }
 return h
}
function grid(parent,c,label,closable){
 const g=c.g,box=el('div',parent)
 const h=heading(box,label,g,g===state.personal?57409:g===state.external?58176:58056)
 if(closable)button(h,'×',()=>{openIds=openIds.filter(id=>id!==g.id);render()})
 if(!g.player&&g.slots)slots(box,c,Object.entries(g.slots).map(([k,d])=>[k,d.Label||k]))
 if(!g.w)return
 const n=el('div',box,'grid')
 n.dest=c;n.style.setProperty('--w',g.w)
 const columns=state.external?3:2
 const available=(innerWidth*.94-100)/(columns===3?3:2)
 n.style.setProperty('--cell','min(var(--unit), '+Math.max(40,Math.floor(available/g.w))+'px)')
 for(let i=0;i<g.w*g.h;i++)el('div',n,'cell')
 for(const v of values(g.items))if(!v.slot)tile(n,v,c)
}
function storage(root){
 const col=el('div',panels,'column')
 grid(col,dest(root),root.label||t.pockets)
 function children(g){
  for(const v of values(g.items)){
   if(!v.inside)continue
   const auto=g===state.personal&&v.slot==='backpack'
   if(auto||openIds.includes(v.id)){
    grid(col,dest(root,v.inside),v.label,!auto)
    children(v.inside)
   }
  }
 }
 children(root)
}
function filter(){
 const q=$('search').value.toLowerCase()
 document.querySelectorAll('.tile').forEach(n=>n.classList.toggle('dim',!n.textContent.toLowerCase().includes(q)))
}
function render(){
 const offsets=Array.from(panels.children,n=>n.scrollTop)
 panels.replaceChildren()
 const gear=el('div',panels,'column')
 heading(gear,t.equipment,null,57802)
 slots(gear,dest(state.personal),state.slots)
 if(state.admin)button(gear,'+ '+t.giveItem,async()=>{
  const root=state.personal
  const result=await shared('input',{title:t.giveItem,message:state.admin,fields:[
   {label:t.name,type:'text',maxLength:64,pattern:'[a-zA-Z0-9_\\-]+',required:true},number(t.amount,1000000,1)
  ]})
  if(result)action(dest(root),'add',{name:result[0].trim(),qty:result[1]})
 })
 storage(state.personal)
 if(state.external)storage(state.external)
 Array.from(panels.children).forEach((n,i)=>n.scrollTop=offsets[i]||0)
 filter()
}
function free(g,x,y,w,h,skip){
 return x>0&&y>0&&x+w-1<=g.w&&y+h-1<=g.h&&!values(g.items).some(v=>
  v!==skip&&!v.slot&&v.x<x+w&&v.y<y+h&&v.x+(v.r?v.h:v.w)>x&&v.y+(v.r?v.w:v.h)>y)
}
function clearPreview(){document.querySelectorAll('.good,.bad').forEach(n=>n.classList.remove('good','bad'))}
function preview(e){
 if(!drag)return
 lastPointer=e
 if(!drag.ghost&&Math.hypot(e.clientX-drag.start.clientX,e.clientY-drag.start.clientY)<5)return
 if(!drag.ghost){
  drag.ghost=drag.n.cloneNode(true)
  drag.ghost.classList.add('ghost')
  document.body.append(drag.ghost);drag.n.style.opacity=.25
 }
 const {ctx,r,ghost}=drag,v=ctx.v,w=r?v.h:v.w,h=r?v.w:v.h
 const target=document.elementFromPoint(e.clientX,e.clientY)?.closest('.grid,.slot')
 const cell=target?.classList.contains('grid')?target.offsetWidth/target.dest.g.w:60
 Object.assign(ghost.style,{left:e.clientX+'px',top:e.clientY+'px',width:w*cell+'px',height:h*cell+'px'})
 ghost.classList.toggle('rotated',r)
 clearPreview();drag.drop=null
 if(!target)return
 const to=target.dest
 if(target.slot){
  const accept=to.g.slots[target.slot]?.Accepts
  const ok=to.g.player?v.equip===target.slot:!accept||values(accept).includes(v.name)
  target.classList.add(ok?'good':'bad')
  if(ok)drag.drop=[to,{slot:target.slot}]
  return
 }
 const box=target.getBoundingClientRect()
 const x=Math.round((e.clientX-box.left)/cell-w/2)+1,y=Math.round((e.clientY-box.top)/cell-h/2)+1
 const occupied=values(to.g.items).find(o=>o.x===x&&o.y===y&&o!==v)
 const merge=occupied&&occupied.name===v.name&&occupied.qty+v.qty<=v.stack
 const ok=merge||free(to.g,x,y,w,h,drag.split?null:v)
 for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){
  if(i>0&&i<=to.g.w&&j>0&&j<=to.g.h)target.children[(j-1)*to.g.w+i-1].classList.add(ok?'good':'bad')
 }
 if(x>0&&y>0&&x+w-1<=to.g.w&&y+h-1<=to.g.h)drag.drop=[to,{x,y,r}]
}
function end(){
 if(drag){drag.ghost?.remove();drag.n.style.opacity='';drag=null}
 clearPreview()
}
document.onpointermove=preview
document.onpointerup=e=>{
 if(!drag)return
 const {ctx,drop,split}=drag
 end()
 if(!drop)return
 const [to,p]=drop
 if(split)splitStack(ctx.v,qty=>move(ctx,to,{...p,qty}))
 else move(ctx,to,p)
}
document.oncontextmenu=e=>e.preventDefault()
$('search').oninput=filter
$('close').onclick=()=>post('close')
document.onkeydown=e=>{
 if(document.body.hidden||pending)return
 if(e.key==='Escape'&&drag){end();return}
 if(e.key==='Escape'||(e.key.toUpperCase()===state.key&&(!e.target.matches('input')||e.key==='Tab'))){e.preventDefault();post('close')}
 if(e.code==='KeyR'&&drag?.ghost&&drag.ctx.v.rotate){e.preventDefault();drag.r=!drag.r;preview(lastPointer)}
}
window.onmessage=({data:d})=>{
 if(d.type==='close'){
  document.body.hidden=true;end();release();openIds=[];$('search').value='';tip.hidden=true
  return
 }
 if(d.type!=='view')return
 state=d;t=d.t
 document.body.hidden=false
 document.documentElement.style.setProperty('--accent',d.accent)
 document.querySelector('h1').textContent=t.title
 $('owner').textContent=d.admin||d.name
 $('search').placeholder=t.search
 $('close').title=t.close
 const footer=document.querySelector('footer')
 footer.replaceChildren()
 for(const [k,label] of [['R',t.rotate],['Shift',t.transfer],['Ctrl',t.split],['Esc',t.close]]){
  el('kbd',footer,'',k);el('span',footer,'',label)
 }
 end();tip.hidden=true;render()
}
