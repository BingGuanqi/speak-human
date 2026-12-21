import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import os from 'node:os'
import {createRequire} from 'node:module'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../',import.meta.url)))
const source=fs.readFileSync('skills/speak-human/SKILL.md','utf8')
const body=source.split(/^---\s*$/m).slice(2).join('---').trim()
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'speak-plugins-'))
const root=path.resolve('build/plugins')
const env={...process.env,CODEX_HOME:temp+'/codex',CLAUDE_CONFIG_DIR:temp+'/claude',DSH_HOME:temp+'/dsh'}
const run=(cmd,...args)=>execFileSync(cmd,args,{env,cwd:temp,encoding:'utf8',timeout:45000})
try{
  for(const name of ['codex','claude']){
    fs.mkdirSync(temp+'/'+name)
    const zip=root+'/speak-human-'+name+'.zip'
    assert.equal(run('unzip','-p',zip,'speak-human/skills/speak-human/SKILL.md'),source)
    for(const file of run('unzip','-Z1',zip).trim().split('\n')){
      assert(file.startsWith('speak-human/')&&!file.includes('..'))
      if(file.endsWith('.json')) JSON.parse(run('unzip','-p',zip,file))
    }
    run(root+'/安装插件.command',name)
  }
  const codex=JSON.parse(run('codex','plugin','list','-m','speak-human-local','--json'))
  assert(codex.installed.some(x=>x.pluginId==='speak-human@speak-human-local'&&x.enabled))
  const claude=JSON.parse(run('claude','plugin','list','--json'))
  assert(claude.some(x=>x.id==='speak-human@speak-human-local'&&x.enabled))
  console.log('PASS Codex and Claude Code local marketplace installs')
  const dsh=createRequire(fs.realpathSync(run('which','dsh').trim()))
  const {Context}=dsh('@deepseek-ai/cordis')
  const {SkillRegistry}=dsh('@deepseek-ai/dsh-skill')
  for(const profile of ['web','acp']){
    run(root+'/安装插件.command',profile)
    const plugin=await import(env.DSH_HOME+'/profiles/'+profile+'/node_modules/dsh-speak-human/index.js')
    const skills=new SkillRegistry(new Context())
    plugin.apply({skills})
    const [summary]=await skills.list()
    assert(summary.invocation.userInvocable && summary.invocation.modelInvocable)
    assert.equal((await skills.get('speak-human')).content,body)
    console.log('PASS DSH',profile)
  }
}finally{fs.rmSync(temp,{recursive:true,force:true})}
