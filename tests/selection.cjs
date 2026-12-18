const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const {chromium}=require('playwright')
;(async()=>{
  const browser = await chromium.launch({executablePath:process.env.CHROME_BIN})
  try {
    const page=await browser.newPage()
    const callbacks={},messages=[]
    const on = key=>({addListener(fn){ callbacks[key]=fn }})
    const chrome={
      action:{onClicked:on('click'),setBadgeBackgroundColor(){},setTitle(){},setBadgeText({text}){callbacks.badge=text}},
      contextMenus:{onClicked:on('menu'),create(){}},
      runtime:{onInstalled:on('install'),async sendNativeMessage(host,{text}){messages.push(text);return {ok:true}}},
      scripting:{async executeScript({func}){return [{result:await page.evaluate(func)}]}}
    }
    vm.runInNewContext(fs.readFileSync('extension/background.js','utf8'),{chrome})
    await page.setContent('<p>页面选区</p><textarea>一二三四</textarea><input type="password" value="dummy">')
    await page.evaluate(()=>window.getSelection().selectAllChildren(document.querySelector('p')))
    await callbacks.click({id:1})
    await page.locator('textarea').evaluate(el=>{el.focus();el.setSelectionRange(1,3)})
    await callbacks.click({id:1})
    await page.locator('input').evaluate(el=>{el.focus();el.select()})
    await callbacks.click({id:1})
    assert.equal(callbacks.badge,'!')
    callbacks.menu({menuItemId:'explain',selectionText:'右键选区'},{id:1})
    assert.deepEqual(messages,['页面选区','二三','右键选区'])
    chrome.runtime.sendNativeMessage=async()=>{throw Error('offline')}
    await page.locator('textarea').evaluate(el=>{el.focus();el.select()})
    await callbacks.click({id:1})
    assert.equal(callbacks.badge,'!')
    console.log('PASS selection handler in browser DOM, textarea, password exclusion, context menu and offline badge')
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
