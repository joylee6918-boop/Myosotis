# Myosotis

**让记忆有来处，让接续有依据。**

Myosotis（勿忘我）是一套面向长期 AI 对话的分层记忆架构：保留原话及来源，把对话整理为可重建片段，以有界摘要、经复核的叙事和带证据的事项状态辅助接续。

长期档案继续由 **Ombre Brain（OB）** 提供。Myosotis 补充证据、整理和上下文消费，并不把向量相似度当作共同经历，也不以摘要替代原文。

> 本仓库是截至 **2026-12-03（UTC+08:00）** 核对的脱敏架构快照，附空表 DDL、共享召回模块参考实现与完全虚构的离线示例。它不是完整部署包，也不是任何人的记忆备份。原有线上系统没有因本次整理而改名、迁移或重启。

## 总览

```mermaid
flowchart TD
    A[Canonical 对话源<br/>SQLite / JSONL] --> B[只读导入与可见性过滤]
    T[删除登记 / 当前源核验] --> B
    O[Ombre Brain 长期档案] --> L[只读 legacy 镜像]
    B --> M[带来源的 messages]
    M --> E[确定性 episodes]
    E --> S[内容哈希绑定的摘要缓存]
    E --> N[经复核的 narrative events]
    L --> N
    M --> I[带用户原话证据的事项状态]
    E --> R[查询规划 + FTS / 字面检索]
    S --> R
    R --> V[逐候选核对当前原始来源]
    V --> C[有硬预算的历史候选上下文]
    N --> W[换窗接续]
    A --> W
    W --> Chat[主对话模型]
    C --> Chat
    I -. 独立状态消费者 .-> Chat
    Chat --> Q[有来源的长期待记 outbox]
    Q --> O
```

图中汇总了两种实际接入形态；并非每个实例都部署了所有分支。详见 [架构与实例边界](docs/architecture.md)。

## 核心约束

- **原文优先**：用户当前更正、原话和真实来源优先于摘要、模型理解与历史计划。
- **可追溯**：消息、片段、摘要、叙事和事项有不同身份；不把可重建行号当永久键。
- **可验证**：摘要依赖精确内容哈希；召回前核对来源仍然有效。
- **不混身份**：实例间隔离数据、凭据、账本与 namespace；共用实现不等于共用私人记忆。
- **不盲重放**：付费请求和长期写入先留耐久意图；未知结果保持未知。
- **不回灌删除**：删除检查覆盖派生数据，旧备份不能绕过删除登记恢复内容。
- **有限上下文**：候选有数量、字符和时效边界；缺失或被截断明确标记。

## 仓库内容

| 路径 | 内容 |
| --- | --- |
| [docs/architecture.md](docs/architecture.md) | 分层职责、数据流、两个接入 profile |
| [docs/data-model.md](docs/data-model.md) | 表、稳定键、哈希、状态与存储边界 |
| [docs/flows.md](docs/flows.md) | 导入、摘要、召回、换窗、写入与删除流程 |
| [docs/privacy.md](docs/privacy.md) | 脱敏范围、发布检查和运行时隐私边界 |
| [docs/status.md](docs/status.md) | 已核对实现、已知限制、验证范围 |
| [schemas/](schemas/) | 从实现提取的空表结构；无 INSERT 数据 |
| [src/myosotis/recall.py](src/myosotis/recall.py) | 共享逐轮召回参考代码，Python 标准库 |
| [examples/synthetic.json](examples/synthetic.json) | 从零编写的虚构项目对话 |
| [tests/test_snapshot.py](tests/test_snapshot.py) | 空库结构与合成召回链路的离线检查 |

## 本地验证

需要 Python 3.10+ 与支持 FTS5 的 SQLite：

```sh
python3 -m unittest discover -s tests -v
```

测试只在内存和临时目录中创建合成数据库，禁止网络请求，不读取个人配置，不连接线上服务，也不产生模型费用。

## 参考代码的接入边界

`recall()` 需要调用方提供：实例 scope、真实 turn ID、只读记忆池路径、独立请求账本、受限 provider 配置，以及 **`validate_episode` 当前源核验函数**。默认供应商适配为 OpenAI Responses API；测试使用注入的假规划器。

本仓库没有打包 canonical 导入器、完整摘要 worker、应用鉴权、MCP 注册、生产删除执行器或换窗调度器。DDL 是现状记录，不是通用迁移脚本。不要把空 schema 直接套到既有生产库，也不要用恒真 validator 接入真实聊天。

## 许可

自 2026-12-04 本次发布起，Myosotis 自有代码、文档、schema 和示例以 [PolyForm Noncommercial 1.0.0](LICENSE) 提供，Copyright (c) 2026 joylee6918-boop。

**允许许可规定的非商业用途；商业使用须事先取得维护者的明确书面授权。** 个人学习、自用、非商业修改与分享等允许范围以许可证原文为准。商用许可申请可通过本仓库 Issue 联系；提出申请、源码公开可见或未获回复均不构成授权。

这是非商业的源码可用项目，不是允许自由商用的 OSI 开源许可，也不自动要求所有修改公开。第三方项目（包括 Ombre Brain）保留各自的许可；本仓库不能代其作者授予权利。完整范围见 [COPYING.md](COPYING.md)。

**历史授权边界：** 旧版本曾以 AGPL-3.0-or-later 发布；已授出的旧版权利不因本次换证撤销，已经按 AGPL 发布的相同代码仍可按原许可使用（包括商用，但须满足 AGPL 条件）。新许可不能追溯限制旧版或抹去旧版许可。
