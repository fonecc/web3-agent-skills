# Web3 Agent Skills

本仓库采用 Agent Skills 开放规范。每个技能的入口为 `skills/<skill-name>/SKILL.md`。目录名与 frontmatter 中的 `name` 必须完全一致，长度为 1–64 字符，仅使用小写英文字母、数字和分隔各段的单个连字符。

## 渐进式披露

1. Frontmatter 用于发现技能。将 `name` 和 `description` 写为顶层 YAML 字符串。`description` 使用 50–1024 字符，先写技能执行的操作和产出，再给出具体触发条件。优先采用 `Use when …` 或 `当……时使用`。描述校验采用中英文措辞规则，评审时确认描述中的操作和触发场景足够具体。
2. `SKILL.md` 正文用于执行技能。正文最多 400 行，保留执行所需的输入、关键步骤、决策条件和验收标准。把仅在特定步骤需要的细节放到链接目标中，并写明什么时候打开。
3. `references/` 存放需按场景读取的规范、背景和详细说明。`assets/` 存放模板和其他可复用素材。从入口以实际相对路径直接链接到所需文件，避免多级跳转。

增删或重命名技能时，同步更新 `.claude-plugin/plugin.json` 的 `skills` 列表。`.claude-plugin/marketplace.json` 指向根插件。

## 提交前校验

在仓库根目录使用 Node.js 24 运行下列命令。校验器只使用 Node.js 内置模块。`PASS` 摘要和退出码 `0` 表示通过。

```sh
node scripts/validate-skills.mjs
```

Step 1 仅建立目录骨架，校验器预期报告三个目录缺少 `SKILL.md`。填入技能内容后，在提交前修复全部校验错误。

## 发布前替换占位符

将 `.claude-plugin/plugin.json` 的 `author.name` 和 `.claude-plugin/marketplace.json` 的 `owner.name` 中的 `<GITHUB_USERNAME>` 替换为实际的 GitHub 用户名或组织名。将 `LICENSE` 中的占位符替换为实际版权持有人。发布后，安装命令中的 `<GITHUB_USERNAME>` 使用同一个 GitHub 仓库所有者。

```text
npx skills add <GITHUB_USERNAME>/web3-agent-skills
```
