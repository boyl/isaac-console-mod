-- 只用于临时测试局。F8 发出一颗无碰撞弹幕，反向只改变速度，位置由游戏推进。
-- 不调用暂停或给予道具的命令。配合 j510-acceptance-probe 和 j510-pause.mjs。
local mod = RegisterMod("J527 Motion Probe", 1)
local shot, center, sample, eligible
local function log(s) Isaac.DebugString("[J527Motion] " .. s) end
mod:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, function(_, continued)
  shot, sample, eligible = nil, 0, not continued and Game():GetNumPlayers() == 1
  log("newSolo=" .. tostring(eligible))
end)
mod:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, function() shot = nil end)
mod:AddCallback(ModCallbacks.MC_POST_UPDATE, function()
  if not shot or not shot:Exists() then return end
  -- 避免自然落地，仅保持离地高度，不覆写平面坐标和实体帧。
  shot.FallingSpeed, shot.FallingAccel, shot.Height = 0, 0, -20
  local dx = shot.Position.X - center.X
  if math.abs(dx) > 75 and dx * shot.Velocity.X > 0 then
    shot.Velocity = Vector(-shot.Velocity.X, 0)
  end
end)
mod:AddCallback(ModCallbacks.MC_POST_RENDER, function()
  if not eligible or Game():GetNumPlayers() ~= 1 or sample >= 18000 then return end
  local g, player = Game(), Isaac.GetPlayer(0)
  if not shot and not g:IsPaused() and g:GetRoom():IsClear()
      and (Input.IsButtonTriggered(Keyboard.KEY_F8, 0) or Input.IsButtonTriggered(Keyboard.KEY_F8, -2)) then
    center = g:GetRoom():GetCenterPos()
    shot = Isaac.Spawn(EntityType.ENTITY_PROJECTILE, 0, 0, center+Vector(0,-95), Vector(2,0), nil):ToProjectile()
    shot.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
    shot.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
    shot.CollisionDamage, shot.FallingSpeed, shot.FallingAccel, shot.Height = 0, 0, 0, -16
    log("start id=" .. shot.InitSeed)
  end
  if not shot then return end
  if not shot:Exists() then log("lost"); shot=nil; return end
  sample=sample+1
  if sample%15 == 0 then
    local owns = type(IsaacConsoleNativePausePrototype)=="function" and IsaacConsoleNativePausePrototype(2)
    log(string.format("render=%d game=%d paused=%s owned=%s id=%d age=%d x=%.2f y=%.2f c1=%d",
      Isaac.GetFrameCount(), g:GetFrameCount(), tostring(g:IsPaused()), tostring(owns), shot.InitSeed,
      shot.FrameCount, shot.Position.X, shot.Position.Y, player:GetCollectibleNum(1)))
  end
end)
