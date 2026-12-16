local ConsoleUI = RegisterMod("Console UI", 1)
local Catalog = include("scripts.data")
local CommandSpecs = include("scripts.command_specs")
local CommandCatalog = include("scripts.command_catalog")
local EnglishAliases = include("scripts.english_aliases")
local OfficialObjects = include("scripts.official_objects")

ConsoleUI.pedestals = include("scripts.collectible_pedestals")
ConsoleUI.keyboard = include("scripts.keyboard_input")
ConsoleUI.rewindShortcut = include("scripts.controller_shortcut").new()

local VERSION = "2.5.4-en.33"
local GRID_COLUMNS = 2
local ITEMS_PER_PAGE = 8
local CATEGORIES_PER_PAGE = 6
local MAX_HISTORY = 8
local MAX_SAVE_BYTES = 64 * 1024
local MAX_FAVORITES = 2048
local LIMITS = {
  repeatDelayFrames = 7,
  commandStallRenders = 180,
  maxControllerButton = 31,
  controllerOpenHoldFrames = 30,
  controllerRemoveHoldFrames = 30,
  controllerCalibrationReleaseFrames = 6,
  controllerCalibrationStableFrames = 8,
  controllerCalibrationTimeoutFrames = 600,
}
local DEFAULT_OPEN_KEY = Keyboard.KEY_F6

local OPEN_KEY_NAMES = {}
for name, value in pairs(Keyboard) do
  if type(name) == "string" and name:match("^KEY_") and type(value) == "number"
      and OPEN_KEY_NAMES[value] == nil then
    OPEN_KEY_NAMES[value] = name:sub(5)
  end
end

local RESERVED_OPEN_KEYS = {}
local function reserveOpenKey(key)
  if type(key) == "number" then RESERVED_OPEN_KEYS[key] = true end
end
for _, key in ipairs({
    Keyboard.KEY_ESCAPE, Keyboard.KEY_ENTER, Keyboard.KEY_BACKSPACE,
    Keyboard.KEY_UP, Keyboard.KEY_DOWN, Keyboard.KEY_LEFT, Keyboard.KEY_RIGHT,
    Keyboard.KEY_PAGE_UP, Keyboard.KEY_PAGE_DOWN, Keyboard.KEY_SLASH,
    Keyboard.KEY_C, Keyboard.KEY_D, Keyboard.KEY_F, Keyboard.KEY_R,
    Keyboard.KEY_MINUS, Keyboard.KEY_EQUAL, Keyboard.KEY_KP_ADD,
  }) do reserveOpenKey(key) end

local function isValidOpenKey(key)
  key = tonumber(key)
  return key ~= nil and key == math.floor(key)
    and OPEN_KEY_NAMES[key] ~= nil and not RESERVED_OPEN_KEYS[key]
end

local function openKeyName(key)
  return OPEN_KEY_NAMES[tonumber(key)] or "F6"
end

local function controllerButton(name, fallback)
  return (type(Controller) == "table" and Controller[name]) or fallback
end

local function normalizeControllerButton(value)
  value = tonumber(value)
  if value == nil or value ~= math.floor(value)
      or value < 0 or value > LIMITS.maxControllerButton then return nil end
  return value
end

local CONTROLLER_DPAD_LEFT = controllerButton("DPAD_LEFT", 0)
local CONTROLLER_DPAD_RIGHT = controllerButton("DPAD_RIGHT", 1)
local CONTROLLER_DPAD_UP = controllerButton("DPAD_UP", 2)
local CONTROLLER_DPAD_DOWN = controllerButton("DPAD_DOWN", 3)
local CONTROLLER_CONFIRM = controllerButton("BUTTON_A", 4)
local CONTROLLER_BACK = controllerButton("BUTTON_B", 5)
local CONTROLLER_FAVORITE = controllerButton("BUTTON_X", 6)
local CONTROLLER_OPEN_BUTTONS = { named = controllerButton("STICK_LEFT"), legacy = 10 }
local CONTROLLER_REPEAT_DECREASE = controllerButton("BUMPER_LEFT")
local CONTROLLER_REPEAT_INCREASE = controllerButton("BUMPER_RIGHT")
local CONTROLLER_PAGE_PREVIOUS = controllerButton("TRIGGER_LEFT")
local CONTROLLER_PAGE_NEXT = controllerButton("TRIGGER_RIGHT")

local COLORS = {
  overlay = Color(0.025, 0.018, 0.025, 0.99, 0, 0, 0),
  panel = Color(0.075, 0.047, 0.066, 1.00, 0, 0, 0),
  sidebar = Color(0.105, 0.061, 0.087, 1.00, 0, 0, 0),
  card = Color(0.145, 0.083, 0.105, 1.00, 0, 0, 0),
  cardHover = Color(0.245, 0.115, 0.145, 1.00, 0, 0, 0),
  selected = Color(0.425, 0.160, 0.220, 1.00, 0, 0, 0),
  accent = Color(0.930, 0.300, 0.390, 1.00, 0, 0, 0),
  gold = Color(0.720, 0.450, 0.160, 1.00, 0, 0, 0),
  favoriteOff = Color(0.690, 0.580, 0.620, 1.00, 0, 0, 0),
  disabled = Color(0.255, 0.225, 0.235, 1.00, 0, 0, 0),
  shadow = Color(0.000, 0.000, 0.000, 0.45, 0, 0, 0),
}

local TEXT = {
  main = KColor(0.98, 0.95, 0.91, 1.00),
  muted = KColor(0.69, 0.58, 0.62, 1.00),
  accent = KColor(1.00, 0.42, 0.50, 1.00),
  gold = KColor(1.00, 0.72, 0.31, 1.00),
  green = KColor(0.42, 0.94, 0.64, 1.00),
  warning = KColor(1.00, 0.69, 0.28, 1.00),
}

local function debugLog(message)
  pcall(function() Isaac.DebugString("[Console UI] " .. tostring(message)) end)
end

-- The English edition always uses its bundled font pair. This keeps the
-- measured UI independent of the game's selected language and resource pack.
local IS_REPENTANCE_PLUS = REPENTANCE_PLUS == true
function ConsoleUI.controllerAction(name)
  local value = type(ButtonAction) == "table" and ButtonAction[name] or nil
  return type(value) == "number" and value or nil
end

local CONTROLLER_ACTION_CONFIRM = ConsoleUI.controllerAction("ACTION_MENUCONFIRM")
local CONTROLLER_ACTION_BACK = ConsoleUI.controllerAction("ACTION_MENUBACK")
local CONTROLLER_ACTION_FAVORITE = ConsoleUI.controllerAction("ACTION_MENUEX")
  or ConsoleUI.controllerAction("ACTION_MENUTAB")
local CONTROLLER_ACTION_LEFT = ConsoleUI.controllerAction("ACTION_MENULEFT")
local CONTROLLER_ACTION_RIGHT = ConsoleUI.controllerAction("ACTION_MENURIGHT")
local CONTROLLER_ACTION_UP = ConsoleUI.controllerAction("ACTION_MENUUP")
local CONTROLLER_ACTION_DOWN = ConsoleUI.controllerAction("ACTION_MENUDOWN")
local CONTROLLER_ACTION_RESTART = ConsoleUI.controllerAction("ACTION_RESTART")
-- Keep the previously verified raw fallback only when no semantic event is
-- reported. Modern X/Y roles are selected by MENUEX capability below.
local CONTROLLER_INPUT_COMPATIBILITY
if IS_REPENTANCE_PLUS then
  CONTROLLER_INPUT_COMPATIBILITY = { favorite = 4 }
else
  CONTROLLER_INPUT_COMPATIBILITY = {
    confirm = CONTROLLER_CONFIRM,
    back = CONTROLLER_BACK,
    favorite = CONTROLLER_FAVORITE,
  }
end
CONTROLLER_INPUT_COMPATIBILITY.repeatDecreaseAction = ConsoleUI.controllerAction("ACTION_MENULB")
-- Runtimes exposing MENUEX distinguish X (extra action) from Y (menu tab).
-- Resolve capabilities and enum values, never infer a physical Y number.
CONTROLLER_INPUT_COMPATIBILITY.detailsAction = ConsoleUI.controllerAction("ACTION_MENUEX")
  and ConsoleUI.controllerAction("ACTION_MENUTAB") or nil
CONTROLLER_INPUT_COMPATIBILITY.detailsButton = not CONTROLLER_INPUT_COMPATIBILITY.detailsAction
  and controllerButton("BUTTON_Y") or nil
CONTROLLER_INPUT_COMPATIBILITY.repeatIncreaseAction = ConsoleUI.controllerAction("ACTION_MENURB")
CONTROLLER_INPUT_COMPATIBILITY.pagePreviousAction = ConsoleUI.controllerAction("ACTION_MENULT")
CONTROLLER_INPUT_COMPATIBILITY.pageNextAction = ConsoleUI.controllerAction("ACTION_MENURT")
CONTROLLER_INPUT_COMPATIBILITY.triggerPressThreshold = 0.55
CONTROLLER_INPUT_COMPATIBILITY.triggerReleaseThreshold = 0.35
debugLog("controller semantics: favorite=" .. tostring(CONTROLLER_ACTION_FAVORITE)
  .. "; details=" .. tostring(CONTROLLER_INPUT_COMPATIBILITY.detailsAction)
  .. "; raw-details=" .. tostring(CONTROLLER_INPUT_COMPATIBILITY.detailsButton))

local fontRoot = "resources/font/"
local fontKind = "bundled Fusion Pixel"
local font10, font12 = Font(), Font()
local fontLoaded = false
local fontLoadError = "no font candidates were attempted"
local attemptedRoots, loadErrors = {}, {}

local function validateFontPair(candidate10, candidate12)
  local ok, loaded10, loaded12, width10, width12 = pcall(function()
    return candidate10:IsLoaded(), candidate12:IsLoaded(),
      candidate10:GetStringWidthUTF8("CONSOLE UI ABC 123"),
      candidate12:GetStringWidthUTF8("CONSOLE UI ABC 123")
  end)
  if not ok then return false, tostring(loaded10) end
  width10, width12 = tonumber(width10) or 0, tonumber(width12) or 0
  if loaded10 ~= true then return false, "10px IsLoaded=false" end
  if loaded12 ~= true then return false, "12px IsLoaded=false" end
  if width10 <= 0 then return false, "10px UTF8 width=" .. tostring(width10) end
  if width12 <= 0 then return false, "12px UTF8 width=" .. tostring(width12) end
  return true, nil, width10, width12
end

local function tryFontPair(root, file10, file12, customFont, kind)
  attemptedRoots[#attemptedRoots + 1] = root
  local candidate10, candidate12 = Font(), Font()
  local loadOk, loadError = pcall(function()
    if customFont then
      candidate10:Load(root .. file10, "")
      candidate12:Load(root .. file12, "")
    else
      candidate10:Load(root .. file10)
      candidate12:Load(root .. file12)
    end
  end)
  if not loadOk then
    loadErrors[#loadErrors + 1] = root .. ": " .. tostring(loadError)
    return false
  end
  local valid, validationError, width10, width12 = validateFontPair(candidate10, candidate12)
  if not valid then
    loadErrors[#loadErrors + 1] = root .. ": " .. tostring(validationError)
    return false
  end
  font10, font12 = candidate10, candidate12
  fontRoot, fontKind = root, kind
  fontLoaded, fontLoadError = true, nil
  debugLog("font accepted: " .. kind .. "; root=" .. root
    .. "; widths=" .. tostring(width10) .. "/" .. tostring(width12))
  return true
end

local function normalizePath(value)
  return tostring(value or ""):gsub("\\", "/")
end

local function modRootFromRequireError(requireError)
  if type(requireError) ~= "string" then return "" end
  for candidate in requireError:gmatch("no file '([^']-%.lua)'") do
    local path = normalizePath(candidate)
    if path:sub(-5) == "/.lua" then
      local root = path:sub(1, -5)
      if root:lower():match("/mods/[^/]+/$") then return root end
    end
  end
  return ""
end

local function getCurrentModPath()
  if debug and debug.getinfo then
    local info = debug.getinfo(getCurrentModPath)
    local source = info and info.source or ""
    if source:sub(1, 1) == "@" then source = source:sub(2) end
    source = normalizePath(source)
    local root = source:match("^(.*[/])") or ""
    if root ~= "" then return root end
  end
  local _, requireError = pcall(require, "")
  return modRootFromRequireError(requireError)
end

local bundledRoots, seenRoots = {}, {}
local function addBundledRoot(root)
  root = normalizePath(root)
  if root ~= "" and not seenRoots[root] then
    bundledRoots[#bundledRoots + 1] = root
    seenRoots[root] = true
  end
end
local discoveredRoot = getCurrentModPath()
if discoveredRoot ~= "" then addBundledRoot(discoveredRoot .. "resources/font/") end
addBundledRoot("../mods/console_ui_workshop_3779128726/resources/font/")
addBundledRoot("../mods/console_ui_workshop/resources/font/")
addBundledRoot("resources/font/")
for _, candidateRoot in ipairs(bundledRoots) do
  if tryFontPair(candidateRoot,
    "fusion/10.fnt", "fusion/12.fnt", true,
    "bundled Fusion Pixel") then break end
end

if not fontLoaded then fontLoadError = table.concat(loadErrors, " | ") end
debugLog("v" .. VERSION .. "; runtime=" .. (IS_REPENTANCE_PLUS and "Repentance+" or "Repentance")
  .. "; font=" .. fontKind .. "; root=" .. fontRoot)
debugLog("font roots tried: " .. table.concat(attemptedRoots, " | "))
if not fontLoaded then debugLog("font check FAILED: " .. tostring(fontLoadError)) end
local pixel = Sprite()
pixel:Load("gfx/ui/isaac_console_pixel.anm2", true)
pixel:Play("Idle", true)

local state = {
  open = false,
  categoryIndex = 1,
  categoryPage = 1,
  selection = 1,
  page = 1,
  sidebarFocus = false,
  initialMenuFocusResolved = false,
  repeatCount = 1,
  favorites = {},
  favoriteOrder = {},
  favoriteOrderNeedsCatalogMigration = false,
  history = {},
  search = "",
  inputMode = nil,
  searchSelectAll = false,
  manualCommand = "giveitem c182",
  commandSelectAll = false,
  commandHistoryIndex = nil,
  commandHistoryDraft = nil,
  commandHistoryDraftRepeat = nil,
  mouseDown = false,
  rightMouseDown = false,
  hudWasVisible = true,
  queue = nil,
  lifecycleRequest = nil,
  lifecycleReceipt = nil,
  unknownCommandConfirmation = nil,
  toast = nil,
  toastFramesRemaining = 0,
  lastGameFrame = nil,
  startupHintShown = false,
  startupHintEnabled = true,
  closeAfterRegularCommand = true,
  fullscreenCursorEnabled = true,
  pedestalEnabled = false,
  loaded = false,
  layoutSignature = nil,
  detailEntryId = nil,
  detailPage = 1,
  controllerOpenHold = 0,
  controllerOpenLatched = false,
  controllerOpenIndex = nil,
  controllerOpenSource = nil,
  controllerOpenValue = nil,
  controllerCalibration = nil,
  controllerCandidateSnapshot = nil,
  controllerEnumerationFailureLogged = false,
  controllerIndex = nil,
  controllerConfirmHold = 0,
  controllerConfirmCommand = nil,
  controllerConfirmRemoveCommand = nil,
  controllerConfirmRemoveMessage = nil,
  controllerConfirmRepeat = 1,
  controllerConfirmRepeatMax = nil,
  controllerConfirmIndex = nil,
  controllerConfirmSource = nil,
  controllerConfirmValue = nil,
  controllerConfirmTrustedUnknown = false,
  controllerConfirmRawPassthrough = false,
  controllerConfirmGroundPickup = nil,
  pointerActive = false,
  lastMouseX = nil,
  lastMouseY = nil,
  controlMode = "keyboard",
  openKey = DEFAULT_OPEN_KEY,
  controllerFavoriteButton = nil,
  controllerOpenFallbackButton = nil,
  controllerRewindBinding = nil,
  eidSuppressed = false,
  eidWasHidden = nil,
  nativePauseSuspended = false,
  runEndState = "active",
  keyboardEnterPressed = false,
  inputLease = nil,
  controllerShoulderLatch = {},
  customCommands = include("scripts.custom_commands").new(),
  customEditId = nil,
  customEditStage = nil,
  customDraftCommand = "",
  customDraftName = "",
  customSelectAll = false,
  customHistoryIndex = nil,
  customHistoryDraft = nil,
  customDeleteConfirmationId = nil,
}

local Presentation = {
  lateOverlayEnabled = true, -- Lua death-menu layering; known Rep+ restart-fade defect is documented.
  hdRoot = normalizePath(getCurrentModPath()):match("(mods/[^/]+/)$") or "mods/console_ui_workshop/",
  typographyModule = include("scripts.typography"),
  itemIconsModule = include("scripts.item_icons"),
  hdCoverage = include("resources.font.hd.coverage"),
  toastDurations = { success = 30, default = 60 },
  toastColors = {
    info = TEXT.main,
    success = TEXT.green,
    warning = TEXT.warning,
    error = TEXT.accent,
  },
}
local InputSettingsUI = {}

function InputSettingsUI.isReservedButton(value)
  value = normalizeControllerButton(value)
  if value == nil then return true end
  local reserved = {
    CONTROLLER_DPAD_LEFT, CONTROLLER_DPAD_RIGHT, CONTROLLER_DPAD_UP, CONTROLLER_DPAD_DOWN,
    CONTROLLER_CONFIRM, CONTROLLER_BACK, CONTROLLER_FAVORITE,
    controllerButton("BUTTON_Y"), CONTROLLER_REPEAT_DECREASE, CONTROLLER_REPEAT_INCREASE,
    CONTROLLER_PAGE_PREVIOUS, CONTROLLER_PAGE_NEXT,
  }
  for _, button in ipairs(reserved) do
    if button ~= nil and value == button then return true end
  end
  return state.controllerFavoriteButton ~= nil and value == state.controllerFavoriteButton
end
local lifecycleDispatcher = { registered = false }

function lifecycleDispatcher.disarm()
  if not lifecycleDispatcher.registered then return end
  ConsoleUI:RemoveCallback(ModCallbacks.MC_POST_RENDER, lifecycleDispatcher.dispatch)
  lifecycleDispatcher.registered = false
end
function lifecycleDispatcher.arm()
  if lifecycleDispatcher.registered then return end
  assert(type(lifecycleDispatcher.dispatch) == "function", "lifecycle dispatcher is not initialized")
  ConsoleUI:AddCallback(ModCallbacks.MC_POST_RENDER, lifecycleDispatcher.dispatch)
  lifecycleDispatcher.registered = true
end

local function suppressEidOverlay()
  if type(EID) ~= "table" or type(EID.isHidden) ~= "boolean" then return end
  if not state.eidSuppressed then
    state.eidSuppressed = true
    state.eidWasHidden = EID.isHidden
  end
  EID.isHidden = true
end

local function restoreEidOverlay()
  if not state.eidSuppressed then return end
  local wasHidden = state.eidWasHidden == true
  state.eidSuppressed = false
  state.eidWasHidden = nil
  if type(EID) == "table" and type(EID.isHidden) == "boolean" then
    EID.isHidden = wasHidden
  end
end
-- Native pause experiment: this bridge exists only with the prototype DLL loaded.
Presentation.updatePauseAvailable = REPENTOGON ~= nil and ModCallbacks.MC_PRE_UPDATE ~= nil
function Presentation.nativePauseOwned()
  if Presentation.updatePauseAvailable then return state.open and not Game():IsPauseMenuOpen() end
  return type(IsaacConsoleNativePausePrototype) == "function"
    and IsaacConsoleNativePausePrototype(2) == true
end
function Presentation.deathOverlay(active)
  if type(IsaacConsoleNativeDeathOverlay) == "function" then
    return IsaacConsoleNativeDeathOverlay(active and 1 or 0) == true
  end
  return false
end
local function setMenuOpen(open)
  open = open == true
  if not open then Presentation.deathOverlay(false) end
  if open == state.open then
    if open then suppressEidOverlay() else restoreEidOverlay() end
    return
  end
  local hudOk, hud = pcall(function() return Game():GetHUD() end)
  if open then
    suppressEidOverlay()
    if hudOk and hud then
      local visibleOk, visible = pcall(function() return hud:IsVisible() end)
      state.hudWasVisible = not visibleOk or visible ~= false
      pcall(function() hud:SetVisible(false) end)
    end
  else
    restoreEidOverlay()
    if hudOk and hud then
      pcall(function() hud:SetVisible(state.hudWasVisible ~= false) end)
    end
  end
  state.open = open
  if not Presentation.updatePauseAvailable and type(IsaacConsoleNativePausePrototype) == "function" then
    IsaacConsoleNativePausePrototype(open and 1 or 0)
  end
  if not open then
    state.inputMode = nil
    state.searchSelectAll = false
    state.commandSelectAll = false
    state.commandHistoryIndex = nil
    state.commandHistoryDraft = nil
    state.commandHistoryDraftRepeat = nil
    state.unknownCommandConfirmation = nil
    state.customEditId = nil
    state.customEditStage = nil
    state.customSelectAll = false
    state.customDeleteConfirmationId = nil
    state.controllerCalibration = nil
    state.nativePauseSuspended = false
    state.controllerConfirmHold = 0
    state.controllerConfirmCommand = nil
    state.controllerConfirmRemoveCommand = nil
    state.controllerConfirmRemoveMessage = nil
    state.controllerConfirmRepeat = 1
    state.controllerConfirmRepeatMax = nil
    state.controllerConfirmIndex = nil
    state.controllerConfirmSource = nil
    state.controllerConfirmValue = nil
    state.controllerConfirmTrustedUnknown = false
    state.controllerConfirmGroundPickup = nil
    state.controllerConfirmRawPassthrough = false
    state.controllerShoulderLatch = {}
  end
end

for _, category in ipairs(CommandCatalog.categories) do
  Catalog.categories[#Catalog.categories + 1] = category
end
for _, command in ipairs(CommandCatalog.commands) do
  Catalog.commands[#Catalog.commands + 1] = command
end

local categoryById = {}
for index, category in ipairs(Catalog.categories) do
  categoryById[category.id] = { value = category, index = index }
end

local allEntries = {}
local completeEntries = {}
local completeCatalogLoaded = false
local knownItemIds = {}
local FavoriteModel = { catalogReady = false, entryByKey = {} }
local stageCommandWhitelists = { normal = {}, greed = {} }
local officialGrantCache = {}
local sharedItemConfig = nil
local sharedItemConfigResolved = false

-- These are the resource deltas exposed by the game's ItemConfig API. They
-- identify pickup-time grants without maintaining a guessed collectible list.
local OFFICIAL_GRANT_FIELDS = {
  "AddCoins", "AddKeys", "AddBombs", "AddHearts", "AddMaxHearts",
  "AddSoulHearts", "AddBlackHearts",
}

local function getSharedItemConfig()
  if not sharedItemConfigResolved then
    sharedItemConfigResolved = true
    local ok, itemConfig = pcall(Isaac.GetItemConfig)
    if ok then sharedItemConfig = itemConfig end
  end
  return sharedItemConfig
end

Presentation.itemIcons = Presentation.itemIconsModule.new(getSharedItemConfig, debugLog)

local function objectKey(objectType, id)
  return tostring(objectType or "") .. ":" .. tostring(id or "")
end

function FavoriteModel.canonicalCommandText(value)
  return tostring(value or ""):lower():match("^%s*(.-)%s*$"):gsub("%s+", " ")
end

function FavoriteModel.encodeFavoriteSegment(value)
  return (tostring(value or ""):gsub("([^%w._%-])", function(char)
    return string.format("%%%02X", string.byte(char))
  end))
end

function FavoriteModel.commandFavoriteKey(command, spec)
  local action = command.catalogAction
  assert(action == "execute" or action == "manual" or action == "disabled",
    "invalid favorite command action: " .. tostring(action))
  local mode = command.cat == "stage"
    and (command.stageMode == "greed" and "greed" or "normal") or "any"
  local commandText = action == "execute" and FavoriteModel.canonicalCommandText(command.cmd) or "-"
  return table.concat({
    "m", FavoriteModel.encodeFavoriteSegment(spec.id), action, mode, FavoriteModel.encodeFavoriteSegment(commandText),
  }, ":")
end

function FavoriteModel.registerEntry(entry)
  local key = assert(entry and entry.objectKey, "favorite entry key is missing")
  assert(not FavoriteModel.entryByKey[key], "duplicate favorite entry key: " .. key)
  FavoriteModel.entryByKey[key] = entry
end

local function normalizeSearchText(value)
  value = tostring(value or ""):lower()
  local spaced = value:gsub("[^%w]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return spaced .. " " .. spaced:gsub("%s+", "")
end

local function buildSearchText(entry)
  local parts = {
    entry.name or "",
    entry.en or "",
    entry.cmd or "",
    tostring(entry.id or ""),
  }
  local itemId = tonumber(entry.id)
  if entry.kind == "item" and itemId and entry.objectType == "c" then
    parts[#parts + 1] = EnglishAliases[itemId] or ""
  end
  parts[#parts + 1] = normalizeSearchText(entry.name)
  parts[#parts + 1] = normalizeSearchText(entry.en)
  return table.concat(parts, " "):lower()
end

for _, item in ipairs(Catalog.items) do
  item.cmd = "giveitem c" .. tostring(item.id)
  item.kind = "item"
  item.objectType = "c"
  item.objectKey = objectKey(item.objectType, item.id)
  item.canFavorite = true
  item.canRemove = true
  item.repeatMax = 99
  item.searchText = buildSearchText(item)
  FavoriteModel.registerEntry(item)
  knownItemIds[item.id] = true
  allEntries[#allEntries + 1] = item
end
for _, command in ipairs(Catalog.commands) do
  local commandVerb = tostring(command.cmd or ""):lower():match("^(%S+)")
  local spec = CommandSpecs.byId[command.commandId] or CommandSpecs.byVerb[commandVerb]
  assert(spec, "missing command contract for catalog entry: " .. tostring(command.commandId or command.cmd))
  command.commandSpec = spec
  command.catalogAction = command.catalogAction
    or ((spec.mode == "output" or spec.mode == "disabled") and "disabled" or "execute")
  command.cmd = command.cmd or spec.syntax
  command.commandTemplate = spec.template
  command.displayCommand = spec.syntax
  command.kind = "command"
  command.objectKey = FavoriteModel.commandFavoriteKey(command, spec)
  command.canFavorite = true
  command.canRemove = tostring(command.cmd or ""):match("^giveitem%s+c%d+%s*$") ~= nil
  command.repeatMax = tonumber(command.repeatMax) or spec.repeatMax or 1
  command.searchText = buildSearchText(command)
  FavoriteModel.registerEntry(command)
  if command.cat == "stage" then
    local mode = command.stageMode == "greed" and "greed" or "normal"
    stageCommandWhitelists[mode][tostring(command.cmd or ""):lower()] = true
  end
  allEntries[#allEntries + 1] = command
end

InputSettingsUI.specs = {
  pedestal = { field = "pedestalEnabled", default = false, device = "boolean" },
  keyboard_open = { field = "openKey", default = DEFAULT_OPEN_KEY, device = "keyboard" },
  controller_favorite = { field = "controllerFavoriteButton", default = nil, device = "controller" },
  controller_open = { field = "controllerOpenFallbackButton", default = nil, device = "controller" },
  controller_rewind = { field = "controllerRewindBinding", default = nil, device = "controller" },
  startup_hint = { field = "startupHintEnabled", default = true, device = "boolean" },
  close_after_command = { field = "closeAfterRegularCommand", default = true, device = "boolean" },
  hd_font = { field = "hdFontEnabled", default = false, device = "boolean" },
  fullscreen_cursor = { field = "fullscreenCursorEnabled", default = true, device = "boolean" },
}
InputSettingsUI.entries = {
  { id = "keyboard_open_bind", name = "Keyboard Open", icon = "KEY",
    kind = "setting_capture", settingId = "keyboard_open" },
  { id = "keyboard_open_reset", name = "Keyboard Default: F6", icon = "RST",
    kind = "setting_reset", settingId = "keyboard_open" },
  { id = "controller_favorite_bind", name = "Controller Favorite", icon = "FAV",
    kind = "setting_capture", settingId = "controller_favorite" },
  { id = "controller_favorite_reset", name = "Controller Favorite: Auto", icon = "RST",
    kind = "setting_reset", settingId = "controller_favorite" },
  { id = "controller_open_calibrate", name = "Controller Open", icon = "IN",
    kind = "setting_capture", settingId = "controller_open" },
  { id = "controller_open_reset", name = "Controller Open: Auto", icon = "RST",
    kind = "setting_reset", settingId = "controller_open" },
  { id = "startup_hint_toggle", name = "Startup Key Hint", icon = "TIP",
    kind = "setting_toggle", settingId = "startup_hint" },
  { id = "close_after_command_toggle", name = "Close After Regular Command", icon = "CLS",
    kind = "setting_toggle", settingId = "close_after_command" },
  { id = "fullscreen_cursor_toggle", name = "Fullscreen Console Cursor", icon = "PTR",
    kind = "setting_toggle", settingId = "fullscreen_cursor" },
  { id = "hd_font_toggle", name = "HD Font", en = "HD Font", icon = "T",
    kind = "setting_toggle", settingId = "hd_font" },
  { id = "pedestal_toggle", name = "Ground Spawn (incl. Pedestals)", en = "Ground Spawn (incl. Pedestals)", icon = "P",
    kind = "setting_toggle", settingId = "pedestal" },
}
InputSettingsUI.entries[#InputSettingsUI.entries + 1] = {
  id = "controller_rewind_bind", name = "Quick Rewind", en = "Quick Rewind", icon = "R",
  kind = "setting_capture", settingId = "controller_rewind",
}
InputSettingsUI.entries[#InputSettingsUI.entries + 1] = {
  id = "controller_rewind_clear", name = "Clear Rewind Binding", en = "Clear Rewind Binding", icon = "R",
  kind = "setting_reset", settingId = "controller_rewind",
}
for _, entry in ipairs(InputSettingsUI.entries) do
  entry.cat = "input_settings"
  entry.tier = "A"
  entry.catalogAction = "input_setting"
  entry.canFavorite = false
  entry.canRemove = false
end
InputSettingsUI.calibrateEntry = InputSettingsUI.entries[5]
InputSettingsUI.resetEntry = InputSettingsUI.entries[6]
local CustomCommandUI = {
  addEntry = {
    id = "custom_add",
    cat = "custom_commands",
    name = "+ Add Custom Command",
    en = "",
    icon = "+",
    tier = "A",
    desc = "Enter a raw console command, then an optional name, and save it. Advanced; use at your own risk.",
    kind = "custom_add",
    catalogAction = "add",
    canFavorite = false,
    canRemove = false,
  },
}

function CustomCommandUI.rebuildEntries()
  for index = #allEntries, 1, -1 do
    local entry = allEntries[index]
    if entry.kind == "custom_command" then
      FavoriteModel.entryByKey[entry.objectKey] = nil
      table.remove(allEntries, index)
    end
  end
  for _, record in ipairs(state.customCommands.records) do
    local verb = record.command:lower():match("^(%S+)")
    local spec = CommandSpecs.byVerb[verb]
    local displayName = record.name ~= "" and record.name or record.command
    local description
    if spec and spec.phase == "render" then
      description = "Advanced passthrough: lifecycle command; dispatched once through the safe Render path."
    elseif spec and spec.mode == "output" then
      description = "Advanced passthrough: runs as entered; inspect output in the native console or log."
    elseif spec and spec.mode == "disabled" then
      description = "Advanced passthrough (high risk): may quit, reload, change progress, or run arbitrary code."
    elseif spec then
      description = "Advanced passthrough: recognized command; runs exactly as saved."
    else
      description = "Advanced passthrough: unknown or third-party command; runs exactly as saved."
    end
    local entry = {
      id = record.id,
      customId = record.id,
      cat = "custom_commands",
      name = displayName,
      en = record.name ~= "" and record.command or "",
      icon = "CUS",
      tier = spec and (spec.phase == "render" and "S"
        or ((spec.mode == "disabled" or spec.mode == "output") and "D" or "A")) or "B",
      desc = description,
      cmd = record.command,
      displayCommand = record.command,
      commandSpec = spec,
      kind = "custom_command",
      catalogAction = "execute",
      objectKey = state.customCommands:key(record.id),
      canFavorite = true,
      canRemove = false,
      repeatMax = spec and spec.phase == "render" and 1 or 99,
      trustedUnknown = true,
      rawPassthrough = true,
    }
    entry.searchText = buildSearchText(entry)
    FavoriteModel.registerEntry(entry)
    allEntries[#allEntries + 1] = entry
  end
end

local function cleanConfigText(value, fallback)
  value = tostring(value or "")
  if value == "" or value:sub(1, 1) == "#" then return fallback end
  value = value:gsub("#", " · "):gsub("^%s+", ""):gsub("%s+$", "")
  if value == "" then return fallback end
  return value
end

local EID_ICON_WORDS = {
  Heart = "Red Heart", SoulHeart = "Soul Heart", BlackHeart = "Black Heart", EternalHeart = "Eternal Heart",
  BoneHeart = "Bone Heart", RottenHeart = "Rotten Heart", Coin = "Coin", Bomb = "Bomb", Key = "Key",
  Damage = "Damage", Tears = "Tears", Range = "Range", Speed = "Speed", Shotspeed = "Shot Speed",
  Luck = "Luck", Flight = "Flight", Charge = "Charge", Battery = "Battery", Shop = "Shop",
  TreasureRoom = "Treasure Room", DevilRoom = "Devil Room", AngelRoom = "Angel Room", SecretRoom = "Secret Room",
  Card = "Card", Rune = "Rune", Pill = "Pill", Boss = "Boss", Fear = "Fear",
  Poison = "Poison", Burning = "Burning", Slow = "Slow", Charm = "Charm", Bleeding = "Bleeding",
  HealingRed = "Red-heart healing", UnknownHeart = "Random heart",
}

local function cleanEidDescription(value)
  local text = tostring(value or "")
  text = text:gsub("{{([^{}]+)}}", function(token)
    local key = token:match("^([^|]+)") or token
    key = key:gsub("^Color.-$", ""):gsub("^CR$", "")
    if key == "" then return "" end
    return EID_ICON_WORDS[key] or ""
  end)
  text = text:gsub("#", " / ")
  text = text:gsub("!!!", "Warning: ")
  text = text:gsub("%s*/%s*", " / ")
  text = text:gsub("/%s*/+", "/")
  text = text:gsub("%s+", " ")
  text = text:gsub("^%s*/?%s*", ""):gsub("%s*/?%s*$", "")
  return text
end

local function getEidCollectible(id)
  local ok, name, description = pcall(function()
    if type(EID) ~= "table" then return nil, nil end
    local descriptions = EID.descriptions and EID.descriptions.en_us
    local entry = descriptions and descriptions.collectibles and descriptions.collectibles[id]
    local itemNames = EID.ItemNames and EID.ItemNames.en_us
    local localizedName = itemNames and itemNames["5.100." .. tostring(id)]
    if type(entry) == "table" then
      localizedName = localizedName or entry[2]
      return localizedName, entry[3]
    end
    return localizedName, nil
  end)
  if not ok then return nil, nil end
  name = tostring(name or "")
  description = cleanEidDescription(description)
  if name == "" then name = nil end
  if description == "" then description = nil end
  return name, description
end

local function getEidObject(objectType, id)
  local ok, name, description = pcall(function()
    if type(EID) ~= "table" then return nil, nil end
    local descriptions = EID.descriptions and EID.descriptions.en_us
    if type(descriptions) ~= "table" then return nil, nil end
    local source, index
    if objectType == "t" then
      source, index = descriptions.trinkets, id
    elseif objectType == "k" then
      source, index = descriptions.cards, id
    elseif objectType == "p" then
      source, index = descriptions.pills, id + 1
    else
      return nil, nil
    end
    local entry = type(source) == "table" and source[index] or nil
    if type(entry) ~= "table" or tonumber(entry[1]) ~= id then return nil, nil end
    return entry[2], entry[3]
  end)
  if not ok then return nil, nil end
  name = tostring(name or "")
  description = cleanEidDescription(description)
  if name == "" then name = nil end
  if description == "" then description = nil end
  return name, description
end

local function getOfficialConfig(itemConfig, objectType, id)
  if objectType == "t" then return itemConfig:GetTrinket(id) end
  if objectType == "k" then return itemConfig:GetCard(id) end
  if objectType == "p" then return itemConfig:GetPillEffect(id) end
  return nil
end

local function loadCompleteCatalog()
  if completeCatalogLoaded then return end
  completeCatalogLoaded = true
  for _, item in ipairs(Catalog.items) do completeEntries[#completeEntries + 1] = item end

  local itemConfig = getSharedItemConfig()
  if not itemConfig then
    debugLog("complete catalog unavailable")
    return
  end
  local maxId = (CollectibleType and CollectibleType.NUM_COLLECTIBLES or 800) - 1
  local eidNames, eidDescriptions = 0, 0
  for id = 1, maxId do
    if not knownItemIds[id] then
      local configOk, config = pcall(function() return itemConfig:GetCollectible(id) end)
      if configOk and config then
        local quality = tonumber(config.Quality) or 0
        local eidName, eidDescription = getEidCollectible(id)
        local gameName = cleanConfigText(config.Name, "")
        local name = eidName or (gameName ~= "" and gameName or ("Item " .. id))
        local description = eidDescription or cleanConfigText(config.Description, "In-game collectible, ID " .. id)
        if eidName then eidNames = eidNames + 1 end
        if eidDescription then eidDescriptions = eidDescriptions + 1 end
        local entry = {
          id = id,
          cat = "all_items",
          name = name,
          en = gameName ~= "" and gameName or name,
          tier = quality >= 4 and "S" or (quality >= 3 and "A" or "B"),
          quality = quality,
          icon = "ITM",
          desc = description,
          cmd = "giveitem c" .. id,
          kind = "item",
          objectType = "c",
          objectKey = objectKey("c", id),
          canFavorite = true,
          canRemove = true,
          repeatMax = 99,
          dynamic = true,
          descSource = eidDescription and "EID" or "game",
        }
        entry.searchText = buildSearchText(entry)
        FavoriteModel.registerEntry(entry)
        completeEntries[#completeEntries + 1] = entry
        allEntries[#allEntries + 1] = entry
      end
    end
  end

  local objectSpecs = {
    {
      objectType = "t", cat = "trinkets", names = OfficialObjects.trinkets,
      minimum = 1, maximum = ((TrinketType and TrinketType.NUM_TRINKETS) or 190) - 1,
      icon = "TR", fallback = "Official trinket, ID ", canRemove = true,
    },
    {
      objectType = "k", cat = "cards", names = OfficialObjects.cards,
      minimum = 1, maximum = ((Card and Card.NUM_CARDS) or 98) - 1,
      icon = "CRD", fallback = "Official card or rune, ID ", canRemove = false,
    },
    {
      objectType = "p", cat = "pills", names = OfficialObjects.pills,
      minimum = 0, maximum = ((PillEffect and PillEffect.NUM_PILL_EFFECTS) or 50) - 1,
      icon = "PIL", fallback = "Official pill effect, ID ", canRemove = false,
    },
  }
  local objectCounts = { t = 0, k = 0, p = 0 }
  local eidObjectDescriptions = 0
  for _, spec in ipairs(objectSpecs) do
    for id = spec.minimum, spec.maximum do
      local static = spec.names[id]
      if static then
        local configOk, config = pcall(function()
          return getOfficialConfig(itemConfig, spec.objectType, id)
        end)
        if configOk and config then
          local descriptionOk, configDescription = pcall(function() return config.Description end)
          local _, eidDescription = getEidObject(spec.objectType, id)
          if eidDescription then eidObjectDescriptions = eidObjectDescriptions + 1 end
          local englishName = type(static) == "table"
            and (static.en or static.name)
            or tostring(static)
          local entry = {
            id = id,
            cat = spec.cat,
            name = englishName,
            en = englishName,
            tier = "B",
            icon = spec.icon,
            desc = eidDescription or cleanConfigText(descriptionOk and configDescription or nil, spec.fallback .. id),
            cmd = "giveitem " .. spec.objectType .. id,
            kind = "item",
            objectType = spec.objectType,
            objectKey = objectKey(spec.objectType, id),
            canFavorite = true,
            canRemove = spec.canRemove,
            repeatMax = 1,
            dynamic = true,
            descSource = eidDescription and "EID" or "game",
          }
          entry.searchText = buildSearchText(entry)
          FavoriteModel.registerEntry(entry)
          allEntries[#allEntries + 1] = entry
          objectCounts[spec.objectType] = objectCounts[spec.objectType] + 1
        end
      end
    end
  end
  table.sort(completeEntries, function(a, b)
    if (a.hot or 0) ~= (b.hot or 0) then return (a.hot or 0) > (b.hot or 0) end
    local tierRank = { S = 3, A = 2, B = 1 }
    if (tierRank[a.tier] or 0) ~= (tierRank[b.tier] or 0) then
      return (tierRank[a.tier] or 0) > (tierRank[b.tier] or 0)
    end
    return (a.id or 0) < (b.id or 0)
  end)
  FavoriteModel.catalogReady = true
  debugLog("complete catalog loaded: " .. #completeEntries .. " collectibles; EID en_us names="
    .. eidNames .. " descriptions=" .. eidDescriptions
    .. "; trinkets=" .. objectCounts.t .. " cards=" .. objectCounts.k
    .. " pills=" .. objectCounts.p .. " object descriptions=" .. eidObjectDescriptions)
end

local function clamp(value, minimum, maximum)
  if value < minimum then return minimum end
  if value > maximum then return maximum end
  return value
end

local function trim(value)
  return tostring(value or ""):match("^%s*(.-)%s*$")
end

local function utf8sub(value, maxChars)
  local bytes = #value
  local index = 1
  local chars = 0
  while index <= bytes and chars < maxChars do
    local byte = value:byte(index)
    if byte < 0x80 then
      index = index + 1
    elseif byte < 0xE0 then
      index = index + 2
    elseif byte < 0xF0 then
      index = index + 3
    else
      index = index + 4
    end
    chars = chars + 1
  end
  return value:sub(1, index - 1)
end

local function encode(value)
  return tostring(value):gsub("%%", "%%25"):gsub("|", "%%7C"):gsub("\n", "%%0A")
end

local function decode(value)
  return tostring(value):gsub("%%0A", "\n"):gsub("%%7C", "|"):gsub("%%25", "%%")
end

local FAVORITE_ID_LIMITS = {
  c = { 1, 732 }, t = { 1, 189 }, k = { 1, 97 }, p = { 0, 49 },
}

local function validFavoriteKey(value)
  local text = tostring(value or "")
  local code, idText = text:match("^([ctkp]):(%d+)$")
  local limits = code and FAVORITE_ID_LIMITS[code] or nil
  local id = tonumber(idText)
  if limits and id and id >= limits[1] and id <= limits[2] then
    return objectKey(code, id), code, id
  end
  local entry = FavoriteModel.entryByKey[text]
  if entry and entry.kind == "command" then return text, "m" end
  if entry and entry.kind == "custom_command" then return text, "u" end
  return nil
end

function FavoriteModel.orderIndex(key)
  for index, value in ipairs(state.favoriteOrder) do
    if value == key then return index end
  end
  return nil
end

function FavoriteModel.orderedKeys()
  assert(#state.favoriteOrder <= MAX_FAVORITES, "favorite order exceeds the configured limit")
  local result, seen = {}, {}
  for _, key in ipairs(state.favoriteOrder) do
    local normalized = validFavoriteKey(key)
    assert(normalized == key, "favorite order contains an invalid key: " .. tostring(key))
    assert(state.favorites[key] == true, "favorite order contains a disabled key: " .. key)
    assert(not seen[key], "favorite order contains a duplicate key: " .. key)
    seen[key] = true
    result[#result + 1] = key
  end
  for key, enabled in pairs(state.favorites) do
    if enabled then
      assert(validFavoriteKey(key) == key, "favorite state contains an invalid key: " .. tostring(key))
      assert(seen[key], "favorite state is missing from recent order: " .. key)
    end
  end
  return result
end

local function debugStateStats(label, rawBytes)
  pcall(function()
    local favoriteCount = 0
    for _, enabled in pairs(state.favorites) do
      if enabled then favoriteCount = favoriteCount + 1 end
    end
    local memoryText = "unavailable"
    local memoryOk, memoryKb = pcall(function() return collectgarbage("count") end)
    if memoryOk and tonumber(memoryKb) then memoryText = string.format("%.1fKB", memoryKb) end
    debugLog(label .. "; bytes=" .. tostring(rawBytes or 0)
      .. " favorites=" .. favoriteCount .. " history=" .. #state.history
      .. " lua=" .. memoryText)
  end)
end

function CustomCommandUI.buildSavePayload()
  local favoriteKeys = FavoriteModel.orderedKeys()

  local history = {}
  for index = 1, math.min(#state.history, MAX_HISTORY) do
    history[#history + 1] = encode(state.history[index])
  end
  return
    "version=" .. VERSION .. "\n"
      .. "openKey=" .. tostring(state.openKey or DEFAULT_OPEN_KEY) .. "\n"
      .. "startupHintEnabled=" .. (state.startupHintEnabled == false and "0" or "1") .. "\n"
      .. "closeAfterRegularCommand=" .. (state.closeAfterRegularCommand == false and "0" or "1") .. "\n"
      .. "pedestalEnabled=" .. (state.pedestalEnabled == true and "1" or "0") .. "\n"
      .. "hdFontEnabled=" .. (state.hdFontEnabled == true and "1" or "0") .. "\n"
      .. "fullscreenCursorEnabled=" .. (state.fullscreenCursorEnabled == false and "0" or "1") .. "\n"
      .. "controllerFavoriteButton=" .. tostring(state.controllerFavoriteButton or "auto") .. "\n"
      .. "controllerOpenFallbackButton=" .. tostring(state.controllerOpenFallbackButton or "auto") .. "\n"
      .. "controllerRewindBinding=" .. (state.controllerRewindBinding or "off") .. "\n"
      .. (state.favoriteOrderNeedsCatalogMigration and "" or "favoriteOrder=recent\n")
      .. "favorites=" .. table.concat(favoriteKeys, ",") .. "\n"
      .. "history=" .. table.concat(history, "|") .. "\n"
      .. "customCommandNextId=" .. tostring(state.customCommands.nextId) .. "\n"
      .. "customCommands=" .. state.customCommands:serialize()
end

local function saveState()
  local payload = CustomCommandUI.buildSavePayload()
  if #payload > MAX_SAVE_BYTES then
    debugLog("state save rejected: " .. #payload .. " bytes")
    return false, "Storage full (" .. #payload .. "/" .. MAX_SAVE_BYTES .. " bytes); delete or shorten a custom command"
  end
  local ok, err = pcall(function() ConsoleUI:SaveData(payload) end)
  if not ok then
    debugLog("state save failed: " .. tostring(err))
    return false, tostring(err)
  end
  debugStateStats("state saved", #payload)
  return true
end

local function loadState()
  if state.loaded then return end
  state.loaded = true
  state.favorites = {}
  state.favoriteOrder = {}
  state.favoriteOrderNeedsCatalogMigration = false
  state.history = {}
  state.openKey = DEFAULT_OPEN_KEY
  state.startupHintEnabled = true
  state.closeAfterRegularCommand = true
  state.fullscreenCursorEnabled = true
  state.hdFontEnabled = false
  state.pedestalEnabled = false
  state.controllerFavoriteButton = nil
  state.controllerOpenFallbackButton = nil
  state.controllerRewindBinding = nil
  state.customCommands:load("", nil)
  CustomCommandUI.rebuildEntries()

  local hasDataOk, hasData = pcall(function() return ConsoleUI:HasData() end)
  if not hasDataOk or not hasData then
    if not hasDataOk then debugLog("state availability check failed: " .. tostring(hasData)) end
    debugStateStats("state empty", 0)
    return
  end

  local loadOk, raw = pcall(function() return ConsoleUI:LoadData() end)
  if not loadOk or type(raw) ~= "string" then
    debugLog("state load failed: " .. tostring(raw))
    debugStateStats("state load failed", 0)
    return
  end

  local rawBytes = #raw
  local migrated = rawBytes > MAX_SAVE_BYTES
  local parseRaw = migrated and raw:sub(1, MAX_SAVE_BYTES) or raw
  local savedOpenKey = tonumber(parseRaw:match("openKey=(%-?%d+)"))
  if savedOpenKey ~= nil then
    if isValidOpenKey(savedOpenKey) then
      state.openKey = savedOpenKey
    else
      migrated = true
    end
  end
  local savedStartupHint = parseRaw:match("startupHintEnabled=([^\n]*)")
  if savedStartupHint == "0" then
    state.startupHintEnabled = false
  elseif savedStartupHint == "1" then
    state.startupHintEnabled = true
  elseif savedStartupHint ~= nil then
    migrated = true
  end
  local savedCloseAfterRegularCommand = parseRaw:match("closeAfterRegularCommand=([^\n]*)")
  if savedCloseAfterRegularCommand == "0" then
    state.closeAfterRegularCommand = false
  elseif savedCloseAfterRegularCommand == "1" then
    state.closeAfterRegularCommand = true
  elseif savedCloseAfterRegularCommand ~= nil then
    migrated = true
  end
  state.pedestalEnabled = ("\n" .. parseRaw):match("\npedestalEnabled=([^\n]*)") == "1"
  state.hdFontEnabled = ("\n" .. parseRaw):match("\nhdFontEnabled=([^\n]*)") == "1"
  local savedFullscreenCursor = parseRaw:match("fullscreenCursorEnabled=([^\n]*)")
  if savedFullscreenCursor == "0" then
    state.fullscreenCursorEnabled = false
  elseif savedFullscreenCursor == "1" then
    state.fullscreenCursorEnabled = true
  elseif savedFullscreenCursor ~= nil then
    migrated = true
  end
  local savedFavoriteButton = parseRaw:match("controllerFavoriteButton=([^\n]*)")
  if savedFavoriteButton ~= nil and savedFavoriteButton ~= "auto" then
    local normalized = normalizeControllerButton(savedFavoriteButton)
    if normalized ~= nil then
      state.controllerFavoriteButton = normalized
    else
      migrated = true
    end
  end
  local savedOpenFallbackButton = parseRaw:match("controllerOpenFallbackButton=([^\n]*)")
  if savedOpenFallbackButton ~= nil and savedOpenFallbackButton ~= "auto" then
    local normalized = normalizeControllerButton(savedOpenFallbackButton)
    if normalized ~= nil and not InputSettingsUI.isReservedButton(normalized) then
      state.controllerOpenFallbackButton = normalized
    else
      migrated = true
    end
  end
  local savedRewind = ("\n" .. parseRaw):match("\ncontrollerRewindBinding=([^\n]*)")
  if savedRewind ~= nil and savedRewind ~= "off" then
    local normalized, valid = ConsoleUI.rewindShortcut.normalize(savedRewind)
    if valid and not InputSettingsUI.rewindConflicts(normalized, state.controllerOpenFallbackButton) then
      state.controllerRewindBinding = normalized
    else
      migrated = true
    end
  end
  local favoriteOrderMode = parseRaw:match("favoriteOrder=([^\n]*)")
  if favoriteOrderMode == "recent" then
    state.favoriteOrderNeedsCatalogMigration = false
  else
    state.favoriteOrderNeedsCatalogMigration = true
    if favoriteOrderMode ~= nil then migrated = true end
  end
  local customPayload = parseRaw:match("customCommands=([^\n]*)") or ""
  local customNextId = parseRaw:match("customCommandNextId=([^\n]*)")
  if state.customCommands:load(customPayload, customNextId) then migrated = true end
  CustomCommandUI.rebuildEntries()
  local favorites = parseRaw:match("favorites=([^\n]*)") or ""
  local favoriteCount = 0
  for token in favorites:gmatch("([^,]+)") do
    local key, code, id = validFavoriteKey(token)
    if not key and token:match("^%d+$") then
      id = tonumber(token)
      key, code = validFavoriteKey(objectKey("c", id))
      migrated = true
    elseif not key then
      migrated = true
    end
    if key and not state.favorites[key] then
      state.favorites[key] = true
      state.favoriteOrder[#state.favoriteOrder + 1] = key
      favoriteCount = favoriteCount + 1
      if favoriteCount >= MAX_FAVORITES then
        migrated = true
        break
      end
    end
  end

  if rawBytes <= MAX_SAVE_BYTES then
    local history = parseRaw:match("history=([^\n]*)") or ""
    for value in history:gmatch("([^|]+)") do
      if #state.history >= MAX_HISTORY then
        migrated = true
        break
      end
      state.history[#state.history + 1] = decode(value)
    end
  end

  debugStateStats(migrated and "state loaded; compaction required" or "state loaded", rawBytes)
  if migrated then
    local saved, err = saveState()
    if not saved then debugLog("state compaction failed: " .. tostring(err)) end
  end
end

function FavoriteModel.finalizeOrder(forceAvailableCatalog)
  if not state.favoriteOrderNeedsCatalogMigration then return end
  if not FavoriteModel.catalogReady and not forceAvailableCatalog then return end
  if not FavoriteModel.catalogReady then
    debugLog("favorite order migration used the available partial catalog")
  end
  local ordered, seen = {}, {}
  for _, entry in ipairs(allEntries) do
    local key = entry.objectKey
    if key and state.favorites[key] and not seen[key] then
      ordered[#ordered + 1] = key
      seen[key] = true
    end
  end
  local unavailable = {}
  for key, enabled in pairs(state.favorites) do
    if enabled and not seen[key] then unavailable[#unavailable + 1] = key end
  end
  table.sort(unavailable)
  for _, key in ipairs(unavailable) do ordered[#ordered + 1] = key end
  state.favoriteOrder = ordered
  state.favoriteOrderNeedsCatalogMigration = false
  local saved, err = saveState()
  if not saved then debugLog("favorite order migration save failed: " .. tostring(err)) end
end

local function clearRunTransientState()
  ConsoleUI.rewindShortcut:reset()
  if state.open then setMenuOpen(false) end
  lifecycleDispatcher.disarm()
  state.queue = nil
  state.lifecycleRequest = nil
  state.unknownCommandConfirmation = nil
  state.toast = nil
  state.toastFramesRemaining = 0
  state.inputMode = nil
  state.searchSelectAll = false
  state.commandSelectAll = false
  state.commandHistoryIndex = nil
  state.commandHistoryDraft = nil
  state.commandHistoryDraftRepeat = nil
  state.customEditId = nil
  state.customEditStage = nil
  state.customSelectAll = false
  state.customDeleteConfirmationId = nil
  state.nativePauseSuspended = false
  state.runEndState = "active"
  state.inputLease = nil
  state.controllerIndex = nil
  state.controllerOpenHold = 0
  state.controllerOpenLatched = false
  state.controllerOpenIndex = nil
  state.controllerOpenSource = nil
  state.controllerOpenValue = nil
  state.controllerCalibration = nil
  state.controllerCandidateSnapshot = nil
  state.controllerConfirmHold = 0
  state.controllerConfirmCommand = nil
  state.controllerConfirmRemoveCommand = nil
  state.controllerConfirmRemoveMessage = nil
  state.controllerConfirmRepeat = 1
  state.controllerConfirmRepeatMax = nil
  state.controllerConfirmIndex = nil
  state.controllerConfirmSource = nil
  state.controllerConfirmValue = nil
  state.controllerConfirmTrustedUnknown = false
  state.controllerConfirmGroundPickup = nil
  state.controllerConfirmRawPassthrough = false
  state.controllerShoulderLatch = {}
  state.pointerActive = false
  state.controlMode = "keyboard"
end

local function showToast(message, kind, duration, action, actionFit)
  kind = kind or "info"
  assert(Presentation.toastColors[kind] ~= nil, "unknown toast kind: " .. tostring(kind))
  local combined = tostring(message or "")
  if action and action ~= "" then combined = combined .. ": " .. tostring(action) end
  state.toast = {
    message = combined,
    primary = tostring(message or ""),
    action = action,
    actionFit = actionFit or "leading",
    kind = kind,
  }
  local resolvedDuration = kind == "success"
    and Presentation.toastDurations.success
    or (tonumber(duration) or Presentation.toastDurations.default)
  state.toastFramesRemaining = math.max(1, math.floor(resolvedDuration))
  state.toast.expiresAtMs = Isaac.GetTime() + state.toastFramesRemaining * (1000 / 30)
end

local mcmRegistered = false
local mcmControllerShimInstalled = false

local function installMcmControllerShim()
  if mcmControllerShimInstalled
      or type(InputHelper) ~= "table"
      or type(InputHelper.MultipleButtonTriggered) ~= "function"
      or type(Controller) ~= "table"
      or type(Controller.BUTTON_A) ~= "number"
      or type(ButtonAction) ~= "table"
      or type(ButtonAction.ACTION_MENUCONFIRM) ~= "number"
      or type(Input.IsActionTriggered) ~= "function" then
    return
  end

  local existing = InputHelper.ConsoleUIMenuConfirmShim
  if type(existing) == "table" and InputHelper.MultipleButtonTriggered == existing.wrapper then
    mcmControllerShimInstalled = true
    return
  end

  local declaredConfirmButton = Controller.BUTTON_A
  local menuConfirmAction = ButtonAction.ACTION_MENUCONFIRM
  local previousMultipleButtonTriggered = InputHelper.MultipleButtonTriggered
  local function logicalMenuConfirmTriggered(controllerIndex)
    local firstIndex, lastIndex = 0, 4
    if type(controllerIndex) == "number" then
      firstIndex, lastIndex = controllerIndex, controllerIndex
    end
    for index = firstIndex, lastIndex do
      local ok, triggered = pcall(Input.IsActionTriggered, menuConfirmAction, index)
      if ok and triggered == true then return true end
    end
    return false
  end

  local function multipleButtonTriggered(buttons, controllerIndex)
    if type(buttons) == "table" and #buttons == 1
        and buttons[1] == declaredConfirmButton then
      if logicalMenuConfirmTriggered(controllerIndex) then return declaredConfirmButton end
    end
    return previousMultipleButtonTriggered(buttons, controllerIndex)
  end

  InputHelper.MultipleButtonTriggered = multipleButtonTriggered
  InputHelper.ConsoleUIMenuConfirmShim = {
    previous = previousMultipleButtonTriggered,
    wrapper = multipleButtonTriggered,
  }
  mcmControllerShimInstalled = true
  debugLog("optional MCM logical controller confirm shim installed")
end

local function registerMcmSettings()
  if mcmRegistered or type(ModConfigMenu) ~= "table"
      or type(ModConfigMenu.AddSetting) ~= "function"
      or type(ModConfigMenu.OptionType) ~= "table"
      or ModConfigMenu.OptionType.KEYBIND_KEYBOARD == nil then
    return
  end
  installMcmControllerShim()
  local keybindSetting = {
    Type = ModConfigMenu.OptionType.KEYBIND_KEYBOARD,
    CurrentSetting = function() return state.openKey or DEFAULT_OPEN_KEY end,
    Default = DEFAULT_OPEN_KEY,
    Display = function()
      return "Keyboard open key: " .. openKeyName(state.openKey)
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("keyboard_open", value)
      if not ok then showToast("Keyboard open-key setup failed", "warning", 150, err); return end
      if changed then showToast("Open key changed to " .. openKeyName(state.openKey), "success", 120) end
    end,
    Popup = function()
      return "Press a new keyboard key.$newlineEsc cancels. Avoid gameplay keys and other Mod shortcuts."
    end,
    Info = {
      "Default: F6. The custom key replaces F6.",
      "Navigation, confirm, search, favorite, and restart keys cannot be bound.",
      "Keyboard remapping does not change the controller open binding.",
    },
  }
  if type(ModConfigMenu.PopupGfx) == "table" then
    keybindSetting.PopupGfx = ModConfigMenu.PopupGfx.WIDE_SMALL
    keybindSetting.PopupWidth = 280
  end
  local controllerFavoriteSetting = ModConfigMenu.OptionType.KEYBIND_CONTROLLER ~= nil and {
    Type = ModConfigMenu.OptionType.KEYBIND_CONTROLLER,
    CurrentSetting = function() return state.controllerFavoriteButton or -1 end,
    Default = -1,
    Display = function()
      local button = state.controllerFavoriteButton
      return "Controller favorite key: "
        .. (button ~= nil and ("Custom button " .. button) or "Automatic")
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("controller_favorite", value)
      if not ok then showToast("Controller favorite-key setup failed", "warning", 150, err); return end
      if changed then showToast("Controller favorite key set to "
        .. InputSettingsUI.formatValue("controller_favorite", state.controllerFavoriteButton), "success", 120) end
    end,
    Popup = function()
      return "Press the controller button to use for favorites.$newlineBack or left clears the binding and restores automatic detection."
    end,
    Info = {
      "Automatic uses logical runtime actions first, then a compatibility fallback.",
      "Custom bindings show raw button numbers to avoid incorrect A / X labels.",
      "Confirm and back actions always outrank a conflicting favorite binding.",
    },
  } or nil
  local controllerOpenFallbackSetting = ModConfigMenu.OptionType.KEYBIND_CONTROLLER ~= nil and {
    Type = ModConfigMenu.OptionType.KEYBIND_CONTROLLER,
    CurrentSetting = function() return state.controllerOpenFallbackButton or -1 end,
    Default = -1,
    Display = function()
      local button = state.controllerOpenFallbackButton
      return "Controller open key: "
        .. (button ~= nil and ("Custom button " .. button) or "Automatic")
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("controller_open", value)
      if not ok then showToast("Controller open-key setup failed", "warning", 150, err); return end
      if changed then showToast("Controller open key set to "
        .. InputSettingsUI.formatValue("controller_open", state.controllerOpenFallbackButton), "success", 120) end
    end,
    Popup = function()
      return "Press a controller button to replace default L3.$newlineBack or left clears it and restores default held L3."
    end,
    Info = {
      "Works only when the runtime reports that raw controller button.",
      "Confirm, back, favorite, navigation, and paging buttons cannot be bound.",
      "You can also open the built-in Input Settings with F6 to calibrate.",
    },
  } or nil
  if controllerFavoriteSetting and type(ModConfigMenu.PopupGfx) == "table" then
    controllerFavoriteSetting.PopupGfx = ModConfigMenu.PopupGfx.WIDE_SMALL
    controllerFavoriteSetting.PopupWidth = 280
  end
  if controllerOpenFallbackSetting and type(ModConfigMenu.PopupGfx) == "table" then
    controllerOpenFallbackSetting.PopupGfx = ModConfigMenu.PopupGfx.WIDE_SMALL
    controllerOpenFallbackSetting.PopupWidth = 280
  end
  local startupHintSetting = ModConfigMenu.OptionType.BOOLEAN ~= nil and {
    Type = ModConfigMenu.OptionType.BOOLEAN,
    CurrentSetting = function() return state.startupHintEnabled ~= false end,
    Default = true,
    Display = function()
      return "Show startup key hint: " .. (state.startupHintEnabled ~= false and "On" or "Off")
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("startup_hint", value == true)
      if not ok then showToast("Startup hint setting failed", "error", 150, err); return end
      if changed then showToast("Startup key hint turned " .. (state.startupHintEnabled and "on" or "off"), "success") end
    end,
    Info = {
      "Controls the F6 / L3 hint shown in the first run of each game process.",
      "Turning it off does not change F6, L3, menu help, or other features.",
      "Controller A uses the runtime's logical menu-confirm action.",
    },
  } or nil
  local closeAfterRegularCommandSetting = ModConfigMenu.OptionType.BOOLEAN ~= nil and {
    Type = ModConfigMenu.OptionType.BOOLEAN,
    CurrentSetting = function() return state.closeAfterRegularCommand ~= false end,
    Default = true,
    Display = function()
      return "Close menu after regular commands: "
        .. (state.closeAfterRegularCommand ~= false and "On" or "Off")
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("close_after_command", value == true)
      if not ok then showToast("Close-after-command setting failed", "error", 150, err); return end
      if changed then showToast("Close menu after regular commands turned "
        .. (state.closeAfterRegularCommand and "on" or "off"), "success") end
    end,
    Info = {
      "Applies to regular give, remove, spawn, debug, batch, and manual commands.",
      "When off, the current page and selection remain; command editing ends but text is kept.",
      "Rewind, restart, warp, and other run-changing commands always close the menu.",
    },
  } or nil
  local fullscreenCursorSetting = ModConfigMenu.OptionType.BOOLEAN ~= nil and {
    Type = ModConfigMenu.OptionType.BOOLEAN,
    CurrentSetting = function() return state.fullscreenCursorEnabled ~= false end,
    Default = true,
    Display = function()
      return "Fullscreen console cursor: " .. (state.fullscreenCursorEnabled ~= false and "On" or "Off")
    end,
    OnChange = function(value)
      local ok, changed, err = InputSettingsUI.applySetting("fullscreen_cursor", value == true)
      if not ok then showToast("Cursor setting failed", "error", 150, err); return end
      if changed then showToast("Fullscreen console cursor: "
        .. (state.fullscreenCursorEnabled and "On" or "Off"), "success") end
    end,
    Info = {
      "Draws a pointer only while the fullscreen console is visible.",
      "Windowed mode stays unchanged; disable if two cursors appear.",
      "Does not change game mouse controls or existing input behavior.",
    },
  } or nil
  local ok, err = pcall(function()
    ModConfigMenu.AddSetting("Console UI", "Settings", keybindSetting)
    if controllerFavoriteSetting then
      ModConfigMenu.AddSetting("Console UI", "Settings", controllerFavoriteSetting)
    end
    if controllerOpenFallbackSetting then
      ModConfigMenu.AddSetting("Console UI", "Settings", controllerOpenFallbackSetting)
    end
    if startupHintSetting then
      ModConfigMenu.AddSetting("Console UI", "Settings", startupHintSetting)
    end
    if closeAfterRegularCommandSetting then
      ModConfigMenu.AddSetting("Console UI", "Settings", closeAfterRegularCommandSetting)
    end
    if fullscreenCursorSetting then
      ModConfigMenu.AddSetting("Console UI", "Settings", fullscreenCursorSetting)
    end
  end)
  if ok then
    mcmRegistered = true
    debugLog("optional Mod Config Menu settings registered")
    if not controllerFavoriteSetting then
      debugLog("optional Mod Config Menu controller keybind unavailable; favorite option skipped")
    end
    if not startupHintSetting then
      debugLog("optional Mod Config Menu boolean setting unavailable; startup hint option skipped")
    end
    if not closeAfterRegularCommandSetting then
      debugLog("optional Mod Config Menu boolean setting unavailable; close-after-command option skipped")
    end
  else
    debugLog("optional Mod Config Menu registration failed: " .. tostring(err))
  end
end

local function commandSpec(command)
  local verb = trim(command):lower():match("^(%S+)")
  return CommandSpecs.byVerb[verb], verb
end

local function disabledCommandReason(spec)
  if spec.mode == "output" then return "This command only outputs to the native console and cannot run here" end
  local reasons = {
    code = "This command can execute arbitrary code and is disabled in the Workshop build",
    save = "This command may change persistent progress and is disabled here",
    process = "This command controls the game process and is disabled here",
    indirect = "This command can indirectly execute uncontrolled commands and is disabled here",
    lifecycle = "Runtime testing caused a hang and process exit, so this command is disabled",
  }
  return reasons[spec.reason] or "This command is disabled in the Workshop build"
end

local function validateKnownParameters(spec, command, verb)
  local argument = trim(command:sub(#verb + 1))
  if spec.syntax:find("<", 1, true) and argument == "" then
    return false, "Missing command parameters; press C to inspect and complete the syntax"
  end
  if spec.validator == "restart" then
    if argument == "" then return true end
    local id = tonumber(argument)
    if not id or id % 1 ~= 0 or id < 0 or id > 40 then
      return false, "restart character ID must be an integer from 0 to 40"
    end
  elseif spec.validator == "challenge" then
    local id = tonumber(argument)
    local count = Challenge and tonumber(Challenge.NUM_CHALLENGES)
    if not count then return false, "This runtime does not expose its challenge count; command blocked" end
    if not id or id % 1 ~= 0 or id < 1 or id >= count then
      return false, "challenge ID must be between 1 and " .. tostring(count - 1)
    end
  elseif spec.validator == "curse" then
    local value = tonumber(argument)
    if not value or value % 1 ~= 0 or value < 0 or value > 255 then
      return false, "curse must be an integer from 0 to 255"
    end
  elseif spec.validator == "seed" then
    if not argument:match("^[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]%s+[A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9]$") then
      return false, "seed must use the uppercase XXXX XXXX format"
    end
  end
  return true
end

function InputSettingsUI.rewindConflicts(binding, openButton)
  if binding == nil or binding:find(",", 1, true) then return false end
  local button = tonumber(binding)
  if openButton ~= nil then return button == openButton end
  return button == CONTROLLER_OPEN_BUTTONS.named or button == CONTROLLER_OPEN_BUTTONS.legacy
end

function InputSettingsUI.formatValue(settingId, value)
  if settingId == "controller_rewind" then
    if value == nil then return "Not set (Off)" end
    return "Button " .. value:gsub(",", " and button ")
  end
  if settingId == "keyboard_open" then return openKeyName(value or DEFAULT_OPEN_KEY) end
  if settingId == "controller_favorite" or settingId == "controller_open" then
    return value ~= nil and ("Custom button " .. value) or "Automatic"
  end
  return value ~= false and "On" or "Off"
end

function InputSettingsUI.captureLabel(settingId)
  if settingId == "controller_rewind" then return "Quick Rewind" end
  if settingId == "keyboard_open" then return "Keyboard open key" end
  if settingId == "controller_favorite" then return "Controller favorite button" end
  return "Controller open button"
end

function InputSettingsUI.applySetting(settingId, value)
  local spec = InputSettingsUI.specs[settingId]
  if not spec then return false, false, "Unknown setting" end
  local nextValue = value
  if settingId == "controller_rewind" then
    local valid
    nextValue, valid = ConsoleUI.rewindShortcut.normalize(value)
    if not valid then return false, false, "Choose one or two different controller buttons" end
    if InputSettingsUI.rewindConflicts(nextValue, state.controllerOpenFallbackButton) then
      return false, false, "Single button conflicts with Open; choose another button or a chord"
    end
  elseif spec.device == "keyboard" then
    nextValue = tonumber(value)
    if not isValidOpenKey(nextValue) then return false, false, "That key conflicts with menu controls" end
  elseif spec.device == "controller" then
    if value == nil or tonumber(value) == -1 then
      nextValue = nil
    else
      nextValue = normalizeControllerButton(value)
      if nextValue == nil then return false, false, "Invalid controller button" end
      if settingId == "controller_open" and InputSettingsUI.isReservedButton(nextValue) then
        return false, false, "That button conflicts with menu controls"
      end
    end
  elseif type(value) ~= "boolean" then
    return false, false, "Invalid setting value"
  end
  if settingId == "controller_open" and InputSettingsUI.rewindConflicts(state.controllerRewindBinding, nextValue) then
    return false, false, "This button conflicts with Quick Rewind; change or clear its binding first"
  end
  local previous = state[spec.field]
  if previous == nextValue then return true, false end
  state[spec.field] = nextValue
  local saved, err = saveState()
  if not saved then
    state[spec.field] = previous
    debugLog("setting save failed; rollback " .. settingId .. ": " .. tostring(err))
    return false, false, tostring(err)
  end
  if settingId == "controller_rewind" then ConsoleUI.rewindShortcut:reset() end
  if settingId == "controller_open" then
    state.controllerOpenHold = 0
    state.controllerOpenLatched = false
    state.controllerOpenIndex = nil
    state.controllerOpenSource = nil
    state.controllerOpenValue = nil
  end
  return true, true
end

function InputSettingsUI.refreshEntries()
  local rewind = InputSettingsUI.formatValue("controller_rewind", state.controllerRewindBinding)
  InputSettingsUI.entries[12].name = "Quick Rewind: " .. (state.controllerRewindBinding and "Bound" or "Off")
  InputSettingsUI.entries[12].desc = "Current: " .. rewind .. ". Bind one controller button or a two-button chord. Press to rewind once; release all bound buttons before using again. Avoid buttons used by the game or other mods."
  InputSettingsUI.entries[13].desc = "Clearing the Quick Rewind binding disables the shortcut."
  InputSettingsUI.entries[11].name = "Ground Spawn (incl. Pedestals): " .. InputSettingsUI.formatValue("pedestal", state.pedestalEnabled)
  InputSettingsUI.entries[11].desc = "When on, collectibles spawn on pedestals; trinkets, cards and runes spawn nearby for pickup. Pills are unaffected."
  InputSettingsUI.entries[10].name = "HD Font: " .. (state.hdFontEnabled and "On" or "Off")
  InputSettingsUI.entries[10].desc = "Off by default. Uses HD fonts at the original text size and layout. Turn off for classic fonts. Your choice is saved."
  local keyboard = InputSettingsUI.formatValue("keyboard_open", state.openKey)
  local favorite = InputSettingsUI.formatValue("controller_favorite", state.controllerFavoriteButton)
  local controllerOpen = InputSettingsUI.formatValue("controller_open", state.controllerOpenFallbackButton)
  local startup = InputSettingsUI.formatValue("startup_hint", state.startupHintEnabled)
  local closeAfter = InputSettingsUI.formatValue("close_after_command", state.closeAfterRegularCommand)
  local cursor = InputSettingsUI.formatValue("fullscreen_cursor", state.fullscreenCursorEnabled)
  InputSettingsUI.entries[1].desc = "Current keyboard open key: " .. keyboard .. ". Release all keys, press one valid key, then confirm."
  InputSettingsUI.entries[2].desc = "Current keyboard open key: " .. keyboard .. ". Restores only the keyboard binding to F6."
  InputSettingsUI.entries[3].desc = "Current controller favorite button: " .. favorite .. ". Assigned controllers are scanned only during calibration; confirm/back still win."
  InputSettingsUI.entries[4].desc = "Current controller favorite button: " .. favorite .. ". Clears the custom raw button and restores automatic detection."
  InputSettingsUI.entries[5].desc = "Current controller open button: " .. controllerOpen .. ". Replaces default L3; hold the new button to open. Keyboard binding is unchanged."
  InputSettingsUI.entries[6].desc = "Current controller open button: " .. controllerOpen .. ". Restores default held L3."
  InputSettingsUI.entries[7].desc = "Current: " .. startup .. ". Controls the first-run key hint in each game process."
  InputSettingsUI.entries[8].desc = "Current: " .. closeAfter .. ". Run-changing commands still always close the menu."
  InputSettingsUI.entries[9].name = "Fullscreen Cursor: " .. cursor
  InputSettingsUI.entries[9].desc = "Current state: " .. cursor .. ". Click to turn "
    .. (state.fullscreenCursorEnabled == false and "on" or "off")
    .. ". Shows a pointer only in the fullscreen console. Turn off for duplicate cursors; game mouse controls stay unchanged."
end

local function validateCommand(command)
  command = trim(command)
  if command == "" then return false, "Command cannot be empty" end
  if #command > 120 then return false, "Command is too long" end
  if command:find("[\r\n;]") then return false, "Command contains an unsafe separator" end
  local spec, verb = commandSpec(command)
  if spec and (spec.mode == "output" or spec.mode == "disabled") then
    return false, disabledCommandReason(spec), spec
  end
  if spec then
    local valid, reason = validateKnownParameters(spec, command, verb)
    if not valid then return false, reason, spec end
  end
  return true, command, spec
end

local function isStageCommand(command)
  local lowered = trim(command):lower()
  return lowered == "stage" or lowered:match("^stage%s+") ~= nil
end

local function isGreedMode()
  local ok, result = pcall(function() return Game():IsGreedMode() end)
  return ok and result == true
end

local function stageEntryAvailable(entry, greedMode)
  if entry.cat ~= "stage" then return true end
  if greedMode then return entry.stageMode == "greed" end
  return entry.stageMode ~= "greed"
end

local function addHistory(command, count)
  local label = command .. (count > 1 and (" ×" .. count) or "")
  for index = #state.history, 1, -1 do
    if state.history[index] == label then table.remove(state.history, index) end
  end
  table.insert(state.history, 1, label)
  while #state.history > MAX_HISTORY do table.remove(state.history) end
end

local function applyPostCommandMenuPolicy(spec)
  if (spec and spec.phase == "render") or state.closeAfterRegularCommand ~= false then
    setMenuOpen(false)
    return
  end
  state.inputMode = nil
  state.commandSelectAll = false
  state.commandHistoryIndex = nil
  state.commandHistoryDraft = nil
  state.commandHistoryDraftRepeat = nil
end

local function queueCommand(command, requestedCount, explicitRepeatMax, trustedUnknown, rawPassthrough, groundPickup)
  local valid, value, spec
  if rawPassthrough then
    value = trim(command)
    if value == "" then
      showToast("Command cannot be empty", "warning", 120)
      return false
    end
    if #value > 120 then
      showToast("Command is too long", "warning", 120)
      return false
    end
    if value:find("\0", 1, true) then
      showToast("Command contains an invalid character", "warning", 120)
      return false
    end
    spec = select(1, commandSpec(value))
    valid = true
  else
    valid, value, spec = validateCommand(command)
    if not valid then
      showToast(value, "warning", 120)
      return false
    end
  end

  if not rawPassthrough and not spec and not trustedUnknown then
    if state.unknownCommandConfirmation ~= value then
      state.unknownCommandConfirmation = value
      showToast("Unknown or third-party command", "warning", 180,
        "Press Enter again to run it once")
      return false
    end
    state.unknownCommandConfirmation = nil
  else
    state.unknownCommandConfirmation = nil
  end

  if not rawPassthrough and isStageCommand(value) then
    local stageMode = isGreedMode() and "greed" or "normal"
    if not stageCommandWhitelists[stageMode][value:lower()] then
      local message = stageMode == "greed"
      and "That floor is not on the Greed-mode safe list, so the command was blocked"
      or "That floor is not on the Normal-mode safe list, so the command was blocked"
      showToast(message, "warning", 180)
      return false
    end
  end

  if state.queue or state.lifecycleRequest or state.lifecycleReceipt then
    local message = state.lifecycleReceipt and "Command sent, waiting for game update"
      or state.lifecycleRequest and "Waiting to dispatch previous command"
      or state.queue.total > 1 and "The previous batch is still running"
      or "The previous command is still running"
    showToast(message, "warning", 90)
    return false
  end

  -- MC_POST_UPDATE is not a reliable execution boundary after Game Over. Keep
  -- the catalog available for inspection, but only allow commands that already
  -- use the one-shot Render lifecycle dispatcher in this state.
  if state.runEndState == "game_over" and not (spec and spec.phase == "render") then
    showToast("Regular commands are unavailable after Game Over", "warning", 180,
      "Use a run-control or transition command")
    return false
  end

  local requested = clamp(tonumber(requestedCount) or 1, 1, 99)
  local repeatMax = tonumber(explicitRepeatMax)
  if not repeatMax then repeatMax = spec and spec.repeatMax or 1 end
  repeatMax = clamp(math.floor(repeatMax), 1, 99)
  local count = math.min(requested, repeatMax)
  if requested > repeatMax then
    showToast("This command is limited to one execution for safety", "warning", 120)
  end

  if spec and spec.phase == "render" then
    state.lifecycleRequest = { command = value }
    state.repeatCount = 1
    state.inputLease = nil
    applyPostCommandMenuPolicy(spec)
    lifecycleDispatcher.arm()
    return true
  end

  state.queue = {
    command = groundPickup and ("spawn 5." .. groundPickup.variant .. "." .. groundPickup.id) or value,
    groundPickup = groundPickup,
    total = count,
    done = 0,
    waitFrames = 0,
    lastFrame = Game():GetFrameCount(),
    renderClock = Presentation.nativePauseOwned(),
    failed = nil,
    finished = false,
  }
  applyPostCommandMenuPolicy(spec)
  return true
end

function InputSettingsUI.beginCapture(settingId)
  local spec = InputSettingsUI.specs[settingId]
  if not spec or (spec.device ~= "keyboard" and spec.device ~= "controller") then return false end
  state.inputMode = "setting_capture"
  state.controllerCalibration = {
    settingId = settingId,
    device = spec.device,
    stage = "release",
    releaseFrames = 0,
    stableFrames = 0,
    remainingFrames = LIMITS.controllerCalibrationTimeoutFrames,
    candidateButton = nil,
    candidateIndex = nil,
    status = spec.device == "keyboard" and "Release every keyboard key first"
      or "Release every controller button first",
  }
  state.pointerActive = false
  state.controlMode = "keyboard"
  showToast(InputSettingsUI.captureLabel(settingId) .. " setup started", "info", 120,
    "Release every input, then hold the target input")
  return true
end

function InputSettingsUI.resetSetting(settingId)
  local spec = InputSettingsUI.specs[settingId]
  if not spec then return false end
  if state[spec.field] == spec.default then
    showToast("This is already the default", "info", 90, InputSettingsUI.formatValue(settingId, spec.default))
    return true
  end
  local ok = InputSettingsUI.applySetting(settingId, spec.default)
  if not ok then
    showToast("Restore default failed", "error", 150, "Previous setting kept")
    return false
  end
  showToast("Default restored", "success", 120, InputSettingsUI.formatValue(settingId, spec.default))
  return true
end

function InputSettingsUI.toggleSetting(settingId)
  local spec = InputSettingsUI.specs[settingId]
  if not spec or spec.device ~= "boolean" then return false end
  local nextValue = state[spec.field] == false
  local ok = InputSettingsUI.applySetting(settingId, nextValue)
  if not ok then showToast("Setting save failed", "error", 150, "Previous setting restored"); return false end
  showToast("Setting turned " .. (nextValue and "on" or "off"), "success", 90)
  return true
end

local function queueEntry(entry, requestedCount)
  if not entry then return false end
  if entry.kind == "setting_capture" then return InputSettingsUI.beginCapture(entry.settingId) end
  if entry.kind == "setting_reset" then return InputSettingsUI.resetSetting(entry.settingId) end
  if entry.kind == "setting_toggle" then return InputSettingsUI.toggleSetting(entry.settingId) end
  if entry.kind == "custom_add" then
    return CustomCommandUI.beginEdit(nil)
  end
  if entry.catalogAction == "disabled" then
    showToast(disabledCommandReason(entry.commandSpec), "warning", 180)
    return false
  end
  if entry.catalogAction == "manual" then
    showToast("Parameter reference: press C to enter the full command", "warning", 120)
    return false
  end
  return queueCommand(entry.cmd, requestedCount, entry.repeatMax,
    entry.trustedUnknown, entry.rawPassthrough == true,
    ConsoleUI.pedestals.request(entry, state.pedestalEnabled))
end

local function finishQueue(queue)
  if not queue or queue.finished then return end
  queue.finished = true
  queue.total = clamp(math.floor(tonumber(queue.total) or 1), 1, 99)
  queue.done = clamp(math.floor(tonumber(queue.done) or 0), 0, queue.total)
  if state.queue == queue then state.queue = nil end
  addHistory(queue.command, queue.done)
  state.repeatCount = 1
  local saved, saveError = saveState()
  if not saved then
      showToast("Command completed", "error", 180, "History could not be saved")
    debugLog("history save failed: " .. tostring(saveError))
  elseif queue.failed then
    showToast("Partially completed " .. queue.done .. "/" .. queue.total,
      "error", 180, queue.failed)
  else
    showToast(
      "Completed" .. (queue.total > 1 and (" x" .. queue.total) or ""),
      "success", 60, queue.command, "trailing")
    state.toast.inlineAction = true
  end
end

local function processQueue(fromRender)
  local queue = state.queue
  if not queue or queue.executing then return end
  if queue.finished then state.queue = nil; return end
  local rawTotal = tonumber(queue.total) or 1
  local rawDone = tonumber(queue.done) or 0
  queue.total = clamp(math.floor(rawTotal), 1, 99)
  queue.done = clamp(math.floor(rawDone), 0, queue.total)
  if rawTotal ~= queue.total or rawDone ~= queue.done then
    debugLog("queue invariant corrected: done=" .. tostring(rawDone)
      .. "; total=" .. tostring(rawTotal))
  end
  if queue.done >= queue.total then
    finishQueue(queue)
    return
  end
  -- Only count frames in the active clock domain. The game clock freezes
  -- during menu pause and the render clock keeps ticking during real pause.
  local frame = Game():GetFrameCount()
  local elapsed = fromRender and 1 or 0
  if not fromRender and not queue.renderClock and queue.lastFrame then
    elapsed = math.max(0, frame - queue.lastFrame)
  end
  queue.renderClock, queue.lastFrame = fromRender, frame
  queue.waitFrames = math.max(0, (queue.waitFrames or 0) - elapsed)
  if elapsed > 0 then queue.idleRenders = 0 end
  if queue.waitFrames > 0 then return end

  local ok, result, reason
  queue.executing = true
  if queue.groundPickup then
    ok, result, reason = pcall(ConsoleUI.pedestals.spawn, queue.groundPickup)
  else
    ok, result = pcall(Isaac.ExecuteCommand, queue.command)
  end
  queue.executing = false
  if state.queue ~= queue then return end
  if queue.groundPickup and ok and result == false then
    queue.failed = reason == "no_space" and "No free pickup position nearby" or "Invalid item or spawn failed"
    finishQueue(queue)
    return
  end
  if not ok then
    queue.failed = tostring(result or "The Lua API rejected the command")
    finishQueue(queue)
    return
  end

  queue.done = math.min(queue.total, queue.done + 1)
  if queue.done >= queue.total then
    finishQueue(queue)
  else
    queue.waitFrames = LIMITS.repeatDelayFrames
    queue.idleRenders = 0
  end
end

local function finalizeLifecycleReceipt()
  local receipt = state.lifecycleReceipt
  if not receipt then return end
  receipt.stableUpdates = (receipt.stableUpdates or 0) + 1
  receipt.idleRenders = 0
  if receipt.stableUpdates < 2 then return end
  state.lifecycleReceipt = nil
  addHistory(receipt.command, 1)
  state.repeatCount = 1
  local saved, saveError = saveState()
  if not saved then
    showToast("Command was dispatched", "error", 180, "History could not be saved")
    debugLog("lifecycle history save failed: " .. tostring(saveError))
  else
    showToast("Completed", "success", 60, receipt.command, "trailing")
    state.toast.inlineAction = true
  end
end

local function onUpdate()
  if state.toast and state.toast.expiresAtMs and Isaac.GetTime() >= state.toast.expiresAtMs then
    state.toast = nil; state.toastFramesRemaining = 0
  end
  local frame = Game():GetFrameCount()
  local previousFrame = state.lastGameFrame
  if previousFrame ~= nil and frame < previousFrame then
    clearRunTransientState()
    debugLog("game frame reset detected; cleared transient run state")
  elseif state.toast and state.toast.expiresAtMs == nil and previousFrame ~= nil then
    local elapsed = frame - previousFrame
    if elapsed > 0 then
      state.toastFramesRemaining = math.max(0, state.toastFramesRemaining - elapsed)
      if state.toastFramesRemaining == 0 then state.toast = nil end
    end
  end
  state.lastGameFrame = frame
  finalizeLifecycleReceipt()
  processQueue(false)
end

local function currentCategory()
  return Catalog.categories[state.categoryIndex]
end

local function searchableText(entry)
  if not entry.searchText then entry.searchText = buildSearchText(entry) end
  return entry.searchText
end

local function visibleEntries()
  local category = currentCategory()
  InputSettingsUI.refreshEntries()
  local result = {}
  local query = trim(state.search):lower()
  local greedMode = isGreedMode()

  if query ~= "" then
    -- Searching is global: official names, normalized names, common aliases,
    -- commands, and IDs all work regardless of the selected category.
    for _, entry in ipairs(allEntries) do result[#result + 1] = entry end
  elseif category.id == "featured" then
    FavoriteModel.finalizeOrder()
    local seen = {}
    if state.favoriteOrderNeedsCatalogMigration then
      for _, entry in ipairs(allEntries) do
        local key = entry.objectKey
        if entry.canFavorite and key and state.favorites[key] and not seen[key] then
          result[#result + 1] = entry
          seen[key] = true
        end
      end
    else
      for _, key in ipairs(state.favoriteOrder) do
        local entry = FavoriteModel.entryByKey[key]
        if entry and state.favorites[key] and not seen[key] then
          result[#result + 1] = entry
          seen[key] = true
        end
      end
    end
  elseif category.id == "all_items" then
    for _, entry in ipairs(completeEntries) do result[#result + 1] = entry end
  elseif category.id == "custom_commands" then
    result[#result + 1] = CustomCommandUI.addEntry
    for _, entry in ipairs(allEntries) do
      if entry.kind == "custom_command" then result[#result + 1] = entry end
    end
  elseif category.id == "input_settings" then
    for _, entry in ipairs(InputSettingsUI.entries) do result[#result + 1] = entry end
  else
    for _, entry in ipairs(allEntries) do
      if entry.cat == category.id then result[#result + 1] = entry end
    end
  end

  local modeFiltered = {}
  for _, entry in ipairs(result) do
    if stageEntryAvailable(entry, greedMode) then modeFiltered[#modeFiltered + 1] = entry end
  end
  result = modeFiltered

  if query ~= "" then
    local filtered = {}
    for _, entry in ipairs(result) do
      if searchableText(entry):find(query, 1, true) then filtered[#filtered + 1] = entry end
    end
    result = filtered
  end
  return result
end

local function resetSelection()
  state.customDeleteConfirmationId = nil
  state.selection = 1
  state.page = 1
  state.detailEntryId = nil
  state.detailPage = 1
end

local function setCategory(index)
  state.categoryIndex = ((index - 1) % #Catalog.categories) + 1
  state.categoryPage = math.floor((state.categoryIndex - 1) / CATEGORIES_PER_PAGE) + 1
  resetSelection()
end

local function changeCategoryPage(delta)
  local pageCount = math.max(1, math.ceil(#Catalog.categories / CATEGORIES_PER_PAGE))
  local targetPage = clamp(state.categoryPage + delta, 1, pageCount)
  if targetPage == state.categoryPage then return false end
  state.categoryPage = targetPage
  setCategory((state.categoryPage - 1) * CATEGORIES_PER_PAGE + 1)
  return true
end

local function changeEntryPage(delta, entries)
  local pageCount = math.max(1, math.ceil(#entries / ITEMS_PER_PAGE))
  local targetPage = clamp(state.page + delta, 1, pageCount)
  if targetPage == state.page then return false end
  state.customDeleteConfirmationId = nil
  state.page = targetPage
  state.selection = 1
  return true
end

local function resolveInitialMenuFocus(entries)
  if state.initialMenuFocusResolved then return entries end
  state.initialMenuFocusResolved = true
  if trim(state.search) ~= "" or currentCategory().id ~= "featured" or #entries > 0 then
    return entries
  end
  local allItems = categoryById.all_items
  if allItems then
    setCategory(allItems.index)
    entries = visibleEntries()
  end
  state.sidebarFocus = #entries == 0
  return entries
end

local function selectedEntry(entries)
  return entries[(state.page - 1) * ITEMS_PER_PAGE + state.selection]
end

local function toggleFavorite(entry)
  local key = entry and entry.objectKey or nil
  if not entry or not entry.canFavorite or not key then
    showToast("This entry cannot be favorited", "warning", 75)
    return
  end
  FavoriteModel.finalizeOrder(true)
  local wasFavorite = state.favorites[key] == true
  local previousIndex = FavoriteModel.orderIndex(key)
  assert((previousIndex ~= nil) == wasFavorite, "favorite state and recent order differ: " .. key)
  if wasFavorite then
    state.favorites[key] = nil
    table.remove(state.favoriteOrder, previousIndex)
  else
    if #state.favoriteOrder >= MAX_FAVORITES then
      showToast("Favorite limit reached", "warning", 120)
      return
    end
    state.favorites[key] = true
    table.insert(state.favoriteOrder, 1, key)
  end
  local saved, saveError = saveState()
  if not saved then
    if wasFavorite then
      state.favorites[key] = true
      table.insert(state.favoriteOrder, previousIndex, key)
    else
      state.favorites[key] = nil
      assert(state.favoriteOrder[1] == key, "new favorite moved before rollback")
      table.remove(state.favoriteOrder, 1)
    end
    showToast("Favorite could not be saved", "error", 150, "The change was reverted")
    debugLog("favorite save failed: " .. tostring(saveError))
    return
  end
  showToast(wasFavorite and "Removed from favorites" or "Added to Featured", "success", 75)
end

local function changeRepeat(delta)
  state.repeatCount = clamp(state.repeatCount + delta, 1, 99)
  if state.repeatCount > 20 then
    showToast("More than 20 repeats may cause a brief pause", "warning", 75)
  end
end

local KEY_CHARS = {
  [Keyboard.KEY_SPACE] = " ", [Keyboard.KEY_PERIOD] = ".", [Keyboard.KEY_MINUS] = "-",
  [Keyboard.KEY_SLASH] = "/", [Keyboard.KEY_EQUAL] = "=",
}
for code = Keyboard.KEY_0, Keyboard.KEY_9 do KEY_CHARS[code] = string.char(code) end
for code = Keyboard.KEY_A, Keyboard.KEY_Z do KEY_CHARS[code] = string.char(code + 32) end

local function controlPressed()
  return ConsoleUI.keyboard.pressed(Keyboard.KEY_LEFT_CONTROL)
    or ConsoleUI.keyboard.pressed(Keyboard.KEY_RIGHT_CONTROL)
end

local function markKeyboardInput()
  state.pointerActive = false
  state.controlMode = "keyboard"
end

local function captureEditableText(value, selectAll)
  if controlPressed() and ConsoleUI.keyboard.triggered(Keyboard.KEY_A) then
    return value, value ~= "", false
  end
  local backspace = ConsoleUI.keyboard.triggered(Keyboard.KEY_BACKSPACE)
  local delete = ConsoleUI.keyboard.triggered(Keyboard.KEY_DELETE)
  if selectAll and (backspace or delete) then return "", false, true end
  if backspace then
    return value:sub(1, math.max(0, #value - 1)), false, value ~= ""
  end
  for key, character in pairs(KEY_CHARS) do
    if ConsoleUI.keyboard.triggered(key) then
      if selectAll then return character, false, true end
      if #value < 120 then return value .. character, false, true end
      return value, false, false
    end
  end
  return value, selectAll, false
end

local function editableTextTriggered()
  if controlPressed() and ConsoleUI.keyboard.triggered(Keyboard.KEY_A) then
    markKeyboardInput()
    return true
  end
  if ConsoleUI.keyboard.triggered(Keyboard.KEY_BACKSPACE)
      or ConsoleUI.keyboard.triggered(Keyboard.KEY_DELETE) then
    markKeyboardInput()
    return true
  end
  for key in pairs(KEY_CHARS) do
    if ConsoleUI.keyboard.triggered(key) then
      markKeyboardInput()
      return true
    end
  end
  return false
end

local function captureSearchText(value)
  local nextValue, selectAll = captureEditableText(value, state.searchSelectAll)
  state.searchSelectAll = selectAll
  return nextValue
end

local function clearCommandHistoryNavigation()
  state.commandHistoryIndex = nil
  state.commandHistoryDraft = nil
  state.commandHistoryDraftRepeat = nil
end

local function decodeHistoryEntry(label)
  local command = tostring(label or "")
  local count = tonumber(command:match(" ×(%d+)$")) or 1
  if count > 1 then command = command:gsub(" ×%d+$", "") end
  return command, clamp(math.floor(count), 1, 99)
end

local function recallCommandHistory(delta)
  state.unknownCommandConfirmation = nil
  if #state.history == 0 then return end
  if state.commandHistoryIndex == nil then
    if delta < 0 then return end
    state.commandHistoryDraft = state.manualCommand
    state.commandHistoryDraftRepeat = state.repeatCount
    state.commandHistoryIndex = 1
  else
    local target = state.commandHistoryIndex + delta
    if target < 1 then
      state.manualCommand = state.commandHistoryDraft or ""
      state.repeatCount = clamp(state.commandHistoryDraftRepeat or 1, 1, 99)
      clearCommandHistoryNavigation()
      state.commandSelectAll = false
      return
    end
    state.commandHistoryIndex = clamp(target, 1, #state.history)
  end
  state.manualCommand, state.repeatCount = decodeHistoryEntry(
    state.history[state.commandHistoryIndex])
  state.commandSelectAll = false
end

local function captureCommandText()
  local value, selectAll, changed = captureEditableText(
    state.manualCommand, state.commandSelectAll)
  state.manualCommand = value
  state.commandSelectAll = selectAll
  if changed then
    clearCommandHistoryNavigation()
    state.unknownCommandConfirmation = nil
  end
end

local function beginCommandInput(entry)
  if entry and entry.catalogAction == "disabled" then
    showToast(disabledCommandReason(entry.commandSpec), "warning", 180)
    return false
  end
  if entry then
    state.manualCommand = entry.catalogAction == "manual"
      and (entry.commandTemplate or "") or entry.cmd
  end
  state.inputMode = "command"
  state.searchSelectAll = false
  state.commandSelectAll = entry ~= nil and entry.catalogAction ~= "manual"
    and state.manualCommand ~= ""
  state.unknownCommandConfirmation = nil
  clearCommandHistoryNavigation()
  return true
end

function CustomCommandUI.cancelEdit()
  state.inputMode = nil
  state.customEditId = nil
  state.customEditStage = nil
  state.customDraftCommand = ""
  state.customDraftName = ""
  state.customSelectAll = false
  state.customHistoryIndex = nil
  state.customHistoryDraft = nil
end

function CustomCommandUI.beginEdit(entry)
  local record = entry and state.customCommands:find(entry.customId) or nil
  state.customEditId = record and record.id or nil
  state.customEditStage = "command"
  state.customDraftCommand = record and record.command or ""
  state.customDraftName = record and record.name or ""
  state.customSelectAll = record ~= nil and state.customDraftCommand ~= ""
  state.customHistoryIndex = nil
  state.customHistoryDraft = nil
  state.customDeleteConfirmationId = nil
  state.inputMode = "custom_command"
  state.searchSelectAll = false
  state.commandSelectAll = false
  return true
end

function CustomCommandUI.captureText()
  local field = state.customEditStage == "name" and "customDraftName" or "customDraftCommand"
  local value, selectAll, changed = captureEditableText(state[field], state.customSelectAll)
  state[field] = value
  state.customSelectAll = selectAll
  if changed and state.customEditStage == "command" then
    state.customHistoryIndex = nil
    state.customHistoryDraft = nil
  end
end

function CustomCommandUI.recallHistory(delta)
  if state.customEditStage ~= "command" or #state.history == 0 then return false end
  if state.customHistoryIndex == nil then
    if delta < 0 then return false end
    state.customHistoryDraft = state.customDraftCommand
    state.customHistoryIndex = 1
  else
    local target = state.customHistoryIndex + delta
    if target < 1 then
      state.customDraftCommand = state.customHistoryDraft or ""
      state.customHistoryIndex = nil
      state.customHistoryDraft = nil
      state.customSelectAll = false
      return true
    end
    state.customHistoryIndex = clamp(target, 1, #state.history)
  end
  state.customDraftCommand = decodeHistoryEntry(state.history[state.customHistoryIndex])
  state.customSelectAll = false
  return true
end

function CustomCommandUI.selectRecord(id)
  local category = categoryById.custom_commands
  if category then setCategory(category.index) end
  local entries = visibleEntries()
  for index, entry in ipairs(entries) do
    if entry.customId == id then
      state.page = math.floor((index - 1) / ITEMS_PER_PAGE) + 1
      state.selection = ((index - 1) % ITEMS_PER_PAGE) + 1
      state.sidebarFocus = false
      return
    end
  end
end

function CustomCommandUI.confirmCommandStage()
  local value = trim(state.customDraftCommand)
  if value == "" then
    showToast("Command cannot be empty", "warning", 180)
    return false
  end
  if #value > 120 then
    showToast("Command is too long", "warning", 180)
    return false
  end
  if value:find("\0", 1, true) then
    showToast("Command contains an invalid character", "warning", 180)
    return false
  end
  local duplicate = state.customCommands:findByCommand(value)
  if duplicate and duplicate.id ~= state.customEditId then
    CustomCommandUI.cancelEdit()
    CustomCommandUI.selectRecord(duplicate.id)
    showToast("Command already saved", "warning", 120, "Located the existing entry")
    return false
  end
  state.customDraftCommand = value
  state.customEditStage = "name"
  state.customSelectAll = state.customDraftName ~= ""
  showToast("Command confirmed", "info", 60, "Enter an optional name; Enter saves")
  return true
end

function CustomCommandUI.saveDraft()
  local name = trim(state.customDraftName)
  if utf8sub(name, 40) ~= name then
    showToast("Name is limited to 40 characters", "warning", 120)
    return false
  end
  if name:find("[\r\n]") then
    showToast("Name cannot contain a line break", "warning", 120)
    return false
  end
  local modelSnapshot = state.customCommands:snapshot()
  local favoriteSnapshot, orderSnapshot = {}, {}
  for key, enabled in pairs(state.favorites) do favoriteSnapshot[key] = enabled end
  for index, key in ipairs(state.favoriteOrder) do orderSnapshot[index] = key end
  local ok, record = pcall(function()
    if state.customEditId then
      return state.customCommands:update(state.customEditId,
        state.customDraftCommand, name, true)
    end
    return state.customCommands:add(state.customDraftCommand, name, true)
  end)
  if not ok then
    showToast("Could not save custom command", "error", 180, tostring(record))
    return false
  end
  CustomCommandUI.rebuildEntries()
  local saved, err = saveState()
  if not saved then
    state.customCommands:restore(modelSnapshot)
    state.favorites, state.favoriteOrder = favoriteSnapshot, orderSnapshot
    CustomCommandUI.rebuildEntries()
    showToast("Custom command was not saved", "error", 180, err)
    return false
  end
  local id = record.id
  CustomCommandUI.cancelEdit()
  CustomCommandUI.selectRecord(id)
  showToast("Custom command saved", "success")
  return true
end

function CustomCommandUI.submitEdit()
  if state.customEditStage == "command" then return CustomCommandUI.confirmCommandStage() end
  return CustomCommandUI.saveDraft()
end

function CustomCommandUI.requestDelete(entry)
  if not entry or entry.kind ~= "custom_command" then return false end
  if state.customDeleteConfirmationId ~= entry.customId then
    state.customDeleteConfirmationId = entry.customId
    showToast("Delete “" .. tostring(entry.name) .. "”?", "warning", 180,
      "Press Delete or right-click again")
    return false
  end
  local modelSnapshot = state.customCommands:snapshot()
  local favoriteSnapshot, orderSnapshot = {}, {}
  for key, enabled in pairs(state.favorites) do favoriteSnapshot[key] = enabled end
  for index, key in ipairs(state.favoriteOrder) do orderSnapshot[index] = key end
  local key = entry.objectKey
  state.customCommands:remove(entry.customId)
  state.favorites[key] = nil
  for index = #state.favoriteOrder, 1, -1 do
    if state.favoriteOrder[index] == key then table.remove(state.favoriteOrder, index) end
  end
  state.customDeleteConfirmationId = nil
  CustomCommandUI.rebuildEntries()
  local saved, err = saveState()
  if not saved then
    state.customCommands:restore(modelSnapshot)
    state.favorites, state.favoriteOrder = favoriteSnapshot, orderSnapshot
    CustomCommandUI.rebuildEntries()
    showToast("Custom command was not deleted", "error", 180, err)
    return false
  end
  resetSelection()
  showToast("Custom command deleted", "success")
  return true
end

-- J514 added GetKeyboardDeviceId and restored 1-based pad query IDs,
-- while EntityPlayer.ControllerIndex remains 0-based. Keep state/leases in
-- player indices and translate only at the Input API boundary.
InputSettingsUI.controllerQueryOffset = 0
if type(Input.GetKeyboardDeviceId) == "function" then
  local ok, keyboardId = pcall(Input.GetKeyboardDeviceId)
  if ok and (keyboardId == -2 or keyboardId == 4294967294) then
    InputSettingsUI.controllerQueryOffset = 1
  end
end
function InputSettingsUI.controllerQueryIndex(index)
  return index + InputSettingsUI.controllerQueryOffset
end

local function addControllerCandidate(candidates, seen, index)
  index = tonumber(index)
  if not index then return end
  index = math.floor(index)
  -- J510 exposes keyboard -2 as uint32 4294967294 through ControllerIndex.
  -- Signed-negative device sentinels must never enter gamepad action polling.
  if index < 0 or index >= 2147483648 or seen[index] then return end
  seen[index] = true
  candidates[#candidates + 1] = index
end

local function controllerCandidates()
  if state.controllerCandidateSnapshot ~= nil then return state.controllerCandidateSnapshot end
  local candidates, seen = {}, {}
  local countOk, playerCount = pcall(function() return Game():GetNumPlayers() end)
  if not countOk or tonumber(playerCount) == nil then
    if not state.controllerEnumerationFailureLogged then
      state.controllerEnumerationFailureLogged = true
      debugLog("assigned controller enumeration unavailable; controller input skipped")
    end
    state.controllerCandidateSnapshot = candidates
    return candidates
  end
  local assignedPlayerCount = math.max(0, math.floor(tonumber(playerCount)))
  for playerIndex = 0, assignedPlayerCount - 1 do
    local playerOk, controllerIndex = pcall(function()
      local player = Isaac.GetPlayer(playerIndex)
      return player and player.ControllerIndex
    end)
    if playerOk then addControllerCandidate(candidates, seen, controllerIndex) end
  end
  if #candidates == 0 and state.runEndState == "game_over" then
    addControllerCandidate(candidates, seen, state.controllerIndex)
  end
  state.controllerCandidateSnapshot = candidates
  return candidates
end

local function controllerButtonPressed(button, index)
  if button == nil or type(Input.IsButtonPressed) ~= "function" then return false end
  local ok, pressed = pcall(Input.IsButtonPressed, button, InputSettingsUI.controllerQueryIndex(index))
  return ok and pressed == true
end

local function markControllerInput(index)
  state.controllerIndex = index
  state.pointerActive = false
  state.controlMode = "controller"
end

local function controllerButtonTriggeredAt(button, index)
  if button == nil or type(Input.IsButtonTriggered) ~= "function" then return false end
  local ok, triggered = pcall(Input.IsButtonTriggered, button, InputSettingsUI.controllerQueryIndex(index))
  return ok and triggered == true
end

local function controllerButtonTriggered(button)
  for _, index in ipairs(controllerCandidates()) do
    if controllerButtonTriggeredAt(button, index) then
      markControllerInput(index)
      return true
    end
  end
  return false
end

local function controllerActionTriggeredAt(action, index)
  if action == nil or type(Input.IsActionTriggered) ~= "function" then return false end
  local ok, triggered = pcall(Input.IsActionTriggered, action, InputSettingsUI.controllerQueryIndex(index))
  return ok and triggered == true
end

local function controllerRoleEvent(candidates, role, source, value)
  if value == nil then return nil end
  local triggeredAt = source == "action"
    and controllerActionTriggeredAt or controllerButtonTriggeredAt
  for _, index in ipairs(candidates) do
    if triggeredAt(value, index) then
      markControllerInput(index)
      return { role = role, source = source, value = value, index = index }
    end
  end
  return nil
end

function ConsoleUI.controllerActionValueAt(action, index)
  if action == nil or type(Input.GetActionValue) ~= "function" then return 0 end
  local ok, value = pcall(Input.GetActionValue, action, InputSettingsUI.controllerQueryIndex(index))
  value = ok and tonumber(value) or 0
  return value or 0
end

function ConsoleUI.controllerShoulderRoleEvent(candidates, role, action, button, analog)
  for _, index in ipairs(candidates) do
    local latchKey = role .. ":" .. tostring(index)
    local value = analog and ConsoleUI.controllerActionValueAt(action, index) or 0
    local actionTriggered = controllerActionTriggeredAt(action, index)
    local buttonTriggered = controllerButtonTriggeredAt(button, index)
    local actionPressed = false
    if analog and action ~= nil and type(Input.IsActionPressed) == "function" then
      local ok, pressed = pcall(Input.IsActionPressed, action, InputSettingsUI.controllerQueryIndex(index))
      actionPressed = ok and pressed == true
    end
    -- Raw, semantic and analog signals can arrive on different frames for one
    -- press. All sources share a latch; only complete release can re-arm it.
    if analog and not actionTriggered and not buttonTriggered and not actionPressed
        and not controllerButtonPressed(button, index)
        and value <= CONTROLLER_INPUT_COMPATIBILITY.triggerReleaseThreshold then
      state.controllerShoulderLatch[latchKey] = nil
    end
    if not analog or not state.controllerShoulderLatch[latchKey] then
      local source, eventValue
      if actionTriggered then
        source, eventValue = "action", action
      elseif buttonTriggered then
        source, eventValue = "button", button
      elseif analog and value >= CONTROLLER_INPUT_COMPATIBILITY.triggerPressThreshold then
        source, eventValue = "action_value", action
      end
      if source then
        if analog then state.controllerShoulderLatch[latchKey] = true end
        markControllerInput(index)
        return { role = role, source = source, value = eventValue, index = index }
      end
    end
  end
  return nil
end

function ConsoleUI.controllerShoulderOwnerActive(side, index, repeatAction, repeatButton, pageAction)
  local ownerKey = "owner:" .. side .. ":" .. tostring(index)
  if not state.controllerShoulderLatch[ownerKey] then return false end
  local actionPressed = false
  if repeatAction ~= nil and type(Input.IsActionPressed) == "function" then
    local ok, pressed = pcall(Input.IsActionPressed, repeatAction, InputSettingsUI.controllerQueryIndex(index))
    actionPressed = ok and pressed == true
  end
  local pageValue = ConsoleUI.controllerActionValueAt(pageAction, index)
  if actionPressed or controllerButtonPressed(repeatButton, index)
      or pageValue > CONTROLLER_INPUT_COMPATIBILITY.triggerReleaseThreshold then
    return true
  end
  state.controllerShoulderLatch[ownerKey] = nil
  return false
end

local function controllerShoulderEvent(candidates)
  -- Steam Input may expose shoulder controls only through semantic actions,
  -- while older runtimes may expose only named raw buttons. Resolve the four
  -- physical roles independently and let the existing business dispatcher
  -- consume a single event. Bumpers retain priority if a runtime aliases names.
  local previousAction = CONTROLLER_INPUT_COMPATIBILITY.pagePreviousAction
  if previousAction == CONTROLLER_INPUT_COMPATIBILITY.repeatDecreaseAction then previousAction = nil end
  local nextAction = CONTROLLER_INPUT_COMPATIBILITY.pageNextAction
  if nextAction == CONTROLLER_INPUT_COMPATIBILITY.repeatIncreaseAction then nextAction = nil end
  local event = ConsoleUI.controllerShoulderRoleEvent(candidates, "repeat_decrease",
    CONTROLLER_INPUT_COMPATIBILITY.repeatDecreaseAction, CONTROLLER_REPEAT_DECREASE, false)
  if event then
    local bumperEvidence = controllerButtonTriggeredAt(CONTROLLER_REPEAT_DECREASE, event.index)
      or controllerButtonPressed(CONTROLLER_REPEAT_DECREASE, event.index)
    local triggerEvidence = controllerButtonTriggeredAt(CONTROLLER_PAGE_PREVIOUS, event.index)
      or controllerButtonPressed(CONTROLLER_PAGE_PREVIOUS, event.index)
      or controllerActionTriggeredAt(previousAction, event.index)
      or ConsoleUI.controllerActionValueAt(previousAction, event.index)
        >= CONTROLLER_INPUT_COMPATIBILITY.triggerPressThreshold
    if bumperEvidence or not triggerEvidence then
      state.controllerShoulderLatch["owner:left:" .. tostring(event.index)] = true
      return event
    end
  end
  event = ConsoleUI.controllerShoulderRoleEvent(candidates, "repeat_increase",
    CONTROLLER_INPUT_COMPATIBILITY.repeatIncreaseAction, CONTROLLER_REPEAT_INCREASE, false)
  if event then
    local bumperEvidence = controllerButtonTriggeredAt(CONTROLLER_REPEAT_INCREASE, event.index)
      or controllerButtonPressed(CONTROLLER_REPEAT_INCREASE, event.index)
    local triggerEvidence = controllerButtonTriggeredAt(CONTROLLER_PAGE_NEXT, event.index)
      or controllerButtonPressed(CONTROLLER_PAGE_NEXT, event.index)
      or controllerActionTriggeredAt(nextAction, event.index)
      or ConsoleUI.controllerActionValueAt(nextAction, event.index)
        >= CONTROLLER_INPUT_COMPATIBILITY.triggerPressThreshold
    if bumperEvidence or not triggerEvidence then
      state.controllerShoulderLatch["owner:right:" .. tostring(event.index)] = true
      return event
    end
  end
  local previousSuppressed = false
  for _, index in ipairs(candidates) do
    if ConsoleUI.controllerShoulderOwnerActive("left", index,
        CONTROLLER_INPUT_COMPATIBILITY.repeatDecreaseAction, CONTROLLER_REPEAT_DECREASE,
        previousAction) then previousSuppressed = true end
  end
  local previousEvent
  if not previousSuppressed then
    previousEvent = ConsoleUI.controllerShoulderRoleEvent(candidates, "page_previous",
      previousAction, CONTROLLER_PAGE_PREVIOUS, true)
  end
  local nextSuppressed = false
  for _, index in ipairs(candidates) do
    if ConsoleUI.controllerShoulderOwnerActive("right", index,
        CONTROLLER_INPUT_COMPATIBILITY.repeatIncreaseAction, CONTROLLER_REPEAT_INCREASE,
        nextAction) then nextSuppressed = true end
  end
  local nextEvent
  if not nextSuppressed then
    nextEvent = ConsoleUI.controllerShoulderRoleEvent(candidates, "page_next",
      nextAction, CONTROLLER_PAGE_NEXT, true)
  end
  return previousEvent or nextEvent
end

local function controllerMenuEvent()
  local candidates = controllerCandidates()
  local event = controllerRoleEvent(candidates, "back", "action", CONTROLLER_ACTION_BACK)
  if event then return event end
  event = controllerRoleEvent(candidates, "confirm", "action", CONTROLLER_ACTION_CONFIRM)
  if event then return event end
  -- Primary actions always win. Explicit user bindings override secondary
  -- defaults; otherwise the available menu actions define X and Y semantics.
  if state.controllerFavoriteButton ~= nil then
    event = controllerRoleEvent(candidates, "back", "button", CONTROLLER_INPUT_COMPATIBILITY.back)
    if event then return event end
    event = controllerRoleEvent(candidates, "confirm", "button", CONTROLLER_INPUT_COMPATIBILITY.confirm)
    if event then return event end
    event = controllerRoleEvent(candidates, "favorite", "button", state.controllerFavoriteButton)
    if event then return event end
  end
  event = controllerRoleEvent(candidates, "details", "action", CONTROLLER_INPUT_COMPATIBILITY.detailsAction)
  if event then return event end
  event = controllerRoleEvent(candidates, "details", "button", CONTROLLER_INPUT_COMPATIBILITY.detailsButton)
  if event then return event end
  event = controllerRoleEvent(candidates, "favorite", "action", CONTROLLER_ACTION_FAVORITE)
  if event then return event end
  event = controllerRoleEvent(candidates, "back", "button", CONTROLLER_INPUT_COMPATIBILITY.back)
  if event then return event end
  event = controllerRoleEvent(candidates, "confirm", "button", CONTROLLER_INPUT_COMPATIBILITY.confirm)
  if event then return event end
  local favoriteButton = state.controllerFavoriteButton
    or CONTROLLER_INPUT_COMPATIBILITY.favorite
  event = controllerRoleEvent(candidates, "favorite", "button", favoriteButton)
  if event then return event end
  return controllerShoulderEvent(candidates)
end

local function controllerDirectionTriggered(action, button)
  local candidates = controllerCandidates()
  local event = controllerRoleEvent(candidates, "direction", "action", action)
  if event then return true end
  return controllerRoleEvent(candidates, "direction", "button", button) ~= nil
end

function InputSettingsUI.openSources()
  local sources, seen = {}, {}
  local function add(source, value)
    value = normalizeControllerButton(value)
    if value == nil or seen[value] then return end
    seen[value] = true
    sources[#sources + 1] = { source = source, value = value }
  end
  -- Keep the historical save key; a custom binding replaces both default sources.
  local custom = state.controllerOpenFallbackButton
  if custom ~= nil then
    add("calibrated", custom)
  else
    add("named_l3", CONTROLLER_OPEN_BUTTONS.named)
    add("legacy_l3", CONTROLLER_OPEN_BUTTONS.legacy)
  end
  return sources
end

function InputSettingsUI.updateRewindShortcut(enabled)
  state.rewindOpenBlocked = false
  if state.controllerRewindBinding == nil then return false end
  local index, suppressOpen = ConsoleUI.rewindShortcut:poll(state.controllerRewindBinding,
    controllerCandidates(), controllerButtonPressed, enabled)
  if index ~= nil then
    markControllerInput(index)
    queueCommand("rewind", 1)
  end
  if suppressOpen then
    state.controllerOpenHold = 0
    state.controllerOpenIndex, state.controllerOpenSource, state.controllerOpenValue = nil, nil, nil
  end
  state.rewindOpenBlocked = suppressOpen
  return index ~= nil
end

local function controllerOpenPressed()
  if state.controllerOpenIndex ~= nil and state.controllerOpenValue ~= nil then
    return controllerButtonPressed(state.controllerOpenValue, state.controllerOpenIndex),
      state.controllerOpenIndex, state.controllerOpenSource, state.controllerOpenValue
  end
  for _, index in ipairs(controllerCandidates()) do
    for _, candidate in ipairs(InputSettingsUI.openSources()) do
      if controllerButtonPressed(candidate.value, index) then
        return true, index, candidate.source, candidate.value
      end
    end
  end
  return false, nil, nil, nil
end

function InputSettingsUI.openTriggeredEvent()
  local candidates = controllerCandidates()
  for _, source in ipairs(InputSettingsUI.openSources()) do
    local event = controllerRoleEvent(candidates, "close", "button", source.value)
    if event then
      event.openSource = source.source
      return event
    end
  end
  return nil
end

function InputSettingsUI.cancelCalibration(message, detail)
  state.controllerCalibration = nil
  state.inputMode = nil
  showToast(message or "Key setup cancelled", "warning", 120,
    detail or "The previous setting was not changed")
end

function InputSettingsUI.pressedRawButtons(candidates)
  local pressed = {}
  for _, index in ipairs(candidates) do
    for button = 0, LIMITS.maxControllerButton do
      if controllerButtonPressed(button, index) then
        pressed[#pressed + 1] = { index = index, button = button }
      end
    end
  end
  return pressed
end

function InputSettingsUI.pressedKeyboardKeys()
  local pressed, seen = {}, {}
  for key in pairs(OPEN_KEY_NAMES) do
    if not seen[key] then
      local ok, down = pcall(ConsoleUI.keyboard.pressed, key)
      if ok and down == true then pressed[#pressed + 1] = { index = 0, button = key }; seen[key] = true end
    end
  end
  return pressed
end

function InputSettingsUI.updateRewindCapture(calibration)
  if InputSettingsUI.keyTriggered(Keyboard.KEY_ESCAPE) then
    InputSettingsUI.armInputLease("keyboard", Keyboard.KEY_ESCAPE, 0)
    InputSettingsUI.cancelCalibration()
    return true
  end
  local candidates = controllerCandidates()
  if #candidates == 0 then
    InputSettingsUI.cancelCalibration("No assigned controller detected",
      "Connect a controller and enter a run, then retry")
    return true
  end
  local pressed = InputSettingsUI.pressedRawButtons(candidates)
  if calibration.stage == "release" then
    calibration.releaseFrames = #pressed == 0 and calibration.releaseFrames + 1 or 0
    if calibration.releaseFrames < LIMITS.controllerCalibrationReleaseFrames then return true end
    calibration.stage = "detect"
  end
  local result = ConsoleUI.rewindShortcut.record(calibration, pressed)
  if result == "recorded" then
    if InputSettingsUI.rewindConflicts(calibration.candidateButton, state.controllerOpenFallbackButton) then
      calibration.candidateButton, calibration.candidateIndex = nil, nil
      calibration.conflict = true
      calibration.status = "Single button conflicts with Open; choose another button or a chord"
      return true
    end
    calibration.stage = "confirm"
    calibration.status = InputSettingsUI.formatValue("controller_rewind", calibration.candidateButton)
      .. "; Enter/A: save, Esc/B: cancel"
    state.controllerIndex = calibration.candidateIndex
  elseif result == "invalid" then
    calibration.status = "Use one or two buttons on the same controller; release all to retry"
  elseif result == "recording" then
    calibration.conflict = nil
    calibration.status = "Recording; add a second button if needed, then release all to review"
  elseif not calibration.conflict then
    calibration.status = "Hold one or two controller buttons; release to save or cancel"
  end
  return true
end

function InputSettingsUI.updateCalibration(keyboardEnter)
  local calibration = state.controllerCalibration
  if not calibration then
    state.inputMode = nil
    return true
  end
  calibration.remainingFrames = calibration.remainingFrames - 1
  if calibration.remainingFrames <= 0 then
    InputSettingsUI.cancelCalibration("Key setup timed out",
      "Try again, or map the target button to F6 in Steam Input")
    return true
  end

  if calibration.settingId == "controller_rewind" and calibration.stage ~= "confirm" then
    return InputSettingsUI.updateRewindCapture(calibration)
  end
  local controllerEvent = controllerMenuEvent()
  local keyboardCancel = InputSettingsUI.keyTriggered(Keyboard.KEY_ESCAPE)
  if keyboardCancel or (controllerEvent and controllerEvent.role == "back") then
    if controllerEvent then
      InputSettingsUI.armControllerInputLease(controllerEvent)
    else
      InputSettingsUI.armInputLease("keyboard", Keyboard.KEY_ESCAPE, 0)
    end
    InputSettingsUI.cancelCalibration()
    return true
  end

  if calibration.stage == "confirm" then
    local controllerConfirm = controllerEvent and controllerEvent.role == "confirm"
    if keyboardEnter or controllerConfirm then
      if controllerConfirm then
        InputSettingsUI.armControllerInputLease(controllerEvent)
      else
        InputSettingsUI.armInputLease("keyboard", Keyboard.KEY_ENTER, 0)
      end
      local ok, changed, err = InputSettingsUI.applySetting(calibration.settingId, calibration.candidateButton)
      if not ok then
        InputSettingsUI.cancelCalibration("Key setup save failed", "Previous setting restored: " .. tostring(err))
        return true
      end
      local button = calibration.candidateButton
      state.controllerCalibration = nil
      state.inputMode = nil
      showToast(changed and (InputSettingsUI.captureLabel(calibration.settingId) .. " saved") or "Setting unchanged", "success", 150,
        InputSettingsUI.formatValue(calibration.settingId, button))
    end
    return true
  end

  local candidates = calibration.device == "controller" and controllerCandidates() or { 0 }
  if calibration.device == "controller" and #candidates == 0 then
    InputSettingsUI.cancelCalibration("No assigned controller detected",
      "Connect a controller and enter a local run before retrying")
    return true
  end
  local pressed = calibration.device == "controller"
    and InputSettingsUI.pressedRawButtons(candidates) or InputSettingsUI.pressedKeyboardKeys()
  if calibration.stage == "release" then
    if #pressed == 0 then
      calibration.releaseFrames = calibration.releaseFrames + 1
      calibration.status = "Keep every button released " .. calibration.releaseFrames .. "/"
        .. LIMITS.controllerCalibrationReleaseFrames
      if calibration.releaseFrames >= LIMITS.controllerCalibrationReleaseFrames then
        calibration.stage = "detect"
        calibration.status = calibration.device == "keyboard"
          and "Hold the new keyboard open key" or "Hold the controller button you want to bind"
      end
    else
      calibration.releaseFrames = 0
      calibration.status = calibration.device == "keyboard"
        and "Release every keyboard key first" or "Release every controller button first"
    end
    return true
  end

  if calibration.stage == "candidate_release" then
    if #pressed == 0 then
      calibration.stage = "confirm"
      calibration.status = "Detected " .. InputSettingsUI.formatValue(calibration.settingId,
        calibration.candidateButton) .. "; Enter/A saves, Esc/B cancels"
    else
      calibration.status = "Release the candidate input, then confirm with Enter/A"
    end
    return true
  end

  if #pressed == 0 then
    calibration.stableFrames = 0
    calibration.candidateButton = nil
    calibration.candidateIndex = nil
    calibration.status = calibration.device == "keyboard"
      and "Hold the new keyboard open key" or "Hold the controller button you want to bind"
    return true
  end
  if #pressed > 1 then
    calibration.stableFrames = 0
    calibration.candidateButton = nil
    calibration.candidateIndex = nil
    calibration.status = "Multiple buttons detected; release all, then hold only one"
    return true
  end

  local candidate = pressed[1]
  local invalid = calibration.device == "keyboard" and not isValidOpenKey(candidate.button)
    or (calibration.settingId == "controller_open" and (InputSettingsUI.isReservedButton(candidate.button)
      or InputSettingsUI.rewindConflicts(state.controllerRewindBinding, candidate.button)))
  if invalid then
    calibration.stableFrames = 0
    calibration.candidateButton = nil
    calibration.candidateIndex = nil
    calibration.status = "That input conflicts with menu controls; release it and choose another"
    return true
  end
  if calibration.candidateButton ~= candidate.button
      or calibration.candidateIndex ~= candidate.index then
    calibration.candidateButton = candidate.button
    calibration.candidateIndex = candidate.index
    calibration.stableFrames = 1
  else
    calibration.stableFrames = calibration.stableFrames + 1
  end
  calibration.status = "Confirming " .. InputSettingsUI.formatValue(calibration.settingId, candidate.button) .. ": "
    .. calibration.stableFrames .. "/" .. LIMITS.controllerCalibrationStableFrames
  if calibration.stableFrames >= LIMITS.controllerCalibrationStableFrames then
    calibration.stage = "candidate_release"
    calibration.status = "Candidate is stable; release it before confirming"
    if calibration.device == "controller" then state.controllerIndex = candidate.index end
    state.pointerActive = false
    state.controlMode = "controller"
  end
  return true
end

local function moveGridSelection(entries, delta)
  if #entries == 0 then return end
  local current = (state.page - 1) * ITEMS_PER_PAGE + state.selection
  local target = clamp(current + delta, 1, #entries)
  if target ~= current then state.customDeleteConfirmationId = nil end
  state.page = math.floor((target - 1) / ITEMS_PER_PAGE) + 1
  state.selection = ((target - 1) % ITEMS_PER_PAGE) + 1
  state.detailEntryId = nil
  state.detailPage = 1
end

local function keyTriggered(key)
  local triggered = ConsoleUI.keyboard.triggered(key)
  if triggered then markKeyboardInput() end
  return triggered
end

local function enterTriggered()
  local pressed = ConsoleUI.keyboard.pressed(Keyboard.KEY_ENTER)
  local triggered = ConsoleUI.keyboard.triggered(Keyboard.KEY_ENTER)
  local rising = pressed and not state.keyboardEnterPressed
  state.keyboardEnterPressed = pressed
  if triggered or rising then
    markKeyboardInput()
    return true
  end
  return false
end

local function controllerActionPressed(action, index)
  if action == nil or type(Input.IsActionPressed) ~= "function" then return false end
  local ok, pressed = pcall(Input.IsActionPressed, action, InputSettingsUI.controllerQueryIndex(index))
  return ok and pressed == true
end

local function restartActionPressed()
  if ConsoleUI.keyboard.pressed(Keyboard.KEY_R) then return true end
  if CONTROLLER_ACTION_RESTART == nil then return false end
  local candidates, seen = {}, {}
  -- Preserve the old keyboard action alias only on the old query contract.
  -- On J514, player index 0 maps to the first pad, which may be unassigned.
  if InputSettingsUI.controllerQueryOffset == 0 then
    addControllerCandidate(candidates, seen, 0)
  end
  for _, index in ipairs(controllerCandidates()) do
    addControllerCandidate(candidates, seen, index)
  end
  for _, index in ipairs(candidates) do
    if controllerActionPressed(CONTROLLER_ACTION_RESTART, index) then return true end
  end
  return false
end

local function clearInputLease()
  state.inputLease = nil
end

local function armInputLease(kind, value, index)
  assert(kind == "keyboard" or kind == "mouse" or kind == "action"
      or kind == "controller_button", "unsupported input lease kind")
  assert(type(value) == "number", "input lease value must be numeric")
  state.inputLease = { kind = kind, value = value, index = tonumber(index) or 0 }
end

local function armControllerInputLease(event)
  if not event then return end
  local kind = event.source == "action" and "action" or "controller_button"
  armInputLease(kind, event.value, event.index)
end

InputSettingsUI.keyTriggered = keyTriggered
InputSettingsUI.armInputLease = armInputLease
InputSettingsUI.armControllerInputLease = armControllerInputLease

local function inputLeaseActive()
  local lease = state.inputLease
  if not lease then return false end
  local pressed
  if lease.kind == "action" then
    pressed = controllerActionPressed(lease.value, lease.index)
  elseif lease.kind == "keyboard" then
    pressed = ConsoleUI.keyboard.pressed(lease.value)
  elseif lease.kind == "mouse" then
    pressed = Input.IsMouseBtnPressed(lease.value)
  else
    pressed = controllerButtonPressed(lease.value, lease.index)
  end
  if pressed then return true end
  clearInputLease()
  return false
end

local function controllerConfirmPressed(index)
  if state.controllerConfirmSource == "action" then
    return controllerActionPressed(state.controllerConfirmValue, index)
  elseif state.controllerConfirmSource == "button" then
    return controllerButtonPressed(state.controllerConfirmValue, index)
  end
  return false
end

local function collectibleIdFromEntry(entry)
  if not entry then return nil end
  return tonumber(tostring(entry.cmd or ""):match("^giveitem%s+c(%d+)%s*$"))
end

local function hasOfficialImmediateGrant(entry)
  local itemId = collectibleIdFromEntry(entry)
  if not itemId then return false end
  if officialGrantCache[itemId] ~= nil then return officialGrantCache[itemId] end

  local hasGrant = false
  local itemConfig = getSharedItemConfig()
  if itemConfig then
    local itemOk, config = pcall(function() return itemConfig:GetCollectible(itemId) end)
    if itemOk and config then
      for _, field in ipairs(OFFICIAL_GRANT_FIELDS) do
        local fieldOk, value = pcall(function() return config[field] end)
        if fieldOk and (tonumber(value) or 0) ~= 0 then
          hasGrant = true
          break
        end
      end
    end
  end
  officialGrantCache[itemId] = hasGrant
  return hasGrant
end

local function removalCommand(entry)
  if not entry or entry.canRemove ~= true or hasOfficialImmediateGrant(entry) then return nil end
  local itemCode = tostring(entry.cmd or ""):match("^giveitem%s+(.+)$")
  if itemCode then return "remove " .. itemCode end
  return nil
end

local function removalUnavailableMessage(entry, controller)
  if hasOfficialImmediateGrant(entry) then
    return controller
      and "This item grants resources immediately; holding A cannot reverse them"
      or "This item grants resources immediately; removing it will not take them back"
  end
  return controller
      and "This action has no removable item; tap A to execute it"
      or "This action has no removable item"
end

local function clearControllerConfirm()
  state.controllerConfirmHold = 0
  state.controllerConfirmCommand = nil
  state.controllerConfirmRemoveCommand = nil
  state.controllerConfirmRemoveMessage = nil
  state.controllerConfirmRepeat = 1
  state.controllerConfirmRepeatMax = nil
  state.controllerConfirmIndex = nil
  state.controllerConfirmSource = nil
  state.controllerConfirmValue = nil
  state.controllerConfirmTrustedUnknown = false
  state.controllerConfirmGroundPickup = nil
  state.controllerConfirmRawPassthrough = false
end

local function updateControllerConfirm()
  if not state.controllerConfirmCommand then return false end
  local index = state.controllerConfirmIndex or state.controllerIndex or 0
  if controllerConfirmPressed(index) then
    state.controllerConfirmHold = state.controllerConfirmHold + 1
    if state.controllerConfirmHold >= LIMITS.controllerRemoveHoldFrames then
      local command = state.controllerConfirmRemoveCommand
      local message = state.controllerConfirmRemoveMessage
      local source, value = state.controllerConfirmSource, state.controllerConfirmValue
      clearControllerConfirm()
      if command then
        armInputLease(source == "action" and "action" or "controller_button", value, index)
        queueCommand(command, 1)
      else
  showToast(message or "This action has no removable item; tap A to execute it", "warning", 120)
      end
    end
  else
    local command = state.controllerConfirmCommand
    local repeatCount = state.controllerConfirmRepeat
    local repeatMax = state.controllerConfirmRepeatMax
    local trustedUnknown = state.controllerConfirmTrustedUnknown
    local groundPickup = state.controllerConfirmGroundPickup
    local rawPassthrough = state.controllerConfirmRawPassthrough
    local source, value = state.controllerConfirmSource, state.controllerConfirmValue
    clearControllerConfirm()
    armInputLease(source == "action" and "action" or "controller_button", value, index)
    queueCommand(command, repeatCount, repeatMax, trustedUnknown, rawPassthrough, groundPickup)
  end
  return true
end

local function handleKeyboardAndController(entries)
  local keyboardEnter = enterTriggered()
  if state.open and state.inputMode == "setting_capture" then
    InputSettingsUI.updateCalibration(keyboardEnter)
    return
  end
  local controllerOpen = false
  local openPressed, openIndex, openSource, openValue = controllerOpenPressed()
  if state.rewindOpenBlocked then openPressed = false end
  if not state.open and openPressed then
    if state.controllerOpenIndex ~= openIndex or state.controllerOpenValue ~= openValue then
      state.controllerOpenHold = 0
    end
    state.controllerOpenIndex = openIndex
    state.controllerOpenSource = openSource
    state.controllerOpenValue = openValue
    state.controllerOpenHold = state.controllerOpenHold + 1
    if state.controllerOpenHold >= LIMITS.controllerOpenHoldFrames and not state.controllerOpenLatched then
      state.controllerOpenLatched = true
      state.controllerIndex = openIndex
      state.pointerActive = false
      state.controlMode = "controller"
      controllerOpen = true
    end
  elseif not state.open then
    state.controllerOpenHold = 0
    state.controllerOpenLatched = false
    state.controllerOpenIndex = nil
    state.controllerOpenSource = nil
    state.controllerOpenValue = nil
  end

  local keyboardOpen = keyTriggered(state.openKey or DEFAULT_OPEN_KEY)
  if keyboardOpen or controllerOpen then
    if state.open and keyboardOpen then
      armInputLease("keyboard", state.openKey or DEFAULT_OPEN_KEY, 0)
    end
    setMenuOpen(not state.open)
    return
  end
  if not state.open then return end

  local controllerClose = InputSettingsUI.openTriggeredEvent()
  if controllerClose then
    armControllerInputLease(controllerClose)
    setMenuOpen(false)
    return
  end
  local controllerEvent = controllerMenuEvent()

  if state.inputMode == "search" then
    if editableTextTriggered() then
      state.search = captureSearchText(state.search)
      resetSelection()
    elseif keyTriggered(Keyboard.KEY_ESCAPE) or (controllerEvent and controllerEvent.role == "back") then
      state.inputMode = nil
      state.searchSelectAll = false
      state.commandSelectAll = false
    elseif keyboardEnter or (controllerEvent and controllerEvent.role == "confirm") then
      state.inputMode = nil
      state.searchSelectAll = false
      state.commandSelectAll = false
      resetSelection()
    end
    return
  elseif state.inputMode == "command" then
    if keyTriggered(Keyboard.KEY_UP) then
      recallCommandHistory(1)
    elseif keyTriggered(Keyboard.KEY_DOWN) then
      recallCommandHistory(-1)
    elseif editableTextTriggered() then
      captureCommandText()
    elseif keyTriggered(Keyboard.KEY_ESCAPE) or (controllerEvent and controllerEvent.role == "back") then
      if state.unknownCommandConfirmation then
        state.unknownCommandConfirmation = nil
      else
        state.inputMode = nil
        state.commandSelectAll = false
        clearCommandHistoryNavigation()
      end
    elseif keyboardEnter or (controllerEvent and controllerEvent.role == "confirm") then
      if controllerEvent then
        armControllerInputLease(controllerEvent)
      else
        armInputLease("keyboard", Keyboard.KEY_ENTER, 0)
      end
      queueCommand(state.manualCommand, state.repeatCount)
    elseif controllerEvent and controllerEvent.role == "repeat_decrease" then
      changeRepeat(-1)
    elseif controllerEvent and controllerEvent.role == "repeat_increase" then
      changeRepeat(1)
    end
    return
  elseif state.inputMode == "custom_command" then
    if state.customEditStage == "command" and keyTriggered(Keyboard.KEY_UP) then
      CustomCommandUI.recallHistory(1)
    elseif state.customEditStage == "command" and keyTriggered(Keyboard.KEY_DOWN) then
      CustomCommandUI.recallHistory(-1)
    elseif editableTextTriggered() then
      CustomCommandUI.captureText()
    elseif keyTriggered(Keyboard.KEY_ESCAPE) or (controllerEvent and controllerEvent.role == "back") then
      CustomCommandUI.cancelEdit()
    elseif keyboardEnter then
      armInputLease("keyboard", Keyboard.KEY_ENTER, 0)
      CustomCommandUI.submitEdit()
    end
    return
  end

  if updateControllerConfirm() then return end

  local keyboardEscape = keyTriggered(Keyboard.KEY_ESCAPE)
  if keyboardEscape or (controllerEvent and controllerEvent.role == "back") then
    if controllerEvent then
      armControllerInputLease(controllerEvent)
    else
      armInputLease("keyboard", Keyboard.KEY_ESCAPE, 0)
    end
    setMenuOpen(false)
    return
  end
  if keyTriggered(Keyboard.KEY_SLASH) then
    state.inputMode = "search"
    state.searchSelectAll = false
    state.commandSelectAll = false
    clearCommandHistoryNavigation()
    return
  end
  if keyTriggered(Keyboard.KEY_C) then
    local entry = selectedEntry(entries)
    if entry and (entry.kind == "custom_command" or entry.kind == "custom_add") then
      CustomCommandUI.beginEdit(entry.kind == "custom_command" and entry or nil)
    else
      beginCommandInput(entry)
    end
    return
  end
  if keyTriggered(Keyboard.KEY_DELETE) then
    CustomCommandUI.requestDelete(selectedEntry(entries))
    return
  end
  if controllerEvent and (controllerEvent.role == "page_previous"
      or controllerEvent.role == "page_next") then
    local delta = controllerEvent.role == "page_previous" and -1 or 1
    if state.sidebarFocus then
      changeCategoryPage(delta)
    else
      changeEntryPage(delta, entries)
    end
    return
  end
  if controllerEvent and controllerEvent.role == "repeat_decrease" then
    changeRepeat(-1)
    return
  elseif controllerEvent and controllerEvent.role == "repeat_increase" then
    changeRepeat(1)
    return
  end
  if keyTriggered(Keyboard.KEY_F) or (controllerEvent and controllerEvent.role == "favorite") then
    toggleFavorite(selectedEntry(entries))
    return
  end
  if keyTriggered(Keyboard.KEY_D)
      or (controllerEvent and controllerEvent.role == "details") then
    Presentation.advanceDetails(entries)
    return
  end
  if keyTriggered(Keyboard.KEY_MINUS) then
    changeRepeat(-1)
    return
  end
  if keyTriggered(Keyboard.KEY_EQUAL) or keyTriggered(Keyboard.KEY_KP_ADD) then
    changeRepeat(1)
    return
  end

  local maxPage = math.max(1, math.ceil(#entries / ITEMS_PER_PAGE))
  if keyTriggered(Keyboard.KEY_PAGE_UP) then
    changeEntryPage(-1, entries)
    return
  end
  if keyTriggered(Keyboard.KEY_PAGE_DOWN) then
    changeEntryPage(1, entries)
    return
  end

  local up = keyTriggered(Keyboard.KEY_UP)
    or controllerDirectionTriggered(CONTROLLER_ACTION_UP, CONTROLLER_DPAD_UP)
  local down = keyTriggered(Keyboard.KEY_DOWN)
    or controllerDirectionTriggered(CONTROLLER_ACTION_DOWN, CONTROLLER_DPAD_DOWN)
  local left = keyTriggered(Keyboard.KEY_LEFT)
    or controllerDirectionTriggered(CONTROLLER_ACTION_LEFT, CONTROLLER_DPAD_LEFT)
  local right = keyTriggered(Keyboard.KEY_RIGHT)
    or controllerDirectionTriggered(CONTROLLER_ACTION_RIGHT, CONTROLLER_DPAD_RIGHT)
  local keyboardConfirm = keyboardEnter
  local controllerConfirm = controllerEvent and controllerEvent.role == "confirm"
  local confirm = keyboardConfirm or controllerConfirm
  if up or down or left or right or confirm then state.pointerActive = false end

  if state.sidebarFocus then
    if up then setCategory(state.categoryIndex - 1) end
    if down then setCategory(state.categoryIndex + 1) end
    if right or confirm then state.sidebarFocus = false end
    return
  end

  if left and ((state.selection - 1) % GRID_COLUMNS == 0) then state.sidebarFocus = true return end
  if left then moveGridSelection(entries, -1) end
  if right then moveGridSelection(entries, 1) end
  if up then moveGridSelection(entries, -GRID_COLUMNS) end
  if down then moveGridSelection(entries, GRID_COLUMNS) end
  local pageCount = math.min(ITEMS_PER_PAGE, math.max(0, #entries - (state.page - 1) * ITEMS_PER_PAGE))
  state.selection = clamp(state.selection, 1, math.max(1, pageCount))
  if keyboardConfirm then
    local entry = selectedEntry(entries)
    if entry then
      armInputLease("keyboard", Keyboard.KEY_ENTER, 0)
      queueEntry(entry, state.repeatCount)
    end
  elseif controllerConfirm then
    local entry = selectedEntry(entries)
    if entry then
      if entry.catalogAction and entry.catalogAction ~= "execute" then
        armControllerInputLease(controllerEvent)
        queueEntry(entry, state.repeatCount)
        return
      end
      state.controllerConfirmHold = 0
      state.controllerConfirmGroundPickup = ConsoleUI.pedestals.request(entry, state.pedestalEnabled)
      state.controllerConfirmCommand = entry.cmd
      state.controllerConfirmRemoveCommand = removalCommand(entry)
      state.controllerConfirmRemoveMessage = removalUnavailableMessage(entry, true)
      state.controllerConfirmRepeat = state.repeatCount
      state.controllerConfirmRepeatMax = entry.repeatMax
      state.controllerConfirmTrustedUnknown = entry.trustedUnknown == true
      state.controllerConfirmRawPassthrough = entry.rawPassthrough == true
      state.controllerConfirmSource = controllerEvent.source
      state.controllerConfirmValue = controllerEvent.value
      state.controllerConfirmIndex = controllerEvent.index or state.controllerIndex or 0
    end
  end
end

local function drawRect(x, y, width, height, color)
  pixel.Scale = Vector(width, height)
  pixel.Color = color
  pixel:Render(Vector(x, y), Vector(0, 0), Vector(0, 0))
end

-- The outer tip is the existing hit-test position. Only the menu surface
-- calls this renderer; it never owns input or changes the game's Options.
Presentation.cursor = {
  outline = {
    {0, 1}, {0, 2}, {0, 3}, {0, 4}, {0, 5}, {0, 6}, {0, 7},
    {0, 8}, {0, 9}, {0, 6}, {0, 2, 3, 3}, {3, 3}, {4, 2},
  },
  fill = {
    {}, {}, {1, 1}, {1, 2}, {1, 3}, {1, 4}, {1, 5},
    {1, 6}, {1, 3}, {1, 1, 3, 2}, {4, 1}, {4, 1}, {},
  },
  outlineColor = Color(0, 0, 0, 1, 0, 0, 0),
  fillColor = Color(1, 1, 1, 1, 0, 0, 0),
}

Presentation.cursor.layers = {Presentation.cursor.outline, Presentation.cursor.fill}

function Presentation.drawFullscreenCursor(mouse)
  if not state.open or state.fullscreenCursorEnabled == false or not Options.Fullscreen then return end
  for layerIndex, rows in ipairs(Presentation.cursor.layers) do
    local color = layerIndex == 1 and Presentation.cursor.outlineColor or Presentation.cursor.fillColor
    for row, spans in ipairs(rows) do
      for index = 1, #spans, 2 do
        drawRect(mouse.X + spans[index], mouse.Y + row - 1, spans[index + 1], 1, color)
      end
    end
  end
end

local FAVORITE_STAR_SPANS = {
  { 4, 1 }, { 3, 3 }, { 0, 9 }, { 1, 7 }, { 2, 5 },
  { 2, 5 }, { 1, 2, 6, 2 }, { 0, 2, 7, 2 }, { 0, 1, 8, 1 },
}

local FAVORITE_STAR_CELLS = {}
for row, spans in ipairs(FAVORITE_STAR_SPANS) do
  FAVORITE_STAR_CELLS[row] = {}
  for index = 1, #spans, 2 do
    for column = spans[index], spans[index] + spans[index + 1] - 1 do
      FAVORITE_STAR_CELLS[row][column] = true
    end
  end
end

local function drawFavoriteStar(x, y, width, height, filled)
  local cell = 1
  local starW, starH = 9, #FAVORITE_STAR_SPANS
  local startX = math.floor(x + (width - starW) / 2)
  local startY = math.floor(y + (height - starH) / 2)
  for row, spans in ipairs(FAVORITE_STAR_SPANS) do
    for index = 1, #spans, 2 do
      drawRect(startX + spans[index] * cell - 1, startY + (row - 1) * cell - 1,
        spans[index + 1] * cell + 2, cell + 2, COLORS.panel)
    end
  end
  if filled then
    for row, spans in ipairs(FAVORITE_STAR_SPANS) do
      for index = 1, #spans, 2 do
        drawRect(startX + spans[index] * cell, startY + (row - 1) * cell,
          spans[index + 1] * cell, cell, COLORS.gold)
      end
    end
  else
    for row, columns in ipairs(FAVORITE_STAR_CELLS) do
      local previous = FAVORITE_STAR_CELLS[row - 1]
      local following = FAVORITE_STAR_CELLS[row + 1]
      for column = 0, starW - 1 do
        if columns[column] and not (previous and previous[column]
            and following and following[column]
            and columns[column - 1] and columns[column + 1]) then
          drawRect(startX + column * cell, startY + (row - 1) * cell,
            cell, cell, COLORS.favoriteOff)
        end
      end
    end
  end
end

function Presentation.syncTypography()
  if not Presentation.typography then
    local root = Presentation.hdRoot
    debugLog("HD font root=" .. root)
    Presentation.typography = Presentation.typographyModule.new({body = font10, title = font12,
      root = root .. "resources/font/hd/", log = debugLog,
      coverage = function() return Presentation.hdCoverage end})
  end
  local before = Presentation.typography.active
  local ok, err = Presentation.typography:enable(state.hdFontEnabled == true)
  font10, font12 = Presentation.typography:get("body"), Presentation.typography:get("title")
  if err and not Presentation.hdWarningShown then
    Presentation.hdWarningShown = true
    showToast("HD font unavailable; using Classic this session", "warning", 240)
  end
  if before ~= Presentation.typography.active then
    state.pointerActive, state.layoutSignature = false, nil
    state.lastMouseX, state.lastMouseY = nil, nil
    state.mouseDown = Input.IsMouseBtnPressed(0)
    state.rightMouseDown = Input.IsMouseBtnPressed(1)
    debugLog("menu style=" .. (Presentation.typography.active and "hd" or "classic"))
  end
end

local function drawText(value, x, y, role, color, boxWidth, centered)
  if fontLoaded then
    -- Measure glyphs with the active font; keep classic container and text sizes.
    local selectedFont = role == "title" and font12 or font10
    if role == "caption" and Presentation.typography then selectedFont = Presentation.typography:get(role) end
    local text = tostring(value)
    local width = math.floor((boxWidth or 0) + 0.5)
    if width > 0 and selectedFont:GetStringWidthUTF8(text) > width then
      local limit = math.min(#text, 96)
      local fitted = (Presentation.typography and Presentation.typography.active
        and selectedFont:GetStringWidthUTF8("...") > width) and "" or "..."
      while limit > 1 do
        local candidate = utf8sub(text, limit) .. "..."
        if selectedFont:GetStringWidthUTF8(candidate) <= width then
          fitted = candidate
          break
        end
        limit = limit - 1
      end
      text = fitted
    end
    selectedFont:DrawStringUTF8(
      text,
      math.floor(x + 0.5),
      math.floor(y + 0.5),
      color or TEXT.main,
      width,
      centered or false
    )
  else
    Isaac.RenderText(tostring(value), x, y, 1, 1, 1, 1)
  end
end

local function safeLineHeight(font, fallback)
  local ok, value = pcall(function() return font:GetLineHeight() end)
  value = ok and tonumber(value) or nil
  if not value or value <= 0 then return fallback end
  return math.max(fallback, math.floor(value + 0.5))
end

local function safeTextWidth(font, value)
  local text = tostring(value or "")
  local ok, width = pcall(function() return font:GetStringWidthUTF8(text) end)
  if ok and tonumber(width) then return math.floor(tonumber(width) + 0.5) end
  return #text * 8
end

local function fittingText(candidates, width)
  for _, value in ipairs(candidates) do
    if safeTextWidth(font10, value) <= width then return value end
  end
  return ""
end

local function fittingInputText(value, width)
  local text = tostring(value or "")
  if safeTextWidth(font10, text) <= width then return text end
  local start = math.max(1, #text - 95)
  while start <= #text do
    local candidate = "..." .. text:sub(start)
    if safeTextWidth(font10, candidate) <= width then return candidate end
    start = start + 1
  end
  return ""
end

function Presentation.fittingLeadingText(value, width)
  local text = tostring(value or "")
  if safeTextWidth(font10, text) <= width then return text end
  local limit = math.min(#text, 256)
  while limit > 0 do
    local candidate = utf8sub(text, limit) .. "..."
    if safeTextWidth(font10, candidate) <= width then return candidate end
    limit = limit - 1
  end
  return ""
end

local function resolveFooterContext(entries)
  if state.inputMode == "search" then return "search", nil end
  if state.inputMode == "command" then return "command", nil end
  if state.inputMode == "custom_command" then return "custom_command", nil end
  if state.inputMode == "setting_capture" then return "setting_capture", nil end
  if state.sidebarFocus then return "category", currentCategory() end
  local entry = selectedEntry(entries)
  if entry then return "entry", entry end
  return "empty", nil
end

local function categoryFooterText(category, greedMode, width)
  local candidates
  if category.id == "stage" and greedMode then
    candidates = {
      "Greed safe route: stage 1-7; hidden floors and suffix combinations are blocked",
      "Greed route: stages 1-7.",
      "Greed stages 1-7.",
    }
  else
    candidates = { category.desc or "", category.shortDesc or "" }
  end
  local text = fittingText(candidates, width)
  if text == "" and Presentation.typography and Presentation.typography.active then
    return Presentation.fittingLeadingText(candidates[1], width)
  end
  assert(text ~= "", "category description does not fit: " .. tostring(category.id))
  return text
end

local function splitUtf8(value)
  local text = tostring(value or "")
  local result = {}
  local index = 1
  while index <= #text do
    local byte = text:byte(index)
    local length = 1
    if byte >= 0xF0 then length = 4
    elseif byte >= 0xE0 then length = 3
    elseif byte >= 0xC0 then length = 2 end
    result[#result + 1] = text:sub(index, index + length - 1)
    index = index + length
  end
  return result
end

local function wrapText(value, width, maxLines)
  if Presentation.typography and Presentation.typography.active then
    return Presentation.typography:wrap(value, width, maxLines, "body")
  end
  local lines = {}
  local current = ""
  local chars = splitUtf8(value)
  for _, char in ipairs(chars) do
    local candidate = current .. char
    if current ~= "" and safeTextWidth(font10, candidate) > width then
      lines[#lines + 1] = current
      current = char == " " and "" or char
      if #lines >= maxLines then
        current = ""
        break
      end
    else
      current = candidate
    end
  end
  if #lines < maxLines and current ~= "" then lines[#lines + 1] = current end
  return lines, #lines >= maxLines and current == ""
end

local function computeLayout(screenWidth, screenHeight)
  -- The font option preserves classic control geometry and pagination.
  local geometryBody = Presentation.typography and Presentation.typography.classic.body or font10
  local geometryTitle = Presentation.typography and Presentation.typography.classic.title or font12
  local line10 = safeLineHeight(geometryBody, 16)
  local line12 = safeLineHeight(geometryTitle, line10 + 4)
  local shortSide = math.min(screenWidth, screenHeight)
  local pad = clamp(math.floor(shortSide * 0.012), 5, 12)
  local margin = clamp(math.floor(shortSide * 0.025), 8, 22)
  local panelX, panelY = margin, margin
  -- The late shader suppresses native corner hints through depth, so the
  -- death menu uses the same full panel bounds as the ordinary menu.
  local deathLayout = state.runEndState == "game_over"
  local panelW, panelH = screenWidth - margin * 2, screenHeight - margin * 2

  local widestCategory = math.max(
    safeTextWidth(geometryBody, "ISAAC TOOLS"),
    safeTextWidth(geometryBody, "CONSOLE UI")
  )
  for _, category in ipairs(Catalog.categories) do
    widestCategory = math.max(widestCategory, safeTextWidth(geometryBody, category.name or ""))
  end
  local iconW = math.max(line10, safeTextWidth(geometryBody, "ALL"))
  local sidebarMin = math.floor(panelW * 0.22)
  local sidebarMax = math.floor(panelW * 0.34)
  local sidebarW = clamp(widestCategory + iconW + pad * 5, sidebarMin, sidebarMax)
  local contentX = panelX + sidebarW + pad * 2
  local contentW = panelW - sidebarW - pad * 3

  local categoryHeaderH = line10 * 3 + pad * 4
  local categoryRowH = line10 + pad
  local categoryNavH = line10 + pad * 2
  local categoryTop = panelY + categoryHeaderH
  CATEGORIES_PER_PAGE = deathLayout and math.max(1, math.min(6,
    math.floor((panelH - categoryHeaderH - categoryNavH - pad * 2) / categoryRowH))) or 6
  state.categoryPage = math.floor((state.categoryIndex - 1) / CATEGORIES_PER_PAGE) + 1
  local categoryNavY = categoryTop + CATEGORIES_PER_PAGE * categoryRowH + pad

  local closeW = line10 + pad * 2
  local searchH = line10 + pad * 2
  local desiredSearchW = safeTextWidth(geometryBody, "Search: name/alias/ID") + pad * 3
  local searchW = clamp(desiredSearchW, math.floor(contentW * 0.30), math.floor(contentW * 0.46))
  local searchX = contentX + contentW - closeW - pad - searchW
  local searchY = panelY + pad
  local closeX = contentX + contentW - closeW
  local titleH = math.max(line12, searchH)
  local headerH = titleH + line10 + pad * 4

  local footerH = line10 * 3 + pad * 5
  local footerY = panelY + panelH - footerH
  local gridY = panelY + headerH
  local gridH = math.max(1, footerY - gridY - pad)
  local pageSize = deathLayout and GRID_COLUMNS * math.max(1, math.min(4,
    math.floor((gridH + pad) / (line10 + pad * 3)))) or 8
  if pageSize ~= ITEMS_PER_PAGE then
    local selected = (state.page - 1) * ITEMS_PER_PAGE + state.selection - 1
    ITEMS_PER_PAGE = pageSize
    state.page = math.floor(selected / pageSize) + 1
    state.selection = (selected % pageSize) + 1
  end
  local gridRows = math.ceil(ITEMS_PER_PAGE / GRID_COLUMNS)
  local gap = pad
  local cardW = math.floor((contentW - gap * (GRID_COLUMNS - 1)) / GRID_COLUMNS)
  local cardH = math.floor((gridH - gap * (gridRows - 1)) / gridRows)
  local itemIconLimit = math.floor(cardW * 0.25)
  local itemIconW = math.max(1, math.min(itemIconLimit, cardH))
  local cardIconW = math.max(1, math.min(cardH, math.floor(cardW * 0.25)))

  local buttonH = line10 + pad * 2
  local repeatLabelW = math.max(safeTextWidth(geometryBody, "LB/RB"), safeTextWidth(geometryBody, "Repeat"))
  local countW = math.max(safeTextWidth(geometryBody, "99"), line10 + pad)
  local stepW = math.max(safeTextWidth(geometryBody, "+"), line10) + pad * 2
  local repeatW = repeatLabelW + stepW * 2 + countW + pad * 5
  local starW = 9 + pad * 2

  local layout = {
    screenWidth = screenWidth, screenHeight = screenHeight,
    line10 = line10, line12 = line12, pad = pad,
    panelX = panelX, panelY = panelY, panelW = panelW, panelH = panelH,
    sidebarW = sidebarW, contentX = contentX, contentW = contentW,
    iconW = iconW, itemIconW = itemIconW, cardIconW = cardIconW, categoryHeaderH = categoryHeaderH,
    categoryTop = categoryTop, categoryRowH = categoryRowH,
    categoryNavY = categoryNavY, categoryNavH = categoryNavH,
    searchX = searchX, searchY = searchY, searchW = searchW, searchH = searchH,
    closeX = closeX, closeW = closeW, titleH = titleH, headerH = headerH,
    footerY = footerY, footerH = footerH,
    gridY = gridY, gridH = gridH, gridRows = gridRows,
    gap = gap, cardW = cardW, cardH = cardH,
    buttonH = buttonH, repeatW = repeatW, repeatLabelW = repeatLabelW,
    countW = countW, stepW = stepW, starW = starW,
  }
  local signature = table.concat({
    screenWidth, screenHeight, line10, line12, pad, sidebarW,
    headerH, footerH, cardW, cardH
  }, ":")
  if state.layoutSignature ~= signature then
    state.layoutSignature = signature
    debugLog("measured layout " .. signature .. " content=" .. contentW .. "x" .. gridH)
  end
  return layout
end

function Presentation.hdCategoryName(category)
  return category.name or ""
end

function Presentation.iconText(value)
  return value or "?"
end

function Presentation.effectLines(entry, width)
  return wrapText("Effect: " .. (entry.desc or "No description available"), width, 99)
end

function Presentation.advanceDetails(entries)
  if state.inputMode ~= nil or state.sidebarFocus then return false end
  local entry = selectedEntry(entries)
  if not entry then return false end
  local L = computeLayout(Isaac.GetScreenWidth(), Isaac.GetScreenHeight())
  local lines = Presentation.effectLines(entry, L.contentW - L.pad * 2)
  if #lines <= 1 then return false end
  state.detailPage = (state.detailPage % #lines) + 1
  return true
end

function Presentation.repeatLabel()
  return state.controlMode == "controller" and "LB/RB" or "Repeat"
end

function Presentation.emptyFeaturedHint()
  if state.controlMode == "controller" then return "Press X in another category to add entries" end
  if state.controlMode == "mouse" then return "Click a star in another category to add entries" end
  return "Press F in another category to add entries"
end

function Presentation.categoryHint()
  if state.controlMode == "controller" then return "Right / A: enter items" end
  if state.controlMode == "mouse" then return "Click an item to enter" end
  return "Right / Enter: enter items"
end

function Presentation.entryHintCandidates(entry, isFavorite, effectPageCount)
  local pedestal = ConsoleUI.pedestals.supports(entry, state.pedestalEnabled)
  local mode = state.controlMode
  local actions = {}
  local function add(value)
    if value and value ~= "" then actions[#actions + 1] = value end
  end
  local favorite
  if entry.canFavorite then
    if mode == "controller" then favorite = isFavorite and "X: unfavorite" or "X: favorite"
    elseif mode == "mouse" then favorite = isFavorite and "Click star: unfavorite" or "Click star: favorite"
    else favorite = isFavorite and "F: unfavorite" or "F: favorite" end
  end
  local details
  if effectPageCount > 1 and mode ~= "controller" then
    details = mode == "mouse" and "Click details: next" or "D: details"
  end

  if entry.kind == "custom_add" then
    if mode == "controller" then add("A: add (keyboard input)")
    elseif mode == "mouse" then add("Click: add")
    else add("Enter: add") end
  elseif entry.kind == "setting_capture" then
    if mode == "controller" then add("A: set")
    elseif mode == "mouse" then add("Click: set")
    else add("Enter: set") end
  elseif entry.kind == "setting_reset" then
    if entry.settingId == "controller_rewind" then
      add(mode == "controller" and "A: clear binding" or (mode == "mouse" and "Click: clear binding" or "Enter: clear binding"))
    elseif mode == "controller" then add("A: restore default")
    elseif mode == "mouse" then add("Click: restore default")
    else add("Enter: restore default") end
  elseif entry.kind == "setting_toggle" then
    if mode == "controller" then add("A: toggle")
    elseif mode == "mouse" then add("Click: toggle")
    else add("Enter: toggle") end
  elseif entry.kind == "custom_command" then
    if mode == "controller" then add("A: run")
    elseif mode == "mouse" then add("LMB: run"); add("Click command: edit"); add("RMB: delete")
    else add("Enter: run"); add("C: edit"); add("Delete: delete") end
  elseif entry.catalogAction == "disabled" then
    add("Disabled")
  elseif entry.catalogAction == "manual" then
    if mode == "controller" then add("A: help"); add("C: parameters")
    elseif mode == "mouse" then
      if details then add(details); details = nil else add("Click card: help") end
      add("Click command: edit")
    else
      if details then add(details); details = nil else add("Enter: help") end
      add("C: parameters")
    end
  elseif mode == "controller" and removalCommand(entry) then
    add(pedestal and "A: spawn / hold: remove" or "A: give / hold: remove")
  elseif mode == "controller" then
    add(pedestal and "A: spawn" or "A: run")
  elseif mode == "mouse" and removalCommand(entry) then
    add(pedestal and "LMB: spawn" or "LMB: give"); add("RMB: remove")
  elseif mode == "mouse" then
    add(pedestal and "LMB: spawn" or "LMB: run")
  elseif removalCommand(entry) then
    add(pedestal and "Enter: spawn" or "Enter: give")
  else
    add(pedestal and "Enter: spawn" or "Enter: run")
  end
  add(details)
  add(favorite)

  local candidates = { table.concat(actions, " · ") }
  if mode == "controller" then
    local primary = entry.kind == "setting_capture" and "A: set"
      or (entry.kind == "setting_reset" and (entry.settingId == "controller_rewind" and "A: clear" or "A: restore")
      or (entry.kind == "setting_toggle" and "A: toggle"
      or (entry.catalogAction == "disabled" and "Disabled"
      or (entry.catalogAction == "manual" and "A: help"
      or (pedestal and "A: spawn" or (removalCommand(entry) and "A: give" or "A: run"))))))
    candidates[#candidates + 1] = favorite and (primary .. " · " .. favorite) or primary
    candidates[#candidates + 1] = primary
  elseif mode == "keyboard" then
    if #actions > 1 then
      candidates[#candidates + 1] = table.concat(actions, " · ", 1, #actions - 1)
    end
    local compact = {}
    if entry.catalogAction == "input_setting" then
      compact[#compact + 1] = "Enter"
    elseif entry.catalogAction == "manual" then compact[#compact + 1] = "Enter/C"
    elseif entry.catalogAction ~= "disabled" then compact[#compact + 1] = "Enter" end
    if details then compact[#compact + 1] = "D" end
    if favorite then compact[#compact + 1] = "F" end
    candidates[#candidates + 1] = table.concat(compact, "/")
  end
  if mode ~= "controller" then
    for last = #actions - 2, 1, -1 do
      candidates[#candidates + 1] = table.concat(actions, " · ", 1, last)
    end
  end
  return candidates
end

function Presentation.controllerDetailHint(effectPageCount)
  if state.controlMode == "controller" and effectPageCount > 1 then return "Y: page" end
  return nil
end

function Presentation.toastLines(toast, width)
  local primary = tostring(toast.primary or toast.message or "")
  if toast.inlineAction and toast.action and toast.action ~= "" then
    local label = primary .. ": "
    local labelW = math.min(width, safeTextWidth(font10, label))
    local actionW = math.max(1, width - labelW)
    local action = toast.actionFit == "trailing"
      and fittingInputText(toast.action, actionW) or Presentation.fittingLeadingText(toast.action, actionW)
    return { label .. action }
  end
  if toast.action and toast.action ~= "" then
    local action = toast.actionFit == "trailing"
      and fittingInputText(toast.action, width) or Presentation.fittingLeadingText(toast.action, width)
    return { Presentation.fittingLeadingText(primary, width), action }
  end
  local lines, truncated = wrapText(primary, width, 2)
  if truncated and #lines > 0 then
    lines[#lines] = Presentation.fittingLeadingText(lines[#lines] .. "...", width)
  end
  return lines
end

local function hit(mouse, x, y, width, height)
  return mouse.X >= x and mouse.X <= x + width and mouse.Y >= y and mouse.Y <= y + height
end

local function drawToast(screenWidth, screenHeight, hostRect)
  local toastFont = Presentation.typography and Presentation.typography:get("caption") or font10
  if state.queue and clamp(math.floor(tonumber(state.queue.total) or 1), 1, 99) > 1 then
    local queue = state.queue
    local total = clamp(math.floor(tonumber(queue.total) or 1), 1, 99)
    local done = clamp(math.floor(tonumber(queue.done) or 0), 0, total)
    if hostRect then
      local contentX = hostRect.x + 6
      local contentW = math.max(1, hostRect.width - 12)
      local lineH = clamp(safeLineHeight(font10, 10), 10, 16)
      local textY = hostRect.y + math.floor((hostRect.height - lineH) / 2)
      drawRect(hostRect.x, hostRect.y, hostRect.width, hostRect.height, COLORS.sidebar)
      drawRect(hostRect.x, hostRect.y, hostRect.width * (done / total), 2, COLORS.accent)
      drawText("Running " .. done .. "/" .. total, contentX, textY, "body", TEXT.main, contentW, true)
      return
    end
    local x, width = screenWidth * 0.20, screenWidth * 0.60
    local prefix = "Running " .. done .. "/" .. total .. "  "
    local contentX, contentW = x + 6, math.max(1, width - 12)
    local prefixW = math.min(contentW, safeTextWidth(font10, prefix))
    drawRect(x, screenHeight - 28, width, 20, COLORS.panel)
    drawRect(x, screenHeight - 28, width * (done / total), 2, COLORS.accent)
    drawText(prefix, contentX, screenHeight - 24, "body", TEXT.main, prefixW)
    drawText(fittingInputText(queue.command, contentW - prefixW), contentX + prefixW,
      screenHeight - 24, "body", TEXT.main, contentW - prefixW)
  elseif state.toast and state.toastFramesRemaining > 0 then
    local maxWidth = hostRect and math.max(1, hostRect.width - 12)
      or math.max(1, math.min(screenWidth - 40, 360))
    local lines = Presentation.toastLines(state.toast, math.max(1, maxWidth - 12))
    local measuredW = 0
    for _, line in ipairs(lines) do measuredW = math.max(measuredW, safeTextWidth(toastFont, line)) end
    local width = hostRect and hostRect.width
      or clamp(measuredW + 12, math.min(96, maxWidth), maxWidth)
    local contentW = math.max(1, width - 12)
    -- Some official localized fonts report generous leading rather than the
    -- visible 10px glyph height. Toast spacing is capped so that one short
    -- message cannot turn into a large empty footer-covering panel.
    local lineH = clamp(safeLineHeight(font10, 10), 10, 16)
    local height = hostRect and hostRect.height or math.max(20, #lines * lineH + 8)
    local x = hostRect and hostRect.x or (screenWidth - width) / 2
    local y = hostRect and hostRect.y or screenHeight - height - 8
    drawRect(x, y, width, height, hostRect and COLORS.sidebar or COLORS.panel)
    local textY = y + math.floor((height - #lines * lineH) / 2)
    for index, line in ipairs(lines) do
      drawText(line, x + 6, textY + (index - 1) * lineH, "caption", Presentation.toastColors[state.toast.kind or "info"], contentW, hostRect ~= nil)
    end
  end
end

-- Measured layout: every rectangle is computed from the current render size
-- and the official bitmap font metrics before anything is drawn.
local function drawMenu(entries, mouse)
  local screenWidth = Isaac.GetScreenWidth()
  local screenHeight = Isaac.GetScreenHeight()
  local L = computeLayout(screenWidth, screenHeight)
  local greedMode = isGreedMode()
  local mousePressed = Input.IsMouseBtnPressed(0)
  local rightPressed = Input.IsMouseBtnPressed(1)
  local clicked = mousePressed and not state.mouseDown
  local rightClicked = rightPressed and not state.rightMouseDown
  local mouseMoved = false
  if state.lastMouseX ~= nil and state.lastMouseY ~= nil then
    mouseMoved = math.abs(mouse.X - state.lastMouseX) + math.abs(mouse.Y - state.lastMouseY) >= 2
  end
  state.lastMouseX, state.lastMouseY = mouse.X, mouse.Y
  if mouseMoved or clicked or rightClicked then
    state.pointerActive = true
    state.controlMode = "mouse"
  end

  drawRect(0, 0, screenWidth, screenHeight, COLORS.overlay)
  drawRect(L.panelX + 3, L.panelY + 4, L.panelW, L.panelH, COLORS.shadow)
  drawRect(L.panelX, L.panelY, L.panelW, L.panelH, COLORS.panel)
  drawRect(L.panelX, L.panelY, L.sidebarW, L.panelH, COLORS.sidebar)
  drawRect(L.panelX, L.panelY, 3, L.panelH, COLORS.accent)

  local sideX = L.panelX + L.pad * 2
  local sideTextW = L.sidebarW - L.pad * 4
  local sideY = L.panelY + L.pad
  drawText("ISAAC TOOLS", sideX, sideY, "body", TEXT.accent, sideTextW)
  drawText("CONSOLE UI", sideX, sideY + L.line10 + L.pad, "body", TEXT.main, sideTextW)
  drawText("v" .. VERSION, sideX, sideY + (L.line10 + L.pad) * 2, "body", TEXT.muted, sideTextW)

  local categoryPageCount = math.max(1, math.ceil(#Catalog.categories / CATEGORIES_PER_PAGE))
  state.categoryPage = clamp(state.categoryPage, 1, categoryPageCount)
  local categoryStart = (state.categoryPage - 1) * CATEGORIES_PER_PAGE + 1
  for slot = 1, CATEGORIES_PER_PAGE do
    local index = categoryStart + slot - 1
    local category = Catalog.categories[index]
    local rowY = L.categoryTop + (slot - 1) * L.categoryRowH
    if category then
      local rowX = L.panelX + L.pad
      local rowW = L.sidebarW - L.pad * 2
      local hovered = hit(mouse, rowX, rowY, rowW, L.categoryRowH - 1)
      if index == state.categoryIndex then
        drawRect(rowX, rowY, rowW, L.categoryRowH - 1, COLORS.selected)
      elseif hovered then
        drawRect(rowX, rowY, rowW, L.categoryRowH - 1, COLORS.cardHover)
      end
      local textY = rowY + math.floor((L.categoryRowH - L.line10) / 2)
      drawText(Presentation.iconText(category.icon), rowX + L.pad, textY, "body",
        index == state.categoryIndex and TEXT.accent or TEXT.muted, L.iconW)
      drawText(Presentation.hdCategoryName(category), rowX + L.pad * 2 + L.iconW, textY, "body", TEXT.main,
        rowW - L.iconW - L.pad * 3)
      if hovered and clicked then
        setCategory(index)
        state.sidebarFocus = true
      end
    end
  end

  local navX = L.panelX + L.pad
  local navW = L.sidebarW - L.pad * 2
  drawRect(navX, L.categoryNavY, navW, L.categoryNavH, COLORS.card)
  local navTextY = L.categoryNavY + math.floor((L.categoryNavH - L.line10) / 2)
  local arrowW = math.max(L.line10, safeTextWidth(font10, "<"),
    safeTextWidth(font10, "LT"), safeTextWidth(font10, "RT")) + L.pad * 2
  local controllerPaging = state.controlMode == "controller" and state.inputMode == nil
  local categoryPaging = controllerPaging and state.sidebarFocus
  local categoryPreviousLabel = categoryPaging and "LT" or "<"
  local categoryNextLabel = categoryPaging and "RT" or ">"
  drawRect(navX, L.categoryNavY, arrowW, L.categoryNavH, COLORS.selected)
  drawRect(navX + navW - arrowW, L.categoryNavY, arrowW, L.categoryNavH, COLORS.selected)
  drawText(categoryPreviousLabel, navX, navTextY, "body", TEXT.main, arrowW, true)
  drawText(state.categoryPage .. "/" .. categoryPageCount,
    navX + arrowW, navTextY, "body", TEXT.muted, navW - arrowW * 2, true)
  drawText(categoryNextLabel, navX + navW - arrowW, navTextY, "body", TEXT.main, arrowW, true)
  if clicked and hit(mouse, navX, L.categoryNavY, arrowW, L.categoryNavH) then
    changeCategoryPage(-1)
    state.sidebarFocus = true
    entries = visibleEntries()
  elseif clicked and hit(mouse, navX + navW - arrowW, L.categoryNavY, arrowW, L.categoryNavH) then
    changeCategoryPage(1)
    state.sidebarFocus = true
    entries = visibleEntries()
  end

  local category = currentCategory()
  local titleY = L.panelY + L.pad
  local titleW = math.max(1, L.searchX - L.contentX - L.pad)
  local titleText = state.search ~= "" and "Global Search" or Presentation.hdCategoryName(category)
  local titleRole = (safeTextWidth(font12, titleText) <= titleW) and "title" or "body"
  local fittedTitle = fittingText({ titleText }, titleW)
  drawText(fittedTitle ~= "" and fittedTitle or titleText,
    L.contentX, titleY, titleRole, TEXT.main, titleW)

  drawRect(L.searchX, L.searchY, L.searchW, L.searchH,
    state.inputMode == "search" and COLORS.selected or COLORS.sidebar)
  local searchLabel
  if state.search == "" then
    searchLabel = state.inputMode == "search" and "Search: _" or "Search: name/alias/ID"
  elseif state.inputMode == "search" and state.searchSelectAll then
    searchLabel = "[" .. state.search .. "]"
  else
    searchLabel = state.search .. (state.inputMode == "search" and "_" or "")
  end
  local clearW = state.search ~= "" and (L.line10 + L.pad * 2) or 0
  searchLabel = fittingInputText(searchLabel, L.searchW - L.pad * 2 - clearW)
  drawText(searchLabel, L.searchX + L.pad, L.searchY + math.floor((L.searchH - L.line10) / 2), "body", state.inputMode == "search" and TEXT.main or TEXT.muted,
    L.searchW - L.pad * 2 - clearW)
  if clearW > 0 then
    drawText("×", L.searchX + L.searchW - clearW, L.searchY + math.floor((L.searchH - L.line10) / 2), "body", TEXT.accent, clearW, true)
  end
  drawText("×", L.closeX, L.searchY + math.floor((L.searchH - L.line10) / 2), "body", TEXT.accent, L.closeW, true)

  if clicked and clearW > 0 and hit(mouse, L.searchX + L.searchW - clearW, L.searchY, clearW, L.searchH) then
    state.search = ""
    state.inputMode = nil
    state.searchSelectAll = false
    resetSelection()
    entries = visibleEntries()
  elseif clicked and hit(mouse, L.searchX, L.searchY, L.searchW, L.searchH) then
    state.inputMode = "search"
    state.searchSelectAll = false
  end
  if clicked and hit(mouse, L.closeX, L.searchY, L.closeW, L.searchH) then
    state.mouseDown = mousePressed
    state.rightMouseDown = rightPressed
    armInputLease("mouse", 0, 0)
    setMenuOpen(false)
    return
  end

  local maxPage = math.max(1, math.ceil(#entries / ITEMS_PER_PAGE))
  state.page = clamp(state.page, 1, maxPage)
  local pageLabel = state.page .. "/" .. maxPage .. " · " .. #entries .. " items"
  local pageArrowW = arrowW
  local pageLabelW = safeTextWidth(font10, "99/99 · 999 items") + L.pad * 2
  local pageNavW = pageArrowW * 2 + pageLabelW
  local subY = L.panelY + L.titleH + L.pad * 2
  local pageNavX = L.contentX + L.contentW - pageNavW
  local pageButtonY = subY - L.pad
  local pageButtonH = L.line10 + L.pad * 2
  local entryPaging = controllerPaging and not state.sidebarFocus
  local entryPreviousLabel = entryPaging and "LT" or "<"
  local entryNextLabel = entryPaging and "RT" or ">"
  drawRect(pageNavX, pageButtonY, pageArrowW, pageButtonH, COLORS.selected)
  drawRect(pageNavX + pageArrowW + pageLabelW, pageButtonY, pageArrowW, pageButtonH, COLORS.selected)
  drawText(entryPreviousLabel, pageNavX, subY, "body", TEXT.main, pageArrowW, true)
  drawText(pageLabel, pageNavX + pageArrowW, subY, "body", TEXT.muted, pageLabelW, true)
  drawText(entryNextLabel, pageNavX + pageArrowW + pageLabelW, subY, "body", TEXT.main, pageArrowW, true)
  if clicked and hit(mouse, pageNavX, pageButtonY, pageArrowW, pageButtonH) then
    changeEntryPage(-1, entries)
  elseif clicked and hit(mouse, pageNavX + pageArrowW + pageLabelW, pageButtonY, pageArrowW, pageButtonH) then
    changeEntryPage(1, entries)
  end

  local pageStart = (state.page - 1) * ITEMS_PER_PAGE
  if #entries == 0 and category.id == "featured" then
    drawText("No favorites yet", L.contentX, L.gridY + L.cardH, "body", TEXT.main, L.contentW, true)
    drawText(Presentation.emptyFeaturedHint(), L.contentX,
      L.gridY + L.cardH + L.line10 + L.pad, "body", TEXT.muted, L.contentW, true)
  end
  for localIndex = 1, ITEMS_PER_PAGE do
    local entry = entries[pageStart + localIndex]
    local column = (localIndex - 1) % GRID_COLUMNS
    local row = math.floor((localIndex - 1) / GRID_COLUMNS)
    local x = L.contentX + column * (L.cardW + L.gap)
    local y = L.gridY + row * (L.cardH + L.gap)
    if entry then
      local hovered = state.pointerActive and hit(mouse, x, y, L.cardW, L.cardH)
      local selected = not state.sidebarFocus and localIndex == state.selection
      drawRect(x, y, L.cardW, L.cardH,
        selected and COLORS.selected or (hovered and COLORS.cardHover or COLORS.card))
      local entryDisabled = entry.catalogAction == "disabled"
      drawRect(x, y, 3, L.cardH, entryDisabled and COLORS.disabled
        or (entry.tier == "S" and COLORS.accent or COLORS.gold))
      local textY = y + math.floor((L.cardH - L.line10) / 2)
      local iconX = x + L.pad
      local removeCommand = removalCommand(entry)
      local isFavorite = entry.canFavorite and entry.objectKey
        and state.favorites[entry.objectKey] == true
      local favoriteW = entry.canFavorite and L.starW or 0
      local favoriteX = x + L.cardW - favoriteW
      local entryIconW = entry.kind == "item" and entry.objectType == "k" and L.cardIconW
        or (Presentation.itemIcons:isItem(entry) and L.itemIconW or L.iconW)
      if Presentation.itemIcons:isItem(entry) then
        if not Presentation.itemIcons:draw(entry, {x = iconX, y = y,
            w = entryIconW, h = math.max(1, L.cardH),
            maxScale = 8}) then
          drawText("!", iconX, textY, "body", TEXT.accent, entryIconW, true)
        end
      else
        drawText(Presentation.iconText(entry.icon), iconX, textY, "body",
          entryDisabled and TEXT.muted or (entry.tier == "S" and TEXT.accent or TEXT.gold), entryIconW, true)
      end
      drawText(entry.name or "", iconX + entryIconW + L.pad, textY, "body",
        entryDisabled and TEXT.muted or TEXT.main,
        math.max(1, favoriteX - (iconX + entryIconW + L.pad) - L.pad))
      if favoriteW > 0 then
        drawFavoriteStar(favoriteX, y, favoriteW, L.cardH, isFavorite)
      end
      if state.inputMode == nil and hovered then
        local previousEntry = selectedEntry(entries)
        if not previousEntry or previousEntry.customId ~= entry.customId then
          state.customDeleteConfirmationId = nil
        end
        state.selection = localIndex
        state.sidebarFocus = false
      end
      local favoriteHovered = favoriteW > 0 and hit(mouse, favoriteX, y, favoriteW, L.cardH)
      if state.inputMode == nil and hovered and clicked then
        if favoriteHovered then
          toggleFavorite(entry)
        else
          armInputLease("mouse", 0, 0)
          queueEntry(entry, state.repeatCount)
        end
      elseif state.inputMode == nil and hovered and rightClicked then
        if entry.kind == "custom_command" then
          CustomCommandUI.requestDelete(entry)
        elseif removeCommand then
          armInputLease("mouse", 1, 0)
          queueCommand(removeCommand, 1)
        else
          showToast(removalUnavailableMessage(entry, false), "warning", 120)
        end
      end
    end
  end

  drawRect(L.contentX, L.footerY, L.contentW, L.footerH, COLORS.sidebar)
  local queueTotal = state.queue
    and clamp(math.floor(tonumber(state.queue.total) or 1), 1, 99) or 0
  local visibleToast = state.toast ~= nil and state.toastFramesRemaining > 0
  local customEditorNotice = state.inputMode == "custom_command" and visibleToast
    and (state.toast.kind == "warning" or state.toast.kind == "error")
  local footerNoticeActive = (state.inputMode == nil and (queueTotal > 1 or visibleToast))
    or customEditorNotice
  local footerTextY = L.footerY + L.pad
  local repeatX = L.contentX + L.pad
  local repeatLabel = Presentation.repeatLabel()
  drawText(repeatLabel, repeatX, footerTextY, "body", TEXT.main, L.repeatLabelW)
  local minusX = repeatX + L.repeatLabelW + L.pad
  local countX = minusX + L.stepW + L.pad
  local plusX = countX + L.countW + L.pad
  drawRect(minusX, L.footerY + L.pad, L.stepW, L.buttonH, COLORS.card)
  drawText("-", minusX, footerTextY, "body", TEXT.main, L.stepW, true)
  drawText(tostring(state.repeatCount), countX, footerTextY, "body",
    state.repeatCount > 20 and TEXT.warning or TEXT.main, L.countW, true)
  drawRect(plusX, L.footerY + L.pad, L.stepW, L.buttonH, COLORS.card)
  drawText("+", plusX, footerTextY, "body", TEXT.accent, L.stepW, true)
  if state.inputMode == nil and clicked
      and hit(mouse, minusX, L.footerY + L.pad, L.stepW, L.buttonH) then changeRepeat(-1) end
  if state.inputMode == nil and clicked
      and hit(mouse, plusX, L.footerY + L.pad, L.stepW, L.buttonH) then changeRepeat(1) end

  local detailX = L.contentX + L.repeatW + L.pad * 2
  local detailW = math.max(1, L.contentX + L.contentW - detailX - L.pad)
  local fullDetailX = L.contentX + L.pad
  local fullDetailW = L.contentW - L.pad * 2
  local rowStep = L.line10
  local footerMode, footerTarget = resolveFooterContext(entries)
  if footerMode == "search" then
    drawText(fittingText(state.searchSelectAll and {
      "Selected: type to replace · Backspace/Delete: clear",
      "Type to replace · Backspace/Delete: clear",
    } or {
      "Name / alias / command / ID",
      "Name / alias / ID",
    }, fullDetailW), fullDetailX, footerTextY + rowStep, "body", TEXT.main, fullDetailW)
    local searchHint = state.controlMode == "controller"
      and fittingText({
        "Ctrl+A: select all · Enter/A: done · Esc/B: back",
        "Ctrl+A · Enter/A · Esc/B",
      }, fullDetailW)
      or fittingText({
        "Ctrl+A: select all · Enter: done · Esc: back",
        "Ctrl+A · Enter · Esc",
      }, fullDetailW)
    drawText(searchHint, fullDetailX, footerTextY + rowStep * 2, "body", TEXT.muted, fullDetailW)
  elseif footerMode == "setting_capture" then
    local calibration = state.controllerCalibration
    local status = calibration and calibration.status or "Calibration has ended"
    drawText(fittingText({ status }, fullDetailW), fullDetailX,
      footerTextY + rowStep, "body", TEXT.accent, fullDetailW)
    local hint = calibration and calibration.stage == "confirm"
      and "Enter/A: save · Esc/B: cancel"
      or (calibration and calibration.settingId == "controller_rewind"
        and "Release to save/cancel · Esc: cancel anytime · Timeout keeps old binding")
      or "Inputs are scanned only during setup · Esc/B: cancel · Timeout keeps the old setting"
    drawText(fittingText({ hint }, fullDetailW), fullDetailX,
      footerTextY + rowStep * 2, "body", TEXT.muted, fullDetailW)
  elseif footerMode == "command" then
    local commandLabel = "Cmd: "
    local commandLabelW = math.min(fullDetailW, safeTextWidth(font10, commandLabel) + L.pad)
    local commandInputW = math.max(1, fullDetailW - commandLabelW)
    local commandInput = state.commandSelectAll
      and ("[" .. state.manualCommand .. "]") or (state.manualCommand .. "_")
    local commandY = footerTextY + rowStep
    drawText(commandLabel, fullDetailX, commandY, "body", TEXT.accent, commandLabelW)
    drawText(fittingInputText(commandInput, commandInputW), fullDetailX + commandLabelW,
      commandY, "body", TEXT.accent, commandInputW)
    local awaitingUnknown = state.unknownCommandConfirmation == trim(state.manualCommand)
    local commandHint = awaitingUnknown
      and fittingText({ "Unknown/third-party command: press Enter again to run once", "Unknown: press Enter again" }, fullDetailW)
      or (state.controlMode == "controller"
        and fittingText({
          "History Up/Down · Ctrl+A · Enter/A: run · Esc/B: back · LB/RB: count",
          "History ↑↓ · Ctrl+A · Enter/A · Esc/B · LB/RB",
        }, fullDetailW)
        or fittingText({
          "Up/Down history · Ctrl+A · Enter · Esc",
          "History ↑↓ · Ctrl+A · Enter · Esc",
        }, fullDetailW))
    drawText(commandHint, fullDetailX, footerTextY + rowStep * 2, "body", awaitingUnknown and TEXT.warning or TEXT.muted, fullDetailW)
  elseif footerMode == "custom_command" then
    local editingName = state.customEditStage == "name"
    local label = editingName and "Name (optional): " or "Custom command: "
    local value = editingName and state.customDraftName or state.customDraftCommand
    local labelW = math.min(fullDetailW, safeTextWidth(font10, label) + L.pad)
    local inputW = math.max(1, fullDetailW - labelW)
    local input = state.customSelectAll and ("[" .. value .. "]") or (value .. "_")
    drawText(label, fullDetailX, footerTextY + rowStep, "body", TEXT.accent, labelW)
    drawText(fittingInputText(input, inputW), fullDetailX + labelW,
      footerTextY + rowStep, "body", TEXT.accent, inputW)
    local hint = editingName and "Name may be blank · Enter saves · Esc cancels"
      or "Up/Down history · Advanced raw passthrough · Enter continues · Esc cancels"
    drawText(fittingText({ hint }, fullDetailW), fullDetailX, footerTextY + rowStep * 2, "body", TEXT.muted, fullDetailW)
    drawText("64 KiB total storage limit; an oversized change is fully rolled back",
      fullDetailX, footerTextY + rowStep * 3, "body", TEXT.muted, fullDetailW)
  elseif footerMode == "category" then
    local categoryText = categoryFooterText(footerTarget, greedMode, fullDetailW)
    drawText(categoryText, fullDetailX, footerTextY + rowStep, "body", TEXT.main, fullDetailW)
    local categoryHint = Presentation.categoryHint()
    drawText(categoryHint, fullDetailX, footerTextY + rowStep * 2, "body", TEXT.muted, fullDetailW)
  elseif footerMode == "entry" then
    local activeEntry = footerTarget
    local detailEntryId = activeEntry.objectKey
      or (tostring(activeEntry.kind or "") .. ":" .. tostring(activeEntry.id or activeEntry.cmd or ""))
    if state.detailEntryId ~= detailEntryId then
      state.detailEntryId = detailEntryId
      state.detailPage = 1
    end
    local effectLines = Presentation.effectLines(activeEntry, fullDetailW)
    local effectPageCount = math.max(1, #effectLines)
    state.detailPage = ((state.detailPage - 1) % effectPageCount) + 1
    local indicator = (activeEntry.descSource == "EID" and "EID · " or "")
      .. "Details " .. state.detailPage .. "/" .. effectPageCount
    local indicatorW = safeTextWidth(font10, indicator) + L.pad * 2
    -- Row 0 is shared with the repeat controls, so it only carries the page
    -- indicator. The title receives the full width on row 1.
    drawText(indicator, L.contentX + L.contentW - L.pad - indicatorW,
      footerTextY, "body", effectPageCount > 1 and TEXT.accent or TEXT.muted, indicatorW, true)
    local detailTitle = activeEntry.name or activeEntry.en or ""
    if activeEntry.en and activeEntry.en ~= "" and activeEntry.en ~= detailTitle then
      detailTitle = detailTitle .. " / " .. activeEntry.en
    end
    drawText(detailTitle, fullDetailX, footerTextY + rowStep, "body", TEXT.main, fullDetailW)
    local effectLine = effectLines[state.detailPage]
    if effectLine then
      drawText(effectLine, fullDetailX, footerTextY + rowStep * 2, "body", TEXT.main, fullDetailW)
    end
    local effectHitY = footerTextY + rowStep * 2
    if effectPageCount > 1 and clicked and hit(mouse, fullDetailX, effectHitY, fullDetailW, rowStep) then
      Presentation.advanceDetails(entries)
    end
    local isFavorite = state.favorites[activeEntry.objectKey] == true
    local hintCandidates = Presentation.entryHintCandidates(
      activeEntry, isFavorite, effectPageCount)
    local isCustomAdd = activeEntry.kind == "custom_add"
    local isSetting = activeEntry.catalogAction == "input_setting"
    local commandLabel = isSetting and "Action: " or (isCustomAdd and "Action: " or "Manual command (C): ")
    local commandValue = isCustomAdd and "Press Enter/A or click the card to add"
      or (activeEntry.displayCommand or activeEntry.cmd or "")
    local commandLabelW = safeTextWidth(font10, commandLabel)
    local desiredCommandW = commandLabelW + safeTextWidth(font10, commandValue)
    local commandW = math.min(fullDetailW, desiredCommandW)
    local commandValueW = math.max(1, commandW - commandLabelW)
    local topHintW = math.max(1,
      L.contentX + L.contentW - L.pad - indicatorW - detailX - L.pad)
    local commandHintW = math.max(1, fullDetailW - commandW - L.pad)
    local detailHint = Presentation.controllerDetailHint(effectPageCount)
    local hintW = detailHint and commandHintW or topHintW
    local hint = fittingText(hintCandidates, hintW)
    local hintOnTop = not detailHint and hint ~= ""
    if not detailHint and hint == "" then
      hintW = commandHintW
      hint = fittingText(hintCandidates, hintW)
    end
    local commandY = footerTextY + rowStep * 3
    local commandHovered = not isSetting and state.pointerActive
      and hit(mouse, fullDetailX, commandY, commandW, rowStep)
    local commandColor = activeEntry.catalogAction == "disabled" and TEXT.warning
      or (commandHovered and TEXT.accent or TEXT.muted)
    drawText(commandLabel, fullDetailX, commandY, "body",
      commandColor, commandLabelW)
    drawText(fittingInputText(commandValue, commandValueW),
      fullDetailX + commandLabelW, commandY, "body", commandColor, commandValueW)
    if not isSetting and commandHovered and clicked then
      if activeEntry.kind == "custom_command" or activeEntry.kind == "custom_add" then
        CustomCommandUI.beginEdit(activeEntry.kind == "custom_command" and activeEntry or nil)
      else
        beginCommandInput(activeEntry)
      end
    end
    if detailHint then
      drawText(detailHint, detailX, footerTextY, "body", TEXT.muted, topHintW)
    end
    if hintOnTop then
      drawText(hint, detailX, footerTextY, "body", TEXT.muted, hintW)
    elseif hint ~= "" and hintW > L.pad then
      drawText(hint, fullDetailX + commandW + L.pad, footerTextY + rowStep * 3, "body", TEXT.muted, hintW)
    end
  else
    drawText("No matching entries in this view", fullDetailX, footerTextY + rowStep, "body", TEXT.warning, fullDetailW)
    drawText("Clear the search or try another term", fullDetailX, footerTextY + rowStep * 2, "body", TEXT.muted, fullDetailW)
  end

  state.mouseDown = mousePressed
  state.rightMouseDown = rightPressed
  if footerNoticeActive then
    drawToast(screenWidth, screenHeight, {
      x = L.contentX, y = L.footerY, width = L.contentW, height = L.footerH,
    })
  end
end

function Presentation.renderMenuSurface(entries)
  Presentation.syncTypography()
  local mouse = Isaac.WorldToScreen(Input.GetMousePosition(true))
  pcall(function() Game():GetHUD():SetVisible(false) end)
  if fontLoaded then
    drawMenu(entries, mouse)
  else
    local screenWidth, screenHeight = Isaac.GetScreenWidth(), Isaac.GetScreenHeight()
    drawRect(0, 0, screenWidth, screenHeight, COLORS.overlay)
    drawRect(24, 24, math.max(320, screenWidth - 48), math.max(190, screenHeight - 48), COLORS.panel)
    Isaac.RenderText("CONSOLE UI v" .. VERSION, 48, 52, 1, 1, 1, 1)
    Isaac.RenderText("FONT LOAD FAILED - MENU DISABLED", 48, 80, 1, 0.35, 0.35, 1)
    Isaac.RenderText("Runtime: " .. (IS_REPENTANCE_PLUS and "REPENTANCE+" or "REPENTANCE"), 48, 108, 1, 1, 1, 1)
    Isaac.RenderText("See log.txt for [Console UI] details.", 48, 136, 1, 1, 1, 1)
    Isaac.RenderText("Press " .. openKeyName(state.openKey) .. " or ESC to close.", 48, 164, 1, 1, 1, 1)
  end
  Presentation.drawFullscreenCursor(mouse)
end

function Presentation.traceMenu()
  -- Trace state changes without search text, custom commands or player data.
  local category = Catalog.categories[state.categoryIndex]
  local entry = state.open and selectedEntry(visibleEntries()) or nil
  local signature = table.concat({state.open and "open" or "closed",
    Game():IsPaused() and "paused" or "active", category and category.id or "none",
    state.sidebarFocus and "sidebar" or "entries", tostring(state.page), tostring(state.selection),
    entry and tostring(entry.id or "object") or "none", state.inputMode or "none",
    Presentation.typography and Presentation.typography.active and "hd" or "classic",
    tostring(ITEMS_PER_PAGE)}, "|")
  if Presentation.lastTrace ~= signature then
    Presentation.lastTrace = signature
    debugLog("menu-state " .. signature)
  end
end
-- Never reissue a command whose outcome is unknown. Count only usable
-- renders without progress, excluding time spent in the native pause menu.
function lifecycleDispatcher.checkProgress()
  local pending = state.queue or state.lifecycleRequest or state.lifecycleReceipt
  if not pending or pending.executing then return end
  pending.idleRenders = (pending.idleRenders or 0) + 1
  if pending.idleRenders < LIMITS.commandStallRenders then return end
  if state.queue then
    debugLog("command stalled: queue " .. pending.done .. "/" .. pending.total)
    if pending.done > 0 then
      pending.failed = "No progress, remaining repeats cancelled"
      finishQueue(pending)
    else
      state.queue = nil
      state.repeatCount = 1
      showToast("No game update, command cancelled", "error", 180)
    end
  elseif state.lifecycleRequest then
    debugLog("command stalled: awaiting render dispatch")
    lifecycleDispatcher.disarm()
    state.lifecycleRequest = nil
    showToast("Dispatch timed out, command cancelled", "error", 180)
  else
    debugLog("command stalled: awaiting stable updates")
    state.lifecycleReceipt = nil
    showToast("Command sent, result unconfirmed", "warning", 180)
  end
end

local function onRender()
  Presentation.deathOverlay(false)
  loadState()
  if state.toast and state.toast.expiresAtMs and Isaac.GetTime() >= state.toast.expiresAtMs then
    state.toast = nil; state.toastFramesRemaining = 0
  end
  Presentation.traceMenu()
  state.controllerCandidateSnapshot = nil
  local paused = Game():IsPaused()
  local prototypeOwned = Presentation.nativePauseOwned()
  local nativePauseOwnsScreen = paused and not prototypeOwned and state.runEndState ~= "game_over"
  local restartPressed = not nativePauseOwnsScreen and state.inputMode == nil and restartActionPressed()
  local rewindHandled = InputSettingsUI.updateRewindShortcut(not state.open and state.inputMode == nil
    and not restartPressed and state.inputLease == nil
    and not state.queue and not state.lifecycleRequest and not state.lifecycleReceipt
    and (state.runEndState == "active" or state.runEndState == "game_over")
    and (not paused or state.runEndState == "game_over")
    and not (state.lastGameFrame and Game():GetFrameCount() < state.lastGameFrame))
  if nativePauseOwnsScreen then
    state.keyboardEnterPressed = ConsoleUI.keyboard.pressed(Keyboard.KEY_ENTER)
    if state.open then
      suppressEidOverlay()
      state.nativePauseSuspended = true
      clearControllerConfirm()
    end
    return
  end
  -- R is text while an editor owns focus. Everywhere else it is a game-owned
  -- lifecycle boundary, so release all overlay state before the engine starts
  -- rebuilding players and controller assignments.
  if restartPressed then
    clearRunTransientState()
    return
  end
  if state.queue and state.queue.lastFrame and Game():GetFrameCount() < state.queue.lastFrame then
    clearRunTransientState()
    return
  end
  if prototypeOwned then processQueue(true) end
  lifecycleDispatcher.checkProgress()
  if rewindHandled and not state.open then
    drawToast(Isaac.GetScreenWidth(), Isaac.GetScreenHeight())
    return
  end
  local inputLeaseBlocked = inputLeaseActive()
  local blockResumeInput = state.nativePauseSuspended
  if blockResumeInput then
    state.keyboardEnterPressed = ConsoleUI.keyboard.pressed(Keyboard.KEY_ENTER)
    state.nativePauseSuspended = false
    state.mouseDown = Input.IsMouseBtnPressed(0)
    state.rightMouseDown = Input.IsMouseBtnPressed(1)
    local mouse = Isaac.WorldToScreen(Input.GetMousePosition(true))
    state.lastMouseX, state.lastMouseY = mouse.X, mouse.Y
    state.pointerActive = false
  end
  local inputHandled = false
  if not state.open then
    if not blockResumeInput and not inputLeaseBlocked then handleKeyboardAndController({}) end
    inputHandled = true
    if not state.open then
      drawToast(Isaac.GetScreenWidth(), Isaac.GetScreenHeight())
      return
    end
  end
  suppressEidOverlay()

  -- Building 732 runtime entries and scanning them is menu work. Deferring it
  -- keeps normal gameplay, R restarts and exits independent of the catalog.
  loadCompleteCatalog()
  Presentation.syncTypography()
  computeLayout(Isaac.GetScreenWidth(), Isaac.GetScreenHeight())
  local entries = resolveInitialMenuFocus(visibleEntries())
  if not inputHandled and not blockResumeInput then handleKeyboardAndController(entries) end
  if not state.open then
    drawToast(Isaac.GetScreenWidth(), Isaac.GetScreenHeight())
    return
  end
  entries = visibleEntries()
  -- The native Game Over paper is drawn after MC_POST_RENDER. Defer only this
  -- surface to the shader callback so the menu remains above it; input and all
  -- non-Game-Over rendering stay on the established callback path.
  if state.runEndState == "game_over" and Presentation.lateOverlayEnabled then return end
  Presentation.renderMenuSurface(entries)
  if state.runEndState == "game_over" then Presentation.deathOverlay(true) end
end

function Presentation.onLateOverlayShader(_, shaderName)
  if shaderName ~= "IsaacConsoleLateOverlay" and shaderName ~= "IsaacConsoleLateOverlayDepth" then
    return nil
  end
  if not Presentation.lateOverlayEnabled
      or state.runEndState ~= "game_over" or not state.open then return { MenuDepth = 0 } end
  -- Shader enumeration does not follow XML order. The first observed pass lets
  -- queued menu draws complete; the following pass blocks the later native UI.
  local frame = Isaac.GetFrameCount()
  if Presentation.lastLateOverlayFrame == frame then return { MenuDepth = 1 } end
  Presentation.lastLateOverlayFrame = frame
  loadCompleteCatalog()
  Presentation.renderMenuSurface(visibleEntries())
  return { MenuDepth = 0 }
end

lifecycleDispatcher.dispatch = function()
  local request = state.lifecycleRequest
  lifecycleDispatcher.disarm()
  if not request then return end
  state.lifecycleRequest = nil
  state.lifecycleReceipt = { command = request.command, stableUpdates = 0 }
  state.queue = nil
  state.inputLease = nil
  -- This one-shot callback is registered only after the request, so it is
  -- appended after existing render callbacks. ExecuteCommand must remain the
  -- final operation because rewind invalidates EntityPlayer userdata at once.
  return Isaac.ExecuteCommand(request.command)
end

local function runBoundaryPending()
  local previousFrame = state.lastGameFrame
  return previousFrame ~= nil and Game():GetFrameCount() < previousFrame
end

local function onInput(_, _, inputHook, action)
  -- When the overlay neither owns the screen nor waits for a closing input to
  -- be released, it has no input authority at all. This early return is also
  -- important while the engine is constructing players: querying physical
  -- keys from MC_INPUT_ACTION during that phase can interfere with native
  -- controller assignment and create a phantom co-op player.
  if not state.open and state.inputLease == nil then return nil end
  -- Restart is a game-owned lifecycle action. It must remain visible while the
  -- overlay or a release lease is active, otherwise a controller-controlled
  -- run can enter the next run before the engine sees its reconnect input.
  if action == CONTROLLER_ACTION_RESTART and state.inputMode == nil then return nil end
  -- R, Rewind and Rerun can reset the game clock before
  -- MC_POST_GAME_STARTED. During that callback gap the previous run's overlay
  -- state must not intercept any native controller assignment or pause input.
  if runBoundaryPending() then return nil end
  if Presentation.updatePauseAvailable and action == ButtonAction.ACTION_PAUSE then return nil end
  -- Only a game-owned pause yields input. Our native pause stops simulation,
  -- but the visible Mod still owns menu input, including co-op join aliases.
  if Game():IsPaused() and not Presentation.nativePauseOwned()
      and state.runEndState ~= "game_over" then return nil end
  if state.inputLease ~= nil then
    if inputHook == InputHook.GET_ACTION_VALUE then return 0.0 end
    return false
  end
  if not state.open then return nil end
  if inputHook == InputHook.GET_ACTION_VALUE then return 0.0 end
  return false
end

local function onGameStarted()
  Presentation.itemIcons:resetPills()
  restoreEidOverlay()
  clearRunTransientState()
  state.lastGameFrame = Game():GetFrameCount()
  state.loaded = false
  state.hudWasVisible = true
  state.controllerOpenHold = 0
  state.controllerOpenLatched = false
  state.controllerOpenIndex = nil
  state.controllerOpenSource = nil
  state.controllerOpenValue = nil
  state.controllerIndex = nil
  state.controllerCalibration = nil
  state.controllerCandidateSnapshot = nil
  clearControllerConfirm()
  clearInputLease()
  state.pointerActive = false
  state.lastMouseX = nil
  state.lastMouseY = nil
  state.controlMode = "keyboard"
  state.searchSelectAll = false
  pcall(function() Game():GetHUD():SetVisible(true) end)
  loadState()
  registerMcmSettings()
  if state.startupHintEnabled ~= false and not state.startupHintShown then
    state.startupHintShown = true
    showToast("Console UI loaded", "success", 90,
      openKeyName(state.openKey) .. " / hold L3 to open")
    state.toast.inlineAction = true
  end
end

local function onGameEnd(_, isGameOver)
  local previousControllerIndex = state.controllerIndex
  restoreEidOverlay()
  clearRunTransientState()
  state.lifecycleReceipt = nil
  state.runEndState = isGameOver and "game_over" or "ending"
  -- Preserve the last known owner for L3 while still allowing the normal
  -- player-based controller discovery path to reacquire another valid index.
  state.controllerIndex = previousControllerIndex
  pcall(function() Game():GetHUD():SetVisible(true) end)
end

local function onGameExit()
  setMenuOpen(false)
  clearRunTransientState()
  state.lifecycleReceipt = nil
  state.lastGameFrame = nil
  state.controllerOpenHold = 0
  state.controllerOpenLatched = false
  state.controllerOpenIndex = nil
  state.controllerOpenSource = nil
  state.controllerOpenValue = nil
  state.controllerIndex = nil
  state.controllerCalibration = nil
  state.controllerCandidateSnapshot = nil
  clearControllerConfirm()
  clearInputLease()
  state.pointerActive = false
  state.lastMouseX = nil
  state.lastMouseY = nil
  state.controlMode = "keyboard"
end

if Presentation.updatePauseAvailable then
  -- Use the REPENTOGON update cancellation contract; native pause keeps its resume input.
  ConsoleUI:AddCallback(ModCallbacks.MC_PRE_UPDATE, function()
    if state.open and state.runEndState ~= "game_over" then return true end
  end)
end

ConsoleUI:AddCallback(ModCallbacks.MC_POST_RENDER, onRender)
ConsoleUI:AddCallback(ModCallbacks.MC_GET_SHADER_PARAMS, Presentation.onLateOverlayShader)
ConsoleUI:AddCallback(ModCallbacks.MC_POST_UPDATE, onUpdate)
ConsoleUI:AddCallback(ModCallbacks.MC_INPUT_ACTION, onInput)
ConsoleUI:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, onGameStarted)
ConsoleUI:AddCallback(ModCallbacks.MC_POST_GAME_END, onGameEnd)
ConsoleUI:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, onGameExit)

registerMcmSettings()

if fontLoaded then
  print("[Console UI] v" .. VERSION .. " loaded; font=" .. fontKind .. "; root=" .. fontRoot)
else
  print("[Console UI] v" .. VERSION .. " loaded; UTF8 font=failed; " .. tostring(fontLoadError))
end
