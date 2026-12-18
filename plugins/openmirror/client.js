window.__ModuleLoader__.load({
  id: 'user.speak-human',
  factory(require) {
    const h = require('react').createElement
    const inject = ['slots']
    function Card({item}) {
      const text = item.status === 'failed' ? '规则加载失败' : item.status === 'completed' ? '已加载解读规则' : '正在加载解读规则'
      return h('div',{className:'rounded-lg border border-border bg-card px-3 py-2 text-sm text-foreground'},'说人话 · '+text)
    }
    function apply(ctx) {
      ctx.slots.inject('thread.timeline.tool',()=>ctx.slots.register({name:'thread.timeline.tool',key:'speak_human_guide'},Card))
    }
    return {inject,apply}
  }
})
