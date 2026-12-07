# web3-agent-skills

[English](README.md)

**面向 Solidity、Solana Anchor 和 Foundry 的 Agent Skills。**

[![Claude Code、Cursor、Codex、Antigravity、Agent Skills Standard、MIT License](assets/compatibility.svg)](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

为 AI 编码 Agent 提供经过样例验证的 Web3 智能合约审计、EVM 到 Solana Anchor 迁移和 Foundry 测试技能。

## 快速安装

从项目根目录运行。[skills.sh CLI](https://skills.sh/) 会检测本机 Agent，并让你选择安装目标。

```sh
npx skills add fonecc/web3-agent-skills
```

<details>
<summary>Claude Code 插件市场</summary>

在 Claude Code 中运行这两条命令。[插件市场文档](https://code.claude.com/docs/en/plugins/create-marketplace)

```text
/plugin marketplace add fonecc/web3-agent-skills
/plugin install web3-agent-skills@web3-agent-skills
```

</details>

<details>
<summary>只安装一个技能</summary>

```sh
npx skills add fonecc/web3-agent-skills --skill solidity-security-guard
```

</details>

<details>
<summary>手动复制</summary>

将本仓库克隆到目标项目旁边，再从目标项目根目录执行。仅供 Claude Code 使用时，将目标目录设为 `.claude/skills`。

```sh
destination=.agents/skills
mkdir -p "$destination"
cp -R ../web3-agent-skills/skills/. "$destination"/
```

</details>

## 技能总览

| 技能 | 适用场景 | 核心护栏 | 触发示例 |
| --- | --- | --- | --- |
| [solidity-security-guard](skills/solidity-security-guard/SKILL.md) | 审计或重构 ERC20、Permit、AMM、闪电贷及代理合约 | 按实际到账记账，核对预言机和滑点，验证 Cancun 兼容性、UUPS 授权及存储布局 | “审计这个支持 Permit 的金库，核对 Cancun 重入锁和资产记账。” |
| [evm-to-anchor-migrator](skills/evm-to-anchor-migrator/SKILL.md) | 将 EVM 合约迁移到 Anchor，或审查已有 Anchor Rust 代码 | 账户架构矩阵、Canonical PDA、签名者与 Owner 约束、CPI 后重读和 Token-2022 策略 | “把这个 Solidity 托管合约迁到 Anchor，列出账户、Seeds 和 CPI 权限。” |
| [foundry-test-patterns](skills/foundry-test-patterns/SKILL.md) | 编写单测、Fuzz、Invariant 和 Fork 测试 | 精确匹配 revert 数据、事件字段与发射方，约束 Fuzz 输入，验证 Handler 可达性并固定 Fork 区块 | “为这个金库补精确 revert 断言和有状态偿付能力不变量。” |

## 为什么有效

每个内置示例做了一组只读对照评审。两组使用相同源码和下方提示词的英文版。安全审查示例提供的是已加固实现，评审针对现有防护及仍需补齐的发布证据。

| 示例 | 无技能 | 加载技能 |
| --- | --- | --- |
| [MiniVaultSwap](examples/solidity-audit-demo/EXPECTED_FINDINGS.md) | 识别 Permit 回退、精确到账、报价边界和共用的瞬态锁，并指出储备资金生命周期需要确认。 | 将 Permit 抢跑拒绝服务、现货定价、转账扣费和 EIP-1153 锁逐项对应到检查，补充同一交易内锁重置、付款方扣费及托管资产与用户债权的核对。 |
| [EVM → Anchor Escrow](examples/anchor-migration-demo/EXPECTED_REVIEW.md) | 说明 PDA、金库、签名者、CPI 后重读和关闭行为。 | 先列账户矩阵，算出 153 字节状态账户和 165 字节旧版 SPL 金库，明确 `ctx.bumps.escrow` 签名、重复账户约束，以及 IDL、SBF 和计算单元验证。 |
| [Foundry Savings](examples/foundry-test-demo/README.md) | 指出裸 `expectRevert()` 和付款失败回滚测试缺口，识别强化版的有界 Fuzz、精确事件和偿付能力检查。 | 先给覆盖矩阵，细化精确回滚断言，并补充按 Actor 追踪 Ghost Variables、Handler 成功与跳过次数及超额余额检查。 |

本地 Foundry 验证中，基线的 2 项测试和强化版的 9 项测试均通过，其中 Invariant 执行了 1,024 次 Handler 调用。

## 渐进式披露

```mermaid
flowchart LR
    M["元数据 · 每个技能约 100 tokens"] -->|任务匹配| S["SKILL.md · 约 300 行"]
    S -->|按需打开| R["references/ 和 assets/"]
```

发现技能时读取名称和描述。任务匹配后才加载对应入口，再按需打开参考资料与模板。v1.0.0 的三个技能入口正文均为 258 行。[Agent Skills 规范](https://agentskills.io/specification)

## 试跑内置示例

从仓库根目录把提示词复制给 Agent。对照时用两个新会话，分别关闭和启用对应技能，再查看上方答案或测试对照。[18 条触发评估用例](evals/trigger-cases.json) 覆盖三个技能的触发预期。

**Solidity 审计**

```text
审查 examples/solidity-audit-demo/MiniVaultSwap.sol 的合约安全性。
列出关键控制、对应的代码证据和仍需完成的验证。
```

**Anchor 迁移**

```text
对照审查 examples/anchor-migration-demo/Escrow.sol 和 examples/anchor-migration-demo/escrow.rs。
说明账户设计、安全约束和发布前需要的验证证据。
```

**Foundry 测试**

```text
审查 examples/foundry-test-demo/SimpleSavings.sol、WeakBaseline.t.sol 和 HardenedSuite.t.sol。
比较两套测试，并指出最值得补充的测试。
```

## 路线图（v1.1+）

- `token-2022-security`：扩展准入策略、转账钩子和 CPI 账户校验。
- `erc4626-vault-auditor`：首次存款通胀防护、份额舍入和偿付能力检查。
- `mev-slippage-guard`：交易排序、报价有效性和结算边界。

欢迎 Star 关注发布进展，也欢迎提交含最小示例、明确触发用例和本地验证结果的 PR。[贡献指南](CONTRIBUTING.md) · [MIT 许可证](LICENSE)
