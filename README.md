# Speak Human · 说人话

看完 Agent 的长回复，知道出了什么事、证据够不够、下一步轮到谁。

> **对方发来**<br>
> 服务端 access log 显示 HTTP 200，故判定客户端渲染异常。请提供同一 request_id 的客户端最后三帧。

> **我需要做什么？**<br>
> 找到这次请求的编号，把客户端收到的最后三条数据发给对方。<br>
> 对方怀疑客户端显示出了问题。服务端记录了 200，只能说明它返回了成功状态，无法证明消息完整到达客户端。先对一下两边最后收到和发出的内容，再判断问题出在哪。

## 快速安装

Skill 和插件任选一种即可。两者都使用当前会话的模型，无需启动 Mac App。

| 使用环境 | 安装方式 | 新会话中试一句 |
|---|---|---|
| 支持 Agent Skills 的客户端 | [下载 Skill](https://github.com/BingGuanqi/speak-human/releases/latest/download/speak-human-skill.zip)，解压后将整个 `speak-human` 文件夹放进客户端的 skills 目录，例如 `~/.agents/skills/` 或 `~/.claude/skills/` | 说人话，上面要我做什么？ |
| Codex | 复制下方两行命令 | `$speak-human:speak-human 哪些结论有证据？` |
| Claude Code | 复制下方两行命令 | `/speak-human:speak-human 帮我回一句` |
| DSH | [下载 tgz](https://github.com/BingGuanqi/speak-human/releases/download/v0.3.0/dsh-speak-human-0.3.0.tgz)，在下载目录执行下方命令 | Web 中输入 `/speak-human` |
| Open Mirror | [下载插件](https://github.com/BingGuanqi/speak-human/releases/latest/download/speak-human.ommplugin)，设置 → 个人 → 插件 → 我的插件 → 从文件安装，启用 | 说人话，这里要我拍板什么？ |

**Codex**

```sh
codex plugin marketplace add https://github.com/BingGuanqi/speak-human.git
codex plugin add speak-human@bingguanqi-speak-human
```

**Claude Code**

```sh
claude plugin marketplace add https://github.com/BingGuanqi/speak-human.git
claude plugin install speak-human@bingguanqi-speak-human
```

如果 HTTPS 克隆超时，且已配置 GitHub SSH 密钥，可把上面第一条命令中的仓库地址换成 `git@github.com:BingGuanqi/speak-human.git`。第二条命令保持不变。

**DSH**（需要 pnpm，ACP 用户把 web 换成 acp）

```sh
dsh plugin --profile web add ./dsh-speak-human-0.3.0.tgz --ignore-scripts
```

也可以下载[整套插件](https://github.com/BingGuanqi/speak-human/releases/latest/download/speak-human-plugins.zip)，解压到固定目录，Mac 上双击「安装插件.command」选择客户端。查看[权限、六种用法和卸载说明](plugins/README.md)或[全部版本和校验文件](https://github.com/BingGuanqi/speak-human/releases)。

## 在 Mac 上用

打开 `build/Speak Human.app`，复制一段文字后按 **⌥ ⇧ V**。检查原文，按 **⌘ ↵** 开始解释。也支持 **⌥ ⇧ S** 直接划词、macOS 服务和 Chrome 右键菜单。

首次从源码运行先执行 `./build.command`。右上角「模型与线路」可配置 Codex、Claude Code、AGY 和自定义 OpenAI 兼容接口，多个模型用逗号分隔，主窗口按 ⌘ ⌥ 1 至 9 快速切换，提交前请去掉敏感内容。[查看桌面版与浏览器插件说明](desktop/README.md)

## 在项目里试用

在此目录打开新的 Codex 会话，复制下面这段试试。仓库里的 `.agents/skills` 和 `.claude/skills` 都指向同一份 [Skill](skills/speak-human/SKILL.md)。在 Claude Code 中使用 `/speak-human`。

```text
$speak-human 给产品讲讲，为什么要我选？
离线编辑冲突当前采用 LWW，可改为弹窗让用户手动 merge。请确认。
```

预期能看出这里要权衡的是用户少点一次按钮，还是降低别人修改被静默覆盖的风险。

已有对话可以直接追问，不用重新复制长回复。

- `$speak-human 上面这段什么意思？一句话。`
- `$speak-human 对方要我交什么？哪些只是他的猜测？`
- `$speak-human 哪些结论有测试支持？`
- `$speak-human 帮我写一句回给同事的话，先别发。`

## 在其他项目里用

在仓库根目录执行以下命令，给当前用户的 Codex 添加链接。已存在同名文件或链接时会跳过。链接依赖这个仓库的位置。

```sh
target="$HOME/.agents/skills/speak-human"
mkdir -p "$HOME/.agents/skills"
if [ ! -e "$target" ] && [ ! -L "$target" ]; then
  ln -s "$PWD/skills/speak-human" "$target"
fi
```

重新打开会话。要移除本仓库创建的链接，在仓库根目录运行 `[ "$(readlink "$target")" = "$PWD/skills/speak-human" ] && unlink "$target"`，其中 target 与上面相同。

## 边界

由当前会话的模型解释消息，无需另配 API。模型会看到你提供的内容，请先去掉密钥和不适合共享的日志。原文仍在对话中，需要转交给另一个 Agent 时可以回看。解释不会自动检查代码、重跑测试或给同事发消息。

修改提示词后可用[场景测试](evals.md)复查。重点检查有没有改变原意，尤其是事实、推测、承诺和责任归属。

## 维护

[更新记录](CHANGELOG.md) · [开发和发布检查](CONTRIBUTING.md) · [反馈问题](https://github.com/BingGuanqi/speak-human/issues)
