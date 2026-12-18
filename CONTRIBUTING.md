# 参与维护

遇到问题请在 [Issues](https://github.com/BingGuanqi/speak-human/issues) 提供客户端、版本、安装方式、最短复现步骤、预期与实际结果。解释不准确时请附脱敏原文，并标出被漏掉或误判的事实。请勿提交完整会话、访问凭据、内部地址或个人信息。

## 修改和验证

规则只改 `skills/speak-human/SKILL.md`。修改前先在 [场景测试](evals.md) 中找相似问题或加一个最小反例。用同一段话复测，检查证据、责任人、时间和授权范围是否准确。

使用 Node.js 22+、npm、zip、unzip 和 tar。在仓库根目录执行以下命令。

```sh
node plugins/build.mjs --portable --sync
node tests/packages.mjs
git diff
```

将两个 marketplace 清单和 plugins/speak-human 的生成结果一起提交。CI 会在每次推送和 PR 中检查它们是否与源文件一致。CI 不调用模型。

## 发布检查

1. 更新 plugins/build.mjs 中的版本和 CHANGELOG.md，重新同步清单。在干净的检出目录执行 `node plugins/build.mjs`、`node tests/packages.mjs` 和 `node tests/plugins.mjs`。宿主依赖见[插件说明](plugins/README.md)。
2. 修改 Mac 版时在 macOS 上运行 `bash tests/run.sh`。该命令会重建 App，请使用独立目录。
3. 核对版本标签和提交，向 GitHub Release 上传 build/plugins/SHA256SUMS 及其中列出的文件。下载后在相同目录运行 `shasum -a 256 -c SHA256SUMS`。用空白配置验证 README 安装命令。
