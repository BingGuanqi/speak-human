# Speak Human 宿主插件

插件在当前会话中工作，使用宿主选择的模型。无需启动桌面版，不读取桌面版的密钥、线路或剪贴板。建议先在同一个会话里选一句技术回复试用。需要带出私有日志时先脱敏。

## 安装和使用

[从 GitHub 直接安装](../README.md#快速安装)，或下载[整套插件](https://github.com/BingGuanqi/speak-human/releases/latest/download/speak-human-plugins.zip)，解压后双击 安装插件.command，选择一个宿主。Codex 和 Claude Code 注册本地插件源并安装到当前用户，DSH 只改所选 Profile。Open Mirror 选项会定位文件，安装和权限确认由客户端完成。请保留整个解压目录，避免本地插件源和 DSH 文件依赖失效。

| 宿主 | 安装后怎么用 |
|---|---|
| Codex | 新会话从技能列表选 Speak Human，或输入 `$speak-human:speak-human 上面这段要我决定什么？` |
| DSH Web | 重开 Web 后从斜杠菜单选 `/speak-human`，接着输入问题。 |
| DSH ACP | 重新连接对应 Profile，在新会话中输入「使用 speak-human 技能，帮我区分证据和推测」。前端是否有斜杠菜单取决于客户端。 |
| Open Mirror | 设置 → 个人 → 插件 → 我的插件 → 从文件安装，选择 [speak-human.ommplugin](https://github.com/BingGuanqi/speak-human/releases/latest/download/speak-human.ommplugin) 并启用。新建支持 Agent 工具的对话，输入「说人话，上面这段需要我做什么？」。 |
| Claude Code | 启动新会话，在斜杠菜单搜索 speak-human，或输入「用 speak-human 技能帮我回一句」。 |

在 Open Mirror 里使用 DSH 模型时，可以只装 DSH ACP 版本。Open Mirror 插件独立提供 `speak_human_guide` 工具，若模型没有主动触发，可点名调用该工具。它向新会话注册一条触发说明，需要 `kernel.agent-instructions` 权限。工具只接收模式，不请求线程读写或拦截发送权限。会话卡片显示规则加载状态，最终答案由当前模型生成。宿主对工具和指令的支持可能因 Provider 不同而变化。

## 六个用法

| 模式 | 试用提问 |
|---|---|
| 通俗解释 | 说人话，给产品讲讲这是什么问题。 |
| 一句话 | 说人话，一句话告诉我现在到哪了。 |
| 提取待办 | 说人话，对方要我交付什么？ |
| 帮我决策 | 说人话，这里要我拍板什么？两种选项各有什么代价？ |
| 检查证据 | 说人话，哪些验证过了？哪些只是猜测？ |
| 帮我回复 | 说人话，帮我回一句，别替我承诺。 |

## 本地构建与复测

从项目根目录执行。需要 Node.js、npm、zip、unzip、Codex、Claude Code、Open Mirror CLI、DSH 及其对应 pnpm。构建会重新生成 build/plugins 下的插件目录，请修改 plugins 源码或 skills/speak-human/SKILL.md。

```sh
node plugins/build.mjs
node tests/plugins.mjs
```

Codex 和 Claude Code 的 ZIP 是独立插件包，不包含本地 marketplace。命令行安装请使用整套构建目录中的安装脚本。DSH 安装包是 npm tgz，Open Mirror 使用 ommplugin。脚本也接受单个参数 codex、web、acp、tui、headless、openmirror 或 claude。未在本机日常 Profile 自动安装，不上架公共市场。

确认需要卸载时，Codex、Claude Code 用各自插件管理页移除 speak-human。DSH 使用 `dsh plugin --profile web remove dsh-speak-human`，将 web 替换为安装时所选的 Profile，并沿用对应的 pnpm。Open Mirror 在「我的插件」中停用或卸载。
