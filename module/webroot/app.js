'use strict'
const $=id=>document.getElementById(id)
const modes={auto:['自动','优先复用手机 VPN'],'sing-box':['sing-box','1.14.9 · gVisor'],mihomo:['Mihomo','1.19.35 · gVisor'],hev:['hev','2.21.0 · 轻量转发'],off:['暂停转发','保留手机原有代理']}
const clients={'com.follow.clash':'FlClash','com.web3jsq.web3jsq':'Web3 加速器','com.github.metacubex.clash.meta':'Clash Meta','com.github.metacubex.clash.root.recovery':'Clash Meta Root','com.v2ray.ang.fdroid':'v2rayNG'}
let selected='',saved='',busy=false,seq=0,epoch=0
function call(args){
 if(!/^(status|update|rules (info|sync|rollback)|engine (info|check|install|rollback) (sing-box|mihomo)|save (auto|sing-box|mihomo|hev|off) [01] [01] (3|5|10|20) (follow|cn) [a-z0-9.,-]{1,750} [a-z0-9.,-]{1,750} [0123]{9})$/.test(args))throw Error('请检查设置')
 return new Promise((resolve,reject)=>{
  const name='vfCallback'+(++seq)
  const done=()=>{delete window[name];clearTimeout(timer)}
  const timer=setTimeout(()=>{done();reject(Error('等待超时，请重试'))},args.startsWith("rules ")?360000:args.startsWith("engine ")?330000:18000)
  window[name]=(code,out)=>{done();if(Number(code)===0)resolve(out.trim());else reject(Error('操作失败，请检查网络或模块状态'))}
  try{window.ksu.exec('/system/bin/sh /data/adb/modules/vpnfollow15/panel.sh '+args,'{}',name)}
  catch(e){done();reject(Error('请在 KernelSU 中打开'))}
 })
}
const domains=id=>$(id).value.toLowerCase().split(/[\s,，]+/).filter(Boolean).join(',')||'-'
const value=()=>[selected,+$('wifi').checked,+$('usb').checked,$('interval').value,$('policy').value,domains('direct'),domains('via'),packFields.map(f=>f.value).join('')].join(' ')
function changed(){
 $('policyState').textContent=selected==='sing-box'?'sing-box · 按域名匹配':'仅选择 sing-box 时生效'
 for(const btn of $('modes').children)btn.setAttribute('aria-pressed',String(btn.dataset.mode===selected))
 $('save').disabled=busy||!saved||saved===value()
 $('note').textContent=value()===saved?'设置已保存':'有未保存的更改'
}
for(const [key,[name,info]] of Object.entries(modes)){
 const b=document.createElement('button'),s=document.createElement('small')
 b.dataset.mode=key;b.textContent=name;s.textContent=info;b.append(s)
 b.onclick=()=>{selected=key;changed()};$('modes').append(b)
}
$('form').onchange=changed
$('form').oninput=changed
async function refresh(){
 if(busy)return
 const reading=++epoch
 try{
  const [prefs,line='',...links]=(await call('status')).split('\n')
  if(reading!==epoch)return
  if(!/^(auto|sing-box|mihomo|hev|off) [01] [01] (3|5|10|20) (follow|cn) [a-z0-9.,-]{1,750} [a-z0-9.,-]{1,750} [0123]{9}$/.test(prefs))throw Error('设置数据异常')
  if(!saved||saved===value()){
   const [mode,w,u,t,policy,direct,via,packs]=prefs.split(' ')
   saved=prefs;selected=mode;$('wifi').checked=w==='1';$('usb').checked=u==='1';$('interval').value=t
   $('policy').value=policy;setPacks(packs)
   $('direct').value=direct==='-'?'':direct.split(',').join('\n')
   $('via').value=via==='-'?'':via.split(',').join('\n')
   $('form').disabled=false;changed()
  }
  const words=line.split(/\s+/),app=words.find(x=>clients[x])
  const fail=/failed|cleanup-pending|incomplete=1/.test(line)
  const live=!fail&&(links.length>0||words.includes('socks'))
  $('status').className=live?'ok':''
  $('status').textContent=fail?'转发异常':prefs.startsWith('off ')?'已选择暂停':line.includes('native-shared')?'由客户端共享':live?'转发规则已加载':words[0]==='off'?'等待代理连接':'等待共享设备'
  $('client').textContent=app?clients[app]:words.includes('socks')?'本地 SOCKS5':line.includes('native')?'Root 转发':'VPN Follow 15'
  $('active').textContent=words.includes('native-fallback')?'回退至 VPN':words.includes('bridge')||words.includes('socks')?(words[0]==='auto'?'hev':modes[words[0]]?.[0]||'—'):words.includes('vpn')?'系统 VPN':'—'
  $('links').textContent=links.join(' · ')||'—'
 }catch(e){if(reading!==epoch)return;$('note').textContent=e.message;$('status').textContent='状态不可用';$('status').className=''}
}
$('refresh').onclick=refresh
$('save').onclick=async()=>{
 for(const id of ['direct','via']){
  const list=domains(id)
  if(list!=='-'&&(list.length>750||list.split(',').some(s=>!/^([a-z0-9][a-z0-9-]*\.)+[a-z0-9]+$/.test(s)))){
   $('note').textContent='请输入有效域名，不含网址前缀';return
  }
 }
 epoch++;busy=true;$('form').disabled=true;$('save').disabled=true
 try{await call('save '+value());saved=value();$('note').textContent='已保存，等待服务应用'}
 catch(e){$('note').textContent=e.message}
 finally{busy=false;$('form').disabled=false;$('save').disabled=saved===value();setTimeout(refresh,3500)}
}
$('check').onclick=async()=>{
 $('check').disabled=true;$('update').textContent='正在连接 GitHub…'
 try{
  const r=JSON.parse(await call('update'))
  if(!Number.isInteger(r.versionCode)||!/^\d+\.\d+\.\d+$/.test(r.version))throw Error()
  $('update').textContent=r.versionCode>6?'发现 v'+r.version+'，请返回 KernelSU 模块页更新。':r.versionCode===6?'已是最新版本。':'当前版本高于公开版本。'
 }catch(e){$('update').textContent='无法读取更新信息，请稍后重试。'}
 finally{$('check').disabled=false}
}
const packFields=['Apple 中国','Microsoft 中国','Steam 中国','国内游戏','国内影音','GitHub','Google','OpenAI','广告域名'].map(name=>{
 const label=document.createElement('label'),select=document.createElement('select')
 label.textContent=name
 ;['不指定','直连','交给客户端','拦截'].forEach((t,i)=>select.add(new Option(t,String(i))))
 label.append(select);$('catalog').append(label);return select
})
function setPacks(code){packFields.forEach((f,i)=>f.value=code[i])}
for(const [title,code] of Object.entries({'日常':'110010000','游戏':'001110000','开发':'010002220','跟随客户端':'000000000'})){
 const b=document.createElement('button');b.type='button';b.textContent=title
 b.onclick=()=>{selected='sing-box';$('policy').value=code==='000000000'?'follow':'cn';setPacks(code);changed()}
 $('quick').append(b)
}
async function syncRules(op){
 $('sync').disabled=$('revert').disabled=true
 $('ruleRef').textContent=op==='sync'?'正在获取并校验规则…':'读取中…'
 try{
  const r=JSON.parse(await call('rules '+op))
  $('ruleRef').textContent=r.count+' 组 · '+r.ref.slice(0,8)+(r.changed?' · 已切换':op==='sync'?' · 已是最新':'')
  $('revert').hidden=!r.previous
 }catch(e){$('ruleRef').textContent='未能完成操作，请检查网络与 GitHub 访问。'}
 finally{$('sync').disabled=$('revert').disabled=false}
}
$('sync').onclick=()=>syncRules('sync')
$('revert').onclick=()=>syncRules('rollback')
syncRules('info')
refresh()
setInterval(()=>{if(!document.hidden)refresh()},8000)
let pulling=false
for(const id of ['sing-box','mihomo']){
 const row=document.createElement('div'),left=document.createElement('div'),name=document.createElement('strong'),msg=document.createElement('small'),actions=document.createElement('div')
 name.textContent=modes[id][0];left.append(name,msg);row.append(left,actions);$('engines').append(row)
 const button=(title,op)=>{
  const b=document.createElement('button');b.textContent=title
  b.onclick=()=>run(op);actions.append(b)
 }
 async function run(op){
  if(op!=='info'&&pulling)return
  if(op!=='info')pulling=true
  actions.replaceChildren()
  msg.textContent=({info:'读取中…',check:'检查官方版本…',install:'下载并校验中，请保持页面打开',rollback:'切换中…'})[op]
  try{
   const r=JSON.parse(await call('engine '+op+' '+id))
   if(!/^\d+\.\d+\.\d+$/.test(r.current))throw Error()
   document.querySelector('[data-mode="'+id+'"] small').textContent=r.current+' · gVisor'
   msg.textContent='v'+r.current+(r.changed?' · 已切换，等待应用':r.newer?' → '+r.latest:r.latest?' · 已是最新':'')
   if(r.newer&&!r.changed)button('下载并更新','install')
   else button('检查更新','check')
   if(r.previous)button('回退 '+r.previous,'rollback')
  }catch(e){
   msg.textContent='读取或校验失败，请检查 GitHub 连接后重试'
   button('重试','check')
  }finally{if(op!=='info')pulling=false}
 }
 run('info')
}
