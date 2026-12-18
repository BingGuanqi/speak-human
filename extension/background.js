'use strict'
chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({id:'explain',title:'用 Speak Human 解释',contexts:['selection']})
})

function status(tabId, text, problem = false) {
  return Promise.all([
    chrome.action.setBadgeBackgroundColor({tabId,color:problem?'#b2412e':'#206850'}),
    chrome.action.setBadgeText({tabId,text:problem?'!':'✓'}),
    chrome.action.setTitle({tabId,title:text})
  ])
}

async function preview(tabId, text) {
  if (!text?.trim()) return status(tabId,'请先在普通网页中选中文字，再点击图标。',true)
  if (text.length > 24000) return status(tabId,'超过 24,000 个字符，请分段选取。',true)
  try {
    const result = await chrome.runtime.sendNativeMessage('app.speakhuman.bridge',{text})
    if (!result?.ok) throw Error()
  } catch {
    return status(tabId,'未连接桌面应用，请运行安装浏览器连接.command 后重试。',true)
  }
  return status(tabId,'已发送到桌面，请检查原文后点击解释。')
}

chrome.contextMenus.onClicked.addListener((info,tab) => {
  if (info.menuItemId === 'explain' && tab?.id) preview(tab.id, info.selectionText)
})

chrome.action.onClicked.addListener(async tab => {
  try {
    const [result] = await chrome.scripting.executeScript({
      target:{tabId:tab.id},
      func:() => {
        const el = document.activeElement
        if (el instanceof HTMLTextAreaElement || el instanceof HTMLInputElement) {
          if (el.type === 'password' || el.selectionStart == null) return ''
          return el.value.slice(el.selectionStart,el.selectionEnd)
        }
        return window.getSelection()?.toString() || ''
      }
    })
    await preview(tab.id,result?.result)
  } catch {
    await status(tab.id,'当前页面不允许读取选区，请复制后用 ⌥ ⇧ V。',true)
  }
})
