---
name: cax-guide
description: '机械与石油装备 CAx 流程总控路由与使用指引：根据当前场景推荐 1–2 个 Skill、给出可复制中文提示词，并说明本地标准 PDF 入库方式。'
disable-model-invocation: true
---

# 石油机械 CAx 工作流指引（cax-guide）

把你的当前目标用一句话发给我，我只推荐最匹配的 1–2 个 Skill，并给出一句可直接复制执行的中文提示词。

在详细转述某个 Skill 的规则或建议跳过某一步之前，先读取该 Skill 的 `SKILL.md`；本页摘要仅用于路由定位。

## 6 步端到端开源 CAx 主流程

1. **需求澄清与工况定界**：先明确井深/外压/内压、温度、介质（如含 H2S/CO2）、连接扣型与安全系数要求。需求模糊时先跑 `/grill-me` 或 `/to-questionnaire`。
2. **标准与手册查证（`standards-lookup`）**：按「本地 `kb/` 确定性查表 → 本地 `qmd` 标准库检索 → 官站核验现行年号」顺序核定材料许用应力、O 型圈槽尺寸、压力等级与公差。禁止凭记忆编造条款与许用值。
3. **参数化 3D B-Rep 建模（`oilfield-tubular-cad`）**：用 `build123d`（或 FreeCAD 1.0+）以毫米（mm）为单位建立参数化 B-Rep 模型，输出 `.step` 作为唯一工程真相源（可选导出 `.glb` 供动画），并强制通过 `validate_tubular_geometry` 几何校验闸门（最小壁厚、O 型圈槽深/宽、质量、装配干涉）。
4. **2D 国标工程图输出**：调用 `export_gb_drawing`（FreeCAD 无头 TechDraw 全剖/阶梯剖/局部放大投影 + `ezdxf` 套 GB/T 图框与标题栏），必要时在 LibreCAD 中复核标注。
5. **力学仿真与后处理（`pressure-fea-check`）**：井下管件外压挤毁/屈曲用 `run_downhole_collapse_fea`（Gmsh + CalculiX），防喷管高压内压/水压试验用 `run_lubricator_pressure_fea`（CalculiX，弹塑性/接触进阶用 Code_Aster 容器），用 ParaView（`pvpython`）输出云图、屈曲振型与极值安全系数报告。
6. **运动学动画与受控车床 G-code**：装配运动学与下井/半剖/爆炸演示动画用 PyChrono + Blender；如需车床 G-code 草稿，强制走 `cnc-lathe-safety`（仅输出固定循环草稿 + LinuxCNC 纯仿真校验 + 强制草稿头，严禁直接下发真机）。

## 按当前场景快速选 Skill

| 你现在的场景 | 推荐 Skill（1–2 个） | 可直接复制的提示词 |
| :--- | :--- | :--- |
| 刚拿到模糊需求，参数不全 | `/grill-me`、`/reframe` | `用 /grill-me 逐项追问我这套井下传感器外壳的工况、外压、温度、O型圈密封和连接约束。` |
| 查国标/行标/API/ASME 条款或材料许用值 | `standards-lookup`、`/research` | `按 standards-lookup 查 17-4PH 和 42CrMo 在 150℃ 下的屈服折减，并核验 GB/T 3452.3 现行版本。` |
| 画井下管状零件或防喷管 3D 模型 | `oilfield-tubular-cad` | `按 oilfield-tubular-cad 设计一件外径 89mm、内径 65mm、带双道 φ3.55 O型圈槽的井下传感器外壳，输出 STEP 并完成壁厚与槽尺寸校验。` |
| 校核外压挤毁/屈曲或防喷管水压试验强度 | `pressure-fea-check` | `按 pressure-fea-check 校核 70MPa 防喷管在 105MPa 水压试验工况下的应力与安全系数，生成 CalculiX 算例并汇总极值报告。` |
| 导出国标 2D 工程图 DXF | `oilfield-tubular-cad` | `基于当前 STEP 模型调用 export_gb_drawing 生成带 GB/T A3 图框与标题栏的全剖 DXF 工程图，并列出关键尺寸公差。` |
| 出数控车床 G-code 工艺草稿 | `cnc-lathe-safety` | `按 cnc-lathe-safety 为这件回转体外壳生成 G71/G70/G75 粗精车与切槽草稿程序，并执行仿真语法与干涉边界检查。` |
| 方案比选或找设计盲点 | `/arena`、`/interrogate` | `用 /interrogate 从密封失效、高温折减和外压屈曲三个角度挑出当前外壳方案的致命漏洞。` |
| 写评审汇报、技术说明或图文讲解 | `/technical-writing`、`/show-me` | `用 /show-me 和 /technical-writing 把这次防喷管校核结果整理成带结构图和校核结论的中文评审纪要。` |
| 仿真报错或软件跑不起来 | `/diagnosing-bugs` | `用 /diagnosing-bugs 定位 CalculiX 网格不收敛的根因，不要直接猜参数重跑。` |
| 系统学习 CAx / 规范知识 | `/learning-coach`、`/socratic-tutor` | `用 /learning-coach 带我分阶段掌握 API 5C3 外压挤毁校核与 FreeCAD TechDraw 出图。` |
| 长任务交接给下一会话 | `/handoff` | `用 /handoff 生成当前项目的交接文档，列出已生成的 STEP/DXF/FEA 文件和未闭环项。` |

## 本地标准 PDF 一键入库指引（`standards-inbox/`）

国内 GB/T、SY/T、JB/T、NB/T、《机械设计手册》与 API/ASME/ISO 全文受版权保护，不联网抓取，统一在本机私有库中检索：

1. 将合法获取的标准 PDF 放入 `~/oilfield-cax/standards-inbox/`（建议按 `GB_T_3452.3-2005.pdf`、`API_6A_21st.pdf` 规范命名）。
2. 在终端运行：`oilfield-cax-ingest-standards`。
   - 自动优先调用 MinerU 解析复杂跨页表格与公式（未安装 MinerU 时自动回退 `pdftotext`），产出 Markdown 到 `~/oilfield-cax/standards-md/`。
   - 自动刷新本地 `qmd` 混合索引（BM25 精准命中标准号 + 语义重排）。
3. 如需把高频固定数值（材料许用值、O 型圈槽、压力等级）固化为确定性查表，补充到 `~/oilfield-cax/kb/*.yaml` 并注明标准号、年代号与表号。
4. 首次部署排查环境可运行：`oilfield-cax-smoke-test`；云端 LLM API Key 与插件开关直接在 DSH 设置页中配置。
