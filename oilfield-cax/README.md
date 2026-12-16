# NixOS 机械/石油 CAx + DeepSeek Harness 可移植交付包（`oilfield-cax`）

本目录是面向 **NixOS** 的自包含可移植交付包，集成全开源本地机械/石油 CAx 工具链、脱敏 DeepSeek Harness（DSH）配置模板、精选迁移 Skills（29 个）与 5 个新建油田/机械定制 Skill、自研 `oilfield-cax-mcp` 本地 FastMCP 服务及确定性标准查表 `kb/`。

> **核心边界**：CAx 软件、3D/2D 图纸、FEA 仿真、本地标准 PDF 与受控车床草稿全部在本机运行且不上云；仅云端 LLM 推理使用客户自行填写的 API Key。

---

## 1. 目录结构

```text
oilfield-cax/
├── flake.nix                  # 可独立复制至其他 NixOS 机器使用的 Flake 入口
├── nix/
│   ├── nixos-module.nix       # 系统级模块：programs.nix-ld、Podman、NVIDIA 容器支持
│   ├── home-module.nix        # 用户级 Home Manager 模块：CAx 工具链、MCP、Skills 与首次激活
│   └── oilfield-cax-mcp.nix   # 本地 FastMCP 服务与单测的 Nix 打包
├── dsh-profile/
│   ├── package.json.template  # 脱敏 DSH Profile 依赖与 Bundle 列表
│   ├── cordis.patch.yml.template # 脱敏 DSH 配置与本地 CAx MCP 注册模板（无账号/无 Key）
│   ├── skills-manager-state.json # Skills Manager 初始开关状态
│   ├── render-profile.sh      # 一次性种子写入脚本（仅在手动执行 --seed-dsh-profile 且目标不存在时写入普通可写文件）
│   └── AGENTS.md              # ~/oilfield-cax 工作区工程硬约束指令
├── skills/
│   ├── sync-from-host.sh      # 从宿主同步一/二档 Skills 脚本（强制排除 cnki/dispatch/continue）
│   ├── pstack-models.md       # 将 swarm/arena/interrogate 全部设为 inherit-parent
│   ├── migrated/              # 已打包的 28 个 agents skills + learning-coach
│   └── custom/                # 5 个新建定制 Skill（cax-guide / standards-lookup / oilfield-tubular-cad / pressure-fea-check / cnc-lathe-safety）
├── oilfield-cax-mcp/
│   ├── kb/                    # 确定性规范查表（材料、O 型圈槽、压力等级、车削参数、公差，每项带标准号+年代号+表号）
│   ├── src/oilfield_cax_mcp/  # FastMCP 服务（11 个工具：校验闸门、外压/水压 FEA、GB DXF 出图、车床草稿与查表）
│   └── tests/                 # pytest 单元测试
└── scripts/
    ├── init-user-env.sh       # 用户空间初始化、可选一次性种子化 DSH 配置 & 安装 DSH/外部 MCP
    ├── ingest-standards.sh    # standards-inbox/ PDF -> MinerU/pdftotext Markdown -> 本地 QMD 索引
    ├── code-aster-container.sh # Podman/Apptainer 容器封装 Salome-Meca / Code_Aster
    ├── linuxcnc-verify.sh     # 车床 G-code 强制草稿头/G50 静态检查 + 可选 LinuxCNC 纯仿真校验
    └── smoke-test.sh          # 端到端环境、Skills 与脱敏冒烟验证
```

---

## 2. 在 `lyzh-nixos-workstation` 上部署 `liuchun` 用户

本仓库已将系统模块接入 `lyzh-nixos-workstation`（含 NVIDIA 容器支持），并在该主机上新建用户 `liuchun`，仅对 `liuchun` 启用 `programs.oilfieldCax`（不影响现有 `lyzh` 用户配置）。

```bash
# 1. 在 nixos-config 仓库中确保新文件已纳入 git 跟踪（Nix Flake 要求）
git add oilfield-cax flake.nix machines/lyzh-nixos-workstation/configuration.nix

# 2. 切换系统配置（已通过 initialHashedPassword 预置 SHA-512 哈希密码，无需手动 passwd）
sudo nixos-rebuild switch --flake .#lyzh-nixos-workstation
```

---

## 3. `liuchun` 首次登录后的上手步骤

> **重要边界**：`~/.dsh/profiles/desktop/`（`cordis.patch.yml`、`package.json` 及已装插件）均由 **DeepSeek Harness 程序自身读写管理**，不会写死在 NixOS/Home Manager 中；云端 LLM API Key 直接在 **DSH 设置页（Settings）**中填写。

以 `liuchun` 登录后执行：

```bash
# 1. （首次联网初始化）安装 DSH CLI、可选外部 MCP，并在 ~/.dsh 尚为空时写入一份可自由修改的初始种子配置
oilfield-cax-init --all

# 2. 运行端到端冒烟验证与内置油田 MCP 单元测试
oilfield-cax-smoke-test
oilfield-cax-mcp-test
```

随后启动 DeepSeek Harness，在 **DSH 设置页**填写您自己的云端 LLM API Key，并通过 DSH 插件市场正常增删或更新插件。

---

## 4. 本地标准 PDF 一键入库

1. 将合法获得的国标/行标/国际标准 PDF（如 `GB/T 3452.3`、`GB/T 3077`、`API Spec 6A`、`SY/T 5127`、《机械设计手册》）复制到 `~/oilfield-cax/standards-inbox/`。
2. 执行：
   ```bash
   oilfield-cax-ingest-standards
   ```
3. 脚本会优先调用 MinerU（未安装时回退 `pdftotext`）解析到 `~/oilfield-cax/standards-md/`，并自动更新本地 `qmd` 混合索引。

进入 DeepSeek Harness 后，输入 `/cax-guide` 即可按当前工程场景获取推荐 Skill 与可直接复制的中文提示词。

---

## 5. 移植到其他 NixOS 机器（独立使用）

将 `oilfield-cax/` 整体复制到任意启用了 Flakes 与 Home Manager 的 NixOS 机器，在目标机 `flake.nix` 中引用：

- NixOS 模块：`oilfield-cax.nixosModules.default`（开启 `services.oilfieldCax.enable = true;`）
- Home Manager 模块：`oilfield-cax.homeManagerModules.default`（在目标用户下开启 `programs.oilfieldCax.enable = true;`）
- 临时开发壳：`nix develop ./oilfield-cax`
