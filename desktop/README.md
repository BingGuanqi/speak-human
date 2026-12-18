# Speak Human 桌面版

在 macOS 上解释当前选区或剪贴板里的文字。左侧可以编辑原文，右侧显示解释。窗口缩窄后改为上下对照。

## 打开应用

从仓库根目录执行以下命令。开发环境需要 macOS 14 或更高版本、Xcode Command Line Tools。内置通道使用相应 CLI 的本机登录，使用自定义线路无需安装 CLI。实测环境为 Apple 芯片、macOS 15、Swift 5.10、Codex CLI 0.177.4。已构建的应用可直接双击打开。

```sh
./build.command
open "build/Speak Human.app"
```

点击「试试示例」，选择解释方式和读者，按 ⌘ ↵。第一次可以用「帮我决策」看看是否应跳过灰度。也可先粘贴自己的原文。每次单独解释，切换方式或修改原文会清除旧结果。要保留结果请先复制。

| 操作 | 用法 |
|---|---|
| Codex 划词 | 拖选或双击文字后，点击鼠标旁的「说人话」直接用当前线路解释。需要辅助功能权限。可在菜单栏气泡中关闭「Codex 划词按钮」。 |
| ⌥ ⇧ V | 在任何应用复制文字后按下，送入预览。无需辅助功能权限。 |
| ⌥ ⇧ S | 在其他应用划词后按下。需要在系统设置的「隐私与安全性 → 辅助功能」中允许 Speak Human。部分自绘编辑器和网页拿不到选区，可改用复制。 |
| macOS 服务 | 选择文字后，打开当前应用的「服务 → 用 Speak Human 解释」。若没有此项，可在系统设置的键盘快捷键里查看服务。 |
| ⌘ 1 至 ⌘ 6 | 说人话、一句话、提取待办、帮我决策、检查证据、帮我回复。 |
| ⌘ ↵ / Esc | 开始解释 / 停止等待。停止本机进程不保证撤回已发送的请求。 |
| ⌘ W / ⌘ Q | 关闭并清空当前窗口 / 退出应用并释放全局快捷键。 |

关窗后可以从菜单栏的对话气泡重新打开。若快捷键注册失败，窗口底部会标注不可用。当前版本未设置开机启动。

## 模型与线路

在右上角「模型与线路」选择已保存的线路。在「模型 ID 列表」填入一个或多个 ID，用中英文逗号分隔，如 Claude Code 的 `sonnet, opus`。保存后，每个模型都会出现在主窗口的「快速切换」栏。可点击、横向滚动，或用 ⌘ ⌥ 1 至 9 切换前九个通道。右上角下拉框也能选择所有组合。每条线路记住上次选中的模型，旧配置会保留。换线路会保留原文、清空上一条解释。解释过程中先点停止再换线路。

- **Codex** 默认仅使用 HTTPS，沿用 CLI 登录，不改全局配置。可以填写账号可用的模型 ID，留空使用默认模型。如遇兼容问题，切回「自动协商（原版）」。
- **Claude Code** 默认使用订阅登录，忽略用户设置里的 API 网关，未登录时可在终端运行 `claude` 后输入 `/login`。如需沿用本机网关，显式切到「沿用 Claude Code 本机用户配置」，此时实际计费以该配置为准。调用时禁用内置工具、MCP 和会话持久化。
- **AGY** 使用 [Antigravity CLI 的非交互模式](https://antigravity.google/docs/cli/headless/)，通过标准输入传递内容。需要支持 stream-json 和沙箱的 agy，可运行 `agy models` 查模型。优先查找 ~/.local/bin、Homebrew 和 /usr/local/bin，也支持 `~/Library/Application Support/Speak Human/bin/agy` 和构建时检测到的路径。使用计划模式和终端沙箱，不自动批准工具；CLI 可能留存会话。账号和地区可用性由服务决定。
- **自定义接口** 点击「新建线路」，选择 OpenAI 兼容的 Chat Completions 或 Responses，填写名称、接口地址、模型 ID 和可选的 Bearer 密钥。基础地址应包含服务商规定的版本前缀，应用补上 `/chat/completions` 或 `/responses`。也可直接填完整接口地址。远程只接受 HTTPS，本机可用 `http://127.0.0.1:11434/v1` 这样的地址。无需认证的服务留空密钥。服务不支持 SSE 时取消「流式输出」。
- **验证** 点击「保存并使用」，再点「测试连接」。测试向已保存的模型提交固定短句，不带窗口原文，可能产生费用。连接成功表示取得非空回答。解释时首字耗时从点击开始计算，Codex CLI 一般在整段回答生成后才交给应用，直连接口可逐段显示。
- **隐私** 每次只向当前选择的线路提交，不自动切换到其他服务。自定义线路直接通过系统 URLSession 请求，拒绝重定向。密钥存入 macOS 钥匙串，设置页不回显。修改已存密钥的线路地址时，须重新输入密钥或勾选删除。名称、模型、接口地址和上次选择保存在本机偏好设置中，勿将密钥写入这些字段。

## Chrome 划词

桌面端可独立使用。需要浏览器入口时再做下面两步。

1. 双击仓库里的 `安装浏览器连接.command`，需要 Node.js。它会给当前用户的 Chrome 写入一个 Native Messaging 主机清单，只允许此扩展的固定 ID。遇到不同的已有配置会停止。
2. 打开 `chrome://extensions`，启用开发者模式，点击「加载已解压的扩展程序」，选择仓库里的 `extension` 文件夹。

在普通网页选中文字，右键「用 Speak Human 解释」。也可以点击扩展图标或按 ⌥ ⇧ H。快捷键冲突可在 `chrome://extensions/shortcuts` 调整。图标出现感叹号时，悬停查看原因。浏览器内置页面可能不允许读取，跨框架选区优先用右键。

安装脚本指向当前仓库的 `build/Speak Human.app`。移动仓库后要重新连接。卸载时从 Chrome 移除扩展，核实下列文件的 path 仍指向本应用后移除该文件即可。

```text
~/Library/Application Support/Google/Chrome/NativeMessagingHosts/app.speakhuman.bridge.json
```

## 数据与运行边界

- 不轮询剪贴板，不监听网页内容，不开放本地 HTTP 端口。浏览器通过 Native Messaging 和本机消息端口传递选区。快捷键、服务和浏览器输入只填入预览。Codex 浮动按钮根据鼠标手势出现，拖动非文字也可能触发。点击按钮才会读取并发送选区。若辅助功能拿不到文字，会尝试向 Codex 发送复制命令，可能替换剪贴板内容。一次最多 24,000 个 UTF-16 代码单元，超出时请分段。
- 点击「说人话」浮动按钮、点击解释或按 ⌘ ↵ 后，桌面应用将技能正文、读者、解释方式和当前原文发送给选中的模型服务。请先删除敏感内容。模型服务会收到输入并可能消耗额度。桌面版没有离线模型和自动脱敏保证。
- 应用不建历史库。Codex 线路每次在独立临时目录调用 `codex exec --ephemeral --ignore-user-config`，使用只读沙箱，关闭 shell、应用连接、内置浏览器和网络搜索。仍使用 Codex 的登录信息。CLI 和模型服务自身的数据处理不受应用控制。
- 连接超时时 CLI 可能自动重试。窗口显示已等待时间，解释请求最长 5 分钟，自定义接口空闲超时为 90 秒，连接测试最多 60 秒。失败时先在终端确认 `codex login status`。构建会记录本机 CLI 路径并复制当前技能，切换 Node 版本、升级 CLI 或修改技能后请退出应用再重新构建。
- 本地采用临时签名，未做开发者公证。重新构建后，macOS 可能要求重新允许辅助功能。

## 验证

在仓库根目录运行。UI 和扩展测试需要 Node.js、Playwright 和带扩展支持的完整 Chromium。可以用 CHROME_BIN 指向已有的 Chrome for Testing 可执行文件。

```sh
npm install --no-save --package-lock=false playwright@1.66.0
npx playwright install chromium
./tests/run.sh
```

常规测试使用模拟模型进程、回环 HTTP 服务和临时浏览器配置。可在测试后运行 `node tests/fixture.cjs --test-keychain` 验证随机测试项的写入、读取和删除。加 `--live` 会额外发一条固定的合成材料给实际模型，从独立粘贴板调用服务处理函数，检查窗口显示与模型结果一致，并尝试写出 `build/live.png`。单独验证模型调用可执行以下命令，也会消耗模型额度。

```sh
swiftc desktop/Routes.swift desktop/Direct.swift desktop/Engine.swift tests/Live.swift -o build/live
build/live "$(bash desktop/cli.sh)"
```
