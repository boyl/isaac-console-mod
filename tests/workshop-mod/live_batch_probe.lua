-- 仅用于本地实机验收，在已验证的中文候选末尾临时加载。请勿打入发布包。
-- 只在本进程首次继续单人安全房间时运行，覆盖两次暂停切换和后续单次提交。
-- 仅在测试副本中将 __START_SEED__ 替换为授权存档日志中的十进制种子，未替换时跳过。
-- 前置条件为控制台接管暂停、执行后保持菜单开启。退出后恢复原候选并核对控制台存档。
do
  (function()
    local command = "spawn 1000.15.0"
    local used, phase, renders, effects, frozen, history = false, nil, 0, 0
    local function log(event)
      Isaac.DebugString("[QueueQA] " .. event .. " effects=" .. effects ..
        " done=" .. (state.queue and state.queue.done or "-") .. " render=" .. renders ..
        " game=" .. Game():GetFrameCount() .. " owned=" .. tostring(Presentation.nativePauseOwned()))
    end
    local function restore()
      if history then
        state.history = history
        history = nil
        assert(saveState())
      end
    end
    ChineseConsole:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function(_, continued)
      if used then return end
      used = true
      if continued and Game():GetSeeds():GetStartSeed() == tonumber("__START_SEED__")
        and Game():GetNumPlayers() == 1 and Game():GetRoom():IsClear() then
        phase = "ready"
        log("continued")
      else
        log("SKIP unsafe room or new run")
      end
    end)
    ChineseConsole:AddCallback(ModCallbacks.MC_POST_EFFECT_INIT, function(_, effect)
      if phase and state.queue and state.queue.command == command and state.queue.executing
        and effect.Variant == EffectVariant.POOF01 and effect.SubType == 0 then
        effects = effects + 1
        log("effect seed=" .. effect.InitSeed)
      end
    end, EffectVariant.POOF01)
    local function tick()
      if not phase or (Game():IsPaused() and not Presentation.nativePauseOwned()) then return end
      renders = renders + 1
      assert(renders < 2200, "timeout")
      local q, frame = state.queue, Game():GetFrameCount()
      if phase == "ready" then
        if renders < 25 then return end
        assert(not state.open and not q and Game():GetRoom():IsClear() and state.closeAfterRegularCommand == false)
        history = {}
        for i, value in ipairs(state.history) do history[i] = value end
        assert(queueCommand(command, 99) and state.queue.total == 99)
        log("batch-start")
        phase = "open"
      elseif phase == "open" and q and q.done >= 4 then
        setMenuOpen(true)
        log("menu-open")
        assert(Presentation.nativePauseOwned())
        frozen, phase = frame, "busy"
      elseif phase == "busy" and q and q.done >= 6 then
        assert(not queueCommand(command, 1) and state.queue == q and state.toast.kind == "warning")
        log("busy-rejected " .. state.toast.primary)
        phase = "close"
      elseif phase == "close" and q and q.done >= 40 then
        log("paused-progress delta=" .. (frame - frozen))
        assert(frame == frozen and Presentation.nativePauseOwned())
        setMenuOpen(false)
        frozen, phase = frame, "reopen"
      elseif phase == "reopen" and q and q.done >= 50 then
        log("resumed-progress delta=" .. (frame - frozen))
        assert(frame > frozen and not Presentation.nativePauseOwned())
        setMenuOpen(true)
        frozen, phase = frame, "finish"
      elseif phase == "finish" and not q then
        log("batch-finished " .. tostring(state.history[1]))
        assert(frame == frozen and Presentation.nativePauseOwned())
        assert(state.history[1] == command .. " ×99" and state.toast.kind == "success")
        assert(queueCommand(command, 1) and state.queue.total == 1)
        phase = "single"
      elseif phase == "single" and not q then
        log("single-finished " .. tostring(state.history[1]))
        assert(state.history[1] == command and state.toast.kind == "success")
        restore()
        setMenuOpen(false)
        frozen, phase = frame, "settle"
      elseif phase == "settle" and frame >= frozen + 40 then
        assert(not state.queue and not state.lifecycleRequest and not state.lifecycleReceipt)
        log("resumed-after-batch")
        setMenuOpen(true)
        assert(effects == 100, "unexpected effect count " .. effects)
        phase = nil
        log("PASS")
      end
    end
    ChineseConsole:AddCallback(ModCallbacks.MC_POST_RENDER, function()
      if not phase then return end
      local ok, reason = pcall(tick)
      if not ok then
        log("FAIL " .. phase .. " " .. tostring(reason))
        phase = nil
        restore()
      end
    end)
    ChineseConsole:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, function()
      if phase then log("INTERRUPTED " .. phase); phase = nil; restore() end
    end)
  end)()
end
