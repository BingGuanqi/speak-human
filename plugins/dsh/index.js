import {readFile} from 'node:fs/promises'
import {fileURLToPath} from 'node:url'

export const name = 'dsh-speak-human'
export const inject = ['skills']
const locator = new URL('./instructions.md', import.meta.url)
const info = {
  name: 'speak-human',
  description: '把技术回复讲成中文人话，解释决策、证据、待办，或起草回复。用户说“说人话”时使用。',
  invocation: {modelInvocable:true, userInvocable:true},
  provider:name, source:'bundled',
  resourceBase:{kind:'directory',path:fileURLToPath(new URL('./',import.meta.url))}
}
export function apply(ctx) {
  ctx.skills.registerProvider(() => ({
    name,
    list:async () => [{...info,rank:600,locator}],
    get:async () => ({...info,content:await readFile(locator,'utf8')})
  }))
}
