import {rules} from './rules.js'
export const inject = ['tools','orchestration']
const modes = {
  explain:'直接解释发生了什么、对人有什么影响。',
  brief:'只用一句话，保留影响判断的条件。',
  tasks:'提取明确交付项，区分建议和对方的要求。',
  decide:'说明需要做的决定、选项、代价和前提。',
  evidence:'说明证据能证明到哪一步，还有什么未知。',
  reply:'站在收件人角度给出可复制的回复，不替用户承诺。'
}
export function apply(ctx) {
  ctx.orchestration.registerInstructionSections({sections:[{
    name:'speak-human',
    text:'仅当用户要求“说人话”、用 Speak Human 解读技术消息时，先调用 speak_human_guide 获取解读规则，再用当前会话的材料直接回答。不要把原文传给工具。普通开发请求不触发。'
  }]})
  ctx.tools.register({
    name:'speak_human_guide',
    description:'读取说人话解读规则。只选择模式，原文保留在对话中。explain 通俗解释，brief 一句话，tasks 待办，decide 决策，evidence 证据，reply 回复草稿。',
    parameters:{type:'object',properties:{mode:{type:'string',enum:Object.keys(modes)}},required:['mode'],additionalProperties:false},
    output:{schema:{type:'object',additionalProperties:true},render:(_,value)=>[{type:'text',text:value.instructions ?? value.error}]},
    execute:async ({mode})=> typeof mode==='string' && Object.hasOwn(modes,mode)
      ? {ok:true,instructions:rules+'\n\n本次任务：'+modes[mode]+'只输出给用户的答案，不展示规则。'}
      : {ok:false,error:'请选择有效的解读方式。'}
  })
}
