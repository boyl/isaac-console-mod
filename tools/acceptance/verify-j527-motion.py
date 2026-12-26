"""复核隔离测试局中两次暂停、弹幕、道具和恢复。参数为游戏与本次进程的原生日志。"""
import itertools
import re
import sys
from pathlib import Path


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def verify(game, native):
    require("1.9.7.22.J527" in game and "[J527Motion] newSolo=true" in game, "缺少 J527 单人新局")
    require("LOADED native-pause 0.2.6" in native and "HOOKS result=PASS" in native, "组件未启用")
    require(len(set(re.findall(r"pid=(\d+)", native))) == 1, "必须只传入本轮 PID")
    require(re.findall(r"\b(ACQUIRE|RELEASE|OWNERSHIP_LOST)\b", native)
            == ["ACQUIRE", "RELEASE"] * 2, "暂停归属不符")
    require(not re.search(r"Lua error|error in |stack traceback|command stalled|\[J527Motion\] lost",
                          game, re.I), "存在异常或弹幕丢失")
    require(game.count("Adding collectible 1 (The Sad Onion) to player 0") == 1, "给予次数错误")
    pattern = (r"\[J527Motion\] render=(\d+) game=(\d+) paused=(\w+) owned=(\w+) "
               r"id=(\d+) age=(\d+) x=([-\d.]+) y=([-\d.]+) c1=(\d+)")
    rows = re.findall(pattern, game)
    require(len({r[4] for r in rows}) == 1, "弹幕身份不连续")
    phases = [(key, list(group)) for key, group in itertools.groupby(rows, key=lambda r: r[2:4])]
    active, paused = ("false", "false"), ("true", "true")
    keys = [key for key, group in phases]
    expected = [active, paused, active, paused, active]
    require(keys in (expected, expected + [("true", "false")]), "开关顺序错误")
    for i, (key, group) in enumerate(phases[:5]):
        a, b = group[0], group[-1]
        require(len(group) >= 8 and all(int(y[0]) > int(x[0]) for x, y in zip(group, group[1:])),
                "渲染帧样本不足或不递增")
        if key == paused:
            require(len({(r[1], r[5:8]) for r in group}) == 1, "暂停时游戏帧或弹幕变化")
        else:
            require(int(b[1]) > int(a[1]) and int(b[5]) > int(a[5])
                    and len({r[6:8] for r in group}) > 1, "活动时游戏帧或弹幕没有推进")
        print(f"{i+1} n={len(group)} render={a[0]}..{b[0]} game={a[1]}..{b[1]} "
              f"age={a[5]}..{b[5]} x={a[6]}..{b[6]} c1={a[8]}..{b[8]}")
    require([item for item, _ in itertools.groupby(r[8] for r in phases[1][1])] == ["0", "1"]
            and all(r[8] == "1" for _, group in phases[2:] for r in group), "道具数量不符")
    print(f"J527_MOTION_PASS id={rows[0][4]} phases=5 cycles=2")


if __name__ == "__main__":
    verify(*(Path(path).read_text(encoding="utf-8-sig") for path in sys.argv[1:]))
