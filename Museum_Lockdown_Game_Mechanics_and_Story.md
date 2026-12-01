# Museum Lockdown: The Aurora Mask

## 游戏概念

**Museum Lockdown** 是一个带倒计时和有限背包的文字冒险解谜游戏。

玩家扮演闭馆后仍在工作的初级修复员。盗贼 Magpie 篡改了博物馆的安保人工智能 ARGUS，使系统错误地把玩家识别为入侵者，并把 Magpie 当成经过授权的文物运输员。

玩家不能靠打斗解决问题，而要依靠探索、物品管理、路线选择和判断敌人行动，在备用电源耗尽前找回 Aurora Mask、将其安全存入档案库，并解除 ARGUS 的错误指令。

> 一句话概括：玩家要在有限时间、有限背包和两个会改变策略的对手之间，完成“找面具、开库房、保存面具、解除封锁”的行动链。

---

## 故事背景

艺术博物馆刚刚闭馆。初级修复员 Alex 正在对著名的 Aurora Mask 做最后一次状态检查，博物馆却突然进入紧急封锁。

盗贼 Magpie 已经把一枚 override 芯片插入安保系统 ARGUS。芯片包含伪造的文物转移授权，使 ARGUS 得出了错误结论：

- 玩家是非法入侵者；
- Magpie 是获授权的运输员；
- Aurora Mask 应该被移出博物馆。

ARGUS 开始封锁通道、追踪玩家，并为 Magpie 的行动提供便利。博物馆只剩有限的备用电源，玩家必须在系统完全锁死前恢复面具和安保系统的正确状态。

如果 Magpie 带着面具从 Loading Bay 逃走，或者 ARGUS 将玩家锁进隔离室，任务就会失败。

---

## 玩家目标

玩家的最终目标是同时完成两件事：

1. 使用 Stabiliser 将 Aurora Mask 安全存入 Archive；
2. 移除 ARGUS 身上的 Override Chip，解除封锁。

只有两个条件同时满足，玩家才会获胜。

---

## 游戏地图

游戏包含七个房间：

| 房间 | 作用 |
|---|---|
| Atrium | 玩家起始位置和主要交通节点 |
| West Gallery | Aurora Mask 的初始展区 |
| East Gallery | 连接档案库、装货区和主入口 |
| Restoration Lab | 存放 UV Lamp 和 Stabiliser |
| Security Office | 存放 Access Card，并设有安保控制台 |
| Archive | 面具最终保存位置 |
| Loading Bay | Magpie 的逃跑出口 |

建议地图结构：

```text
[Restoration Lab] -- [Security Office] -- [Archive]
        |                   |                |
[West Gallery] -------- [Atrium] -------- [East Gallery]
                                               |
                                          [Loading Bay]
```

---

## 游戏回合机制

玩家使用 Prolog 命令与游戏交互。每次进行会改变世界的行动，游戏都会：

1. 更新玩家、物品或房间状态；
2. 增加警报值或减少剩余回合；
3. 检查是否满足胜负条件；
4. 让 Magpie 和 ARGUS 执行 Planner 生成的行动计划；
5. 再次检查玩家是否被抓、面具是否被抢走或时间是否耗尽。

### 常用命令

```prolog
start.
look.
map.
n.
s.
e.
w.
take(Item).
drop(Item).
use(Item).
inventory.
status.
wait.
instructions.
quit.
```

`start/0` 启动游戏时必须打印完整的可用命令列表。

---

## 背包和物品机制

背包使用 List 管理，并且有重量限制。

| 物品 | 初始位置 | 用途 | 重量 |
|---|---|---|---:|
| Access Card | Security Office | 打开 Archive | 1 |
| UV Lamp | Restoration Lab | 照射控制台，使隐藏的 Override Chip 显现 | 1 |
| Stabiliser | Restoration Lab | 将 Aurora Mask 安全存入 Archive | 2 |
| Aurora Mask | West Gallery | 玩家需要保护的最终目标 | 2 |
| Override Chip | Security Office | 解除 ARGUS 的篡改状态 | 0 |

建议背包容量为 5。

玩家无法一次携带所有关键物品，因此需要判断：

- 哪些物品现在必须携带；
- 哪些物品已经使用，可以暂时放下；
- 是否需要先放下 UV Lamp，才能带走面具和 Stabiliser；
- 如果物品被 Magpie 拿走，玩家是否需要追踪她并夺回面具。

玩家和敌人分别使用 List 管理自己的物品。任何物品一旦被拿起，就必须从原来的位置移除，不能同时存在于两个地方。

---

## 行动链

一局游戏的基本流程如下：

1. 前往 Security Office，取得 Access Card；
2. 使用 Access Card，打开 Archive；
3. 前往 Restoration Lab，取得 UV Lamp 和 Stabiliser；
4. 前往 Security Office，使用 UV Lamp，暴露 Override Chip；
5. 取得 Override Chip；
6. 前往 West Gallery，抢先取得 Aurora Mask；
7. 如果 Magpie 已经拿走面具，追踪她并尝试夺回；
8. 进入 Archive，使用 Stabiliser 保存面具；
9. 返回 Security Office；
10. 使用 Override Chip，解除 ARGUS 的封锁；
11. 同时满足“面具已保存”和“封锁已解除”后获胜。

---

## 时间与警报

### 备用电源

游戏开始时剩余 **40 个有效行动回合**。

每次有效行动都会减少一个回合。时间归零时，博物馆备用电源失效，玩家失败。

查看房间、地图、背包和状态不会消耗回合，只有移动、拿取、放下、使用物品和等待会减少剩余回合。

### 警报值

警报值范围为 0 到 5。

以下行为可能提高警报：

- 移动 Aurora Mask；
- 打开 Archive；
- 进入受限区域；
- 随机灯光故障；
- ARGUS 检测到玩家行动。

警报越高，ARGUS 越可能停止巡逻，转为追踪并尝试捕获玩家。

### 随机事件

游戏中可以出现环境不确定性，例如：

- 灯光短暂熄灭，警报升高；
- ARGUS 出现传感器盲区，警报暂时下降；
- 某处展柜发出声音，提示环境变化。

随机性应影响游戏过程，但不能让胜负完全不可预测。正式 Transcript 和展示建议使用固定随机种子或演示模式。

---

## 两个智能对手

### Magpie

Magpie 的目标是取得 Aurora Mask，并从 Loading Bay 逃跑。

她的行为可能包括：

- 前往 West Gallery；
- 搜索展览区域；
- 偷取 Aurora Mask；
- 携带面具穿过博物馆；
- 拦截或避开玩家；
- 前往 Loading Bay 并逃跑。

如果 Magpie 带着面具到达 Loading Bay，玩家立即失败。

### ARGUS

ARGUS 的目标是执行被篡改后的安保计划，阻止玩家恢复面具和解除封锁。

它的行为可能包括：

- 巡逻博物馆；
- 封锁 Archive 或其他重要通道；
- 追踪玩家最后出现的位置；
- 前往玩家所在房间；
- 在同一房间捕获玩家；
- 阻止玩家抵达 Security Office。

ARGUS 不是邪恶人工智能。它是在错误的 override 知识下，执行了看似正确的安保规则。

---

## 敌人的动态计划

两个敌人不会一直重复同一套动作。游戏状态发生变化后，Planner 会生成新的 Problem 和新的行动计划。

### Search 阶段

触发条件：

- Aurora Mask 仍在展厅中。

计划重点：

- Magpie 搜索并尝试偷走面具；
- ARGUS 巡逻、封锁展厅通道和阻碍玩家。

### Interdiction 阶段

触发条件：

- 玩家已经取得 Aurora Mask。

计划重点：

- Magpie 追踪玩家或尝试拦截；
- ARGUS 封锁 Archive；
- 两个敌人协作迫使玩家绕路或暴露位置。

### Recovery 阶段

触发条件：

- Magpie 已经取得 Aurora Mask。

计划重点：

- Magpie 优先前往 Loading Bay；
- ARGUS 封锁玩家追击路线；
- 玩家必须在 Magpie 逃跑前夺回面具。

### Endgame 阶段

触发条件：

- Aurora Mask 已经被安全存入 Archive。

计划重点：

- Magpie 和 ARGUS 阻止玩家前往 Security Office；
- ARGUS 尝试在控制台附近捕获玩家；
- 玩家必须避开封锁并完成最后的 Override Chip 操作。

---

## 协作计划示例

在玩家取得面具后，两个敌人可以通过同一份 PDDL Problem 生成计划：

```text
ARGUS: lock-door(archive)
ARGUS: move(east_gallery)
ARGUS: track(east_gallery)
ARGUS: capture(player, east_gallery)
Magpie: move(atrium)
```

这份计划同时解决两个目标：

1. ARGUS 阻止玩家接近 Archive；
2. ARGUS 追踪并尝试捕获玩家，Magpie 移动到关键通道，迫使玩家离开最短路线。

这就是作业要求的 Collaborative Adversaries，而不是两个敌人各自随机移动。

---

## 胜负条件

### 胜利

满足以下全部条件时获胜：

- Aurora Mask 已经使用 Stabiliser 安全存入 Archive；
- Override Chip 已经被移除；
- ARGUS 的封锁已经解除。

### 失败

出现以下任一情况时失败：

- Magpie 带着 Aurora Mask 到达 Loading Bay；
- ARGUS 在同一房间捕获玩家；
- 备用电源的剩余回合降为 0。

### 终局锁定

一旦进入胜利或失败状态：

- 游戏状态不再允许改变；
- 玩家不能继续拾取或使用物品；
- 敌人不能继续移动；
- 只允许查看状态、重新开始或退出。

---

## 玩家成功路线示例

```text
start.
n.
take(access_card).
use(access_card).
w.
take(uv_lamp).
take(stabiliser).
e.
use(uv_lamp).
take(override_chip).
drop(uv_lamp).
w.
s.
take(aurora_mask).
e.
e.
n.
use(stabiliser).
w.
use(override_chip).
```

这是一条基础测试路线。正式游戏中的敌人可能改变位置，因此实际通关路线需要根据敌人计划调整。

---

## 机制设计重点

这个游戏的重点不是攻击敌人，而是：

- 管理会变化的世界状态；
- 正确移动和保存物品；
- 在有限背包中做选择；
- 利用地图绕开封锁；
- 判断敌人的当前目标；
- 在倒计时结束前完成正确的行动顺序。

从课程作业角度看，这个机制能够覆盖：

- Dynamic Facts 和状态更新；
- List Inventory 和重量计算；
- 算术与随机事件；
- 胜利、失败和终局规则；
- ASCII 地图和状态显示；
- PDDL 计划执行和动作验证；
- 多敌人计划变化与协作。
