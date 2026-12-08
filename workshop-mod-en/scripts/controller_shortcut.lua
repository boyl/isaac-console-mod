-- 单/双按钮绑定与按下边沿状态；不依赖游戏对象或按钮枚举。
local Shortcut = {}
Shortcut.__index = Shortcut

function Shortcut.normalize(value)
  if value == nil then return nil, true end
  if type(value) ~= "string" or not (value:match("^%d+$") or value:match("^%d+,%d+$")) then
    return nil, false
  end
  local buttons = {}
  for token in value:gmatch("%d+") do
    local button = tonumber(token)
    if button > 31 then return nil, false end
    buttons[#buttons + 1] = button
  end
  table.sort(buttons)
  if #buttons == 2 and buttons[1] == buttons[2] then return nil, false end
  return table.concat(buttons, ","), true
end

function Shortcut.new()
  return setmetatable({ buttons = {}, trackers = {} }, Shortcut)
end

function Shortcut:reset()
  -- 初次观察必须处于释放状态；生命周期重建不能把旧按住当新按下。
  self.trackers = {}
end

function Shortcut:poll(binding, candidates, pressed, enabled)
  if self.binding ~= binding then
    self.binding, self.buttons = binding, {}
    for token in (binding or ""):gmatch("%d+") do self.buttons[#self.buttons + 1] = tonumber(token) end
    self:reset()
  end
  if #self.buttons == 0 then return nil, false end
  local active, fired, suppressOpen = {}, nil, false
  for _, index in ipairs(candidates) do
    local tracker = self.trackers[index] or { locked = true }
    self.trackers[index], active[index] = tracker, true
    local count = 0
    for _, button in ipairs(self.buttons) do
      if pressed(button, index) then count = count + 1 end
    end
    if count == 0 then
      tracker.locked = false
    elseif not enabled then
      tracker.locked = true
    elseif count == #self.buttons and not tracker.locked then
      tracker.locked = true
      fired = fired or index
    end
    if tracker.locked and count > 0 then suppressOpen = true end
  end
  for index in pairs(self.trackers) do
    if not active[index] then self.trackers[index] = nil end
  end
  return fired, suppressOpen
end

function Shortcut.record(calibration, pressed)
  if calibration.invalidAttempt then
    if #pressed == 0 then
      calibration.invalidAttempt, calibration.recorded, calibration.candidateIndex = nil, nil, nil
      return "retry"
    end
    return "invalid"
  end
  if #pressed == 0 then
    if not calibration.recorded then return "waiting" end
    local buttons = {}
    for button in pairs(calibration.recorded) do buttons[#buttons + 1] = button end
    table.sort(buttons)
    calibration.candidateButton = table.concat(buttons, ",")
    calibration.recorded = nil
    return "recorded"
  end
  calibration.recorded = calibration.recorded or {}
  for _, input in ipairs(pressed) do
    calibration.candidateIndex = calibration.candidateIndex or input.index
    if calibration.candidateIndex ~= input.index then calibration.invalidAttempt = true end
    calibration.recorded[input.button] = true
  end
  local count = 0
  for _ in pairs(calibration.recorded) do count = count + 1 end
  if count > 2 then calibration.invalidAttempt = true end
  return calibration.invalidAttempt and "invalid" or "recording"
end

return Shortcut
