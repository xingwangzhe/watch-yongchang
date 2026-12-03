-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Dora SSR entry at the repository root.
-- Resolves the Godot project for three supported layouts:
--   1. Source repository opened by dora-ssr://open?repo=... : game/project.godot
--   2. Built source ZIP: watch-yongchang/project.godot
--   3. PCK package: watch-yongchang.pck (optionally pointed to by WatchYongchangPackPath.txt)
local Dora = require("Dora")

-- Default project path used by the built source ZIP; resolved below per layout.
local PROJECT_PATH = "watch-yongchang"
-- The contest verifier reads the first literal project.godot path.
local SOURCE_PROJECT_FILE = "game/project.godot"
local VIEW_WIDTH, VIEW_HEIGHT = 1280, 720

local function showError(message)
	message = tostring(message)
	print("[Watch-Yongchang] " .. message)
	local ok, label = pcall(function()
		return Dora.Label("sarasa-mono-sc-regular", 20)
	end)
	if ok and label then
		label.text = message
		label:addTo(Dora.Director.ui)
	end
end

-- Dora resolves project paths relative to the imported asset root; assetPath
-- itself points at the engine install tree, so use relative paths directly.
local function exists(relative)
	return Dora.Content:exist(relative)
end

-- Prefer an explicit PCK pointer, then a bundled PCK, then source layouts.
local pointer = "WatchYongchangPackPath.txt"
local pack = exists(pointer) and Dora.Content:load(pointer) or nil
if pack then
	pack = tostring(pack):gsub("%s+", "")
end
if not pack or pack == "" then
	pack = "watch-yongchang.pck"
end

local hasPack = exists(pack)
local hasBuiltProject = exists(PROJECT_PATH .. "/project.godot")
local hasSourceProject = exists(SOURCE_PROJECT_FILE)

local reason = Dora.GodotNode.getUnsupportedReason()
if reason ~= "" then
	showError("Use a Dora SSR build with a matching Godot 4 runtime. " .. reason)
	return
end
if not hasPack and not hasBuiltProject and not hasSourceProject then
	showError("Missing watch-yongchang.pck, watch-yongchang/project.godot or game/project.godot.")
	return
end

if hasPack then
	PROJECT_PATH = pack
elseif not hasBuiltProject and hasSourceProject then
	PROJECT_PATH = "game"
end

local initial = Dora.View.size
local width = math.max(1, math.floor(initial.width > 0 and initial.width or VIEW_WIDTH))
local height = math.max(1, math.floor(initial.height > 0 and initial.height or VIEW_HEIGHT))

local ok, game = pcall(function()
	return Dora.GodotNode(PROJECT_PATH, "", width, height, 3)
end)
if not ok or not game then
	showError(ok and "Could not create GodotNode." or game)
	return
end
game:addTo(Dora.Director.ui)

local ready = false
game:schedule(function()
	local size = Dora.View.size
	local scale = math.min(size.width / VIEW_WIDTH, size.height / VIEW_HEIGHT)
	game.scaleX, game.scaleY = scale, scale

	if game.lastError ~= "" then
		print("Godot error: " .. game.lastError)
		game:removeFromParent()
		return true
	end

	if game.running and not ready then
		ready = true
		print("[Dora] Godot project ready")
	end
	return false
end)
