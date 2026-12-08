# VIctory 在 RTX 5060 Laptop 8 GB 上的可用配置

实测环境：

| 项 | 值 |
| --- | --- |
| GPU | NVIDIA GeForce RTX 5060 Laptop（8 GB，Blackwell，32-lane wave） |
| CPU / 内存 | 32 GB RAM（这是关键，见下面第 2 个坑） |
| 系统 | Windows 11（10.0.26200），驱动 621.24 |
| 运行时 | [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) `v2026.11.29.01`（foxhound 基线） |
| 主机模型 | Series S 档（`--series-s`） |

结果：720p 内部渲染 + DLSS Performance + 2X 帧生成，**进世界、画面干净、稳定不崩**。

> 本仓库不含任何游戏文件、key 或可执行镜像，也不提供下载。运行需要你自己的合法副本。

---

## 一、直接可用的启动器

见 [`play.cmd`](play.cmd)。用法：

```bat
play.cmd "D:\你的副本\game_scarlett_master.exe"
```

关键参数逐条：

```bat
--series-s                     Series S 档：1280x720 内部，最省显存
--dlss performance             DLSS 超分（需要 victory.exe get-dlss 下载的 NVIDIA 文件）
--framegen 2                   2 倍帧生成；4X/6X 在 8 GB 上伪影明显
--fps 30                       渲染帧上限（标题自身节奏）
--set VICTORY_THIN=0           出 3D 画面必需（见坑 3）
--set VICTORY_JOIN_PARTS=1     配合 THIN=0
--set VICTORY_ASYNC_SUBMIT=1   帧生成的必要条件：THIN=0 时 FG 要求"提交线"
--set VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536   8 GB 上把抢帧缓冲从 3072 压到 1536
--set VICTORY_RAYMISS_KEEP=1   反射光线打空时走 miss 程序（否则读未初始化内存）
--set VICTORY_ALIAS_TARGETS=0  ★ 彩色 sparkle 的元凶（见坑 3）
```

F1 是设置菜单（上下选、左右改、Enter 执行、F1/ESC 关闭并保存），F3 是统计面板。

---

## 二、踩过并解决的三个坑

### 坑 1：进世界 30 秒后必定闪退（`+0x23cf683`）

**症状**：进世界后约 30 秒，`0xc0000005 (write 0x0)`，栈顶是标题镜像 `+0x23cf683`。

**原因**：这是**游戏自己的看门狗**——它在等一个 compute dispatch，而那个 dispatch 因为着色器翻译失败被丢弃，30 秒没有进展就自杀。日志里能看到丢弃点与崩溃点相差正好 30–32 秒。

**解法**：`VICTORY_POKE`。注意**语法随版本不同**：

```
VICTORY_POKE=71b6330:1                      ← 旧语法（rva:byte），cool_fox / 早期 belobug
VICTORY_POKE=b99f876b74d4a77f@71b6330:1     ← 新语法（镜像哈希@rva:byte），当前 main 启动脚本
```

用错语法不会报错，`filter_map` 直接把它丢掉，等于没设。判断方法：设完之后如果还在 30 秒处崩，就是没生效。

### 坑 2：`0x8007000E` 一千多条管线创建失败，画面全黑

**症状**：F1 前画面全黑；日志 `pipeline failures: 1177 host pipelines failed (... 0x8007000e)`，但 `0 shaders do not translate`（翻译全成功）。

**原因**：不是显存，是**系统提交内存耗尽**。真正的证据是这行：

```
WARN victory_gpu::memguard: memory guard: a compile is put off
     ... free_physical_mb=7015  free_commit_mb=363
```

物理内存还剩 7 GB，但可提交内存只剩 363 MB —— 管线对象也要系统内存。

**解法**：把页面文件从 9,728 MB 提到 32 GB 固定，重启。提交上限 42,220 MB → 65,260 MB，之后 `0x8007000E` 归零、memory guard 从 4000+ 次降到 1 次。

### 坑 3：转动镜头时反射/车漆/玻璃出现彩色条纹

**症状**：只在镜头移动时出现，反射里最明显。

**排查顺序**（都试过，前两个不是原因）：

1. 帧生成倍数：6X 会把坏像素放大，降到 2X 明显减轻 → **放大器，不是源头**
2. 反射估算 `VICTORY_AMBIENT_SPECULAR=0`：**无效**
3. `VICTORY_AMBIENT_CHROMA_SCRUB=1`（清荧光绿/电光青）：**无效**
4. `VICTORY_RAYMISS_KEEP=1`（让反射 miss 程序跑）：日志里 `reflections' miss program left out` 消失，有改善但不够

**真正原因**：上游 issue [#1976](https://github.com/trustno1-coder/VIctory-NVIDIA/issues/1976) —— `physical-page transient RT aliasing` 让反光表面出现绿色/紫色 sparkle。**`VICTORY_ALIAS_TARGETS=0` 完全消除**。同版本 [issue #2127](https://github.com/trustno1-coder/VIctory-NVIDIA/issues/2127) 报的"车窗彩色块状噪点"是同一类。

代价（上游实测）：显存搬运 39 MB / 13 ms → 55 MB / 21.5 ms 每帧，每帧多丢约 250 个 draw。

---

## 三、实测数据（同一台机器，逐步推进）

| 配置 | 结果 |
| --- | --- |
| Series X / 4K，无 poke | 1m54s 崩（`+0x23cf683`） |
| Series X / 4K，poke 语法错 | 1m56s 崩 |
| Series X / 4K，poke 正确 | 11m35s 不崩，5.4 fps，7,891 帧 |
| Series S / 1080p，poke | 4m39s 不崩，5.5→7.1 fps，3,092 帧 |
| Series S / 720p + 32 GB 页面文件 + DLSS + 2X | 26 fps 渲染 / 52 显示，5,022 draws |
| 同上 + alias 修复 | 16 fps 渲染 / 64 显示（4X），6,081 draws，丢 302 |
| 同上，帧率上限抬到 60 | 世界内中位 **23.1** fps，p90 32.4；菜单能到 58（**上限不是瓶颈**） |
| 同上 + `INDIRECT_MERGE=1` | indirect 执行 2,304 → **1,522**/帧，`preparing` 35.5 → 24.2 ms，同 draw 数下 +5 % |
| 收纹理预算后，夜景重场景 | GPU 52–110 ms，**4.9 fps**，5,654 draws，显存却涨到 **10,006 MB** |

---

## 四、已知遗留问题

- **每帧丢约 300 个 draw**，多数是 `ray-tracing passes without the structure builder`（结构加速器没开，光追 pass 被有意跳过）。开 `VICTORY_BVH_BUILDER=1` 可以打开，但上游说这个基线上"慢且画面是坏的"。
- **显存贴着上限**（6.4–7.1 / 7.13 GB），纹理队列长期 `no room, new textures wait`，所以远景贴图会晚出来。
- **夜景/灯光密集的场景会顶穿 8 GB**：实测 5,654 draws 时到一个 **10,006 / 7,131 MB** 的峰值，帧生成随后被自动关掉（`0 presents with it on`），掉到 4.9 fps；一次 compute 管线也因此失败（`0x8007000e`）。见 6.3。
- **因此会看到缺贴图的破相**：路面上平坦的灰蓝色块、边缘惨白的植物团、前景灌木只剩三角片。不是渲染错了，是纹理 `held back for room`（实测 **7,385 个 / 5 秒**）没上卡。
- **帧生成伪影**：基准只有 15–25 fps 时，插值帧在快速转动时会有拖影。4X/6X 更明显。
- **反射是估算的**，不是真光追；关掉估算（`VICTORY_AMBIENT_SPECULAR=0`）更平但绝对干净。

## 五、日志

- 运行时日志：`%LOCALAPPDATA%\victory\logs\victory-nvidia-play-<日期>-<时间>-<pid>.log`
- 标题崩溃记录：`%LOCALAPPDATA%\VIctory\data\7952987A\crashes.log`

看三件事：`pipeline failures`（应为 0）、`free_commit_mb`（应远大于 0）、`left out on purpose`（会一直有，正常）。

## 六、几个容易踩的补充坑

### 6.1 别照抄 fork 启动脚本里的纹理预算开关

`scripts/play-foxhound.ps1` 里那套 `VICTORY_TEXTURE_CATCHUP=0`、`VICTORY_TEXSPK_PASS_MS=8`、
`VICTORY_TEXTURE_STAGE_MS=32`、`VICTORY_QUEUE_HOST_TEXTURES=0` 是给它的 `THIN=1` 提交线路径调的。
在 `THIN=0` 下叠加会上来就是**大片白色**（纹理没上传完就被丢掉）。本仓库的 `play.cmd` 不含它们。

### 6.2 帧生成会把显存顶穿，用 `VICTORY_FRAMEGEN_ROOM_RESERVE=1`

开帧生成后如果看到 NVIDIA 反复刷：

```
[streamline] Exceeded VRAM budget, various performance issues including stuttering can be expected
memory now: the card's own 7957 MB in use of a budget of 7131 MB
```

那是帧生成的插值缓冲把 8 GB 顶爆了（会持续卡顿，帧生成还会不断被关掉重开）。
加 `--set VICTORY_FRAMEGEN_ROOM_RESERVE=1` 后同一场景：超预算警告 663 → **0**，显存 7.96 → **6.41 GB**。

### 6.3 重场景还会顶穿，并且会以"缺贴图"的形式表现出来

上一节那个 reserve 只管住帧生成自己的缓冲。**灯光密集的夜景**另有它自己的量：

```
memory now: the card's own 10006 MB in use of a budget of 7131 MB
the texture queue's room: 7851 MB in use ... = 7470 MB against a line of 5348 MB
texture slots ... 7385 held back for room          <- 5 秒内
DLSS Frame Generation: 0 presents with it on, 53 off
pipeline failures: 1 host pipelines failed (1 compute 0x8007000e)
```

两件事同时发生，而且是同一个根因：

1. 纹理上不了卡，画面出现**平坦的灰蓝色块 / 惨白的植物团 / 只剩三角片的前景灌木**（默认中性纹理）；
2. 显存超预算后驱动来回换页，帧生成自动关闭，帧率掉到 5 fps 以下，最后可能 `0x8007000e`。

本仓库的 `play.cmd` 用三处预算把它压住（同一场景 10.0 → 6.0 GB）：

| 开关 | 作用 |
| --- | --- |
| `VICTORY_TEXTURE_ROOM_PERCENT=75` | 纹理预算从默认 80 % 降到 75 % |
| `VICTORY_CARD_ROOM_FOR_TARGETS_MB=768` | 渲染目标预留 1,536 → 768 MiB |
| `VICTORY_SAMPLED_EVICT=1` | 允许回收"被按索引采样的槽"占着的纹理（默认一律不回收，长会话只进不出） |

代价是远景贴图更晚出现，重场景仍会偶发缺贴。

**下一个候选（本机尚未测出结论）**：`--set VICTORY_LEVELS_ON_DEMAND=1`。
上游实测"只给游戏真正持有的 mip 层分配显存"，省 2.2–3.0 GB，正好是这个超出的量级。开关在
v2026.11.29.01 的二进制里确实存在（`LEVELS_ON_DEMAND` / `HELD_LEVELS` 字符串均在）。
`play.cmd` 已预置好（默认注释掉），取消这一行的 `rem` 即可开始 A/B：

```bat
rem set "EXTRA=--set VICTORY_LEVELS_ON_DEMAND=1"
```

**测法**：进同一个夜景重场景（就是顶穿到 10,006 MB 的那个），F3 开统计面板，对照下表读数。
若显存峰值确实压下来了，第二步 A/B 是把 6.3 的三个压缩预算逐个放回默认
（`TEXTURE_ROOM_PERCENT=80`、`CARD_ROOM_FOR_TARGETS_MB=1536`、删掉 `SAMPLED_EVICT`），
看缺贴图（远景灰蓝色块、惨白植物团）能否随预算回涨而消失。

| 读数 | 基线（当前配置） | + LEVELS_ON_DEMAND=1 |
| --- | --- | --- |
| `[streamline] ... MB in use of a budget of 7131` | 10,006 MB | 待测 |
| `texture slots ... held back for room`（5 秒内） | 7,385 | 待测 |
| `DLSS Frame Generation: N presents with it on` | 0（被自动关掉） | 待测 |
| `pipeline failures` | 1（0x8007000e） | 待测 |
| F3 实测 fps（夜景重场景） | 4.9 | 待测 |
| 画面缺贴图 | 有 | 待测 |

## 七、许可

本仓库的脚本与文档为 MIT。VIctory / foxhound 是 GPL-3.0-or-later，属于原作者。游戏及其资源版权属于其权利人，本仓库不包含、不链接。
