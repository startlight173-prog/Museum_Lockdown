# Museum Lockdown 运行与展示指南

本文档用于帮助组员在其他设备上运行游戏，并准备 10 分钟口头展示。

## 1. 环境要求

需要安装：

- SWI-Prolog
- Python 3
- Pyperplan
- Git

推荐版本：

- SWI-Prolog 11.x 或 9.x
- Python 3.9 或更高
- Pyperplan 2.x

## 2. 获取项目

```bash
git clone https://github.com/startlight173-prog/Museum_Lockdown.git
cd Museum_Lockdown
```

如果使用压缩包，请解压后进入项目根目录。

## 3. 安装 SWI-Prolog

### macOS

```bash
brew install swi-prolog
```

验证：

```bash
swipl --version
```

### Windows

从官网下载安装包：

```text
https://www.swi-prolog.org/download/stable
```

安装后确认 `swipl` 可以在命令提示符中运行。

### Linux

Debian / Ubuntu：

```bash
sudo apt-get update
sudo apt-get install swi-prolog
```

## 4. 安装 Pyperplan

### macOS / Linux

```bash
python3 -m pip install --user pyperplan
```

找到脚本安装目录：

```bash
python3 -c "import sysconfig; print(sysconfig.get_path('scripts'))"
```

命令会输出类似下面这样的目录：

```text
/Users/你的用户名/.local/bin
```

把这个目录加入 PATH。以 `.local/bin` 为例：

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

如果输出的是 `~/Library/Python/3.x/bin` 这种目录，把上面命令里的路径替换成实际输出即可。

验证：

```bash
pyperplan --help
```

### Windows

```powershell
py -m pip install pyperplan
```

验证：

```powershell
where pyperplan
```

如果 `pyperplan` 不在 PATH 中，可以在 SWI-Prolog 中手动指定路径。

## 5. 检查真实 Planner

在项目根目录运行：

```bash
swipl -q -f museum_lockdown.pl \
  -g "start, planner_self_check" \
  -t halt
```

`planner_self_check` 需要读取已经初始化的世界状态，所以命令里必须先执行 `start.`。交互模式下也可以分两步：

```prolog
?- start.
?- planner_self_check.
```

正常输出应包含：

```text
pyperplan: AVAILABLE
```

如果显示：

```text
pyperplan: not detected
```

先执行：

```bash
which pyperplan
```

或：

```powershell
where pyperplan
```

然后在 SWI-Prolog 中手动设置：

```prolog
?- set_planner_executable('/完整路径/pyperplan').
?- planner_self_check.
```

## 6. 运行游戏

在项目根目录启动：

```bash
swipl -q -f museum_lockdown.pl
```

进入后：

```prolog
?- start.
```

或使用固定随机种子：

```prolog
?- start_with_seed(11).
```

## 7. 常用命令

```prolog
look.
map.
n.
s.
e.
w.
take(access_card).
use(access_card).
take(uv_lamp).
use(uv_lamp).
take(override_chip).
use(override_chip).
take(stabiliser).
take(aurora_mask).
use(stabiliser).
inventory.
status.
wait.
help.
quit.
```

查看背包时会显示每件物品重量：

```prolog
?- inventory.
```

## 8. 运行完整测试

在项目根目录执行：

```bash
PATH="$HOME/Library/Python/3.9/bin:$PATH" \
swipl -q -f tests/turn_tests.pl -t halt
```

```bash
PATH="$HOME/Library/Python/3.9/bin:$PATH" \
swipl -q -f tests/state_tests.pl -g run_state_tests -t halt
```

```bash
PATH="$HOME/Library/Python/3.9/bin:$PATH" \
swipl -q -f tests/rule_tests.pl -g run_rule_tests -t halt
```

```bash
PATH="$HOME/Library/Python/3.9/bin:$PATH" \
swipl -q -f tests/planner_tests.pl -t halt
```

```bash
PATH="$HOME/Library/Python/3.9/bin:$PATH" \
swipl -q -f tests/acceptance_tests.pl -t halt
```

Windows 用户不需要设置 `PATH`，只需确保 `pyperplan` 已安装。

## 9. 展示成功流程

启动：

```prolog
?- start_with_seed(11).
```

按顺序执行：

```prolog
?- n.
?- take(access_card).
?- use(access_card).
?- w.
?- take(uv_lamp).
?- take(stabiliser).
?- e.
?- use(uv_lamp).
?- take(override_chip).
?- use(override_chip).
?- drop(uv_lamp).
?- w.
?- s.
?- take(aurora_mask).
?- e.
?- e.
?- n.
?- use(stabiliser).
```

最终输出：

```text
The mask is safe and ARGUS is restored. You win!
```

## 10. 展示 Magpie 逃跑失败流程

启动：

```prolog
?- start_with_seed(11).
```

使用循环让 Magpie 自己行动并逃跑：

```prolog
?- forall(between(1, 24, _), wait).
```

最终输出：

```text
Magpie escaped with the Aurora Mask. You lose.
```

说明：

- 玩家连续等待，没有去拿面具；
- Magpie 自主寻找面具；
- Magpie 到达 Loading Bay 后触发逃跑失败。

看到 `Magpie escaped with the Aurora Mask. You lose.` 后演示即完成，不需要再输入命令。若继续运行循环，程序会提示游戏已经结束，这属于正常行为。

## 11. 展示 ARGUS 捕获失败流程

这个流程使用测试辅助命令构造高警报和同房状态，用于清楚展示捕获规则。

```prolog
?- start_with_seed(1).
?- apply_effect(set_adversary_at(argus, atrium)).
?- apply_effect(set_player_at(atrium)).
?- apply_effect(add_alarm(4)).
?- wait.
```

最终输出：

```text
ARGUS has captured you. The lockdown wins.
```

说明：

- 玩家与 ARGUS 同房；
- 警报达到 4；
- ARGUS 尚未恢复；
- `check_end/0` 判定捕获失败。

## 12. 展示电源耗尽失败流程

```prolog
?- start_with_seed(1).
?- debug_set_turn_left(1).
?- wait.
```

最终输出：

```text
The backup power failed. You lose.
```

说明：

- `debug_set_turn_left(1)` 只用于展示；
- 下一回合消耗后，备用电源归零。

## 13. 展示时可以使用的调试命令

查看当前计划：

```prolog
?- show_plan.
```

查看阶段、目标、计划版本和重规划原因：

```prolog
?- show_adversary_dynamics.
```

查看真实 Planner 配置：

```prolog
?- planner_self_check.
```

## 14. 常见问题

### 14.1 swipl 命令找不到

检查 SWI-Prolog 是否安装：

```bash
swipl --version
```

macOS 网页安装版可使用完整路径：

```text
/Applications/swipl-win.app/Contents/MacOS/swipl
```

### 14.2 pyperplan 找不到

检查：

```bash
which pyperplan
```

Windows：

```powershell
where pyperplan
```

然后使用：

```prolog
?- set_planner_executable('/实际路径/pyperplan').
```

### 14.3 planner_self_check 显示 not detected

确认 Domain 和 Problem 文件在项目根目录：

```text
adversary_domain.pddl
adversary_problem.pddl
```

### 14.4 游戏没有加载敌人计划

确认以下文件存在：

```text
museum_planner.pl
museum_adversaries.pl
pyperplan_runner.pl
```

然后重新启动：

```prolog
?- [museum_lockdown].
?- start.
```

## 15. 展示前检查清单

- [ ] 已安装 SWI-Prolog
- [ ] 已安装 Pyperplan
- [ ] `planner_self_check` 显示 AVAILABLE
- [ ] 成功流程已经演练一次
- [ ] Magpie 逃跑失败流程已经演练一次
- [ ] ARGUS 捕获失败流程已经演练一次
- [ ] 电源耗尽失败流程已经演练一次
- [ ] 每个成员都能解释自己负责的代码
- [ ] 展示设备上不需要联网
