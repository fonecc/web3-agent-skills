# web3-agent-skills

[English](README.md)

让编程 Agent 帮你审计 Solidity 合约、审查 Solana Anchor 程序、把 EVM 合约迁移到 Anchor，或编写 Foundry 测试。

[![CI](https://img.shields.io/github/actions/workflow/status/fonecc/web3-agent-skills/validate.yml?branch=main&label=CI)](https://github.com/fonecc/web3-agent-skills/actions/workflows/validate.yml)
[![Claude Code、Cursor、Codex、Antigravity、Agent Skills Standard、MIT License](assets/compatibility.svg)](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

## 快速上手

1. **安装**　在项目根目录运行以下命令。如提示选择技能，请勾选 `foundry-solidity-test-writing`。

   ```sh
   npx skills add fonecc/web3-agent-skills
   ```

2. **新开 Agent 对话**　“用 foundry-solidity-test-writing 写一条断言，验证 `vault.withdraw(0)` 抛出的 `SimpleSavings.ZeroAmount()` 来自金库合约。”
3. **核对结果**　回答中应包含 `vm.expectRevert(SimpleSavings.ZeroAmount.selector, address(vault));`。[查看完整测试](examples/foundry-test-demo/HardenedSuite.t.sol#L96-L103)

[复现下图的事件回归测试](#试跑内置示例) · [skills.sh 安装选项](https://skills.sh/docs/cli)

[![Foundry 基准回放：改错提现事件后，两项弱测试仍然通过。强化测试捕获金额错误，预期 2 ETH，实际记录 0 ETH。](assets/withdrawal-event.gif)](examples/foundry-test-demo/README.md)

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
npx skills add fonecc/web3-agent-skills --skill solidity-contract-security-audit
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

## 为什么有效

| 验证项 | 结果 | 对照条件 |
| --- | --- | --- |
| [代码评审得分](evals/v2.1.0/README.md#source-reviews) | **24/36 → 36/36** | 同一份源码评审三轮，对比无技能和加载 v2.1 技能时的得分。加载 v2.0 技能的基线为 35/36。 |
| [默认技能选择命中率](evals/v2.1.0/README.md#skill-selection) | **54/54 → 54/54** | 新旧两版在原始 18 题上三轮均全中。[扩展集](evals/trigger-extended.json)各跑一轮，从 23/24 提至 24/24。 |
| [提现事件回归测试](examples/foundry-test-demo/README.md) | **漏检 → 检出** | 提现 2 ETH，事件却记录 0 ETH。两项基础测试仍通过，强化测试捕获了金额错误。 |

<details>
<summary>2026 年 12 月 7 日 · 历史评审得分和 MiniVaultSwap 补测建议原文对比</summary>

下表使用提交 `2ef2ca6` 的源码和技能内容，每个示例做了一组 Codex 只读评审。两组收到相同的带行号源码和问题，实验组额外收到对应 Skill 及其参考材料。两个安全示例均已加固。评分认可有代码依据的结论，把已有防护误报为缺失会单独扣分。[六份完整输出、评分规则及逐项得分](evals/paired/README.md)

| 示例 | 无 Skill | 加载 Skill |
| --- | --- | --- |
| MiniVaultSwap | **3/4**。识别了授权回退、报价可信度、余额差额和瞬态锁。 | **4/4**。进一步提出在同一交易内连续执行两次有效调用，验证锁已释放。 |
| Anchor 托管 | **3/4**。识别了结算角色、CPI 后余额、关闭金库和保留状态。 | **4/4**。明确将 canonical seeds 与 CPI 签名关联；额外提出的付款方所有权问题仍待运行时验证。 |
| Foundry 金库 | **3/4**。识别了精确断言和付款失败回滚的覆盖缺口。 | **4/4**。进一步区分了成功执行的 Handler 操作和提前返回的调用。 |

### MiniVaultSwap 审计实录 · 还缺哪项测试？

2026-12-07，两个独立的 Codex 会话（gpt-6.2-sol）收到相同的发布审计问题、合约、测试和构建文件。仅第二组额外收到 Solidity Security Guard 及其配套资料。两组都建议暂缓生产部署。下面摘录两组对补测的原话，减号为无 Skill 组，加号为带 Skill 组。

```diff
- Add coverage for successful permit, insufficient fallback allowance, callback reentrancy, quote and deadline boundaries, and depleted output inventory.
+ Request passing tests for real permit success, replay and insufficient allowance, nested callback rejection, multi-user custody covering aggregate credit, and settlement boundaries for quote age, expiry, mixed decimals, dust, and insufficient output reserves.
```

两组都提出要测报价边界。带 Skill 的一组具体点出了代币精度不同和极小金额两种情况。当时的示例报价固定为 `2e18`。新增的[舍入测试](examples/solidity-audit-demo/EXPECTED_FINDINGS.md#rounding-regression)用 `5e17` 验证输入 1 个最小单位时拒绝兑换、输入 2 个时正常结算。不同代币精度的组合仍待验证。 [无 Skill 原文](evals/paired/solidity-2026-12-07/solidity-without.md) · [带 Skill 原文](evals/paired/solidity-2026-12-07/solidity-with.md) · [提示词与哈希](evals/paired/solidity-2026-12-07/manifest.json) · [原始报价](https://github.com/fonecc/web3-agent-skills/blob/e29d3e5acf971b99f46d553266c038a88b84b7a1/examples/solidity-audit-demo/test/MiniVaultSwap.t.sol#L24-L33) · [零输出检查](examples/solidity-audit-demo/MiniVaultSwap.sol#L80-L81)

</details>

## 技能总览

<details>
<summary>从旧版技能名称升级</summary>

升级时，请按下表更新显式调用和 `--skill` 参数。手动安装时请替换旧目录，避免同时发现两个版本。

| 旧名称 | 当前名称 |
| --- | --- |
| `solidity-security-guard` | `solidity-contract-security-audit` |
| `evm-to-anchor-migrator` | `solana-anchor-security-and-migration` |
| `foundry-test-patterns` / `foundry-solidity-test-authoring` / `foundry-forge-solidity-test-writing` | `foundry-solidity-test-writing` |

</details>

| 技能 | 适用场景 | 核心护栏 | 触发示例 |
| --- | --- | --- | --- |
| [solidity-contract-security-audit](skills/solidity-contract-security-audit/SKILL.md) | 审计或重构 ERC20、Permit、AMM、闪电贷及代理合约 | 按实际到账记账，核对预言机和滑点，验证 Cancun 兼容性、UUPS 授权及存储布局 | “审计这个支持 Permit 的金库，核对 Cancun 重入锁和资产记账。” |
| [solana-anchor-security-and-migration](skills/solana-anchor-security-and-migration/SKILL.md) | 将 EVM 合约迁移到 Anchor，或审查已有 Anchor Rust 代码 | 账户架构矩阵、Canonical PDA、签名者与 Owner 约束、CPI 后重读和 Token-2022 策略 | “把这个 Solidity 托管合约迁到 Anchor，列出账户、Seeds 和 CPI 权限。” |
| [foundry-solidity-test-writing](skills/foundry-solidity-test-writing/SKILL.md) | 编写单测、Fuzz、Invariant 和 Fork 测试 | 精确匹配 revert 数据、事件字段与发射方，约束 Fuzz 输入，验证 Handler 可达性并固定 Fork 区块 | “为这个金库补精确 revert 断言和有状态偿付能力不变量。” |

## 渐进式披露

```mermaid
flowchart LR
    M["元数据 · 每个技能约 100 tokens"] -->|任务匹配| S["SKILL.md · 约 260 行"]
    S -->|按需打开| R["references/ 和 assets/"]
```

部分客户端在发现阶段只展示技能名和路径。单独评审编译配置时，可以点名技能，例如“用 solidity-contract-security-audit 评审 solc 版本与锁定的 OpenZeppelin 依赖是否兼容”。加载入口后，Agent 再按需打开参考资料与模板。[同类技能调研与改进依据](docs/skill-comparison.md) · [Agent Skills 规范](https://agentskills.io/specification)

## 试跑内置示例

安装器会把技能复制到当前项目，示例源码位于本仓库。在平时存放项目的目录中执行以下命令，创建独立副本并为它安装技能。

```sh
git clone https://github.com/fonecc/web3-agent-skills.git
cd web3-agent-skills
npx skills add ./
```

**第一个演示：发现提现事件金额错误**

在装好 Node.js 24、Git 和 Foundry 1.7.1 后，从克隆仓库的根目录运行。脚本运行 12 项示例测试和两份分发模板里的 7 项测试，再在临时副本中逐项改变行为。把提现事件的金额改为零后，两项弱测试仍通过，强化测试能指出金额不符。另外四项验证覆盖错误参数、记账、全额赎回和 Handler 实际成功次数。

```sh
node examples/foundry-test-demo/event-regression.mjs
```

在 Agent 中打开刚克隆的目录，新建会话，粘贴下方任意一条提示词。对照时用两个新会话，分别关闭和启用对应技能，再查看上方答案或测试对照。[18 条触发评估用例](evals/trigger-cases.json) 覆盖三个技能的触发预期。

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
审查 examples/foundry-test-demo/SimpleSavings.sol、examples/foundry-test-demo/WeakBaseline.t.sol 和 examples/foundry-test-demo/HardenedSuite.t.sol。
比较两套测试，并指出最值得补充的测试。
```

**本地运行示例**

从克隆仓库的根目录选择一条命令，首次运行会下载固定版本的依赖。

| 示例 | 命令 | 可验证的结果 |
| --- | --- | --- |
| Solidity · Node.js 24、npm 和 Foundry | `(cd examples/solidity-audit-demo && npm ci --ignore-scripts && npm test && npm run test:compat)` | 8 项 Forge 测试覆盖原金库行为与 ERC-1271 钱包授权变更。另测 0.8.24 和 0.9.0 编译器约束及 OpenZeppelin 升级比较基线。 |
| Anchor · 稳定版 Rust/Cargo、Anchor CLI 0.31.1、cargo-build-sbf 4.4.0、支持 venv 的 Python 3.10+ | `sh examples/anchor-migration-demo/run.sh && sh examples/anchor-migration-demo/check-v1.sh` | 0.31.1 和 1.2.2 各跑四项 LiteSVM 测试，验证放款、退款、余额盈余和整笔回滚。新版沿用旧客户端 IDL。 |
| Foundry 测试 · Foundry | `node examples/foundry-test-demo/event-regression.mjs` | 验证[两套示例及两份分发模板](examples/foundry-test-demo/README.md)，检查五项行为变更，恢复后重跑。 |

实际技能选择结果及复跑命令见 [Codex 触发评估](evals/README.md)。

## 路线图（v2.2+）

- `token-2022-security`：扩展准入策略、转账钩子和 CPI 账户校验。
- `erc4626-vault-auditor`：首次存款通胀防护、份额舍入和偿付能力检查。
- `mev-slippage-guard`：交易排序、报价有效性和结算边界。

欢迎 Star 仓库，或到 [Discussions](https://github.com/fonecc/web3-agent-skills/discussions) 提问和反馈。提交 PR 时，请附上最小示例、明确的触发用例和本地验证结果。[贡献指南](CONTRIBUTING.md) · [MIT 许可证](LICENSE)
