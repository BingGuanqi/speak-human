#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bridge="$PWD/build/Speak Human.app/Contents/MacOS/Bridge"
if [[ ! -x "$bridge" ]]; then bash build.command; fi
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
node - "$bridge" <<'JS'
const fs = require('node:fs'), path = require('node:path')
const key = require('./extension/manifest.json').key
const id = require('node:crypto').createHash('sha256').update(Buffer.from(key,'base64')).digest('hex').slice(0,32).replace(/./g,c=>String.fromCharCode(97+parseInt(c,16)))
const folder = path.join(require('node:os').homedir(),'Library/Application Support/Google/Chrome/NativeMessagingHosts')
const name = 'app.speakhuman.bridge'
const file = path.join(folder,name+'.json')
const config = {name,description:'Speak Human selection bridge',type:'stdio',path:process.argv[2],allowed_origins:['chrome-extension://'+id+'/']}
fs.mkdirSync(folder,{recursive:true})
if(fs.existsSync(file)){
  if(fs.readFileSync(file,'utf8')!==JSON.stringify(config)) throw Error('存在不同的连接配置，请先核对 '+file)
} else fs.writeFileSync(file,JSON.stringify(config),{flag:'wx',mode:0o600})
console.log('已连接本机 Chrome。请打开 chrome://extensions，启用开发者模式，加载已解压的扩展程序，选择 '+path.resolve('extension'))
JS
