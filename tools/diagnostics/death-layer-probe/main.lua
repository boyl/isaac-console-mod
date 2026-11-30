-- 用户授权在当前存档测试；不切种子、不写 SaveData、不调用原生组件。
local mod = RegisterMod("Death layer order diagnostic", 1)
local active, dead, enabled = false, false, false
local counts, order, previousFrame = {}, {}, nil
local pixel = Sprite()
pixel:Load("gfx/ui/isaac_console_pixel.anm2", true)
pixel:Play("Idle", true)
local function log(message) Isaac.DebugString("[DeathLayerProbe] " .. message) end
local function marker()
  local w, h = Isaac.GetScreenWidth(), Isaac.GetScreenHeight()
  pixel.Scale = Vector(w, h)
  pixel.Color = Color(0.1, 0.8, 0.2, 1, 0, 0, 0)
  pixel:Render(Vector(0, 0), Vector(0, 0), Vector(0, 0))
  Isaac.RenderText("ALL SHADER CALLBACKS / NO FRAME FILTER / NO NATIVE", 15, h - 30, 1, 1, 1, 1)
end
mod:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function()
  active = true
  dead, enabled, counts, order, previousFrame = false, false, {}, {}, nil
  log("START active=" .. tostring(active) .. " native_pause="
    .. tostring(type(IsaacConsoleNativePausePrototype) == "function")
    .. " native_death=" .. tostring(type(IsaacConsoleNativeDeathOverlay) == "function"))
end)
mod:AddCallback(ModCallbacks.MC_POST_GAME_END, function(_, gameOver)
  dead = gameOver == true
  if active then log("END gameOver=" .. tostring(gameOver)) end
end)
mod:AddCallback(ModCallbacks.MC_POST_RENDER, function()
  if Input.IsButtonTriggered(Keyboard.KEY_F9, 0) then
    log("RESTART current save; no fixed seed")
    return Isaac.ExecuteCommand("restart")
  end
  if not active then return end
  if Input.IsButtonTriggered(Keyboard.KEY_F7, 0) and not Isaac.GetPlayer(0):IsDead() then
    local player = Isaac.GetPlayer(0)
    log("DEATH TakeDamage")
    player:TakeDamage(99, 0, EntityRef(player), 0)
  end
  if Input.IsButtonTriggered(Keyboard.KEY_F8, 0) then
    enabled = not enabled
    log("MARKER enabled=" .. tostring(enabled))
  end
end)
mod:AddCallback(ModCallbacks.MC_GET_SHADER_PARAMS, function(_, name)
  if not active or not dead then
    if name == "DeathLayerDepthProbe" then return { DepthBlock = 0 } end
    return
  end
  local frame = Isaac.GetFrameCount()
  if previousFrame and previousFrame ~= frame then
    if previousFrame % 120 == 0 then
      local parts = {}
      for key, count in pairs(counts) do parts[#parts + 1] = key .. "=" .. count end
      table.sort(parts)
      log("SHADERS frame=" .. previousFrame .. " " .. table.concat(parts, ",")
        .. " order=" .. table.concat(order, ">"))
    end
    counts, order = {}, {}
  end
  previousFrame = frame
  counts[name] = (counts[name] or 0) + 1
  order[#order + 1] = name
  if enabled then marker() end
  if name == "DeathLayerDepthProbe" then return { DepthBlock = enabled and 1 or 0 } end
end)
