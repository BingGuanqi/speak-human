'use strict'
const $ = id => document.getElementById(id)
const source = $('source'), output = $('output'), go = $('go')
const send = (action, data = {}) => window.webkit.messageHandlers.native.postMessage({action, ...data})
const modes = ['说人话','一句话','提取待办','帮我决策','检查证据','帮我回复']
let mode = 0, active = 0, serial = 0, timer, result = '', pending = null
const max = 24000
let routes = [{id:'codex',name:'Codex',kind:'https',model:''}]
let current = 'codex', token = 0, testing = false, started = 0, first = ''
const panel = $('panel')
const elapsed = () => ((performance.now()-started)/1000).toFixed(1)+' 秒'
const builtins = ['codex','claude','agy']
const currentRoute = () => routes.find(r=>r.id===current)
const channels = () => routes.flatMap(r=>(r.models || [r.model]).map(model=>({...r,model})))
function labelFor(r) {
  const name = r.kind==='claudeLocal' ? 'Claude Code（本机配置）' : r.name
  return name+' · '+(r.model || (r.kind==='https'?'HTTPS':'默认'))
}
function switchTo(r) {
  if (!r || active || (current===r.id && currentRoute().model===r.model)) return
  send('select',{route:r.id,model:r.model})
}
function renderChannels() {
  const list=channels()
  const menu=$('route')
  const selected=list.findIndex(r=>r.id===current && r.model===currentRoute().model)
  menu.replaceChildren(...list.map((r,i)=>new Option(labelFor(r),String(i))))
  menu.selectedIndex=selected
  menu.title=labelFor(list[selected])
  const buttons=list.map((r,i)=>{
    const b=document.createElement('button')
    b.textContent=labelFor(r)
    b.title=b.textContent+(i<9?'　⌘ ⌥ '+(i+1):'')
    b.setAttribute('aria-pressed',selected===i)
    b.onclick=()=>switchTo(r)
    return b
  })
  $('channels').replaceChildren(...buttons)
  buttons[selected].scrollIntoView({block:'nearest',inline:'nearest'})
}
$('channels').onwheel=e=>{
  if(e.deltaY && $('channels').scrollWidth>$('channels').clientWidth){
    e.preventDefault()
    $('channels').scrollLeft+=e.deltaY
  }
}

function notice() {
  const r = routes.find(x=>x.id===current)
  $('notice').textContent = '点击解释发送至 '+(r.url ? new URL(r.url).host : labelFor(r))
}
function cancelProbe() {
  if (testing) send('cancelProbe')
  testing = false
  token++
  $('probe').textContent = '测试连接'
}
function edit(id) {
  cancelProbe()
  const r = routes.find(x=>x.id===id)
  const builtIn = builtins.includes(id)
  $('profile').replaceChildren(...routes.map(x=>new Option(labelFor(x),x.id)))
  if (!r) $('profile').add(new Option('新线路','new'))
  $('profile').value=id
  $('label').value=r?.name||''
  $('url').value=r?.url||''
  $('model').value=r?.models?.join(', ') || r?.model || ''
  $('model').placeholder=builtIn?'留空使用 CLI 默认模型':'填写服务商提供的模型 ID'
  $('secret').value=''
  $('secret').placeholder=r?.keyed?'已保存到钥匙串，留空保留':'无需认证时留空'
  $('forget').checked=false
  $('forgetRow').hidden=!r?.keyed
  $('stream').checked=r?.stream??true
  for (const name of ['nameRow','urlRow','auth']) $(name).hidden=builtIn
  $('remove').hidden=builtIn||!r
  $('remove').textContent='删除线路'
  const options=id==='claude'?[['订阅登录（忽略自定义网关）','claude'],['沿用 Claude Code 本机用户配置','claudeLocal']]:
    id==='agy'?[['Antigravity CLI · 本机登录','agy']]:builtIn?[['仅 HTTPS（推荐）','https'],['自动协商（原版）','auto']]:[['Chat Completions','chat'],['Responses','responses']]
  $('kind').replaceChildren(...options.map(([title,value])=>new Option(title,value)))
  $('kind').value=r?.kind||options[0][1]
  $('hint').textContent=id==='claude'?'订阅模式需要 Claude Code 自身登录。沿用本机配置可能走自定义网关，费用按实际线路计算。':
    id==='agy'?'使用本机 agy 登录，可通过 agy models 查询模型 ID。CLI 可能保留会话记录。':builtIn?'使用本机 Codex 登录。仅 HTTPS 可跳过 WebSocket 重试。测试会向所选模型发送固定短句，可能消耗额度。':'填写含版本号的基础地址或完整接口地址。密钥存入 macOS 钥匙串。保存后可用固定短句测试连接，可能消耗额度。'
  $('feedback').textContent=''
  $('probe').disabled=!r
}
function settingsMessage(m) {
  if(m.action==='routes') {
    routes=m.items
    current=m.selected
    renderChannels()
    if(m.reason!=='ready') reset()
    notice()
    if(panel.open) { edit(current); $('feedback').textContent=m.reason==='remove'?'线路已删除':'已保存，当前使用 '+$('route').title }
  } else if(m.action==='tested' && token===m.token) {
    cancelProbe()
    $('feedback').textContent=m.text
  } else if(m.action==='settingsError') {
    cancelProbe()
    renderChannels()
    $(panel.open?'feedback':'notice').textContent=m.text
  }
}
$('settings').onclick=()=>{edit(current);panel.showModal()}
$('dismiss').onclick=()=>panel.close()
panel.onclose=()=>{cancelProbe();$('secret').value=''}
$('route').onchange=()=>switchTo(channels()[$('route').selectedIndex])
$('profile').onchange=()=>edit($('profile').value)
$('add').onclick=()=>{edit('new');$('label').focus()}
$('config').oninput=e=>{
  if(e.target===$('profile')) return
  cancelProbe()
  $('probe').disabled=true
  $('feedback').textContent='保存并使用后可测试连接。'
}
$('probe').onclick=()=>{
  if(testing){ cancelProbe(); $('feedback').textContent='已取消'; return }
  testing=true
  $('probe').textContent='停止测试'
  $('feedback').textContent='正在测试…'
  send('probe',{route:$('profile').value,token:++token})
}
$('remove').onclick=()=>{
  if($('remove').textContent==='删除线路'){ $('remove').textContent='确认删除';return }
  send('remove',{route:$('profile').value})
}
$('config').onsubmit=e=>{
  e.preventDefault()
  cancelProbe()
  send('save',{route:$('profile').value,name:$('label').value,kind:$('kind').value,url:$('url').value,
    model:$('model').value,key:$('secret').value,forget:$('forget').checked,stream:$('stream').checked})
}

function show(text, kind = '') {
  output.className = kind
  output.textContent = text
  output.scrollTop = 0
  result = kind ? '' : text
  $('copy').disabled = !result
  $('copy').textContent = '复制结果'
}
function stop() {
  if (active) send('stop', {id:active})
  active = 0
  clearInterval(timer)
  for(const b of $('channels').children) b.disabled=false
  source.readOnly = false
  $('settings').disabled = $('route').disabled = false
  $('status').textContent = ''
  go.textContent = '解释　⌘ ↵'
}
function reset() {
  stop()
  notice()
  const n = source.value.length
  $('count').textContent = n.toLocaleString() + ' / 24,000'
  $('count').className = n > max ? 'error' : ''
  go.disabled = !source.value.trim() || n > max
  $('clear').disabled = !n
  show(n > max ? '原文太长，请分段解释。' : n ? '检查原文后，点击解释或按 ⌘ ↵。' : '解释会显示在这里，方便和原文逐句对照。','empty')
}
function choose(i) {
  if (mode !== i) reset()
  mode = i
  $('title').textContent = ['人话','一句话','接下来做什么','需要你决定的事','证据与疑点','回复草稿'][i]
  Array.from($('modes').children).forEach((b,j) => b.setAttribute('aria-pressed',j===mode))
}
modes.forEach((name,i) => {
  const b = document.createElement('button')
  b.textContent = name
  b.title = '⌘ '+(i+1)
  b.onclick = () => choose(i)
  $('modes').append(b)
})
function insert(text) {
  lastQuick = null
  source.value = text
  source.scrollTop = 0
  reset()
}
let lastQuick = null
window.receive = m => {
  if (m.action === 'quick') {
    if (active || document.querySelector('dialog[open]') || (source.value && source.value !== lastQuick && source.value !== m.text)) {
      $('notice').textContent = '请先完成当前操作或清空原文，再重新划词。'
      return
    }
    choose(0)
    insert(m.text)
    lastQuick = m.text
    go.click()
    return
  }
  if (['routes','tested','settingsError'].includes(m.action)) return settingsMessage(m)
  if (m.action === 'insert') {
    if(panel.open) panel.close()
    if ($('replace').open) { $('notice').textContent = '请先处理当前替换请求，然后重新选取。'; return }
    if ($('guide').open) $('guide').close()
    if (source.value && source.value !== m.text) {
      pending = m.text
      $('replace').showModal()
    } else if (!source.value) insert(m.text)
  } else if (m.action === 'notice') $('notice').textContent = m.text
  else if (m.action === 'keys') $('keys').textContent = m.text
  else if (m.action === 'clear') {
    document.querySelectorAll('dialog[open]').forEach(d => d.close())
    pending = null
    lastQuick = null
    source.value = ''
    $('reader').selectedIndex = 0
    choose(0)
    reset()
    source.scrollTop = 0
  } else if (m.id && active === m.id) {
    if (m.action === 'progress') { show(m.text,'empty'); return }
    if (m.action === 'partial') {
      if (!first) first = elapsed()
      output.className = ''
      output.textContent = m.text
      return
    }
    active = 0
    stop()
    show(m.text,m.action === 'done' ? '' : 'error')
    $('status').textContent = m.action === 'done' ? (first ? '首字 '+first+' · ' : '')+'共 '+elapsed() : '可重新解释'
  }
}
$('replace').onsubmit = e => {
  e.preventDefault()
  if (e.submitter?.value === 'yes' && pending !== null) insert(pending)
  pending = null
  $('replace').close()
}
$('replace').oncancel = () => { pending = null }
source.oninput = () => { lastQuick = null; reset() }
$('reader').onchange = reset
$('paste').onclick = () => send('paste')
$('clear').onclick = () => { insert(''); source.focus() }
$('example').onclick = () => window.receive({action:'insert',text:'修复已合入，CI 7/7 通过，预发压测超时率从 4% 降到 1%，但 P95 从 2.1 秒升至 6.8 秒。灰度窗口待定，请确认是否跳过灰度直接全量。'})
$('copy').onclick = () => { if (result) send('copy',{text:result}) }
$('access').onclick = () => send('access')
$('help').onclick = () => $('guide').showModal()
$('close').onclick = () => $('guide').close()
go.onclick = () => {
  if (active) { reset(); $('status').textContent = '已停止'; return }
  if (go.disabled) return
  active = ++serial
  for(const b of $('channels').children) b.disabled=true
  source.readOnly = true
  $('settings').disabled = $('route').disabled = true
  started = performance.now()
  first = ''
  go.textContent = '停止'
  show('正在连接所选线路…','empty')
  $('status').textContent = '等待响应'
  timer = setInterval(() => $('status').textContent = (first?'生成中 · ':'已等待 ')+elapsed(),1000)
  send('run',{id:active,route:current,model:currentRoute().model,text:source.value,mode,reader:$('reader').selectedIndex})
}
document.addEventListener('keydown', e => {
  if (document.querySelector('dialog[open]')) return
  if (e.key === 'Escape' && active) go.click()
  if (!e.metaKey || e.repeat) return
  if (e.altKey && /^Digit[1-9]$/.test(e.code)) switchTo(channels()[Number(e.code.slice(-1))-1])
  else if (/^[1-6]$/.test(e.key)) choose(Number(e.key)-1)
  else if (e.key === 'Enter' && !active) go.click()
  else if (e.key === '/') $('help').click()
  else return
  e.preventDefault()
})
renderChannels()
choose(0)
reset()
send('ready')
