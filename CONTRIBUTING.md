# 贡献指南

1. 按 [AGENTS.md](AGENTS.md) 的渐进式披露规范新增或修改技能。将主流程写在 `SKILL.md`，将补充资料和模板放入对应技能目录。
2. 在 `examples/` 放置能帮助贡献者理解技能用法的示例，在 `evals/` 放置能检验预期行为的用例。使用公开或合成数据。
3. 用 Node.js 24 从仓库根目录运行校验命令，修复所有错误后提交。GitHub Actions 在 push 和 pull request 时运行同一条命令。

```sh
node scripts/validate-skills.mjs
```

在 pull request 中说明修改了哪些技能、哪些使用场景会受到影响，并给出本地验证结果。
