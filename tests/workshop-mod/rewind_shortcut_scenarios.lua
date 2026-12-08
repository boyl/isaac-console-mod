-- 同一行为契约用于两个语言入口及全部模拟输入适配器。
return function(c)
  local T, state, ui = c.test, c.state, c.ui
  local eq, yes, frame = c.equal, c.truth, c.frame
  local index = TEST_CONFIG.controllerIndex or 0
  local function down(buttons, owner)
    T.buttonPressed = {}
    for _, button in ipairs(buttons) do T.buttonPressed[button] = {[owner or index] = true} end
  end
  local function release()
    down({}); T.actionPressed = {}; frame()
  end
  local function settle()
    frame(); c.update(); c.update()
  end
  local function bind(value)
    yes(ui.applySetting("controller_rewind", value), "binding rejected " .. tostring(value))
    release()
  end
  local function capture(buttons)
    yes(ui.beginCapture("controller_rewind"), "capture unavailable")
    release()
    for _ = 1, 6 do frame() end
    down(buttons); frame()
    -- A/B menu semantics must not cancel or save a recording.
    T.actionTriggers[ButtonAction.ACTION_MENUBACK] = {[index] = true}
    T.actionTriggers[ButtonAction.ACTION_MENUCONFIRM] = {[index] = true}
    frame()
    eq(state.inputMode, "setting_capture", "face button escaped recording")
    release()
    eq(state.controllerCalibration.stage, "confirm", "recording did not reach confirmation")
  end

  c.started(); frame()
  eq(state.controllerRewindBinding, nil, "old save enabled shortcut")
  down({11, 12}); settle()
  eq(#T.executed, 0, "unbound shortcut executed")
  release(); c.open()
  c.setCategory(c.settingsCategory)
  local entries = c.entries()
  local bindEntry, clearEntry
  for _, entry in ipairs(entries) do
    if entry.id == "controller_rewind_bind" then bindEntry = entry end
    if entry.id == "controller_rewind_clear" then clearEntry = entry end
  end
  yes(bindEntry and clearEntry, "built-in rewind binding/clear entries missing")
  eq(bindEntry.name, c.zh and "快捷回溯：关闭" or "Quick Rewind: Off", "disabled label")
  capture({11, 12})
  c.key(Keyboard.KEY_ENTER)
  eq(state.controllerRewindBinding, "11,12", "chord not saved")
  yes(T.saveData:find("controllerRewindBinding=11,12\n", 1, true), "binding not persisted")
  eq(#T.executed, 0, "recording executed rewind")
  TEST_CONFIG.saveFail = true
  eq(ui.applySetting("controller_rewind", "13"), false, "save failure accepted")
  eq(state.controllerRewindBinding, "11,12", "save failure did not roll back")
  TEST_CONFIG.saveFail = false
  c.started(); frame()
  eq(state.controllerRewindBinding, "11,12", "reload lost chord")
  local count = #T.executed
  for _, order in ipairs({{11,12}, {12,11}}) do
    release(); down({order[1]}); frame()
    eq(#T.executed, count, "partial chord fired")
    down(order); frame()
    yes(state.lifecycleRequest ~= nil, "complete chord not queued immediately")
    settle(); count = count + 1
    eq(#T.executed, count, "complete chord execution count")
    eq(T.executed[count], "rewind", "wrong shortcut command")
    for _ = 1, 35 do frame() end
    eq(#T.executed, count, "hold repeated shortcut")
    down({order[1]}); frame(); down(order); settle()
    eq(#T.executed, count, "partial release rearmed shortcut")
  end
  release()
  TEST_CONFIG.playerControllerIndexes = {index, index + 1}
  T.buttonPressed = {[11] = {[index] = true}, [12] = {[index+1] = true}}
  settle(); eq(#T.executed, count, "two controllers formed chord")
  release(); TEST_CONFIG.playerControllerIndexes = {index}

  bind("10,12")
  down({12}); frame(); down({10,12}); frame(); settle(); count = count + 1
  eq(#T.executed, count, "L3 chord did not execute")
  for _ = 1, 40 do frame() end
  eq(state.open, false, "rewind hold opened menu")
  down({10}); for _ = 1, 40 do frame() end
  eq(state.open, false, "partial release opened menu")
  c.key(Keyboard.KEY_F6)
  eq(state.open, true, "held rewind blocked keyboard menu access")
  c.key(Keyboard.KEY_ESCAPE)
  release()
  eq(ui.applySetting("controller_rewind", "10"), false, "single open-key conflict allowed")
  bind("12")
  local savesBeforeNoop = T.saveAttempts
  yes(ui.applySetting("controller_rewind", "012"), "canonical binding rejected")
  eq(T.saveAttempts, savesBeforeNoop, "same binding rewrote save")
  eq(ui.applySetting("controller_open", 12), false, "reverse open-key conflict allowed")
  for _, invalid in ipairs({"", "1,1", "1,2,3", "-1", "32", "1.5", "1,", "a", "1\n2"}) do
    eq(ui.applySetting("controller_rewind", invalid), false, "invalid binding accepted: " .. invalid)
    eq(state.controllerRewindBinding, "12", "invalid binding modified saved choice")
  end
  -- Native pause consumes presses rather than deferring them until resume.
  T.paused = true; down({12}); frame(); T.paused = false; settle()
  eq(#T.executed, count, "pause press leaked on resume")
  release(); down({12}); frame(); settle(); count = count + 1
  eq(#T.executed, count, "single tap failed after pause release")
  c.started(); settle()
  eq(#T.executed, count, "held key retriggered after run reconstruction")
  release(); c.open(); down({12}); frame(); c.key(Keyboard.KEY_ESCAPE); settle()
  eq(#T.executed, count, "menu press leaked after close")
  release()
  state.queue = {command="giveitem c1", total=1, done=0, nextFrame=999999}
  down({12}); frame(); state.queue=nil; settle()
  eq(#T.executed, count, "busy press deferred")
  release(); c.gameEnd(nil, true); release(); down({12}); frame(); settle(); count=count+1
  eq(#T.executed, count, "Game Over did not use Render dispatch")
  c.started(); release(); c.open()

  -- Recording can add a second button after the first is already held.
  yes(ui.beginCapture("controller_rewind"), "second capture unavailable")
  release(); for _=1,6 do frame() end
  down({4}); for _=1,12 do frame() end
  down({4,5}); frame(); down({5}); frame(); release()
  eq(state.controllerCalibration.stage, "confirm", "staggered release lost candidate")
  c.key(Keyboard.KEY_ENTER)
  eq(state.controllerRewindBinding, "4,5", "recorded confirmation/back buttons incorrectly")
  capture({13}); c.key(Keyboard.KEY_ESCAPE)
  eq(state.controllerRewindBinding, "4,5", "cancel changed binding")
  yes(ui.beginCapture("controller_rewind"), "invalid capture unavailable")
  release(); for _=1,6 do frame() end
  down({11,12,13}); frame(); down({11,12}); frame(); release()
  eq(state.controllerCalibration.stage, "detect", "three-key attempt committed a subset")
  TEST_CONFIG.playerControllerIndexes = {index,index+1}
  T.buttonPressed = {[11]={[index]=true},[12]={[index+1]=true}}
  frame(); release()
  eq(state.controllerCalibration.stage, "detect", "cross-controller capture accepted")
  TEST_CONFIG.playerControllerIndexes = {index}
  down({31}); frame(); release(); c.key(Keyboard.KEY_ENTER)
  eq(state.controllerRewindBinding, "31", "capture did not recover after invalid attempt")
  yes(ui.beginCapture("controller_rewind"), "timeout capture unavailable")
  state.controllerCalibration.remainingFrames=1; frame()
  eq(state.inputMode,nil,"capture timeout stuck")
  eq(state.controllerRewindBinding,"31","timeout changed binding")
  TEST_CONFIG.saveFail = true
  eq(c.queueEntry(clearEntry,1), false, "failed clear reported success")
  eq(state.controllerRewindBinding,"31","failed clear removed old binding")
  TEST_CONFIG.saveFail = false
  yes(c.queueEntry(clearEntry,1), "clear action failed")
  eq(state.controllerRewindBinding,nil,"clear retained binding")
  c.started(); release(); down({31}); settle()
  eq(#T.executed,count,"cleared shortcut remained enabled")
  -- 无效或冲突的外部配置不能启用快捷键。
  for _, value in ipairs({"32", "1,2,3", "10", "bad"}) do
    T.saveData = "version=2.4.2\ncontrollerRewindBinding=" .. value .. "\n"
    c.started()
    eq(state.controllerRewindBinding,nil,"invalid saved shortcut enabled: " .. value)
  end
  -- 穷尽当前支持的 raw 按钮值域；默认呼出键 10 单独拒绝。
  for button = 0, 31 do
    if button ~= 10 then
      release(); bind(tostring(button)); down({button}); frame(); settle(); count=count+1
      eq(#T.executed,count,"single-button contract failed for raw " .. button)
      frame(); eq(#T.executed,count,"single-button repeat for raw " .. button)
    end
  end
  release(); bind("31,0")
  eq(state.controllerRewindBinding,"0,31","boundary chord not canonical")
  down({0,31}); frame(); settle(); count=count+1
  eq(#T.executed,count,"boundary chord failed")
  release()
  eq(T.mcmAddCalls, TEST_CONFIG.mcm and 6 or 0, "shortcut added MCM settings")
end
