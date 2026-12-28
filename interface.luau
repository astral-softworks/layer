local function FirstTableKey(values)
	for key in values do
		return key
	end
	return nil
end

local UIEnvironment = shared or _G
if type(getgenv) == "function" then
	local ok, environment = pcall(getgenv)
	if ok and type(environment) == "table" then
		UIEnvironment = environment
	end
end

local previousUI = rawget(UIEnvironment, "__layer_active_ui") or rawget(UIEnvironment, "layer.app")
if type(previousUI) == "table" and type(previousUI.Destroy) == "function" then
	local ok, err = pcall(previousUI.Destroy, previousUI)
	if not ok then
		error("layer.app | failed to unload the previous UI: " .. tostring(err))
	end
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")
local HttpService = game:GetService("HttpService")
local ContextActionService = game:GetService("ContextActionService")
local CoreGui = game:GetService("CoreGui")
local MarketplaceService = game:GetService("MarketplaceService")
local TeleportService = game:GetService("TeleportService")

local CHARS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
local CHARS_LENGTH = #CHARS
local function RandomName(len)
	len = len or 12
	local t = {}
	for i = 1, len do
		local idx = math.random(1, CHARS_LENGTH)
		t[i] = string.sub(CHARS, idx, idx)
	end
	return table.concat(t)
end
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local function GetPlayerGui()
	local player = Players.LocalPlayer
	if not player then
		Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		player = Players.LocalPlayer
	end
	if not player then
		return nil
	end
	return player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
end

local function ParentGui(gui)
	local ok = pcall(function()
		if gethui then
			gui.Parent = gethui()
		elseif syn and syn.protect_gui then
			syn.protect_gui(gui)
			gui.Parent = CoreGui
		else
			gui.Parent = CoreGui
		end
	end)
	if ok and gui.Parent then
		return
	end
	local playerGui = GetPlayerGui()
	if playerGui then
		gui.Parent = playerGui
	else
		gui.Parent = CoreGui
	end
end

local Theme = {
	Window = Color3.fromRGB(26, 26, 28),
	WindowAlpha = 0.012,
	WindowBorder = Color3.fromRGB(52, 52, 56),
	TopBar = Color3.fromRGB(31, 31, 34),
	Section = Color3.fromRGB(29, 29, 32),
	SectionBorder = Color3.fromRGB(46, 46, 50),
	Group = Color3.fromRGB(34, 34, 37),
	GroupBorder = Color3.fromRGB(54, 54, 58),
	Field = Color3.fromRGB(40, 40, 44),
	FieldHover = Color3.fromRGB(48, 48, 52),
	Border = Color3.fromRGB(60, 60, 65),
	BorderSoft = Color3.fromRGB(45, 45, 49),
	PopupBg = Color3.fromRGB(38, 38, 42),
	PopupBorder = Color3.fromRGB(62, 62, 67),
	Track = Color3.fromRGB(58, 58, 62),
	Text = Color3.fromRGB(174, 174, 178),
	TextDim = Color3.fromRGB(108, 108, 113),
	TextBright = Color3.fromRGB(228, 228, 232),
	TextMarked = Color3.fromRGB(198, 198, 122),
	TextCode = Color3.fromRGB(96, 200, 96),
	Danger = Color3.fromRGB(226, 102, 102),
	Accent = Color3.fromRGB(232, 161, 168),
	Highlight = Color3.fromRGB(232, 161, 168),
	AccentSoft = Color3.fromRGB(240, 186, 191),
	AccentDim = Color3.fromRGB(146, 98, 103),
	Font = Enum.Font.BuilderSans,
	FontMedium = Enum.Font.BuilderSansMedium,
	FontBold = Enum.Font.BuilderSansBold,
	TextSize = 16,
	Radius = 7,
	GearIcon = "rbxassetid://128863007232463",
}

local AccentHexColor
local AccentHexValue
local function AccentHex()
	local accent = Theme.Accent
	if AccentHexColor == accent and AccentHexValue then
		return AccentHexValue
	end
	AccentHexColor = accent
	AccentHexValue = string.format(
		"#%02X%02X%02X",
		math.floor(accent.R * 255 + 0.5),
		math.floor(accent.G * 255 + 0.5),
		math.floor(accent.B * 255 + 0.5)
	)
	return AccentHexValue
end

local MAX_DISPLAY_ORDER = 2147483647

local EASE = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local EASE_FAST = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local SetVisual, GetVisualValue

local Painted = {}
local PaintedCount = 0
local ThemeAlpha = {}
local ALPHA_PROPS = {
	BackgroundColor3 = "BackgroundTransparency",
	ImageColor3 = "ImageTransparency",
	TextColor3 = "TextTransparency",
	Color = "Transparency",
}
local ThemeIndex = {}
local THEME_ORDER = {
	"Window",
	"WindowBorder",
	"TopBar",
	"Section",
	"SectionBorder",
	"Group",
	"GroupBorder",
	"Field",
	"FieldHover",
	"Border",
	"BorderSoft",
	"PopupBg",
	"PopupBorder",
	"Track",
	"Text",
	"TextDim",
	"TextBright",
	"TextMarked",
	"TextCode",
	"Danger",
	"Accent",
	"Highlight",
	"AccentSoft",
	"AccentDim",
}

local function IndexTheme()
	table.clear(ThemeIndex)
	for _, key in THEME_ORDER do
		local value = Theme[key]
		if typeof(value) == "Color3" and ThemeIndex[tostring(value)] == nil then
			ThemeIndex[tostring(value)] = key
		end
	end
end
IndexTheme()

local function TagInstance(inst, props)
	local entry = Painted[inst]
	if not entry then
		entry = {}
		Painted[inst] = entry
		PaintedCount = PaintedCount + 1
		inst.Destroying:Once(function()
			if Painted[inst] then
				Painted[inst] = nil
				PaintedCount = PaintedCount - 1
			end
		end)
	end
	for property, key in props do
		if key == false then
			entry[property] = nil
		else
			entry[property] = key
			local color = Theme[key]
			if color ~= nil then
				pcall(function()
					if inst[property] ~= color then
						inst[property] = color
					end
				end)
			end
		end
	end
	return inst
end

local Library = {}
Library.Theme = Theme
Library.Flags = {}
Library.Windows = {}
Library.Connections = {}
Library.Open = true

Library.Animations = {
	Enabled = true,
	Window = 0.26,
	Popup = 0.26,
	Tab = 0.32,
	Modal = 0.24,
	Section = 0.34,
	Tooltip = 0.18,
}
Library.ToggleKey = Enum.KeyCode.End
Library.ToggleInput = nil
Library.ToggleKeyListeners = {}
Library.Binding = false
Library.Registry = {}
Library.Defaults = {}
Library.NotificationsEnabled = true
Library.NotificationLimit = nil
Library.Dirty = false
Library.DefaultTheme = "neural"
Library.UnloadCallbacks = {}
Library.BaseUrl = "https://raw.githubusercontent.com/astral-softworks/layer/main/"
Library.AddonPaths = {
	Icons = "addons/Icons.luau",
	SaveManager = "addons/SaveManager.luau",
	InterfaceManager = "addons/InterfaceManager.luau",
	ThemeManager = "addons/ThemeManager.luau",
}
Library.Addons = {}
Library.Painted = Painted
Library.PaintedCount = function()
	return PaintedCount
end

Library.SectionTitleStyle = "inline"
Library.RepaintHooks = {}
Library.RepaintHookOwners = setmetatable({}, { __mode = "k" })

function Library:SafeCallback(label, callback, ...)
	if not callback then
		return
	end
	local packed = table.pack(...)
	task.spawn(function()
		local ok, err = pcall(callback, table.unpack(packed, 1, packed.n))
		if ok then
			return
		end
		local message = tostring(err)
		local _, cut = string.find(message, ":%d+: ")
		if cut then
			message = string.sub(message, cut + 1)
		end
		warn("layer.app | callback error in '" .. tostring(label) .. "': " .. tostring(err))
		self:Error("callback error", tostring(label) .. " - " .. message, 7)
	end)
end

function Library:OnRepaint(callback, owner)
	table.insert(self.RepaintHooks, callback)
	if typeof(owner) == "Instance" then
		self.RepaintHookOwners[callback] = owner
		owner.Destroying:Connect(function()
			for i = #self.RepaintHooks, 1, -1 do
				if self.RepaintHooks[i] == callback then
					table.remove(self.RepaintHooks, i)
					break
				end
			end
			self.RepaintHookOwners[callback] = nil
		end)
	end
	return callback
end
Library.ThemeAlpha = ThemeAlpha
Library.Version = "2026.10.08-keybind-mode-dirty.125"

local LAYER_WORKSPACE = "layer.app"
if type(makefolder) == "function" then
	pcall(makefolder, LAYER_WORKSPACE)
end

local function LayerWorkspacePath(name)
	return LAYER_WORKSPACE .. "/" .. name
end

if type(isfile) == "function" and type(writefile) == "function" then
	task.defer(function()
		pcall(function()
			local path = LayerWorkspacePath("ProggyClean.ttf")
			if isfile(path) then
				return
			end
			-- ProggyClean by Tristan Grimmer (MIT).
			local bytes = game:HttpGet(
				"https://raw.githubusercontent.com/ocornut/imgui/6ded5230d043aa32c755e65c910c2af5002fb9f9/misc/fonts/ProggyClean.ttf"
			)
			if type(bytes) == "string" and #bytes == 41208 and bytes:sub(1, 4) == "\0\1\0\0" and not isfile(path) then
				writefile(path, bytes)
			end
		end)
	end)
end

local function ReadLegacyFont(name)
	if type(readfile) == "function" then
		local ok, bytes = pcall(readfile, name)
		if ok and type(bytes) == "string" and #bytes > 0 then
			return bytes
		end
	end
end

local function InflateFontEntry(bytes, expectedSize)
	local source = buffer.fromstring(bytes)
	local output = buffer.create(expectedSize)
	local bitOffset, written = 0, 0

	local function readBits(count)
		local value = buffer.readbits(source, bitOffset, count)
		bitOffset += count
		return value
	end

	local function huffman(lengths)
		local counts, nextCodes, codes = {}, {}, {}
		for _, length in lengths do
			if length > 0 then
				counts[length] = (counts[length] or 0) + 1
			end
		end
		local code = 0
		for length = 1, 15 do
			code = (code + (counts[length - 1] or 0)) * 2
			nextCodes[length] = code
		end
		for index, length in lengths do
			if length > 0 then
				local nextCode = nextCodes[length]
				assert(nextCode < 2 ^ length, "invalid font ZIP code")
				codes[2 ^ length + nextCode] = index - 1
				nextCodes[length] += 1
			end
		end
		return function()
			local key = 1
			for _ = 1, 15 do
				key = key * 2 + readBits(1)
				if codes[key] ~= nil then
					return codes[key]
				end
			end
			error("invalid font ZIP symbol")
		end
	end

	local function writeByte(value)
		buffer.writeu8(output, written, value)
		written += 1
	end

	local lengthBase = {
		3,
		4,
		5,
		6,
		7,
		8,
		9,
		10,
		11,
		13,
		15,
		17,
		19,
		23,
		27,
		31,
		35,
		43,
		51,
		59,
		67,
		83,
		99,
		115,
		131,
		163,
		195,
		227,
		258,
	}
	local codeOrder = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }
	local final
	repeat
		final = readBits(1) == 1
		local kind = readBits(2)
		if kind == 0 then
			bitOffset = math.ceil(bitOffset / 8) * 8
			local length = readBits(16)
			assert(length + readBits(16) == 65535, "invalid font ZIP block size")
			for _ = 1, length do
				writeByte(readBits(8))
			end
		else
			local literalLengths, distanceLengths = {}, {}
			if kind == 1 then
				for symbol = 0, 287 do
					literalLengths[symbol + 1] = symbol < 144 and 8 or (symbol < 256 and 9 or (symbol < 280 and 7 or 8))
				end
				distanceLengths = table.create(32, 5)
			else
				assert(kind == 2, "invalid font ZIP block type")
				local literalCount, distanceCount, codeCount = readBits(5) + 257, readBits(5) + 1, readBits(4) + 4
				local codeLengths = table.create(19, 0)
				for index = 1, codeCount do
					codeLengths[codeOrder[index] + 1] = readBits(3)
				end
				local readLength = huffman(codeLengths)
				local lengths = {}
				local total = literalCount + distanceCount
				while #lengths < total do
					local value = readLength()
					if value <= 15 then
						table.insert(lengths, value)
					else
						local repeated = value == 16 and lengths[#lengths] or 0
						assert(value ~= 16 or #lengths > 0, "invalid font ZIP repeat")
						local count = value == 16 and readBits(2) + 3
							or (value == 17 and readBits(3) + 3 or readBits(7) + 11)
						assert(#lengths + count <= total, "invalid font ZIP code count")
						for _ = 1, count do
							table.insert(lengths, repeated)
						end
					end
				end
				table.move(lengths, 1, literalCount, 1, literalLengths)
				table.move(lengths, literalCount + 1, total, 1, distanceLengths)
			end

			local readLiteral, readDistance = huffman(literalLengths), huffman(distanceLengths)
			while true do
				local symbol = readLiteral()
				if symbol < 256 then
					writeByte(symbol)
				elseif symbol == 256 then
					break
				else
					local length = assert(lengthBase[symbol - 256], "invalid font ZIP length")
					if symbol >= 265 and symbol <= 284 then
						length += readBits(math.floor((symbol - 261) / 4))
					end
					local code = readDistance()
					assert(code < 30, "invalid font ZIP distance")
					local distance = code + 1
					if code >= 4 then
						local extra = math.floor(code / 2) - 1
						distance = (2 + code % 2) * 2 ^ extra + 1 + readBits(extra)
					end
					for _ = 1, length do
						writeByte(buffer.readu8(output, written - distance))
					end
				end
			end
		end
	until final
	assert(written == expectedSize, "unexpected font ZIP output size")
	return buffer.tostring(output)
end

local function ExtractFontArchive(zip, wanted, archiveLimit, entryLimit)
	assert(type(zip) == "string" and #zip >= 22 and #zip <= archiveLimit, "invalid font ZIP")
	local archive = buffer.fromstring(zip)
	for footer = #zip - 22, math.max(0, #zip - 65557), -1 do
		if
			buffer.readu32(archive, footer) == 0x06054b50
			and footer + 22 + buffer.readu16(archive, footer + 20) == #zip
		then
			local entry = buffer.readu32(archive, footer + 16)
			local files = {}
			for _ = 1, buffer.readu16(archive, footer + 10) do
				assert(
					entry + 46 <= footer and buffer.readu32(archive, entry) == 0x02014b50,
					"invalid font ZIP directory"
				)
				local nameSize = buffer.readu16(archive, entry + 28)
				local nextEntry = entry
					+ 46
					+ nameSize
					+ buffer.readu16(archive, entry + 30)
					+ buffer.readu16(archive, entry + 32)
				assert(nextEntry <= footer, "invalid font ZIP name")
				local name = buffer.readstring(archive, entry + 46, nameSize):match("[^/]+$")
				name = name and string.lower(name)
				if name and wanted[name] then
					local localEntry = buffer.readu32(archive, entry + 42)
					assert(
						localEntry + 30 <= entry and buffer.readu32(archive, localEntry) == 0x04034b50,
						"invalid font ZIP entry"
					)
					local offset = localEntry
						+ 30
						+ buffer.readu16(archive, localEntry + 26)
						+ buffer.readu16(archive, localEntry + 28)
					local packedSize = buffer.readu32(archive, entry + 20)
					local size = buffer.readu32(archive, entry + 24)
					assert(size >= 12 and size <= entryLimit and offset + packedSize <= entry, "invalid font ZIP size")
					local method = buffer.readu16(archive, entry + 10)
					assert(method == 0 or method == 8, "unsupported font ZIP compression")
					local packed = buffer.readstring(archive, offset, packedSize)
					local font = method == 8 and InflateFontEntry(packed, size) or packed
					assert(#font == size, "invalid extracted font size")
					files[name] = font
				end
				entry = nextEntry
			end
			return files
		end
	end
	error("missing font ZIP directory")
end

Library.FontRegularFace = Font.fromEnum(Theme.Font)
Library.FontMediumFace = Font.fromEnum(Theme.FontMedium)
Library.FontBoldFace = Font.fromEnum(Theme.FontBold)
Library.FontFace = Library.FontRegularFace

do
	const asset = getcustomasset or getsynasset
	if asset and type(isfile) == "function" and type(writefile) == "function" then
		const ok, err = pcall(function()
			const faces = {}
			for _, font in { { "Regular", 400, 108856 }, { "Medium", 500, 109012 } } do
				const name = "GoogleSansFlex-" .. font[1] .. ".ttf"
				const file = LayerWorkspacePath(name)
				if not isfile(file) then
					const bytes = game:HttpGet(Library.BaseUrl .. "fonts/" .. name)
					assert(#bytes == font[3] and bytes:sub(1, 4) == "\0\1\0\0", "invalid " .. name)
					writefile(file, bytes)
				end
				table.insert(faces, { name = font[1], weight = font[2], style = "normal", assetId = asset(file) })
			end
			const family = LayerWorkspacePath("GoogleSansFlex.font")
			writefile(family, HttpService:JSONEncode({ name = "Google Sans Flex", faces = faces }))
			const id = asset(family)
			Library.FontRegularFace = Font.new(id, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
			Library.FontMediumFace = Font.new(id, Enum.FontWeight.Medium, Enum.FontStyle.Normal)
			Library.FontBoldFace = Library.FontMediumFace
			Library.FontFace = Library.FontRegularFace
		end)
		if not ok then
			warn("layer.app | failed to load Google Sans Flex: " .. tostring(err))
		end
	end
end

function Library:LoadAddon(name)
	if self.Addons[name] ~= nil then
		return self.Addons[name]
	end

	local module
	local ok, found = pcall(function()
		local root = script and script.Parent
		local folder = root and (root:FindFirstChild("addons") or root:FindFirstChild("Addons"))
		local file = folder and folder:FindFirstChild(name)
		return file and require(file) or nil
	end)
	if ok then
		module = found
	end

	if module == nil then
		local path = self.AddonPaths[name]
		if not path then
			warn("layer.app | unknown addon '" .. tostring(name) .. "'")
			return nil
		end
		local fetched, source = pcall(function()
			local url = self.BaseUrl .. path
			if name == "ThemeManager" then
			url ..= "?revision=theme-fade-save"
		elseif name == "Icons" then
				url ..= "?revision=keybind-command-line"
			elseif name == "SaveManager" then
				url ..= "?revision=autoload-option-label"
			end
			return game:HttpGet(url, name == "Icons" or name == "SaveManager")
		end)
		if fetched and type(source) == "string" and #source > 0 then
			local built, chunk = pcall(loadstring, source)
			if built and type(chunk) == "function" then
				local ran, value = pcall(chunk)
				if ran then
					module = value
				end
			end
		end
	end

	if module == nil then
		warn("layer.app | addon '" .. tostring(name) .. "' unavailable")
		return nil
	end
	if type(module) == "function" then
		module = module(self)
	end
	self.Addons[name] = module
	return module
end

function Library:SetColor(key, color, alpha, deferRepaint)
	if typeof(color) ~= "Color3" or Theme[key] == nil then
		return false
	end
	self:finish_theme_fade()
	Theme[key] = color
	if alpha ~= nil then
		ThemeAlpha[key] = math.clamp(alpha, 0, 1)
	end
	if not deferRepaint then
		self:Repaint()
	end
	return true
end

local function theme_colors()
	const colors = {}
	for key, value in Theme do
		if typeof(value) == "Color3" then
			colors[key] = value
		end
	end
	return colors
end

local function set_theme_colors(colors)
	for key, color in colors do
		Theme[key] = color
	end
end

-- Jumps to the end of a running fade, so nothing reads or saves a half-mixed color.
function Library:finish_theme_fade()
	const fade = self.theme_fade
	if not fade then
		return
	end
	self.theme_fade = nil
	fade.connection:Disconnect()
	set_theme_colors(fade.goal)
	self:Repaint()
end

-- Runs a theme change, then walks every color over from the old one to the new one.
-- A fade repaints every frame, so it only touches what is on screen and changes color.
-- The full repaint at the end catches everything else.
function Library:fade_painter(from, goal)
	const seen = {}
	const function on_screen(object)
		if object == nil then
			return false
		end
		local shown = seen[object]
		if shown == nil then
			if object:IsA("ScreenGui") then
				shown = object.Enabled
			else
				shown = not (object:IsA("GuiObject") and not object.Visible) and on_screen(object.Parent)
			end
			seen[object] = shown
		end
		return shown
	end
	const targets, properties, keys, hooks = {}, {}, {}, {}
	for instance, entry in Painted do
		for property, key in entry do
			if goal[key] ~= from[key] and on_screen(instance) then
				const index = #targets + 1
				targets[index], properties[index], keys[index] = instance, property, key
			end
		end
	end
	for _, callback in self.RepaintHooks do
		const owner = self.RepaintHookOwners[callback]
		-- A hook may paint beside its owner, so a hidden owner alone does not rule it out.
		if owner == nil or on_screen(owner.Parent) then
			hooks[#hooks + 1] = callback
		end
	end
	const function paint_target(index)
		targets[index][properties[index]] = Theme[keys[index]]
	end
	return function()
		self._ThemePaintRevision = (self._ThemePaintRevision or 0) + 1
		IndexTheme()
		for index = 1, #targets do
			pcall(paint_target, index)
		end
		for index = #hooks, 1, -1 do
			pcall(hooks[index])
		end
	end
end

function Library:fade_theme(change)
	self:finish_theme_fade()
	const from = theme_colors()
	change()
	if self.Animations.Enabled == false or game:GetService("GuiService").ReducedMotionEnabled then
		return
	end
	const fade = { goal = theme_colors() }
	local elapsed = 0
	local paint
	self.theme_fade = fade
	fade.connection = game:GetService("RunService").PreRender:Connect(function(dt)
		elapsed += dt
		const t = math.min(elapsed / 0.35, 1)
		if t >= 1 then
			self:finish_theme_fade()
			return
		end
		const eased = t * t * (3 - 2 * t)
		for key, color in fade.goal do
			Theme[key] = from[key]:Lerp(color, eased)
		end
		paint()
	end)
	set_theme_colors(from)
	self:Repaint()
	paint = self:fade_painter(from, fade.goal)
end

function Library:Tag(instance, props)
	if typeof(instance) ~= "Instance" then
		return instance
	end
	return TagInstance(instance, props)
end

function Library:Untag(instance)
	if Painted[instance] then
		Painted[instance] = nil
		PaintedCount = PaintedCount - 1
	end
end

function Library:Repaint()
	self._ThemePaintRevision = (self._ThemePaintRevision or 0) + 1
	IndexTheme()

	local dead = {}
	for instance, entry in Painted do
		local ok = pcall(function()
			if not instance.Parent and not instance:IsA("ScreenGui") then
				table.insert(dead, instance)
				return
			end
			for property, key in entry do
				local color = Theme[key]
				if color ~= nil then
					instance[property] = color
					local alpha = tonumber(ThemeAlpha[key])
					local transparency = ALPHA_PROPS[property]
					if
						alpha
						and alpha < 1
						and alpha > 0
						and transparency
						and GetVisualValue(instance, transparency) < 1
					then
						SetVisual(instance, transparency, 1 - alpha)
					end
				end
			end
		end)
		if not ok then
			table.insert(dead, instance)
		end
	end

	for _, instance in dead do
		Painted[instance] = nil
		PaintedCount = PaintedCount - 1
	end

	self:RefreshHotkeys()
	for i = #self.RepaintHooks, 1, -1 do
		local callback = self.RepaintHooks[i]
		local owner = self.RepaintHookOwners[callback]
		local alive = owner == nil or owner.Parent ~= nil
		local ok = alive and pcall(callback)
		if not ok then
			table.remove(self.RepaintHooks, i)
			self.RepaintHookOwners[callback] = nil
		end
	end
end

function Library:Register(flag, entry)
	if self.Registry[flag] then
		warn("layer.app | duplicate flag '" .. tostring(flag) .. "', the previous element will no longer be saved")
	end
	self.Registry[flag] = entry
	self.Defaults[flag] = entry.Get()
end

local function CloneConfigValue(value, seen)
	if type(value) ~= "table" then
		return value
	end

	seen = seen or {}
	if seen[value] then
		return seen[value]
	end

	local copy = {}
	seen[value] = copy
	for key, child in value do
		copy[CloneConfigValue(key, seen)] = CloneConfigValue(child, seen)
	end
	return copy
end

local function ConfigValuesEqual(a, b, seen)
	if a == b then
		return true
	end
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return false
	end

	seen = seen or {}
	seen[a] = seen[a] or {}
	if seen[a][b] then
		return true
	end
	seen[a][b] = true

	for key, value in a do
		if not ConfigValuesEqual(value, b[key], seen) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Library:SetDirtyState(state)
	state = state == true
	if self.Dirty == state then
		return state
	end

	self.Dirty = state
	if self.OnDirty then
		task.spawn(self.OnDirty, state)
	end
	return state
end

function Library:CaptureDirtyBaseline()
	self.DirtyBaseline = CloneConfigValue(self:GetConfig())
	return self.DirtyBaseline
end

function Library:RefreshDirty()
	if self.LoadingConfig then
		return self.Dirty
	end

	if not self.DirtyBaseline then
		return self.Dirty
	end

	local current = self:GetConfig()
	return self:SetDirtyState(not ConfigValuesEqual(current, self.DirtyBaseline))
end

function Library:MarkDirty(flag)
	if self.LoadingConfig then
		return
	end
	if flag and self.DirtyIgnore and self.DirtyIgnore[flag] then
		return
	end

	self:SetDirtyState(true)

	if not self.DirtyBaseline then
		return true
	end

	self.DirtyRefreshDeadline = os.clock() + 0.14
	if self.DirtyRefreshWorker then
		return true
	end

	self.DirtyRefreshWorker = true
	task.spawn(function()
		while self.DirtyRefreshDeadline do
			local remaining = self.DirtyRefreshDeadline - os.clock()
			if remaining <= 0 then
				break
			end
			task.wait(remaining)
		end

		self.DirtyRefreshDeadline = nil
		self.DirtyRefreshWorker = false

		if not self.Destroyed and self.DirtyBaseline and not self.LoadingConfig then
			self:RefreshDirty()
		end
	end)

	return true
end

function Library:ClearDirty()
	self:CaptureDirtyBaseline()
	return self:SetDirtyState(false)
end

function Library:GetConfig(ignore)
	local data = {}
	for flag, entry in self.Registry do
		local reserved = type(flag) == "string" and string.sub(flag, 1, #"__layer_") == "__layer_"
		if reserved or not (ignore and ignore[flag]) then
			local ok, value = pcall(entry.Get)
			if ok then
				data[flag] = value
			end
		end
	end
	return data
end

function Library:LoadConfig(data, ignore)
	data = data or {}
	self.LoadingConfig = true

	for flag, value in data do
		if flag ~= "__layer_theme" then
			local entry = self.Registry[flag]
			local reserved = type(flag) == "string" and string.sub(flag, 1, #"__layer_") == "__layer_"
			if entry and (reserved or not (ignore and ignore[flag])) then
				pcall(entry.Set, value)
			end
		end
	end

	local themeValue = data.__layer_theme
	local themeEntry = self.Registry.__layer_theme
	if themeEntry and themeValue ~= nil then
		pcall(themeEntry.Set, themeValue)
	end

	self.LoadingConfig = false
	self:RefreshHotkeys()
	self:ClearDirty()
end

function Library:CaptureDefaults()
	for flag, entry in self.Registry do
		local ok, value = pcall(entry.Get)
		if ok then
			if flag ~= "__layer_theme" or self.Defaults[flag] == nil then
				self.Defaults[flag] = value
			end
		end
	end
end

function Library:ResetDefaults(ignore)
	self:LoadConfig(self.Defaults, ignore)
end

local TrackAdds = 0
local function Track(conn)
	if not conn then
		return conn
	end
	table.insert(Library.Connections, conn)
	TrackAdds = TrackAdds + 1

	if TrackAdds == 128 then
		-- Compact once after a batch of controls has registered its listeners.
		task.defer(function()
			TrackAdds = 0
			if Library.Destroyed then
				return
			end
			local alive = {}
			for _, current in Library.Connections do
				local ok, connected = pcall(function()
					return current.Connected
				end)
				if ok and connected then
					table.insert(alive, current)
				end
			end
			Library.Connections = alive
		end)
	end

	return conn
end

local function SetUIScalePreservePosition(scaleObject, targetScale)
	targetScale = math.max(tonumber(targetScale) or 1, 0.0001)
	if scaleObject then
		scaleObject.Scale = targetScale
	end
	return targetScale
end

Library.StandaloneScales = Library.StandaloneScales or {}

function Library:GetInterfaceScale()
	local fallback = tonumber(self.InterfaceUserScale) or 1
	for i = #self.Windows, 1, -1 do
		local window = self.Windows[i]
		local scale = window and tonumber(window.BaseScale)
		if scale and scale > 0 and scale < math.huge then
			fallback = scale
			if window.Visible then
				return scale
			end
		end
	end
	return fallback
end

function Library:RefreshStandaloneScales()
	local scale = self:GetInterfaceScale()
	for i = #self.StandaloneScales, 1, -1 do
		local entry = self.StandaloneScales[i]
		local object = entry and entry.Object
		if not object then
			table.remove(self.StandaloneScales, i)
		else
			local ok, alive = pcall(function()
				if not object.Parent then
					return false
				end
				local target = scale * (entry.Multiplier or 1)
				local changed = entry.Target == nil and math.abs(object.Scale - target) > 0.0001
					or entry.Target ~= nil and math.abs(entry.Target - target) > 0.0001
				if entry.Target == nil or changed then
					SetUIScalePreservePosition(object, target)
					entry.Target = target
					if changed and entry.OnChanged then
						entry.OnChanged(target)
					end
				end
				return true
			end)
			if ok and not alive then
				table.remove(self.StandaloneScales, i)
			end
		end
	end
	return scale
end

function Library:RegisterStandaloneScale(object, multiplier, preservePosition, onChanged)
	if not object then
		return nil
	end
	table.insert(self.StandaloneScales, {
		Object = object,
		Multiplier = multiplier or 1,
		PreservePosition = preservePosition ~= false,
		OnChanged = onChanged,
	})
	self:RefreshStandaloneScales()
	return object
end

local ScrollHintRegions = setmetatable({}, { __mode = "k" })
local AttachScrollHint
local function New(class, props, children)
	local inst = Instance.new(class)
	local parent = nil
	local tag = nil
	local scrollHint = true

	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		elseif k == "ThemeTag" then
			tag = v
		elseif k == "ScrollHint" then
			scrollHint = v
		else
			inst[k] = v

			if typeof(v) == "Color3" then
				local key = ThemeIndex[tostring(v)]
				if key then
					TagInstance(inst, { [k] = key })
				end
			end
		end
	end

	if tag then
		TagInstance(inst, tag)
	end

	if class == "ScreenGui" then
		pcall(function()
			inst.IgnoreGuiInset = true
			inst.ScreenInsets = Enum.ScreenInsets.None
			inst.ClipToDeviceSafeArea = false
		end)
	end

	if Library.FontFace and (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then
		local requested = props and props.Font
		local face = Library.FontFace
		if requested == Theme.FontBold then
			face = Library.FontBoldFace or face
		elseif requested == Theme.FontMedium then
			face = Library.FontMediumFace or face
		elseif requested == Theme.Font then
			face = Library.FontRegularFace or face
		end
		pcall(function()
			inst.FontFace = face
		end)
	end

	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	if class == "ScrollingFrame" then
		inst.ScrollBarThickness = 0
		inst.ScrollBarImageTransparency = 1
		inst.VerticalScrollBarInset = Enum.ScrollBarInset.None
		inst.HorizontalScrollBarInset = Enum.ScrollBarInset.None
		if AttachScrollHint and scrollHint ~= false then
			AttachScrollHint(inst, type(scrollHint) == "table" and scrollHint or nil)
		end
	end
	return inst
end

local function Corner(parent, r)
	return New("UICorner", { CornerRadius = UDim.new(0, r or Theme.Radius), Parent = parent })
end

local function Shadow(parent, color, transparency, blur, spread, offset, zIndex)
	local base = transparency == nil and 0.5 or transparency
	local tint = color or Color3.fromRGB(20, 35, 55)
	local ok, shadow = pcall(function()
		return New("UIShadow", {
			Color = Theme.Window:Lerp(tint, 0.58),
			Transparency = base,
			BlurRadius = UDim.new(0, (blur or 12) + 4),
			Spread = spread or UDim2.fromOffset(0, 0),
			Offset = offset or UDim2.fromOffset(0, 0),
			ZIndex = zIndex or 0,
			Parent = parent,
			ThemeTag = { Color = false },
		})
	end)
	if not ok then
		return nil
	end
	pcall(function()
		shadow.ShowBehindParent = false
	end)
	local function repaintShadow()
		local surface = Theme.Window
		local luminance = surface.R * 0.2126 + surface.G * 0.7152 + surface.B * 0.0722
		local light = math.clamp((luminance - 0.35) / 0.4, 0, 1)
		shadow.Color = surface:Lerp(tint, 0.58)
		SetVisual(shadow, "Transparency", 1 - (1 - base) * 0.78 * (1 - 0.62 * light))
	end
	Library:OnRepaint(repaintShadow, shadow)
	repaintShadow()
	return shadow
end

local function surface_alpha(transparency)
	return transparency * GuiService.PreferredTransparency
end

local function Stroke(parent, color, thickness, transparency)
	return New("UIStroke", {
		Color = color or Theme.Border,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function Pad(parent, t, r, b, l)
	return New("UIPadding", {
		PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or t or 0),
		PaddingBottom = UDim.new(0, b or t or 0),
		PaddingLeft = UDim.new(0, l or r or t or 0),
		Parent = parent,
	})
end

local function List(parent, padding, dir, sort)
	return New("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding or 0),
		SortOrder = sort or Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

local function Label(parent, text, color, size, font)
	return New("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or Theme.Text,
		TextSize = size or Theme.TextSize,
		Font = font or Theme.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = true,
		Parent = parent,
	})
end

local Visuals, Fades = {}, {}
local HoverResets = setmetatable({}, { __mode = "k" })
local InlineDropdowns = setmetatable({}, { __mode = "k" })
local function CloseInlineDropdowns(root)
	for shell, dropdown in InlineDropdowns do
		if dropdown.Open and (shell == root or shell:IsDescendantOf(root)) then
			dropdown:SetOpen(false, true)
		end
	end
end
local TRANSPARENCIES = {
	BackgroundTransparency = true,
	TextTransparency = true,
	TextStrokeTransparency = true,
	ImageTransparency = true,
	ScrollBarImageTransparency = true,
	Transparency = true,
}

local function AnimationInfo(kind, _closing)
	local settings = Library.Animations
	local duration = settings.Enabled == false and 0 or math.max(tonumber(settings[kind]) or 0.14, 0)
	return TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
end

local function SameVisualValue(property, current, expected)
	if TRANSPARENCIES[property] then
		return math.abs(current - expected) <= 0.000001
	end
	return current == expected
end

local function CaptureVisual(node)
	if node.Dead or node.Writing then
		return
	end
	for property, value in node.Properties do
		local current = node.Instance[property]
		if not SameVisualValue(property, current, value.Last) then
			value.Base, value.Last = current, current
			if value.Tween then
				value.Tween:Cancel()
				value.Tween = nil
			end
			if value.Driver then
				value.Driver.Value = current
			end
		end
	end
end

local function PaintVisual(node, skipCapture)
	if node.Dead or node.Writing then
		return
	end
	if not skipCapture then
		CaptureVisual(node)
	end
	local opacity, interactive = 1, true
	for fade in node.Fades do
		opacity = opacity * (1 - fade.Value.Value)
		if not fade.Show then
			interactive = false
		end
	end
	node.Writing = true
	for property, value in node.Properties do
		local rendered
		if TRANSPARENCIES[property] then
			rendered = 1 - (1 - value.Base) * opacity
		else
			rendered = interactive and value.Base or false
		end

		value.Last = rendered
		if node.Instance[property] ~= rendered then
			node.Instance[property] = rendered
			-- Roblox rounds some properties when they are assigned.
			value.Last = node.Instance[property]
		end
	end
	node.Writing = false
end

local function ForgetVisual(node)
	if node.Dead then
		return
	end
	node.Dead = true
	Visuals[node.Instance] = nil
	for fade in node.Fades do
		fade.Nodes[node] = nil
	end
	for _, connection in node.Connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	local properties = {
		"BackgroundTransparency",
		"TextTransparency",
		"TextStrokeTransparency",
		"ImageTransparency",
		"Interactable",
		"TextEditable",
		"ScrollBarImageTransparency",
		"ScrollingEnabled",
		"Transparency",
	}
	for _, property in properties do
		local value = node.Properties[property]
		if value then
			if value.Tween then
				pcall(function()
					value.Tween:Cancel()
				end)
			end
			if value.Driver then
				pcall(function()
					value.Driver:Destroy()
				end)
			end
		end
	end
	table.clear(node.Fades)
end

local function Visual(inst)
	if Visuals[inst] then
		return Visuals[inst]
	end
	local properties = {}
	if inst:IsA("GuiObject") then
		table.insert(properties, "BackgroundTransparency")
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			table.insert(properties, "TextTransparency")
			table.insert(properties, "TextStrokeTransparency")
		end
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			table.insert(properties, "ImageTransparency")
		end
		if inst:IsA("GuiButton") then
			table.insert(properties, "Interactable")
		end
		if inst:IsA("TextBox") then
			table.insert(properties, "TextEditable")
		end
		if inst:IsA("ScrollingFrame") then
			table.insert(properties, "ScrollBarImageTransparency")
			table.insert(properties, "ScrollingEnabled")
		end
	elseif inst:IsA("UIStroke") or inst.ClassName == "UIShadow" then
		table.insert(properties, "Transparency")
	end
	if #properties == 0 then
		return nil
	end
	local node = { Instance = inst, Properties = {}, Fades = {}, Connections = {} }
	Visuals[inst] = node
	for _, property in properties do
		local value = { Base = inst[property], Last = inst[property] }
		node.Properties[property] = value
		table.insert(
			node.Connections,
			inst:GetPropertyChangedSignal(property):Connect(function()
				if node.Dead or node.Writing or SameVisualValue(property, inst[property], value.Last) then
					return
				end
				PaintVisual(node)
			end)
		)
	end
	table.insert(
		node.Connections,
		inst.Destroying:Connect(function()
			ForgetVisual(node)
		end)
	)
	return node
end

GetVisualValue = function(inst, property)
	local node = Visuals[inst]
	if node then
		PaintVisual(node)
	end
	local value = node and node.Properties[property]
	if value then
		return value.Base
	end
	return inst[property]
end

SetVisual = function(inst, property, base)
	local node = Visuals[inst]
	local value = node and node.Properties[property]
	if not value then
		inst[property] = base
		return
	end
	CaptureVisual(node)
	if value.Tween then
		value.Tween:Cancel()
		value.Tween = nil
	end
	value.Base = base
	if value.Driver then
		value.Driver.Value = base
	end
	PaintVisual(node)
end

local function Tween(inst, goal, info)
	info = info or EASE
	local ordinary, tweens = {}, {}
	for property, target in goal do
		local node = TRANSPARENCIES[property] and Visual(inst)
		local value = node and node.Properties[property]
		if value then
			CaptureVisual(node)
			if value.Tween then
				value.Tween:Cancel()
			end
			if not value.Driver then
				value.Driver = Instance.new("NumberValue")
				table.insert(
					node.Connections,
					value.Driver.Changed:Connect(function()
						if node.Dead then
							return
						end
						value.Base = value.Driver.Value
						PaintVisual(node)
					end)
				)
			end
			value.Driver.Value = value.Base
			local tween = TweenService:Create(value.Driver, info, { Value = target })
			value.Tween = tween
			tween.Completed:Once(function()
				if value.Tween == tween then
					value.Tween = nil
				end
			end)
			table.insert(tweens, tween)
		else
			ordinary[property] = target
		end
	end
	if FirstTableKey(ordinary) then
		table.insert(tweens, TweenService:Create(inst, info, ordinary))
	end
	for _, tween in tweens do
		pcall(function()
			tween:Play()
		end)
	end
	return tweens[#tweens]
end

local function TweenTheme(inst, property, key, info)
	local current = inst[property]
	TagInstance(inst, { [property] = key })
	inst[property] = current
	return Tween(inst, { [property] = Theme[key] }, info)
end

local function ReleaseFade(fade)
	if fade.Dead then
		return
	end
	fade.Dead = true
	if Fades[fade.Root] == fade then
		Fades[fade.Root] = nil
	end
	if fade.Completion then
		fade.Completion:Disconnect()
	end
	if fade.Tween then
		fade.Tween:Cancel()
	end
	if fade.Spring then
		fade.Spring.stop(fade.Value, "Value")
	end

	for _, connection in fade.Connections do
		connection:Disconnect()
	end
	for node in fade.Nodes do
		node.Fades[fade] = nil
		PaintVisual(node)
	end
	table.clear(fade.Nodes)
	fade.Value:Destroy()
end

local function Fade(root, show, info, onComplete, paintEveryFrame, visibleOnly)
	show = show ~= false
	if not show and not visibleOnly then
		CloseInlineDropdowns(root)
		for button, reset in HoverResets do
			if button == root or button:IsDescendantOf(root) then
				reset()
			end
		end
	end

	local spring = type(info) == "table" and info.Time > 0 and info.Spring or nil
	local fade = Fades[root]
	if fade then
		fade.SpringFinish = nil
		if fade.Spring and fade.Spring ~= spring then
			fade.Spring.stop(fade.Value, "Value")
			fade.Spring = nil
		end
		fade.Ticket = fade.Ticket + 1
		if fade.Completion then
			fade.Completion:Disconnect()
			fade.Completion = nil
		end
		if fade.Tween then
			fade.Tween:Cancel()
			fade.Tween = nil
		end
	else
		local value = Instance.new("NumberValue")
		value.Value = root.Visible and 0 or 1
		fade = {
			Root = root,
			Value = value,
			Nodes = {},
			Connections = {},
			Ticket = 0,
			Persistent = true,
			LastPaint = 0,
		}
		Fades[root] = fade

		local function add(inst)
			local node = Visual(inst)
			if not node or fade.Nodes[node] then
				return
			end
			fade.Nodes[node] = true
			node.Fades[fade] = true
			PaintVisual(node)
		end

		local function remove(inst)
			local node = Visuals[inst]
			if not node or not fade.Nodes[node] then
				return
			end
			fade.Nodes[node] = nil
			node.Fades[fade] = nil
			PaintVisual(node)
		end

		if visibleOnly then
			local function visit(inst)
				if inst ~= root and inst:IsA("GuiObject") and not inst.Visible then
					return
				end
				add(inst)
				for _, child in inst:GetChildren() do
					visit(child)
				end
			end
			visit(root)
		else
			add(root)
			for _, inst in root:GetDescendants() do
				add(inst)
			end
		end

		table.insert(fade.Connections, root.DescendantAdded:Connect(add))
		table.insert(fade.Connections, root.DescendantRemoving:Connect(remove))
		table.insert(
			fade.Connections,
			value.Changed:Connect(function()
				if fade.Dead then
					return
				end
				local springFinish = fade.SpringFinish
				if springFinish and value.Value == fade.SpringGoal then
					fade.SpringFinish = nil
					task.defer(springFinish)
				end
				local now = os.clock()
				if not paintEveryFrame and now - fade.LastPaint < (1 / 30) then
					return
				end
				fade.LastPaint = now
				for node in fade.Nodes do
					PaintVisual(node, true)
				end
			end)
		)
		table.insert(
			fade.Connections,
			root.Destroying:Connect(function()
				ReleaseFade(fade)
			end)
		)
	end

	fade.Ticket = fade.Ticket + 1
	local ticket = fade.Ticket
	fade.Show = show
	fade.LastPaint = 0

	for node in fade.Nodes do
		PaintVisual(node)
	end

	if show then
		root.Visible = true
	end
	if not show then
		local focused
		local getFocusedTextBox = UserInputService.GetFocusedTextBox
		if type(getFocusedTextBox) == "function" then
			local ok, result = pcall(getFocusedTextBox, UserInputService)
			if ok then
				focused = result
			end
		end
		if focused and (focused == root or focused:IsDescendantOf(root)) then
			focused:ReleaseFocus()
		end
	end

	local function finish()
		if fade.Dead or fade.Ticket ~= ticket then
			return
		end
		root.Visible = show
		if visibleOnly then
			ReleaseFade(fade)
		else
			fade.Value.Value = show and 0 or 1
			for node in fade.Nodes do
				PaintVisual(node, true)
			end
			if fade.Completion then
				fade.Completion:Disconnect()
				fade.Completion = nil
			end
			fade.Tween = nil
		end
		if onComplete then
			onComplete()
		end
	end

	info = info or AnimationInfo("Popup", not show)
	if info.Time == 0 or (not show and not root.Visible) then
		finish()
		return
	end

	local target = show and 0 or 1
	if spring then
		if fade.Value.Value == target then
			finish()
		else
			fade.Spring = spring
			fade.SpringGoal = target
			fade.SpringFinish = finish
			spring.target(fade.Value, 1, info.SpringFrequency or 7, { Value = target })
		end
		return
	end

	local tween = TweenService:Create(fade.Value, info, { Value = target })
	fade.Tween = tween
	fade.Completion = tween.Completed:Connect(function(status)
		if status == Enum.PlaybackState.Completed and fade.Tween == tween then
			finish()
		end
	end)
	tween:Play()
end

local SoftGroups = {}

local function EnsureSoftGroup(root)
	local state = SoftGroups[root]
	if state then
		return state
	end

	local value = Instance.new("NumberValue")
	value.Value = 0

	state = {
		Root = root,
		Value = value,
		Nodes = {},
		Connections = {},
		Show = true,
		Tween = nil,
	}
	SoftGroups[root] = state

	local function add(inst)
		local node = Visual(inst)
		if not node or state.Nodes[node] then
			return
		end
		state.Nodes[node] = true
		node.Fades[state] = true
		PaintVisual(node)
	end

	local function remove(inst)
		local node = Visuals[inst]
		if not node or not state.Nodes[node] then
			return
		end
		state.Nodes[node] = nil
		node.Fades[state] = nil
		PaintVisual(node)
	end

	add(root)
	for _, inst in root:GetDescendants() do
		add(inst)
	end

	table.insert(state.Connections, root.DescendantAdded:Connect(add))
	table.insert(state.Connections, root.DescendantRemoving:Connect(remove))
	table.insert(
		state.Connections,
		value.Changed:Connect(function()
			for node in state.Nodes do
				PaintVisual(node, true)
			end
		end)
	)
	table.insert(
		state.Connections,
		root.Destroying:Connect(function()
			if state.Tween then
				state.Tween:Cancel()
			end
			for _, connection in state.Connections do
				connection:Disconnect()
			end
			for node in state.Nodes do
				node.Fades[state] = nil
				PaintVisual(node)
			end
			SoftGroups[root] = nil
			value:Destroy()
		end)
	)

	return state
end

local NativeGroupTweens = setmetatable({}, { __mode = "k" })
local function CancelNativeGroupTween(root)
	local tween = NativeGroupTweens[root]
	NativeGroupTweens[root] = nil
	if tween then
		tween:Cancel()
	end
end

local function SetGroupTransparency(root, transparency)
	transparency = math.clamp(transparency or 0, 0, 1)

	if root:IsA("CanvasGroup") then
		CancelNativeGroupTween(root)
		root.GroupTransparency = transparency
		return
	end

	local state = EnsureSoftGroup(root)
	if state.Tween then
		state.Tween:Cancel()
		state.Tween = nil
	end

	state.Show = transparency < 0.999
	state.Value.Value = transparency

	for node in state.Nodes do
		PaintVisual(node, true)
	end
end

local function TweenGroupTransparency(root, transparency, info, onComplete)
	transparency = math.clamp(transparency or 0, 0, 1)

	if root:IsA("CanvasGroup") then
		CancelNativeGroupTween(root)
		local tween = TweenService:Create(root, info or EASE, { GroupTransparency = transparency })
		NativeGroupTweens[root] = tween
		tween.Completed:Once(function(status)
			if NativeGroupTweens[root] ~= tween then
				return
			end
			NativeGroupTweens[root] = nil
			if status == Enum.PlaybackState.Completed and onComplete then
				onComplete()
			end
		end)
		tween:Play()
		return tween
	end

	local state = EnsureSoftGroup(root)
	if state.Tween then
		state.Tween:Cancel()
		state.Tween = nil
	end

	if transparency < 0.999 then
		state.Show = true
	end

	local tween = TweenService:Create(state.Value, info or EASE, { Value = transparency })
	state.Tween = tween

	tween.Completed:Connect(function(status)
		if state.Tween ~= tween then
			return
		end

		state.Tween = nil
		if status == Enum.PlaybackState.Completed then
			state.Show = transparency < 0.999
			for node in state.Nodes do
				PaintVisual(node, true)
			end
			if onComplete then
				onComplete()
			end
		end
	end)

	tween:Play()
	return tween
end

local function ScrollHintDirection(canvas, window, position, enabled, direction)
	if not enabled then
		return nil
	end
	if direction ~= Enum.ScrollingDirection.X and canvas.Y - window.Y - position.Y > 1 then
		return "down"
	end
	if direction ~= Enum.ScrollingDirection.Y and canvas.X - window.X - position.X > 1 then
		return "right"
	end
	return nil
end

AttachScrollHint = function(scroller, opts)
	opts = opts or {}
	local inline = opts.InlineDropdown == true
	local hintHeight = 28
	local function hintParent()
		local parent = scroller.Parent
		return opts.PanelEdge and parent and parent.Parent or parent
	end
	local folder = not opts.PanelEdge and New("Folder", { Name = "LayerScrollHint", Parent = scroller.Parent })
	local overlay = New("CanvasGroup", {
		Name = "ScrollHint",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		Active = false,
		Parent = folder or hintParent(),
	})
	local overlayCorner = Corner(overlay, 0)

	ScrollHintRegions[scroller] = { Overlay = overlay }
	local shade = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Window,
		BackgroundTransparency = opts.PanelEdge and 0.3 or 0,
		BorderSizePixel = 0,
		Parent = overlay,
		ThemeTag = { BackgroundColor3 = false },
	})
	-- A dropdown can sit on a glowing or see-through panel, where any flat fade shows as a box. It keeps only the arrow.
	shade.Visible = not inline
	const shade_gradient = New("UIGradient", {
		Rotation = 90,
		Parent = shade,
	})
	local shade_end
	const function set_shade_end(value)
		if shade_end == value then
			return
		end
		shade_end = value
		const points = {
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35 * value, 0.91),
			NumberSequenceKeypoint.new(0.7 * value, 0.53),
			NumberSequenceKeypoint.new(value, 0),
		}
		if value < 1 then
			points[#points + 1] = NumberSequenceKeypoint.new(1, 0)
		end
		shade_gradient.Transparency = NumberSequence.new(points)
	end
	set_shade_end(1)

	local function repaintFade()
		if inline then
			shade.BackgroundColor3 = Theme.Field
			return
		end
		const panel = hintParent()
		if panel and (opts.Glow or panel:FindFirstChild("Atmosphere")) then
			-- The glow gets stronger towards the bottom of the panel, so the fade does too.
			const bottom = overlay.AbsolutePosition.Y + overlay.AbsoluteSize.Y - panel.AbsolutePosition.Y
			const progress = math.clamp((bottom / math.max(1, panel.AbsoluteSize.Y) - 0.44) / 0.56, 0, 1)
			shade.BackgroundColor3 = Theme.Window:Lerp(Library:_atmosphere_edge(), progress * progress)
			return
		end
		local surface = scroller
		while surface and surface:IsA("GuiObject") do
			if GetVisualValue(surface, "BackgroundTransparency") < 0.99 then
				shade.BackgroundColor3 = surface.BackgroundColor3
				return
			end
			surface = surface.Parent
		end
		shade.BackgroundColor3 = Theme.Window
	end
	if opts.PanelEdge then
		repaintFade = function()
			shade.BackgroundColor3 = Library:_atmosphere_edge()
		end
	end
	Library:OnRepaint(repaintFade, overlay)
	repaintFade()
	local arrow = New("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Active = true,
		Size = UDim2.fromOffset(14, 8),
		Position = UDim2.new(0.5, 0, 1, -9),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = overlay,
	})
	local bars, pixels = {}, {}
	if opts.PixelChevron then
		local halfWidth = opts.PanelEdge and 4 or 5
		for y = 0, halfWidth do
			for side = 1, y == halfWidth and 1 or 2 do
				local x = side == 1 and y - halfWidth or halfWidth - y
				local pixel = New("Frame", {
					Size = UDim2.fromOffset(1, 1),
					BackgroundColor3 = Theme.TextDim,
					BorderSizePixel = 0,
					Parent = arrow,
					ThemeTag = { BackgroundColor3 = "TextDim" },
				})
				bars[#bars + 1] = pixel
				pixels[#pixels + 1] = { Frame = pixel, X = x, Y = y }
			end
		end
	else
		for i = 1, 2 do
			local bar = New("Frame", {
				Size = UDim2.fromOffset(8, opts.StrokeThickness or 1.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(i == 1 and 4.1 or 9.7, 3.5),
				Rotation = i == 1 and 45 or -45,
				BackgroundColor3 = Theme.TextDim,
				BorderSizePixel = 0,
				Parent = arrow,
				ThemeTag = { BackgroundColor3 = "TextDim" },
			})
			Corner(bar, 1)
			bars[i] = bar
		end
	end
	local last_x, last_y, last_scale
	local function alignPixels()
		if not opts.PixelChevron or not overlay.Visible then
			return
		end
		const origin = arrow.AbsolutePosition
		local scale = arrow.AbsoluteSize.X / 14
		if scale <= 0 then
			return
		end
		const x, y = origin.X % 1, origin.Y % 1
		if last_x == x and last_y == y and last_scale == scale then
			return
		end
		last_x, last_y, last_scale = x, y, scale
		local step = (inline or opts.PanelEdge) and 1 or math.max(1, math.floor(scale + 0.5))
		local centerX = math.floor(origin.X + arrow.AbsoluteSize.X * 0.5 + 0.5)
		local topY = math.floor(origin.Y + 0.5)
		local size = UDim2.fromOffset(step / scale, step / scale)
		for _, pixel in pixels do
			local position = UDim2.fromOffset(
				(centerX + pixel.X * step - origin.X) / scale,
				(topY + pixel.Y * step - origin.Y) / scale
			)
			if pixel.Frame.Size ~= size then
				pixel.Frame.Size = size
			end
			if pixel.Frame.Position ~= position then
				pixel.Frame.Position = position
			end
		end
	end
	local connections, dead, shown = {}, false, false
	local lastDirection
	local function refresh(canvasOnly)
		if dead then
			return
		end
		local host, targetParent = folder or overlay, hintParent()
		if host.Parent ~= targetParent then
			host.Parent = targetParent
		end
		local active = not opts.PanelEdge or scroller.Interactable
		local direction = active and ScrollHintDirection(
			scroller.AbsoluteCanvasSize,
			scroller.AbsoluteWindowSize,
			scroller.CanvasPosition,
			scroller.ScrollingEnabled,
			scroller.ScrollingDirection
		)
		local visible = active and scroller.Visible and scroller.Parent ~= nil and direction ~= nil
		if shown ~= visible then
			shown = visible
			Fade(
				overlay,
				visible,
				TweenInfo.new(not active and 0 or (visible and 0.18 or 0.14), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			)
		end
		if not overlay.Visible or (canvasOnly and direction == lastDirection) then
			return
		end
		lastDirection = direction
		local bottomScale = scroller.Position.Y.Scale + scroller.Size.Y.Scale * (1 - scroller.AnchorPoint.Y)
		local bottomOffset = scroller.Position.Y.Offset + scroller.Size.Y.Offset * (1 - scroller.AnchorPoint.Y)
		local parent = hintParent()
		local fullWidth = not inline
			and scroller.ScrollingDirection ~= Enum.ScrollingDirection.X
			and parent
			and parent:IsA("GuiObject")
			and parent.AbsoluteSize.X > 0
			and scroller.AbsoluteSize.X >= parent.AbsoluteSize.X * 0.7
		if opts.PanelEdge and parent and parent:IsA("GuiObject") then
			fullWidth = true
			bottomScale, bottomOffset = 1, 0
		elseif fullWidth then
			local gap = parent.AbsolutePosition.Y
				+ parent.AbsoluteSize.Y
				- scroller.AbsolutePosition.Y
				- scroller.AbsoluteSize.Y
			if math.abs(gap) <= 14 * Library:GetInterfaceScale() + 0.5 then
				bottomScale, bottomOffset = 1, 0
			end
		end
		local flushBottom = fullWidth and bottomScale == 1 and bottomOffset == 0

		if inline then
			overlay.Size = UDim2.new(scroller.Size.X.Scale, scroller.Size.X.Offset, 0, hintHeight)
			overlay.Position =
				UDim2.new(scroller.Position.X.Scale, scroller.Position.X.Offset, bottomScale, bottomOffset)
			overlay.AnchorPoint = Vector2.new(0, 1)
		elseif not fullWidth then
			overlay.Size = UDim2.new(scroller.Size.X.Scale, scroller.Size.X.Offset, 0, hintHeight)
			overlay.Position =
				UDim2.new(scroller.Position.X.Scale, scroller.Position.X.Offset, bottomScale, bottomOffset)
			overlay.AnchorPoint = Vector2.new(scroller.AnchorPoint.X, 1)
		else
			-- Panels have a 1px border to stay inside of. The page has none, so its fade covers it to the edge.
			const inset = opts.PanelEdge and 0 or 1
			overlay.Size = UDim2.new(1, -inset * 2, 0, hintHeight)
			overlay.Position = UDim2.new(0, inset, bottomScale, bottomOffset - (flushBottom and inset or 0))
			overlay.AnchorPoint = Vector2.new(0, 1)
		end

		-- On glowing panels the fade ends where the list does, so the last row is never cut off hard.
		if flushBottom and not opts.PanelEdge and (opts.Glow or parent:FindFirstChild("Atmosphere")) then
			overlay.Size = UDim2.new(1, -2, 0, 44)
			const scale = math.max(overlay.AbsoluteSize.Y / 44, 0.01)
			const gap = (parent.AbsolutePosition.Y + parent.AbsoluteSize.Y - scroller.AbsolutePosition.Y - scroller.AbsoluteSize.Y) / scale
			set_shade_end(1 - math.clamp(gap / 44, 0, 0.5))
		elseif flushBottom and opts.Solid then
			-- Solid behind the arrow, so it never sits on top of a row's text.
			overlay.Size = UDim2.new(1, -2, 0, 44)
			set_shade_end(0.6)
		else
			set_shade_end(1)
		end

		local radius = 0
		if fullWidth then
			local corner = parent:FindFirstChildOfClass("UICorner")
			if corner then
				radius = math.max(0, corner.CornerRadius.Offset - 1)
				local scale = overlay.AbsoluteSize.Y / math.max(1, overlay.Size.Y.Offset)
				if scale > 0 and corner.CornerRadius.Scale ~= 0 then
					radius = radius
						+ corner.CornerRadius.Scale * math.min(parent.AbsoluteSize.X, parent.AbsoluteSize.Y) / scale
				end
			end
		end
		overlayCorner.CornerRadius = UDim.new(0, math.clamp(radius, 0, 49))
		overlay.Rotation = scroller.Rotation
		local zIndex = scroller.ZIndex + (opts.PanelEdge and 30 or 1)
		overlay.ZIndex, shade.ZIndex, arrow.ZIndex = zIndex, zIndex, zIndex + 1
		for _, bar in bars do
			bar.ZIndex = zIndex + 1
		end
		arrow.Rotation = direction == "right" and -90 or 0
		alignPixels()
		if not inline and not opts.PanelEdge then
			repaintFade()
		end
	end
	if opts.PixelChevron then
		connections[#connections + 1] = arrow:GetPropertyChangedSignal("AbsolutePosition"):Connect(alignPixels)
		connections[#connections + 1] = arrow:GetPropertyChangedSignal("AbsoluteSize"):Connect(alignPixels)
	end
	for _, property in
		{
			"AbsoluteCanvasSize",
			"AbsoluteWindowSize",
			"CanvasPosition",
			"Visible",
			"Interactable",
			"Size",
			"Position",
			"AbsoluteSize",
			"AbsolutePosition",
			"AnchorPoint",
			"Rotation",
			"ZIndex",
			"Parent",
			"ScrollingEnabled",
			"ScrollingDirection",
		}
	do
		-- Tab arrows are pinned to the panel edge and do not move with the swipe.
		if property == "CanvasPosition" then
			connections[#connections + 1] = scroller:GetPropertyChangedSignal(property):Connect(function()
				refresh(true)
			end)
		elseif not (inline and property == "AbsolutePosition")
			and not (opts.PanelEdge and (property == "Position" or property == "AbsolutePosition")) then
			connections[#connections + 1] = scroller:GetPropertyChangedSignal(property):Connect(refresh)
		end
	end
	scroller.Destroying:Once(function()
		dead = true
		ScrollHintRegions[scroller] = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if folder then
			folder:Destroy()
		else
			overlay:Destroy()
		end
	end)
	refresh()
end

local function PointInScrollRect(point, x, y, width, height)
	return point.X >= x and point.X <= x + width and point.Y >= y and point.Y <= y + height
end

local function IsPointInScrollHint(frame, point)
	for scroller, region in ScrollHintRegions do
		local overlay = region.Overlay
		if scroller.Parent and overlay.Visible and (scroller == frame or scroller:IsDescendantOf(frame)) then
			local position, size = overlay.AbsolutePosition, overlay.AbsoluteSize
			if PointInScrollRect(point, position.X, position.Y, size.X, size.Y) then
				return true
			end
		end
	end
	return false
end

local function IsInteractive(inst)
	while inst do
		if inst:IsA("GuiObject") and not inst.Visible then
			return false
		end
		if inst:IsA("ScreenGui") and not inst.Enabled then
			return false
		end
		local fade = Fades[inst]
		if fade and not fade.Show then
			return false
		end
		inst = inst.Parent
	end
	return true
end

local function ClearAnimations()
	for root in NativeGroupTweens do
		CancelNativeGroupTween(root)
	end
	local fades = {}
	for _, fade in Fades do
		table.insert(fades, fade)
	end
	for _, fade in fades do
		ReleaseFade(fade)
	end

	local visuals = {}
	for _, node in Visuals do
		table.insert(visuals, node)
	end
	for _, node in visuals do
		ForgetVisual(node)
	end
end

local function Chevron(parent, color)
	local holder = New("Frame", {
		Name = "Chevron",
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	for i = 1, 2 do
		local bar = New("Frame", {
			Size = UDim2.fromOffset(7, 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, i == 1 and -2 or 2, 0.5, 0),
			Rotation = i == 1 and 45 or -45,
			BackgroundColor3 = color or Theme.TextDim,
			BorderSizePixel = 0,
			Parent = holder,
		})
		Corner(bar, 1)
	end
	return holder
end

local CapturedBindingInputs = setmetatable({}, { __mode = "k" })
local function BindingInputBlocked(input)
	return Library.Binding or CapturedBindingInputs[input] == true
end

Track(UserInputService.InputBegan:Connect(function(input)
	if Library.Binding then
		CapturedBindingInputs[input] = true
	end
end))
Track(UserInputService.InputEnded:Connect(function(input)
	if CapturedBindingInputs[input] then
		task.defer(function()
			CapturedBindingInputs[input] = nil
		end)
	end
end))

local function KeyName(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "MB1"
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		return "MB2"
	end
	if input.UserInputType == Enum.UserInputType.MouseButton3 then
		return "MB3"
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode.Name
	end
	return nil
end

local function NormalizeKeybindKey(key)
	if typeof(key) == "EnumItem" then
		key = key.Name
	end
	if key == "MouseButton1" then return "MB1" end
	if key == "MouseButton2" then return "MB2" end
	if key == "MouseButton3" then return "MB3" end
	return type(key) == "string" and key ~= "" and key or nil
end

local function KeybindInputProcessed(input, processed)
	if not processed then
		return false
	end
	local button = input.UserInputType
	if button ~= Enum.UserInputType.MouseButton1 and button ~= Enum.UserInputType.MouseButton2 then
		return true
	end
	local players = Library.PlayerMenuApi
	return Library.Open or (players and players.Open and players.HostVisible)
		or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil
end

local ActiveBindingCapture

local function StartKeybindCapture(owner, onSelected, onReleased)
	local actionName = "LayerKeybind_" .. RandomName()
	local coreName = actionName .. "_Core"
	local selected
	local selectedReleased = false
	local pressed = {}
	local coreBound
	local actionBound
	local connections = {}
	local screen = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = MAX_DISPLAY_ORDER,
	})
	local captureButton = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		Modal = true,
		Parent = screen,
	})

	local function closeEscapeMenu()
		if selected == "Escape" then
			pcall(function()
				if GuiService.MenuIsOpen then
					GuiService:SetMenuIsOpen(false)
				end
			end)
		end
	end

	local function release()
		if not ActiveBindingCapture or ActiveBindingCapture.Screen ~= screen then
			return
		end
		ActiveBindingCapture = nil
		Library.Binding = false
		if coreBound then
			pcall(function()
				ContextActionService:UnbindCoreAction(coreName)
			end)
		end
		if actionBound then
			ContextActionService:UnbindAction(actionName)
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		screen:Destroy()
		onReleased()
	end

	local function beginInput(input, mouseName)
		if input then
			CapturedBindingInputs[input] = true
		end
		local name = mouseName or (input and KeyName(input))
		if not name or name == "Unknown" then
			return
		end
		pressed[name] = true
		if selected then
			return
		end
		selected = name
		closeEscapeMenu()
		if name == "Escape" then
			onSelected(nil)
		else
			onSelected(name)
		end
	end

	local function endInput(input, mouseName)
		local name = mouseName or (input and KeyName(input))
		if not name or not pressed[name] then
			return false
		end
		if input then
			CapturedBindingInputs[input] = true
			task.defer(function()
				CapturedBindingInputs[input] = nil
			end)
		end
		task.defer(function()
			if name == "MB1" or name == "MB2" then
				RunService.RenderStepped:Wait()
			end
			pressed[name] = nil
			if name == selected then
				selectedReleased = true
			end
			for _ in pressed do
				return
			end
			if selectedReleased then
				closeEscapeMenu()
				release()
			end
		end)
		return true
	end

	local function handleAction(_, state, input)
		if not ActiveBindingCapture or ActiveBindingCapture.Screen ~= screen then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			beginInput(input)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			if not endInput(input) then
				return Enum.ContextActionResult.Pass
			end
		end
		return Enum.ContextActionResult.Sink
	end

	local inputs = Enum.UserInputType
	local function bind(method, name)
		method(
			ContextActionService,
			name,
			handleAction,
			false,
			MAX_DISPLAY_ORDER,
			inputs.Keyboard
		)
	end

	ActiveBindingCapture = { Screen = screen, Release = release }
	Library.Binding = true
	connections = {
		UserInputService.InputBegan:Connect(function(input)
			beginInput(input)
		end),
		UserInputService.InputEnded:Connect(function(input)
			endInput(input)
		end),
		-- Mouse input belongs to the modal button. Keep action bindings for keyboard capture.
		captureButton.InputBegan:Connect(function(input)
			if input.UserInputType ~= inputs.Keyboard then
				beginInput(input)
			end
		end),
		captureButton.InputEnded:Connect(function(input)
			if input.UserInputType ~= inputs.Keyboard then
				endInput(input)
			end
		end),
		captureButton.MouseButton1Down:Connect(function() beginInput(nil, "MB1") end),
		captureButton.MouseButton1Up:Connect(function() endInput(nil, "MB1") end),
		captureButton.MouseButton2Down:Connect(function() beginInput(nil, "MB2") end),
		captureButton.MouseButton2Up:Connect(function() endInput(nil, "MB2") end),
		UserInputService.WindowFocusReleased:Connect(release),
		GuiService.MenuOpened:Connect(closeEscapeMenu),
		owner.Destroying:Connect(release),
	}
	coreBound = pcall(function()
		bind(ContextActionService.BindCoreActionAtPriority, coreName)
	end)
	actionBound = pcall(bind, ContextActionService.BindActionAtPriority, actionName)
	ParentGui(screen)
	local focused = UserInputService:GetFocusedTextBox()
	if focused then
		focused:ReleaseFocus()
	end
	return release
end

local LastButtonActivationPointer
local function Hover(button, target, baseKey, hoverKey)
	local hovered = false
	local motion
	local function paint(animate)
		if motion then
			motion:Cancel()
			motion = nil
		end
		if not button.Parent or not target.Parent then
			return
		end
		local interactive = button.Active and IsInteractive(button)
		pcall(function()
			interactive = interactive and button.Interactable
		end)
		local colorKey = hovered and interactive and hoverKey or baseKey
		Library:Tag(target, { BackgroundColor3 = colorKey })
		if animate then
			motion = Tween(target, { BackgroundColor3 = Theme[colorKey] }, EASE_FAST)
		else
			SetVisual(target, "BackgroundColor3", Theme[colorKey])
		end
	end

	const function reset()
		HoverResets[button] = nil
		hovered = false
		paint(false)
	end

	local function enter()
		if LastButtonActivationPointer and UserInputService:GetMouseLocation() == LastButtonActivationPointer then
			return
		end
		LastButtonActivationPointer = nil
		if not hovered then
			hovered = true
			HoverResets[button] = reset
			paint(true)
		end
	end

	Track(button.Destroying:Connect(function()
		HoverResets[button] = nil
		if motion then
			motion:Cancel()
		end
	end))

	Track(button.MouseEnter:Connect(enter))
	Track(button.MouseMoved:Connect(enter))
	Track(button.MouseLeave:Connect(function()
		HoverResets[button] = nil
		hovered = false
		paint(true)
	end))
	Library:OnRepaint(function()
		paint(false)
	end, button)
end

local function BindDrag(target, callback, start, finish)
	local move, release, blur
	local function stop(cancelled)
		if not move then
			return
		end
		move:Disconnect()
		release:Disconnect()
		blur:Disconnect()
		move, release, blur = nil, nil, nil
		if finish and target.Parent and not Library.Destroyed then
			finish(cancelled)
		end
	end

	Track(target.InputBegan:Connect(function(input)
		const touch = input.UserInputType == Enum.UserInputType.Touch
		if move or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		if not IsInteractive(target) or (start and start(input.Position) == false) then
			return
		end

		move = UserInputService.InputChanged:Connect(function(v)
			if (touch and v == input) or (not touch and v.UserInputType == Enum.UserInputType.MouseMovement) then
				callback(v.Position)
			end
		end)
		release = UserInputService.InputEnded:Connect(function(v)
			if (touch and v == input) or (not touch and v.UserInputType == Enum.UserInputType.MouseButton1) then
				stop(false)
			end
		end)
		blur = UserInputService.WindowFocusReleased:Connect(function()
			stop(true)
		end)
		callback(input.Position)
	end))
	target.Destroying:Once(function()
		stop(true)
	end)
end

Library.DraggableFrames = Library.DraggableFrames or {}

local LAYER_DRAG_MARGIN = 12

local function LerpUDim2(a, b, t)
	return UDim2.new(
		a.X.Scale + (b.X.Scale - a.X.Scale) * t,
		a.X.Offset + (b.X.Offset - a.X.Offset) * t,
		a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t,
		a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t
	)
end

local function SpringResponse(damping, stiffness)
	local frequency = math.sqrt(stiffness)
	local decay = damping * frequency
	local oscillation = frequency * math.sqrt(1 - damping * damping)
	return function(elapsed)
		local envelope = math.exp(-decay * elapsed)
		if oscillation == 0 then
			return 1 - envelope * (1 + decay * elapsed)
		end
		local phase = oscillation * elapsed
		return 1 - envelope * (math.cos(phase) + decay / oscillation * math.sin(phase))
	end
end

local function MotionCurve(damping, stiffness, settleTime)
	local sample = SpringResponse(damping, stiffness)
	local endpoint = sample(settleTime)
	return function(progress)
		return sample(progress * settleTime) / endpoint
	end
end

local EffectsProgress = MotionCurve(1, 1100, 0.16)
local SpatialProgress = MotionCurve(1, 480, 0.29)
local ExpressiveProgress = MotionCurve(0.72, 330, 0.50)
local BezierTween, SpringTween

do
	local nativeTweenService = TweenService
	local active = {}
	local owners = {}
	local renderConnection
	local frameMotions = {}

	local function stopWhenIdle()
		if renderConnection and next(active) == nil then
			renderConnection:Disconnect()
			renderConnection = nil
		end
	end

	local function finish(controller, status)
		if not active[controller] then
			return
		end
		active[controller] = nil
		local slots = owners[controller.Instance]
		for property in controller.Goals do
			if slots[property] == controller then
				slots[property] = nil
			end
		end
		if next(slots) == nil then
			owners[controller.Instance] = nil
		end
		if controller.OnComplete or controller.Signal or controller.Duration == 0 then
			task.defer(function()
				local signal = controller.Signal
				if signal then
					signal:Fire(status)
					task.delay(0, function()
						signal:Destroy()
					end)
				end
				if status == Enum.PlaybackState.Completed and not controller.Cancelled and controller.OnComplete then
					controller.OnComplete()
				end
			end)
		end
	end

	local function isEffect(instance, property, goal)
		return TRANSPARENCIES[property] or property == "GroupTransparency"
			or (property == "Value" and instance:IsA("NumberValue")) or typeof(goal) == "Color3"
	end

	local function render(controller, progress)
		local timing = controller.Accelerating and 1 - progress or progress
		local spatial, effects
		local sameCurve = controller.Spatial == controller.Effects
		local instance = controller.Instance
		local repainted = controller.ThemePaintRevision ~= Library._ThemePaintRevision and Painted[instance]
		for property, target in controller.Goals do
			-- A theme repaint owns tagged colors. Keep the older motion's other properties running.
			if repainted and repainted[property] and typeof(target) == "Color3" then
				continue
			end
			local value = target
			if progress < 1 then
				local alpha
				if sameCurve or not controller.EffectProperties[property] then
					if spatial == nil then
						spatial = controller.Spatial(timing)
					end
					alpha = spatial
				else
					if effects == nil then
						effects = controller.Effects(timing)
					end
					alpha = effects
				end
				if controller.Accelerating then
					alpha = 1 - alpha
				end
				local start = controller.Starts[property]
				local kind = typeof(start)
				if kind == "number" then
					value = start + (target - start) * alpha
				elseif kind == "UDim2" then
					value = LerpUDim2(start, target, alpha)
				elseif kind == "UDim" then
					value = UDim.new(start.Scale + (target.Scale - start.Scale) * alpha, start.Offset + (target.Offset - start.Offset) * alpha)
				else
					value = start:Lerp(target, alpha)
				end
			end
			if not active[controller] then
				return
			end
			if instance[property] ~= value then
				instance[property] = value
			end
		end
	end

	local function startScheduler()
		if renderConnection then
			return
		end
		renderConnection = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			-- Property listeners can start or cancel another motion. Iterate a stable set.
			for controller in active do
				table.insert(frameMotions, controller)
			end
			for _, controller in frameMotions do
				if not active[controller] then
					continue
				end
				if not controller.AllowUnparented and not controller.Instance.Parent then
					finish(controller, Enum.PlaybackState.Cancelled)
				elseif now >= controller.StartsAt then
					local progress = controller.Duration == 0 and 1 or math.min((now - controller.StartsAt) / controller.Duration, 1)
					render(controller, progress)
					if progress >= 1 then
						finish(controller, Enum.PlaybackState.Completed)
					end
				end
			end
			table.clear(frameMotions)
			stopWhenIdle()
		end)
	end

	local Controller = {}
	function Controller:Cancel()
		self.Cancelled = true
		finish(self, Enum.PlaybackState.Cancelled)
		stopWhenIdle()
	end

	function Controller:Play()
		if self.Started then
			return
		end
		self.Started = true
		local instance = self.Instance
		local slots = owners[instance]
		if slots then
			for property in self.Goals do
				local previous = slots[property]
				if previous then
					previous:Cancel()
				end
			end
		end
		slots = owners[instance] or {}
		owners[instance] = slots
		for property in self.Goals do
			self.Starts[property] = instance[property]
			slots[property] = self
		end
		self.ThemePaintRevision = Library._ThemePaintRevision
		active[self] = true
		self.StartsAt = os.clock() + self.Delay
		if self.Duration == 0 and self.Delay == 0 then
			render(self, 1)
			finish(self, Enum.PlaybackState.Completed)
		else
			startScheduler()
		end
	end

	local controllerMetatable = {
		__index = function(self, key)
			if key == "Completed" then
				if not self.Signal then
					self.Signal = Instance.new("BindableEvent")
				end
				return self.Signal.Event
			end
			return Controller[key]
		end,
	}

	local function create(instance, goals, duration, delay, spatial, effects, accelerating, onComplete)
		local effectProperties = {}
		for property, goal in goals do
			effectProperties[property] = isEffect(instance, property, goal)
		end
		local enabled = Library.Animations.Enabled ~= false
		return setmetatable({
			Instance = instance,
			Goals = goals,
			Starts = {},
			Duration = enabled and duration or 0,
			Delay = enabled and delay or 0,
			Spatial = spatial,
			Effects = effects,
			EffectProperties = effectProperties,
			Accelerating = accelerating,
			AllowUnparented = instance:IsA("NumberValue"),
			OnComplete = onComplete,
		}, controllerMetatable)
	end

	-- Keep the existing tween call sites and completion API. Elapsed-time indicators still use Roblox's linear clock.
	TweenService = {
		GetValue = function(_, ...)
			return nativeTweenService:GetValue(...)
		end,
		Create = function(_, instance, info, goals)
			if type(info) == "table" and info.ProgressCurve then
				return create(instance, goals, info.Time, 0, info.ProgressCurve, info.ProgressCurve, false, nil)
			end
			if info.EasingStyle == Enum.EasingStyle.Linear or info.RepeatCount ~= 0 or info.Reverses then
				return nativeTweenService:Create(instance, info, goals)
			end
			for _, target in goals do
				local kind = typeof(target)
				if kind ~= "number" and kind ~= "UDim" and kind ~= "UDim2"
					and kind ~= "Vector2" and kind ~= "Vector3" and kind ~= "Color3" and kind ~= "CFrame"
				then
					return nativeTweenService:Create(instance, info, goals)
				end
			end
			local spatial = info.EasingStyle == Enum.EasingStyle.Back and ExpressiveProgress or SpatialProgress
			return create(instance, goals, info.Time, info.DelayTime, spatial, EffectsProgress,
				info.EasingDirection == Enum.EasingDirection.In, nil)
		end,
	}

	-- Existing layout transitions share a bounded spring so rows and scroll positions stay within their bounds.
	BezierTween = function(instance, goals, duration, _previousCurve, onComplete)
		local motion = create(instance, goals, duration, 0, SpatialProgress, EffectsProgress, false, onComplete)
		motion:Play()
		return motion
	end

	SpringTween = function(instance, goals, duration, damping, stiffness, onComplete)
		local curve = MotionCurve(damping, stiffness, duration > 0 and duration or 0.14)
		local motion = create(instance, goals, duration, 0, curve, curve, false, onComplete)
		motion:Play()
		return motion
	end
end

local function RegisterDraggableFrame(frame)
	local entry = { Frame = frame, LayerOwned = true }
	pcall(function()
		frame:SetAttribute("LayerOwnedDraggable", true)
	end)
	table.insert(Library.DraggableFrames, entry)
	frame.Destroying:Once(function()
		for i = #Library.DraggableFrames, 1, -1 do
			if Library.DraggableFrames[i] == entry then
				table.remove(Library.DraggableFrames, i)
				break
			end
		end
	end)
	return entry
end

local function GetDragViewportSize()
	local camera = workspace.CurrentCamera
	if camera then
		return camera.ViewportSize
	end
	return Vector2.new(1920, 1080)
end

local function GetDragSafeInsets()
	return Vector2.new(0, 0), Vector2.new(0, 0)
end

local function frame_scale(frame, scales)
	if scales and scales[frame] then
		return scales[frame]
	end
	if not frame or frame:IsA("ScreenGui") then
		return 1
	end
	local scale = frame_scale(frame.Parent, scales)
	if frame:IsA("GuiObject") and frame:FindFirstChildOfClass("UIScale") then
		for _, child in frame:GetChildren() do
			if child:IsA("UIScale") then
				scale *= child.Scale
			end
		end
	end
	if scales then
		scales[frame] = scale
	end
	return scale
end

local function GetFrameOffsetScale(frame, scales)
	return math.max(math.abs(frame_scale(frame and frame.Parent, scales)), 0.0001)
end

local function GetFrameRenderScale(frame, scales)
	return math.max(math.abs(frame_scale(frame, scales)), 0.0001)
end

local function ScreenPixelsToOffsets(frame, pixels, knownPositionScale)
	local scale = knownPositionScale or GetFrameOffsetScale(frame)
	return pixels / math.max(math.abs(scale), 0.0001)
end

local function GetRenderedOffsetSize(frame, knownRenderScale)
	if frame and frame:IsA("GuiObject") then
		local absolute = frame.AbsoluteSize
		if absolute.X > 0 and absolute.Y > 0 then
			return absolute
		end

		if frame.Size.X.Scale == 0 and frame.Size.Y.Scale == 0 then
			local scale = knownRenderScale or GetFrameRenderScale(frame)
			return Vector2.new(math.abs(frame.Size.X.Offset) * scale, math.abs(frame.Size.Y.Offset) * scale)
		end
	end
	return Vector2.new(0, 0)
end

local function GetFrameViewportRect(_frame)
	local insetTopLeft = Vector2.new(0, 0)
	pcall(function()
		local topLeft = GuiService:GetGuiInset()
		if typeof(topLeft) == "Vector2" then
			insetTopLeft = topLeft
		end
	end)
	return -insetTopLeft, GetDragViewportSize()
end

local function ClampRectToViewport(pos, size, margin, viewport, viewportOrigin)
	margin = margin or LAYER_DRAG_MARGIN
	viewport = viewport or GetDragViewportSize()
	viewportOrigin = viewportOrigin or Vector2.new(0, 0)
	local topLeft, bottomRight = GetDragSafeInsets()

	local minX = viewportOrigin.X + topLeft.X + margin
	local minY = viewportOrigin.Y + topLeft.Y + margin
	local safeRight = viewportOrigin.X + viewport.X - bottomRight.X - margin
	local safeBottom = viewportOrigin.Y + viewport.Y - bottomRight.Y - margin
	local maxX = safeRight - size.X
	local maxY = safeBottom - size.Y
	local availableX = math.max(0, safeRight - minX)
	local availableY = math.max(0, safeBottom - minY)

	if size.X > availableX then
		maxX = minX
	end
	if size.Y > availableY then
		maxY = minY
	end

	return Vector2.new(
		math.clamp(pos.X, math.min(minX, maxX), math.max(minX, maxX)),
		math.clamp(pos.Y, math.min(minY, maxY), math.max(minY, maxY))
	)
end

local function GetDockedPlayerExtension(frame)
	local menu = Library.PlayerMenuApi
	if not menu or not menu.Open or menu.AnchorWindow == nil then
		return Vector2.new(0, 0)
	end
	local anchorFrame = menu.AnchorWindow.Main
	if anchorFrame ~= frame or not menu.Frame or not menu.Frame.Parent then
		return Vector2.new(0, 0)
	end

	local panelSize = GetRenderedOffsetSize(menu.Frame)
	local frameSize = GetRenderedOffsetSize(frame)
	local gap = tonumber(menu.DockGap) or 10
	return Vector2.new(gap + panelSize.X, math.max(0, panelSize.Y - frameSize.Y))
end

local function ClampFrameGroupToViewport(frame, pos, size, margin, viewport, viewportOrigin)
	local extension = GetDockedPlayerExtension(frame)
	local groupSize = Vector2.new(size.X + extension.X, size.Y + extension.Y)
	return ClampRectToViewport(pos, groupSize, margin, viewport, viewportOrigin)
end

local function ClampRenderedFrame(frame)
	if not frame or not frame.Parent then
		return
	end
	local current = frame.AbsolutePosition
	local viewportOrigin, viewportSize = GetFrameViewportRect(frame)
	local renderedSize = GetRenderedOffsetSize(frame)
	local clamped =
		ClampFrameGroupToViewport(frame, current, renderedSize, LAYER_DRAG_MARGIN, viewportSize, viewportOrigin)
	local correctionPixels = clamped - current
	if math.abs(correctionPixels.X) < 0.05 and math.abs(correctionPixels.Y) < 0.05 then
		return
	end
	local correctionOffsets = ScreenPixelsToOffsets(frame, correctionPixels)
	frame.Position = UDim2.new(
		frame.Position.X.Scale,
		frame.Position.X.Offset + correctionOffsets.X,
		frame.Position.Y.Scale,
		frame.Position.Y.Offset + correctionOffsets.Y
	)
end

local function ClampRenderedFrameNextFrame(frame)
	if not frame or not frame.Parent then
		return
	end
	task.defer(function()
		if not frame.Parent then
			return
		end
		RunService.RenderStepped:Wait()
		if frame.Parent then
			ClampRenderedFrame(frame)
		end
	end)
end

local function RaiseLayerFrame(frame)
	local screen = frame and frame:FindFirstAncestorOfClass("ScreenGui")
	if not screen then
		return
	end

	local linkedPlayerScreen
	local linkedWindow
	local playerMenu = Library.PlayerMenuApi
	if playerMenu and playerMenu.Open and playerMenu.HostVisible ~= false and playerMenu.AnchorWindow then
		local anchorFrame = playerMenu.AnchorWindow.Main
		if anchorFrame == frame then
			linkedPlayerScreen = playerMenu.Gui
			linkedWindow = playerMenu.AnchorWindow
		end
	end

	local mainHasForegroundFloat = false
	if linkedWindow and type(linkedWindow) == "table" and linkedWindow.FloatStack then
		mainHasForegroundFloat = #linkedWindow.FloatStack > 0
	end
	local cursorGui = Library.CursorGui
	local reserveCursorLayer = cursorGui and cursorGui.Parent and cursorGui.Enabled
	local foregroundOrder = reserveCursorLayer and (MAX_DISPLAY_ORDER - 1) or MAX_DISPLAY_ORDER

	local seen = {}
	for _, entry in Library.DraggableFrames do
		local other = entry.Frame
		local otherScreen = other and other:FindFirstAncestorOfClass("ScreenGui")
		if otherScreen and not seen[otherScreen] then
			seen[otherScreen] = true
			if otherScreen ~= screen and otherScreen ~= linkedPlayerScreen then
				pcall(function()
					otherScreen.DisplayOrder = MAX_DISPLAY_ORDER - 3
				end)
			end
		end
	end

	if playerMenu and playerMenu.Gui and playerMenu.Gui.Parent and playerMenu.Gui ~= linkedPlayerScreen then
		pcall(function()
			playerMenu.Gui.DisplayOrder = MAX_DISPLAY_ORDER - 3
		end)
	end

	if linkedPlayerScreen and linkedPlayerScreen.Parent then
		pcall(function()
			if mainHasForegroundFloat then
				screen.DisplayOrder = foregroundOrder
				linkedPlayerScreen.DisplayOrder = foregroundOrder - 1
			else
				screen.DisplayOrder = foregroundOrder - 1
				linkedPlayerScreen.DisplayOrder = foregroundOrder
			end
		end)
	else
		pcall(function()
			screen.DisplayOrder = foregroundOrder
		end)
	end
	if reserveCursorLayer then
		pcall(function()
			cursorGui.DisplayOrder = MAX_DISPLAY_ORDER
		end)
	end

	for _, activeScreen in { screen, linkedPlayerScreen } do
		if activeScreen and activeScreen.Parent then
			pcall(function()
				activeScreen.IgnoreGuiInset = true
				activeScreen.OnTopOfCoreBlur = true
			end)
		end
	end
end

local function ScreenVector2(value)
	if typeof(value) == "Vector2" then
		return value
	end
	if typeof(value) == "Vector3" then
		return Vector2.new(value.X, value.Y)
	end
	return Vector2.new(0, 0)
end

local function DragTargetPosition(
	frame,
	startPosition,
	startAbsolute,
	startInput,
	inputPosition,
	knownScale,
	dragMetrics
)
	startInput = ScreenVector2(startInput)
	inputPosition = ScreenVector2(inputPosition)
	local deltaPixels = inputPosition - startInput
	local desiredAbsolute = startAbsolute + deltaPixels
	local viewportOrigin, viewportSize, groupSize
	if dragMetrics then
		viewportOrigin = dragMetrics.ViewportOrigin
		viewportSize = dragMetrics.ViewportSize
		groupSize = dragMetrics.GroupSize
	else
		viewportOrigin, viewportSize = GetFrameViewportRect(frame)
		groupSize = GetRenderedOffsetSize(frame, knownScale) + GetDockedPlayerExtension(frame)
	end
	local clampedAbsolute =
		ClampRectToViewport(desiredAbsolute, groupSize, LAYER_DRAG_MARGIN, viewportSize, viewportOrigin)
	local appliedOffsets = ScreenPixelsToOffsets(frame, clampedAbsolute - startAbsolute, knownScale)
	return UDim2.new(
		startPosition.X.Scale,
		startPosition.X.Offset + appliedOffsets.X,
		startPosition.Y.Scale,
		startPosition.Y.Offset + appliedOffsets.Y
	)
end

local function RestoreCursorFromPlayerMenu()
	local cursorGui = Library.CursorGui
	local cursorHolder = Library.CursorHolder
	pcall(function()
		if cursorHolder and cursorGui and cursorHolder.Parent ~= cursorGui then
			cursorHolder.Parent = cursorGui
		end
		if cursorHolder then
			cursorHolder.ZIndex = 1
		end
		if cursorGui and cursorGui.Parent then
			cursorGui.DisplayOrder = MAX_DISPLAY_ORDER
		end
	end)
end

local function BeginCursorDrag()
	local cursorGui = Library.CursorGui
	pcall(function()
		if cursorGui and cursorGui.Parent then
			cursorGui.DisplayOrder = MAX_DISPLAY_ORDER
		end
	end)
	if Library.CursorFollow then
		Library.CursorFollow()
	end
end

local function AttachSmoothFrameDrag(frame, handle, onStart, canStart, onStop, onStep, directUpdate)
	if not frame or not handle then
		return nil
	end

	handle.Active = true
	local detector = New("UIDragDetector", {
		DragStyle = Enum.UIDragDetectorDragStyle.TranslatePlane,
		ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset,
		Parent = handle,
	})
	RegisterDraggableFrame(frame)

	local dragging = false
	local released = false
	local enabled = true
	local startInput
	local startPosition
	local startAbsolute
	local dragScale = 1
	local dragMetrics
	local targetPosition = frame.Position
	local renderConnection
	local renderElapsed = 0
	local stepElapsed = 0

	local function stopRender()
		if renderConnection then
			renderConnection:Disconnect()
			renderConnection = nil
		end
	end

	local function finishDrag()
		if not dragging then
			stopRender()
			return
		end

		targetPosition = frame.Position
		dragging = false
		released = false
		stopRender()
		startInput = nil
		startPosition = nil
		startAbsolute = nil
		dragMetrics = nil
		if onStop then
			pcall(onStop)
		end
	end

	Track(detector.DragStart:Connect(function(inputPosition)
		if not enabled or not IsInteractive(handle) then
			return
		end
		if canStart and canStart() == false then
			return
		end

		finishDrag()
		dragging = true
		startInput = ScreenVector2(inputPosition)
		startPosition = frame.Position
		startAbsolute = frame.AbsolutePosition
		dragScale = GetFrameOffsetScale(frame)
		RaiseLayerFrame(frame)
		if onStart then
			onStart()
		end

		local viewportOrigin, viewportSize = GetFrameViewportRect(frame)
		local renderedSize = GetRenderedOffsetSize(frame, dragScale)
		if directUpdate then
			dragMetrics = {
				ViewportOrigin = viewportOrigin,
				ViewportSize = viewportSize,
				GroupSize = renderedSize + GetDockedPlayerExtension(frame),
			}
		end
		local clampedStart = ClampFrameGroupToViewport(
			frame,
			startAbsolute,
			renderedSize,
			LAYER_DRAG_MARGIN,
			viewportSize,
			viewportOrigin
		)
		local correctionOffsets = ScreenPixelsToOffsets(frame, clampedStart - startAbsolute, dragScale)
		targetPosition = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + correctionOffsets.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + correctionOffsets.Y
		)

		stopRender()
		if directUpdate then
			frame.Position = targetPosition
			if onStep then
				onStep()
			end
		else
			renderElapsed = 0
			stepElapsed = 0
			renderConnection = RunService.RenderStepped:Connect(function(dt)
				if not dragging or not frame.Parent then
					stopRender()
					return
				end
				renderElapsed = renderElapsed + math.max(dt, 0)
				if renderElapsed < (1 / 120) then
					return
				end
				local stepDt = renderElapsed
				renderElapsed = 0
				local nextPosition = LerpUDim2(frame.Position, targetPosition, 1 - math.exp(-stepDt * 34))
				local absoluteSize = frame.AbsoluteSize
				local remainingX = math.abs(nextPosition.X.Offset - targetPosition.X.Offset)
					+ math.abs(nextPosition.X.Scale - targetPosition.X.Scale) * absoluteSize.X
				local remainingY = math.abs(nextPosition.Y.Offset - targetPosition.Y.Offset)
					+ math.abs(nextPosition.Y.Scale - targetPosition.Y.Scale) * absoluteSize.Y
				if remainingX <= 0.1 and remainingY <= 0.1 then
					nextPosition = targetPosition
				end
				const previous = frame.Position
				if previous ~= nextPosition then
					frame.Position = nextPosition
					if onStep then
						stepElapsed = stepElapsed + stepDt
						if stepElapsed >= (1 / 90) or nextPosition == targetPosition then
							stepElapsed = 0
							onStep()
						end
					end
				end
				-- Offsets are integers, so the last pixels can stop moving before they reach the target.
				if released and (frame.Position == targetPosition or frame.Position == previous) then
					frame.Position = targetPosition
					finishDrag()
				end
			end)
		end
	end))

	Track(detector.DragContinue:Connect(function(inputPosition)
		if not dragging or not startInput or not startPosition or not startAbsolute then
			return
		end
		targetPosition = DragTargetPosition(
			frame,
			startPosition,
			startAbsolute,
			startInput,
			ScreenVector2(inputPosition),
			dragScale,
			directUpdate and dragMetrics or nil
		)
		if directUpdate then
			frame.Position = targetPosition
			if onStep then
				onStep()
			end
		end
	end))

	Track(detector.DragEnd:Connect(function(_inputPosition)
		if renderConnection then
			released = true
		else
			finishDrag()
		end
	end))

	local controller = { Detector = detector }
	function controller:SetEnabled(state)
		enabled = state ~= false
		pcall(function()
			detector.Enabled = enabled
		end)
		if not enabled then
			finishDrag()
		end
		return self
	end
	function controller:Cancel()
		finishDrag()
		return self
	end
	return controller
end

local function ToHex(color, alpha)
	return string.format(
		"#%02X%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
		math.floor(math.clamp(alpha or 1, 0, 1) * 255 + 0.5)
	)
end

local function FromHex(text)
	if typeof(text) == "Color3" then
		return text, 1
	end
	if type(text) ~= "string" then
		return nil
	end
	local hex = string.gsub(string.gsub(text, "#", ""), "%s", "")
	if #hex ~= 6 and #hex ~= 8 then
		return nil
	end
	local r = tonumber(string.sub(hex, 1, 2), 16)
	local g = tonumber(string.sub(hex, 3, 4), 16)
	local b = tonumber(string.sub(hex, 5, 6), 16)
	if not r or not g or not b then
		return nil
	end
	local a = 255
	if #hex == 8 then
		a = tonumber(string.sub(hex, 7, 8), 16) or 255
	end
	return Color3.fromRGB(r, g, b), a / 255
end

local HUE_SEQUENCE = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
	ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
	ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
	ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
	ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
	ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
})

local icon_manager, icon_load_attempted

function Library:PreloadIcons()
	if not icon_load_attempted then
		icon_load_attempted = true
		local manager = self:LoadAddon("Icons")
		if type(manager) == "table" and type(manager.GetIcon) == "function" then
			icon_manager = manager
		end
	end
	return icon_manager
end

function Library:GetIcon(name)
	local manager = self:PreloadIcons()
	return manager and manager:GetIcon(name)
end

local function ResolveIcon(icon)
	if type(icon) == "number" and icon > 0 then
		return "rbxassetid://" .. icon
	end
	if type(icon) ~= "string" or icon == "" then
		return nil
	end
	if string.find(icon, "rbxassetid://") == 1 or string.find(icon, "rbxasset://") == 1 then
		return icon
	end

	local asset_id = Library:GetIcon(icon)
	return asset_id and ("rbxassetid://" .. asset_id)
end

local function StyleColor(style, fallback)
	if typeof(style) == "Color3" then
		return style
	end
	if type(style) ~= "string" then
		return fallback
	end
	style = string.lower(style)
	if style == "normal" or style == "text" then
		return Theme.Text
	end
	if style == "dim" or style == "muted" then
		return Theme.TextDim
	end
	if style == "bright" or style == "title" then
		return Theme.TextBright
	end
	if style == "warning" or style == "warn" or style == "yellow" then
		return Theme.TextMarked
	end
	if style == "danger" or style == "error" or style == "red" then
		return Theme.Danger
	end
	if style == "success" or style == "green" then
		return Theme.TextCode
	end
	if style == "accent" or style == "pink" then
		return Theme.Accent
	end
	return fallback
end

local function Disableable(api, parts, opts)
	api.Enabled = true

	function api:SetEnabled(state)
		state = state ~= false
		self.Enabled = state
		for _, inst in parts do
			pcall(function()
				if inst:IsA("UIStroke") then
					SetVisual(inst, "Transparency", state and 0 or 0.7)
				elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
					SetVisual(inst, "ImageTransparency", state and 0 or 0.6)
				else
					SetVisual(inst, "TextTransparency", state and 0 or 0.6)
					if inst:IsA("TextBox") then
						SetVisual(inst, "TextEditable", state)
					end
				end
			end)
		end
		return self
	end

	function api:SetDisabled(state)
		return self:SetEnabled(not state)
	end

	if opts and opts.Disabled then
		api:SetEnabled(false)
	end
	return api
end

local function LabelColor(opts, fallback)
	if typeof(opts.Color) == "Color3" then
		return opts.Color, true
	end
	local styled = StyleColor(opts.Style, nil)
	if styled then
		return styled, true
	end
	return fallback, false
end

local function FlagOf(opts, owner)
	local explicit = opts.Flag ~= nil
	local flag = opts.Flag
	if flag == nil then
		flag = opts.Text
	end
	if flag == false then
		return nil
	end
	if not explicit and flag ~= nil and owner and owner.FlagPrefix then
		flag = tostring(owner.FlagPrefix) .. tostring(flag)
	end
	return flag
end

local BuildColorPicker, ColorSwatch
local ColorClipboard = nil

local Elements = {}
Elements.__index = Elements

local function NewContainer(window, frame, float, flagPrefix)
	return setmetatable({ Window = window, Container = frame, Float = float, FlagPrefix = flagPrefix }, Elements)
end

function Elements:Image(opts)
	opts = opts or {}

	local height = opts.Height or 120
	local holder = New("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = self.Container,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(holder, opts.Corner or 6)
	if opts.Border ~= false then
		Stroke(holder, Theme.Border)
	end

	local image = New("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = opts.Image or "",
		ScaleType = opts.ScaleType or Enum.ScaleType.Crop,
		Parent = holder,
	})

	local api = { Instance = holder, Image = image }

	function api:Set(asset)
		image.Image = tostring(asset or "")
		return self
	end

	function api:SetUser(userId, thumbType, size)
		task.spawn(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(
					tonumber(userId) or 0,
					thumbType or Enum.ThumbnailType.HeadShot,
					size or Enum.ThumbnailSize.Size150x150
				)
			end)
			if ok and content then
				image.Image = content
			end
		end)
		return self
	end

	function api:SetHeight(value)
		holder.Size = UDim2.new(1, 0, 0, value)
		return self
	end

	if opts.UserId then
		api:SetUser(opts.UserId)
	end
	return api
end

function Elements:Table(opts)
	opts = opts or {}

	local columns = opts.Columns or { "column" }
	local count = math.max(#columns, 1)
	local maxRows = opts.MaxRows or 12
	local rowHeight = opts.RowHeight or 18

	local block = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	List(block, 4)

	local function buildRow(parent, order)
		local row = New("Frame", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = parent,
		})
		local cells = {}
		for index = 1, count do
			local cell = Label(row, "", Theme.Text, Theme.TextSize - 1)
			cell.Position = UDim2.fromScale((index - 1) / count, 0)
			cell.Size = UDim2.new(1 / count, -6, 1, 0)
			cell.TextTruncate = Enum.TextTruncate.AtEnd
			if index > 1 and opts.AlignRight then
				cell.TextXAlignment = Enum.TextXAlignment.Right
			end
			cells[index] = cell
		end
		return row, cells
	end

	local headerCells
	if opts.Header ~= false then
		local header
		header, headerCells = buildRow(block, 1)
		for index, cell in headerCells do
			cell.Text = tostring(columns[index] or "")
			cell.TextColor3 = Theme.TextDim
			TagInstance(cell, { TextColor3 = "TextDim" })
		end

		New("Frame", {
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Theme.BorderSoft,
			BorderSizePixel = 0,
			LayoutOrder = 2,
			Parent = block,
			ThemeTag = { BackgroundColor3 = "BorderSoft" },
		})
	end

	local body = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = block,
	})
	List(body, 2)

	local empty = Label(block, opts.EmptyText or "no data", Theme.TextDim, Theme.TextSize - 1)
	empty.Size = UDim2.new(1, 0, 0, rowHeight)
	empty.LayoutOrder = 4

	local rows = {}
	for index = 1, maxRows do
		local row, cells = buildRow(body, index)
		row.Visible = false
		rows[index] = { Frame = row, Cells = cells }
	end

	local api = { Instance = block, Rows = rows }

	function api:SetRows(data)
		data = data or {}
		local shown = 0

		for index, row in rows do
			local entry = data[index]
			if entry then
				shown = shown + 1
				row.Frame.Visible = true
				for cellIndex, cell in row.Cells do
					local value = entry[cellIndex]
					cell.Text = value ~= nil and tostring(value) or ""
					local color = entry.Color or (entry.Colors and entry.Colors[cellIndex])
					if typeof(color) == "Color3" then
						cell.TextColor3 = color
					elseif entry.Style then
						cell.TextColor3 = StyleColor(entry.Style, Theme.Text)
					end
				end
			else
				row.Frame.Visible = false
			end
		end

		empty.Visible = shown == 0
		if headerCells then
			for _, cell in headerCells do
				cell.Visible = shown > 0 or opts.KeepHeader == true
			end
		end
		return shown
	end

	function api:Clear()
		return self:SetRows({})
	end

	api:SetRows(opts.Rows)
	return api
end

function Elements:Divider()
	local d = New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.BorderSoft,
		BorderSizePixel = 0,
		Parent = self.Container,
		ThemeTag = { BackgroundColor3 = "BorderSoft" },
	})
	return d
end

local function SnapIconSize(requested)
	requested = math.max(tonumber(requested) or 16, 1)
	if requested <= 13 then
		return 12
	end
	if requested <= 19 then
		return 16
	end
	if requested <= 27 then
		return 24
	end
	if requested <= 39 then
		return 32
	end
	if requested <= 55 then
		return 48
	end
	if requested <= 79 then
		return 64
	end
	if requested <= 111 then
		return 96
	end
	if requested <= 159 then
		return 128
	end
	return 256
end

local function raster_icon(paths, size, tight, layer_opacities, samples)
	local resolution = size * samples
	local scale = resolution / (tight and 248 or 256)
	local inset = tight and 8 or 0
	local sample_mask = buffer.create(resolution * resolution)

	for index, path in paths do
		local opacity = layer_opacities and layer_opacities[index] or 255
		local rows = table.create(resolution)
		for _, contour in path do
			local previous = #contour - 1
			for index = 1, #contour, 2 do
				local ax = contour[previous] - inset
				local ay = contour[previous + 1]
				local bx = contour[index] - inset
				local by = contour[index + 1]
				local dy = by - ay
				if dy ~= 0 then
					local start_row = math.max(0, math.ceil(math.min(ay, by) * scale - 0.5))
					local end_row = math.min(resolution, math.ceil(math.max(ay, by) * scale - 0.5))
					for y = start_row, end_row - 1 do
						local crossing = ax + ((y + 0.5) / scale - ay) * (bx - ax) / dy
						local sample_x = math.clamp(math.ceil(crossing * scale - 0.5), 0, resolution)
						local row = rows[y + 1]
						if not row then
							row = {}
							rows[y + 1] = row
						end
						table.insert(row, sample_x * 2 + (dy > 0 and 1 or 0))
					end
				end
				previous = index
			end
		end

		for y, row in rows do
			table.sort(row)
			local winding, previous_x = 0, 0
			local start = (y - 1) * resolution
			for _, crossing in row do
				local x = math.floor(crossing / 2)
				if winding ~= 0 then
					for column = previous_x, x - 1 do
						buffer.writeu8(sample_mask, start + column, opacity)
					end
				end
				winding += crossing % 2 == 1 and 1 or -1
				previous_x = x
			end
		end
	end

	local pixels = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local coverage = 0
			for row = 0, samples - 1 do
				local start = (y * samples + row) * resolution + x * samples
				for column = 0, samples - 1 do
					coverage += buffer.readu8(sample_mask, start + column)
				end
			end
			local alpha = math.round(coverage / (samples * samples))
			buffer.writeu32(pixels, (y * size + x) * 4, 0xFFFFFF + alpha * 0x1000000)
		end
	end
	return pixels
end

local editable_icons = {}
local editable_images = {}
local editable_unavailable = false
local asset_service

local function get_editable_icon(asset, paths, size, tight, layer_opacities)
	local sizes = editable_icons[asset]
	if not sizes then
		sizes = {}
		editable_icons[asset] = sizes
	end
	if sizes[size] then
		return sizes[size]
	end
	if editable_unavailable then
		return nil
	end

	local dimensions = Vector2.new(size, size)
	local editable
	local ok, content = pcall(function()
		asset_service = asset_service or game:GetService("AssetService")
		editable = asset_service:CreateEditableImage({ Size = dimensions })
		if not editable then
			return nil
		end
		editable:WritePixelsBuffer(Vector2.zero, dimensions, raster_icon(paths, size, tight, layer_opacities,
			asset:sub(1, 8) == "symbols-" and 2 or 4))
		return Content.fromObject(editable)
	end)
	if not ok then
		if editable then
			editable:Destroy()
		end
		editable_unavailable = true
		return nil
	end
	if not content then
		return nil
	end

	if #editable_images == 0 then
		Library:OnUnload(function()
			table.clear(editable_icons)
			for _, image in editable_images do
				image:Destroy()
			end
			table.clear(editable_images)
		end)
	end
	table.insert(editable_images, editable)
	sizes[size] = content
	return content
end

local function attach_editable_icon(icon, asset, paths, tight, layer_opacities, cacheKey, rasterReference)
	if editable_unavailable then
		return
	end
	if not paths then
		local manager = Library:PreloadIcons()
		if not manager or type(manager.GetVector) ~= "function" then
			return
		end
		paths, tight = manager:GetVector(asset)
	end
	if not paths then
		return
	end
	local symbol = cacheKey and cacheKey:sub(1, 8) == "symbols-"
	local reference = rasterReference or icon
	local referenceRatio = rasterReference and icon.Size.Y.Offset / math.max(reference.Size.Y.Offset, 1)
	local last_size
	local scheduled = false
	local rendered = false
	local function schedule()
		if scheduled or editable_unavailable then
			return
		end
		scheduled = true
		task.defer(function()
			scheduled = false
			if Library.Destroyed or not icon.Parent or editable_unavailable then
				return
			end
			local bounds = reference.AbsoluteSize
			local width = referenceRatio and bounds.Y * referenceRatio or math.min(bounds.X, bounds.Y)
			if width <= 0 then
				return
			end
			-- Keep symbols sharp at fractional UI scales and reuse the same texture through small size changes.
			local size = symbol and math.clamp(math.ceil(width / 4) * 8, 24, 80)
				or math.clamp(math.round(width), 8, 36)
			if size == last_size then
				return
			end
			last_size = size
			local content = get_editable_icon(cacheKey or asset, paths, size, tight, layer_opacities)
			if content then
				local ok = pcall(function()
					icon.ImageContent = content
				end)
				if ok then
					rendered = true
					return
				end
			end
			if rendered then
				icon.Image = asset
				rendered = false
			end
		end)
	end
	local connection = reference:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
	if rasterReference then
		icon.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	schedule()
end

-- Rounded silhouettes drawn for the 16-pixel navigation and options slots.
local roundedIconPaths = {
	keybind = { {
			{
				112, 52, 126, 64, 134, 79, 136, 96, 134, 112, 201, 157,
				207, 164, 212, 181, 211, 186, 205, 189, 190, 189, 185, 188,
				173, 180, 168, 181, 164, 187, 160, 188, 149, 181, 148, 177,
				153, 170, 152, 166, 143, 160, 139, 161, 136, 165, 132, 165,
				122, 159, 121, 155, 125, 148, 114, 140, 101, 147, 83, 151,
				67, 148, 51, 141, 38, 129, 30, 115, 26, 98, 29, 82,
				37, 66, 48, 54, 62, 45, 79, 42, 95, 44,
			},
			{
				99, 99, 99, 91, 96, 84, 90, 78, 83, 75, 75, 75,
				68, 78, 63, 84, 59, 91, 59, 99, 62, 106, 68, 112,
				75, 115, 83, 115, 90, 112, 96, 106,
			},
	} },
	zap = { {
			{
				149, 22, 143, 23, 138, 26, 132, 33, 56, 131, 52, 137, 54, 141, 61, 142, 98, 142,
				105, 143, 109, 148, 110, 156, 100, 220, 100, 227, 103, 228, 108, 224, 203, 119, 206, 114,
				205, 110, 198, 109, 161, 109, 153, 107, 149, 102, 149, 95, 159, 37, 159, 29, 157, 24,
				153, 22,
			},
	} },
	["wand-sparkles"] = { {
			{
				21, 63, 25, 46, 35, 36, 52, 33, 204, 33, 221, 36, 231, 46, 235, 63, 235, 155,
				231, 172, 221, 183, 204, 186, 52, 186, 35, 183, 25, 172, 21, 155,
			},
			{
				48, 146, 50, 154, 54, 158, 62, 160, 194, 160, 202, 158, 206, 154, 208, 146, 208, 73,
				206, 65, 202, 60, 194, 59, 62, 59, 54, 60, 50, 65, 48, 73,
			},
			{
				75, 208, 76, 202, 80, 199, 87, 198, 169, 198, 176, 199, 180, 202, 181, 208, 181, 213,
				180, 219, 176, 222, 169, 223, 87, 223, 80, 222, 76, 219, 75, 213,
			},
	} },
	["move-3d"] = { {
			{
				121, 27, 126, 24, 130, 24, 135, 27, 168, 63, 171, 67, 170, 70, 165, 70, 153, 70,
				147, 71, 144, 75, 143, 80, 143, 103, 144, 109, 147, 112, 153, 113, 176, 113, 181, 112,
				185, 109, 186, 103, 186, 91, 186, 86, 189, 85, 193, 88, 229, 121, 232, 126, 232, 130,
				229, 135, 193, 168, 189, 171, 186, 170, 186, 165, 186, 153, 185, 147, 181, 144, 176, 143,
				153, 143, 147, 144, 144, 147, 143, 153, 143, 176, 144, 181, 147, 185, 153, 186, 165, 186,
				170, 186, 171, 189, 168, 193, 135, 229, 130, 232, 126, 232, 121, 229, 88, 193, 85, 189,
				86, 186, 91, 186, 103, 186, 109, 185, 112, 181, 113, 176, 113, 153, 112, 147, 109, 144,
				103, 143, 80, 143, 75, 144, 71, 147, 70, 153, 70, 165, 70, 170, 67, 171, 63, 168,
				27, 135, 24, 130, 24, 126, 27, 121, 63, 88, 67, 85, 70, 86, 70, 91, 70, 103,
				71, 109, 75, 112, 80, 113, 103, 113, 109, 112, 112, 109, 113, 103, 113, 80, 112, 75,
				109, 71, 103, 70, 91, 70, 86, 70, 85, 67, 88, 63,
			},
	} },
	boxes = { {
			{
				61, 68, 96, 68, 92, 64, 90, 59, 89, 54, 90, 50, 94, 37, 102, 27, 114, 21,
				128, 19, 142, 21, 154, 27, 162, 37, 166, 50, 167, 55, 166, 60, 164, 64, 160, 68,
				196, 68, 206, 70, 213, 74, 217, 81, 219, 92, 219, 112, 214, 109, 208, 107, 202, 106,
				196, 107, 182, 110, 171, 118, 164, 130, 162, 144, 165, 159, 172, 171, 183, 179, 197, 181,
				203, 181, 209, 180, 214, 177, 219, 174, 219, 209, 217, 220, 213, 228, 205, 233, 195, 235,
				61, 235, 51, 233, 43, 229, 39, 221, 37, 210, 37, 92, 39, 81, 43, 74, 51, 70,
			},
	} },
	["gear-six"] = { {
			{
				23, 74, 25, 69, 29, 66, 35, 65, 221, 65, 227, 66, 231, 69, 233, 74, 233, 79,
				231, 84, 227, 88, 221, 89, 35, 89, 29, 88, 25, 84, 23, 79,
			},
			{
				75, 57, 77, 46, 82, 39, 92, 37, 102, 37, 112, 39, 118, 46, 119, 57, 119, 97,
				118, 108, 112, 114, 102, 116, 92, 116, 82, 114, 77, 108, 75, 97,
			},
			{
				23, 177, 25, 172, 29, 168, 35, 167, 221, 167, 227, 168, 231, 172, 233, 177, 233, 182,
				231, 187, 227, 190, 221, 191, 35, 191, 29, 190, 25, 187, 23, 182,
			},
			{
				139, 159, 141, 148, 146, 142, 156, 140, 166, 140, 176, 142, 182, 148, 183, 159, 183, 199,
				182, 210, 176, 217, 166, 219, 156, 219, 146, 217, 141, 210, 139, 199,
			},
	} },
	options = { {
			{
				74, 128, 72, 137, 66, 145, 57, 149, 47, 149, 39, 145, 33, 137, 31, 128, 33, 119,
				39, 111, 47, 107, 57, 107, 66, 111, 72, 119,
			},
			{
				150, 128, 148, 137, 142, 145, 133, 149, 123, 149, 114, 145, 108, 137, 106, 128, 108, 119,
				114, 111, 123, 107, 133, 107, 142, 111, 148, 119,
			},
			{
				225, 128, 223, 137, 217, 145, 209, 149, 199, 149, 190, 145, 184, 137, 182, 128, 184, 119,
				190, 111, 199, 107, 209, 107, 217, 111, 223, 119,
			},
	} },
}

function Library:_GetHeroicon(name, fill)
	local manager = self:PreloadIcons()
	if manager and type(manager.GetHeroicon) == "function" then
		return manager:GetHeroicon(name, fill)
	end
	return nil
end

local function AttachIcon(parent, icon, color, size, roundedName, rasterReference)
	size = SnapIconSize(size)
	local paths, cacheKey = Library:_GetHeroicon(roundedName or icon)
	if not paths and roundedName then
		paths, cacheKey = Library:_GetHeroicon(icon)
	end
	if not paths and roundedName then
		paths = roundedIconPaths[roundedName]
		cacheKey = paths and ("layer-rounded-" .. roundedName) or nil
	end
	local asset = ResolveIcon(icon) or ""
	if asset == "" and not paths then
		return nil
	end
	local image = New("ImageLabel", {
		Size = UDim2.fromOffset(size, size),
		Position = UDim2.fromOffset(0, 1),
		BackgroundTransparency = 1,
		Image = asset,
		ImageColor3 = color,
		Parent = parent,
	})
	attach_editable_icon(image, asset, paths, nil, nil, cacheKey, rasterReference)
	return image
end

function Elements:Label(text, opts)
	if typeof(opts) == "Color3" then
		opts = { Color = opts }
	end
	opts = opts or {}
	local color = opts.Color or StyleColor(opts.Style, Theme.TextDim)

	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Container,
	})

	local icon = AttachIcon(row, opts.Icon, color, 14)
	local inset = icon and 20 or 0

	local l = Label(row, tostring(text or ""), color, opts.TextSize, opts.Font)
	l.Position = UDim2.fromOffset(inset, 0)
	local wrap = opts.Wrap == true or opts.TextWrapped == true or opts.Multiline == true
	if wrap then
		l.Size = UDim2.new(1, -inset, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.TextWrapped = true
		l.TextYAlignment = Enum.TextYAlignment.Top
	else
		row.Size = UDim2.new(1, 0, 0, 18)
		row.AutomaticSize = Enum.AutomaticSize.None
		l.Size = UDim2.new(1, -inset, 1, 0)
		l.AutomaticSize = Enum.AutomaticSize.None
		l.TextWrapped = false
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.TextYAlignment = Enum.TextYAlignment.Center
	end

	local api = { Instance = row, Text = l, Icon = icon }

	local function syncVisibility()
		if opts.KeepSpace then
			return
		end
		row.Visible = l.Text ~= ""
	end

	function api:Set(value)
		l.Text = tostring(value or "")
		syncVisibility()
	end
	function api:SetColor(c)
		local themeKey = typeof(c) == "Color3" and ThemeIndex[tostring(c)] or nil

		if themeKey then
			Library:Tag(l, { TextColor3 = themeKey })
		else
			Library:Tag(l, { TextColor3 = false })
		end
		l.TextColor3 = c

		if icon then
			if themeKey then
				Library:Tag(icon, { ImageColor3 = themeKey })
			else
				Library:Tag(icon, { ImageColor3 = false })
			end
			icon.ImageColor3 = c
		end
	end
	function api:SetStyle(style)
		api:SetColor(StyleColor(style, Theme.TextDim))
	end

	syncVisibility()
	return api
end

function Elements:Paragraph(opts)
	opts = opts or {}
	local accent = StyleColor(opts.Style, Theme.TextBright)
	local styled = type(opts.Style) == "string" and string.lower(opts.Style) ~= "normal"

	local card = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Group,
		BorderSizePixel = 0,
		Parent = self.Container,
		ThemeTag = { BackgroundColor3 = "Group" },
	})
	Corner(card, 14)
	local stroke = Stroke(card, styled and accent or Theme.GroupBorder, 1, styled and 0.55 or 1)
	Pad(card, 10, 12)

	local inner = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = card,
	})
	List(inner, 4)

	local head = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = inner,
	})
	local icon = AttachIcon(head, opts.Icon, accent, 15)
	local inset = icon and 21 or 0
	local title = Label(head, opts.Title or "", accent, Theme.TextSize, Theme.FontMedium)
	title.Position = UDim2.fromOffset(inset, 0)
	title.Size = UDim2.new(1, -inset, 0, 0)
	title.AutomaticSize = Enum.AutomaticSize.Y
	title.TextWrapped = true
	title.TextYAlignment = Enum.TextYAlignment.Top

	local body
	if opts.Content then
		body = Label(inner, opts.Content, opts.ContentColor or Theme.TextDim, opts.TextSize or (Theme.TextSize - 2))
		body.Size = UDim2.new(1, 0, 0, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.TextWrapped = true
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.LayoutOrder = 2
	end

	local api = { Instance = card, Title = title, Body = body, Icon = icon }
	function api:Set(newOpts)
		newOpts = newOpts or {}
		if newOpts.Title then
			title.Text = newOpts.Title
		end
		if newOpts.Content and body then
			body.Text = newOpts.Content
		end
		if newOpts.Style then
			local c = StyleColor(newOpts.Style, Theme.TextBright)
			title.TextColor3 = c
			if icon then
				icon.ImageColor3 = c
			end
			stroke.Color = c
			stroke.Transparency = 0.55
		end
	end
	return api
end

local function place_subpixel(image, origin, center, size, cell, inset, from_x, to_x)
	inset = inset or 0
	const left = center - size * 0.5
	const x = math.max(math.ceil(left.X), from_x or -math.huge)
	const y = math.ceil(left.Y)
	const width = math.max(math.min(math.floor(left.X + size.X), to_x or math.huge) - x, 1)
	const height = math.max(math.floor(left.Y + size.Y) - y, 1)
	-- UDim2 offsets drop fractions, so scale keeps the image on whole pixels.
	-- The extra fiftieth of a pixel keeps float error from opening a line between pieces that touch.
	const parent = image.Parent.AbsoluteSize
	if parent.X <= 0 or parent.Y <= 0 then
		return
	end
	const pos = UDim2.fromScale((x - origin.X + 0.02) / parent.X, (y - origin.Y + 0.02) / parent.Y)
	const bounds = UDim2.fromScale((width + 0.02) / parent.X, (height + 0.02) / parent.Y)
	if image.Position ~= pos then
		image.Position = pos
	end
	if image.Size ~= bounds then
		image.Size = bounds
	end
	image.ImageRectOffset = Vector2.new(inset + (x - left.X) * cell / size.X, inset + (y - left.Y) * cell / size.Y)
	image.ImageRectSize = Vector2.new(width * cell / size.X, height * cell / size.Y)
end

local round_contents = {}
local function get_round_content(size)
	if round_contents[size] then
		return round_contents[size]
	end
	const points = {}
	for index = 0, 63 do
		const angle = index * math.pi / 32
		points[#points + 1] = 128 + math.cos(angle) * 112
		points[#points + 1] = 128 + math.sin(angle) * 112
	end
	const content = get_editable_icon("layer-subpixel-round", {{ points }}, size, false)
	round_contents[size] = content
	return content
end

Library._page_paints = setmetatable({}, { __mode = "k" })

function Library:_page_offset(object, paint)
	local page = object.Parent
	while page and not self._page_paints[page] do
		page = page.Parent
	end
	if not page then
		return nil
	end
	const paints = self._page_paints[page]
	paints[object] = paint
	object.Destroying:Once(function()
		paints[object] = nil
	end)
	return page.Parent
end

function Library:_swipe_offset(strip)
	if not strip then
		return Vector2.zero
	end
	const x = strip.Position.X.Scale * strip.AbsoluteSize.X
	const y = strip.Position.Y.Scale * strip.AbsoluteSize.Y
	return Vector2.new(x - math.round(x), y - math.round(y))
end

local function watch_subpixel_origin(frame, strip, paint)
	local previous
	return frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
		if strip and (strip.Position.X.Scale ~= 0 or strip.Position.Y.Scale ~= 0) then
			previous = nil
			return
		end
		const origin = frame.AbsolutePosition
		const old = previous
		previous = origin
		if old and origin.X % 1 == old.X % 1 and origin.Y % 1 == old.Y % 1 then
			return
		end
		paint()
	end)
end

-- Roblox draws a normal frame on whole pixels. Passing it as the surface keeps the capsule centered in what is drawn.
-- A flat capsule only moves sideways, so its top and bottom stay on whole pixels.
local function subpixel_capsule(frame, handle, surface, flat)
	local content = get_round_content(64)
	if not content then
		return
	end
	const images = {}
	for index = 1, (handle and 1 or 3) do
		const image = New("ImageLabel", {
			BackgroundTransparency = 1,
			ImageColor3 = frame.BackgroundColor3,
			ResampleMode = Enum.ResamplerMode.Default,
			ZIndex = frame.ZIndex,
			Parent = frame.Parent,
			ThemeTag = { ImageColor3 = false },
		})
		image.ImageContent = content
		images[index] = image
	end
	-- A solid strip behind the joins, so the engine's rounding cannot open a line between the pieces.
	-- It stops short of the soft edges, which would turn brighter if they were covered twice.
	const filler = not handle and New("Frame", {
		BackgroundColor3 = frame.BackgroundColor3,
		BorderSizePixel = 0,
		ZIndex = frame.ZIndex,
		Parent = frame.Parent,
		ThemeTag = { BackgroundColor3 = false },
	})
	frame.BackgroundTransparency = 1
	local strip
	local cell = 64
	const function paint(scales, offset)
		const parent = frame.Parent
		const scale = GetFrameRenderScale(parent, scales)
		const bounds = parent.AbsoluteSize
		local size = Vector2.new(
			bounds.X * frame.Size.X.Scale + frame.Size.X.Offset * scale,
			bounds.Y * frame.Size.Y.Scale + frame.Size.Y.Offset * scale
		)
		if flat then
			size = Vector2.new(size.X, math.round(size.Y))
		end
		const visible = frame.Visible and size.X > 0 and size.Y > 0
		for _, image in images do
			image.Visible = visible
		end
		if filler then
			filler.Visible = false
		end
		if not visible then
			return
		end
		const origin = parent.AbsolutePosition
		local snap = 0
		if surface then
			const top = surface.AbsolutePosition.Y
			const bottom = top + surface.AbsoluteSize.Y
			snap = (math.round(top) + math.round(bottom) - top - bottom) / 2
		end
		local position = origin + (offset or Library:_swipe_offset(strip)) + Vector2.new(
			bounds.X * frame.Position.X.Scale + frame.Position.X.Offset * scale,
			bounds.Y * frame.Position.Y.Scale + frame.Position.Y.Offset * scale + snap
		) - Vector2.new(size.X * frame.AnchorPoint.X, size.Y * frame.AnchorPoint.Y)
		if flat then
			position = Vector2.new(position.X, math.round(position.Y))
		end
		const diameter = math.min(size.X, size.Y)
		-- A texture much larger than the shape skips pixels when it is drawn, which leaves jagged edges.
		-- A flat capsule rests on whole pixels, where one texel per pixel is the cleanest.
		const resolution = math.clamp(
			flat and math.round(diameter * (64 / 56)) or math.round(diameter * (64 / 56) * 1.5 / 16) * 16,
			16,
			128
		)
		const texture = get_round_content(resolution)
		if texture and content ~= texture then
			cell = resolution
			content = texture
			for _, image in images do
				image.ImageContent = texture
			end
		end
		if handle then
			place_subpixel(images[1], origin, position + size * 0.5, size * (64 / 56), cell)
			return
		end
		const radius = diameter * 0.5
		const cap = Vector2.new(diameter, diameter) * (64 / 56)
		const first = position + Vector2.new(radius, radius)
		const last = Vector2.new(position.X + size.X - radius, first.Y)
		-- The three pieces meet on whole pixels.
		local left, right = math.round(first.X), math.round(last.X)
		if right <= left then
			left = math.round((first.X + last.X) / 2)
			right = left
		end
		place_subpixel(images[1], origin, first, cap, cell, nil, nil, left)
		place_subpixel(images[2], origin, last, cap, cell, nil, right)
		const middle = images[3]
		middle.Visible = right > left
		middle.Position = UDim2.fromScale((left - origin.X + 0.02) / bounds.X, images[1].Position.Y.Scale)
		middle.Size = UDim2.fromScale((right - left + 0.02) / bounds.X, images[1].Size.Y.Scale)
		middle.ImageRectOffset = Vector2.new(cell / 2 - 1, images[1].ImageRectOffset.Y)
		middle.ImageRectSize = Vector2.new(2, images[1].ImageRectSize.Y)
		-- A see-through pill goes without the strip, which would show through it.
		const top, bottom = math.ceil(position.Y) + 2, math.floor(position.Y + size.Y) - 2
		filler.Visible = middle.ImageTransparency == 0 and bottom > top
		filler.Position = UDim2.fromScale((left - 2 - origin.X) / bounds.X, (top - origin.Y) / bounds.Y)
		filler.Size = UDim2.fromScale((right - left + 4) / bounds.X, (bottom - top) / bounds.Y)
	end
	if handle then
		strip = Library:_page_offset(frame, paint)
	end
	const function paint_color()
		for _, image in images do
			SetVisual(image, "ImageColor3", frame.BackgroundColor3)
		end
		if filler then
			SetVisual(filler, "BackgroundColor3", frame.BackgroundColor3)
		end
	end
	Library:OnRepaint(paint_color, frame)
	const connections = {
		frame:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint_color),
	}
	for _, property in { "Size", "Position", "Visible", "AnchorPoint" } do
		connections[#connections + 1] = frame:GetPropertyChangedSignal(property):Connect(paint)
	end
	if images[3] then
		connections[#connections + 1] = images[3]:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
			paint()
		end)
	end
	connections[#connections + 1] = watch_subpixel_origin(frame.Parent, strip, paint)
	connections[#connections + 1] = frame.Parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(paint)
	frame.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, image in images do
			image:Destroy()
		end
		if filler then
			filler:Destroy()
		end
	end)
	paint()
	return paint
end

-- Nine slices of one circle. The slices sit on whole pixels, and the texture inside them carries the fraction.
local function subpixel_panel(parent, color_key, z_index)
	if not get_round_content(64) then
		return
	end
	const images = {}
	for index = 1, 9 do
		images[index] = New("ImageLabel", {
			BackgroundTransparency = 1,
			ImageColor3 = Theme[color_key],
			ResampleMode = Enum.ResamplerMode.Default,
			ZIndex = z_index,
			Parent = parent,
			ThemeTag = { ImageColor3 = color_key },
		})
	end
	local content
	return function(corner, size, radius)
		const bounds, origin = parent.AbsoluteSize, parent.AbsolutePosition
		if bounds.X <= 0 or bounds.Y <= 0 or size.X <= 0 or size.Y <= 0 then
			return
		end
		radius = math.min(radius, size.X / 2, size.Y / 2)
		const cell = math.clamp(math.round(radius * 2 * (64 / 56) * 1.5 / 16) * 16, 16, 128)
		const texture = get_round_content(cell)
		if content ~= texture then
			content = texture
			for _, image in images do
				image.ImageContent = texture
			end
		end
		const density = cell * 0.4375 / radius
		const function slices(first, length)
			const last = first + length
			const a, d = math.floor(first), math.ceil(last)
			const b = math.min(math.ceil(first + radius), d)
			const c = math.max(math.floor(last - radius), b)
			return {
				{ a, b - a, cell / 16 + (a - first) * density, (b - a) * density },
				{ b, c - b, cell / 2 - 1, 2 },
				{ c, d - c, cell * 0.9375 - (last - c) * density, (d - c) * density },
			}
		end
		const columns, rows = slices(corner.X, size.X), slices(corner.Y, size.Y)
		for index, image in images do
			const column, row = columns[(index - 1) % 3 + 1], rows[(index - 1) // 3 + 1]
			image.Visible = column[2] > 0 and row[2] > 0
			image.Position = UDim2.fromScale((column[1] - origin.X) / bounds.X, (row[1] - origin.Y) / bounds.Y)
			image.Size = UDim2.fromScale(column[2] / bounds.X, row[2] / bounds.Y)
			image.ImageRectOffset = Vector2.new(column[3], row[3])
			image.ImageRectSize = Vector2.new(column[4], row[4])
		end
	end
end

local function get_soft_content()
	if round_contents.soft then
		return round_contents.soft
	end
	const paths, opacities = {}, {}
	for ring = 32, 1, -1 do
		const points = {}
		for index = 0, 47 do
			const angle = index * math.pi / 24
			points[#points + 1] = 128 + math.cos(angle) * ring * 4
			points[#points + 1] = 128 + math.sin(angle) * ring * 4
		end
		const edge = math.clamp((ring / 32 - 0.2) / 0.8, 0, 1)
		paths[#paths + 1] = { points }
		opacities[#opacities + 1] = math.round(255 * (1 - edge * edge * (3 - 2 * edge)))
	end
	const content = get_editable_icon("layer-soft-round", paths, 64, false, opacities)
	round_contents.soft = content
	return content
end

const max_ripples = 6

-- Every press starts its own wave. Finished waves are kept and used again, so fast presses create nothing new.
local function Ripple(face, color_key, full_width)
	color_key = color_key or "Highlight"
	local layer
	local active = 0
	const waves = {}

	const function create_layer()
		const padding = face:FindFirstChildOfClass("UIPadding")
		const left = padding and padding.PaddingLeft.Offset or 0
		const right = padding and padding.PaddingRight.Offset or 0
		layer = New("CanvasGroup", {
			Position = UDim2.fromOffset(-left, 0),
			Size = UDim2.new(1, left + right, 1, 0),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Active = false,
			ZIndex = 0,
			Parent = face,
		})
		const source = face:FindFirstChildOfClass("UICorner")
		if source then
			const corner = Corner(layer, 0)
			corner.CornerRadius = source.CornerRadius
			const changed = source:GetPropertyChangedSignal("CornerRadius"):Connect(function()
				corner.CornerRadius = source.CornerRadius
			end)
			layer.Destroying:Once(function() changed:Disconnect() end)
		end
	end

	const function take_wave()
		local oldest
		for _, wave in waves do
			if not wave.fade then
				return wave
			end
			if not oldest or wave.started < oldest.started then
				oldest = wave
			end
		end
		if #waves >= max_ripples then
			return oldest
		end

		const content = get_soft_content()
		const object = New(content and "ImageLabel" or "Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = layer,
		})
		if content then
			object.ImageContent = content
		else
			Corner(object, 0).CornerRadius = UDim.new(0.5, 0)
		end
		const wave = {
			object = object,
			color = content and "ImageColor3" or "BackgroundColor3",
			alpha = content and "ImageTransparency" or "BackgroundTransparency",
			strength = content and 0.28 or 0.12,
		}
		waves[#waves + 1] = wave
		return wave
	end

	const function spread(x, y, color, position)
		const size = face.AbsoluteSize
		if Library.Animations.Enabled == false or size.X <= 0 or size.Y <= 0 then
			return
		end
		const reach = Vector2.new(math.max(x, size.X - x), math.max(y, size.Y - y)).Magnitude
		const scale = GetFrameRenderScale(face)
		-- A tab can widen while its ripple spreads.
		const diameter = 3 * math.max(reach / scale, full_width and full_width() or 0)

		if not layer then
			create_layer()
		end
		layer.Visible = true
		const wave = take_wave()
		const object = wave.object
		-- Overlapping waves get lighter, so fast presses do not build up into a solid color.
		const strength = wave.strength / (1 + 0.35 * active)
		if not wave.fade then
			active += 1
		end
		wave.fade = nil
		wave.started = os.clock()
		object[wave.color] = color or Theme[color_key]
		object.Position = position or UDim2.fromOffset(x / scale, y / scale)
		object.Size = UDim2.fromOffset(diameter * 0.15, diameter * 0.15)
		SetVisual(object, wave.alpha, 1 - strength)

		Tween(object, { Size = UDim2.fromOffset(diameter, diameter) }, {
			Time = 0.7,
			ProgressCurve = function(t)
				return 1 - (1 - t) ^ 3
			end,
		})
		const fade = Tween(object, { [wave.alpha] = 1 }, {
			Time = 0.7,
			ProgressCurve = function(t)
				const late = math.max(0, (t - 0.2) / 0.8)
				return late * late * (3 - 2 * late)
			end,
		})
		wave.fade = fade
		fade.Completed:Once(function()
			if wave.fade ~= fade then
				return
			end
			wave.fade = nil
			active -= 1
			if active == 0 then
				layer.Visible = false
			end
		end)
	end

	return function(input)
		if
			BindingInputBlocked(input)
			or not IsInteractive(face)
			or input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		const position, size = face.AbsolutePosition, face.AbsoluteSize
		spread(
			math.clamp(input.Position.X - position.X, 0, size.X),
			math.clamp(input.Position.Y - position.Y, 0, size.Y)
		)
	end, spread
end

local button_slot_height, button_face_height, button_gap = 34, 32, 8

local toggle_row_height, row_radius = 40, 14

local function MakeButton(parent, opts, size, order)
	local state = { Enabled = true }
	local btn = New("TextButton", {
		Size = size or UDim2.new(1, 0, 0, button_slot_height),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	})
	local face = New("Frame", {
		Size = UDim2.new(1, 0, 0, button_face_height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = btn,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	const corner = Corner(face, button_face_height / 2)
	local text =
		Label(face, opts.Text or "button", (LabelColor(opts, Theme.TextBright)), Theme.TextSize, opts.Font or Theme.FontMedium)
	text.Size = UDim2.new(1, -8, 1, 0)
	text.Position = UDim2.fromOffset(4, 0)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.ZIndex = 3
	Hover(btn, face, "Field", "FieldHover")
	const ripple = Ripple(face)
	const function release()
		if corner.CornerRadius.Offset ~= button_face_height / 2 then
			Tween(corner, { CornerRadius = UDim.new(0, button_face_height / 2) }, TweenInfo.new(0.32))
		end
	end
	Track(btn.InputBegan:Connect(function(input)
		const pressed = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
		if state.Enabled and pressed then
			ripple(input)
			Tween(corner, { CornerRadius = UDim.new(0, 8) }, TweenInfo.new(0.14))
		end
	end))
	Track(btn.InputEnded:Connect(release))
	Track(btn.MouseLeave:Connect(release))
	Track(btn.Activated:Connect(function(input)
		if state.Enabled == false then
			return
		end
		if input and input.UserInputType == Enum.UserInputType.MouseButton1 then
			LastButtonActivationPointer = UserInputService:GetMouseLocation()
		end
		Library:_play_click()
		Library:SafeCallback(opts.Text or "button", opts.Callback)
	end))
	return btn, state, text
end

-- Each object fades in while sliding home, one shortly after the other.
function Library:cascade(objects, offset, homes)
	if Library.Animations.Enabled == false then
		return
	end
	offset = offset or UDim2.fromOffset(0, 14)
	const move = TweenInfo.new(0.34, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	const show = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for index, object in objects do
		const home = homes and homes[object] or object.Position
		Fade(object, false, TweenInfo.new(0))
		object.Position = home + offset
		task.delay((index - 1) * 0.022, function()
			if object.Parent then
				Fade(object, true, show)
				Tween(object, { Position = home }, move)
			end
		end)
	end
end

-- The objects a scrolled panel is currently showing, so entrances play where someone is looking.
function Library:in_view(objects, scroller)
	const top = scroller.AbsolutePosition.Y
	const bottom = top + scroller.AbsoluteSize.Y
	const shown = {}
	for _, object in objects do
		const y = object.AbsolutePosition.Y
		if y + object.AbsoluteSize.Y > top and y < bottom then
			shown[#shown + 1] = object
		end
	end
	return shown
end

-- Rows in a list cannot move, so their contents slide in instead.
function Library:slide_in(rows)
	const homes = self.slide_homes or setmetatable({}, { __mode = "k" })
	self.slide_homes = homes
	const parts = {}
	for index, row in rows do
		if index > 12 then
			break
		end
		for _, child in row:GetChildren() do
			if child:IsA("GuiObject") then
				homes[child] = homes[child] or child.Position
				parts[#parts + 1] = child
			end
		end
	end
	self:cascade(parts, UDim2.fromOffset(16, 0), homes)
end

-- A pill switch between two or more views.
function Elements:Segmented(opts)
	opts = opts or {}
	const options = opts.Options
	const row = New("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = self.Container,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(row, 18)
	const marker = New("Frame", {
		Size = UDim2.new(1 / #options, -6, 1, -6),
		BackgroundColor3 = Theme.Highlight,
		BorderSizePixel = 0,
		Parent = row,
		ThemeTag = { BackgroundColor3 = "Highlight" },
	})
	Corner(marker, 15)
	subpixel_capsule(marker, false, row, true)
	const labels = {}
	local selected = opts.Default or options[1]

	const function paint(animate)
		const index = table.find(options, selected)
		const goal = UDim2.new((index - 1) / #options, 3, 0, 3)
		if animate and AnimationInfo("Tab").Time > 0 then
			SpringTween(marker, { Position = goal }, 0.3, 0.82, 620)
		else
			marker.Position = goal
		end
		const ink = Library:ReadableThemeColor(Theme.Window, Theme.Highlight, 4.5)
		for name, label in labels do
			const color = name == selected and ink or Theme.Text
			if animate then
				Tween(label, { TextColor3 = color }, EASE_FAST)
			else
				label.TextColor3 = color
			end
		end
	end

	for index, name in options do
		const button = New("TextButton", {
			Size = UDim2.fromScale(1 / #options, 1),
			Position = UDim2.fromScale((index - 1) / #options, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = marker.ZIndex + 1,
			Parent = row,
		})
		const label = Label(button, name, Theme.Text)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.ZIndex = button.ZIndex
		labels[name] = label
		Track(button.Activated:Connect(function()
			if selected == name then
				return
			end
			selected = name
			paint(true)
			Library:SafeCallback("segmented", opts.Callback, name)
		end))
	end

	Library:OnRepaint(function()
		paint()
	end, row)
	paint()
	return { Instance = row }
end

-- Every preset drawn in its own colors, so picking one does not mean reading a list of names.
function Elements:ThemeGrid(opts)
	opts = opts or {}
	const columns, cell, gap = 3, 58, 8
	const grid = New("Frame", {
		Size = UDim2.new(1, 0, 0, math.ceil(#opts.Names / columns) * (cell + gap) - gap),
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	const rings, tiles, homes = {}, {}, {}

	const function paint(animate)
		const current = opts.Current()
		for name, ring in rings do
			const chosen = name == current
			const goal = {
				Color = chosen and Theme.Highlight or Theme.TextDim,
				Thickness = chosen and 2 or 1,
				Transparency = chosen and 0 or 0.75,
			}
			if animate then
				Tween(ring, goal, EASE)
			else
				ring.Color, ring.Thickness, ring.Transparency = goal.Color, goal.Thickness, goal.Transparency
			end
		end
	end

	for index, name in opts.Names do
		const preset = opts.Presets[name]
		const column = (index - 1) % columns
		const tile = New("TextButton", {
			Size = UDim2.new(1 / columns, -math.ceil(gap * (columns - 1) / columns), 0, cell),
			Position = UDim2.new(column / columns, math.floor(column * gap / columns), 0, (index - 1) // columns * (cell + gap)),
			BackgroundColor3 = preset.Bg,
			ThemeTag = { BackgroundColor3 = false },
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			Parent = grid,
		})
		Corner(tile, 16)
		homes[tile] = tile.Position
		tiles[#tiles + 1] = tile
		rings[name] = New("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = tile,
			ThemeTag = { Color = false },
		})

		const highlight = New("Frame", {
			Size = UDim2.fromOffset(26, 12),
			Position = UDim2.fromOffset(11, 11),
			BackgroundColor3 = preset.Highlight or preset.Accent,
			ThemeTag = { BackgroundColor3 = false },
			BorderSizePixel = 0,
			Parent = tile,
		})
		Corner(highlight, 6)
		const accent = New("Frame", {
			Size = UDim2.fromOffset(12, 12),
			Position = UDim2.fromOffset(41, 11),
			BackgroundColor3 = preset.Accent,
			ThemeTag = { BackgroundColor3 = false },
			BorderSizePixel = 0,
			Parent = tile,
		})
		Corner(accent, 6)

		const ink = preset.Light and Color3.fromRGB(24, 24, 28) or Color3.fromRGB(235, 235, 240)
		const label = Label(tile, name, ink, Theme.TextSize - 2)
		Library:Tag(label, { TextColor3 = false })
		label.TextColor3 = ink
		label.Position = UDim2.fromOffset(11, 31)
		label.Size = UDim2.new(1, -18, 0, 18)
		label.TextTruncate = Enum.TextTruncate.AtEnd

		Track(tile.InputBegan:Connect(Ripple(tile, "TextDim")))
		Track(tile.Activated:Connect(function()
			Library:SafeCallback("theme", opts.Callback, name)
		end))
	end

	Library:OnRepaint(function()
		paint(not Library.theme_fade)
	end, grid)
	paint()
	const api = { Instance = grid, Refresh = paint }
	function api:Play(scroller)
		-- A theme file from before the last update can still be cached, and it passes nothing.
		Library:cascade(Library:in_view(tiles, scroller or grid.Parent), nil, homes)
	end
	return api
end

function Elements:Button(opts)
	opts = opts or {}
	local btn, state, text = MakeButton(self.Container, opts)
	local api = Disableable({ Instance = btn }, { text })
	local baseSetEnabled = api.SetEnabled
	function api:SetEnabled(value)
		state.Enabled = value ~= false
		return baseSetEnabled(self, value)
	end
	if opts.Disabled then
		api:SetEnabled(false)
	end
	return api
end

function Elements:ButtonRow(list)
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, button_slot_height),
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	List(row, button_gap, Enum.FillDirection.Horizontal)
	local n = math.max(#list, 1)
	local buttons = {}
	for i, opts in list do
		buttons[i] = MakeButton(row, opts, UDim2.new(1 / n, -(button_gap * (n - 1)) / n, 1, 0), i)
	end
	return { Instance = row, Buttons = buttons }
end

function Elements:Split(builders)
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	local list = List(row, 12, Enum.FillDirection.Horizontal)
	list.SortOrder = Enum.SortOrder.LayoutOrder

	local count = math.max(#builders, 1)
	local columns = {}
	for i = 1, count do
		local frame = New("Frame", {
			Size = UDim2.new(1 / count, -(12 * (count - 1)) / count, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = i,
			Parent = row,
		})
		List(frame, 9)
		columns[i] = NewContainer(self.Window, frame, self.Float)
		if type(builders[i]) == "function" then
			builders[i](columns[i])
		end
	end

	return { Instance = row, Columns = columns }
end

function Elements:Input(opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local block = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	List(block, 6)
	if opts.Text then
		local cap = Label(block, opts.Text, (LabelColor(opts, Theme.Text)))
		cap.Size = UDim2.new(1, 0, 0, 18)
	end
	local field = New("Frame", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = 2,
		Parent = block,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(field, row_radius)
	local fStroke = Stroke(field, Theme.Border, 1, 1)
	local box = New("TextBox", {
		Size = UDim2.new(1, -28, 1, 0),
		Position = UDim2.fromOffset(14, 0),
		BackgroundTransparency = 1,
		Text = opts.Default or "",
		PlaceholderText = opts.Placeholder or "",
		PlaceholderColor3 = Theme.TextDim,
		TextColor3 = Theme.TextBright,
		TextSize = Theme.TextSize,
		Font = Theme.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = field,
		ThemeTag = { PlaceholderColor3 = "TextDim", TextColor3 = "TextBright" },
	})

	local api = Disableable({ Instance = block, Box = box }, { box }, opts)
	function api:Get()
		return box.Text
	end
	function api:Set(value, silent)
		box.Text = tostring(value or "")
		if flag then
			Library.Flags[flag] = box.Text
		end
		if not silent then
			Library:SafeCallback(opts.Text or "input", opts.Callback, box.Text)
		end
	end

	Track(box.Focused:Connect(function()
		Tween(fStroke, { Color = Theme.Highlight, Transparency = 0.3 }, EASE_FAST)
	end))
	Track(box.FocusLost:Connect(function(enter)
		Tween(fStroke, { Color = Theme.Border, Transparency = 1 }, EASE_FAST)
		if flag then
			Library.Flags[flag] = box.Text
			Library:MarkDirty(flag)
		end
		Library:SafeCallback(opts.Text or "input", opts.Callback, box.Text, enter)
	end))

	if flag then
		Library.Flags[flag] = box.Text
		Library:Register(flag, {
			Type = "Input",
			Get = function()
				return box.Text
			end,
			Set = function(v)
				api:Set(v)
			end,
		})
	end
	return api
end

local TextWidthCache, TextWidthCacheOrder = {}, {}
local TextWidthCacheIndex = 0
local function MeasureRenderedTextWidth(label, value, richText)
	value = tostring(value or "")

	local cacheKey
	local measuredText = richText or value
	if #measuredText <= 1024 then
		local valid, key = pcall(function()
			local face = label.FontFace
			return table.concat(
				{ tostring(face.Family), tostring(face.Weight), tostring(face.Style), tostring(label.TextSize), tostring(richText ~= nil), measuredText },
				"\0"
			)
		end)
		if valid then
			cacheKey = key
		end
	end
	if cacheKey and TextWidthCache[cacheKey] ~= nil then
		return TextWidthCache[cacheKey]
	end
	local params
	local ok, width = pcall(function()
		params = Instance.new("GetTextBoundsParams")
		params.Text = measuredText
		params.RichText = richText ~= nil
		params.Font = label.FontFace
		params.Size = label.TextSize
		params.Width = 10000
		return TextService:GetTextBoundsAsync(params).X
	end)
	if params then
		params:Destroy()
	end
	if ok and type(width) == "number" then
		if cacheKey then
			TextWidthCacheIndex = TextWidthCacheIndex % 256 + 1
			local expired = TextWidthCacheOrder[TextWidthCacheIndex]
			if expired then
				TextWidthCache[expired] = nil
			end
			TextWidthCacheOrder[TextWidthCacheIndex] = cacheKey
			TextWidthCache[cacheKey] = width
		end
		return width
	end
	return TextService:GetTextSize(
		value,
		label.TextSize,
		label.Font == Enum.Font.Unknown and Theme.Font or label.Font,
		Vector2.new(10000, math.max(22, label.TextSize + 4))
	).X
end

-- GetTextSize only knows the built-in font and GetTextBoundsAsync can yield, so the island adds up character widths.
const char_widths = {}
task.spawn(function()
	const label = { FontFace = Library.FontRegularFace, TextSize = 100, Font = Theme.Font }
	const edges = MeasureRenderedTextWidth(label, "||")
	const widths = {}
	for code = 32, 126 do
		const char = string.char(code)
		widths[char] = math.max(0, MeasureRenderedTextWidth(label, "|" .. char .. "|") - edges) / 100
	end
	for char, width in widths do
		char_widths[char] = width
	end
end)
local function estimate_text_width(text, size)
	local width = 0
	for char in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
		width += char_widths[char] or 0.65
	end
	-- The interface scale rounds the text size, so the drawn text can be a little wider.
	return width * size * 1.08
end

local function MeasureTooltipTextWidth(label, text, maxWidth)
	local params
	local ok, bounds = pcall(function()
		params = Instance.new("GetTextBoundsParams")
		params.Text = text
		params.Font = label.FontFace
		params.Size = label.TextSize
		params.Width = math.max(1, maxWidth - 4)
		return TextService:GetTextBoundsAsync(params)
	end)
	if params then
		params:Destroy()
	end
	if not ok then
		bounds =
			TextService:GetTextSize(text, label.TextSize, label.Font, Vector2.new(math.max(1, maxWidth - 4), 10000))
	end
	return math.clamp(math.ceil(bounds.X) + 4, 24, maxWidth)
end

local function MakeHint(owner, parent, text, order)
	local mark = New("TextButton", {
		Size = UDim2.fromOffset(22, 22),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.FieldHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "?",
		TextColor3 = Theme.TextDim,
		TextSize = Theme.TextSize - 2,
		Font = Theme.FontMedium,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = order or 2,
		Name = "Hint",
		Parent = parent,
		ThemeTag = { BackgroundColor3 = "FieldHover", TextColor3 = "TextDim" },
	})

	Corner(mark, 11)
	local function paint_hint(hovered)
		Tween(mark, { BackgroundTransparency = hovered and 0 or 1 }, EASE_FAST)
		TweenTheme(mark, "TextColor3", hovered and "Accent" or "TextDim", EASE_FAST)
	end
	Track(mark.MouseEnter:Connect(function()
		paint_hint(true)
	end))
	Track(mark.MouseLeave:Connect(function()
		paint_hint(false)
	end))

	local window = owner and owner.Window
	local tip
	local ticket = 0
	local reposition

	local function hide(immediate)
		if window then
			window.Hints[mark] = nil
		end
		ticket = ticket + 1
		reposition = nil
		if not tip then
			return
		end
		local closing = tip
		tip = nil
		local info = immediate == true and TweenInfo.new(0)
			or TweenInfo.new(0.17, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		Fade(closing, false, info, function()
			if closing.Parent then
				closing:Destroy()
			end
		end)
	end

	if window then
		window.Hints = window.Hints or {}
		mark.Destroying:Once(function()
			hide(true)
		end)
	end

	Track(mark.MouseEnter:Connect(function()
		if not IsInteractive(mark) then
			return
		end
		if window then
			local activeFloat = window.FloatStack and window.FloatStack[#window.FloatStack]
			if activeFloat and (not owner or owner.Float ~= activeFloat) then
				hide(true)
				return
			end
			for _, modal in window.Modals or {} do
				if modal.Open then
					hide(true)
					return
				end
			end
		end
		hide(true)
		ticket = ticket + 1
		local myTicket = ticket

		local rawText = tostring(text or "")
		if not string.find(rawText, "%S") then
			return
		end
		if window then
			window.Hints[mark] = hide
		end
		local fontSize = Theme.TextSize - 1
		local padX, padY = 10, 7
		local layer = window and window.Overlay or mark
		local maxTextWidth = 240
		if window then
			local s = GetFrameRenderScale(layer)
			maxTextWidth = math.max(72, math.min(240, layer.AbsoluteSize.X / s - 36))
		end

		local probe = New("TextLabel", {
			Visible = false,
			Size = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			TextSize = fontSize,
			Font = Theme.Font,
			RichText = false,
			Parent = layer,
		})

		local textWidth = MeasureTooltipTextWidth(probe, rawText, maxTextWidth)
		probe:Destroy()
		if myTicket ~= ticket then
			return
		end
		local textHeight = fontSize + 4

		tip = New("Frame", {
			Visible = false,
			Size = UDim2.fromOffset(textWidth + padX * 2, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Theme.PopupBg,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 340,
			Parent = layer,
			ThemeTag = { BackgroundColor3 = "PopupBg" },
		})
		Corner(tip, 12)
		Stroke(tip, Theme.PopupBorder, 1, 0.4)
		Shadow(tip, nil, 0.5, 12, nil, UDim2.fromOffset(0, 3))
		Pad(tip, padY, padX, padY, padX)

		local tipText = New("TextLabel", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Text = rawText,
			TextColor3 = Theme.TextBright,
			TextSize = fontSize,
			Font = Theme.Font,
			TextWrapped = true,
			RichText = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 341,
			Parent = tip,
			ThemeTag = { TextColor3 = "TextBright" },
		})

		if myTicket ~= ticket or not tip or not tip.Parent then
			return
		end
		local tipWidth = textWidth + padX * 2
		local tipHeight = textHeight + padY * 2

		reposition = function()
			if myTicket ~= ticket or not tip or not tip.Parent then
				return
			end
			local scale = GetFrameRenderScale(layer)
			if tip.AbsoluteSize.Y > 0 then
				tipHeight = tip.AbsoluteSize.Y / scale
			end
			local markCenter = mark.AbsolutePosition + mark.AbsoluteSize * 0.5
			local origin = layer.AbsolutePosition
			local centerX = (markCenter.X - origin.X) / scale
			local centerY = (markCenter.Y - origin.Y) / scale
			local viewport = GetDragViewportSize()
			local minX, minY = 8, 8
			local maxX = window and layer.AbsoluteSize.X / scale or (viewport.X - origin.X) / scale
			local maxY = window and layer.AbsoluteSize.Y / scale or (viewport.Y - origin.Y) / scale
			if not window then
				minX, minY = (8 - origin.X) / scale, (8 - origin.Y) / scale
			end
			local tx =
				math.clamp(centerX, minX + tipWidth * 0.5, math.max(minX + tipWidth * 0.5, maxX - tipWidth * 0.5 - 8))
			local halfMark = mark.AbsoluteSize.Y / scale * 0.5
			local preferredY = centerY - halfMark - tipHeight * 0.5 - 8
			if preferredY - tipHeight * 0.5 < minY then
				preferredY = centerY + halfMark + tipHeight * 0.5 + 8
			end
			local ty = math.clamp(
				preferredY,
				minY + tipHeight * 0.5,
				math.max(minY + tipHeight * 0.5, maxY - tipHeight * 0.5 - 8)
			)
			tip.Position = UDim2.fromOffset(tx, ty)
		end
		local openedTip = tip
		const function update()
			if tip == openedTip then
				reposition()
			end
		end
		const connections = {
			openedTip:GetPropertyChangedSignal("AbsoluteSize"):Connect(update),
			mark:GetPropertyChangedSignal("AbsolutePosition"):Connect(update),
			mark:GetPropertyChangedSignal("AbsoluteSize"):Connect(update),
		}
		if layer ~= mark then
			connections[4] = layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
			connections[5] = layer:GetPropertyChangedSignal("AbsolutePosition"):Connect(update)
		end
		openedTip.Destroying:Once(function()
			for _, connection in connections do
				connection:Disconnect()
			end
		end)
		reposition()
		Fade(tip, true, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out))
	end))
	Track(mark.MouseLeave:Connect(function()
		hide(false)
	end))
	return mark
end
function Library:_play_click(enabled: boolean?)
	if self.Destroyed or self.LoadingConfig then
		return
	end
	for _, atmosphere in self.atmospheres do
		atmosphere:pulse(1.25)
	end
	const key = enabled == nil and "click" or (enabled and "on" or "off")
	self.click_sounds = self.click_sounds or {}
	local sound = self.click_sounds[key]
	if not sound then
		const click = enabled == nil
		sound = New("Sound", {
			SoundId = click and "rbxassetid://103220114436007" or "rbxassetid://124476359159008",
			Volume = click and 0.4 or 0.2,
			PlaybackSpeed = enabled == false and 0.82 or 1,
			Parent = SoundService,
		})
		self.click_sounds[key] = sound
	end
	if enabled ~= nil then
		if self.last_toggle_sound then
			self.last_toggle_sound:Stop()
		end
		self.last_toggle_sound = sound
	else
		sound:Stop()
	end
	sound:Play()
end

local function KeybindDisplay(key, listening)
	return listening and "..." or (key and string.upper(tostring(key)) or "None")
end

local keybind_chip_height = 28

local function keybind_chip_width(text_width)
	return math.max(36, math.ceil(text_width) + 24)
end

do
	local function luminance(color)
		local function linear(channel)
			return channel <= 0.04045 and channel / 12.92 or ((channel + 0.055) / 1.055) ^ 2.4
		end
		return 0.2126 * linear(color.R) + 0.7152 * linear(color.G) + 0.0722 * linear(color.B)
	end

	function Library:ReadableThemeColor(color, background, minimum)
		local surface = luminance(background)
		local function contrast(candidate)
			local value = luminance(candidate)
			return (math.max(value, surface) + 0.05) / (math.min(value, surface) + 0.05)
		end
		if contrast(color) >= minimum then
			return color
		end

		local black, white = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
		local ink = contrast(black) > contrast(white) and black or white
		local low, high = 0, 1
		for _ = 1, 12 do
			local middle = (low + high) / 2
			if contrast(color:Lerp(ink, middle)) < minimum then
				low = middle
			else
				high = middle
			end
		end
		return color:Lerp(ink, high)
	end

	function Library:RefinePresetSurfaces(light)
		const hue, sat = Theme.Window:ToHSV()
		const tone = light and Color3.new(0, 0, 0) or Color3.fromHSV(hue, sat * 0.75, 1)
		local function layer(base, current, depth)
			return current:Lerp(base:Lerp(tone, depth), 0.45)
		end

		Theme.TopBar = layer(Theme.Window, Theme.TopBar, 0.042)
		Theme.Section = layer(Theme.Window, Theme.Section, 0.056)
		Theme.Group = layer(Theme.Section, Theme.Group, 0.045)
		Theme.Field = layer(Theme.Group, Theme.Field, 0.055)
		Theme.FieldHover = layer(Theme.Field, Theme.FieldHover, 0.065)
		Theme.PopupBg = layer(Theme.Group, Theme.PopupBg, 0.048)
		Theme.WindowBorder = layer(Theme.Window, Theme.WindowBorder, 0.17)
		Theme.SectionBorder = layer(Theme.Section, Theme.SectionBorder, 0.13)
		Theme.GroupBorder = layer(Theme.Group, Theme.GroupBorder, 0.14)
		Theme.Border = layer(Theme.Field, Theme.Border, 0.17)
		Theme.BorderSoft = layer(Theme.Section, Theme.BorderSoft, 0.10)
		Theme.PopupBorder = layer(Theme.PopupBg, Theme.PopupBorder, 0.16)
		Theme.Track = layer(Theme.Field, Theme.Track, light and 0.20 or 0.34)

		local field = Theme.Field
		local popup = Theme.PopupBg
		if (light and luminance(popup) < luminance(field)) or (not light and luminance(popup) > luminance(field)) then
			field = popup
		end
		Theme.TextBright = self:ReadableThemeColor(Theme.TextBright, field, 7)
		Theme.Text = self:ReadableThemeColor(Theme.Text, field, 5.2)
		Theme.TextDim = self:ReadableThemeColor(Theme.TextDim, field, 4.5)
	end

	function Library:floating_color()
		return Theme.Window.G > 0.5 and Theme.Section or Theme.Field
	end

	function Library:KeycapColors()
		local dark = luminance(Theme.Section) < 0.40
		local ink = dark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
		local surface = Theme.Field:Lerp(Theme.Section, 0.35)
		local fill = surface:Lerp(ink, dark and 0.15 or 0.07)
		local hover = fill:Lerp(ink, 0.05)
		local border = fill:Lerp(ink, 0.22)
		return fill, hover, border
	end
end

local function style_keybind_chip(chip, staticLabel)
	local corner = Corner(chip, 14)
	local fill, _, border = Library:KeycapColors()
	local outline = Stroke(chip, border, 1, 0.7)
	chip.BackgroundColor3 = fill
	if staticLabel ~= false then
		local function repaint()
			local newFill, _, newBorder = Library:KeycapColors()
			chip.BackgroundColor3 = newFill
			outline.Color = newBorder
			if staticLabel then
				staticLabel.TextColor3 = Library:ReadableThemeColor(Theme.TextBright, newFill, 4.5)
			end
		end
		Library:OnRepaint(repaint, chip)
		repaint()
	end
	return outline, corner
end

local function BindBadgeMotion(button, label, isListening, isEnabled)
	local outline = style_keybind_chip(button, false)
	local hovered, dead = false, false
	local colorTween, outlineTween, textTween
	local function cancel_paint()
		if colorTween then
			colorTween:Cancel()
			colorTween = nil
		end
		if outlineTween then
			outlineTween:Cancel()
			outlineTween = nil
		end
		if textTween then
			textTween:Cancel()
			textTween = nil
		end
	end
	local function sync(immediate)
		if dead then
			return
		end
		cancel_paint()
		local enabled = isEnabled()
		local listening = isListening()
		local active = enabled and listening
		local base, hover, border = Library:KeycapColors()
		local fill = active and base:Lerp(Theme.Highlight, 0.55) or (hovered and enabled and hover or base)
		local ink = enabled and Theme.TextBright or Theme.TextDim
		local textColor = Library:ReadableThemeColor(ink, fill, enabled and 4.5 or 3)
		local time = (immediate or not enabled or Library.Animations.Enabled == false) and 0 or 0.14
		local info = TweenInfo.new(time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		textTween = Tween(label, { TextColor3 = textColor }, info)
		SetVisual(button, "BackgroundTransparency", enabled and 0 or 0.45)
		colorTween = Tween(button, { BackgroundColor3 = fill }, info)
		outlineTween = Tween(outline, {
			Color = active and Theme.Highlight or (hovered and enabled and hover:Lerp(border, 0.8) or border),
			Transparency = active and 0.45 or 1,
		}, info)
	end
	Track(button.MouseEnter:Connect(function()
		hovered = true
		sync()
	end))
	Track(button.MouseLeave:Connect(function()
		hovered = false
		sync()
	end))
	button.Destroying:Once(function()
		dead = true
		cancel_paint()
	end)
	Library:OnRepaint(function()
		sync(true)
	end, button)
	return sync
end

local function AttachKeybindModeMenu(owner, anchor, getMode, setMode)
	local window = owner and owner.Window
	if not window then
		return nil
	end
	local panel = window:CreateFloating(140, false, owner.Float, 16)
	panel.Frame.ClipsDescendants = true
	local entries = {}
	local choices = {
		{ Key = "toggle", Text = "toggle" },
		{ Key = "hold", Text = "hold" },
		{ Key = "always", Text = "always on" },
	}

	local function refresh(info)
		info = info or TweenInfo.new(0)
		local current = getMode()
		for _, entry in entries do
			local selected = entry.Mode == current
			Library:Tag(entry.Label, { TextColor3 = selected and "Accent" or "Text" })
			Tween(entry.Label, { TextColor3 = selected and Theme.Accent or Theme.Text }, info)
			Tween(entry.Button, { BackgroundTransparency = selected and 0.38 or 1 }, info)
			Tween(entry.Check, { TextTransparency = selected and 0 or 1 }, info)
		end
	end

	for i, choice in choices do
		local button = New("TextButton", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundColor3 = Theme.FieldHover,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			LayoutOrder = i,
			ZIndex = panel.Frame.ZIndex,
			Parent = panel.Content,
			ThemeTag = { BackgroundColor3 = "FieldHover" },
		})
		Corner(button, 9)
		local label = Label(button, choice.Text, Theme.Text, Theme.TextSize, Theme.FontMedium)
		label.Position = UDim2.fromOffset(10, 0)
		label.Size = UDim2.new(1, -36, 1, 0)
		label.ZIndex = panel.Frame.ZIndex
		local check = Label(button, "✓", Theme.Highlight, Theme.TextSize - 1, Theme.FontMedium)
		check.AnchorPoint = Vector2.new(1, 0.5)
		check.Position = UDim2.new(1, -8, 0.5, 0)
		check.Size = UDim2.new(0, 16, 1, 0)
		check.TextXAlignment = Enum.TextXAlignment.Center
		check.TextTransparency = 1
		check.ZIndex = panel.Frame.ZIndex
		Library:Tag(check, { TextColor3 = "Highlight" })
		entries[i] = { Button = button, Label = label, Check = check, Mode = choice.Key }

		Track(button.MouseEnter:Connect(function()
			if getMode() ~= choice.Key then
				Tween(button, { BackgroundTransparency = 0.72 }, EASE_FAST)
			end
		end))
		Track(button.MouseLeave:Connect(function()
			refresh(EASE_FAST)
		end))
		Track(button.Activated:Connect(function()
			setMode(choice.Key)
			refresh(EASE_FAST)
			window:CloseFloatingFrom(panel.Depth)
		end))
	end

	panel.OnOpen = function(info)
		refresh(info)
	end
	Track(anchor.MouseButton2Click:Connect(function()
		if Library.Binding then
			return
		end
		window:ToggleFloating(panel, anchor)
	end))
	return panel
end

local thumb_size = 18
local thumb_cell = 72
local thumb_disc_content

-- The off thumb stays white on light themes and muted on dark ones.
local function thumb_color_key(state)
	return (state or Theme.Window.G > 0.5) and "Window" or "TextDim"
end

local row_inset = 10

local function fill_row(row, right)
	row.BackgroundTransparency = 0
	Library:Tag(row, { BackgroundColor3 = "Field" })
	row.BackgroundColor3 = Theme.Field
	Corner(row, row_radius)
	Pad(row, 0, right, 0, row_inset)
end
local switch_width, switch_height = 40, 24
local thumb_inset = 12

-- Toggles and the island share this switch.
local function Switch(parent, state)
	local box = New("Frame", {
		Size = UDim2.fromOffset(switch_width, switch_height),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = state and Theme.Highlight or Theme.Track,
		BorderSizePixel = 0,
		Parent = parent,
		ThemeTag = { BackgroundColor3 = state and "Highlight" or "Track" },
	})
	Corner(box, switch_height / 2)
	-- Use scale so the spring retains fractional horizontal positions.
	local thumbInsetScale = thumb_inset / switch_width
	local thumbScale = thumb_size / switch_height
	local fill = New("Frame", {
		Size = UDim2.fromScale(thumbScale, thumbScale),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(state and 1 - thumbInsetScale or thumbInsetScale, 0.5),
		BackgroundColor3 = Theme[thumb_color_key(state)],
		BorderSizePixel = 0,
		Parent = box,
		ThemeTag = { BackgroundColor3 = thumb_color_key(state) },
	})
	Corner(fill, thumb_size / 2).CornerRadius = UDim.new(0.5, 0)
	if not thumb_disc_content and not editable_unavailable then
		const points = {}
		for index = 0, 63 do
			const angle = index * math.pi / 32
			points[#points + 1] = 128 + math.cos(angle) * 128 * thumb_size / thumb_cell
			points[#points + 1] = 128 + math.sin(angle) * 128 * thumb_size / thumb_cell
		end
		thumb_disc_content = get_editable_icon("layer-toggle-disc-subpixel", {{ points }}, thumb_cell * 2, false)
	end
	const disc = thumb_disc_content
	local thumb
	if disc then
		fill.BackgroundTransparency = 1
		thumb = New("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ImageColor3 = Theme[thumb_color_key(state)],
			ResampleMode = Enum.ResamplerMode.Default,
			Parent = box,
			ThemeTag = { ImageColor3 = thumb_color_key(state) },
		})
		thumb.ImageContent = disc
	end
	if disc then
		-- The image covers the whole switch, so both always land on the same pixels.
		const function paint_thumb()
			const zoom = 2 * thumbScale / fill.Size.Y.Scale
			const center = Vector2.new(fill.Position.X.Scale * switch_width, switch_height * 0.5)
			thumb.ImageRectOffset = Vector2.new(thumb_cell, thumb_cell) - center * zoom
			thumb.ImageRectSize = Vector2.new(switch_width, switch_height) * zoom
		end
		Track(fill:GetPropertyChangedSignal("Position"):Connect(paint_thumb))
		Track(fill:GetPropertyChangedSignal("Size"):Connect(paint_thumb))
		paint_thumb()
	end

	const switch = { Box = box }
	local paintedState
	function switch.Paint(state, info, dimmed)
		local track_key = state and "Highlight" or "Track"
		local thumb_key = thumb_color_key(state)
		TweenTheme(box, "BackgroundColor3", track_key, info)
		Tween(box, { BackgroundTransparency = dimmed and 0.38 or 0 }, info)
		if disc then
			TweenTheme(thumb, "ImageColor3", thumb_key, info)
		else
			TweenTheme(fill, "BackgroundColor3", thumb_key, info)
		end
		if paintedState == state then
			return
		end
		const animated = paintedState ~= nil and info.Time > 0 and Library.Animations.Enabled ~= false
		paintedState = state
		const goal = { Position = UDim2.fromScale(state and 1 - thumbInsetScale or thumbInsetScale, 0.5) }
		const spr = animated and Library:_GetSpr()
		if spr then
			-- The spring keeps its speed when the switch is flipped back mid-way.
			spr.target(fill, 0.7, 3, goal)
		elseif animated then
			SpringTween(fill, goal, 0.46, 0.7, 355)
		else
			if Library.Addons.Spr then
				Library.Addons.Spr.stop(fill, "Position")
			end
			fill.Position = goal.Position
		end
	end

	function switch.Press(pressed)
		const size = pressed and thumbScale * 0.82 or thumbScale
		if fill.Size.Y.Scale == size then
			return
		end
		const goal = { Size = UDim2.fromScale(size, size) }
		if pressed then
			Tween(fill, goal, TweenInfo.new(0.12))
		else
			SpringTween(fill, goal, 0.45, 0.5, 420)
		end
	end

	return switch
end

function Elements:Toggle(opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local state = opts.Default == true
	local label_inset = switch_width + 10

	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = self.Container,
	})
	fill_row(row, 6)

	local hit = New("TextButton", {
		Position = UDim2.fromOffset(-row_inset, 0),
		Size = UDim2.new(0, label_inset + row_inset, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Parent = row,
	})

	const switch = Switch(row, state)

	local labelColor, customLabel = LabelColor(opts, Theme.Text)
	local text = Label(row, opts.Text or "toggle", labelColor, Theme.TextSize, Theme.Font)
	text.Position = UDim2.fromOffset(label_inset, 0)
	text.Size = UDim2.new(1, -label_inset, 1, 0)

	local left = New("Frame", {
		Size = UDim2.new(1, -label_inset, 1, 0),
		Position = UDim2.fromOffset(label_inset, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = row,
	})
	text.Parent = left
	text.AutomaticSize = Enum.AutomaticSize.None
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.TextWrapped = false
	text.Size = UDim2.new(1, 0, 1, 0)

	text.Position = UDim2.fromOffset(0, 0)
	text.LayoutOrder = 1
	local hintMark
	if opts.Hint then
		hintMark = MakeHint(self, left, opts.Hint, 2)
	end

	local right
	local function syncInlineLabel()
		local scale = GetFrameOffsetScale(left)
		local available = math.max(left.AbsoluteSize.X / scale, 0)
		local float = self.Float
		if float and float.FitContents then
			local controls = right and right.AbsoluteSize.X / scale or 0
			local hintSpace = hintMark and (hintMark.Size.X.Offset + 8) or 0
			local padding = float.Padding
			local minimum = label_inset
				+ math.ceil(MeasureRenderedTextWidth(text, text.Text))
				+ 2
				+ hintSpace
				+ (controls > 0 and controls + 10 or 0)
				+ row_inset + 6
				+ padding.PaddingLeft.Offset
				+ padding.PaddingRight.Offset
			minimum = math.ceil(minimum)
			float.ContentWidths = float.ContentWidths or setmetatable({}, { __mode = "k" })
			if float.ContentWidths[row] ~= minimum then
				float.ContentWidths[row] = minimum
				if float.RequestPosition then
					float.RequestPosition()
				end
			end
		end
		if hintMark then
			local hintWidth = hintMark.Size.X.Offset
			local gap = 8
			local maxTextWidth = math.max(0, available - hintWidth - gap)

			local measured = MeasureRenderedTextWidth(text, text.Text)
			local textWidth = math.min(math.ceil(measured) + (float and float.FitContents and 2 or 0), maxTextWidth)
			text.Size = UDim2.new(0, math.max(0, textWidth), 1, 0)
			hintMark.Position = UDim2.new(0, textWidth + gap, 0.5, 0)
		else
			text.Size = UDim2.new(1, 0, 1, 0)
		end
		hit.Size = UDim2.new(0, math.floor(row_inset + label_inset + available + 0.5), 1, 0)
	end
	Track(left:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncInlineLabel))
	Track(text:GetPropertyChangedSignal("TextBounds"):Connect(syncInlineLabel))
	task.defer(syncInlineLabel)

	right = New("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = row,
	})
	local rightList = List(right, 8, Enum.FillDirection.Horizontal)
	rightList.VerticalAlignment = Enum.VerticalAlignment.Center
	rightList.HorizontalAlignment = Enum.HorizontalAlignment.Right

	local owner = self
	local function syncRow()
		local s = GetFrameOffsetScale(right)
		local w = right.AbsoluteSize.X / s
		left.Size = UDim2.new(1, -(label_inset + (w > 0 and w + 10 or 0)), 1, 0)
		task.defer(syncInlineLabel)
	end
	Track(right:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncRow))
	syncRow()

	local pickerCount = 0
	local api = { Instance = row, State = state, Pickers = {} }

	local function paint_switch(info)
		switch.Paint(state, info, api.Enabled == false and api.Dimmed == true)
	end

	Library:OnRepaint(function()
		paint_switch(TweenInfo.new(0))
	end, row)

	local hovered = false
	const function paint_text(info)
		if customLabel then
			return
		end
		const dimmed = api.Enabled == false and api.Dimmed == true
		TweenTheme(text, "TextColor3", dimmed and "TextDim" or state and "Accent" or hovered and "TextBright" or "Text", info)
	end
	paint_text(TweenInfo.new(0))

	local function render(animate)
		local info = animate and TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			or TweenInfo.new(0)
		paint_text(info)
		paint_switch(info)
	end

	function api:SetInputEnabled(value, dim)
		const enabled = value ~= false
		const dimmed = not enabled and dim == true
		if api.Enabled == enabled and api.Dimmed == dimmed then
			return api
		end
		api.Enabled = enabled
		api.Dimmed = dimmed
		hit.Visible = api.Enabled
		paint_text(EASE_FAST)
		paint_switch(EASE_FAST)
		return api
	end

	local readGearSlider
	local read_gear_toggle

	function api:Set(value, silent, from_input)
		local nextState = value and true or false
		local changed = state ~= nextState
		state = nextState
		api.State = state
		if changed and from_input then
			Library:_play_click(state)
		end
		if flag then
			Library.Flags[flag] = state
			Library:MarkDirty(flag)
		end
		render(true)
		Library:RefreshHotkeys()
		if not silent then
			Library.LastToggleInteraction = {
				Api = api,
				Flag = flag,
				State = state,
				At = os.clock(),
			}
			if changed and not Library.LoadingConfig and Library.WatermarkEnabled
				and not (owner.Float and owner.Float.RegisterSlider)
			then
				Library:ShowWatermarkToggle(opts.Text, state, read_gear_toggle, readGearSlider, false, nil, nil, nil, row)
			end
			Library:SafeCallback(opts.Text or "toggle", opts.Callback, state)
		end
	end

	-- A key tap can be shorter than the squeeze, so the thumb is let go on a timer.
	const function tap_thumb()
		switch.Press(true)
		task.delay(0.12, switch.Press, false)
	end
	Track(hit.MouseButton1Down:Connect(function()
		if api.Enabled ~= false then
			switch.Press(true)
		end
	end))
	Track(hit.InputBegan:Connect(Ripple(row)))
	Track(hit.MouseButton1Up:Connect(function()
		switch.Press(false)
	end))
	Track(hit.Activated:Connect(function()
		if api.Enabled == false then
			return
		end
		api:Set(not state, false, true)
	end))
	Track(hit.MouseEnter:Connect(function()
		if api.Enabled == false then
			return
		end
		TweenTheme(row, "BackgroundColor3", "FieldHover", EASE_FAST)
		hovered = true
		paint_text(EASE_FAST)
	end))
	Track(hit.MouseLeave:Connect(function()
		switch.Press(false)
		TweenTheme(row, "BackgroundColor3", "Field", EASE_FAST)
		hovered = false
		paint_text(EASE_FAST)
	end))

	function api:Keybind(bindOpts)
		bindOpts = bindOpts or {}
		local key = NormalizeKeybindKey(bindOpts.Default)
		local mode = string.lower(bindOpts.Mode or "toggle")
		if mode == "press" then
			mode = "toggle"
		end
		if mode ~= "toggle" and mode ~= "hold" and mode ~= "always" then
			mode = "toggle"
		end
		local chipHeight = keybind_chip_height
		local pill = New("TextButton", {
			Size = UDim2.fromOffset(52, chipHeight),
			AutomaticSize = Enum.AutomaticSize.None,
			BackgroundColor3 = Theme.Group,
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			LayoutOrder = 20,
			Parent = right,
		})

		local pl = Label(pill, "", Theme.TextDim, Theme.TextSize - 1, Theme.FontMedium)
		pl.Size = UDim2.fromScale(1, 1)
		pl.TextXAlignment = Enum.TextXAlignment.Center

		local bindFlag = bindOpts.Flag
		if bindFlag == nil and flag then
			bindFlag = tostring(flag) .. "__keybind"
		elseif bindFlag == false then
			bindFlag = nil
		end
		local listening = false
		local held_key
		local releaseCapture
		local pillWidthTween
		local pillWidthInitialized = false
		local bindTextFadeTicket = 0
		local bindTextFadeTween
		local bindTextInitialized = false
		local displayedBindText

		local function measurePillWidth(richText)
			local plainText = tostring(richText or ""):gsub("<[^>]->", "")
			return keybind_chip_width(MeasureRenderedTextWidth(pl, plainText))
		end

		local function tweenPillWidth(richText)
			local targetWidth = measurePillWidth(richText)
			local targetHeight = chipHeight

			if pillWidthTween then
				pillWidthTween:Cancel()
				pillWidthTween = nil
			end

			if not pillWidthInitialized then
				pillWidthInitialized = true
				pill.Size = UDim2.fromOffset(targetWidth, targetHeight)
				return
			end

			if math.abs(pill.Size.X.Offset - targetWidth) <= 1 and pill.Size.Y.Offset == targetHeight then
				return
			end

			pillWidthTween = TweenService:Create(
				pill,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.fromOffset(targetWidth, targetHeight) }
			)
			pillWidthTween:Play()
		end

		local syncBindText = BindBadgeMotion(pill, pl, function()
			return listening
		end, function()
			return api.Enabled ~= false
		end)

		local function release_hold(from_input)
			if not held_key then
				return
			end
			held_key = nil
			if from_input == true then
				tap_thumb()
			end
			api:Set(false, false, from_input == true)
		end

		local function refresh(skipStateWrite)
			local bindText = KeybindDisplay(key, listening)
			syncBindText(skipStateWrite)

			if bindFlag and not skipStateWrite then
				Library.Flags[bindFlag] = key or ""
				Library:MarkDirty(bindFlag)
			end
			Library:RefreshHotkeys()

			if skipStateWrite or not bindTextInitialized then
				bindTextFadeTicket += 1
				if bindTextFadeTween then
					bindTextFadeTween:Cancel()
					bindTextFadeTween = nil
				end
				bindTextInitialized = true
				displayedBindText = bindText
				pl.Text = bindText
				SetVisual(pl, "TextTransparency", 0)
				tweenPillWidth(bindText)
				return
			end

			bindTextFadeTicket += 1
			local ticket = bindTextFadeTicket
			if bindTextFadeTween then
				bindTextFadeTween:Cancel()
				bindTextFadeTween = nil
			end
			if displayedBindText == bindText then
				SetVisual(pl, "TextTransparency", 0)
				return
			end

			bindTextFadeTween = Tween(
				pl,
				{ TextTransparency = 0.65 },
				TweenInfo.new(0.045, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			)

			bindTextFadeTween.Completed:Once(function(status)
				if status ~= Enum.PlaybackState.Completed or ticket ~= bindTextFadeTicket or not pl.Parent then
					return
				end

				displayedBindText = bindText
				pl.Text = bindText
				tweenPillWidth(bindText)
				SetVisual(pl, "TextTransparency", 0.65)

				bindTextFadeTween = Tween(
					pl,
					{ TextTransparency = 0 },
					TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				)

				bindTextFadeTween.Completed:Once(function()
					if ticket == bindTextFadeTicket then
						bindTextFadeTween = nil
					end
				end)
			end)
		end

		Library:RegisterHotkey(function()
			return {
				Label = opts.Text or "toggle",
				Key = key,
				Mode = mode,
				Active = mode == "always" or state,
				Visible = key ~= nil,
			}
		end)

		for _, property in { "FontFace", "TextSize" } do
			Track(pl:GetPropertyChangedSignal(property):Connect(function()
				tweenPillWidth(pl.Text)
			end))
		end

		refresh()
		Library:OnRepaint(function()
			refresh(true)
		end, pill)

		if bindFlag then
			Library:Register(bindFlag, {
				Type = "Keybind",
				Get = function()
					return key or ""
				end,
				Set = function(v)
					release_hold()
					key = NormalizeKeybindKey(v)
					listening = false
					if releaseCapture then
						releaseCapture()
						releaseCapture = nil
					end
					refresh()
				end,
			})
		end

		Track(pill.Activated:Connect(function(input)
			if BindingInputBlocked(input) or api.Enabled == false then
				return
			end
			release_hold()
			listening = true
			refresh()
			releaseCapture = StartKeybindCapture(pill, function(name)
				key = name
				listening = false
				refresh()
			end, function()
				releaseCapture = nil
				if listening then
					listening = false
					if pill.Parent then
						refresh()
					end
				end
			end)
		end))
		Track(UserInputService.InputBegan:Connect(function(input, gpe)
			if not key or mode == "always" or api.Enabled == false or BindingInputBlocked(input) then
				return
			end
			const name = KeyName(input)
			if name ~= key or KeybindInputProcessed(input, gpe) then
				return
			end
			if mode == "hold" then
				if held_key then
					return
				end
				held_key = name
				tap_thumb()
				api:Set(true, false, true)
			else
				tap_thumb()
				api:Set(not state, false, true)
			end
		end))
		Track(UserInputService.InputEnded:Connect(function(input)
			if held_key and KeyName(input) == held_key then
				release_hold(true)
			end
		end))
		Track(UserInputService.WindowFocusReleased:Connect(release_hold))

		local function setMode(nextMode)
			nextMode = string.lower(tostring(nextMode or ""))
			if nextMode ~= "toggle" and nextMode ~= "hold" and nextMode ~= "always" then
				return
			end
			local previous = mode
			if previous ~= nextMode then
				release_hold()
			end
			mode = nextMode
			if bindFlag then
				Library:MarkDirty(tostring(bindFlag) .. "__mode")
			end
			if mode == "always" then
				api:Set(true)
			elseif previous == "always" then
				api:Set(false)
			else
				Library:RefreshHotkeys()
			end
		end
		if bindFlag then
			Library:Register(tostring(bindFlag) .. "__mode", {
				Type = "KeybindMode",
				Get = function()
					return mode
				end,
				Set = setMode,
			})
		end
		AttachKeybindModeMenu(owner, pill, function()
			return mode
		end, setMode)
		if mode == "always" and not state then
			api:Set(true, true)
		end
		return api
	end

	function api:ColorPicker(pickerOpts)
		pickerOpts = pickerOpts or {}
		pickerCount = pickerCount + 1
		local swatch = ColorSwatch(right, {
			Size = UDim2.fromOffset(24, 13),
			BackgroundColor3 = pickerOpts.Default or Color3.fromRGB(255, 255, 255),
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			LayoutOrder = pickerCount,
			Parent = right,
		})
		local picker = BuildColorPicker(owner, swatch, pickerOpts)
		api.Pickers[pickerCount] = picker
		return api
	end

	function api:Gear(builder)
		local gear = New("TextButton", {
			Size = UDim2.fromOffset(28, 28),
			Text = "",
			BackgroundColor3 = Theme.FieldHover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			LayoutOrder = 30,
			Parent = right,
		})
		local gearCorner = Corner(gear, 14)
		local gearAsset = ResolveIcon("sliders-horizontal") or "rbxassetid://84508635522572"
		local gearIcon = AttachIcon(gear, gearAsset, Theme.TextDim, 16, "sliders-horizontal")
		gearIcon.Size = UDim2.fromOffset(20, 20)
		gearIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		gearIcon.Position = UDim2.fromScale(0.5, 0.5)
		Library:Tag(gearIcon, { ImageColor3 = "TextDim" })
		Library:Tag(gear, { BackgroundColor3 = "FieldHover" })
		local window = owner.Window
		local panel = window:CreateFloating(256, false, owner.Float, 16)
		local showGearSlider = opts.gear_to_island == true or opts.geartoisland == true or opts.GearToIsland == true
		local preferredSlider = opts.GearIslandSlider
		const preferred_toggle = opts.gear_island_toggle or opts.GearIslandToggle
		local toggle_rank, slider_rank = 0, 0
		-- An option marked with Island = true wins over every setting on the toggle itself.
		const function island_rank(item, item_flag, preferred, other)
			if item.Island == true then
				return 3
			end
			if not showGearSlider or other ~= nil then
				return 0
			end
			if preferred == nil then
				return item.IslandPrimary == true and 2 or 1
			end
			return preferred == item_flag and 2 or preferred == item.Text and 1 or 0
		end
		panel.register_toggle = function(read_toggle, toggle_flag, item)
			const rank = island_rank(item, toggle_flag, preferred_toggle, preferredSlider)
			if rank > toggle_rank then
				toggle_rank = rank
				read_gear_toggle = read_toggle
				if rank == 3 and slider_rank < 3 then
					readGearSlider = nil
				end
			end
		end
		panel.RegisterSlider = function(readSlider, sliderFlag, item)
			const rank = island_rank(item, sliderFlag, preferredSlider, preferred_toggle)
			if rank > slider_rank and (rank == 3 or toggle_rank < 3) then
				slider_rank = rank
				readGearSlider = readSlider
			end
		end
		panel.KeepInsideWindow = true
		panel.PreferSide = true
		panel.KeepTopOnContentResize = true
		panel.SkipOpenSlide = true
		panel.SkipCloseSlide = true
		panel.EasingStyle = Enum.EasingStyle.Exponential
		panel.OpenTimeScale = 0.9
		panel.CloseTimeScale = 0.65
		panel.Padding.PaddingTop = UDim.new(0, 8)
		panel.Padding.PaddingBottom = UDim.new(0, 10)
		panel.Padding.PaddingLeft = UDim.new(0, 12)
		panel.Padding.PaddingRight = UDim.new(0, 12)

		local header = New("Frame", {
			Size = UDim2.new(1, 0, 0, 25),
			BackgroundTransparency = 1,
			LayoutOrder = 0,
			Parent = panel.Content,
		})
		local title =
			Label(header, tostring(opts.Text or "options"), Theme.TextBright, Theme.TextSize, Theme.FontMedium)
		title.Position = UDim2.fromOffset(4, 0)
		title.Size = UDim2.new(1, -8, 1, 0)
		title.RichText = false
		title.TextTruncate = Enum.TextTruncate.AtEnd
		Library:Tag(title, { TextColor3 = "TextBright" })

		const body = New("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			LayoutOrder = 1,
			Parent = panel.Content,
		})
		const scroll = New("ScrollingFrame", {
			ScrollHint = false,
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollingEnabled = false,
			ScrollBarThickness = 0,
			Parent = body,
		})
		const inset = 4
		const settings = New("Frame", {
			Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.new(1, -inset * 2, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = scroll,
		})
		const list = List(settings, 8)
		local gearPrefix = tostring(flag or opts.Text or "toggle") .. "."
		local content = NewContainer(window, settings, panel, gearPrefix)
		if builder then
			builder(content)
		end

		const hint_height = 22
		const top_fade = New("Frame", {
			Size = UDim2.new(1, 0, 0, 9),
			Visible = false,
			Interactable = false,
			BackgroundColor3 = Theme.PopupBg,
			BorderSizePixel = 0,
			ZIndex = scroll.ZIndex + 1,
			Parent = body,
			ThemeTag = { BackgroundColor3 = "PopupBg" },
		})
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new(0, 1),
			Parent = top_fade,
		})
		const hint = New("Frame", {
			Size = UDim2.new(1, 0, 0, hint_height),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			Visible = false,
			Interactable = false,
			BackgroundColor3 = Theme.PopupBg,
			BorderSizePixel = 0,
			ZIndex = scroll.ZIndex + 1,
			Parent = body,
			ThemeTag = { BackgroundColor3 = "PopupBg" },
		})
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 0.72),
				NumberSequenceKeypoint.new(0.76, 0),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = hint,
		})
		for _, side in { -1, 1 } do
			const bar = New("Frame", {
				Size = UDim2.fromOffset(8, 2),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, side * 2.7, 1, -7),
				Rotation = -side * 36,
				BackgroundColor3 = Theme.TextDim,
				BorderSizePixel = 0,
				ZIndex = hint.ZIndex + 1,
				Parent = hint,
				ThemeTag = { BackgroundColor3 = "TextDim" },
			})
			Corner(bar, 1)
		end

		local wheel_until = 0
		local scroll_motion
		local displayed_y = scroll.CanvasPosition.Y

		local content_height = 0
		local top_shown = false
		local hint_shown = false
		const hint_in = TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		const hint_out = TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		const hint_instant = TweenInfo.new(0)

		const function sync_scroll_hint()
			const units = scroll.AbsoluteCanvasSize.Y / math.max(1, scroll.CanvasSize.Y.Offset)
			const first = inset * units
			const last = (inset + content_height) * units
			const viewport_bottom = displayed_y + scroll.AbsoluteWindowSize.Y
			const clipped_top = scroll.ScrollingEnabled and displayed_y > first + 1
			const clipped_bottom = scroll.ScrollingEnabled and last > viewport_bottom + 1
			const animate = panel.Open and Library.Animations.Enabled ~= false
			if top_shown ~= clipped_top then
				top_shown = clipped_top
				Fade(top_fade, clipped_top, animate and (clipped_top and hint_in or hint_out) or hint_instant, nil, true, true)
			end
			if hint_shown ~= clipped_bottom then
				hint_shown = clipped_bottom
				Fade(hint, clipped_bottom, animate and (clipped_bottom and hint_in or hint_out) or hint_instant, nil, true, true)
			end
		end
		const function paint_scroll()
			const canvas = math.max(1, scroll.AbsoluteCanvasSize.Y)
			const shift = (scroll.CanvasPosition.Y - displayed_y) / canvas
			settings.Position = UDim2.new(0, inset, shift, inset)
			sync_scroll_hint()
		end

		const function stop_scroll()
			if scroll_motion then
				scroll_motion:Disconnect()
				scroll_motion = nil
			end
			displayed_y = scroll.CanvasPosition.Y
			paint_scroll()
		end

		Track(scroll.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel and scroll.ScrollingEnabled then
				wheel_until = os.clock() + 0.25
			end
		end))
		Track(scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			if not panel.Open or Library.Animations.Enabled == false
				or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
				or (not scroll_motion and os.clock() >= wheel_until)
			then
				stop_scroll()
				return
			end
			paint_scroll()
			if scroll_motion then
				return
			end
			scroll_motion = RunService.PreRender:Connect(function(dt)
				const target = scroll.CanvasPosition.Y
				if not panel.Open or math.abs(target - displayed_y) < 0.35 then
					stop_scroll()
					return
				end
				displayed_y += (target - displayed_y) * (1 - math.exp(-22 * dt))
				paint_scroll()
			end)
		end))
		scroll.Destroying:Once(function()
			if scroll_motion then
				scroll_motion:Disconnect()
			end
		end)
		Track(scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(sync_scroll_hint))
		Track(scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(sync_scroll_hint))

		const function resize_settings()
			const scale = GetFrameRenderScale(scroll)
			content_height = list.AbsoluteContentSize.Y / scale
			const height = math.ceil(content_height) + inset * 2
			const limit = math.max(24, math.min(240, math.floor(window.Main.AbsoluteSize.Y / scale) - 96))
			const overflowing = height > limit
			const viewport_height = math.min(height, limit)
			scroll.CanvasSize = UDim2.fromOffset(0, height)
			scroll.Size = UDim2.new(1, 0, 0, viewport_height)
			body.Size = scroll.Size
			scroll.ScrollingEnabled = overflowing
			if not overflowing then
				scroll.CanvasPosition = Vector2.zero
				stop_scroll()
			else
				sync_scroll_hint()
			end
		end
		Track(list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize_settings))
		Track(window.Main:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize_settings))
		resize_settings()

		local hovered = false
		local function paint_icon(immediate)
			local selected = panel.Open
			local info = TweenInfo.new(
				(immediate or Library.Animations.Enabled == false) and 0 or 0.15,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			)
			TweenTheme(gear, "BackgroundColor3", selected and "Highlight" or "FieldHover", info)
			Tween(gear, { BackgroundTransparency = (selected or hovered) and 0 or 1 }, info)
			TweenTheme(gearIcon, "ImageColor3", selected and "Window" or (hovered and "TextBright" or "TextDim"), info)
			Tween(gearCorner, { CornerRadius = UDim.new(0, selected and 9 or 14) }, info)
		end
		Library:OnRepaint(function()
			paint_icon(true)
		end, gear)
		local frame = panel.Frame
		-- A sibling surface can move without affecting the popup's automatic layout.
		local surface = New("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.PopupBg,
			BorderSizePixel = 0,
			Visible = false,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			Selectable = false,
			ZIndex = frame.ZIndex - 1,
			Parent = frame.Parent,
			ThemeTag = { BackgroundColor3 = "PopupBg" },
		})
		Corner(surface, 16)
		panel.HitSurface = surface
		local border = frame:FindFirstChildOfClass("UIStroke")
		if border then
			border.Parent = surface
		end
		const shadow = frame:FindFirstChildOfClass("UIShadow")
		if shadow then
			shadow.Parent = surface
		end
		SetVisual(frame, "BackgroundTransparency", 1)
		local surfaceScale = New("UIScale", { Scale = 1, Parent = surface })
		local surfaceMotion
		local function sync_surface()
			local size = frame.AbsoluteSize / GetFrameOffsetScale(frame)
			local anchor = frame.AnchorPoint
			surface.Size = UDim2.fromOffset(size.X, size.Y)
			surface.Position = frame.Position + UDim2.fromOffset(
				size.X * (0.5 - anchor.X), size.Y * (0.5 - anchor.Y)
			)
		end
		frame:GetPropertyChangedSignal("Position"):Connect(sync_surface)
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync_surface)
		frame.Destroying:Once(function()
			if surfaceMotion then
				surfaceMotion:Cancel()
			end
			surface:Destroy()
		end)

		panel.AnimateVisibility = function(opening, info, on_complete)
			paint_icon()
			if surfaceMotion then
				surfaceMotion:Cancel()
				surfaceMotion = nil
			end
			sync_surface()
			if opening and not surface.Visible then
				surfaceScale.Scale = 0.88
			end
			local goal = opening and 1 or 0.88
			if info.Time > 0 then
				local surfaceInfo = opening and TweenInfo.new(info.Time * 1.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
					or info
				surfaceMotion = Tween(surfaceScale, { Scale = goal }, surfaceInfo)
			else
				surfaceScale.Scale = goal
			end
			Fade(surface, opening, info, nil, true)
			Fade(frame, opening, info, on_complete, true)
		end
		Track(gear.MouseEnter:Connect(function()
			hovered = true
			paint_icon()
		end))
		Track(gear.MouseLeave:Connect(function()
			hovered = false
			paint_icon()
		end))
		Track(gear.Activated:Connect(function()
			window:ToggleFloating(panel, gear)
		end))
		return api
	end

	Disableable(api, { text, boxStroke }, opts)
	const register_toggle = self.Float and self.Float.register_toggle
	if register_toggle then
		register_toggle(function()
			return state, opts.Text
		end, flag, opts)
	end

	if flag then
		Library.Flags[flag] = state
		Library:Register(flag, {
			Type = "Toggle",
			Api = api,
			Get = function()
				return state
			end,
			Set = function(v)
				api:Set(v == true)
			end,
		})
	end
	render(false)
	if state then
		Library:SafeCallback(opts.Text or "toggle", opts.Callback, state)
	end
	return api
end

-- Dropdowns and the player list share this field.
local function SearchField(parent, placeholder, height, color_key)
	const field = New("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = Theme[color_key],
		BorderSizePixel = 0,
		Parent = parent,
		ThemeTag = { BackgroundColor3 = color_key },
	})
	Corner(field, height / 2)
	const stroke = Stroke(field, Theme.Highlight, 1, 1)
	Library:Tag(stroke, { Color = "Highlight" })
	const icon = AttachIcon(field, "magnifying-glass", Theme.TextDim, 16)
	if icon then
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 10, 0.5, 0)
	end
	const inset = icon and 34 or 14
	const box = New("TextBox", {
		Size = UDim2.new(1, -inset - 10, 1, 0),
		Position = UDim2.fromOffset(inset, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = placeholder,
		PlaceholderColor3 = Theme.TextDim,
		TextColor3 = Theme.TextBright,
		TextSize = Theme.TextSize,
		Font = Theme.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = field,
		ThemeTag = { PlaceholderColor3 = "TextDim", TextColor3 = "TextBright" },
	})
	const function paint_focus(focused)
		Tween(stroke, { Transparency = focused and 0.4 or 1 }, EASE_FAST)
		if icon then
			TweenTheme(icon, "ImageColor3", focused and "Highlight" or "TextDim", EASE_FAST)
		end
	end
	Track(box.Focused:Connect(function()
		paint_focus(true)
	end))
	Track(box.FocusLost:Connect(function()
		paint_focus(false)
	end))
	return field, box
end

function Elements:Dropdown(opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local function resolveOptions(source, fallback)
		if type(source) == "function" then
			local ok, result = pcall(source)
			return ok and type(result) == "table" and result or fallback
		end
		return type(source) == "table" and source or fallback
	end
	local player_source, revision
	if opts.player_options and opts.Options == nil then
		if not Library.roster_revision then
			Library.roster_revision = 0
			const function invalidate()
				Library.roster_revision += 1
			end
			Track(Players.PlayerAdded:Connect(invalidate))
			Track(Players.PlayerRemoving:Connect(function()
				task.defer(invalidate)
			end))
		end
		player_source = function()
			const names = {}
			for _, plr in Players:GetPlayers() do
				if plr ~= Players.LocalPlayer then
					table.insert(names, plr.Name)
				end
			end
			table.sort(names)
			return names
		end
		opts.Options = player_source
		revision = Library.roster_revision
	end
	local optionsSource = opts.Options
	local values = resolveOptions(optionsSource, {})
	local multi = opts.Multi == true
	local selected = opts.Default
	if multi then
		selected = opts.Default or {}
	elseif selected == nil and not opts.player_options then
		selected = values[1]
	end
	local ownerWindow = self.Window

	local block = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	List(block, 6)

	local shell = New("Frame", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = 2,
		Parent = block,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	local shellCorner = Corner(shell, row_radius)
	local shellStroke = Stroke(shell, Theme.BorderSoft, 1, 1)
	Library:Tag(shellStroke, { Color = "BorderSoft" })

	local button = New("TextButton", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = shell,
	})
	Track(button.InputBegan:Connect(Ripple(shell)))
	local value = Label(button, "", Theme.TextBright)
	value.Position = UDim2.fromOffset(14, 0)
	value.Size = UDim2.new(1, -48, 1, 0)
	value.TextTruncate = Enum.TextTruncate.AtEnd
	local caption
	local caption_width = 0
	if opts.Text then
		value.TextXAlignment = Enum.TextXAlignment.Right
		caption = Label(button, opts.Text, (LabelColor(opts, Theme.Text)))
		caption.Position = UDim2.fromOffset(14, 0)
		caption.TextTruncate = Enum.TextTruncate.AtEnd
	end
	local arrow = New("Frame", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0.5, 0),
		BackgroundTransparency = 1,
		BackgroundColor3 = Theme.Group,
		BorderSizePixel = 0,
		Parent = button,
		ThemeTag = { BackgroundColor3 = "Group" },
	})
	Corner(arrow, 10)
	local chev = Chevron(arrow, Theme.TextDim)
	chev.AnchorPoint = Vector2.new(0.5, 0.5)
	chev.Position = UDim2.fromScale(0.5, 0.5)

	const clear_missing = New("TextButton", {
		Name = "ClearMissingSelections",
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -32, 0, toggle_row_height / 2),
		Text = "×",
		TextColor3 = Theme.TextDim,
		TextSize = Theme.TextSize,
		BackgroundColor3 = Theme.Group,
		BorderSizePixel = 0,
		AutoButtonColor = true,
		Visible = false,
		ZIndex = button.ZIndex + 1,
		Parent = shell,
		ThemeTag = { BackgroundColor3 = "Group", TextColor3 = "TextDim" },
	})
	Corner(clear_missing, 8)

	-- The name keeps up to 60% of the row, and the value gets the rest.
	const function layout_value()
		const trailing = clear_missing.Visible and 58 or 34
		local left = 14
		if caption then
			const room = button.AbsoluteSize.X / GetFrameRenderScale(button) - 14 - trailing
			const shown = math.min(caption_width, math.max(0, math.floor(room * 0.6)))
			caption.Size = UDim2.new(0, shown, 1, 0)
			left += shown + 12
		end
		value.Position = UDim2.fromOffset(left, 0)
		value.Size = UDim2.new(1, -left - trailing, 1, 0)
	end
	if caption then
		Track(button:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout_value))
		task.spawn(function()
			caption_width = math.ceil(MeasureRenderedTextWidth(caption, caption.Text) * 1.06) + 1
			layout_value()
		end)
	end

	local panel = New("Frame", {
		Position = UDim2.fromOffset(0, toggle_row_height),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = Theme.Field,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = shell,
		ThemeTag = { BackgroundColor3 = "Field" },
	})

	local panelTopPadding = 2 + (tonumber(opts.PanelTopPadding) or 0)
	local panelBottomPadding = 6 + (tonumber(opts.PanelBottomPadding) or 0)
	local panelSidePadding = 6
	local searchHeight, searchGap = 34, 6
	local option_height, option_gap = 34, 2
	local open_radius = option_height / 2 + panelSidePadding

	local content = New("Frame", {
		Position = UDim2.fromOffset(panelSidePadding, panelTopPadding),
		Size = UDim2.new(1, -2 * panelSidePadding, 1, -panelTopPadding - panelBottomPadding),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = panel,
	})

	local searchField, searchBox = SearchField(content, "search", searchHeight, "Section")
	searchField.LayoutOrder = 1
	searchField.BackgroundTransparency = 0.35
	searchField.Visible = false

	local scroller = New("ScrollingFrame", {
		ScrollHint = { InlineDropdown = true, PixelChevron = true },
		Size = UDim2.new(1, 0, 0, 24),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ClipsDescendants = true,
		Parent = content,
	})

	List(scroller, option_gap)

	local api = { Instance = block, Open = false, Options = values }
	InlineDropdowns[shell] = api
	Track(shell.Destroying:Connect(function()
		InlineDropdowns[shell] = nil
		if Library.DropdownOptionsConnection and not next(InlineDropdowns) then
			Library.DropdownOptionsConnection:Disconnect()
			Library.DropdownOptionsConnection = nil
		end
		if ownerWindow.OpenInlineDropdown == api then
			ownerWindow.OpenInlineDropdown = nil
		end
	end))
	const rows = {}
	local sizeTween
	local arrowTween
	local shellColorTween
	local panelHeight = 0
	local openHeight = toggle_row_height
	local resizeShell
	local resizeTicket = 0
	local openingRevealPending = false
	local resettingSearch = false

	local function display()
		if multi then
			if #selected == 0 then
				return opts.Empty or "none"
			end
			return table.concat(selected, ", ")
		end
		if selected == nil then
			return tostring(opts.Empty or "none")
		end
		local optionText = opts.OptionLabel and opts.OptionLabel(selected) or selected
		return tostring(optionText)
	end

	local function isPicked(v, pickedStrings)
		if pickedStrings and type(v) == "string" then
			return pickedStrings[v] == true
		end
		if multi then
			for _, x in selected do
				if x == v then
					return true
				end
			end
			return false
		end
		return selected == v
	end

	local function option_transparency(row)
		if row.Picked then
			return row.Hovered and 0.72 or 0.8
		end
		return row.Hovered and 0.93 or 1
	end

	-- Hovered rows stay see-through, so the ripple passes under them without a hole.
	local function paint_option(row, info)
		if row.Picked or row.Hovered then
			TweenTheme(row.Button, "BackgroundColor3", row.Picked and "Highlight" or "TextBright", info)
		end
		Tween(row.Button, { BackgroundTransparency = option_transparency(row) }, info)
	end

	local function show_check(row)
		if row.Picked and not row.Check then
			row.Check = AttachIcon(row.Button, "check", Theme.Highlight, 16)
			if row.Check then
				row.Check.AnchorPoint = Vector2.new(1, 0.5)
				row.Check.Position = UDim2.new(1, -10, 0.5, 0)
				Library:Tag(row.Check, { ImageColor3 = "Highlight" })
				if openingRevealPending then
					SetVisual(row.Check, "ImageTransparency", 1)
				end
			end
		end
		if row.Check then
			row.Check.Visible = row.Picked
		end
	end

	local function refresh(repaint, colors_only)
		local valueText = display()
		if value.Text ~= valueText then
			value.Text = valueText
		end
		local missing = selected ~= nil and rows[selected] == nil
		if multi then
			missing = false
			for _, item in selected do
				if not rows[item] then
					missing = true
					break
				end
			end
		end
		if clear_missing.Visible ~= missing then
			clear_missing.Visible = missing
			layout_value()
		end
		local colorTags = opts.ValueColorTags
		local valueKey = colorTags and colorTags[selected] or (string.lower(valueText) == "none" and "TextDim" or "TextBright")
		Library:Tag(value, { TextColor3 = valueKey })
		Tween(value, { TextColor3 = Theme[valueKey] }, EASE_FAST)
		local pickedStrings
		if multi then
			pickedStrings = {}
			for _, item in selected do
				if type(item) == "string" then
					pickedStrings[item] = true
				end
			end
		end
		for v, row in rows do
			local picked = isPicked(v, pickedStrings)
			local rowKey = colorTags and colorTags[v] or (picked and "TextBright" or "Text")
			if opts.player_options and (not colorTags or not colorTags[v]) then
				const plr = type(v) == "string" and Players:FindFirstChild(v)
				if plr and plr:IsA("Player") then
					const relation = Library:GetPlayerRelation(plr)
					if relation == "friendly" then
						rowKey = "TextCode"
					elseif relation == "enemy" then
						rowKey = "Danger"
					end
				end
			end
			if repaint or row.Picked ~= picked then
				row.Picked = picked
				show_check(row)
				paint_option(row, EASE_FAST)
			end
			if repaint or row.TextKey ~= rowKey then
				row.TextKey = rowKey
				Library:Tag(row.Text, { TextColor3 = rowKey })
				Tween(row.Text, { TextColor3 = Theme[rowKey] }, EASE_FAST)
			end
		end
		if flag and not colors_only then
			Library.Flags[flag] = selected
			Library:MarkDirty(flag)
		end
	end

	local function calculateHeight(shown)
		local rowContentHeight = math.max(shown, 1) * option_height + math.max(shown - 1, 0) * option_gap
		local rowsHeight = math.min(rowContentHeight, opts.MaxHeight or 190)
		-- The scroll hint is a sibling, so both need the same explicit viewport origin.
		local searchSpace = searchField.Visible and searchHeight + searchGap or 0
		scroller.Position = UDim2.fromOffset(0, searchSpace)
		scroller.Size = UDim2.new(1, 0, 0, rowsHeight)
		scroller.CanvasSize = UDim2.new(0, 0, 0, rowContentHeight)

		panelHeight = rowsHeight + panelTopPadding + panelBottomPadding + searchSpace
		openHeight = toggle_row_height + panelHeight
		panel.Size = UDim2.new(1, 0, 0, panelHeight)
		return openHeight
	end

	local function applyFilter(animateResize, layoutOnly)
		local query = searchField.Visible and string.lower(searchBox.Text) or ""
		local shown = 0
		for _, v in values do
			local row = rows[v]
			if row then
				local visible = query == ""
					or string.find(row.SearchText or string.lower(tostring(v)), query, 1, true) ~= nil
				if row.Button.Visible ~= visible then
					row.Button.Visible = visible
				end
				if visible then
					shown = shown + 1
				end
			end
		end
		calculateHeight(shown)
		if api.Open and not layoutOnly then
			local info = animateResize and TweenInfo.new(0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
				or TweenInfo.new(0)
			resizeShell(openHeight, info)
		end
	end

	local optionFadeTweens = {}
	local function fadeOptions(alpha, duration)
		for _, tween in optionFadeTweens do
			pcall(function()
				tween:Cancel()
			end)
		end
		table.clear(optionFadeTweens)
		local info = TweenInfo.new(duration or 0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		for _, row in rows do
			if row.Button.Visible then
				table.insert(optionFadeTweens, Tween(row.Text, { TextTransparency = alpha }, info))
				if row.Check then
					table.insert(optionFadeTweens, Tween(row.Check, { ImageTransparency = alpha }, info))
				end
				if row.Picked then
					const goal = { BackgroundTransparency = math.max(alpha, option_transparency(row)) }
					table.insert(optionFadeTweens, Tween(row.Button, goal, info))
				end
			end
		end
		if searchField.Visible then
			local tween = Tween(searchBox, { TextTransparency = alpha }, info)
			if tween then
				table.insert(optionFadeTweens, tween)
			end
		end
	end

	resizeShell = function(height, info)
		resizeTicket = resizeTicket + 1
		local ticket = resizeTicket
		if sizeTween then
			sizeTween:Cancel()
			sizeTween = nil
		end
		local function reveal()
			if ticket == resizeTicket and api.Open and openingRevealPending then
				openingRevealPending = false
				fadeOptions(0, info.Time <= 0 and 0 or 0.18)
			end
		end
		if info.Time <= 0 then
			shell.Size = UDim2.new(1, 0, 0, height)
			reveal()
			return
		end
		local goal = { Size = UDim2.new(1, 0, 0, height) }
		-- Let the opening settle visibly. Keep search reflow and closing within their bounds.
		if openingRevealPending then
			sizeTween = SpringTween(shell, goal, 0.5, 0.72, 330)
		elseif api.Open then
			sizeTween = Tween(shell, goal, info)
		else
			sizeTween = SpringTween(shell, goal, 0.36, 1, 480)
		end
		reveal()
	end

	local function rotateArrow(open, immediate)
		local goal = { Rotation = open and 180 or 0 }
		if arrowTween then
			arrowTween:Cancel()
		end
		arrowTween = SpringTween(chev, goal, immediate and 0 or 0.42, 0.8, 420)
	end

	function api:SetOpen(state, immediate)
		state = state == true
		if state == self.Open then
			return self
		end
		if state then
			self:_SyncOptions()
			if opts.player_options then
				refresh(false, true)
			end
		end
		if state and ownerWindow.OpenInlineDropdown and ownerWindow.OpenInlineDropdown ~= self then
			ownerWindow.OpenInlineDropdown:SetOpen(false)
		end
		self.Open = state
		openingRevealPending = state
		if self.OnOpenChanged then
			pcall(self.OnOpenChanged, state)
		end
		if state then
			ownerWindow.OpenInlineDropdown = self
		elseif ownerWindow.OpenInlineDropdown == self then
			ownerWindow.OpenInlineDropdown = nil
		end

		if sizeTween then
			sizeTween:Cancel()
			sizeTween = nil
		end

		if Library.Animations.Enabled == false then
			immediate = true
		end
		local info = immediate and TweenInfo.new(0)
			or TweenInfo.new(state and 0.22 or 0.19, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

		if state then
			resettingSearch = true
			searchBox.Text = ""
			resettingSearch = false
			applyFilter(false, true)
			scroller.CanvasPosition = Vector2.zero
			if shell.Size.Y.Offset <= toggle_row_height then
				for _, row in rows do
					SetVisual(row.Text, "TextTransparency", 1)
					if row.Check then
						SetVisual(row.Check, "ImageTransparency", 1)
					end
					SetVisual(row.Button, "BackgroundTransparency", 1)
				end
				if searchField.Visible then
					SetVisual(searchBox, "TextTransparency", 1)
				end
			end
			if shellColorTween then
				shellColorTween:Cancel()
			end
			Library:Tag(shell, { BackgroundColor3 = "Field" })
			shellColorTween = Tween(shell, { BackgroundColor3 = Theme.Field }, EASE_FAST)
			Tween(shellCorner, { CornerRadius = UDim.new(0, open_radius) }, info)
			rotateArrow(true, immediate)
			resizeShell(openHeight, info)
		else
			if shellColorTween then
				shellColorTween:Cancel()
			end
			Library:Tag(shell, { BackgroundColor3 = "Field" })
			shellColorTween = Tween(shell, { BackgroundColor3 = Theme.Field }, EASE_FAST)
			Tween(shellCorner, { CornerRadius = UDim.new(0, row_radius) }, info)
			rotateArrow(false, immediate)
			for _, row in rows do
				if row.Hovered then
					HoverResets[row.Button] = nil
					row.Hovered = false
					paint_option(row, TweenInfo.new(0))
				end
			end
			fadeOptions(1, immediate and 0 or 0.16)
			resizeShell(toggle_row_height, info)
		end
		return self
	end

	function api:ToggleOpen()
		return self:SetOpen(not self.Open)
	end

	local function build(animateResize)
		const present = {}
		for _, v in values do
			present[v] = true
		end
		for v, row in rows do
			if not present[v] then
				row.Button:Destroy()
				rows[v] = nil
			end
		end
		searchField.Visible = opts.Search == true or (opts.Search ~= false and #values > 8)
		for i, v in values do
			const option_text = tostring(opts.OptionLabel and opts.OptionLabel(v) or v)
			const existing = rows[v]
			if existing then
				existing.Button.LayoutOrder = i
				existing.Text.Text = option_text
				continue
			end
			local item = New("TextButton", {
				Size = UDim2.new(1, 0, 0, option_height),
				BackgroundColor3 = Theme.TextBright,
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
				BorderSizePixel = 0,
				LayoutOrder = i,
				Parent = scroller,
				ThemeTag = { BackgroundColor3 = "TextBright" },
			})
			Corner(item, option_height / 2)
			local label = Label(item, option_text, Theme.Text)
			label.Position = UDim2.fromOffset(12, 0)
			label.Size = UDim2.new(1, -44, 1, 0)
			label.TextTruncate = Enum.TextTruncate.AtEnd
			label.RichText = false
			if openingRevealPending then
				label.TextTransparency = 1
			end
			local row = {
				Button = item,
				Text = label,
				Hovered = false,
				SearchText = type(v) == "string" and string.lower(v) or nil,
			}
			rows[v] = row

			local function stop_hover()
				HoverResets[item] = nil
				if not row.Hovered then
					return
				end
				row.Hovered = false
				paint_option(row, EASE_FAST)
			end
			Track(item.Destroying:Connect(function()
				HoverResets[item] = nil
			end))
			Track(item.MouseEnter:Connect(function()
				if api.Open and IsInteractive(item) then
					HoverResets[item] = stop_hover
					row.Hovered = true
					paint_option(row, EASE_FAST)
				end
			end))
			Track(item.MouseLeave:Connect(stop_hover))
			Track(item.Activated:Connect(function()
				if multi then
					local found
					for idx, x in selected do
						if x == v then
							found = idx
							break
						end
					end
					if found then
						table.remove(selected, found)
					else
						table.insert(selected, v)
					end
				else
					selected = v
					api:SetOpen(false)
				end
				refresh()
				Library:SafeCallback(opts.Text or "dropdown", opts.Callback, selected)
			end))
		end
		applyFilter(animateResize)
	end

	Track(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if resettingSearch then
			return
		end
		applyFilter(true)
		scroller.CanvasPosition = Vector2.zero
	end))
	Track(button.Activated:Connect(function()
		if api.Enabled == false then
			return
		end
		api:ToggleOpen()
	end))
	Track(button.MouseEnter:Connect(function()
		if api.Open then
			return
		end
		if shellColorTween then
			shellColorTween:Cancel()
		end
		Library:Tag(shell, { BackgroundColor3 = "FieldHover" })
		shellColorTween = Tween(shell, { BackgroundColor3 = Theme.FieldHover }, EASE_FAST)
	end))
	Track(button.MouseLeave:Connect(function()
		if api.Open then
			return
		end
		if shellColorTween then
			shellColorTween:Cancel()
		end
		Library:Tag(shell, { BackgroundColor3 = "Field" })
		shellColorTween = Tween(shell, { BackgroundColor3 = Theme.Field }, EASE_FAST)
	end))

	function api:Set(v, silent)
		selected = v
		refresh()
		if not silent then
			Library:SafeCallback(opts.Text or "dropdown", opts.Callback, selected)
		end
	end

	local function snapshot(options)
		local copy = table.clone(options)
		local count = 0
		for _ in copy do
			count += 1
		end
		return copy, count
	end

	local observedValues, observedCount = snapshot(values)

	local function replaceOptions(newValues, animate, explicit)
		values = newValues or {}
		api.Options = values
		observedValues, observedCount = snapshot(values)
		if explicit and not multi and not opts.player_options then
			local stillExists = false
			for _, candidate in values do
				if candidate == selected then
					stillExists = true
					break
				end
			end
			if not stillExists then
				selected = values[1]
			end
		end
		build(animate)
		refresh(false, not explicit)
	end

	function api:_SyncOptions()
		if self.Options ~= values then
			optionsSource = self.Options
			opts.Options = optionsSource
		elseif opts.Options ~= optionsSource then
			optionsSource = opts.Options
		end
		if player_source and optionsSource == player_source then
			if revision == Library.roster_revision and self.Options == values then
				return
			end
			revision = Library.roster_revision
		else
			revision = nil
		end
		const current = resolveOptions(optionsSource, values)
		-- A provider may return a new table containing the same options each time.
		local count = 0
		for index, candidate in current do
			count += 1
			if observedValues[index] ~= candidate then
				replaceOptions(current, true)
				return
			end
		end
		if count ~= observedCount then
			replaceOptions(current, true)
		else
			values = current
			self.Options = current
		end
	end

	function api:Get()
		self:_SyncOptions()
		return selected
	end

	function api:SetOptions(newValues)
		revision = nil
		optionsSource = newValues
		opts.Options = newValues
		replaceOptions(resolveOptions(newValues, {}), false, true)
		return self
	end

	Track(clear_missing.Activated:Connect(function()
		if api.Enabled == false then
			return
		end
		api:_SyncOptions()
		if multi then
			const kept = {}
			for _, item in selected do
				if rows[item] then
					table.insert(kept, item)
				end
			end
			if #kept ~= #selected then
				api:Set(kept)
			end
		elseif selected ~= nil and not rows[selected] then
			api:Set(nil)
		end
	end))

	build()
	refresh()
	if not Library.DropdownOptionsConnection then
		local elapsed = 0
		Library.DropdownOptionsConnection = Track(RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.15 then
				return
			end
			elapsed %= 0.15
			for shell, dropdown in InlineDropdowns do
				if shell.Parent and dropdown._SyncOptions then
					dropdown:_SyncOptions()
				end
			end
		end))
	end
	Disableable(api, { value, caption, shellStroke }, opts)
	Library:OnRepaint(function()
		refresh(true, true)
		if shellColorTween then
			shellColorTween:Cancel()
			shellColorTween = nil
		end
		Library:Tag(shell, { BackgroundColor3 = "Field" })
		SetVisual(shell, "BackgroundColor3", Theme.Field)
		SetVisual(panel, "BackgroundColor3", Theme.Field)
	end, shell)

	if flag then
		Library:Register(flag, {
			Type = multi and "MultiDropdown" or "Dropdown",
			Api = api,
			Get = function()
				if not multi then
					return selected
				end
				local copy = {}
				for i, v in selected do
					copy[i] = v
				end
				return copy
			end,
			Set = function(v)
				if multi and type(v) ~= "table" then
					v = { v }
				end
				api:Set(v)
			end,
		})
	end
	return api
end
function Elements:Slider(opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local min = opts.Min or 0
	local max = opts.Max or 100
	local decimals = opts.Decimals or 0
	local value = math.clamp(opts.Default or min, min, max)

	local block = New("Frame", {
		Size = UDim2.new(1, 0, 0, 60),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = self.Container,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(block, row_radius)
	Pad(block, 9, 14, 0, 14)

	local head = New("Frame", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Parent = block,
	})

	local name = Label(head, opts.Text or "slider", (LabelColor(opts, Theme.Text)))
	name.Size = UDim2.fromOffset(0, 22)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local valueBox = New("TextBox", {
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BorderSizePixel = 0,
		Text = "",
		TextSize = Theme.TextSize - 2,
		Font = Theme.FontMedium,
		PlaceholderColor3 = Theme.TextDim,
		ClearTextOnFocus = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = head,
		ThemeTag = { PlaceholderColor3 = "TextDim" },
	})
	const outline = style_keybind_chip(valueBox, valueBox)
	outline.Transparency = 1
	Pad(valueBox, 0, 7, 0, 7)

	local valueLimit = New("UISizeConstraint", { MaxSize = Vector2.new(0, 22), Parent = valueBox })
	local captionWidth = math.huge
	local function fitHeader()
		local scale = GetFrameOffsetScale(head)
		local width = math.max(0, head.AbsoluteSize.X / scale)
		local maxValueWidth = math.floor(width * 0.55)
		valueLimit.MaxSize = Vector2.new(maxValueWidth, 22)
		local valueWidth = math.min(maxValueWidth, math.ceil(valueBox.AbsoluteSize.X / scale))
		local gap = math.min(8, math.max(0, math.floor(width) - valueWidth))
		local labelWidth = math.min(captionWidth, math.max(0, math.floor(width) - valueWidth - gap))
		name.Size = UDim2.fromOffset(labelWidth, 22)
		valueBox.Position = UDim2.fromOffset(labelWidth + gap, 0)
	end
	Track(head:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHeader))
	Track(valueBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHeader))
	local measureTicket = 0
	local function measureCaption()
		measureTicket += 1
		local ticket = measureTicket
		task.defer(function()
			if ticket ~= measureTicket or not name.Parent then
				return
			end
			local measured = MeasureRenderedTextWidth(name, name.Text)
			if ticket ~= measureTicket or not name.Parent then
				return
			end
			captionWidth = math.ceil(measured) + 1
			fitHeader()
		end)
	end
	for _, property in { "Text", "TextSize", "FontFace" } do
		Track(name:GetPropertyChangedSignal(property):Connect(measureCaption))
	end
	fitHeader()
	measureCaption()

	local valueLabel = valueBox

	local track = New("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		Position = UDim2.fromOffset(0, 31),
		BackgroundTransparency = 1,
		Parent = block,
	})
	local function make_segment(right, key)
		local edge = right and 1 or 0
		local segment = New("Frame", {
			Size = UDim2.fromScale(edge, 1),
			AnchorPoint = Vector2.new(edge, 0),
			Position = UDim2.fromScale(edge, 0),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = track,
		})
		-- Extend the rounded surface past the inner edge so only the outer end is rounded.
		local surface = New("Frame", {
			Size = UDim2.new(1, 3, 1, 0),
			AnchorPoint = Vector2.new(edge, 0),
			Position = UDim2.fromScale(edge, 0),
			BackgroundColor3 = Theme[key],
			BorderSizePixel = 0,
			Parent = segment,
			ThemeTag = { BackgroundColor3 = key },
		})
		Corner(surface, 3)
		return segment
	end
	local rail = make_segment(true, "Track")
	local fill = make_segment(false, "Highlight")
	local knob = New("Frame", {
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Theme.Highlight,
		BorderSizePixel = 0,
		Parent = track,
		ThemeTag = { BackgroundColor3 = "Highlight" },
	})
	Corner(knob, 8).CornerRadius = UDim.new(0.5, 0)
	subpixel_capsule(knob, true)
	-- A solid core keeps the knob visible while its texture is still loading.
	const core = New("Frame", {
		Size = UDim2.new(1, -4, 1, -4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Highlight,
		BorderSizePixel = 0,
		Parent = knob,
		ThemeTag = { BackgroundColor3 = "Highlight" },
	})
	Corner(core, 8).CornerRadius = UDim.new(0.5, 0)

	local hit = New("TextButton", {
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 22),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Parent = block,
	})

	local api = { Instance = block, Value = value }
	local dragging = false
	local trackTweens = {}

	local function format(v)
		if opts.ZeroText and v == min then
			return opts.ZeroText
		end
		local s = decimals > 0 and string.format("%." .. decimals .. "f", v) or tostring(math.floor(v + 0.5))
		return s .. (opts.Suffix or "")
	end

	const function knob_size(pressed)
		const bounds = track.AbsoluteSize
		const size = pressed and 20 or 16
		if bounds.X <= 0 or bounds.Y <= 0 then
			return UDim2.fromOffset(size, size)
		end
		return UDim2.fromScale(size * GetFrameOffsetScale(track) / bounds.X, size / 6)
	end

	local function render(v, animate)
		local alpha = (max - min) == 0 and 0 or math.clamp((v - min) / (max - min), 0, 1)
		-- The knob stops half its width from each end so it stays level with the other controls.
		local offset = 8 - 16 * alpha
		local knobPosition = UDim2.new(alpha, offset, 0.5, 0)
		local fillSize, railSize = UDim2.new(alpha, offset, 1, 0), UDim2.new(1 - alpha, -offset, 1, 0)
		for _, tween in trackTweens do
			tween:Cancel()
		end
		table.clear(trackTweens)
		if animate and Library.Animations.Enabled ~= false then
			table.insert(trackTweens, Tween(fill, { Size = fillSize }, EASE_FAST))
			table.insert(trackTweens, Tween(rail, { Size = railSize }, EASE_FAST))
			table.insert(trackTweens, Tween(knob, { Position = knobPosition }, EASE_FAST))
		else
			fill.Size, rail.Size, knob.Position = fillSize, railSize, knobPosition
		end
		valueBox.Text = format(v)
	end

	Track(track:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		knob.Size = knob_size(dragging)
		render(value, false)
	end))

	Track(valueBox.Focused:Connect(function()
		valueBox.Text = tostring(math.floor(value * 10 ^ decimals + 0.5) / 10 ^ decimals)
		Tween(outline, { Transparency = 0.2 }, EASE_FAST)
	end))

	Track(valueBox.FocusLost:Connect(function(entered)
		Tween(outline, { Transparency = 1 }, EASE_FAST)
		if entered then
			local num = tonumber(valueBox.Text)
			if num then
				api:Set(num)
			else
				render(value, false)
			end
		else
			render(value, false)
		end
	end))

	local readWatermarkSlider
	function api:Set(v, silent)
		v = math.clamp(v, min, max)
		if opts.Step then
			v = min + math.floor((v - min) / opts.Step + 0.5) * opts.Step
		end
		if decimals == 0 then
			v = math.floor(v + 0.5)
		end
		local changed = value ~= v
		value = v
		api.Value = v
		if flag then
			Library.Flags[flag] = v
			Library:MarkDirty(flag)
		end
		render(v, not dragging)
		if not silent then
			local activity = Library.WatermarkActivity
			if changed and not Library.LoadingConfig and readWatermarkSlider and activity and activity.Active
				and activity.Slider == readWatermarkSlider and activity.RefreshSlider
			then
				activity.RefreshSlider()
			end
			Library:SafeCallback(opts.Text or "slider", opts.Callback, v)
		end
	end

	local function paint_thumb(pressed)
		if pressed then
			Tween(knob, { Size = knob_size(true) }, EASE_FAST)
		else
			SpringTween(knob, { Size = knob_size(false) }, 0.45, 0.6, 420)
		end
	end

	local function fromX(x)
		local inset = 8 * GetFrameOffsetScale(track)
		local alpha = math.clamp((x - track.AbsolutePosition.X - inset) / math.max(track.AbsoluteSize.X - inset * 2, 1), 0, 1)
		api:Set(min + (max - min) * alpha)
	end

	BindDrag(hit, function(position)
		fromX(position.X)
	end, function()
		if api.Enabled == false then
			return false
		end
		dragging = true
		paint_thumb(true)
	end, function()
		dragging = false
		paint_thumb(false)
		render(value, false)
	end)

	Disableable(api, { name, valueLabel }, opts)

	if flag then
		Library.Flags[flag] = value
		Library:Register(flag, {
			Type = "Slider",
			Get = function()
				return value
			end,
			Set = function(v)
				api:Set(tonumber(v) or min)
			end,
		})
	end
	local registerSlider = self.Float and self.Float.RegisterSlider
	if registerSlider then
		readWatermarkSlider = function()
			local ratio = max > min and (value - min) / (max - min) or 0
			return format(value), math.clamp(ratio, 0, 1)
		end
		registerSlider(readWatermarkSlider, flag, opts)
	end

	knob.Size = knob_size(false)
	render(value, false)
	return api
end

function BuildColorPicker(owner, swatch, opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local useAlpha = opts.Alpha ~= false
	local base = opts.Default or Color3.fromRGB(255, 255, 255)
	local alpha = opts.DefaultAlpha or 1
	local hue, sat, val = base:ToHSV()

	local panel = owner.Window:CreateFloating(240, false, owner.Float, 22)
	local z = panel.Frame.ZIndex

	local sv = New("TextButton", {
		Size = UDim2.new(1, 0, 0, 132),
		BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
		ThemeTag = { BackgroundColor3 = false },
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		LayoutOrder = 1,
		ZIndex = z,
		Parent = panel.Content,
	})
	Corner(sv, 16)
	local light = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ThemeTag = { BackgroundColor3 = false },
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = sv,
	})
	Corner(light, 16)
	New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = light,
	})
	local shade = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		ThemeTag = { BackgroundColor3 = false },
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = sv,
	})
	Corner(shade, 16)
	New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = shade,
	})

	-- A ring filled with the color it sits on. It grows while held.
	local function thumb(parent, size)
		local frame = New("Frame", {
			Size = UDim2.fromOffset(size, size),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ThemeTag = { BackgroundColor3 = false },
			BorderSizePixel = 0,
			ZIndex = z + 1,
			Parent = parent,
		})
		New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
		Library:Tag(Stroke(frame, Color3.fromRGB(255, 255, 255), 3), { Color = false })
		return frame
	end

	local function bind_thumb(target, frame, size, callback)
		BindDrag(target, callback, function()
			SpringTween(frame, { Size = UDim2.fromOffset(size + 6, size + 6) }, 0.3, 0.7, 620)
		end, function()
			SpringTween(frame, { Size = UDim2.fromOffset(size, size) }, 0.35, 0.65, 500)
		end)
	end

	local svCursor = thumb(sv, 14)

	local function track(order)
		local bar = New("TextButton", {
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			ThemeTag = { BackgroundColor3 = false },
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			LayoutOrder = order,
			ZIndex = z,
			Parent = panel.Content,
		})
		Corner(bar, 9)
		return bar
	end

	-- Thumbs stop half a bar in from each end, so they never hang over the rounded caps.
	local function along(value)
		return UDim2.new(value, (0.5 - value) * 18, 0.5, 0)
	end

	local function read(bar, position)
		const radius = bar.AbsoluteSize.Y / 2
		return math.clamp((position.X - bar.AbsolutePosition.X - radius) / math.max(bar.AbsoluteSize.X - radius * 2, 1), 0, 1)
	end

	local hueBar = track(2)
	New("UIGradient", { Color = HUE_SEQUENCE, Parent = hueBar })
	local hueCursor = thumb(hueBar, 12)

	local alphaBar, alphaCursor, alphaGradient
	if useAlpha then
		alphaBar = track(3)
		alphaGradient = New("UIGradient", {
			Color = ColorSequence.new(base),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.85),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Parent = alphaBar,
		})
		alphaCursor = thumb(alphaBar, 12)
	end

	local hexField = New("Frame", {
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		ZIndex = z,
		Parent = panel.Content,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(hexField, 17)
	local hexStroke = Stroke(hexField, Theme.BorderSoft)
	local preview = New("Frame", {
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.fromOffset(5, 5),
		ThemeTag = { BackgroundColor3 = false },
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = hexField,
	})
	Corner(preview, 12)
	local hexBox = New("TextBox", {
		Size = UDim2.new(1, -48, 1, 0),
		Position = UDim2.fromOffset(38, 0),
		BackgroundTransparency = 1,
		Text = ToHex(base, alpha),
		TextColor3 = Theme.TextBright,
		TextSize = Theme.TextSize - 1,
		Font = Theme.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		ZIndex = z,
		Parent = hexField,
		ThemeTag = { TextColor3 = "TextBright" },
	})

	local api = { Instance = swatch, Swatch = swatch, Color = base, Alpha = alpha }
	local editing = false

	local contextPanel = owner.Window:CreateFloating(128, false, owner.Float)
	contextPanel.Frame.ClipsDescendants = true

	local function closeContext()
		owner.Window:CloseFloatingFrom(contextPanel.Depth)
	end

	local function contextButton(textValue, callback)
		local button = New("TextButton", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundColor3 = Theme.Field,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			Parent = contextPanel.Content,
			ThemeTag = { BackgroundColor3 = "Field" },
		})
		Corner(button, 10)

		local buttonText = Label(button, textValue, Theme.Text, Theme.TextSize - 1)
		buttonText.Position = UDim2.fromOffset(8, 0)
		buttonText.Size = UDim2.new(1, -16, 1, 0)

		Track(button.MouseEnter:Connect(function()
			Tween(button, { BackgroundTransparency = 0.45 }, EASE_FAST)
			Tween(buttonText, { TextColor3 = Theme.TextBright }, EASE_FAST)
		end))

		Track(button.MouseLeave:Connect(function()
			Tween(button, { BackgroundTransparency = 1 }, EASE_FAST)
			Tween(buttonText, { TextColor3 = Theme.Text }, EASE_FAST)
		end))

		Track(button.Activated:Connect(function()
			callback()
			closeContext()
		end))

		return button
	end

	local function current()
		return Color3.fromHSV(hue, sat, val)
	end

	local function render()
		local color = current()
		api.Color = color
		api.Alpha = alpha
		sv.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCursor.Position = UDim2.fromScale(sat, 1 - val)
		svCursor.BackgroundColor3 = color
		hueCursor.Position = along(hue)
		hueCursor.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		preview.BackgroundColor3 = color
		SetVisual(preview, "BackgroundTransparency", useAlpha and (1 - alpha) * 0.75 or 0)
		swatch.BackgroundColor3 = color
		SetVisual(swatch, "BackgroundTransparency", useAlpha and (1 - alpha) * 0.75 or 0)
		if alphaGradient then
			alphaGradient.Color = ColorSequence.new(color)
			alphaCursor.Position = along(alpha)
			alphaCursor.BackgroundColor3 = color
		end
		if not editing then
			hexBox.Text = ToHex(color, alpha)
		end
		if flag then
			Library.Flags[flag] = ToHex(color, alpha)
			Library:MarkDirty(flag)
		end
	end

	local function fire()
		Library:SafeCallback(opts.Text or "color picker", opts.Callback, current(), alpha)
	end

	function api:Set(color, newAlpha, silent)
		local parsed, parsedAlpha = FromHex(color)
		if parsed then
			color = parsed
			newAlpha = newAlpha or parsedAlpha
		end
		if typeof(color) == "Color3" then
			hue, sat, val = color:ToHSV()
		end
		if newAlpha then
			alpha = math.clamp(newAlpha, 0, 1)
		end
		render()
		if not silent then
			fire()
		end
	end

	function api:Get()
		return current(), alpha
	end

	bind_thumb(sv, svCursor, 14, function(position)
		sat = math.clamp((position.X - sv.AbsolutePosition.X) / math.max(sv.AbsoluteSize.X, 1), 0, 1)
		val = 1 - math.clamp((position.Y - sv.AbsolutePosition.Y) / math.max(sv.AbsoluteSize.Y, 1), 0, 1)
		render()
		fire()
	end)

	bind_thumb(hueBar, hueCursor, 12, function(position)
		hue = read(hueBar, position)
		render()
		fire()
	end)

	if alphaBar then
		bind_thumb(alphaBar, alphaCursor, 12, function(position)
			alpha = read(alphaBar, position)
			render()
			fire()
		end)
	end

	Track(hexBox.Focused:Connect(function()
		editing = true
		Tween(hexStroke, { Color = Theme.Highlight }, EASE_FAST)
	end))
	Track(hexBox.FocusLost:Connect(function()
		editing = false
		Tween(hexStroke, { Color = Theme.Border }, EASE_FAST)
		local parsed, parsedAlpha = FromHex(hexBox.Text)
		if parsed then
			api:Set(parsed, parsedAlpha)
		else
			render()
		end
	end))

	contextButton("copy color", function()
		local value = ToHex(current(), alpha)

		ColorClipboard = value

		pcall(function()
			setclipboard(value)
		end)
	end)

	contextButton("paste color", function()
		if not ColorClipboard then
			Library:Notify({
				Title = "color picker",
				Text = "no copied color yet",
				Style = "warning",
				Duration = 2,
			})
			return
		end

		local parsed, parsedAlpha = FromHex(ColorClipboard)
		if parsed then
			api:Set(parsed, parsedAlpha)
		end
	end)

	Track(swatch.Activated:Connect(function()
		if api.Enabled == false then
			return
		end
		owner.Window:ToggleFloating(panel, swatch)
	end))

	Track(swatch.MouseButton2Click:Connect(function()
		if api.Enabled == false then
			return
		end
		owner.Window:ToggleFloating(contextPanel, swatch)
	end))

	Disableable(api, {}, opts)
	Library:OnRepaint(render, swatch)

	if flag then
		Library.Flags[flag] = ToHex(base, alpha)
		Library:Register(flag, {
			Type = "ColorPicker",
			Get = function()
				return ToHex(current(), alpha)
			end,
			Set = function(v)
				api:Set(v)
			end,
		})
	end

	render()
	return api
end

function ColorSwatch(parent, props)
	local swatch = New("TextButton", props)
	Library:Tag(swatch, { BackgroundColor3 = false })
	Corner(swatch, 9)
	Stroke(swatch, Theme.Border, 1, 0.4)
	return swatch
end

function Elements:ColorPicker(opts)
	opts = opts or {}
	local tonal = opts.Tonal == true
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, tonal and 30 or toggle_row_height),
		BackgroundColor3 = Theme.Group,
		BackgroundTransparency = tonal and 0 or 1,
		BorderSizePixel = 0,
		ThemeTag = { BackgroundColor3 = "Group" },
		Parent = self.Container,
	})
	if tonal then
		Corner(row, 10)
	else
		fill_row(row, 12)
	end
	local name = Label(row, opts.Text or "color", (LabelColor(opts, Theme.Text)))
	name.Position = UDim2.fromOffset(tonal and 10 or 4, 0)
	name.Size = UDim2.new(1, tonal and -62 or -46, 1, 0)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local swatch = ColorSwatch(row, {
		Size = UDim2.fromOffset(34, 18),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, tonal and -10 or 0, 0.5, 0),
		BackgroundColor3 = opts.Default or Color3.fromRGB(255, 255, 255),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = row,
	})

	local api = BuildColorPicker(self, swatch, opts)
	api.Instance = row
	return api
end

function Elements:Keybind(opts)
	opts = opts or {}
	local flag = FlagOf(opts, self)
	local key = NormalizeKeybindKey(opts.Default)
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	fill_row(row, 6)
	local name = Label(row, opts.Text or "keybind", (LabelColor(opts, Theme.Text)))
	name.Position = UDim2.fromOffset(4, 0)
	name.Size = UDim2.new(1, -92, 1, 0)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local pill = New("TextButton", {
		Size = UDim2.fromOffset(44, keybind_chip_height),
		AutomaticSize = Enum.AutomaticSize.None,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = Theme.Group,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = row,
	})
	local pl = Label(pill, "", Theme.TextDim, Theme.TextSize - 1, Theme.FontMedium)
	pl.Size = UDim2.fromScale(1, 1)
	pl.AutomaticSize = Enum.AutomaticSize.None
	pl.TextXAlignment = Enum.TextXAlignment.Center
	pl.RichText = true

	local api
	local listening = false
	local releaseCapture
	local held = false
	local active = opts.Active == true
	local mode = string.lower(opts.Mode or "toggle")
	if mode == "press" then
		mode = "toggle"
	end
	if mode ~= "toggle" and mode ~= "hold" and mode ~= "always" then
		mode = "toggle"
	end

	local keyTextFadeTicket = 0
	local keyTextFadeTween
	local keyTextInitialized = false

	local pillWidthTween
	local pillWidthInitialized = false
	local function applyKeybindText(display)
		local plainText = tostring(display or ""):gsub("<[^>]->", "")
		local targetWidth = keybind_chip_width(MeasureRenderedTextWidth(pl, plainText))
		local targetHeight = keybind_chip_height
		if pillWidthTween then
			pillWidthTween:Cancel()
			pillWidthTween = nil
		end
		if not pillWidthInitialized then
			pillWidthInitialized = true
			pill.Size = UDim2.fromOffset(targetWidth, targetHeight)
		elseif math.abs(pill.Size.X.Offset - targetWidth) > 1 or pill.Size.Y.Offset ~= targetHeight then
			pillWidthTween = TweenService:Create(
				pill,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.fromOffset(targetWidth, targetHeight) }
			)
			pillWidthTween:Play()
		end
		name.Size = UDim2.new(1, -(targetWidth + 12), 1, 0)
		pl.Text = display
	end

	for _, property in { "FontFace", "TextSize" } do
		Track(pl:GetPropertyChangedSignal(property):Connect(function()
			applyKeybindText(pl.Text)
		end))
	end

	local syncBindText = BindBadgeMotion(pill, pl, function()
		return listening
	end, function()
		return not api or api.Enabled ~= false
	end)

	local function refresh(immediate)
		syncBindText(immediate)
		local display = KeybindDisplay(key, listening)

		if not keyTextInitialized then
			keyTextInitialized = true
			applyKeybindText(display)
			SetVisual(pl, "TextTransparency", 0)
			return
		end

		keyTextFadeTicket += 1
		local ticket = keyTextFadeTicket
		if keyTextFadeTween then
			keyTextFadeTween:Cancel()
			keyTextFadeTween = nil
		end
		if pl.Text == display or immediate then
			applyKeybindText(display)
			SetVisual(pl, "TextTransparency", 0)
			return
		end

		keyTextFadeTween = Tween(
			pl,
			{ TextTransparency = 0.65 },
			TweenInfo.new(0.045, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		)

		keyTextFadeTween.Completed:Once(function(status)
			if status ~= Enum.PlaybackState.Completed or ticket ~= keyTextFadeTicket or not pl.Parent then
				return
			end

			applyKeybindText(display)
			SetVisual(pl, "TextTransparency", 0.65)

			keyTextFadeTween = Tween(
				pl,
				{ TextTransparency = 0 },
				TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			)

			keyTextFadeTween.Completed:Once(function()
				if ticket == keyTextFadeTicket then
					keyTextFadeTween = nil
				end
			end)
		end)
	end
	refresh()

	local isMenuToggleKey = opts.MenuToggle == true
	if isMenuToggleKey then
		local disconnectToggleSync = Library:OnToggleKeyChanged(function(value)
			local newKey = (value ~= nil and value ~= "" and value) or nil
			if key == newKey and not listening then
				return
			end
			key = newKey
			listening = false
			if releaseCapture then
				releaseCapture()
				releaseCapture = nil
			end
			refresh()
		end)
		Track(row.Destroying:Connect(disconnectToggleSync))
	end

	local function apply()
		if isMenuToggleKey then
			Library:SetToggleKey(key)
		end
		if flag then
			Library.Flags[flag] = key or ""
			Library:MarkDirty(flag)
		end
		Library:RefreshHotkeys()
		Library:SafeCallback(opts.Text or "keybind", opts.OnChanged, key)
	end

	Track(pill.Activated:Connect(function(input)
		if BindingInputBlocked(input) or (api and api.Enabled == false) then
			return
		end
		listening = true
		refresh()
		releaseCapture = StartKeybindCapture(pill, function(name)
			key = name
			listening = false
			refresh()
			apply()
		end, function()
			releaseCapture = nil
			if listening then
				listening = false
				if pill.Parent then
					refresh()
				end
			end
		end)
	end))
	Track(UserInputService.InputBegan:Connect(function(input, gpe)
		if not key or mode == "always" or (api and api.Enabled == false) or BindingInputBlocked(input) then
			return
		end
		if KeyName(input) ~= key or KeybindInputProcessed(input, gpe) then
			return
		end
		if opts.PlayersToggle and UserInputService:GetFocusedTextBox() then
			return
		end
		if mode == "toggle" then
			active = not active
			if api then
				api.Active = active
			end
			Library:RefreshHotkeys()
			Library:_play_click(active)
			Library:SafeCallback(opts.Text or "keybind", opts.Callback, active)
		elseif mode == "hold" and not held then
			held = true
			Library:RefreshHotkeys()
			Library:_play_click(true)
			Library:SafeCallback(opts.Text or "keybind", opts.Callback, true)
		end
	end))
	const function release_hold()
		if not held then
			return
		end
		held = false
		Library:RefreshHotkeys()
		Library:_play_click(false)
		Library:SafeCallback(opts.Text or "keybind", opts.Callback, false)
	end
	Track(UserInputService.InputEnded:Connect(function(input)
		if held and key and KeyName(input) == key and not CapturedBindingInputs[input] then
			release_hold()
		end
	end))
	Track(UserInputService.WindowFocusReleased:Connect(release_hold))

	api = {
		Instance = row,
		Active = active,
		Mode = mode,
		Get = function()
			return key or ""
		end,
		Set = function(_, k)
			key = NormalizeKeybindKey(k)
			listening = false
			if releaseCapture then
				releaseCapture()
				releaseCapture = nil
			end
			refresh()
			apply()
		end,
	}

	if isMenuToggleKey then
		local currentToggle = Library:GetToggleKeyValue()
		if currentToggle and currentToggle ~= "" then
			key = currentToggle
			refresh()
		end
	end

	function api:SetMode(nextMode)
		nextMode = string.lower(tostring(nextMode or ""))
		if opts.PlayersToggle and nextMode ~= "toggle" then
			return self
		end
		if nextMode ~= "toggle" and nextMode ~= "hold" and nextMode ~= "always" then
			return self
		end
		local previous = mode
		mode = nextMode
		self.Mode = mode
		held = false
		if flag then
			Library:MarkDirty(tostring(flag) .. "__mode")
		end
		if mode == "always" then
			active = true
			self.Active = true
			Library:SafeCallback(opts.Text or "keybind", opts.Callback, true)
		elseif previous == "always" then
			active = false
			self.Active = false
			Library:SafeCallback(opts.Text or "keybind", opts.Callback, false)
		end
		Library:RefreshHotkeys()
		return self
	end

	if flag then
		Library:Register(tostring(flag) .. "__mode", {
			Type = "KeybindMode",
			Get = function()
				return mode
			end,
			Set = function(v)
				api:SetMode(v)
			end,
		})
	end

	if not opts.PlayersToggle then
		AttachKeybindModeMenu(self, pill, function()
			return mode
		end, function(nextMode)
			api:SetMode(nextMode)
		end)
	end
	Disableable(api, { name, pl }, opts)

	Library:RegisterHotkey(function()
		local isActive = mode == "always" or (mode == "toggle" and active) or (mode == "hold" and held)
		if opts.PlayersToggle then
			isActive = Library.PlayerMenuApi and Library.PlayerMenuApi.Open and Library.PlayerMenuApi.HostVisible
				or false
		end
		if isMenuToggleKey then
			isActive = not Library.Open
		end
		return {
			Label = opts.Text or "keybind",
			Key = key,
			Mode = mode,
			Active = isActive,
			Visible = key ~= nil,
		}
	end)

	Library:OnRepaint(function()
		refresh(true)
	end, pill)

	if flag then
		Library.Flags[flag] = key or ""
		Library:Register(flag, {
			Type = "Keybind",
			Get = function()
				return key or ""
			end,
			Set = function(v)
				api:Set(v)
			end,
		})
	end
	if mode == "always" then
		active = true
		api.Active = true
		Library:SafeCallback(opts.Text or "keybind", opts.Callback, true)
	end
	if key then
		apply()
	end
	return api
end

function Elements:Search(opts)
	opts = opts or {}
	local flag = opts.Flag or nil
	local row = New("Frame", {
		Size = UDim2.new(1, 0, 0, toggle_row_height),
		BackgroundTransparency = 1,
		Parent = self.Container,
	})
	local field = New("Frame", {
		Size = UDim2.new(1, -56, 1, 0),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = row,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(field, row_radius)
	local fStroke = Stroke(field, Theme.Border, 1, 1)
	local box = New("TextBox", {
		Size = UDim2.new(1, -28, 1, 0),
		Position = UDim2.fromOffset(14, 0),
		BackgroundTransparency = 1,
		Text = opts.Default or "",
		PlaceholderText = opts.Placeholder or "",
		PlaceholderColor3 = Theme.TextDim,
		TextColor3 = Theme.TextBright,
		TextSize = Theme.TextSize,
		Font = Theme.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = field,
		ThemeTag = { PlaceholderColor3 = "TextDim", TextColor3 = "TextBright" },
	})
	local side = Label(row, opts.Label or "search", Theme.TextDim)
	side.AnchorPoint = Vector2.new(1, 0.5)
	side.Position = UDim2.new(1, 0, 0.5, 0)
	side.Size = UDim2.fromOffset(48, 18)
	side.TextXAlignment = Enum.TextXAlignment.Right

	Track(box.Focused:Connect(function()
		Tween(fStroke, { Color = Theme.Highlight, Transparency = 0.3 }, EASE_FAST)
	end))
	Track(box.FocusLost:Connect(function(enter)
		Tween(fStroke, { Color = Theme.Border, Transparency = 1 }, EASE_FAST)
		Library:SafeCallback(opts.Text or "input", opts.Callback, box.Text, enter)
	end))
	if opts.Live then
		Track(box:GetPropertyChangedSignal("Text"):Connect(function()
			Library:SafeCallback(opts.Text or "search", opts.Callback, box.Text, false)
		end))
	end

	local api = Disableable({
		Instance = row,
		Box = box,
		Get = function()
			return box.Text
		end,
		Set = function(_, v)
			box.Text = tostring(v or "")
		end,
	}, { box, side }, opts)
	if flag then
		Library.Flags[flag] = box.Text
		Library:Register(flag, {
			Type = "Input",
			Get = function()
				return box.Text
			end,
			Set = function(v)
				box.Text = tostring(v or "")
				Library:SafeCallback(opts.Text or "search", opts.Callback, box.Text, false)
			end,
		})
	end
	return api
end

local Section = setmetatable({}, { __index = Elements })
Section.__index = Section

local function CreateSection(window, parent, title, order)
	local borderTitle = Library.SectionTitleStyle == "border"

	local frame = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Section,
		BackgroundTransparency = surface_alpha(0.3),
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
		ThemeTag = { BackgroundColor3 = "Section" },
	})
	Corner(frame, 20)
	Shadow(frame, nil, 0.8, 8, nil, UDim2.fromOffset(0, 1))

	local inner = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = frame,
	})
	Pad(inner, borderTitle and 18 or 12, 16, 14, 16)
	local frameList = List(inner, 0)

	local header, htitle, hchev

	if borderTitle then
		header = New("TextButton", {
			Size = UDim2.fromOffset(0, 16),
			AutomaticSize = Enum.AutomaticSize.X,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(12, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 3,
			Parent = frame,
		})
		Pad(header, 0, 6, 0, 6)

		New("Frame", {
			Size = UDim2.new(1, 0, 0, 3),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.Window,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = header,
			ThemeTag = { BackgroundColor3 = "Window" },
		})

		local row = New("Frame", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			ZIndex = 3,
			Parent = header,
		})
		local rowList = List(row, 5, Enum.FillDirection.Horizontal)
		rowList.VerticalAlignment = Enum.VerticalAlignment.Center

		htitle = Label(row, title, Theme.TextBright, Theme.TextSize, Theme.FontMedium)
		htitle.Size = UDim2.new(0, 0, 1, 0)
		htitle.AutomaticSize = Enum.AutomaticSize.X
		htitle.ZIndex = 3

		hchev = Chevron(row, Theme.TextDim)
		hchev.LayoutOrder = 2
		hchev.ZIndex = 3
	else
		header = New("TextButton", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			Parent = inner,
		})
		htitle = Label(header, title, Theme.TextBright, Theme.TextSize + 4, Theme.FontMedium)
		htitle.TextTruncate = Enum.TextTruncate.AtEnd
		hchev = Chevron(header, Theme.TextDim)
		hchev.AnchorPoint = Vector2.new(0, 0.5)

		local title_width = 0
		local measure_revision = 0
		local function layout_heading()
			local width = header.AbsoluteSize.X
			if width <= 0 then
				return
			end
			-- Titles and their chevrons use logical offsets rather than scaled TextBounds.
			local scale = GetFrameRenderScale(header)
			local available = math.max(0, math.floor(width / scale + 0.5) - 16)
			local shown_width = math.min(title_width, available)
			local size = UDim2.new(0, shown_width, 1, 0)
			local position = UDim2.new(0, shown_width + 6, 0.5, 1)
			if htitle.Size ~= size then
				htitle.Size = size
			end
			if hchev.Position ~= position then
				hchev.Position = position
			end
		end

		local function measure_heading()
			measure_revision += 1
			local revision = measure_revision
			task.defer(function()
				if revision ~= measure_revision or not htitle.Parent then
					return
				end
				local width = MeasureRenderedTextWidth(htitle, htitle.Text)
				if revision ~= measure_revision or not htitle.Parent then
					return
				end
				title_width = math.ceil(width)
				layout_heading()
			end)
		end

		Track(header:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout_heading))
		for _, property in { "Text", "FontFace", "TextSize" } do
			Track(htitle:GetPropertyChangedSignal(property):Connect(measure_heading))
		end
		measure_heading()
	end

	local body = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		LayoutOrder = 2,
		Parent = inner,
	})
	local content = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = body,
	})
	List(content, 6)

	Pad(content, 8, 0, 1, 0)

	local self = setmetatable(NewContainer(window, content), Section)
	self.Frame = frame
	self.Open = true

	local sectionSizeMotion
	local sectionChevronMotion
	local revealConnection
	local revision = 0

	local function stopWatchingReveal()
		if revealConnection then
			revealConnection:Disconnect()
			revealConnection = nil
		end
	end

	Track(body.Destroying:Connect(stopWatchingReveal))
	Track(header.Activated:Connect(function()
		self.Open = not self.Open
		revision += 1
		local ticket = revision
		local opening = self.Open
		local animate = AnimationInfo("Section", not opening).Time > 0
		local fadeInfo = TweenInfo.new(animate and 0.18 or 0, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

		stopWatchingReveal()
		if sectionSizeMotion then
			sectionSizeMotion:Cancel()
			sectionSizeMotion = nil
		end
		if sectionChevronMotion then
			sectionChevronMotion:Cancel()
		end

		local scale = GetFrameRenderScale(body)
		local current = body.AbsoluteSize.Y / scale
		local target = content.AbsoluteSize.Y / scale
		body.AutomaticSize = Enum.AutomaticSize.None
		body.Size = UDim2.new(1, 0, 0, current)
		sectionChevronMotion = SpringTween(hchev, { Rotation = opening and 0 or 180 }, animate and 0.42 or 0, 0.8, 420)

		local function reveal()
			stopWatchingReveal()
			body.ClipsDescendants = false
			TweenGroupTransparency(content, 0, fadeInfo)
		end

		if opening then
			if current < target then
				SetGroupTransparency(content, 1)
				body.ClipsDescendants = true
				revealConnection = body:GetPropertyChangedSignal("Size"):Connect(function()
					if body.Size.Y.Offset >= target then
						reveal()
					end
				end)
			else
				reveal()
			end
			sectionSizeMotion = SpringTween(body, { Size = UDim2.new(1, 0, 0, target) }, animate and 0.5 or 0, 0.72, 330, function()
				if ticket == revision and body.Parent then
					if revealConnection then
						reveal()
					end
					body.Size = UDim2.new(1, 0, 0, 0)
					body.AutomaticSize = Enum.AutomaticSize.Y
				end
			end)
		else
			-- Fade the controls before the height can cut across their outlines.
			TweenGroupTransparency(content, 1, fadeInfo, function()
				if ticket ~= revision or not body.Parent then
					return
				end
				body.ClipsDescendants = true
				sectionSizeMotion = SpringTween(body, { Size = UDim2.new(1, 0, 0, 0) }, animate and 0.36 or 0, 1, 480)
			end)
		end

		window:CloseFloating()
	end))
	for _, bar in hchev:GetChildren() do
		Library:Tag(bar, { BackgroundColor3 = "TextDim" })
	end
	local hovered = false
	local function headingColor()
		local color = hovered and Theme.Highlight or Theme.Accent
		return Library:ReadableThemeColor(color, borderTitle and Theme.Window or Theme.Section, 4.5)
	end
	Library:OnRepaint(function()
		htitle.TextColor3 = headingColor()
	end, htitle)
	htitle.TextColor3 = headingColor()
	Track(header.MouseEnter:Connect(function()
		hovered = true
		Tween(htitle, { TextColor3 = headingColor() }, EASE_FAST)
	end))
	Track(header.MouseLeave:Connect(function()
		hovered = false
		Tween(htitle, { TextColor3 = headingColor() }, EASE_FAST)
	end))

	return self
end

local Column = {}
Column.__index = Column

function Column:Section(title)
	self.Order = self.Order + 1
	return CreateSection(self.Window, self.Frame, title, self.Order)
end

local Tab = {}
Tab.__index = Tab

function Tab:Block()
	if self.CurrentBlock then
		return self.CurrentBlock
	end

	self.Order = self.Order + 1
	local block = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = self.Order,
		Parent = self.Page,
	})
	local list = List(block, 10, Enum.FillDirection.Horizontal)
	list.SortOrder = Enum.SortOrder.LayoutOrder

	self.Columns = {}
	for i = 1, 2 do
		local frame = New("Frame", {
			Size = UDim2.new(0.5, -5, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = i,
			Parent = block,
		})
		List(frame, Library.SectionTitleStyle == "border" and 20 or 10)
		self.Columns[i] = setmetatable({ Window = self.Window, Frame = frame, Order = 0 }, Column)
	end

	self.CurrentBlock = block
	return block
end

function Tab:Column(index)
	self:Block()
	local slot = math.clamp(math.floor(tonumber(index) or 1), 1, #self.Columns)
	return self.Columns[slot]
end

function Tab:Full(title)
	self.Order = self.Order + 1
	local section = CreateSection(self.Window, self.Page, title, self.Order)
	self.CurrentBlock = nil
	return section
end

function Tab:Section(title, columnIndex)
	if columnIndex == "full" or columnIndex == "0" or tonumber(columnIndex) == 0 then
		return self:Full(title)
	end
	return self:Column(columnIndex):Section(title)
end

local Window = {}
Window.__index = Window

function Window:CreateFloating(width, matchAnchor, parent, radius)
	local depth = parent and (parent.Depth + 1) or 1
	local z = self.Blocker.ZIndex + 8 + depth * 4
	local frame = New("Frame", {
		Size = UDim2.fromOffset(width > 0 and width or 160, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.PopupBg,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = z,
		Parent = self.Overlay,
		ThemeTag = { BackgroundColor3 = "PopupBg" },
	})
	Corner(frame, radius or 16)
	Stroke(frame, Theme.PopupBorder, 1, 0.4)
	Shadow(frame, nil, 0.4, 20, nil, UDim2.fromOffset(0, 6))
	local padding = Pad(frame, 9, 10, 10, 10)
	local content = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = z,
		Parent = frame,
	})
	List(content, 8)
	local panel = {
		Frame = frame,
		Content = content,
		Padding = padding,
		MatchAnchor = matchAnchor,
		Parent = parent,
		Depth = depth,
		BaseWidth = width > 0 and width or 160,
		KeepInsideWindow = parent and parent.KeepInsideWindow or false,
		AnchorConnections = {},
		Open = false,
	}
	local scheduled = false
	local function requestPosition()
		if scheduled or not panel.Open then
			return
		end
		scheduled = true
		task.defer(function()
			RunService.RenderStepped:Wait()
			scheduled = false
			if frame.Parent then
				self:RepositionFloating(panel)
			end
		end)
	end
	panel.RequestPosition = requestPosition
	local previousWidth = frame.AbsoluteSize.X
	Track(frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local width = frame.AbsoluteSize.X
		local widthChanged = width ~= previousWidth
		previousWidth = width
		-- An inline control may animate the height every frame. Keep the popup's top fixed.
		if panel.KeepTopOnContentResize and not widthChanged then
			return
		end
		if not panel.VisualScale or panel.VisualScale.Scale == 1 then
			requestPosition()
		end
	end))
	local overlaySizeConnection = Track(self.Overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(requestPosition))
	frame.Destroying:Once(function()
		overlaySizeConnection:Disconnect()
		for _, connection in panel.AnchorConnections do
			connection:Disconnect()
		end
		table.clear(panel.AnchorConnections)
	end)
	return panel
end

function Window:UpdateBlocker()
	local blocked = #self.FloatStack > 0
	if not blocked then
		for panel in self.ClosingFloats do
			if not panel.ReleaseBlockerOnClose then
				blocked = true
				break
			end
		end
	end
	self.Blocker.Visible = blocked
end

function Window:CloseFloatingFrom(depth, immediate, hide_immediately)
	if self.Hints then
		for _, hideHint in self.Hints do
			hideHint(hide_immediately ~= false)
		end
	end
	local stack = self.FloatStack
	self.ClosingFloats = self.ClosingFloats or {}
	if immediate then
		for panel in self.ClosingFloats do
			if panel.Depth >= depth then
				if panel.Motion then
					panel.Motion:Cancel()
					panel.Motion = nil
				end
				local info = TweenInfo.new(0)
				if panel.AnimateVisibility then
					panel.AnimateVisibility(false, info)
				else
					if panel.OnClose then
						panel.OnClose(info)
					end
					Fade(panel.Frame, false, info)
				end
				self.ClosingFloats[panel] = nil
			end
		end
	end
	while #stack > 0 and stack[#stack].Depth >= depth do
		local panel = table.remove(stack)
		panel.Open = false
		self.ClosingFloats[panel] = true
		local info = immediate and TweenInfo.new(0) or AnimationInfo("Popup", true)
		if panel.EasingStyle and info.Time > 0 then
			info =
				TweenInfo.new(info.Time * (panel.CloseTimeScale or 2.25), panel.EasingStyle, Enum.EasingDirection.Out)
		end
		if panel.Motion then
			panel.Motion:Cancel()
			panel.Motion = nil
		end
		if panel.TargetPosition and not panel.Attached and not panel.SkipCloseSlide then
			panel.Motion = Tween(panel.Frame, { Position = panel.TargetPosition - UDim2.fromOffset(0, 4) }, info)
		end
		local function finish_close()
			self.ClosingFloats[panel] = nil
			self:UpdateBlocker()
		end
		if panel.AnimateVisibility then
			panel.AnimateVisibility(false, info, finish_close)
		else
			if panel.OnClose then
				panel.OnClose(info)
			end
			Fade(panel.Frame, false, info, finish_close)
		end
	end
	self:UpdateBlocker()
	RaiseLayerFrame(self.Main)
end

function Window:CloseFloating(immediate)
	self:CloseFloatingFrom(1, immediate, immediate == true)
end

function Window:FloatingTarget(panel, anchor, matchWidth)
	local layer = panel.Frame.Parent or self.Overlay
	local scale = GetFrameRenderScale(layer)
	local origin = layer.AbsolutePosition
	local anchorPosition = anchor.AbsolutePosition
	local anchorSize = anchor.AbsoluteSize
	local viewportOrigin, viewport = GetFrameViewportRect(panel.Frame)
	local margin = 8
	if panel.KeepInsideWindow then
		local windowPosition, windowSize = self.Main.AbsolutePosition, self.Main.AbsoluteSize
		local left = math.max(viewportOrigin.X, windowPosition.X)
		local top = math.max(viewportOrigin.Y, windowPosition.Y)
		local right = math.min(viewportOrigin.X + viewport.X, windowPosition.X + windowSize.X)
		local bottom = math.min(viewportOrigin.Y + viewport.Y, windowPosition.Y + windowSize.Y)
		viewportOrigin = Vector2.new(left, top)
		viewport = Vector2.new(math.max(1, right - left), math.max(1, bottom - top))
		margin = math.min(8 * scale, viewport.X * 0.25, viewport.Y * 0.25)
	end
	if matchWidth then
		panel.Frame.Size = UDim2.fromOffset(anchorSize.X / scale, 0)
	elseif panel.FitContents then
		local width = 0
		local widths = panel.ContentWidths or {}
		for _, row in panel.Content:GetChildren() do
			if row:IsA("GuiObject") and row.Visible then
				width = math.max(width, widths[row] or panel.BaseWidth)
			end
		end
		if width == 0 then
			width = panel.BaseWidth
		end
		width = math.min(width, math.max(1, (viewport.X - margin * 2) / scale))
		if panel.Frame.Size.X.Offset ~= width then
			panel.Frame.Size = UDim2.fromOffset(width, 0)
		end
	end
	local x = anchorPosition.X
	local y = panel.Attached and anchorPosition.Y or anchorPosition.Y + anchorSize.Y + 4 * scale
	if not panel.Attached then
		local size = GetRenderedOffsetSize(panel.Frame)
		if panel.VisualScale then
			size = size / panel.VisualScale.Scale
		end
		if panel.FitContents then
			size = Vector2.new(panel.Frame.Size.X.Offset * scale, size.Y)
		end
		local bottom = viewportOrigin.Y + viewport.Y - margin
		local above = anchorPosition.Y - size.Y - 4 * scale
		if y + size.Y > bottom and above >= viewportOrigin.Y + margin then
			y = above
		end
		if panel.PreferSide then
			local right = anchorPosition.X + anchorSize.X + 8 * scale
			local left = anchorPosition.X - size.X - 8 * scale
			if right + size.X <= viewportOrigin.X + viewport.X - margin then
				x, y = right, anchorPosition.Y
			elseif left >= viewportOrigin.X + margin then
				x, y = left, anchorPosition.Y
			end
		end
		local position = ClampRectToViewport(Vector2.new(x, y), size, margin, viewport, viewportOrigin)
		x, y = position.X, position.Y
	end
	return UDim2.fromOffset((x - origin.X) / scale, (y - origin.Y) / scale)
end

function Window:RepositionFloating(panel)
	local anchor = panel.Anchor
	if not panel.Open or not anchor or not anchor.Parent or not panel.Frame.Parent then
		return
	end
	local target = self:FloatingTarget(panel, anchor, panel.MatchWidth)
	if panel.TargetPosition == target then
		return
	end
	if panel.Motion then
		panel.Motion:Cancel()
		panel.Motion = nil
	end
	panel.TargetPosition = target
	panel.Frame.Position = target
end

function Window:ToggleFloating(panel, anchor, matchWidth)
	if not IsInteractive(anchor) then
		return
	end
	for _, open in self.FloatStack do
		if open == panel then
			self:CloseFloatingFrom(panel.Depth)
			return
		end
	end
	self:CloseFloatingFrom(panel.Depth)
	self.ClosingFloats[panel] = nil

	if panel.Anchor ~= anchor then
		for _, connection in panel.AnchorConnections do
			connection:Disconnect()
		end
		table.clear(panel.AnchorConnections)
		for _, property in { "AbsolutePosition", "AbsoluteSize" } do
			panel.AnchorConnections[#panel.AnchorConnections + 1] =
				anchor:GetPropertyChangedSignal(property):Connect(panel.RequestPosition)
		end
	end
	panel.Anchor = anchor
	panel.MatchWidth = matchWidth
	local target = self:FloatingTarget(panel, anchor, matchWidth)
	panel.TargetPosition = target
	if panel.Motion then
		panel.Motion:Cancel()
		panel.Motion = nil
	end
	if panel.Attached then
		panel.Frame.Position = target
	elseif not panel.Frame.Visible then
		panel.Frame.Position = panel.SkipOpenSlide and target or target - UDim2.fromOffset(0, 4)
	end
	panel.Open = true
	table.insert(self.FloatStack, panel)
	self.Blocker.Visible = true
	RaiseLayerFrame(self.Main)
	local info = AnimationInfo("Popup")
	if panel.EasingStyle and info.Time > 0 then
		info = TweenInfo.new(info.Time * (panel.OpenTimeScale or 1.75), panel.EasingStyle, Enum.EasingDirection.Out)
	end
	if panel.AnimateVisibility then
		panel.AnimateVisibility(true, info)
	else
		if panel.OnOpen then
			panel.OnOpen(info)
		end
		Fade(panel.Frame, true, info)
	end
	if not panel.Attached then
		if not panel.SkipOpenSlide then
			panel.Motion = Tween(panel.Frame, { Position = target }, info)
		end
	end
end

local COMPACT_TAB_WIDTH = 42

function Window:Tab(name, icon)
	local opts = type(name) == "table" and name or { Title = name, Icon = icon }
	local title = opts.Title or opts.Text or "tab"

	if not self.page_strip then
		const strip = New("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = self.Body,
		})
		self.page_strip = strip
		const scales = {}
		function self.paint_page()
			if not self.ActiveTab then
				return
			end
			const offset = Library:_swipe_offset(strip)
			for _, paint in Library._page_paints[self.ActiveTab.Page] do
				paint(scales, offset)
			end
			table.clear(scales)
		end
		Track(strip:GetPropertyChangedSignal("Position"):Connect(self.paint_page))
	end

	local page = New("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollHint = { PanelEdge = true, PixelChevron = true },
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = Theme.AccentDim,
		ScrollBarImageTransparency = 0.3,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		LayoutOrder = #self.Tabs + 1,
		Visible = false,
		Active = false,
		Interactable = false,
		Parent = self.page_strip,
		ThemeTag = { ScrollBarImageColor3 = "AccentDim" },
	})
	Library._page_paints[page] = {}
	local pageList = List(page, Library.SectionTitleStyle == "border" and 20 or 10)
	pageList.SortOrder = Enum.SortOrder.LayoutOrder
	Pad(page, Library.SectionTitleStyle == "border" and 12 or 6, 0, 8, 0)

	local tab = setmetatable({
		Window = self,
		Page = page,
		Columns = {},
		Name = title,
		Order = 0,
	}, Tab)

	local side = self.TabStyle == "side"
	const pill = self.TabStyle == "pill"
	const idle_key = (side or pill) and "Text" or "TextDim"
	const hover_key = (side or pill) and "TextBright" or "Text"

	local button = New("TextButton", {
		Size = side and UDim2.new(1, 0, 0, 36) or UDim2.new(0, 0, 1, 0),
		AutomaticSize = self.TabStyle == "top" and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
		BackgroundColor3 = Theme.FieldHover,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = self:NextTabOrder(),
		Parent = self.TabBar,
		ThemeTag = { BackgroundColor3 = "FieldHover" },
	})
	if pill then
		Corner(button, 18)
		button.ClipsDescendants = true
	elseif not side then
		Corner(button, 13)
		Pad(button, 0, 14, 0, 14)
	else
		Corner(button, 18)
		New("Frame", {
			Size = UDim2.fromOffset(2, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = Theme.Highlight,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Name = "ActiveBar",
			ZIndex = 2,
			Parent = button,
			ThemeTag = { BackgroundColor3 = "Highlight" },
		})
		Corner(button:FindFirstChild("ActiveBar") or button, 2)
	end

	local row = New("Frame", {
		Size = side and UDim2.new(1, -18, 1, 0) or UDim2.new(0, 0, 1, 0),
		Position = side and UDim2.fromOffset(14, 0) or UDim2.fromOffset(0, 0),
		AutomaticSize = (not side) and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
		BackgroundTransparency = 1,
		Parent = button,
	})
	local rowList = List(row, side and 6 or 7, Enum.FillDirection.Horizontal)
	rowList.VerticalAlignment = Enum.VerticalAlignment.Center

	const settings = string.lower(title) == "settings"
	const icon_name = opts.Icon or (settings and "settings" or nil)
	const icon = AttachIcon(row, icon_name, Theme[idle_key], 15, icon_name)
	local icon_fill
	if icon then
		icon.Position = UDim2.fromOffset(0, 0)
		icon.LayoutOrder = 1
		const paths, key = Library:_GetHeroicon(icon_name, true)
		if paths then
			icon.Size = UDim2.fromOffset(20, 20)
			icon_fill = New("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ImageColor3 = Theme[idle_key],
				ImageTransparency = 1,
				Parent = icon,
			})
			attach_editable_icon(icon_fill, "", paths, nil, nil, key)
		end
	end

	local label = Label(row, title, Theme[idle_key], Theme.TextSize, Theme.Font)
	label.Size = side and UDim2.new(1, icon and -(icon.Size.X.Offset + rowList.Padding.Offset) or 0, 1, 0) or UDim2.new(0, 0, 1, 0)
	label.AutomaticSize = (not side) and Enum.AutomaticSize.X or Enum.AutomaticSize.None
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.LayoutOrder = 2

	tab.Button = button
	tab.Label = label
	tab.Icon = icon

	if pill then
		tab.pill_row = row
		row.AutomaticSize = Enum.AutomaticSize.None
		row.ClipsDescendants = true
		row.AnchorPoint = Vector2.new(0.5, 0)
		row.Position = UDim2.fromScale(0.5, 0)
		label.AutomaticSize = Enum.AutomaticSize.None
		const function measure()
			const width = math.ceil(MeasureRenderedTextWidth(label, label.Text)) + 2
			if not label.Parent or tab.text_width == width then
				return
			end
			tab.text_width = width
			label.Size = UDim2.new(0, width, 1, 0)
			if tab.pill_min then
				self.layout_pill()
			end
		end
		measure()
		for _, property in { "Text", "FontFace", "TextSize" } do
			Track(label:GetPropertyChangedSignal(property):Connect(measure))
		end
	end

	if side then
		Track(button:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
			if self.ActiveTab == tab then
				self:move_tab_pill(button, false)
			end
		end))
		local initialEnd = (utf8.offset(title, 2) or (#title + 1)) - 1
		local compactInset = icon and (COMPACT_TAB_WIDTH - icon.Size.X.Offset) * 0.5 or 0
		local labelMotion
		function tab:SetSidebarCollapsed(collapsed, info)
			local inset = (icon or collapsed) and compactInset or 14
			local position = UDim2.fromOffset(inset, 0)
			local size = collapsed and UDim2.new(0, COMPACT_TAB_WIDTH - inset, 1, 0)
				or UDim2.new(1, -(inset + 4), 1, 0)
			if icon then
				row.Position = position
				row.Size = UDim2.new(0, math.max(0, self.Window.TabWidth - inset - 4), 1, 0)
			elseif info then
				Tween(row, { Position = position, Size = size }, info)
			else
				row.Position = position
				row.Size = size
			end
			if icon then
				if labelMotion then
					labelMotion:Cancel()
					labelMotion = nil
				end
				local alpha = collapsed and 1 or 0
				if info and info.Time > 0 and (label.Visible or not collapsed) then
					label.Visible = true
					local fadeInfo = TweenInfo.new(
						info.Time * (collapsed and 0.42 or 0.66),
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out,
						0,
						false,
						collapsed and 0 or info.Time * 0.24
					)
					local motion = Tween(label, { TextTransparency = alpha }, fadeInfo)
					labelMotion = motion
					motion.Completed:Once(function(state)
						if labelMotion ~= motion then
							return
						end
						labelMotion = nil
						if state == Enum.PlaybackState.Completed and collapsed then
							label.Visible = false
						end
					end)
				else
					SetVisual(label, "TextTransparency", alpha)
					label.Visible = not collapsed
				end
			else
				label.Text = collapsed and title:sub(1, initialEnd) or title
				label.TextXAlignment = collapsed and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
			end
		end
		tab:SetSidebarCollapsed(self.SidebarCollapsed)
	end

	local activeBar = side and button:FindFirstChild("ActiveBar") or nil
	tab.VisualTweens = {}

	local function cancelTabTween(slot)
		local tween = tab.VisualTweens[slot]
		if tween then
			tween:Cancel()
			tab.VisualTweens[slot] = nil
		end
	end

	const native = game:GetService("TweenService")
	const hover_info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function setTabVisual(slot, object, property, value, info)
		if not object then
			return
		end
		cancelTabTween(slot)
		if object[property] == value then
			return
		end
		if info and info.Time > 0 and Library.Animations.Enabled ~= false then
			local tween = native:Create(object, info, { [property] = value })
			tab.VisualTweens[slot] = tween
			tween:Play()
		else
			object[property] = value
		end
	end

	local function cancelTabVisuals()
		for slot in tab.VisualTweens do
			cancelTabTween(slot)
		end
	end

	const function pill_ink()
		return Library:ReadableThemeColor(Theme.Window, Theme.Highlight, 4.5)
	end
	if pill then
		Library:OnRepaint(function()
			if self.ActiveTab == tab then
				tab:SetActive(true, false)
			end
		end, button)
	end

	function tab:SetActive(active, animate, info)
		info = info or (animate and AnimationInfo("Tab") or TweenInfo.new(0))
		-- The selected pill is solid Highlight, so its text and icon need a color that reads on it.
		const on_pill = active and pill
		local key = active and "TextBright" or idle_key
		local iconKey = active and "Highlight" or idle_key
		const label_color = on_pill and pill_ink() or Theme[key]
		const icon_color = on_pill and label_color or Theme[iconKey]
		cancelTabVisuals()

		Library:Tag(label, { TextColor3 = not on_pill and key })
		if icon then
			Library:Tag(icon, { ImageColor3 = not on_pill and iconKey })
		end
		if icon_fill then
			Library:Tag(icon_fill, { ImageColor3 = not on_pill and iconKey })
		end
		if activeBar then
			Library:Tag(activeBar, { BackgroundColor3 = "Highlight" })
		end

		-- The solid pill lands quickly, so the text on it changes just as fast to stay readable.
		local motion = animate and (pill and TweenInfo.new(0.12) or info) or TweenInfo.new(0)
		setTabVisual("label", label, "TextColor3", label_color, motion)
		if icon then
			setTabVisual("icon", icon, "ImageColor3", icon_color, motion)
		end
		if icon_fill then
			setTabVisual("fill_color", icon_fill, "ImageColor3", icon_color, motion)
			setTabVisual("outline", icon, "ImageTransparency", active and 1 or 0, motion)
			setTabVisual("fill", icon_fill, "ImageTransparency", active and 0 or 1, motion)
		end
		if active then
			button.BackgroundTransparency = 1
			self.Window:move_tab_pill(button, animate)
		end
		if activeBar then
			setTabVisual("bar", activeBar, "BackgroundTransparency", active and 0 or 1, motion)
		end
	end

	table.insert(self.Tabs, tab)
	if pill then
		self.layout_pill()
	end

	if side or pill then
		Track(button.InputBegan:Connect(Ripple(button, pill and "TextBright", pill and function()
			return tab.pill_min + tab.pill_text + 30
		end)))
	end
	Track(button.Activated:Connect(function()
		self:SetTab(tab)
	end))
	Track(button.MouseEnter:Connect(function()
		if self.ActiveTab == tab then
			return
		end
		setTabVisual("label", label, "TextColor3", Theme[hover_key], hover_info)
		if icon then
			setTabVisual("icon", icon, "ImageColor3", Theme[hover_key], hover_info)
		end
		setTabVisual("button", button, "BackgroundTransparency", 0.55, hover_info)
	end))
	Track(button.MouseLeave:Connect(function()
		if self.ActiveTab == tab then
			return
		end
		setTabVisual("label", label, "TextColor3", Theme[idle_key], hover_info)
		if icon then
			setTabVisual("icon", icon, "ImageColor3", Theme[idle_key], hover_info)
		end
		setTabVisual("button", button, "BackgroundTransparency", 1, hover_info)
	end))
	Track(page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if self.ActiveTab == tab then
			self:CloseFloating()
		end
	end))

	if not self.ActiveTab then
		self.ActiveTab = tab
		tab.Page.Visible = true
		tab.Page.Active = true
		tab.Page.Interactable = true
		tab:SetActive(true, false, TweenInfo.new(0))
		task.defer(function()
			if self.ActiveTab == tab and tab.Label and tab.Label.Parent then
				tab:SetActive(true, false, TweenInfo.new(0))
			end
		end)
	end
	self:lean_glow()
	return tab
end

function Window:NextTabOrder()
	self.TabOrder = (self.TabOrder or 0) + 1
	return self.TabOrder
end

function Window:TabDivider(opts)
	if self.TabStyle ~= "side" then
		return nil
	end
	opts = opts or {}

	local holder = New("Frame", {
		Size = UDim2.new(1, 0, 0, opts.Height or 11),
		BackgroundTransparency = 1,
		LayoutOrder = self:NextTabOrder(),
		Parent = self.TabBar,
	})

	local inset = opts.Inset or 12
	local line = New("Frame", {
		Size = UDim2.new(1, -inset * 2, 0, 1),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, inset, 0.5, 0),
		BackgroundColor3 = Theme.BorderSoft,
		BorderSizePixel = 0,
		Parent = holder,
		ThemeTag = { BackgroundColor3 = "BorderSoft" },
	})

	if opts.Text then
		holder.Size = UDim2.new(1, 0, 0, opts.Height or 24)
		line:Destroy()
		local label = Label(holder, opts.Text, Theme.TextDim, Theme.TextSize - 2)
		label.Name = "SidebarCaption"
		label.Visible = not self.SidebarCollapsed
		label.Position = UDim2.fromOffset(inset, 0)
		label.Size = UDim2.new(1, -inset * 2, 1, 0)
		label.TextYAlignment = Enum.TextYAlignment.Bottom
		return { Instance = holder, Label = label }
	end

	return { Instance = holder, Line = line }
end

function Window:lean_glow()
	const count, index = #self.Tabs, table.find(self.Tabs, self.ActiveTab)
	self.atmosphere:lean_to(count > 1 and index and (index - 1) / (count - 1) - 0.5 or 0)
end

function Window:SetTab(tab)
	if type(tab) == "string" then
		for _, candidate in self.Tabs do
			if candidate.Name == tab then
				tab = candidate
				break
			end
		end
	end

	if type(tab) ~= "table" or tab.Window ~= self or not tab.Page then
		return false
	end

	if self.ActiveTab == tab then
		return true
	end

	if self.OpenInlineDropdown then
		self.OpenInlineDropdown:SetOpen(false, true)
		self.OpenInlineDropdown = nil
	end
	self:CloseFloating(true)

	local previous = self.ActiveTab
	self.ActiveTab = tab
	if previous then
		previous:SetActive(false, true, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
		previous.Page.Active = false
		previous.Page.Interactable = false
	end
	self:lean_glow()
	self.atmosphere:pulse(1.5)
	tab:SetActive(true, true, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
	tab.Page.Active = true
	tab.Page.Interactable = true

	const strip = self.page_strip
	if self.page_motion then
		self.page_motion:Cancel()
		self.page_motion = nil
	end
	if previous then
		Fade(previous.Page, false, TweenInfo.new(0), nil, true, true)
	end
	if previous and self.Visible and AnimationInfo("Tab").Time > 0 then
		const offset = tab.Page.LayoutOrder > previous.Page.LayoutOrder and 0.05 or -0.05
		strip.Position = self.TabStyle == "side" and UDim2.fromScale(0, offset) or UDim2.fromScale(offset, 0)
		Fade(tab.Page, true, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), nil, true, true)
		self.page_motion = game:GetService("TweenService"):Create(strip, TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) })
		self.page_motion:Play()
	else
		tab.Page.Visible = true
		strip.Position = UDim2.fromScale(0, 0)
	end
	self.paint_page()

	return true
end

function Window:Action(text, callback)
	local btn = New("TextButton", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = Theme.Accent,
		TextSize = Theme.TextSize,
		Font = Theme.FontMedium,
		Parent = self.Footer,
		ThemeTag = { TextColor3 = "Accent" },
	})
	Track(btn.MouseEnter:Connect(function()
		Tween(btn, { TextColor3 = Theme.AccentSoft }, EASE_FAST)
	end))
	Track(btn.MouseLeave:Connect(function()
		Tween(btn, { TextColor3 = Theme.Accent }, EASE_FAST)
	end))
	Track(btn.Activated:Connect(function()
		Library:SafeCallback("action", callback)
	end))
	return btn
end

function Window:SetUserScale(value)
	if self.DragController then
		self.DragController:Cancel()
	end
	if self.CancelResize then
		self.CancelResize()
	end
	self.UserScale = math.clamp(tonumber(value) or 1, 0.6, 1.4)
	Library.InterfaceUserScale = self.UserScale
	if self.Refit then
		self.Refit()
	end
	Library:RefreshStandaloneScales()
	return self.UserScale
end

function Library:SetInterfaceUserScale(value)
	value = math.clamp(tonumber(value) or 1, 0.6, 1.4)
	self.InterfaceUserScale = value
	for _, window in self.Windows do
		if window and window.Main and window.Main.Parent then
			if window.DragController then
				window.DragController:Cancel()
			end
			if window.CancelResize then
				window.CancelResize()
			end
			window.UserScale = value
			if window.Refit then
				window.Refit()
			end
		end
	end
	self:RefreshStandaloneScales()
	return value
end

function Window:SetOpacity(alpha)
	self.Opacity = math.clamp(tonumber(alpha) or 1, 0.2, 1)
	SetVisual(self.surface, "BackgroundTransparency", 1 - self.Opacity)
	self.atmosphere.opacity = self.Opacity
	self.atmosphere:set(self.atmosphere.state, 0)
	return self.Opacity
end

function Window:SetSize(width, height)
	self.Width = math.max(width, self.MinWidth, self.tab_fit_width or 0)
	self.Height = math.max(height, self.MinHeight)
	if self.PlayerDockWidthActive and self.PlayerDockRestoreWidth then
		self.PlayerDockRestoreWidth = self.Width
	end
	self.Main.Size = UDim2.fromOffset(self.Width, self.Height)
	if self.Refit then
		self.Refit()
	end
end

function Window:GetPlayerDockWidth(panel, renderScale)
	panel = panel or Library.PlayerMenuApi
	if not panel or panel.AnchorWindow ~= self then
		return self.Width
	end

	renderScale = math.max(tonumber(renderScale) or self.BaseScale or GetFrameRenderScale(self.Main), 0.05)
	local _, viewportSize = GetFrameViewportRect(self.Main)
	local topLeftInset, bottomRightInset = GetDragSafeInsets()
	local safeWidth = math.max(1, viewportSize.X - topLeftInset.X - bottomRightInset.X - LAYER_DRAG_MARGIN * 2)
	local panelWidth = tonumber(panel.BaseWidth) or 384
	local gap = tonumber(panel.DockGap) or 10
	local maxMainWidth = (safeWidth - gap - panelWidth * renderScale) / renderScale
	local restoreWidth = tonumber(self.PlayerDockRestoreWidth) or self.Width
	return math.max(self.MinWidth, math.min(restoreWidth, math.floor(maxMainWidth + 0.5)))
end

function Window:SetPlayerDockVisible(state, panel, renderScale)
	state = state == true
	panel = panel or Library.PlayerMenuApi

	if state then
		if not self.PlayerDockWidthActive then
			self.PlayerDockRestoreWidth = self.Width
		end
		self.PlayerDockWidthActive = true
		self.PlayerDockPanel = panel
		local targetWidth = self:GetPlayerDockWidth(panel, renderScale)
		if targetWidth ~= self.Width then
			self.Width = targetWidth
			self.Main.Size = UDim2.fromOffset(self.Width, self.Height)
		end
	else
		if self.PlayerDockWidthActive then
			local restoreWidth = math.max(self.MinWidth, tonumber(self.PlayerDockRestoreWidth) or self.Width)
			self.PlayerDockWidthActive = false
			self.PlayerDockPanel = nil
			self.PlayerDockRestoreWidth = nil
			if restoreWidth ~= self.Width then
				self.Width = restoreWidth
				self.Main.Size = UDim2.fromOffset(self.Width, self.Height)
			end
		end
	end
	return self.Width
end

function Window:IconAction(icon, callback, order)
	if not self.FooterLeft then
		return nil
	end

	local button = New("ImageButton", {
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		ImageColor3 = Theme.Text,
		LayoutOrder = order or 1,
		ZIndex = 266,
		Parent = self.FooterLeft,
		ThemeTag = { ImageColor3 = "Text" },
	})

	local asset = ResolveIcon(icon)
	local paths, cacheKey = Library:_GetHeroicon(icon)
	if asset or paths then
		button.Image = asset or ""
		attach_editable_icon(button, asset or "", paths, nil, nil, cacheKey)
	end

	Track(button.MouseEnter:Connect(function()
		Tween(button, { ImageColor3 = Theme.Highlight }, EASE_FAST)
	end))
	Track(button.MouseLeave:Connect(function()
		Tween(button, { ImageColor3 = Theme.Text }, EASE_FAST)
	end))
	Track(button.Activated:Connect(function()
		Library:SafeCallback("action", callback)
	end))

	return button
end

function Window:GetSharedDimmer()
	if self.SharedDimmer and self.SharedDimmer.Parent then
		return self.SharedDimmer
	end

	local dimmer = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(20, 35, 55),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 260,
		Parent = self.Main,
		ThemeTag = { BackgroundColor3 = false },
	})
	New("UICorner", { CornerRadius = self.Main:FindFirstChildOfClass("UICorner").CornerRadius, Parent = dimmer })

	self.SharedDimmer = dimmer
	self.SharedDimmerTarget = nil
	self.SharedDimmerTween = nil
	self.SharedDimmerTicket = 0

	Track(dimmer.Activated:Connect(function()
		local target = self.SharedDimmerTarget
		local frame = target and target.Frame

		if not frame or not frame.Parent then
			return
		end

		local mouse = UserInputService:GetMouseLocation()
		local pos = frame.AbsolutePosition
		local size = frame.AbsoluteSize

		local inside = mouse.X >= pos.X and mouse.X <= pos.X + size.X and mouse.Y >= pos.Y and mouse.Y <= pos.Y + size.Y

		if inside or IsPointInScrollHint(frame, mouse) then
			return
		end

		if target.SetOpen then
			target:SetOpen(false)
		elseif target.SetVisible then
			target:SetVisible(false)
		end
	end))

	return dimmer
end

function Window:SetSharedDimmer(target, state, transparency)
	local dimmer = self:GetSharedDimmer()
	state = state ~= false
	transparency = transparency or 0.78
	if Theme.Window.G > 0.5 then
		transparency = 1 - (1 - transparency) * 0.3
	end
	self.SharedDimmerTicket = (self.SharedDimmerTicket or 0) + 1
	local ticket = self.SharedDimmerTicket

	if self.SharedDimmerTween then
		self.SharedDimmerTween:Cancel()
		self.SharedDimmerTween = nil
	end

	if state then
		self.SharedDimmerTarget = target
		dimmer.Visible = true
		dimmer.Active = true

		local playerMenu = Library.PlayerMenuApi
		if playerMenu and playerMenu.AnchorWindow == self and playerMenu.SetModalDimmed then
			playerMenu:SetModalDimmed(true, transparency)
		end

		local tween = TweenService:Create(
			dimmer,
			AnimationInfo("Modal", false),
			{ BackgroundTransparency = transparency }
		)
		self.SharedDimmerTween = tween
		tween.Completed:Once(function()
			if self.SharedDimmerTween == tween then
				self.SharedDimmerTween = nil
			end
		end)
		tween:Play()
		return
	end

	if self.SharedDimmerTarget ~= target then
		return
	end

	self.SharedDimmerTarget = nil
	dimmer.Active = false

	local playerMenu = Library.PlayerMenuApi
	if playerMenu and playerMenu.AnchorWindow == self and playerMenu.SetModalDimmed then
		playerMenu:SetModalDimmed(false, transparency)
	end

	local tween = TweenService:Create(dimmer, AnimationInfo("Modal", true), { BackgroundTransparency = 1 })
	self.SharedDimmerTween = tween
	tween.Completed:Once(function(status)
		if status ~= Enum.PlaybackState.Completed or ticket ~= self.SharedDimmerTicket then
			return
		end
		self.SharedDimmerTween = nil
		if not self.SharedDimmerTarget then
			dimmer.Visible = false
		end
	end)
	tween:Play()
end

local popupCompactScale = 0.94

local function PopupOvershootInfo(scale)
	local size = scale.Parent.AbsoluteSize / math.max(scale.Scale, 0.01)
	local peak = 1 + (6 / math.max(320, size.X, size.Y)) / (1 - popupCompactScale)
	return {
		Time = 0.30,
		ProgressCurve = function(t)
			if t <= 0.48 then
				return peak * (1 - (1 - t / 0.48) ^ 3)
			end
			local settle = (t - 0.48) / 0.52
			return peak + (1 - peak) * settle ^ 2 * (3 - 2 * settle)
		end,
	}
end

function Library:_CreatePopupReveal(frame, radius)
	local surface = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		Interactable = false,
		ZIndex = frame.ZIndex,
		Parent = frame,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(surface, radius)
	SetVisual(frame, "BackgroundTransparency", 1)
	local scale = New("UIScale", { Scale = 1, Parent = surface })
	local motion
	surface.Destroying:Once(function()
		if motion then
			motion:Cancel()
		end
	end)
	local function animate(show, info, wasVisible)
		if motion then
			motion:Cancel()
			motion = nil
		end
		local opening = show and not wasVisible and info.Time > 0
		local surfaceInfo = opening and PopupOvershootInfo(scale) or info
		if opening then
			scale.Scale = popupCompactScale
		end
		local target = show and 1 or popupCompactScale
		if info.Time > 0 then
			motion = Tween(scale, { Scale = target }, surfaceInfo)
		else
			scale.Scale = target
		end
	end
	return surface, animate
end

function Window:Modal(opts)
	opts = opts or {}
	local window = self

	local root = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 270,
		Parent = self.Main,
	})

	local isThemeModal = string.lower(tostring(opts.Title or "")) == "theme"
	local scrimTransparency = isThemeModal and 0.78 or (opts.Dim ~= nil and opts.Dim or 0.58)

	local card = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = (opts.Height and opts.Height > 1) and UDim2.fromOffset(opts.Width or 340, opts.Height)
			or UDim2.new(0, opts.Width or 340, opts.Height or 0.78, 0),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 280,
		Parent = root,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(card, 24)
	local themeSurfaceScale, themeSurfaceMotion
	if isThemeModal then
		local surface = New("Frame", {
			AnchorPoint = card.AnchorPoint,
			Position = card.Position,
			Size = card.Size,
			BackgroundColor3 = Theme.Window,
			BorderSizePixel = 0,
			Interactable = false,
			ZIndex = card.ZIndex - 1,
			Parent = root,
			ThemeTag = { BackgroundColor3 = "Window" },
		})
		Corner(surface, 24)
		Stroke(surface, Theme.WindowBorder, 1, 0.3)
		SetVisual(card, "BackgroundTransparency", 1)
		themeSurfaceScale = New("UIScale", { Scale = 1, Parent = surface })
		surface.Destroying:Once(function()
			if themeSurfaceMotion then
				themeSurfaceMotion:Cancel()
			end
		end)
		Shadow(surface, nil, 0.3, 30, nil, UDim2.fromOffset(0, 10))
	else
		Stroke(card, Theme.WindowBorder, 1, 0.3)
		Shadow(card, nil, 0.3, 30, nil, UDim2.fromOffset(0, 10))
	end

	local header = New("Frame", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		ZIndex = 280,
		Parent = card,
	})
	local heading = Label(header, opts.Title or "panel", Theme.Accent, Theme.TextSize + 2)
	Library:Tag(heading, { TextColor3 = "Accent" })
	heading.Position = UDim2.fromOffset(16, 3)
	heading.Size = UDim2.new(1, -48, 1, 0)
	heading.ZIndex = 210

	local close = New("TextButton", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 3),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 280,
		Parent = header,
	})
	local closeBars = {}
	for i = 1, 2 do
		local bar = New("Frame", {
			Size = UDim2.fromOffset(13, 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = i == 1 and 45 or -45,
			BackgroundColor3 = Theme.TextDim,
			BorderSizePixel = 0,
			ZIndex = 280,
			Parent = close,
			ThemeTag = { BackgroundColor3 = "TextDim" },
		})
		Corner(bar, 1)
		closeBars[i] = bar
	end

	local scroller = New("ScrollingFrame", {
		-- The list runs to the panel edge, so rows fade out under it and are not cut short of it.
		Size = UDim2.new(1, -16, 1, -47),
		Position = UDim2.fromOffset(8, 45),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = Theme.AccentDim,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ScrollHint = { Solid = true },
		ZIndex = 280,
		Parent = card,
		ThemeTag = { ScrollBarImageColor3 = "AccentDim" },
	})
	List(scroller, 9)
	Pad(scroller, 4, 8, 12, 8)

	local api = {
		Root = root,
		Frame = card,
		Scroller = scroller,
		Content = NewContainer(self, scroller),
		Open = false,
	}

	local function setBlur(state)
		if (opts.Blur or 0) <= 0 then
			return
		end
		if state and not api.Blur then
			local blur = Instance.new("BlurEffect")
			blur.Name = "LayerModalBlur"
			blur.Size = 0
			blur.Parent = Lighting
			api.Blur = blur
		end
		local blur = api.Blur
		if not blur then
			return
		end
		if api.BlurTween then
			api.BlurTween:Cancel()
		end
		local tween =
			TweenService:Create(blur, AnimationInfo("Modal", not state), { Size = state and (opts.Blur or 16) or 0 })
		api.BlurTween = tween
		tween.Completed:Once(function(status)
			if status ~= Enum.PlaybackState.Completed or api.BlurTween ~= tween then
				return
			end
			api.BlurTween = nil
			if not api.Open and api.Blur == blur then
				api.Blur = nil
				blur:Destroy()
			end
		end)
		tween:Play()
	end

	root.Destroying:Once(function()
		if api.BlurTween then
			api.BlurTween:Cancel()
			api.BlurTween = nil
		end
		if api.Blur then
			api.Blur:Destroy()
			api.Blur = nil
		end
	end)

	function api:SetOpen(state)
		state = state ~= false
		if state == self.Open then
			return self
		end
		self.Open = state

		if state then
			local serverBrowser = Library.ServerBrowserApi
			if serverBrowser and serverBrowser.Open and serverBrowser.SetVisible then
				serverBrowser:SetVisible(false)
			end
		end

		window:CloseFloating()
		local info = AnimationInfo("Modal", not state)
		if themeSurfaceScale then
			if themeSurfaceMotion then
				themeSurfaceMotion:Cancel()
				themeSurfaceMotion = nil
			end
			local opening = state and not root.Visible and info.Time > 0
			local surfaceInfo = opening and PopupOvershootInfo(themeSurfaceScale) or info
			if opening then
				themeSurfaceScale.Scale = popupCompactScale
			end
			local target = state and 1 or popupCompactScale
			if info.Time > 0 then
				themeSurfaceMotion = Tween(themeSurfaceScale, { Scale = target }, surfaceInfo)
			else
				themeSurfaceScale.Scale = target
			end
		end
		window:SetSharedDimmer(self, state, scrimTransparency)
		Fade(root, state, info, nil, true)
		setBlur(state)
		if not state and api.OnClose then
			task.spawn(api.OnClose)
		end
		return self
	end

	function api:Toggle()
		self:SetOpen(not self.Open)
	end

	Track(close.Activated:Connect(function()
		api:SetOpen(false)
	end))
	Track(close.MouseEnter:Connect(function()
		for _, bar in closeBars do
			Tween(bar, { BackgroundColor3 = Theme.Danger }, EASE_FAST)
		end
	end))
	Track(close.MouseLeave:Connect(function()
		for _, bar in closeBars do
			Tween(bar, { BackgroundColor3 = Theme.TextDim }, EASE_FAST)
		end
	end))
	Track(UserInputService.InputBegan:Connect(function(input, gpe)
		if not gpe and not BindingInputBlocked(input) and api.Open and input.KeyCode == Enum.KeyCode.Escape then
			api:SetOpen(false)
		end
	end))

	self.Modals = self.Modals or {}
	table.insert(self.Modals, api)
	return api
end

function Window:Confirm(opts)
	opts = opts or {}

	local modal = self:Modal({
		Title = opts.Title or "confirm",
		Width = opts.Width or 280,
		Height = opts.Height or 150,
		Dim = opts.Dim or 0.45,
		Blur = opts.Blur or 10,
	})

	local content = modal.Content
	content:Label(opts.Text or "are you sure?", { Style = "text", Wrap = true })

	modal.Scroller.Size = UDim2.new(1, -16, 1, -95)

	local answered = false
	local function answer(callback)
		answered = true
		modal:SetOpen(false)
		Library:SafeCallback("action", callback)
	end

	local footer = New("Frame", {
		Size = UDim2.new(1, -32, 0, 34),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -15),
		BackgroundTransparency = 1,
		ZIndex = modal.Frame.ZIndex,
		Parent = modal.Frame,
	})
	local footerContainer = NewContainer(self, footer)
	footerContainer:ButtonRow({
		{
			Text = opts.Confirm or "save",
			Callback = function()
				answer(opts.OnConfirm)
			end,
		},
		{
			Text = opts.Cancel or "discard",
			Callback = function()
				answer(opts.OnCancel)
			end,
		},
	})

	modal.OnClose = function()
		if not answered and opts.OnDismiss then
			task.spawn(opts.OnDismiss)
		end
		answered = false
	end

	modal:SetOpen(true)
	return modal
end

function Library:TogglePlayers(window)
	window = window or self.Windows[#self.Windows]
	if not window or window.PlayersDisabled or self.Destroyed then
		return nil
	end
	local menu = self.PlayerMenuApi
	if menu and menu.Open and menu.HostVisible then
		menu:SetVisible(false)
		return menu
	end
	if not menu then
		menu = self:PlayerMenu(window.PlayerMenuOptions)
	end
	if menu.AnchorWindow then
		menu:SetAnchorWindow(nil)
	end
	if menu.Open then
		menu:SetHostVisible(true)
		self:RefreshHotkeys()
	else
		menu:SetVisible(true)
	end
	return menu
end

local panelSlideDistance = 32

local function PanelSlideInfo(show)
	local duration = Library.Animations.Enabled == false and 0 or (show and 0.26 or 0.18)
	return TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
end

local function BindPanelVisibilitySlide(group, restingPosition)
	local function update()
		const position = restingPosition + UDim2.fromOffset(0, panelSlideDistance * group.GroupTransparency)
		if group.Position ~= position then
			group.Position = position
		end
	end
	update()
	return group:GetPropertyChangedSignal("GroupTransparency"):Connect(update)
end

function Window:SetVisible(state)
	state = state ~= false
	if self.Visible == state then
		return self
	end

	local firstReveal = state and self.HasBeenShown ~= true
	if firstReveal then
		self.HasBeenShown = true
	end

	self.VisibilityRevealTicket = (self.VisibilityRevealTicket or 0) + 1
	local ticket = self.VisibilityRevealTicket
	self.Visible = state
	if self.DragController then
		self.DragController:Cancel()
	end

	local playerMenu = Library.PlayerMenuApi
	local function playStartupSound()
		if Library.StartupRevealPlayed then
			return
		end

		Library.StartupRevealPlayed = true

		local startupSound = Instance.new("Sound")
		startupSound.Name = "LayerStartup"
		startupSound.SoundId = "rbxassetid://8503531171"
		startupSound.Volume = 0.5
		startupSound.Parent = SoundService

		local cleaned = false
		local function cleanupStartupSound()
			if cleaned then
				return
			end

			cleaned = true
			if startupSound.Parent then
				startupSound:Destroy()
			end
		end

		startupSound.Ended:Once(cleanupStartupSound)
		task.delay(8, cleanupStartupSound)
		startupSound:Play()
		return startupSound
	end

	local main = self.Main
	local motionInfo = PanelSlideInfo(state)
	local function fade_window(on_complete)
		local alpha = state and 0 or 1
		local transition = self.VisibilityGroup
		local function finish()
			if Library.Destroyed or self.VisibilityRevealTicket ~= ticket or not main.Parent then
				return
			end
			if transition then
				self.VisibilityGroup = nil
				transition.SizeConnection:Disconnect()
				transition.SlideConnection:Disconnect()
				main.Visible = state
				main.Position = transition.Position
				main.Parent = self.Gui
				transition.Group:Destroy()
			end
			main.Interactable = state
			if state then
				self:lean_glow()
			end
			self.atmosphere:play(state)
			on_complete()
		end

		if motionInfo.Time == 0 or (not state and not main.Visible) then
			if transition then CancelNativeGroupTween(transition.Group) end
			main.Visible = state
			finish()
			return
		end

		if not transition then
			local position, anchor = main.Position, main.AnchorPoint
			-- The group moves as a whole, so only the shadow needs extra space.
			local shadowGutter = 52
			local groupPosition = position + UDim2.fromOffset(
				(2 * anchor.X - 1) * shadowGutter, (2 * anchor.Y - 1) * shadowGutter
			)
			local group = New("CanvasGroup", {
				AnchorPoint = anchor,
				Position = groupPosition,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				GroupTransparency = state and 1 or 0,
				ZIndex = main.ZIndex,
			})
			local function fit_group()
				local size = main.Size
				local scale = self.Scale.Scale
				const bounds = UDim2.fromOffset(size.X.Offset * scale + 2 * shadowGutter, size.Y.Offset * scale + 2 * shadowGutter)
				if group.Size ~= bounds then
					group.Size = bounds
				end
			end
			fit_group()
			transition = {
				Group = group,
				Position = position,
				SlideConnection = BindPanelVisibilitySlide(group, groupPosition),
				SizeConnection = main:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit_group),
			}
			self.VisibilityGroup = transition
			group.Parent = self.Gui
			main.Parent = group
			main.Position = UDim2.new(
				anchor.X, (1 - 2 * anchor.X) * shadowGutter, anchor.Y, (1 - 2 * anchor.Y) * shadowGutter
			)
		end

		main.Visible = true
		if firstReveal and Library.Animations.Enabled ~= false and not GuiService.ReducedMotionEnabled then
			self.atmosphere:set("launch", 0)
			task.delay(0.35, function()
				if self.atmosphere.state == "launch" and main.Parent then
					self.atmosphere:set(Library:_atmosphere_state(), 1.8)
				end
			end)
		end
		if state and self.paint_pill then
			RunService.PreRender:Once(function()
				if main.Parent and main.Visible and ticket == self.VisibilityRevealTicket then
					self.paint_pill()
				end
			end)
		end
		main.Interactable = false
		TweenGroupTransparency(transition.Group, alpha, motionInfo, finish)
	end

	if state then
		if self.Scale.Scale ~= self.BaseScale then
			SetUIScalePreservePosition(self.Scale, self.BaseScale)
		end
		if not self.VisibilityGroup then ClampRenderedFrame(main) end
		const sound = firstReveal and playStartupSound()
		const function reveal()
			if Library.Destroyed or ticket ~= self.VisibilityRevealTicket or not main.Parent then
				return
			end
			fade_window(function()
				if ticket ~= self.VisibilityRevealTicket or not self.Visible or not self.Main.Parent then
					return
				end
				if self.paint_pill then
					self.paint_pill()
				end
				if playerMenu and playerMenu.Open and playerMenu.AnchorWindow == self and playerMenu.SyncToAnchor then
					playerMenu:SyncToAnchor(false)
					task.defer(function()
						RunService.RenderStepped:Wait()
						if
							ticket == self.VisibilityRevealTicket
							and self.Visible
							and playerMenu.Open
							and playerMenu.AnchorWindow == self
						then
							playerMenu:SyncToAnchor(true)
						end
					end)
				end
			end)
		end

		if sound and motionInfo.Time > 0 then
			task.spawn(function()
				const deadline = os.clock() + 1.25
				while sound.Parent and sound.TimePosition == 0 do
					if ticket ~= self.VisibilityRevealTicket or Library.Destroyed or not main.Parent then
						sound:Destroy()
						return
					end
					if os.clock() >= deadline then
						sound:Destroy()
						reveal()
						return
					end
					RunService.Heartbeat:Wait()
				end

				const camera = workspace.CurrentCamera
				const reveal_at = math.min(sound.TimeLength * 0.4, 0.60)
				const return_at = math.min(sound.TimeLength * 0.65, 0.70)
				const original = camera and camera.FieldOfView or 0
				local zoom = math.min(8, original * 0.12)
				local last = original
				local elapsed = 0
				local shown = false
				local returning = false
				local start = 0
				local connection

				const function stop()
					connection:Disconnect()
					if camera and camera.Parent and camera.FieldOfView == last then
						camera.FieldOfView = original
					end
					Library.stop_startup = nil
				end

				Library.stop_startup = stop
				connection = RunService.RenderStepped:Connect(function(dt)
					if ticket ~= self.VisibilityRevealTicket or Library.Destroyed or not main.Parent then
						if sound.Parent then
							sound:Destroy()
						end
						stop()
						return
					end

					elapsed += dt
					const time = sound.Parent and sound.TimePosition or 2.2
					const finished = time >= 2.2 or elapsed >= 3.5
					if not shown and (time >= reveal_at or finished) then
						shown = true
						reveal()
					end
					if not returning and (time >= return_at or finished) then
						returning = true
						zoom = original - last
						start = elapsed
					end

					if not camera or workspace.CurrentCamera ~= camera or camera.FieldOfView ~= last then
						if shown then
							stop()
						end
						return
					end
					if returning then
						const t = math.min((elapsed - start) / 0.45, 1)
						if t == 1 then
							stop()
							return
						end
						camera.FieldOfView = original - zoom * (1 - TweenService:GetValue(t, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out))
					else
						const t = math.clamp(time / 0.65, 0, 1)
						camera.FieldOfView = original - zoom * TweenService:GetValue(t, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
					end
					last = camera.FieldOfView
				end)
			end)
		else
			reveal()
		end
		return self
	end

	if self.DragController then
		self.DragController:Cancel()
	end
	if self.CancelResize then
		self.CancelResize()
	end

	main.Interactable = false
	local focused = UserInputService:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(main) then
		focused:ReleaseFocus()
	end

	fade_window(function()
		if self.VisibilityRevealTicket ~= ticket or self.Visible then
			return
		end
		CloseInlineDropdowns(main)
		for button, reset in HoverResets do
			if button:IsDescendantOf(main) then
				reset()
			end
		end
		self:CloseFloating(true)
		for _, modal in self.Modals or {} do
			modal:SetOpen(false)
		end
	end)

	return self
end

function Library:set_sidebar_collapsed(collapsed: boolean, immediate: boolean?)
	self.sidebar_collapsed = collapsed
	for _, window in self.Windows do
		if window.set_sidebar_collapsed then
			window:set_sidebar_collapsed(collapsed, immediate)
		end
	end
end

function Window:build_pill_tabs(shell, grip)
	const function style_control(control)
		control.BackgroundTransparency = surface_alpha(0.14)
		control.BorderSizePixel = 0
		control.BackgroundColor3 = Theme.Field
		Library:Tag(control, { BackgroundColor3 = "Field" })
		Corner(control, 23)
		Shadow(control, nil, 0.62, 16, nil, UDim2.fromOffset(0, 4))
	end

	style_control(grip)
	grip.Size = UDim2.fromOffset(46, 46)
	grip.AnchorPoint = Vector2.new(1, 0.5)
	grip.ClipsDescendants = false
	const tools = self.FooterLeft and self.FooterLeft:FindFirstChildOfClass("UIListLayout")
	if tools then
		style_control(self.FooterLeft)
		Pad(self.FooterLeft, 0, 16, 0, 16)
		self.FooterLeft.Size = UDim2.fromOffset(0, 46)
		self.FooterLeft.AnchorPoint = Vector2.new(0, 0.5)
		self.Footer.Size = UDim2.new(1, -90, 0, 46)
		self.Footer.AnchorPoint = Vector2.new(0, 0.5)
	end

	const dock = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(0, 46),
		ZIndex = 3,
		BackgroundColor3 = Theme.Field,
		BackgroundTransparency = surface_alpha(0.14),
		BorderSizePixel = 0,
		Visible = false,
		Parent = self.surface,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(dock, 23)
	Shadow(dock, nil, 0.62, 16, nil, UDim2.fromOffset(0, 4))

	const scroll = New("ScrollingFrame", {
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.new(1, -10, 1, -10),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollHint = false,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Parent = dock,
	})
	const track = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 36),
		Parent = scroll,
	})
	const marker = New("Frame", {
		BackgroundColor3 = Theme.Highlight,
		BorderSizePixel = 0,
		Visible = false,
		Parent = track,
		ThemeTag = { BackgroundColor3 = "Highlight" },
	})
	Corner(marker, 18)
	self.paint_pill = subpixel_capsule(marker, false, dock)
	-- The front edge arrives before the back edge, so the highlight stretches between tabs.
	const left_edge = New("NumberValue", { Parent = marker })
	const right_edge = New("NumberValue", { Parent = marker })
	local rest_width = 1
	const function place_marker()
		const width = math.max(0, right_edge.Value - left_edge.Value)
		const squeeze = math.clamp((width / rest_width - 1) * 0.1, 0, 0.14)
		marker.Position = UDim2.fromScale(left_edge.Value, squeeze / 2)
		marker.Size = UDim2.fromScale(width, 1 - squeeze)
	end
	Track(left_edge.Changed:Connect(place_marker))
	Track(right_edge.Changed:Connect(place_marker))
	const tabs = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = track,
	})
	self.TabBar = tabs
	const tab_gap = 4
	List(tabs, tab_gap, Enum.FillDirection.Horizontal)
	const actions = self.Footer and self.Footer:FindFirstChildOfClass("UIListLayout")
	local left_motion, right_motion, pan, resize
	const wide_pad, small_pad = 24, 20
	local last_width, last_left, last_right
	local compact, view, full = false, 0, 0

	const function glide(object, goal)
		return SpringTween(object, goal, 0.3, 1, 620)
	end

	function self:move_tab_pill(button, animate, settle)
		const moving = animate and marker.Visible and AnimationInfo("Tab").Time > 0
		const count = #self.Tabs
		const spacing = compact and small_pad or wide_pad
		const basis = math.max(1, full + 30 * count)
		track.Size = UDim2.fromOffset(basis, 36)
		local x, left, width = 0, 0, 0
		for index, tab in self.Tabs do
			const selected = tab.Button == button
			const inner = tab.pill_min + ((selected or not compact) and tab.pill_text or 0)
			const w = inner + spacing
			if selected then
				left, width = x, w
			end
			x += w + tab_gap
			-- Offsets drop fractions, so widths use scale to keep the text from jumping when they settle.
			const size = UDim2.fromScale(w / basis, 1)
			const row_size = UDim2.new(1, inner - w, 1, 0)
			if moving and tab.pill_target == size and tab.pill_inner == inner then
				continue
			end
			tab.pill_target, tab.pill_inner = size, inner
			Tween(tab.Label, { TextTransparency = (selected or not compact) and 0 or 1 }, TweenInfo.new(moving and 0.12 or 0))
			if tab.pill_motion then
				tab.pill_motion:Cancel()
				tab.pill_motion = nil
			end
			if tab.row_motion then
				tab.row_motion:Cancel()
				tab.row_motion = nil
			end
			if moving then
				tab.pill_motion = glide(tab.Button, { Size = size })
				if tab.pill_row.Size ~= row_size then
					tab.row_motion = glide(tab.pill_row, { Size = row_size })
				end
			else
				tab.Button.Size = size
				tab.pill_row.Size = row_size
			end
		end

		const total = math.max(0, x - tab_gap)
		scroll.CanvasSize = UDim2.fromOffset(total, 0)
		-- When every tab fits, the highlight can overshoot the ends without being cut.
		scroll.ClipsDescendants = total > view
		dock.Visible = total > 0 and view > 0
		const target_width = math.min(total, view) + 10
		if not moving or last_width ~= target_width then
			last_width = target_width
			const bounds = UDim2.fromOffset(target_width, 46)
			if resize then
				resize:Cancel()
				resize = nil
			end
			if moving and dock.Size ~= bounds then
				resize = glide(dock, { Size = bounds })
			else
				dock.Size = bounds
			end
		end
		if not button or not dock.Visible then
			return
		end
		const from, to = left / basis, (left + width) / basis
		if not moving or last_left ~= from or last_right ~= to then
			const forward = from > left_edge.Value
			last_left, last_right = from, to
			for _, motion in { left_motion or false, right_motion or false } do
				if motion then
					motion:Cancel()
				end
			end
			left_motion, right_motion = nil, nil
			rest_width = to - from
			if not moving then
				left_edge.Value, right_edge.Value = from, to
				place_marker()
			elseif settle then
				-- On a size switch the highlight stays locked to its tab instead of stretching.
				left_motion = glide(left_edge, { Value = from })
				right_motion = glide(right_edge, { Value = to })
			else
				const function move_edge(edge, value, leads)
					return SpringTween(edge, { Value = value }, leads and 0.34 or 0.3, leads and 0.82 or 1, leads and 900 or 620)
				end
				left_motion = move_edge(left_edge, from, not forward)
				right_motion = move_edge(right_edge, to, forward)
			end
		end
		marker.Visible = true
		if pan then
			pan:Cancel()
			pan = nil
		end
		const scale = math.max(self.Scale.Scale, 0.05)
		const current = scroll.CanvasPosition.X
		const first = math.max(0, math.min(left, left + width - view))
		const last = math.max(0, math.min(left, total - view))
		const target = math.clamp(current, first * scale, last * scale)
		if target ~= current then
			if moving then
				pan = glide(scroll, { CanvasPosition = Vector2.new(target, 0) })
			else
				scroll.CanvasPosition = Vector2.new(target, 0)
			end
		end
	end

	local last_scale, last_fit
	const function layout()
		const scale = math.max(self.Scale.Scale, 0.05)
		-- Rendered sizes lag behind a scale change, which would briefly collapse the labels.
		const frame_width = self.Scale.Parent.Size.X.Offset
		const rescaled = last_scale ~= scale
		last_scale = scale
		local left, right = 0, 62
		if actions then
			const tool_width = tools.AbsoluteContentSize.X
			self.FooterLeft.Visible = tool_width > 0
			if tool_width > 0 then
				left = 48 + math.ceil(tool_width / scale)
			end
			if actions.AbsoluteContentSize.X > 0 then
				right = 74 + math.ceil(actions.AbsoluteContentSize.X / scale)
			end
		end
		const count = #self.Tabs
		local text_room = 0
		full = -tab_gap
		for _, tab in self.Tabs do
			const base = tab.Icon and tab.Icon.Size.X.Offset or tab.text_width
			const text = tab.Icon and tab.text_width + 7 or 0
			tab.pill_min = base
			tab.pill_text = text
			text_room = math.max(text_room, text)
			full += base + text + tab_gap
		end
		-- The narrow form with the longest name open. When it no longer fits beside the tools, the tabs take their own row.
		local narrow = -tab_gap + text_room + small_pad * count
		for _, tab in self.Tabs do
			narrow += tab.pill_min + tab_gap
		end
		const stacked = actions and frame_width - left - right - 38 < narrow
		self.tab_fit_width = actions and math.ceil(left + right + 38 + narrow) or nil
		const center = stacked and -31 or -35
		grip.Position = UDim2.new(1, -16, 1, center)
		if actions then
			self.Footer.Position = UDim2.new(0, 16, 1, center)
			self.FooterLeft.Position = self.Footer.Position
			shell.Size = UDim2.new(1, -28, 1, stacked and -175 or -125)
		end
		if stacked then
			left, right = 0, 0
		end
		dock.Position = UDim2.new(0.5, math.round((left - right) / 2), 1, stacked and -62 or -12)
		view = math.max(0, frame_width - left - right - 38)
		compact = full + wide_pad * count > view
		-- The tabs keep their size while the window resizes. A spring only restarts when its goal changes,
		-- so switching sizes glides through the rest of the drag.
		const fit = `{view} {full} {count}`
		if rescaled or last_fit ~= fit then
			last_fit = fit
			self:move_tab_pill(self.ActiveTab and self.ActiveTab.Button, self.Visible and dock.Visible and not rescaled, true)
		end
	end
	self.layout_pill = layout
	if actions then
		Track(actions:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layout))
		Track(tools:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layout))
	end
	Track(self.surface:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	layout()
end

const atmosphere_fade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.2, 0.1),
	NumberSequenceKeypoint.new(0.4, 0.35),
	NumberSequenceKeypoint.new(0.6, 0.65),
	NumberSequenceKeypoint.new(0.8, 0.9),
	NumberSequenceKeypoint.new(1, 1),
})
const atmosphere_fields = {
	{ hue = -0.02, sat = 0.21, fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1),
		NumberSequenceKeypoint.new(0.62, 0.94),
		NumberSequenceKeypoint.new(0.8, 0.68),
		NumberSequenceKeypoint.new(1, 0.1),
	}) },
	{ hue = -0.022, sat = 0.5, offset = Vector2.new(0.1, 0.62), drift = Vector2.new(-0.09, 0), scale = 1.2, time = 21, sway = 1.1 },
	{ hue = -0.06, sat = 0.45, offset = Vector2.new(-0.25, 0.66), drift = Vector2.new(0.03, -0.05), scale = 1.2, time = 17, sway = 0.8 },
	{ hue = 0.06, sat = 0.3, offset = Vector2.new(0.55, 0.34), drift = Vector2.new(-0.04, 0.04), scale = 1.25, grow = 1.35, time = 24, sway = 0.3 },
	{ color = Color3.fromRGB(224, 246, 180), offset = Vector2.new(-0.1, 0.68), drift = Vector2.new(0.14, -0.03), scale = 1.1, time = 14, sway = 0.6 },
}
const atmosphere_states = {
	idle = { 0.6, 0.85, 0.4, 0.13, 0 },
	focus = { 0.7, 0.95, 0.65, 0.18, 0 },
	busy = { 0.8, 1, 0.75, 0.55, 0.34 },
	launch = { 1, 1, 0.8, 0.7, 0.5 },
	error = { 0.7, 0.24, 0.16, 0.2, 0.42 },
}
local function atmosphere_strength()
	return Theme.Window.G > 0.5 and 0.62 or 0.36
end
Library.atmospheres = {}
Library.atmosphere_work = 0

function Library:_atmosphere_color(field, state)
	if field.color then
		return state == "error" and Theme.Danger or field.color
	end
	const light = Theme.Window.G > 0.5
	local hue, sat = Theme.Accent:ToHSV()
	const window_hue, window_sat = Theme.Window:ToHSV()
	const highlight_hue, highlight_sat = Theme.Highlight:ToHSV()
	const function distance(value)
		const gap = math.abs(value - window_hue)
		return math.min(gap, 1 - gap)
	end
	-- A glow close to the window's own hue stays clean instead of mixing to brown or gray.
	if not light and window_sat > 0.25 and distance(highlight_hue) < distance(hue) then
		hue, sat = highlight_hue, highlight_sat
	end
	if light then
		return Color3.fromHSV((hue + field.hue) % 1, math.min(1, sat * 1.2) * field.sat, 1)
	end
	return Color3.fromHSV((hue + field.hue) % 1, math.min(0.8, sat * 2.1), 0.3 + 0.6 * math.min(1, sat * 3))
end

function Library:_atmosphere_edge()
	const strength = atmosphere_strength()
	local color = Theme.Window
	for index, alpha in { 0.4, 0.22, 0.14, 0.04 } do
		color = color:Lerp(self:_atmosphere_color(atmosphere_fields[index], "idle"), alpha * strength)
	end
	return color
end

function Library:_atmosphere_state()
	if self.atmosphere_error and os.clock() < self.atmosphere_error then
		return "error"
	end
	return self.atmosphere_work > 0 and "busy" or (self.atmosphere_focus and "focus" or "idle")
end

function Library:_sync_atmosphere(time)
	const state = self:_atmosphere_state()
	for _, atmosphere in self.atmospheres do
		atmosphere:set(state, time or 0.6)
	end
end

-- Oversized elliptical gradients stand in for the shader. Each one fills the surface, so its corners stay clean.
function Library:atmosphere(surface, radius, rise)
	const native = game:GetService("TweenService")
	const frames, glows = {}, {}
	const atmosphere = { state = "idle", opacity = 1, active = false, lean = 0, pulses = 0 }
	const function rest(field)
		return field.offset + Vector2.new(atmosphere.lean * field.sway, -(rise or 0))
	end
	const function drift(glow)
		const field, gradient = glow.field, glow.gradient
		const offset = rest(field)
		gradient.Offset = offset
		gradient.Scale = field.scale
		glow.motion = native:Create(gradient, TweenInfo.new(field.time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Offset = offset + field.drift,
			Scale = field.grow or field.scale,
		})
		if atmosphere.active then
			glow.motion:Play()
		end
	end
	for index, field in atmosphere_fields do
		const frame = New("Frame", {
			Name = "Atmosphere",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Interactable = false,
			ZIndex = 0,
			Parent = surface,
			ThemeTag = { BackgroundColor3 = false },
		})
		Corner(frame, radius)
		const gradient = New("UIGradient", {
			Transparency = field.fade or atmosphere_fade,
			Rotation = field.fade and 90 or 0,
			Parent = frame,
		})
		if rise and not field.offset then
			frame.Visible = false
		elseif field.offset then
			frame.Visible = pcall(function()
				gradient.Type = Enum.GradientType.Elliptical
				gradient.Scale = field.scale
				gradient.Offset = rest(field)
			end)
			if frame.Visible then
				const glow = { field = field, gradient = gradient }
				table.insert(glows, glow)
				drift(glow)
			end
		end
		frames[index] = frame
	end

	function atmosphere:set(state, time, boost)
		self.state = state
		const info = TweenInfo.new(Library.Animations.Enabled == false and 0 or time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		const strength = atmosphere_strength() * self.opacity * (boost or 1)
		for index, frame in frames do
			Tween(frame, {
				BackgroundColor3 = Library:_atmosphere_color(atmosphere_fields[index], state),
				BackgroundTransparency = math.max(0, 1 - atmosphere_states[state][index] * strength),
			}, info)
		end
	end

	function atmosphere:play(active)
		self.active = active and Library.Animations.Enabled ~= false and not GuiService.ReducedMotionEnabled
		for _, glow in glows do
			if glow.leaning then
				glow.leaning = false
				glow.motion:Cancel()
				drift(glow)
			elseif self.active then
				glow.motion:Play()
			else
				glow.motion:Pause()
			end
		end
	end

	function atmosphere:pulse(boost)
		if not self.active then
			return
		end
		self.pulses += 1
		const pulse = self.pulses
		self:set(self.state, 0.2, boost)
		task.delay(0.2, function()
			if self.pulses == pulse and surface.Parent then
				self:set(self.state, 0.9)
			end
		end)
	end

	-- The glow slides to the side of the window that needs attention, from -0.5 to 0.5.
	function atmosphere:lean_to(lean)
		self.lean = lean
		for _, glow in glows do
			glow.motion:Cancel()
			if not self.active then
				drift(glow)
				continue
			end
			const field = glow.field
			const motion = native:Create(glow.gradient, TweenInfo.new(0.5 + field.scale * 0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Offset = rest(field),
				Scale = field.scale,
			})
			glow.motion, glow.leaning = motion, true
			motion.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed and glow.motion == motion then
					glow.leaning = false
					drift(glow)
				end
			end)
			motion:Play()
		end
	end

	table.insert(self.atmospheres, atmosphere)
	surface.Destroying:Once(function()
		for _, glow in glows do
			glow.motion:Cancel()
		end
		const index = table.find(self.atmospheres, atmosphere)
		if index then
			table.remove(self.atmospheres, index)
		end
	end)
	self:OnRepaint(function()
		atmosphere:set(atmosphere.state, 0)
	end, surface)
	atmosphere:set("idle", 0)
	return atmosphere
end

function Library:floating_glow(gui, surface, radius, rise, opacity)
	const atmosphere = self:atmosphere(surface, radius, rise)
	atmosphere.opacity = opacity
	atmosphere:set("idle", 0)
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		atmosphere:play(gui.Enabled)
	end)
	return atmosphere
end

for _, event in { "TextBoxFocused", "TextBoxFocusReleased" } do
	Track(UserInputService[event]:Connect(function(box)
		for _, window in Library.Windows do
			if box:IsDescendantOf(window.Main) then
				Library.atmosphere_focus = event == "TextBoxFocused"
				Library:_sync_atmosphere(0.4)
				return
			end
		end
	end))
end

function Library:Window(opts)
	opts = opts or {}
	local width = opts.Width or 620
	local height = opts.Height or 560

	local defaultTheme = opts.DefaultTheme or self.DefaultTheme
	if type(defaultTheme) == "string" and defaultTheme ~= "" then
		pcall(function()
			if self:ApplyThemeByName(defaultTheme) then
				self.Defaults.__layer_theme = CloneConfigValue(self:GetThemeConfigValue())
			end
		end)
	end

	pcall(function()
		local folder = opts.ThemeFolder or opts.Folder or "layer.app"
		local path = folder .. "/settings/theme.json"
		if not (isfile and isfile(path)) then
			return
		end

		local raw = readfile(path)
		if not raw then
			return
		end

		local ok, data = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if not ok or type(data) ~= "table" or type(data.Colors) ~= "table" then
			return
		end

		for key, hex in data.Colors do
			if Theme[key] ~= nil then
				local color, alpha = FromHex(hex)
				if color then
					Theme[key] = color
					if alpha then
						ThemeAlpha[key] = alpha
					end
				end
			end
		end

		self:Repaint()
	end)

	if opts.Discord and opts.Discord.Enabled ~= false and opts.Discord.Invite then
		local inv = opts.Discord.Invite
		local markerName = "layer_discord_" .. inv .. ".dat"
		local markerPath = LayerWorkspacePath(markerName)
		local remember = opts.Discord.RememberJoins ~= false
		local joined = false

		if remember then
			pcall(function()
				if isfile and (isfile(markerPath) or isfile(markerName)) then
					joined = true
				end
			end)
		end

		if not joined then
			pcall(function()
				local req = request or http_request or (http and http.request)
				if not req then
					return
				end
				req({
					Url = "http://127.0.0.1:6463/rpc?v=1",
					Method = "POST",
					Headers = {
						["Content-Type"] = "application/json",
						["Origin"] = "https://discord.com",
					},
					Body = HttpService:JSONEncode({
						cmd = "INVITE_BROWSER",
						args = { code = inv },
						nonce = tick(),
					}),
				})
				if remember then
					pcall(function()
						if writefile then
							writefile(markerPath, "1")
						end
					end)
				end
			end)
		end
	end

	if opts.KeySystem then
		local ks = opts.KeySettings or {}
		local title = ks.Title or "Key System"
		local subtitle = ks.Subtitle or "Enter your key to continue"
		local note = ks.Note or ""
		local legacyFileName = (ks.FileName or "key") .. ".dat"
		local fileName = LayerWorkspacePath(legacyFileName)
		local saveKey = ks.SaveKey ~= false
		local grabFromSite = ks.GrabKeyFromSite == true
		local keys = ks.Key or {}

		local keyValid = false

		if saveKey then
			pcall(function()
				local savedPath = isfile and (isfile(fileName) and fileName or legacyFileName)
				if savedPath and isfile(savedPath) then
					local saved = readfile(savedPath)
					if saved then
						saved = saved:gsub("%s+", "")
					end
					local validKeys = keys
					if grabFromSite and type(keys) == "table" then
						local fresh = {}
						for _, url in keys do
							pcall(function()
								local res = game:HttpGet(url)
								if res then
									for _, line in string.split(res, "\n") do
										table.insert(fresh, line:gsub("%s+", ""))
									end
								end
							end)
						end
						if #fresh > 0 then
							validKeys = fresh
						end
					end
					for _, k in validKeys do
						if saved == k:gsub("%s+", "") then
							keyValid = true
							break
						end
					end
				end
			end)
		end

		if not keyValid then
			local gui = New("ScreenGui", {
				Name = RandomName(),
				ResetOnSpawn = false,
				IgnoreGuiInset = true,
				AutoLocalize = false,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				DisplayOrder = MAX_DISPLAY_ORDER,
			})
			ParentGui(gui)

			local card = New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(520, 178),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundColor3 = Theme.Window,
				BorderSizePixel = 0,
				Active = true,
				Parent = gui,
				ThemeTag = { BackgroundColor3 = "Window" },
			})
			Corner(card, 9)
			Stroke(card, Theme.WindowBorder)

			local shadowHolder = New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.new(1, 35, 1.096, 35),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Parent = card,
			})
			New("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 0,
				Image = "rbxassetid://5587865193",
				ImageColor3 = Color3.fromRGB(20, 20, 20),
				Size = UDim2.new(1.6, 0, 1.3, 0),
				Position = UDim2.fromScale(0.5, 0.5),
				ImageTransparency = 0.5,
				Parent = shadowHolder,
			})

			local ksTitle = Label(card, title, Theme.TextBright, Theme.TextSize - 2, Theme.FontMedium)
			ksTitle.Position = UDim2.fromOffset(24, 22)
			ksTitle.Size = UDim2.fromOffset(200, 16)

			local ksSub = Label(card, subtitle, Theme.TextDim, Theme.TextSize - 4)
			ksSub.Position = UDim2.fromOffset(24, 40)
			ksSub.Size = UDim2.fromOffset(200, 13)

			local announce = Label(card, "Get Key", Theme.TextBright, Theme.TextSize - 2, Theme.FontMedium)
			announce.Position = UDim2.fromOffset(286, 22)
			announce.Size = UDim2.fromOffset(210, 16)

			local descr = New("TextLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(210, 60),
				Position = UDim2.fromOffset(286, 42),
				TextColor3 = Theme.TextDim,
				RichText = true,
				Text = note ~= "" and note
					or 'To obtain the key, simply click on <font color="rgb(232,161,168)">Get-Key</font>. This will copy the key link to your clipboard. For any help, don\'t hesitate to ask on our Discord by clicking on <font color="rgb(120,170,230)">Discord</font>.',
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextWrapped = true,
				Font = Theme.Font,
				TextSize = Theme.TextSize - 4,
				Parent = card,
				ThemeTag = { TextColor3 = "TextDim" },
			})

			New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(262, 89),
				Size = UDim2.new(0, 1, 1, -44),
				BackgroundColor3 = Theme.BorderSoft,
				BorderSizePixel = 0,
				Parent = card,
				ThemeTag = { BackgroundColor3 = "BorderSoft" },
			})

			local field = New("Frame", {
				Position = UDim2.fromOffset(24, 68),
				Size = UDim2.fromOffset(214, 32),
				BackgroundColor3 = Theme.Field,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Parent = card,
				ThemeTag = { BackgroundColor3 = "Field" },
			})
			Corner(field, 6)
			Stroke(field, Theme.Border)

			local box = New("TextBox", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -15, 0, 14),
				Position = UDim2.new(0.517, 0, 0.5, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
				PlaceholderText = "Input script key here...",
				PlaceholderColor3 = Theme.TextDim,
				Font = Theme.Font,
				TextColor3 = Theme.Text,
				TextSize = Theme.TextSize,
				Text = "",
				ClearTextOnFocus = false,
				Parent = field,
				ThemeTag = { PlaceholderColor3 = "TextDim", TextColor3 = "Text" },
			})

			local validateFrame = New("Frame", {
				Position = UDim2.fromOffset(61, 124),
				Size = UDim2.fromOffset(140, 30),
				BackgroundColor3 = Theme.Highlight,
				BorderSizePixel = 0,
				Parent = card,
				ThemeTag = { BackgroundColor3 = "Highlight" },
			})
			Corner(validateFrame, 6)

			local btn = New("TextButton", {
				Size = UDim2.fromScale(1, 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "Validate Key",
				TextColor3 = Color3.fromRGB(40, 32, 34),
				TextSize = Theme.TextSize,
				Font = Theme.FontMedium,
				Parent = validateFrame,
			})

			local errorLabel = Label(card, "", Theme.Danger, Theme.TextSize - 5)
			errorLabel.Position = UDim2.fromOffset(24, 104)
			errorLabel.Size = UDim2.fromOffset(214, 14)
			errorLabel.Visible = false

			if ks.GetKey then
				local gkFrame = New("Frame", {
					Position = UDim2.fromOffset(286, 124),
					Size = UDim2.fromOffset(100, 30),
					BackgroundColor3 = Theme.Highlight,
					BorderSizePixel = 0,
					Parent = card,
					ThemeTag = { BackgroundColor3 = "Highlight" },
				})
				Corner(gkFrame, 6)
				local gkBtn = New("TextButton", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Text = "Get-Key",
					TextColor3 = Color3.fromRGB(40, 32, 34),
					TextSize = Theme.TextSize,
					Font = Theme.FontMedium,
					Parent = gkFrame,
				})
				Track(gkBtn.Activated:Connect(function()
					pcall(function()
						if setclipboard then
							setclipboard(ks.GetKey)
						end
					end)
				end))
			end

			if ks.Discord then
				local dcFrame = New("Frame", {
					Position = UDim2.fromOffset(396, 124),
					Size = UDim2.fromOffset(100, 30),
					BackgroundColor3 = Theme.Field,
					BorderSizePixel = 0,
					Parent = card,
					ThemeTag = { BackgroundColor3 = "Field" },
				})
				Corner(dcFrame, 6)
				Stroke(dcFrame, Theme.Border)
				local dcBtn = New("TextButton", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Text = "Discord",
					TextColor3 = Theme.TextBright,
					TextSize = Theme.TextSize,
					Font = Theme.FontMedium,
					Parent = dcFrame,
					ThemeTag = { TextColor3 = "TextBright" },
				})
				Track(dcBtn.Activated:Connect(function()
					pcall(function()
						if setclipboard then
							setclipboard("https://discord.gg/" .. ks.Discord)
						end
					end)
				end))
			end

			do
				local dragStart, startPos
				BindDrag(card, function(position)
					const delta = position - dragStart
					card.Position = startPos + UDim2.fromOffset(delta.X, delta.Y)
				end, function(position)
					dragStart = position
					startPos = card.Position
				end)
			end

			local done = false
			local function validate()
				if done then
					return
				end
				local input = box.Text:gsub("%s+", "")
				if input == "" then
					return
				end

				local validKeys = keys
				if grabFromSite then
					local fresh = {}
					for _, url in keys do
						pcall(function()
							local res = game:HttpGet(url)
							if res then
								for _, line in string.split(res, "\n") do
									table.insert(fresh, line:gsub("%s+", ""))
								end
							end
						end)
					end
					if #fresh > 0 then
						validKeys = fresh
					end
				end

				local ok = false
				for _, k in validKeys do
					if input == k:gsub("%s+", "") then
						ok = true
						break
					end
				end

				if ok then
					done = true
					if saveKey then
						pcall(function()
							if writefile then
								writefile(fileName, input)
							end
						end)
					end
					gui:Destroy()
				else
					errorLabel.Text = "invalid key, try again."
					errorLabel.Visible = true
				end
			end

			Track(btn.Activated:Connect(validate))
			Track(box.FocusLost:Connect(function(enter)
				if enter then
					validate()
				end
			end))

			repeat
				task.wait()
			until done
			gui:Destroy()
		end
	end

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		AutoLocalize = false,
		IgnoreGuiInset = true,
		DisplayOrder = MAX_DISPLAY_ORDER,
	})
	ParentGui(gui)

	local main = New("Frame", {
		Visible = false,
		Size = UDim2.fromOffset(width, height),
		Position = opts.Position or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BackgroundTransparency = Theme.WindowAlpha,
		Interactable = true,
		BorderSizePixel = 0,
		Parent = gui,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(main, 28)
	const surface = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BackgroundTransparency = Theme.WindowAlpha,
		BorderSizePixel = 0,
		Interactable = true,
		Parent = main,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	SetVisual(main, "BackgroundTransparency", 1)
	Corner(surface, 28)
	local window_alpha = Theme.WindowAlpha
	if opts.UIBlur ~= false and RunService:IsStudio() then
		const ok, blur = pcall(Instance.new, "UIBlur")
		if ok then
			window_alpha = math.max(window_alpha, 0.38)
			main.BackgroundTransparency = 1
			surface.BackgroundTransparency = window_alpha
			blur.Parent = surface
		end
	end
	const atmosphere = Library:atmosphere(surface, 28)
	atmosphere.opacity = 1 - window_alpha
	Shadow(surface, nil, 0.45, 34, nil, UDim2.fromOffset(0, 10))

	local innerOutline = New("Frame", {
		Size = UDim2.new(1, -2, 1, -2),
		Position = UDim2.fromOffset(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 250,
		Parent = main,
	})
	innerOutline.Position = UDim2.fromScale(0.5, 0.5)
	surface:GetPropertyChangedSignal("Size"):Connect(function()
		innerOutline.Size = surface.Size + UDim2.fromOffset(-2, -2)
	end)
	Corner(innerOutline, 27)
	local innerStroke = Stroke(innerOutline, Theme.WindowBorder, 1, 0.45)
	Library:Tag(innerStroke, { Color = "WindowBorder" })
	local scale = New("UIScale", { Parent = main })

	local topBar = New("Frame", {
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor3 = Theme.TopBar,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 211,
		Parent = surface,
		ThemeTag = { BackgroundColor3 = "TopBar" },
	})
	Corner(topBar, 28)
	local title = New("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.fromOffset(20, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = topBar,
	})
	local titleList = List(title, 0, Enum.FillDirection.Horizontal)
	titleList.VerticalAlignment = Enum.VerticalAlignment.Center

	local titleName = Label(title, opts.Title or "layer", Theme.Accent, Theme.TextSize + 4, Theme.FontMedium)
	Library:Tag(titleName, { TextColor3 = "Accent" })
	titleName.LayoutOrder = 1
	titleName.Size = UDim2.new(0, 0, 1, 0)
	titleName.AutomaticSize = Enum.AutomaticSize.X
	local titleSuffix = Label(title, opts.Suffix or ".app", Theme.Highlight, Theme.TextSize + 4, Theme.FontMedium)
	Library:Tag(titleSuffix, { TextColor3 = "Highlight" })
	titleSuffix.Size = UDim2.new(0, 0, 1, 0)
	titleSuffix.AutomaticSize = Enum.AutomaticSize.X
	titleSuffix.LayoutOrder = 2
	if opts.SectionTitleStyle == "border" or opts.SectionTitle == "border" then
		Library.SectionTitleStyle = "border"
	elseif opts.SectionTitleStyle == "inline" or opts.SectionTitle == "inline" then
		Library.SectionTitleStyle = "inline"
	end

	local tabStyle = (opts.TabStyle == "side" or opts.CategoryMod == 2) and "side" or "top"
	if opts.TabStyle == "pill" then
		tabStyle = "pill"
	end
	local tabWidth = opts.TabWidth or 140
	local footerHeight = opts.Footer == false and 0 or 40

	local tabBar
	local pill_clip
	local layoutTabs
	local segment

	local sidebar, sync_sidebar
	if tabStyle == "side" then
		title.Position = UDim2.fromOffset(28, 0)
		sidebar = New("Frame", {
			BackgroundColor3 = Theme.Section,
			BackgroundTransparency = surface_alpha(0.34),
			BorderSizePixel = 0,
			Interactable = false,
			Parent = surface,
			ThemeTag = { BackgroundColor3 = "Section" },
		})
		Corner(sidebar, 20)
		Shadow(sidebar, nil, 0.8, 8, nil, UDim2.fromOffset(0, 1))
		pill_clip = New("Frame", {
			Position = UDim2.fromOffset(14, 58),
			Size = UDim2.new(0, tabWidth, 1, -(47 + footerHeight + 22)),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Interactable = false,
			Parent = surface,
		})

		tabBar = New("ScrollingFrame", {
			Size = UDim2.new(0, tabWidth, 1, -(47 + footerHeight + 22)),
			ScrollHint = false,
			Position = UDim2.fromOffset(14, 58),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 0,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			Parent = surface,
		})
		List(tabBar, 4)
	elseif tabStyle == "top" then
		const track = New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Theme.Field,
			BorderSizePixel = 0,
			Visible = false,
			Parent = topBar,
			ThemeTag = { BackgroundColor3 = "Field" },
		})
		Corner(track, 16)
		const limit = New("UISizeConstraint", { MaxSize = Vector2.new(0, 32), Parent = track })
		const scroll = New("ScrollingFrame", {
			Position = UDim2.fromOffset(3, 0),
			Size = UDim2.new(1, -6, 1, 0),
			ScrollHint = false,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 0,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			Parent = track,
		})
		segment = New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Theme.Window,
			BorderSizePixel = 0,
			Visible = false,
			Parent = scroll,
			ThemeTag = { BackgroundColor3 = false },
		})
		Corner(segment, 13)
		Shadow(segment, nil, 0.6, 3, nil, UDim2.fromOffset(0, 1))
		const function paint_segment()
			segment.BackgroundColor3 = Theme.Window.G > 0.5 and Theme.Window or Theme.FieldHover
		end
		Library:OnRepaint(paint_segment, segment)
		paint_segment()
		tabBar = New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.fromOffset(0, 26),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = scroll,
		})
		List(tabBar, 0, Enum.FillDirection.Horizontal)

		layoutTabs = function()
			const s = math.max(scale.Scale, 0.05)
			const x = 20 + math.floor(title.AbsoluteSize.X / s + 0.5) + 16
			const width = math.ceil(tabBar.AbsoluteSize.X / s)
			track.Position = UDim2.new(0, x, 0.5, 0)
			track.Size = UDim2.new(1, -(x + 14), 0, 32)
			track.Visible = width > 0
			limit.MaxSize = Vector2.new(width + 6, 32)
			scroll.CanvasSize = UDim2.fromOffset(width, 0)
		end
		Track(tabBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTabs))
	end
	if layoutTabs then
		Track(title:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutTabs))
		layoutTabs()
	end

	local shellLeft = tabStyle == "side" and (14 + tabWidth + 14) or 14
	const bottom = tabStyle == "pill" and 56 or 0
	local shell = New("Frame", {
		Size = UDim2.new(1, -(14 + shellLeft), 1, -(47 + footerHeight + 22 + bottom)),
		Position = UDim2.fromOffset(shellLeft, 58),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = surface,
	})
	Corner(shell, 16)

	-- Offset the page inset so the first section starts right under the header.
	local bodyTop = Library.SectionTitleStyle == "border" and -12 or -6
	local body = New("Frame", {
		Size = UDim2.new(1, 0, 1, -(bodyTop + 8)),
		Position = UDim2.fromOffset(0, bodyTop),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = shell,
	})

	local footer, footerLeft
	if footerHeight > 0 then
		footer = New("Frame", {
			Size = UDim2.new(1, -46, 0, footerHeight - 1),
			Position = UDim2.new(0, 20, 1, -(footerHeight + 8)),
			BackgroundTransparency = 1,
			Parent = surface,
		})
		local fList = List(footer, 16, Enum.FillDirection.Horizontal)
		fList.HorizontalAlignment = Enum.HorizontalAlignment.Right
		fList.VerticalAlignment = Enum.VerticalAlignment.Center

		footerLeft = New("Frame", {
			Size = UDim2.new(0, 0, 0, footerHeight - 1),
			AutomaticSize = Enum.AutomaticSize.X,
			Position = UDim2.new(0, 20, 1, -(footerHeight + 8)),
			BackgroundTransparency = 1,
			ZIndex = 265,
			Parent = surface,
		})
		if tabStyle ~= "side" then
			local lList = List(footerLeft, 6, Enum.FillDirection.Horizontal)
			lList.VerticalAlignment = Enum.VerticalAlignment.Center
		end
	end

	local overlay = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 300,
		Parent = main,
	})
	local blocker = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 110,
		Parent = overlay,
	})

	local window = setmetatable({
		Gui = gui,
		Main = main,
		surface = surface,
		atmosphere = atmosphere,
		TopBar = topBar,
		TabBar = tabBar,
		Body = body,
		Footer = footer,
		FooterLeft = footerLeft,
		Overlay = overlay,
		Blocker = blocker,
		Scale = scale,
		TabStyle = tabStyle,
		TabWidth = tabWidth,
		BaseScale = 1,
		FloatStack = {},
		UserScale = Library.InterfaceUserScale or 1,
		Opacity = 1 - window_alpha,
		Width = width,
		Height = height,
		MinWidth = opts.MinWidth or 460,
		MinHeight = opts.MinHeight or 320,
		Tabs = {},
		Visible = false,
	}, Window)

	if tabStyle == "top" then
		const native = game:GetService("TweenService")
		local motion, goal, goal_size
		function window:move_tab_pill(button, animate)
			const s = math.max(scale.Scale, 0.05)
			const width = button.AbsoluteSize.X / s
			if width <= 0 then
				return
			end
			const pos = UDim2.new(0, (button.AbsolutePosition.X - tabBar.AbsolutePosition.X) / s, 0.5, 0)
			const size = UDim2.fromOffset(width, 26)
			if goal == pos and goal_size == size then
				return
			end
			goal, goal_size = pos, size
			if motion then
				motion:Cancel()
				motion = nil
			end
			if animate and segment.Visible and AnimationInfo("Tab").Time > 0 then
				motion = native:Create(segment, TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = pos, Size = size })
				motion:Play()
			else
				segment.Position, segment.Size = pos, size
			end
			segment.Visible = true
		end
		Track(tabBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if window.ActiveTab then
				window:move_tab_pill(window.ActiveTab.Button, false)
			end
		end))
	end

	local toggleSidebar
	if tabStyle == "side" then
		function sync_sidebar(info)
			const collapsed = window.SidebarCollapsed
			const width = (collapsed and COMPACT_TAB_WIDTH or tabWidth) + 12
			-- A long title or the compact strip keeps the panel below the header.
			const title_end = 20 + title.AbsoluteSize.X / math.max(scale.Scale, 0.05)
			const top = (collapsed or title_end > width) and 50 or 8
			const goal = { Position = UDim2.fromOffset(8, top), Size = UDim2.new(0, width, 1, -(top + 8)) }
			if info then
				Tween(sidebar, goal, info)
			else
				sidebar.Position, sidebar.Size = goal.Position, goal.Size
			end
			info = info or TweenInfo.new(0)
			const tools = {}
			if footerLeft then
				for index, tool in footerLeft:GetChildren() do
					if tool:IsA("GuiObject") then
						table.insert(tools, { tool = tool, order = tool.LayoutOrder * 100 + index })
					end
				end
				table.sort(tools, function(a, b)
					return a.order < b.order
				end)
				Tween(footerLeft, { Position = UDim2.new(0, collapsed and 25 or 28, 1, -(footerHeight + 8)) }, info)
			end
			-- The compact strip only fits one icon across, so the tools stack upwards.
			const stack = collapsed and math.max(#tools - 1, 0) * 30 or 0
			for index, entry in tools do
				entry.tool.AnchorPoint = Vector2.new(0, 0.5)
				const position = collapsed and UDim2.new(0, 0, 0.5, (index - #tools) * 30) or UDim2.new(0, (index - 1) * 30, 0.5, 0)
				Tween(entry.tool, { Position = position }, info)
			end
			const tabs_bottom = math.max(footerHeight + 11, footerHeight + 8 + stack)
			Tween(tabBar, { Size = UDim2.new(0, width - 12, 1, -(58 + tabs_bottom)) }, info)
		end
		if footerLeft then
			Track(footerLeft.ChildAdded:Connect(function()
				task.defer(sync_sidebar)
			end))
		end
		Track(title:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			sync_sidebar()
		end))
		sync_sidebar()

		const pill = New("Frame", {
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundColor3 = Theme.FieldHover,
			BorderSizePixel = 0,
			Visible = false,
			ThemeTag = { BackgroundColor3 = "FieldHover" },
			Parent = pill_clip,
		})
		Corner(pill, 18)
		subpixel_capsule(pill)
		const native = game:GetService("TweenService")
		const slide = TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		local motion, goal

		function window:move_tab_pill(button, animate)
			const height = tabBar.AbsoluteSize.Y
			if height <= 0 then
				return
			end
			const target = UDim2.fromScale(0, (button.AbsolutePosition.Y - tabBar.AbsolutePosition.Y) / height)
			if goal == target then
				return
			end
			goal = target
			if motion then
				motion:Cancel()
				motion = nil
			end
			if animate and pill.Visible and AnimationInfo("Tab").Time > 0 then
				motion = native:Create(pill, slide, { Position = target })
				motion:Play()
			else
				pill.Position = target
			end
			pill.Visible = true
		end

		Track(tabBar:GetPropertyChangedSignal("Size"):Connect(function()
			pill_clip.Size = tabBar.Size
		end))
		Track(tabBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if window.ActiveTab then
				window:move_tab_pill(window.ActiveTab.Button, false)
			end
		end))
		local sidebar_slot = New("Frame", {
			Size = UDim2.fromOffset(30, 24),
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Parent = title,
		})
		toggleSidebar = New("TextButton", {
			Name = "ToggleSidebar",
			Size = UDim2.fromOffset(25, 24),
			BackgroundTransparency = 1,
			BackgroundColor3 = Theme.FieldHover,
			AutoButtonColor = false,
			Text = "",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = sidebar_slot,
			ThemeTag = { BackgroundColor3 = "FieldHover" },
		})

		Corner(toggleSidebar, 12)
		local glyphRatio = 16 / toggleSidebar.Size.Y.Offset
		local glyph = New("Frame", {
			Name = "SidebarIcon",
			Size = UDim2.fromScale(glyphRatio, glyphRatio),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 1),
			BackgroundTransparency = 1,
			Parent = toggleSidebar,
		})
		local sidebarIcons = Library.SidebarIcons
		if not sidebarIcons then
			sidebarIcons = loadstring(game:HttpGet("https://molto.pages.dev/source.lua"))()
			sidebarIcons.SetProvider("heroicons")
			sidebarIcons.PreloadAsync({
				"arrow-left-circle-16-solid",
				"arrow-right-circle-16-solid",
			})
			Library.SidebarIcons = sidebarIcons
		end

		local function sidebarMark(name, direction, shown)
			local mark = New("Frame", {
				Name = name,
				Size = UDim2.fromScale(1, 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Parent = glyph,
			})
			local progress = New("NumberValue", { Value = shown and 1 or 0.65, Parent = mark })
			const paths, key = Library:_GetHeroicon(name)
			const content = paths and get_editable_icon(key, paths, 32, false)
			if content then
				const image = New("ImageLabel", {
					BackgroundTransparency = 1,
					ImageColor3 = Theme.Text,
					ResampleMode = Enum.ResamplerMode.Default,
					Parent = mark,
					ThemeTag = { ImageColor3 = "Text" },
				})
				image.ImageContent = content
				const function paint()
					const origin = mark.AbsolutePosition
					const size = mark.AbsoluteSize * progress.Value
					if size.X <= 0 or size.Y <= 0 then
						return
					end
					place_subpixel(image, origin, origin + mark.AbsoluteSize * 0.5, size, 32)
				end
				Track(progress.Changed:Connect(paint))
				Track(mark:GetPropertyChangedSignal("AbsoluteSize"):Connect(paint))
				Track(watch_subpixel_origin(mark, nil, paint))
				paint()
			else
				local image = New("TextLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = "",
					TextSize = 16,
					TextColor3 = Theme.Text,
					Parent = mark,
					ThemeTag = { TextColor3 = "Text" },
				})
				sidebarIcons.SetIcon(image, name)
				local scale = New("UIScale", { Scale = progress.Value, Parent = mark })
				Track(progress.Changed:Connect(function() scale.Scale = progress.Value end))
			end
			SetGroupTransparency(mark, shown and 0 or 1)
			return mark, progress
		end
		local openMark, openScale = sidebarMark("arrow-right-circle-16-solid", 1, false)
		local closeMark, closeScale = sidebarMark("arrow-left-circle-16-solid", -1, true)
		local function animateSidebarIcon(collapsed, duration)
			local info = {
				Time = duration > 0 and 0.25 or 0,
				ProgressCurve = function(t)
					-- Normalize the exponential and bring its final slope to zero.
					local tail = 1 - t
					return 1 - (2 ^ (-10 * t) - 2 ^ (-10)) * tail / (1 - 2 ^ (-10))
				end,
			}
			Tween(openScale, { Value = collapsed and 1 or 0.65 }, info)
			Tween(closeScale, { Value = collapsed and 0.65 or 1 }, info)
			TweenGroupTransparency(openMark, collapsed and 0 or 1, info)
			TweenGroupTransparency(closeMark, collapsed and 1 or 0, info)
		end
		Track(toggleSidebar.MouseEnter:Connect(function()
			Tween(toggleSidebar, { BackgroundTransparency = 0.25 }, EASE_FAST)
		end))
		Track(toggleSidebar.MouseLeave:Connect(function()
			Tween(toggleSidebar, { BackgroundTransparency = 1 }, EASE_FAST)
		end))
		function window:set_sidebar_collapsed(collapsed: boolean, immediate: boolean?)
			if (self.SidebarCollapsed == true) == collapsed then
				return
			end
			self:CloseFloating(immediate)
			self.SidebarCollapsed = collapsed
			local sidebarWidth = collapsed and COMPACT_TAB_WIDTH or tabWidth
			local left = 14 + sidebarWidth + 14
			const duration = immediate and 0 or AnimationInfo("Tab").Time * 1.5
			local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			Tween(shell, {
				Position = UDim2.fromOffset(left, 58),
				Size = UDim2.new(1, -(14 + left), 1, -(47 + footerHeight + 22)),
			}, info)
			sync_sidebar(info)
			animateSidebarIcon(collapsed, duration)
			for _, tab in self.Tabs do
				tab:SetSidebarCollapsed(collapsed, info)
			end
			for _, child in tabBar:GetChildren() do
				local caption = child:FindFirstChild("SidebarCaption")
				if caption then
					caption.Visible = not collapsed
				end
			end
		end
		Track(toggleSidebar.Activated:Connect(function(input)
			if BindingInputBlocked(input) then
				return
			end
			const collapsed = not window.SidebarCollapsed
			Library:set_sidebar_collapsed(collapsed)
			Library.FileSystem:Write(LayerWorkspacePath("sidebar_collapsed.txt"), tostring(collapsed))
		end))
		window:set_sidebar_collapsed(Library.sidebar_collapsed == true, true)
	end

	Track(blocker.Activated:Connect(function(input)
		local point
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			point = Vector2.new(input.Position.X, input.Position.Y)
		end
		if point then
			for index = #window.FloatStack, 1, -1 do
				local panel = window.FloatStack[index]
				for _, frame in { panel.Frame, panel.HitSurface } do
					local position, size = frame.AbsolutePosition, frame.AbsoluteSize
					if frame.Visible and PointInScrollRect(point, position.X, position.Y, size.X, size.Y) then
						if index < #window.FloatStack then
							window:CloseFloatingFrom(panel.Depth + 1)
						end
						return
					end
				end
			end
		end
		window:CloseFloating()
	end))

	local scaleReconcileTicket = 0
	local function reconcileScaleLayout()
		scaleReconcileTicket = scaleReconcileTicket + 1
		local ticket = scaleReconcileTicket
		task.defer(function()
			RunService.RenderStepped:Wait()
			if ticket ~= scaleReconcileTicket or not main.Parent or not window.Visible or window.Resizing then
				return
			end
			ClampRenderedFrame(main)
			for _, panel in window.FloatStack do
				window:RepositionFloating(panel)
			end
			local menu = Library.PlayerMenuApi
			if menu and menu.Open and menu.AnchorWindow == window and menu.SyncToAnchor then
				menu:SyncToAnchor(true)
			end
		end)
	end

	local function fit()
		local _, vp = GetFrameViewportRect(main)
		if vp.X <= 0 then
			return
		end
		local topLeftInset, bottomRightInset = GetDragSafeInsets()
		local safeWidth = math.max(1, vp.X - topLeftInset.X - bottomRightInset.X - LAYER_DRAG_MARGIN * 2)
		local safeHeight = math.max(1, vp.Y - topLeftInset.Y - bottomRightInset.Y - LAYER_DRAG_MARGIN * 2)
		local desired = math.clamp(window.UserScale or 1, 0.6, 1.4)
		local playerMenu = Library.PlayerMenuApi

		if playerMenu and playerMenu.Open and playerMenu.AnchorWindow == window then
			window:SetPlayerDockVisible(true, playerMenu, desired)
		elseif window.PlayerDockWidthActive then
			window:SetPlayerDockVisible(false, window.PlayerDockPanel)
		end

		local fitWidth = safeWidth / window.Width
		if playerMenu and playerMenu.Open and playerMenu.AnchorWindow == window then
			local dockWidth = tonumber(playerMenu.BaseWidth) or 384
			local gap = tonumber(playerMenu.DockGap) or 10
			fitWidth = math.max(1, safeWidth - gap) / (window.Width + dockWidth)
		end
		local fitHeight = safeHeight / window.Height
		local fitLimit = math.min(fitWidth, fitHeight)
		local s = math.max(0.1, math.min(desired, fitLimit))
		local changed = math.abs(window.BaseScale - s) > 0.0001
		window.BaseScale = s
		if window.Visible then
			SetUIScalePreservePosition(scale, s)
			if changed then
				Library:RefreshStandaloneScales()
				Library:RefreshHotkeys()
			end
			reconcileScaleLayout()
		end
	end
	window.Refit = fit
	Track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()

	Library:EnsureSystemConfigEntries()

	if not Library.ScaleConfigRegistered then
		Library.ScaleConfigRegistered = true
		Library:Register("__layer_ui_scale", {
			Type = "UIScale",
			Get = function()
				return Library.InterfaceUserScale or window.UserScale or 1
			end,
			Set = function(value)
				Library:SetInterfaceUserScale(value)
			end,
		})
	end

	window.DragController = AttachSmoothFrameDrag(main, topBar, function()
		window:CloseFloating()
		RaiseLayerFrame(main)
		BeginCursorDrag()
		local menu = Library.PlayerMenuApi
		if menu and menu.Open and menu.AnchorWindow == window then
			menu.AnchorDragActive = true
			menu.AnchorDragScale = menu.Frame and GetFrameOffsetScale(menu.Frame) or nil
		end
	end, function()
		if toggleSidebar and toggleSidebar.Visible then
			local point = UserInputService:GetMouseLocation()
			local position, size = toggleSidebar.AbsolutePosition, toggleSidebar.AbsoluteSize
			if
				point.X >= position.X
				and point.X < position.X + size.X
				and point.Y >= position.Y
				and point.Y < position.Y + size.Y
			then
				return false
			end
		end
		return not window.Resizing
	end, function()
		local menu = Library.PlayerMenuApi
		if menu and menu.Open and menu.AnchorWindow == window then
			menu.AnchorDragActive = false
			menu.AnchorDragScale = nil
			menu:SyncToAnchor(true)
		end
	end, function()
		local menu = Library.PlayerMenuApi
		if menu and menu.Open and menu.AnchorWindow == window then
			menu:SyncToAnchor(true)
		end
	end)

	local grip = New("TextButton", {
		Size = UDim2.fromOffset(22, 22),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -7, 1, -7),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = true,
		ZIndex = 130,
		Parent = surface,
	})
	if tabStyle == "pill" then
		window:build_pill_tabs(shell, grip)
	end
	local gripIcon = AttachIcon(grip, "rbxassetid://109706400748630", Theme.TextDim, 16, "open-in-full")
	gripIcon.Size = UDim2.fromOffset(18, 18)
	gripIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	gripIcon.Position = UDim2.fromScale(0.5, 0.5)
	gripIcon.ZIndex = grip.ZIndex + 1
	Library:Tag(gripIcon, { ImageColor3 = window.TabStyle == "pill" and "Text" or "TextDim" })
	local gripHovered = false
	local function paint_grip()
		const idle = window.TabStyle == "pill" and "Text" or "TextDim"
		TweenTheme(gripIcon, "ImageColor3", (gripHovered or window.Resizing) and "Highlight" or idle, EASE_FAST)
	end
	paint_grip()
	Track(grip.MouseEnter:Connect(function()
		gripHovered = true
		paint_grip()
	end))
	Track(grip.MouseLeave:Connect(function()
		gripHovered = false
		paint_grip()
	end))

	local function resizePosition(position, delta)
		local parentSize = main.Parent.AbsoluteSize
		local offsetScale = GetFrameOffsetScale(main)
		local offsets = ScreenPixelsToOffsets(main, delta, offsetScale)
		local x, y = math.round(offsets.X), math.round(offsets.Y)
		-- Keep the whole offset for layout and carry the fractional remainder in scale.
		return UDim2.new(
			position.X.Scale + (parentSize.X > 0 and (offsets.X - x) * offsetScale / parentSize.X or 0),
			position.X.Offset + x,
			position.Y.Scale + (parentSize.Y > 0 and (offsets.Y - y) * offsetScale / parentSize.Y or 0),
			position.Y.Offset + y
		)
	end

	local resizeMove, resizeEnd, resize_blur, restoreResizeAnchor
	local function cancelResize()
		if not window.Resizing then
			return
		end
		window.Resizing = false
		if restoreResizeAnchor then
			restoreResizeAnchor()
			restoreResizeAnchor = nil
		end
		if resizeMove then
			resizeMove:Disconnect()
			resizeMove = nil
		end
		if resizeEnd then
			resizeEnd:Disconnect()
			resizeEnd = nil
		end
		if resize_blur then
			resize_blur:Disconnect()
			resize_blur = nil
		end
		paint_grip()
	end
	Library:OnUnload(cancelResize)
	window.CancelResize = cancelResize

	Track(grip.InputBegan:Connect(function(input)
		if window.Resizing or not IsInteractive(grip) then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end

		if window.DragController then
			window.DragController:Cancel()
		end
		cancelResize()
		window.Resizing = true
		paint_grip()
		window:CloseFloating()
		local origin = ScreenVector2(input.Position)
		local startW, startH = window.Width, window.Height
		local resizeScale = GetFrameRenderScale(main)
		local anchor = main.AnchorPoint
		local startPosition = main.Position
		local fixedTopLeftScreen = main.AbsolutePosition
		local isTouch = input.UserInputType == Enum.UserInputType.Touch
		local renderSize = GetRenderedOffsetSize(main, resizeScale)
		local startAnchorShift = Vector2.new(renderSize.X * anchor.X, renderSize.Y * anchor.Y)

		resizeMove = UserInputService.InputChanged:Connect(function(move)
			if not window.Resizing then
				return
			end
			if isTouch and move ~= input then
				return
			end
			if not isTouch and move.UserInputType ~= Enum.UserInputType.MouseMovement then
				return
			end

			local delta = ScreenVector2(move.Position) - origin
			if not restoreResizeAnchor and delta.Magnitude < 2 then
				return
			end
			local vpOrigin, vp = GetFrameViewportRect(main)
			local safeRight = vpOrigin.X + vp.X - LAYER_DRAG_MARGIN
			local safeBottom = vpOrigin.Y + vp.Y - LAYER_DRAG_MARGIN
			local playerMenu = Library.PlayerMenuApi
			local dockWidth = 0
			if playerMenu and playerMenu.Open and playerMenu.AnchorWindow == window then
				local panelWidth = playerMenu.Frame and GetRenderedOffsetSize(playerMenu.Frame).X or 0
				dockWidth = (tonumber(playerMenu.DockGap) or 10) + panelWidth
			end
			local availableW = math.max(1, safeRight - fixedTopLeftScreen.X - dockWidth)
			local availableH = math.max(1, safeBottom - fixedTopLeftScreen.Y)
			local maxW = math.max(window.MinWidth, math.floor(availableW / resizeScale))
			local maxH = math.max(window.MinHeight, math.floor(availableH / resizeScale))
			-- Dragging stops while the tabs still fit beside the tools. Only a small screen pushes them to their own row.
			const min_w = math.min(math.max(window.MinWidth, window.tab_fit_width or 0), maxW)
			local w = math.clamp(math.round(startW + delta.X / resizeScale), min_w, maxW)
			local h = math.clamp(math.round(startH + delta.Y / resizeScale), window.MinHeight, maxH)
			if w == window.Width and h == window.Height then
				return
			end

			window.Width = w
			window.Height = h

			if window.PlayerDockWidthActive then
				window.PlayerDockRestoreWidth = w
			end
			if not restoreResizeAnchor then
				-- Pin the top-left while dragging. Restore the original anchor without rounding the move.
				main.AnchorPoint = Vector2.zero
				main.Position = resizePosition(startPosition, -startAnchorShift)
				restoreResizeAnchor = function()
					if not main.Parent then
						return
					end
					local finalScale = GetFrameRenderScale(main)
					local finalAnchorShift = Vector2.new(window.Width * anchor.X, window.Height * anchor.Y) * finalScale
					main.AnchorPoint = anchor
					main.Position = resizePosition(startPosition, finalAnchorShift - startAnchorShift)
				end
			end
			main.Size = UDim2.fromOffset(w, h)
		end)

		resize_blur = UserInputService.WindowFocusReleased:Connect(cancelResize)
		resizeEnd = UserInputService.InputEnded:Connect(function(ended)
			if isTouch and ended ~= input then
				return
			end
			if not isTouch and ended.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			cancelResize()
		end)
	end))

	if opts.MobileButton == true or (opts.MobileButton ~= false and UserInputService.TouchEnabled) then
		Library:CreateMobileButton(opts.MobileButtonOptions)
	end

	window.PlayersDisabled = opts.PlayerMenu == false
	window.PlayerMenuOptions = type(opts.PlayerMenu) == "table" and opts.PlayerMenu or opts.PlayerMenuOptions
	if not window.PlayersDisabled and window.FooterLeft then
		window.PlayerMenuButton = window:IconAction("users", function()
			Library:TogglePlayers(window)
		end, -50)
	end

	if opts.ServerBrowser ~= false and window.FooterLeft then
		local serverBrowserOptions = type(opts.ServerBrowser) == "table" and opts.ServerBrowser
			or opts.ServerBrowserOptions
		window.ServerBrowserButton = window:IconAction("hard-drives", function()
			for _, modal in window.Modals or {} do
				if modal.Open and modal.SetOpen then
					modal:SetOpen(false)
				end
			end

			local resolved = {}
			if type(serverBrowserOptions) == "table" then
				for key, value in serverBrowserOptions do
					resolved[key] = value
				end
			end

			resolved.AnchorWindow = window
			local browser = Library:ServerBrowser(resolved)
			if browser.SetAnchorWindow then
				browser:SetAnchorWindow(window)
			end
			browser:Toggle()
		end, -49)
	end

	table.insert(Library.Windows, window)
	Track(scale:GetPropertyChangedSignal("Scale"):Connect(function()
		Library:RefreshStandaloneScales()
		if window.Visible then
			reconcileScaleLayout()
		end
	end))
	Library:RefreshStandaloneScales()
	window:SetVisible(Library.Open and opts.Visible ~= false)
	return window
end

Library.MiniNotificationsEnabled = true
Library.MiniNotificationLimit = nil
Library.MiniNotificationSoundId = "rbxassetid://89087762338808"
Library.MiniNotificationSoundVolume = 1
Library.DamageNumbersEnabled = true
Library.DamageNumberStackingEnabled = true
Library.DamageNumberStackWindow = 0.48
Library.DamageNumberLimit = 64
Library.DamageNumberRenderer = "auto"
Library.DamageNumberDrawingFont = 2
Library.DamageNumberDrawRate = 60
Library.DamageDrawingPoolLimit = 24

Library.FeedbackQueue = {}
Library.FeedbackIntervals = { mini = 0.04, damage = 0.025 }
Library.FeedbackNextEmission = {}
function Library:_QueueTransientFeedback(callback, creation, sequenceKey)
	if self.Destroyed then
		return false
	end

	if creation and #self.FeedbackQueue >= 256 then
		return false
	end
	table.insert(self.FeedbackQueue, {
		Callback = callback,
		Kind = type(creation) == "string" and creation or nil,
		Sequence = creation == "mini" and ("mini:" .. tostring(sequenceKey or "")) or creation,
	})
	if not self.FeedbackQueueConnection then
		self.FeedbackQueueConnection = Track(RunService.Heartbeat:Connect(function()
			self:_StepTransientFeedback()
		end))
	end
	return true
end

function Library:_StepTransientFeedback()
	if self.Destroyed then
		self.FeedbackQueue = {}
		return
	end
	if #self.FeedbackQueue == 0 and FirstTableKey(self.FeedbackNextEmission) == nil then
		if not self.FeedbackWorkerBusy then
			self.FeedbackQueueConnection:Disconnect()
			self.FeedbackQueueConnection = nil
		end
		return
	end
	local clock = os.clock()
	for key, deadline in Library.FeedbackNextEmission do
		if clock >= deadline then
			Library.FeedbackNextEmission[key] = nil
		end
	end
	if Library.FeedbackWorkerBusy or #Library.FeedbackQueue == 0 then
		return
	end
	Library.FeedbackWorkerBusy = true
	local available = #Library.FeedbackQueue
	local deadline = os.clock() + 0.002
	local index, inspected, processed = 1, 0, 0
	while inspected < available and processed < 32 do
		if Library.Destroyed or index > #Library.FeedbackQueue then
			break
		end
		local request = Library.FeedbackQueue[index]
		local now = os.clock()
		local interval = request.Kind and Library.FeedbackIntervals[request.Kind]
		local due = not interval or now >= (Library.FeedbackNextEmission[request.Sequence] or 0)
		inspected = inspected + 1
		if due then
			table.remove(Library.FeedbackQueue, index)
			if interval then
				Library.FeedbackNextEmission[request.Sequence] = now + interval
			end
			processed = processed + 1
			local ok, err = xpcall(request.Callback, function(message)
				return debug.traceback(tostring(message), 2)
			end)
			if not ok then
				warn("UI | Feedback worker failed:\n" .. tostring(err))
			end
		else
			index = index + 1
		end
		if os.clock() >= deadline then
			break
		end
	end
	Library.FeedbackWorkerBusy = false
end

-- Keep the remaining API registration in its own Luau register scope.
return (function()
local function FeedbackDuration(value, fallback)
	value = tonumber(value)
	if not value or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.clamp(value, 0.1, 30)
end

function Library:_ScheduleMiniNotificationExpiry(entry)
	entry.ExpiryTicket = (entry.ExpiryTicket or 0) + 1
	if entry.ExpiryTask then
		return
	end
	local function expire()
		entry.ExpiryTask = nil
		if self.Destroyed or entry.Dead then
			return
		end
		local remaining = entry.Expires - os.clock()
		if remaining > 0 then
			entry.ExpiryTask = task.delay(remaining, expire)
		else
			entry:Dismiss()
		end
	end
	entry.ExpiryTask = task.delay(math.max(0, entry.Expires - os.clock()), expire)
end

local mini_padding_x, mini_padding_y, mini_gap = 18, 9, 6
local mini_holder_size = 340
local mini_radius = (Theme.TextSize + 4) / 2 + mini_padding_y

function Library:_ReflowMiniNotifications()
	local offset = 0
	for _, entry in self.MiniNotifications or {} do
		if not entry.Dead then
			entry.Y.Target = offset
			offset += entry.Height.Target + mini_gap
		end
	end
end

-- A changed target keeps the current speed, so quick changes never restart the motion.
const function step_mini_spring(spring, damping, stiffness, dt)
	if spring.Value == spring.Target then
		return
	end
	if Library.Animations.Enabled == false then
		spring.Value, spring.Speed = spring.Target, 0
		return
	end
	const drag = 2 * damping * math.sqrt(stiffness)
	const steps = math.ceil(dt * 240)
	const step = dt / steps
	for _ = 1, steps do
		spring.Speed += ((spring.Target - spring.Value) * stiffness - spring.Speed * drag) * step
		spring.Value += spring.Speed * step
	end
	if math.abs(spring.Target - spring.Value) < 0.05 and math.abs(spring.Speed) < 1 then
		spring.Value, spring.Speed = spring.Target, 0
	end
end

function Library:_StepMiniNotificationStack(deltaTime)
	const dt = math.clamp(tonumber(deltaTime) or 1 / 60, 0.001, 0.1)
	const origin, bounds = self.MiniNotificationHolder.AbsolutePosition, self.MiniNotificationHolder.AbsoluteSize
	const scale = bounds.X / mini_holder_size
	if scale <= 0 then
		return
	end
	const center = math.round(origin.X + bounds.X / 2)
	for _, entry in self.MiniNotifications or {} do
		if not entry.Dead then
			step_mini_spring(entry.Width, 0.78, 380, dt)
			step_mini_spring(entry.Height, 1, 380, dt)
			step_mini_spring(entry.Shift, 1, 700, dt)
			step_mini_spring(entry.Y, 1, 700, dt)
			-- Text only draws on whole pixels. Keeping the pill on them too, with an even width, stops the text from shaking inside it.
			const width = 2 * math.round(math.max(entry.Width.Value, entry.Height.Value) * scale / 2)
			const height = math.round(entry.Height.Value * scale)
			const top = math.round(origin.Y + entry.Y.Value * scale)
			const size = UDim2.fromScale(width / bounds.X, height / bounds.Y)
			const position = UDim2.fromScale((center - origin.X) / bounds.X, (top - origin.Y) / bounds.Y)
			const left = -math.round(entry.Shift.Value)
			if entry.Left ~= left or entry.TextWidth ~= entry.Text.Size.X.Offset then
				entry.Left, entry.TextWidth = left, entry.Text.Size.X.Offset
				entry.Text.Position = UDim2.new(0.5, left, 0, 0)
				entry.CountText.Position = UDim2.new(0.5, left + entry.TextWidth + 10, 0, 0)
			end
			if entry.Frame.Size ~= size then
				entry.Frame.Size = size
			end
			if entry.Frame.Position ~= position then
				entry.Frame.Position = position
			end
		end
	end
end

function Library:_ClearTransientFeedback()
	self.FeedbackClearing = true
	self.FeedbackQueue = {}
	self.FeedbackNextEmission = {}
	if self.FeedbackConnection then
		self.FeedbackConnection:Disconnect()
		self.FeedbackConnection = nil
	end
	for _, entries in { self.MiniNotifications or {}, self.DamageNumbers or {} } do
		for _, entry in entries do
			entry.Dead = true
			if entry.ExpiryTask and task.cancel then
				pcall(task.cancel, entry.ExpiryTask)
			end
			entry.ExpiryTask = nil
			if entry.Motion then
				entry.Motion:Cancel()
			end
			self:_DestroyDamageNumberVisual(entry)
		end
	end
	self.MiniNotifications = {}
	self.DamageNumbers = {}
	for _, pooled in self.DamageDrawingPool or {} do
		self:_RemoveDamageDrawing(pooled.Object)
	end
	self.DamageDrawingPool = {}
	self.FeedbackClearing = false
	if self.FeedbackGui then
		self.FeedbackGui:Destroy()
	end
	self.FeedbackGui = nil
	self.MiniNotificationHolder = nil
	for sound in self.MiniNotificationSounds or {} do
		sound:Destroy()
	end
	self.MiniNotificationSounds = {}
	self.MiniNotificationSoundPool = {}
	self.MiniNotificationSoundIndex = 0
	self.MiniNotificationLastSoundAt = nil
	self.MiniNotificationSoundPressure = nil
end

function Library:_PlayMiniNotificationSound()
	self.MiniNotificationSoundPool = self.MiniNotificationSoundPool or {}
	self.MiniNotificationSounds = self.MiniNotificationSounds or {}
	local now = os.clock()
	local gap = self.MiniNotificationLastSoundAt and now - self.MiniNotificationLastSoundAt or math.huge
	local pressure = 1
	if gap < 0.75 then
		pressure += (self.MiniNotificationSoundPressure or 0) * math.exp(-gap / 0.45)
	end
	self.MiniNotificationLastSoundAt = now
	self.MiniNotificationSoundPressure = pressure

	local baseVolume = math.clamp(tonumber(self.MiniNotificationSoundVolume) or 1, 0, 1)
	local volume = baseVolume * math.max(0.25, 1 / math.sqrt(pressure))
	for _, activeSound in self.MiniNotificationSoundPool do
		if activeSound.IsPlaying and activeSound.Volume > volume then
			activeSound.Volume = volume
		end
	end

	local index = (self.MiniNotificationSoundIndex or 0) % 4 + 1
	self.MiniNotificationSoundIndex = index
	local sound = self.MiniNotificationSoundPool[index]
	if not sound then
		sound = New("Sound", {
			SoundId = self.MiniNotificationSoundId,
			Volume = 0,
			Parent = SoundService,
		})
		self.MiniNotificationSoundPool[index] = sound
		self.MiniNotificationSounds[sound] = true
	end
	sound:Stop()
	sound.SoundId = self.MiniNotificationSoundId
	sound.Volume = volume
	sound.TimePosition = 0
	sound:Play()
end

local function DamageNumberElapsed(entry, now)
	if not entry.StackSlowStarted then
		return now - entry.Started
	end
	local time = now - entry.StackSlowStarted
	return entry.StackSlowElapsed + time - 0.42 * (1 - math.exp(-time / 0.56))
end

local function SlowStackedDamageNumber(entry, now)
	entry.StackSlowElapsed = DamageNumberElapsed(entry, now)
	entry.StackSlowStarted = now
end

function Library:_EnsureTransientFeedback()
	if self.Destroyed then
		return false
	end
	if not self.FeedbackGui then
		local gui = New("ScreenGui", {
			Name = RandomName(),
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			AutoLocalize = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = MAX_DISPLAY_ORDER,
		})
		ParentGui(gui)
		self.FeedbackGui = gui
		self.MiniNotifications = {}
		self.DamageNumbers = {}
		local holder = New("Frame", {
			Size = UDim2.fromOffset(mini_holder_size, mini_holder_size),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.66),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		self.MiniNotificationHolder = holder
		self:RegisterStandaloneScale(New("UIScale", { Scale = 1, Parent = holder }), 1, false, function()
			for _, entry in self.MiniNotifications or {} do
				if not entry.Dead then
					self:_LayoutMiniNotification(entry)
				end
			end
		end)
	end
	if not self.FeedbackConnection then
		self.FeedbackConnection = Track(RunService.RenderStepped:Connect(function(deltaTime)
			local now = os.clock()
			for i = #self.MiniNotifications, 1, -1 do
				local entry = self.MiniNotifications[i]
				if not entry.Dead and not entry.Closing and now >= entry.Expires then
					entry:Dismiss()
				end
				if entry.Dead or (entry.Closing and now >= entry.RemoveAt) then
					entry:Destroy()
					table.remove(self.MiniNotifications, i)
				end
			end
			if #self.MiniNotifications > 0 then
				self:_StepMiniNotificationStack(deltaTime)
			end
			if #self.DamageNumbers == 0 and #self.MiniNotifications > 0 then
				return
			end
			local camera = workspace.CurrentCamera
			local viewport = camera and camera.ViewportSize
			local scale = self:GetInterfaceScale()
			for i = #self.DamageNumbers, 1, -1 do
				local entry = self.DamageNumbers[i]
				local elapsed = DamageNumberElapsed(entry, now)
				local age = math.min(elapsed / entry.Duration, 1)
				local knockout_elapsed = entry.KnockoutAt and now - entry.KnockoutAt
				local expired = if knockout_elapsed then knockout_elapsed >= 0.55 else age >= 1
				if entry.Dead or expired then
					entry:Destroy()
					table.remove(self.DamageNumbers, i)
				elseif camera then
					local x, y, visible
					local flightProgress = 0
					local distanceScale = 1
					local spreadScale = 1
					if entry.WorldPosition then
						local position = entry.WorldPosition
						flightProgress = age
						local distance = (camera.CFrame.Position - position).Magnitude
						spreadScale = math.clamp(35 / math.max(distance, 35), 0.1, 1)
						local t = math.clamp((distance - 15) / 105, 0, 1)
						distanceScale = 0.8 - 0.28 * t * t * (3 - 2 * t)
						local point, onScreen = camera:WorldToViewportPoint(position)
						x, y, visible = point.X, point.Y, onScreen and point.Z > 0
					elseif typeof(entry.Position) == "UDim2" then
						x = viewport.X * entry.Position.X.Scale + entry.Position.X.Offset
						y = viewport.Y * entry.Position.Y.Scale + entry.Position.Y.Offset
						visible = true
					else
						x, y, visible = entry.Position.X, entry.Position.Y, true
					end
					local pop
					if elapsed < 0.075 then
						local t = elapsed / 0.075
						pop = 0.55 + 0.77 * (1 - (1 - t) ^ 2)
					else
						local t = math.clamp((elapsed - 0.075) / 0.125, 0, 1)
						pop = 1 + 0.32 * (1 - t) ^ 2
					end
					if entry.MergePulseAt then
						local pulse = math.clamp(1 - (now - entry.MergePulseAt) / 0.14, 0, 1)
						pop = math.max(pop, 1 + 0.22 * pulse * pulse)
					end
					local textSize = entry.Size * scale * pop * distanceScale
					local fall = age * age
					local spring = entry.Tilt * math.exp(-elapsed * 8) * math.cos(elapsed * 22)
					local rotation = spring + entry.Tilt * 0.32 * fall
					local screenX, screenY, fade
					if entry.WorldPosition then
						local path = self:_DamageNumberFlightOffset(entry, flightProgress)
						local travelScale = math.sqrt(spreadScale)
						screenX = x + ((entry.OffsetX or 0) * 0.12 * spreadScale + path.X * travelScale) * scale
						screenY = y
							+ (
									(entry.OffsetY or 0) * 0.2 * spreadScale
									+ path.Y * travelScale
									- entry.BurstStep * 18 * distanceScale
								)
								* scale
						fade = math.clamp((flightProgress - 0.55) / 0.4, 0, 1)
					else
						screenX = x + ((entry.OffsetX or 0) + entry.Drift * age + (entry.FallDrift or 0) * fall) * scale
						local flightY = entry.Rise * (6.25 * fall - 5 * age)
						screenY = y + ((entry.OffsetY or 0) + flightY) * scale
						fade = math.clamp((age - 0.5) / 0.5, 0, 1)
					end
					if knockout_elapsed then
						fade = math.clamp((knockout_elapsed - 0.25) / 0.30, 0, 1)
					end
					local alpha = fade * fade * (3 - 2 * fade)
					self:_RenderDamageNumber(entry, screenX, screenY, textSize, rotation, alpha, visible)
				else
					self:_RenderDamageNumber(entry, 0, 0, 1, 0, 1, false)
				end
			end
			if #self.MiniNotifications == 0 and #self.DamageNumbers == 0 then
				self.FeedbackConnection:Disconnect()
				self.FeedbackConnection = nil
			end
		end))
	end
	return true
end

function Library:MiniNotify(opts, duration)
	if self.MiniNotificationsEnabled == false or self.Destroyed then
		return nil
	end
	if type(opts) == "table" then
		local copy = {}
		for key, value in opts do
			copy[key] = value
		end
		opts = copy
	end
	local notification
	local cancelled = false
	local handle = {}
	function handle:Destroy()
		if cancelled then
			return
		end
		cancelled = true
		if notification then
			Library:_QueueTransientFeedback(function()
				notification:Destroy()
			end)
		end
	end
	function handle:Dismiss()
		if notification then
			Library:_QueueTransientFeedback(function()
				if not cancelled then
					notification:Dismiss()
				end
			end)
		else
			cancelled = true
		end
	end
	setmetatable(handle, {
		__index = function(_, key)
			if key == "Dead" then
				return cancelled or (notification and notification.Dead) or false
			end
			return notification and notification[key] or nil
		end,
	})

	local sequenceKey = type(opts) == "table" and tostring(opts.Text or opts.Content or "") or tostring(opts or "")

	local queued = self:_QueueTransientFeedback(function()
		if cancelled or self.Destroyed then
			return
		end
		local ok, result = xpcall(function()
			return self:_CreateMiniNotification(opts, duration)
		end, function(err)
			return debug.traceback(tostring(err), 2)
		end)
		if not ok then
			cancelled = true
			warn("UI | MiniNotify failed:\n" .. tostring(result))
			return
		end
		notification = result
		if not notification then
			cancelled = true
		elseif cancelled or self.Destroyed then
			notification:Destroy()
		end
	end, "mini", sequenceKey)
	if not queued then
		cancelled = true
	end
	return handle
end

function Library:_LayoutMiniNotification(entry)
	entry.LayoutTicket = (entry.LayoutTicket or 0) + 1
	const ticket = entry.LayoutTicket
	task.spawn(function()
		const text, count = entry.Text, entry.CountText
		const scale = math.max(self:GetInterfaceScale(), 0.05)
		const max_width = math.max(40, math.min(320, GetDragViewportSize().X / scale - 48))
		local count_space = 0
		if entry.Count > 1 then
			-- Zeros keep the width steady while the number changes.
			const digits = string.rep("0", #tostring(entry.Count))
			count_space = math.ceil(MeasureRenderedTextWidth(count, "x" .. digits)) + 2 + 10
		end
		local width = math.ceil(MeasureRenderedTextWidth(text, entry.Message)) + 2
		local height = text.TextSize + 4
		const room = max_width - count_space
		const wrapped = width > room
		if wrapped then
			const params = New("GetTextBoundsParams", {
				Text = entry.Message,
				Font = text.FontFace,
				Size = text.TextSize,
				Width = room,
			})
			const ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			params:Destroy()
			width = room
			height = ok and math.ceil(bounds.Y) + 2 or height * math.ceil(#entry.Message / 40)
		end
		if entry.Dead or self.Destroyed or ticket ~= entry.LayoutTicket then
			return
		end

		text.TextWrapped = wrapped
		text.Size = UDim2.new(0, width, 1, 0)
		count.Size = UDim2.new(0, count_space, 1, 0)
		entry.Width.Target = width + count_space + mini_padding_x * 2
		entry.Height.Target = height + mini_padding_y * 2
		entry.Shift.Target = (width + count_space) / 2
		self:_ReflowMiniNotifications()
		if not entry.LayoutReady then
			entry.LayoutReady = true
			entry.Height.Value = entry.Height.Target
			entry.Shift.Value = entry.Shift.Target
			Tween(text, { TextTransparency = 0 }, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
			entry.Pulse()
		end
	end)
end

function Library:_CreateMiniNotification(opts, duration)
	if self.MiniNotificationsEnabled == false or self.Destroyed then
		return nil
	end
	if type(opts) ~= "table" then
		opts = { Text = tostring(opts or ""), Duration = duration }
	end
	local message = tostring(opts.Text or opts.Content or "")
	if message == "" or not self:_EnsureTransientFeedback() then
		return nil
	end
	for index, existing in self.MiniNotifications do
		if not existing.Dead and existing.Message == message and existing.Color == opts.Color then
			existing.Count += 1
			existing.CountText.Text = "x" .. existing.Count
			existing.Expires = os.clock() + FeedbackDuration(opts.Duration, 2)
			existing.Closing = false
			existing.RemoveAt = nil
			existing.Show(true)
			if existing.Count == 2 then
				Tween(existing.CountText, { TextTransparency = 0 }, TweenInfo.new(0.22))
			end
			existing.Pulse()
			self:_LayoutMiniNotification(existing)
			self:_ScheduleMiniNotificationExpiry(existing)
			if opts.Sound ~= false then
				self:_PlayMiniNotificationSound()
			end
			return existing
		end
	end
	const height = mini_radius * 2
	const card = New("CanvasGroup", {
		GroupTransparency = 1,
		Size = UDim2.fromOffset(height, height),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -height),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = self.MiniNotificationHolder,
	})
	Corner(card, mini_radius)
	const function mini_label(value)
		const label = Label(card, value, Theme.TextBright, Theme.TextSize, Theme.Font)
		label.RichText = false
		label.TextTransparency = 1
		label.ZIndex = 2
		return label
	end
	const text = mini_label(message)
	const count_text = mini_label("")

	const function paint()
		local surface = self:floating_color()
		if opts.Color then
			surface = surface:Lerp(opts.Color, 0.14)
		end
		card.BackgroundColor3 = surface
		text.TextColor3 = self:ReadableThemeColor(opts.Color or Theme.TextBright, surface, 4.5)
		count_text.TextColor3 = self:ReadableThemeColor(opts.Color or Theme.TextDim, surface, 4.5)
	end
	for _, label in { text, count_text } do
		self:Tag(label, { TextColor3 = false })
	end
	self:Tag(card, { BackgroundColor3 = false })
	self:OnRepaint(paint, card)
	paint()

	const library = self
	local entry
	const _, spread = Ripple(card, nil, function()
		return entry.Width.Target
	end)
	entry = {
		Frame = card,
		Text = text,
		CountText = count_text,
		Width = { Value = height, Target = height, Speed = 0 },
		Height = { Value = height, Target = height, Speed = 0 },
		Shift = { Value = 0, Target = 0, Speed = 0 },
		Y = { Value = -height, Target = 0, Speed = 0 },
		Message = message,
		Color = opts.Color,
		Count = 1,
		Expires = os.clock() + FeedbackDuration(opts.Duration, 2),
	}
	function entry.Pulse()
		const size = card.AbsoluteSize
		spread(size.X * 0.5, size.Y * 0.5, opts.Color, UDim2.fromScale(0.5, 0.5))
	end
	function entry.Show(visible, on_complete)
		const animated = library.Animations.Enabled ~= false
		TweenGroupTransparency(
			card,
			visible and 0 or 1,
			TweenInfo.new(animated and 0.2 or 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			on_complete
		)
	end
	function entry:Destroy()
		if self.Dead then
			return
		end
		self.Dead = true
		if self.ExpiryTask and task.cancel then
			pcall(task.cancel, self.ExpiryTask)
		end
		self.ExpiryTask = nil
		CancelNativeGroupTween(self.Frame)
		self.Frame:Destroy()
		library:_ReflowMiniNotifications()
	end
	function entry:Dismiss()
		if self.Dead or self.Closing then
			return
		end
		self.Closing = true
		self.RemoveAt = os.clock() + 0.4
		self.Width.Target -= mini_padding_x
		local ticket = self.ExpiryTicket

		task.delay(0.4, function()
			if not self.Dead and self.Closing and self.ExpiryTicket == ticket then
				self:Destroy()
			end
		end)
		self.Show(false, function()
			if self.Closing then
				self:Destroy()
			end
		end)
	end
	local limit = tonumber(self.MiniNotificationLimit)
	if limit and limit >= 1 and limit < math.huge then
		while #self.MiniNotifications >= math.floor(limit) do
			table.remove(self.MiniNotifications):Destroy()
		end
	end

	table.insert(self.MiniNotifications, 1, entry)
	self:_LayoutMiniNotification(entry)
	self:_ScheduleMiniNotificationExpiry(entry)
	entry.Show(true)
	if opts.Sound ~= false then
		self:_PlayMiniNotificationSound()
	end
	return entry
end

function Library:DamageNumber(amount, position, opts)
	if self.DamageNumbersEnabled == false or self.Destroyed then
		return nil
	end
	if type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge then
		return nil
	end
	if type(opts) == "table" then
		local copy = {}
		for key, value in opts do
			copy[key] = value
		end
		opts = copy
	end
	local number
	local cancelled = false
	local handle = {}
	function handle:Destroy()
		if cancelled then
			return
		end
		cancelled = true
		if number then
			Library:_QueueTransientFeedback(function()
				number:Destroy()
			end)
		end
	end
	handle.Dismiss = handle.Destroy
	setmetatable(handle, {
		__index = function(_, key)
			if key == "Dead" then
				return cancelled or (number and number.Dead) or false
			end
			return number and number[key] or nil
		end,
	})

	local queued = self:_QueueTransientFeedback(function()
		if cancelled or self.Destroyed then
			return
		end
		local ok, result = xpcall(function()
			return self:_CreateDamageNumber(amount, position, opts)
		end, function(err)
			return debug.traceback(tostring(err), 2)
		end)
		if not ok then
			cancelled = true
			warn("UI | DamageNumber failed:\n" .. tostring(result))
			return
		end
		number = result
		if not number then
			cancelled = true
		elseif cancelled or self.Destroyed then
			number:Destroy()
		end
	end, "damage")
	if not queued then
		cancelled = true
	end
	return handle
end

function Library:_PrepareDamageNumberFlight(entry, opts)
	if not entry.WorldPosition then
		return
	end
	local side = math.random(0, 1) == 0 and -1 or 1
	local reach = math.random(75, 125) / 100
	local height = math.random(85, 115) / 100
	entry.Tilt = side * math.abs(entry.Tilt)
	entry.FlightControlOne = Vector2.new(side * math.random(24, 36) * reach, -math.random(95, 115) * height)
	entry.FlightControlTwo = Vector2.new(side * math.random(86, 104) * reach, -math.random(90, 115) * height)
	entry.FlightEnd = Vector2.new(side * math.random(100, 120) * reach, math.random(80, 110) * height)
	if opts.Duration == nil then
		entry.Duration = math.random(65, 105) / 100
	end
end

function Library:_DamageNumberFlightOffset(entry, progress)
	local t = math.clamp(progress, 0, 1)
	local inv = 1 - t
	local first, second, last = entry.FlightControlOne, entry.FlightControlTwo, entry.FlightEnd
	return first * (3 * inv * inv * t) + second * (3 * inv * t * t) + last * (t * t * t)
end

function Library:_RemoveDamageDrawing(object)
	pcall(function()
		object.Visible = false
	end)
	local removed = pcall(function()
		object:Remove()
	end)
	if not removed then
		pcall(function()
			object:Destroy()
		end)
	end
end

function Library:_TryCreateDamageDrawing(text, color, size, opts, customFont, depth)
	if not Drawing or type(Drawing.new) ~= "function" then
		return nil
	end
	local pooled = self.DamageDrawingPool and table.remove(self.DamageDrawingPool)
	local object = pooled and pooled.Object
	local ok = pcall(function()
		object = object or Drawing.new("Text")
		object.Visible = false
		object.Text = text
		object.Size = size
		object.Color = color
		object.Center = true
		object.Outline = not depth
		object.Font = customFont or tonumber(opts.DrawingFont) or self.DamageNumberDrawingFont or 2
		object.Transparency = 1
		object.Position = Vector2.new(0, 0)
	end)
	if not ok then
		if object then
			self:_RemoveDamageDrawing(object)
		end
		return nil
	end
	local zIndex = tonumber(opts.ZIndex) or MAX_DISPLAY_ORDER
	pcall(function()
		object.ZIndex = depth and math.max(-2147483648, zIndex - 1) or zIndex
	end)
	pcall(function()
		object.OutlineColor = Color3.new(0, 0, 0)
	end)
	local canRotate
	if pooled then
		canRotate = pooled.CanRotate
	else
		canRotate = pcall(function()
			object.Rotation = 0
		end)
	end
	return object, canRotate
end

local damage_knockout_entries = setmetatable({}, { __mode = "k" })
local shown_damage_knockouts = setmetatable({}, { __mode = "k" })

local function format_damage_total(entry)
	if entry.PreciseDamageText then
		return string.format("%.12g", entry.TotalDamage)
	end
	return tostring(math.floor(entry.TotalDamage + 0.5))
end

local function set_damage_text(entry, text)
	entry.DisplayText = text
	if entry.KnockoutAt then
		text ..= "  KO"
	end
	for _, visual in { entry, entry.Depth } do
		local object = visual.Drawing or visual.Frame
		object.Text = text
		if visual.DrawingState then
			visual.DrawingState.BoundsSize = nil
		end
	end
end

local function watch_damage_knockout(entry, knockout)
	if not knockout then
		return
	end
	local previous = damage_knockout_entries[knockout]
	if previous and previous.KnockoutConnection then
		previous.KnockoutConnection:Disconnect()
		previous.KnockoutConnection = nil
	end
	damage_knockout_entries[knockout] = entry
	entry.TargetKnockout = knockout

	local function update_knockout()
		if not knockout.Value then
			shown_damage_knockouts[knockout] = nil
			return
		end
		if entry.Dead or damage_knockout_entries[knockout] ~= entry or shown_damage_knockouts[knockout] then
			return
		end
		shown_damage_knockouts[knockout] = true
		local now = os.clock()
		entry.KnockoutAt = now
		entry.MergePulseAt = now
		SlowStackedDamageNumber(entry, now)
		if entry.TotalDamage and entry.MergeTarget ~= nil and Library.DamageNumberStackingEnabled ~= false then
			for _, other in Library.DamageNumbers do
				if
					other ~= entry
					and not other.Dead
					and not other.KnockoutAt
					and other.TotalDamage
					and other.MergeTarget == entry.MergeTarget
					and DamageNumberElapsed(other, now) < other.Duration
				then
					local total = entry.TotalDamage + other.TotalDamage
					if total < math.huge then
						entry.TotalDamage = total
						entry.PreciseDamageText = entry.PreciseDamageText or other.PreciseDamageText
						other:Destroy()
					end
				end
			end
		end
		set_damage_text(entry, entry.TotalDamage and format_damage_total(entry) or entry.DisplayText)
		entry.Color = Theme.Danger
		if entry.Frame then
			entry.Frame.TextColor3 = entry.Color
		end
	end

	entry.KnockoutConnection = knockout:GetPropertyChangedSignal("Value"):Connect(update_knockout)
	update_knockout()
end

function Library:_DestroyDamageNumberVisual(entry)
	if entry.KnockoutConnection then
		entry.KnockoutConnection:Disconnect()
	end
	if entry.TargetKnockout and damage_knockout_entries[entry.TargetKnockout] == entry then
		damage_knockout_entries[entry.TargetKnockout] = nil
	end
	if entry.Depth then
		self:_DestroyDamageNumberVisual(entry.Depth)
		entry.Depth = nil
	end
	if entry.Drawing then
		local object = entry.Drawing
		entry.Drawing = nil
		local hidden = pcall(function()
			object.Visible = false
		end)
		self.DamageDrawingPool = self.DamageDrawingPool or {}
		local limit = math.clamp(tonumber(self.DamageDrawingPoolLimit) or 24, 0, 64)
		if hidden and not self.Destroyed and not self.FeedbackClearing and #self.DamageDrawingPool < limit then
			table.insert(self.DamageDrawingPool, { Object = object, CanRotate = entry.DrawingCanRotate })
		else
			self:_RemoveDamageDrawing(object)
		end
		entry.DrawingState = nil
	elseif entry.Frame then
		entry.Frame:Destroy()
	end
end

local function SetDamageDrawingProperty(object, state, property, value)
	if state[property] ~= value then
		object[property] = value
		state[property] = value
	end
end

function Library:_RenderDamageNumber(entry, x, y, size, rotation, alpha, visible)
	if entry.Depth then
		local depth = math.clamp(size * 0.095, 1, 5)
		self:_RenderDamageNumber(entry.Depth, x + depth * 0.72, y + depth, size, rotation, alpha, visible)
	end
	if entry.Drawing then
		local object = entry.Drawing
		local state = entry.DrawingState
		if not state then
			state = {}
			entry.DrawingState = state
		end
		local show = visible and alpha < 1
		if not show then
			if state.Visible ~= false then
				object.Visible = false
				state.Visible = false
			end
			return
		end
		local now = os.clock()
		if state.Visible and now + 0.00001 < (entry.NextDrawingUpdate or 0) then
			return
		end
		local rate = math.clamp(tonumber(self.DamageNumberDrawRate) or 60, 15, 120)
		local nextUpdate = (entry.NextDrawingUpdate or now) + 1 / rate
		entry.NextDrawingUpdate = nextUpdate > now and nextUpdate or now + 1 / rate
		local pixels = math.max(1, math.floor(size + 0.5))
		SetDamageDrawingProperty(object, state, "Size", pixels)
		SetDamageDrawingProperty(object, state, "Color", entry.Color or Theme.Accent)
		SetDamageDrawingProperty(object, state, "Transparency", 1 - alpha)
		if entry.DrawingCanRotate then
			SetDamageDrawingProperty(object, state, "Rotation", math.floor(rotation * 2 + 0.5) / 2)
		end
		if state.BoundsSize ~= pixels then
			local bounds = object.TextBounds
			state.HalfHeight = (bounds and bounds.Y or pixels) * 0.5
			state.BoundsSize = pixels
		end
		SetDamageDrawingProperty(
			object,
			state,
			"Position",
			Vector2.new(math.floor(x + 0.5), math.floor(y - state.HalfHeight + 0.5))
		)
		SetDamageDrawingProperty(object, state, "Visible", true)
	else
		entry.Frame.Visible = visible
		entry.Frame.TextSize = size
		entry.Frame.Rotation = rotation
		entry.Frame.Position = UDim2.fromOffset(x, y)
		SetVisual(entry.Frame, "TextTransparency", alpha)
		SetVisual(entry.Frame, "TextStrokeTransparency", 0.55 + alpha * 0.45)
	end
end

local function ExtractDimitri(zip)
	local font = ExtractFontArchive(zip, { ["dimitri_.ttf"] = true }, 131072, 65536)["dimitri_.ttf"]
	assert(font and font:sub(1, 4) == "\0\1\0\0", "invalid Dimitri font")
	return font
end

function Library:_GetDimitriDamageFont()
	if self.DimitriDamageFontChecked then
		return self.DimitriDamageFont
	end
	self.DimitriDamageFontChecked = true
	local asset = getcustomasset or getsynasset
	local register = DrawFont and DrawFont.Register
	local canDrawFont = type(register) == "function" and type(readfile) == "function"
	if not (isfile and writefile and (asset or canDrawFont)) then
		return nil
	end

	local ok, face = pcall(function()
		local name = "Dimitri.ttf"
		local file = LayerWorkspacePath(name)
		if not isfile(file) then
			local bytes = ReadLegacyFont(name) or ExtractDimitri(game:HttpGet("https://dl.dafont.com/dl/?f=dimitri"))
			writefile(file, bytes)
		end
		if canDrawFont then
			local registered, drawingFont = pcall(function()
				return register(readfile(file), { PixelSize = 36 })
			end)
			if registered and drawingFont then
				self.DimitriDrawingFont = drawingFont
			else
				warn("layer.app | DrawFont could not register Dimitri: " .. tostring(drawingFont))
			end
		end
		if not asset then
			return nil
		end
		local fontAsset = asset(file)
		assert(type(fontAsset) == "string" and fontAsset ~= "", "could not register Dimitri.ttf")
		local familyFile = LayerWorkspacePath("Layer_Dimitri.font")
		writefile(
			familyFile,
			HttpService:JSONEncode({
				name = "Dimitri",
				faces = {
					{ name = "Regular", weight = 400, style = "Regular", assetId = fontAsset },
				},
			})
		)
		return Font.new(asset(familyFile), Enum.FontWeight.Regular, Enum.FontStyle.Normal)
	end)
	if ok then
		self.DimitriDamageFont = face
	else
		warn("layer.app | failed to load Dimitri for damage numbers: " .. tostring(face))
	end
	return self.DimitriDamageFont
end

task.spawn(function()
	Library:_GetDimitriDamageFont()
end)

function Library:_CreateDamageNumber(amount, position, opts)
	opts = opts or {}
	if self.DamageNumbersEnabled == false or self.Destroyed then
		return nil
	end
	if type(amount) ~= "number" or amount ~= amount or math.abs(amount) == math.huge then
		return nil
	end
	local worldPosition
	if typeof(position) == "Vector3" then
		worldPosition = position
	elseif typeof(position) == "Instance" then
		if position:IsA("BasePart") then
			worldPosition = position.Position
		elseif position:IsA("Model") then
			worldPosition = position:GetPivot().Position
		else
			return nil
		end
	elseif position ~= nil and typeof(position) ~= "Vector2" and typeof(position) ~= "UDim2" then
		return nil
	end
	if worldPosition then
		worldPosition = worldPosition + (opts.WorldOffset or Vector3.new(0, 2, 0))
	end
	if not self:_EnsureTransientFeedback() then
		return nil
	end
	local humanoid = opts.Humanoid
	if typeof(humanoid) ~= "Instance" or not humanoid:IsA("Humanoid") then
		humanoid = nil
	end
	local character = humanoid and humanoid.Parent
	local effects = character and character:FindFirstChild("BodyEffects")
	local knockout = effects and effects:FindFirstChild("K.O")
	if knockout and not knockout:IsA("BoolValue") then
		knockout = nil
	end
	local mergeTarget = opts.MergeKey or humanoid
	if mergeTarget == nil and typeof(position) == "Instance" then
		mergeTarget = position:IsA("BasePart") and (position:FindFirstAncestorOfClass("Model") or position) or position
	end
	local anchorPosition = position or UDim2.fromScale(0.5, 0.45)
	local now = os.clock()
	local numericText = type(opts.Text) == "string" and tonumber(opts.Text) == amount
	local mergeNumeric = self.DamageNumberStackingEnabled ~= false and (opts.Text == nil or numericText)
	if mergeNumeric then
		local stackWindow = math.max(0, tonumber(self.DamageNumberStackWindow) or 0.48)
		for index = #self.DamageNumbers, 1, -1 do
			local other = self.DamageNumbers[index]
			if other.TotalDamage and not other.Dead then
				local age = DamageNumberElapsed(other, now) / other.Duration
				local knocked = knockout and knockout.Value
				local eligible
				if other.KnockoutAt then
					eligible = knocked and now - other.KnockoutAt < 0.55
				elseif knocked then
					eligible = age < 1
				else
					eligible = age <= 0.78 and now - other.LastHit <= stackWindow
				end
				if not eligible then
					continue
				end
				local sameTarget
				if mergeTarget ~= nil or other.MergeTarget ~= nil then
					sameTarget = mergeTarget == other.MergeTarget
				elseif worldPosition and other.WorldPosition then
					sameTarget = (worldPosition - other.WorldPosition).Magnitude <= 6
				else
					sameTarget = not worldPosition and not other.WorldPosition and anchorPosition == other.Position
				end
				local total = other.TotalDamage + math.abs(amount)
				if sameTarget and total < math.huge then
					other.TotalDamage = total
					other.LastHit = now
					other.MergePulseAt = now
					SlowStackedDamageNumber(other, now)
					other.PreciseDamageText = other.PreciseDamageText or numericText
					set_damage_text(other, format_damage_total(other))
					if
						knockout
						and (
							other.TargetKnockout ~= knockout or (
								knockout.Value and not shown_damage_knockouts[knockout]
							)
						)
					then
						watch_damage_knockout(other, knockout)
					end
					return other
				end
			end
		end
	end
	local text = opts.Text or tostring(math.floor(math.abs(amount) + 0.5))
	local size = tonumber(opts.Size) or Theme.TextSize + 22
	local color = opts.Color or (math.random(0, 1) == 0 and Theme.Accent or (Theme.Highlight or Theme.Accent))
	local renderer = opts.Renderer or self.DamageNumberRenderer
	local fontFace = opts.FontFace
	local drawingFont
	if not fontFace and not opts.DrawingFont and type(text) == "string" and text:find("%d") then
		fontFace = self:_GetDimitriDamageFont()
		drawingFont = self.DimitriDrawingFont
	end
	local drawing, canRotate
	if renderer ~= "gui" and (drawingFont or renderer == "drawing" or not fontFace) then
		drawing, canRotate = self:_TryCreateDamageDrawing(text, color, size, opts, drawingFont)
		if drawing and not canRotate and not drawingFont and renderer ~= "drawing" and not opts.DrawingFont then
			self:_DestroyDamageNumberVisual({ Drawing = drawing, DrawingCanRotate = false })
			drawing = nil
		end
	end
	local label
	if not drawing then
		label = Label(self.FeedbackGui, text, color, size, Theme.Font)

		if not self.DamageNumberFontFace then
			local ok, face = pcall(function()
				return Font.new(
					"rbxasset://fonts/families/BuilderExtended.json",
					Enum.FontWeight.ExtraBold,
					Enum.FontStyle.Normal
				)
			end)
			if ok then
				self.DamageNumberFontFace = face
			end
		end
		pcall(function()
			if fontFace then
				label.FontFace = fontFace
			elseif self.DamageNumberFontFace then
				label.FontFace = self.DamageNumberFontFace
			else
				label.Font = Enum.Font.BuilderSansExtraBold
			end
		end)
		label.Visible = false
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.Size = UDim2.fromOffset(0, 0)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.RichText = false
		label.TextStrokeColor3 = Color3.new(0, 0, 0)
		label.TextStrokeTransparency = 0.55
		Library:Tag(label, { TextColor3 = false })
	end
	local limit = math.max(1, math.floor(tonumber(self.DamageNumberLimit) or 64))
	while #self.DamageNumbers >= limit do
		table.remove(self.DamageNumbers, 1):Destroy()
	end
	local used = {}
	local recent
	for _, other in self.DamageNumbers do
		if not other.Dead and DamageNumberElapsed(other, now) < other.Duration then
			local nearby = worldPosition
				and other.WorldPosition
				and (worldPosition - other.WorldPosition).Magnitude < 12
			if
				nearby
				or (
					not worldPosition
					and not other.WorldPosition
					and other.Position == (position or UDim2.fromScale(0.5, 0.45))
				)
			then
				used[other.SpreadSlot or 0] = true
				if not recent or other.Started >= recent.Started then
					recent = other
				end
			end
		end
	end
	local ring = 0
	local free = {}
	repeat
		for column = 0, 2 do
			local candidate = ring * 3 + column
			if not used[candidate] then
				table.insert(free, candidate)
			end
		end
		if #free == 0 then
			ring = ring + 1
		end
	until #free > 0
	local slot = free[math.random(1, #free)]
	local column = slot % 3
	local lane = column == 0 and 0 or math.ceil(column / 2) * (column % 2 == 1 and -1 or 1)
	local spacing = math.max(24, tonumber(opts.Spacing) or 42)
	local heightSign = recent and (recent.OffsetY or -24) < -24 and 1 or -1
	if not recent then
		heightSign = math.random(0, 1) == 0 and -1 or 1
	end
	local burstStep = 0
	if worldPosition and recent and now - recent.Started <= 0.28 then
		burstStep = math.min(recent.BurstStep + 1, 3)
	end
	local entry = {
		Frame = label,
		Drawing = drawing,
		DrawingCanRotate = canRotate,
		Color = color,
		Started = now,
		Duration = FeedbackDuration(opts.Duration, 0.95),
		Position = anchorPosition,
		WorldPosition = worldPosition,
		MergeTarget = mergeTarget,
		TotalDamage = mergeNumeric and math.abs(amount) or nil,
		PreciseDamageText = numericText,
		LastHit = now,
		DisplayText = text,
		Size = size,
		Rise = tonumber(opts.Rise) or 36,
		Drift = tonumber(opts.Drift) or math.random(-4, 4),
		FallDrift = math.random(-18, 18),
		SpreadSlot = slot,
		OffsetX = lane * spacing + math.random(-4, 4),
		OffsetY = -24 + heightSign * math.random(10, 18),
		BurstStep = burstStep,
		Tilt = math.random(21, 29) * (math.random(0, 1) == 0 and -1 or 1),
	}
	local depthColor = color:Lerp(Color3.new(0, 0, 0), 0.60)
	if drawing then
		local depthDrawing, depthCanRotate =
			self:_TryCreateDamageDrawing(text, depthColor, size, opts, drawingFont, true)
		if depthDrawing then
			entry.Depth = { Drawing = depthDrawing, DrawingCanRotate = depthCanRotate, Color = depthColor }
		end
	else
		local depthLabel = label:Clone()
		depthLabel.TextColor3 = depthColor
		depthLabel.TextStrokeColor3 = depthColor
		depthLabel.Parent = label.Parent
		label.ZIndex = depthLabel.ZIndex + 1
		entry.Depth = { Frame = depthLabel }
	end
	self:_PrepareDamageNumberFlight(entry, opts)
	function entry:Destroy()
		if self.Dead then
			return
		end
		self.Dead = true
		Library:_DestroyDamageNumberVisual(self)
	end
	entry.Dismiss = entry.Destroy
	table.insert(self.DamageNumbers, entry)
	watch_damage_knockout(entry, knockout)
	return entry
end

function Library:Notify(opts, text, duration)
	if self.NotificationsEnabled == false then
		return
	end
	if type(opts) == "string" then
		opts = { Title = opts, Text = text, Duration = duration }
	end
	opts = opts or {}
	opts.Text = opts.Text or opts.Content or opts.Description

	local accent = opts.Color or StyleColor(opts.Style, Theme.Accent)
	local iconName = opts.Icon
	if iconName == nil and type(opts.Style) == "string" then
		local key = string.lower(opts.Style)
		if key == "warning" or key == "warn" or key == "yellow" then
			iconName = "warning"
		elseif key == "danger" or key == "error" or key == "red" then
			iconName = "x-circle"
			self.atmosphere_error = os.clock() + 1.2
			self:_sync_atmosphere(0.4)
			task.delay(1.25, function()
				if not self.Destroyed then
					self:_sync_atmosphere(1)
				end
			end)
		elseif key == "success" or key == "green" then
			iconName = "check-circle"
		end
	end

	local width = opts.Width or 304
	if not self.NotifyGui then
		local gui = New("ScreenGui", {
			Name = RandomName(),
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			AutoLocalize = false,
			DisplayOrder = MAX_DISPLAY_ORDER,
		})
		ParentGui(gui)

		local holder = New("Frame", {
			Size = UDim2.new(0, width, 1, -32),
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -16, 1, -16),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
			Parent = gui,
		})
		local notifyScale = New("UIScale", { Scale = 1, Parent = holder })
		self:RegisterStandaloneScale(notifyScale)
		self.NotifyScale = notifyScale
		self.NotifyGui = gui
		self.NotifyHolder = holder
	end

	self.ActiveNotifications = self.ActiveNotifications or {}

	local function stackGap()
		return 10
	end

	local function reflow(time)
		local offset = 0
		local gap = stackGap()
		for i = #self.ActiveNotifications, 1, -1 do
			local notification = self.ActiveNotifications[i]
			local slot = notification and notification.Slot
			if slot and slot.Parent then
				local target = UDim2.new(0, 0, 1, -offset)
				if notification.StackTween then
					notification.StackTween:Cancel()
					notification.StackTween = nil
				end
				if time and time > 0 then
					notification.StackTween = Tween(
						slot,
						{ Position = target },
						TweenInfo.new(time, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
					)
				else
					slot.Position = target
				end
				offset = offset + (notification.Height or slot.Size.Y.Offset) + gap
			end
		end
	end

	local hasBody = opts.Text and opts.Text ~= ""
	local estimatedHeight = hasBody and 82 or 72
	local slot = New("Frame", {
		Name = "NotificationSlot",
		Size = UDim2.new(1, 0, 0, estimatedHeight),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Parent = self.NotifyHolder,
	})

	local cardWidth = width
	local offscreenX = cardWidth + 40
	local card = New("Frame", {
		Visible = false,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(offscreenX, 0),
		BackgroundColor3 = Theme.PopupBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = slot,
		ThemeTag = { BackgroundColor3 = "PopupBg" },
	})
	Corner(card, 22)
	Shadow(card, nil, 0.4, 24, nil, UDim2.fromOffset(0, 8))
	SetGroupTransparency(card, 1)
	self:Tag(Stroke(card, Theme.PopupBorder, 1, 0.48), { Color = "PopupBorder" })
	local cardScale = New("UIScale", { Scale = 1, Parent = card })

	local inner = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = card,
	})
	local sidePadding = 16
	Pad(inner, 14, sidePadding, 14, sidePadding)
	List(inner, 9)

	local requestedIcon = iconName == nil and "bell" or iconName
	local hasIcon = ResolveIcon(requestedIcon) or self:_GetHeroicon(requestedIcon)
	local iconSize = 32
	local inset = hasIcon and iconSize + 10 or 0
	local titleHeight = hasIcon and not hasBody and iconSize or 21
	local contentRow = New("Frame", {
		Size = UDim2.new(1, 0, 0, hasIcon and iconSize or titleHeight),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = inner,
	})
	local copy = New("Frame", {
		Size = UDim2.new(1, -inset, 0, 0),
		Position = UDim2.fromOffset(inset, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = contentRow,
	})
	List(copy, 2)

	if hasIcon then
		local iconChip = New("Frame", {
			Size = UDim2.fromOffset(iconSize, iconSize),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, sidePadding, 0.5, 0),
			BackgroundColor3 = Theme.FieldHover,
			BorderSizePixel = 0,
			Parent = card,
			ThemeTag = { BackgroundColor3 = "FieldHover" },
		})
		Corner(iconChip, 12)
		local icon = AttachIcon(iconChip, requestedIcon, accent, 16)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
	end
	local head = Label(copy, opts.Title or "notice", Theme.TextBright, Theme.TextSize + 1, Theme.FontMedium)
	head.Size = UDim2.new(1, 0, 0, titleHeight)
	head.LayoutOrder = 1
	head.TextTruncate = Enum.TextTruncate.AtEnd
	self:Tag(head, { TextColor3 = "TextBright" })

	if hasBody then
		local body = Label(copy, opts.Text, Theme.Text, math.max(Theme.TextSize - 1, 12))
		body.Size = UDim2.new(1, 0, 0, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.LayoutOrder = 2
		body.TextWrapped = true
		body.TextYAlignment = Enum.TextYAlignment.Top
		self:Tag(body, { TextColor3 = "Text" })
	end

	local timerRow = New("Frame", {
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = inner,
	})
	local timerTrack = New("Frame", {
		Size = UDim2.new(1, -inset, 1, 0),
		Position = UDim2.fromOffset(inset, 0),
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = 0.24,
		BorderSizePixel = 0,
		Parent = timerRow,
		ThemeTag = { BackgroundColor3 = "Track" },
	})
	Corner(timerTrack, 2)
	local timerFill = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = accent,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Parent = timerTrack,
	})
	Corner(timerFill, 2)

	local lifetime = math.max(tonumber(opts.Duration) or 3.5, 0.1)
	local closed = false
	local started = false
	local timerTween, slideTween, opacityTween, scaleTween
	local api = {
		Instance = slot,
		Slot = slot,
		Motion = slot,
		Card = card,
		Height = estimatedHeight,
		StackTween = nil,
	}

	local function forget()
		for i = #self.ActiveNotifications, 1, -1 do
			if self.ActiveNotifications[i] == api then
				table.remove(self.ActiveNotifications, i)
				break
			end
		end
	end

	local function removeNow()
		if started then
			forget()
		end
		if slot.Parent then
			slot:Destroy()
		end
		if started then
			reflow(0.20)
		end
	end

	function api:_Dismiss(immediate)
		if closed then
			return self
		end
		closed = true
		if timerTween then
			timerTween:Cancel()
			timerTween = nil
		end
		if slideTween then
			slideTween:Cancel()
			slideTween = nil
		end
		if opacityTween then
			opacityTween:Cancel()
			opacityTween = nil
		end
		if scaleTween then
			scaleTween:Cancel()
			scaleTween = nil
		end
		if self.StackTween then
			self.StackTween:Cancel()
			self.StackTween = nil
		end

		if immediate or not started then
			removeNow()
			return self
		end

		local compressionScale = 0.965
		local compressionTime = 0.17
		local holdTime = 0.11
		local dragTime = 0.80

		local visualHeight = math.max(api.Height or card.AbsoluteSize.Y, 1)
		local centerOffsetX = (cardWidth * (1 - compressionScale) * 0.5) / compressionScale
		local centerOffsetY = (visualHeight * (1 - compressionScale) * 0.5) / compressionScale
		local compressedPosition = UDim2.fromOffset(centerOffsetX, centerOffsetY)

		local settleInfo = TweenInfo.new(compressionTime, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		scaleTween = TweenService:Create(cardScale, settleInfo, { Scale = compressionScale })
		opacityTween = TweenGroupTransparency(card, 0.35, settleInfo)
		slideTween = Tween(card, { Position = compressedPosition }, settleInfo)
		scaleTween:Play()

		task.delay(compressionTime + holdTime, function()
			if closed and slot.Parent then
				local targetX = offscreenX / compressionScale

				local dragOutInfo = TweenInfo.new(dragTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.In)
				slideTween = Tween(card, { Position = UDim2.fromOffset(targetX, centerOffsetY) }, dragOutInfo)
				task.delay(dragTime, function()
					if slot.Parent then
						removeNow()
					end
				end)
			end
		end)
		return self
	end

	function api:Close(immediate)
		return self:_Dismiss(immediate == true)
	end

	task.defer(function()
		RunService.Heartbeat:Wait()
		if closed or not slot.Parent then
			return
		end
		local notifyScaleValue = self.NotifyScale and math.max(self.NotifyScale.Scale, 0.05) or 1
		local measured = math.max(math.ceil(card.AbsoluteSize.Y / notifyScaleValue), 1)
		api.Height = measured
		slot.Size = UDim2.new(1, 0, 0, measured)
		started = true
		table.insert(self.ActiveNotifications, api)
		reflow(0.24)

		card.Visible = true
		cardScale.Scale = 1
		local slideIn = TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		local opacityIn = TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		slideTween = Tween(card, { Position = UDim2.fromOffset(0, 0) }, slideIn)
		opacityTween = TweenGroupTransparency(card, 0, opacityIn)

		timerTween = TweenService:Create(
			timerFill,
			TweenInfo.new(lifetime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
			{ Size = UDim2.new(0, 0, 1, 0) }
		)
		timerTween:Play()

		task.delay(lifetime, function()
			if not closed and slot.Parent then
				api:_Dismiss(false)
			end
		end)
	end)

	return api
end

local MOUSE_KEYS = {
	MB1 = Enum.UserInputType.MouseButton1,
	MB2 = Enum.UserInputType.MouseButton2,
	MB3 = Enum.UserInputType.MouseButton3,
}

local INPUT_MOUSE_KEYS = {}
for name, input in MOUSE_KEYS do
	INPUT_MOUSE_KEYS[input] = name
end

function Library:SetToggleKey(key)
	self.ToggleKey = nil
	self.ToggleInput = nil
	if typeof(key) == "EnumItem" then
		if key.EnumType == Enum.UserInputType then
			self.ToggleInput = key
		else
			self.ToggleKey = key
		end
	elseif type(key) == "string" then
		if MOUSE_KEYS[key] then
			self.ToggleInput = MOUSE_KEYS[key]
		else
			local ok, code = pcall(function()
				return Enum.KeyCode[key]
			end)
			self.ToggleKey = ok and code or nil
		end
	end

	local value = self:GetToggleKeyValue()
	for callback in self.ToggleKeyListeners do
		local ok = pcall(callback, value)
		if not ok then
			self.ToggleKeyListeners[callback] = nil
		end
	end
	return self.ToggleKey or self.ToggleInput
end

function Library:OnToggleKeyChanged(callback)
	if type(callback) ~= "function" then
		return function() end
	end
	self.ToggleKeyListeners[callback] = true
	return function()
		self.ToggleKeyListeners[callback] = nil
	end
end

function Library:GetToggleKeyValue()
	if self.ToggleInput then
		return INPUT_MOUSE_KEYS[self.ToggleInput] or self.ToggleInput.Name
	end
	if self.ToggleKey then
		return self.ToggleKey.Name
	end
	return nil
end

local function ThemeColorError(a, b)
	if typeof(a) ~= "Color3" or typeof(b) ~= "Color3" then
		return math.huge
	end
	return math.max(math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B))
end

function Library:DetectThemePresetName()
	-- Half-mixed colors match no preset, or the wrong one.
	if self.theme_fade then
		return self.CurrentThemeName
	end
	local manager = self.ThemeManager
	if type(manager) ~= "table" or type(manager.Presets) ~= "table" then
		return nil
	end

	local bestName, bestScore
	for name, preset in manager.Presets do
		if type(preset) == "table" then
			local bg = preset.Bg or preset.Background or preset.Window
			local accent = preset.Accent
			if typeof(bg) == "Color3" and typeof(accent) == "Color3" then
				local bgError = ThemeColorError(Theme.Window, bg)
				local accentError = ThemeColorError(Theme.Accent, accent)
				local score = bgError + accentError * 1.5
				if not bestScore or score < bestScore then
					bestName = name
					bestScore = score
				end
			end
		end
	end

	if bestName and bestScore and bestScore <= 0.02 then
		return bestName
	end
	return nil
end

function Library:SyncThemePresetControl(name)
	if type(name) ~= "string" or name == "" then
		return false
	end

	local manager = self.ThemeManager
	if type(manager) == "table" then
		manager.Current = name
	end
	self.CurrentThemeName = name

	local loweredName = string.lower(name)
	for flag, entry in self.Registry do
		if type(entry) == "table" and entry.Type == "Dropdown" and entry.Api then
			local flagText = string.lower(tostring(flag))
			local likelyThemeControl = string.find(flagText, "theme", 1, true) ~= nil
				or string.find(flagText, "preset", 1, true) ~= nil

			if not likelyThemeControl and type(entry.Api.Options) == "table" and type(manager) == "table" then
				local presetMatches = 0
				for _, option in entry.Api.Options do
					if type(option) == "string" and manager.Presets and manager.Presets[option] then
						presetMatches = presetMatches + 1
					end
				end
				likelyThemeControl = presetMatches >= 2
			end

			if likelyThemeControl then
				for _, option in entry.Api.Options or {} do
					if type(option) == "string" and string.lower(option) == loweredName then
						entry.Api:Set(option, true)
						return true
					end
				end
			end
		end
	end
	return false
end

function Library:GetCurrentThemeName()
	local detected = self:DetectThemePresetName()
	if detected then
		self:SyncThemePresetControl(detected)
		return detected
	end

	local manager = self.ThemeManager
	if type(manager) ~= "table" then
		return self.CurrentThemeName
	end
	if type(manager.GetCurrentTheme) == "function" then
		local ok, value = pcall(manager.GetCurrentTheme, manager)
		if ok and type(value) == "string" and value ~= "" then
			self.CurrentThemeName = value
			return value
		end
	end
	for _, key in { "Current", "CurrentTheme", "ActiveTheme", "SelectedTheme", "Theme", "ThemeName" } do
		local value = manager[key]
		if type(value) == "string" and value ~= "" then
			self.CurrentThemeName = value
			return value
		end
	end
	return self.CurrentThemeName
end

function Library:ApplyThemeByName(name)
	if type(name) ~= "string" or name == "" then
		return false
	end
	local manager = self.ThemeManager
	if type(manager) ~= "table" then
		return false
	end
	name = manager.Aliases and manager.Aliases[name] or name
	for _, methodName in { "Apply", "ApplyTheme", "SetTheme", "LoadTheme" } do
		local method = manager[methodName]
		if type(method) == "function" then
			local ok, result = pcall(method, manager, name)
			if ok and result ~= false then
				self.CurrentThemeName = name
				if type(manager) == "table" then
					manager.Current = name
				end
				self:SyncThemePresetControl(name)
				return true
			end
		end
	end
	return false
end

function Library:GetThemeConfigValue()
	-- A running fade is saved as where it is heading. The unsaved-changes check reads this mid-fade.
	const goal = self.theme_fade and self.theme_fade.goal
	local colors = {}
	for _, key in THEME_ORDER do
		local color = goal and goal[key] or Theme[key]
		if typeof(color) == "Color3" then
			colors[key] = ToHex(color, ThemeAlpha[key] or 1)
		end
	end
	return {
		Name = self:GetCurrentThemeName(),
		Colors = colors,
	}
end

function Library:ApplyThemeConfigValue(value)
	if type(value) == "string" then
		return self:ApplyThemeByName(value)
	end
	if type(value) ~= "table" then
		return false
	end

	if type(value.Name) == "string" and value.Name ~= "" then
		self:ApplyThemeByName(value.Name)
	end

	local colors = value.Colors
	if type(colors) == "table" then
		for key, encoded in colors do
			if Theme[key] ~= nil then
				local color, alpha = FromHex(encoded)
				if color then
					Theme[key] = color
					if alpha ~= nil then
						ThemeAlpha[key] = alpha
					end
				end
			end
		end
		self:Repaint()
	end

	local detectedName = self:DetectThemePresetName()
	if detectedName then
		self:SyncThemePresetControl(detectedName)
	elseif type(value.Name) == "string" and value.Name ~= "" then
		self.CurrentThemeName = value.Name
	end

	local manager = self.ThemeManager
	if type(manager) == "table" then
		if detectedName then
			manager.Current = detectedName
		elseif type(value.Name) == "string" and value.Name ~= "" then
			manager.Current = value.Name
		end
		if type(manager.Pickers) == "table" then
			for key, picker in manager.Pickers do
				if picker and type(picker.Set) == "function" and typeof(Theme[key]) == "Color3" then
					pcall(picker.Set, picker, Theme[key], ThemeAlpha[key] or 1, true)
				end
			end
		end
	end
	return true
end

function Library:EnsureSystemConfigEntries()
	if self.SystemConfigEntriesRegistered then
		return
	end
	self.SystemConfigEntriesRegistered = true
	self:Register("__layer_toggle_key", {
		Type = "Keybind",
		Get = function()
			return self:GetToggleKeyValue()
		end,
		Set = function(value)
			self:SetToggleKey(value)
		end,
	})
	self:Register("__layer_theme", {
		Type = "Theme",
		Get = function()
			return self:GetThemeConfigValue()
		end,
		Set = function(value)
			self:ApplyThemeConfigValue(value)
		end,
	})
end

Library.Panels = {}

function Library:Panel(opts)
	opts = opts or {}

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		AutoLocalize = false,
		DisplayOrder = opts.DisplayOrder or 997,
	})
	ParentGui(gui)

	gui.Name = RandomName()
	gui.DisplayOrder = MAX_DISPLAY_ORDER
	local root = New("Frame", {
		Visible = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = MAX_DISPLAY_ORDER,
		Parent = gui,
	})
	local rootScale = New("UIScale", { Parent = root })
	Library:RegisterStandaloneScale(rootScale)

	local frame = New("Frame", {
		Size = opts.Height and UDim2.fromOffset(opts.Width or 180, opts.Height)
			or UDim2.new(0, opts.Width or 180, 0, 0),
		AutomaticSize = (not opts.Height) and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		Position = opts.Position or UDim2.fromOffset(18, 90),
		BackgroundColor3 = Theme.Section,
		BorderSizePixel = 0,
		Active = true,
		Parent = root,
		ThemeTag = { BackgroundColor3 = "Section" },
	})
	Corner(frame, 18)
	Stroke(frame, Theme.SectionBorder, 1, 0.4)
	Shadow(frame, nil, 0.5, 18, nil, UDim2.fromOffset(0, 5))

	local stack = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = frame,
	})
	List(stack, 0)

	local headerChevron, headerTitle, headerButton, header
	if opts.Title then
		header = New("Frame", {
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = stack,
		})
		Pad(header, 0, 11, 0, 11)

		local titleKey = string.lower(tostring(opts.Title or ""))
		local hidePanelIcon = titleKey == "player"
			or titleKey == "players"
			or string.find(titleKey, "player ", 1, true) == 1
		local icon = (not hidePanelIcon) and AttachIcon(header, opts.Icon, Theme.TextBright, 14) or nil
		if icon then
			icon.AnchorPoint = Vector2.new(0, 0.5)
			icon.Position = UDim2.new(0, 0, 0.5, 0)
		end
		local inset = icon and 20 or 0
		headerTitle = Label(header, opts.Title, Theme.TextBright, Theme.TextSize, Theme.FontMedium)
		headerTitle.Position = UDim2.fromOffset(inset, 0)
		headerTitle.Size = UDim2.new(1, -inset - 16, 1, 0)

		headerChevron = Chevron(header, Theme.TextDim)
		headerChevron.AnchorPoint = Vector2.new(1, 0.5)
		headerChevron.Position = UDim2.new(1, 0, 0.5, 0)

		headerButton = New("TextButton", {
			Size = UDim2.fromOffset(26, 26),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 6, 0.5, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 2,
			Parent = header,
		})

		New("Frame", {
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Theme.BorderSoft,
			BorderSizePixel = 0,
			LayoutOrder = 2,
			Parent = stack,
			ThemeTag = { BackgroundColor3 = "BorderSoft" },
		})
	end

	local body = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		LayoutOrder = 3,
		Parent = stack,
	})
	local bodyPadding = Pad(body, opts.Title and 9 or 11, 11, 11, 11)
	local bodyList = List(body, 8)

	local overlay = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 300,
		Parent = root,
	})
	local blocker = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 310,
		Parent = overlay,
	})

	local api = setmetatable({
		Gui = gui,
		Frame = frame,
		Main = root,
		Scale = rootScale,
		Overlay = overlay,
		Blocker = blocker,
		FloatStack = {},
		Modals = {},
	}, { __index = Window })

	api.Content = NewContainer(api, body)
	api.Open = true
	api.Visible = false

	local bodySizeMotion
	local bodyChevronMotion
	function api:SetOpen(state)
		state = state ~= false
		if state == self.Open then
			return self
		end
		self.Open = state
		self:CloseFloating()
		local info = AnimationInfo("Section", not state)
		local duration = info.Time
		local scale = math.max(rootScale.Scale, 0.05)
		local current = body.Visible and body.AbsoluteSize.Y / scale or 0
		local target = state
				and (bodyList.AbsoluteContentSize.Y / scale + bodyPadding.PaddingTop.Offset + bodyPadding.PaddingBottom.Offset)
			or 0
		body.Visible = true
		body.AutomaticSize = Enum.AutomaticSize.None
		body.Size = UDim2.new(1, 0, 0, current)
		if bodySizeMotion then
			bodySizeMotion:Cancel()
		end
		if bodyChevronMotion then
			bodyChevronMotion:Cancel()
		end
		bodySizeMotion = BezierTween(
			body,
			{ Size = UDim2.new(1, 0, 0, target) },
			duration,
			{ 0.16, 1, 0.3, 1 },
			function()
				if self.Open then
					body.AutomaticSize = Enum.AutomaticSize.Y
				end
			end
		)
		if headerChevron then
			bodyChevronMotion = BezierTween(
				headerChevron,
				{ Rotation = state and 0 or 180 },
				duration,
				{ 0.16, 1, 0.3, 1 }
			)
		end
		Fade(body, state, TweenInfo.new(duration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out))
		return self
	end

	function api:Toggle()
		return self:SetOpen(not self.Open)
	end

	if headerButton then
		Track(headerButton.Activated:Connect(function()
			api:Toggle()
		end))
		Track(headerButton.MouseEnter:Connect(function()
			for _, bar in headerChevron:GetChildren() do
				if bar:IsA("Frame") then
					Tween(bar, { BackgroundColor3 = Theme.AccentSoft }, EASE_FAST)
				end
			end
		end))
		Track(headerButton.MouseLeave:Connect(function()
			for _, bar in headerChevron:GetChildren() do
				if bar:IsA("Frame") then
					Tween(bar, { BackgroundColor3 = Theme.TextDim }, EASE_FAST)
				end
			end
		end))
	end

	Track(blocker.Activated:Connect(function()
		api:CloseFloating()
	end))

	function api:SetVisible(state)
		state = state ~= false
		if state == self.Visible then
			return self
		end
		self.Visible = state
		if state then
			gui.Enabled = true
			RaiseLayerFrame(frame)
		else
			self:CloseFloating()
			for _, modal in self.Modals do
				modal:SetOpen(false)
			end
		end
		Fade(root, state, AnimationInfo("Window", not state), function()
			if not self.Visible then
				gui.Enabled = false
			end
		end)
		return self
	end

	function api:SetPosition(position)
		frame.Position = position
	end

	function api:Destroy()
		self:CloseFloating()
		gui:Destroy()
		for index, panel in Library.Panels do
			if panel == api then
				table.remove(Library.Panels, index)
				break
			end
		end
	end

	if opts.Draggable ~= false then
		AttachSmoothFrameDrag(frame, header or frame, function()
			api:CloseFloating()
		end)
	end

	api:SetVisible(opts.Visible ~= false)
	if opts.Collapsed then
		api:SetOpen(false)
	end

	table.insert(self.Panels, api)
	return api
end

Library.HotkeyEntries = {}
Library.HotkeysEnabled = false

function Library:RegisterHotkey(getter)
	table.insert(self.HotkeyEntries, getter)
	self:RefreshHotkeys()
	return getter
end

local hotkey_side_padding, hotkey_key_gap = 8, 16
local hotkey_row_gap = 4
local hotkey_header_height, hotkey_row_height, hotkey_body_padding = 46, 32, 10
local hotkey_min_width, hotkey_cap_height = 200, 24
const hotkey_text_inset, hotkey_cap_inset = 14, 6
const hotkey_row_rise, hotkey_grow_time, hotkey_close_time = 8, 0.3, 0.2

function Library:CreateHotkeyPanel(opts)
	if self.HotkeyGui then
		if type(opts) == "table" then
			if opts.Position then
				self.HotkeyPanel.Position = opts.Position
			end
			if opts.AnchorPoint then
				self.HotkeyPanel.AnchorPoint = opts.AnchorPoint
			end
		end
		return self.HotkeyPanel
	end
	opts = opts or {}

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		AutoLocalize = false,
		DisplayOrder = MAX_DISPLAY_ORDER,
		Enabled = false,
	})
	ParentGui(gui)

	local panelWidth = opts.Width or hotkey_min_width
	local panel = New("Frame", {
		Visible = false,
		Size = UDim2.fromOffset(panelWidth, 0),
		AutomaticSize = Enum.AutomaticSize.None,
		AnchorPoint = opts.AnchorPoint or Vector2.new(0, 0),
		Position = opts.Position or UDim2.fromOffset(18, 90),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		Parent = gui,
	})
	-- Give the panel room to overshoot while compositing the whole panel as one layer.
	local fadeMarginX, fadeMarginY = 12, 32
	local fadeGroup = New("CanvasGroup", {
		Size = UDim2.new(1, 2 * fadeMarginX, 1, 2 * fadeMarginY),
		Position = UDim2.fromOffset(-fadeMarginX, -fadeMarginY),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = panel,
	})
	local viewport = New("Frame", {
		Size = UDim2.new(1, -2 * fadeMarginX, 1, -2 * fadeMarginY),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = fadeGroup,
	})
	const surface = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		Interactable = false,
		Parent = viewport,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(surface, 26)
	self.HotkeyFadeGroup = fadeGroup
	local contentClip = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = viewport,
	})
	local outline = New("Frame", {
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = surface,
	})
	Corner(outline, 25)
	local panelStroke = Stroke(outline, Theme.WindowBorder)
	self:Tag(panelStroke, { Color = "WindowBorder" })
	self:floating_glow(gui, outline, 25, 1.35, 0.6)
	local panelScale = New("UIScale", { Scale = 1, Parent = panel })
	Library:RegisterStandaloneScale(panelScale)
	local inner = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = contentClip,
	})
	List(inner, 0)

	local header = New("Frame", {
		Size = UDim2.new(1, 0, 0, hotkey_header_height),
		BackgroundTransparency = 1,
		Parent = inner,
	})

	const title_inset = hotkey_side_padding + hotkey_text_inset
	Pad(header, 4, title_inset, 0, title_inset)
	local title = Label(header, opts.Title or "Keybinds", Theme.TextBright, Theme.TextSize + 4, Theme.Font)
	Library:Tag(title, { TextColor3 = "TextBright" })
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Size = UDim2.fromScale(1, 1)

	local body = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = inner,
	})
	Pad(body, 0, hotkey_side_padding, hotkey_body_padding, hotkey_side_padding)

	local rows = New("Frame", {
		Size = UDim2.new(1, 0, 0, hotkey_row_height),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Parent = body,
	})

	AttachSmoothFrameDrag(panel, header)

	self.HotkeyGui = gui
	self.HotkeyPanel = panel
	self.HotkeyStroke = panelStroke
	self.HotkeyRows = rows
	self.HotkeyScale = panelScale
	self.HotkeyPanelWidth = panelWidth
	const paint_border = subpixel_panel(viewport, "WindowBorder", -1)
	const paint_surface = subpixel_panel(viewport, "Window", 0)
	if paint_border then
		surface.BackgroundTransparency = 1
		panelStroke.Enabled = false
	end
	const reveal = New("NumberValue", { Value = 1, Parent = surface })
	const function place_reveal()
		const height = reveal.Value
		contentClip.Size = UDim2.new(1, 0, height, -hotkey_body_padding)
		surface.Size = UDim2.fromScale(1, height)
		if not paint_border then
			return
		end
		const scale = GetFrameRenderScale(viewport)
		const origin = viewport.AbsolutePosition
		local size = viewport.AbsoluteSize * Vector2.new(1, height)
		-- A resting panel sits on whole pixels, so its border stays sharp.
		if height == 1 and panel.Size.X.Scale == 0 and panel.Size.Y.Scale == 0 then
			size = Vector2.new(math.round(size.X), math.round(size.Y))
		end
		const corner = Vector2.new(math.round(origin.X), math.round(origin.Y))
		const line = math.max(1, math.round(scale))
		paint_border(corner, size, 26 * scale)
		paint_surface(corner + Vector2.new(line, line), size - 2 * Vector2.new(line, line), 26 * scale - line)
	end
	reveal.Changed:Connect(place_reveal)
	panel:GetPropertyChangedSignal("Size"):Connect(place_reveal)
	for _, property in { "AbsoluteSize", "AbsolutePosition" } do
		viewport:GetPropertyChangedSignal(property):Connect(place_reveal)
	end
	place_reveal()
	local reveal_motion
	function self.HotkeyReveal(show, animated, from_closed)
		if reveal_motion then
			reveal_motion:Cancel()
			reveal_motion = nil
		end
		const full = self.HotkeyTargetSize and self.HotkeyTargetSize.Y.Offset or hotkey_header_height
		const closed = math.min(1, math.max(0.35, (hotkey_header_height + 16) / full))
		if not animated then
			reveal.Value = show and 1 or closed
			return
		end
		if from_closed then
			reveal.Value = closed
		end
		if show then
			reveal_motion = SpringTween(reveal, { Value = 1 }, 0.42, 0.76, 480)
		else
			-- Closing speeds up toward the title and is gone before it could stop there.
			reveal_motion = Tween(reveal, { Value = closed }, TweenInfo.new(hotkey_close_time, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
		end
	end
	self.HotkeyShown = false
	self.HotkeyCount = 0
	-- Measuring can yield, so everything a refresh needs is ready before it.
	self.HotkeyPanelMinWidth = math.max(
		hotkey_min_width,
		opts.Width or 0,
		math.ceil(MeasureRenderedTextWidth(title, title.Text)) + title_inset * 2
	)
	return panel
end

local function refresh_hotkeys(self)
	local gui = self.HotkeyGui
	local panel = self.HotkeyPanel
	if self.Destroyed or self.LoadingConfig or not gui or not panel then
		return
	end

	local hotkey_mode_gap = 6
	local hotkey_modes = { toggle = "Toggle", hold = "Hold", always = "Always" }
	local entries = {}
	local signatureParts = {}
	if self.HotkeysEnabled then
		for index = #self.HotkeyEntries, 1, -1 do
			local getter = self.HotkeyEntries[index]
			local ok, data = pcall(getter)
			if not ok then
				table.remove(self.HotkeyEntries, index)
			elseif type(data) == "table" and data.Visible and data.Active == true and data.Key and data.Key ~= "" then
				local title = tostring(data.Label or "action")
				if string.lower(title) == "menu key" then
					title = "Menu Key"
				end
				local key = tostring(data.Key)
				local mode = data.Mode ~= "toggle" and hotkey_modes[data.Mode] or ""
				entries[#entries + 1] = { Title = title, Key = key, Mode = mode, Getter = getter }
				signatureParts[#signatureParts + 1] = title .. "\0" .. key .. "\0" .. mode
			end
		end
	end

	local scale = math.max(self:GetInterfaceScale(), 0.05)
	local maxWidth = math.max(1, math.floor(GetDragViewportSize().X / scale) - 36)
	local signature = table.concat({
		table.concat(signatureParts, "\1"),
		tostring(Theme.TextSize),
		tostring(Theme.FontMedium),
		tostring(maxWidth),
	}, "\2")
	if signature == self.HotkeyRefreshSignature then
		return
	end

	local count = #entries
	local duration = AnimationInfo("Modal", false).Time
	if count == 0 then
		if self.HotkeyFadingOut then
			return
		end
		self.HotkeyRefreshSignature = signature
		const shown = self.HotkeyCount
		self.HotkeyCount = 0
		self.HotkeyEntryOrder = nil
		self.HotkeyShown = false
		if self.HotkeySizeTween then
			self.HotkeySizeTween:Cancel()
			self.HotkeySizeTween = nil
		end
		if panel.Visible and (self.HotkeyFadeGroup or panel).GroupTransparency < 1 and duration > 0 then
			self.HotkeyFadingOut = true
			-- Rows fade from the bottom, just ahead of the edge that closes over them.
			for _, record in self.HotkeyRowRecords or {} do
				const delay = 0.02 * math.clamp(shown - record.index, 0, 5)
				Fade(record.Row, false, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay))
			end
			self.HotkeyReveal(false, true)
			const fadeOut = TweenInfo.new(hotkey_close_time, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenGroupTransparency((self.HotkeyFadeGroup or panel), 1, fadeOut, function()
				self.HotkeyFadingOut = false
				if not self.Destroyed and panel.Parent then
					panel.Visible = false
					self.HotkeyRefreshSignature = nil
					self:RefreshHotkeys()
				end
			end)
			return
		end
		self.HotkeyReveal(false, false)
		SetGroupTransparency((self.HotkeyFadeGroup or panel), 1)
		panel.Visible = false
		gui.Enabled = false
		return
	end

	self.HotkeyRefreshSignature = signature
	self.HotkeyShown = true
	self.HotkeyCount = count

	local rows = self.HotkeyRows
	local records = self.HotkeyRowRecords or {}
	self.HotkeyRowRecords = records

	local width = self.HotkeyPanelMinWidth or hotkey_min_width
	local titleSize, keySize, modeSize = Theme.TextSize, Theme.TextSize - 1, Theme.TextSize - 2
	local measureFont = self.FontMediumFace
	local function measure(text, text_size)
		return math.ceil(MeasureRenderedTextWidth({ FontFace = measureFont, TextSize = text_size, Font = Theme.FontMedium }, text))
	end
	for _, entry in entries do
		local record = records[entry.Getter]
		if record and record.MeasureFont == measureFont and record.Title.TextSize == titleSize
			and record.Title.Text == entry.Title and record.Key.Text == entry.Key and record.Mode.Text == entry.Mode
		then
			entry.unchanged = true
			entry.CapWidth, entry.TitleWidth, entry.ModeWidth = record.CapWidth, record.TitleWidth, record.ModeWidth
		else
			entry.CapWidth = math.max(hotkey_cap_height + 6, measure(entry.Key, keySize) + 20)
			entry.TitleWidth = measure(entry.Title, titleSize) + 3
			entry.ModeWidth = entry.Mode ~= "" and measure(entry.Mode, modeSize) + 3 or 0
		end
		local modeSpace = entry.ModeWidth > 0 and entry.ModeWidth + hotkey_mode_gap or 0
		width = math.max(width, 2 * hotkey_side_padding + hotkey_text_inset + entry.TitleWidth + modeSpace + hotkey_key_gap + entry.CapWidth + hotkey_cap_inset)
	end
	if self.Destroyed or self.HotkeyRefreshSignature ~= signature then
		return
	end
	width = math.min(width, maxWidth)

	local listHeight = count * hotkey_row_height + (count - 1) * hotkey_row_gap
	local size = UDim2.fromOffset(width, hotkey_header_height + hotkey_body_padding + listHeight)
	-- Keep active rows in place so new rows join at the bottom.
	local previousOrder = self.HotkeyEntryOrder or {}
	for index, entry in entries do
		entry.Order = previousOrder[entry.Getter] or (#self.HotkeyEntries + index)
	end
	table.sort(entries, function(a, b)
		return a.Order < b.Order
	end)
	local order = {}
	self.HotkeyEntryOrder = order

	local rowWidth = math.max(1, width - 2 * hotkey_side_padding)
	-- New rows wait until the growing panel has room for them, so its edge never cuts through one.
	const growth = size.Y.Offset - panel.AbsoluteSize.Y / math.max(self.HotkeyScale.Scale, 0.05)
	const reveal_room = hotkey_body_padding + hotkey_row_rise
	const reveal_delay = growth > reveal_room and hotkey_grow_time * (1 - (reveal_room / growth) ^ (1 / 3)) or 0
	const reveal_info = TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, 0, false, reveal_delay)
	const opening, reopening = not panel.Visible and duration > 0, self.HotkeyFadingOut
	for index, entry in entries do
		order[entry.Getter] = index
		local record = records[entry.Getter]
		const fresh = not record
		if not record and self.spare_hotkey then
			record = self.spare_hotkey
			self.spare_hotkey = nil
			records[entry.Getter] = record
		end
		if not record then
			local row = New("Frame", {
				Size = UDim2.new(1, 0, 0, hotkey_row_height),
				BackgroundTransparency = 1,
				Parent = rows,
			})
			local cap = New("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -hotkey_cap_inset, 0.5, 0),
				BorderSizePixel = 0,
				Parent = row,
			})
			local key = Label(cap, "", Theme.TextBright, keySize, Theme.FontMedium)
			key.Size = UDim2.fromScale(1, 1)
			key.TextXAlignment = Enum.TextXAlignment.Center
			key.TextTruncate = Enum.TextTruncate.AtEnd
			key.RichText = false
			Corner(cap, hotkey_cap_height / 2)
			const function paint_row()
				const fill = self:floating_color():Lerp(Theme.Highlight, 0.2)
				cap.BackgroundColor3 = fill
				key.TextColor3 = self:ReadableThemeColor(Theme.Highlight, fill, 4.5)
			end
			self:OnRepaint(paint_row, cap)
			paint_row()

			local labels = New("Frame", {
				Position = UDim2.fromOffset(hotkey_text_inset, 0),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				Parent = row,
			})
			local title = Label(labels, "", Theme.Accent, titleSize, Theme.Font)
			title.TextTruncate = Enum.TextTruncate.AtEnd
			title.RichText = false
			self:Tag(title, { TextColor3 = "Accent" })
			local mode = Label(labels, "", Theme.TextDim, modeSize, Theme.Font)
			self:Tag(mode, { TextColor3 = "TextDim" })
			record = { Row = row, Cap = cap, Key = key, Labels = labels, Title = title, Mode = mode }
			records[entry.Getter] = record
		end
		const row = record.Row
		if record.index ~= index then
			record.index = index
			row.LayoutOrder = index
		end
		local destination = UDim2.fromScale(0, (index - 1) * (hotkey_row_height + hotkey_row_gap) / hotkey_row_height)
		if record.Destination ~= destination or not panel.Visible then
			if record.Motion then
				record.Motion:Cancel()
				record.Motion = nil
			end
			if record.Destination and panel.Visible and duration > 0 then
				record.Motion = Tween(row, { Position = destination }, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out))
			else
				row.Position = destination
			end
			record.Destination = destination
		end
		if opening then
			-- Each row appears once the unfolding panel has reached it.
			const delay = 0.02 + 0.025 * math.min(index, 8)
			Fade(row, false, TweenInfo.new(0), nil, true)
			Fade(row, true, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay), nil, true)
		elseif not fresh and (reopening or not row.Visible) then
			Fade(row, true, TweenInfo.new(duration > 0 and 0.1 or 0), nil, true)
		elseif fresh then
			const reveal = panel.Visible and duration > 0
			if reveal then
				row.Position = destination - UDim2.fromOffset(0, hotkey_row_rise)
				record.Motion = Tween(row, { Position = destination }, reveal_info)
			end
			row.Visible = false
			Fade(row, true, reveal and reveal_info or TweenInfo.new(0), nil, true)
		end

		if entry.unchanged and record.width == rowWidth then
			continue
		end
		record.width = rowWidth
		record.MeasureFont = measureFont
		record.CapWidth, record.TitleWidth, record.ModeWidth = entry.CapWidth, entry.TitleWidth, entry.ModeWidth
		local capWidth = math.min(entry.CapWidth, math.max(1, rowWidth - hotkey_key_gap - hotkey_text_inset - 20))
		record.Cap.Size = UDim2.fromOffset(capWidth, hotkey_cap_height)
		record.Key.Text = entry.Key
		record.Key.TextSize = keySize

		local labelSpace = math.max(0, rowWidth - capWidth - hotkey_key_gap - hotkey_text_inset - hotkey_cap_inset)
		local showMode = entry.ModeWidth > 0 and labelSpace >= entry.TitleWidth + hotkey_mode_gap + entry.ModeWidth
		local titleWidth = math.min(labelSpace, entry.TitleWidth)
		record.Labels.Size = UDim2.new(0, labelSpace, 1, 0)
		record.Title.Text = entry.Title
		record.Title.TextSize = titleSize
		record.Title.Size = UDim2.fromOffset(titleWidth, hotkey_row_height)
		record.Mode.Visible = showMode
		record.Mode.Text = entry.Mode
		record.Mode.TextSize = modeSize
		record.Mode.Position = UDim2.fromOffset(titleWidth + hotkey_mode_gap, 0)
		record.Mode.Size = UDim2.fromOffset(entry.ModeWidth, hotkey_row_height)
	end

	for getter, record in records do
		if not order[getter] then
			if record.Motion then
				record.Motion:Cancel()
			end
			if self.spare_hotkey then
				record.Row:Destroy()
			else
				record.Motion = nil
				record.Destination = nil
				Fade(record.Row, false, TweenInfo.new(0))
				self.spare_hotkey = record
			end
			records[getter] = nil
		end
	end

	local sizeChanged = self.HotkeyTargetSize ~= size
	self.HotkeyTargetSize = size
	local fadeIn = {
		Time = duration > 0 and 0.12 or 0,
		ProgressCurve = function(t)
			return t * t * (3 - 2 * t)
		end,
	}
	if panel.Visible then
		if self.HotkeyFadingOut then
			self.HotkeyFadingOut = false
			CancelNativeGroupTween(self.HotkeyFadeGroup)
			self.HotkeyReveal(true, duration > 0)
			if duration > 0 then
				TweenGroupTransparency(self.HotkeyFadeGroup, 0, fadeIn)
			else
				SetGroupTransparency(self.HotkeyFadeGroup, 0)
			end
		end
		if sizeChanged or (not self.HotkeySizeTween and panel.Size ~= size) then
			if self.HotkeySizeTween then
				self.HotkeySizeTween:Cancel()
				self.HotkeySizeTween = nil
			end
			local viewportSize = gui.AbsoluteSize
			if duration > 0 and viewportSize.X > 0 and viewportSize.Y > 0 then
				local current = panel.Size
				local deltaWidth = current.X.Offset + current.X.Scale * viewportSize.X - size.X.Offset
				local deltaHeight = current.Y.Offset + current.Y.Scale * viewportSize.Y - size.Y.Offset
				if math.abs(deltaWidth) > 0.01 or math.abs(deltaHeight) > 0.01 then
					-- Keep the target offsets fixed and interpolate the remaining distance as a fraction.
					panel.Size = UDim2.new(
						deltaWidth / viewportSize.X, size.X.Offset,
						deltaHeight / viewportSize.Y, size.Y.Offset
					)
					local growing = deltaWidth < -0.01 or deltaHeight < -0.01
					local resize = {
						Time = growing and hotkey_grow_time or 0.20,
						ProgressCurve = function(t)
							return 1 - (1 - t) ^ 3
						end,
					}
					local tween = TweenService:Create(panel, resize, { Size = size })
					self.HotkeySizeTween = tween
					tween.Completed:Once(function()
						if self.HotkeySizeTween == tween then
							self.HotkeySizeTween = nil
						end
					end)
					tween:Play()
				else
					panel.Size = size
				end
			else
				panel.Size = size
			end
		end
		return
	end

	SetGroupTransparency((self.HotkeyFadeGroup or panel), 1)
	panel.Size = size
	gui.Enabled = true

	if duration > 0 then
		self.HotkeyReveal(true, true, true)
		panel.Visible = true
		TweenGroupTransparency(self.HotkeyFadeGroup, 0, fadeIn)
	else
		self.HotkeyReveal(true, false)
		panel.Visible = true
		SetGroupTransparency((self.HotkeyFadeGroup or panel), 0)
	end
end

-- Measuring a new label can yield, which must not hold up the toggle that asked for it.
function Library:RefreshHotkeys()
	task.spawn(refresh_hotkeys, self)
end

function Library:SetHotkeysVisible(state)
	self.HotkeysEnabled = state and true or false
	if self.HotkeysEnabled then
		self:CreateHotkeyPanel()
	end
	self:RefreshHotkeys()
	return self.HotkeysEnabled
end

function Library:Hotkeys(opts)
	if type(opts) == "boolean" then
		self:SetHotkeysVisible(opts)
		return self.HotkeyPanel
	end

	opts = opts or {}
	local panel = self:CreateHotkeyPanel(opts)
	self:SetHotkeysVisible(opts.Visible ~= false)
	return panel
end

-- Blends one round-ended stroke into the pixels. A flat stroke is a wave with no height.
const function draw_wave(pixels, w, h, from, to, thickness, color, amplitude, wavelength, phase, middle)
	middle = middle or h * 0.5
	const half = thickness * 0.5
	const turn = 2 * math.pi / wavelength
	const red, green, blue = color.R * 255, color.G * 255, color.B * 255
	const rgb = math.round(red) + math.round(green) * 0x100 + math.round(blue) * 0x10000
	for x = math.max(0, math.floor(from - half - 1)), math.min(w - 1, math.ceil(to + half + 1)) do
		const at = x + 0.5
		const angle = at * turn - phase
		const center = middle + amplitude * math.sin(angle)
		const slope = amplitude * turn * math.cos(angle)
		const lean = 1 / math.sqrt(1 + slope * slope)
		const tip = at < (from + to) * 0.5 and from or to
		const tip_center = middle + amplitude * math.sin(tip * turn - phase)
		const reach = half / lean + 2
		for y = math.max(0, math.floor(center - reach)), math.min(h - 1, math.ceil(center + reach)) do
			const dy = y + 0.5 - center
			-- Past either end of the stroke, the nearest point is the tip itself.
			const nearest = at + dy * slope * lean * lean
			const distance = nearest >= from and nearest <= to and math.abs(dy) * lean
				or math.sqrt((at - tip) ^ 2 + (y + 0.5 - tip_center) ^ 2)
			const alpha = math.clamp(half + 0.5 - distance, 0, 1)
			if alpha > 0 then
				const offset = (y * w + x) * 4
				-- Nothing shows through, so the four bytes go in as one.
				if alpha == 1 or buffer.readu8(pixels, offset + 3) == 0 then
					buffer.writeu32(pixels, offset, rgb + math.round(alpha * 255) * 0x1000000)
					continue
				end
				const under = buffer.readu8(pixels, offset + 3) / 255 * (1 - alpha)
				const total = alpha + under
				buffer.writeu8(pixels, offset, math.round((red * alpha + buffer.readu8(pixels, offset) * under) / total))
				buffer.writeu8(pixels, offset + 1, math.round((green * alpha + buffer.readu8(pixels, offset + 1) * under) / total))
				buffer.writeu8(pixels, offset + 2, math.round((blue * alpha + buffer.readu8(pixels, offset + 2) * under) / total))
				buffer.writeu8(pixels, offset + 3, math.round(total * 255))
			end
		end
	end
end

-- Redraws a frame's area through one bitmap. The bitmap stays on whole pixels, so every line keeps its sharp edge.
local function wave_canvas(line)
	local image, bitmap, pixels, width, height
	line.Destroying:Once(function()
		if bitmap then
			bitmap:Destroy()
		end
	end)
	return function(paint)
		const area, origin = line.AbsoluteSize, line.AbsolutePosition
		const w, h = math.ceil(area.X) + 1, math.ceil(area.Y) + 1
		if w ~= width or h ~= height then
			if bitmap then
				bitmap:Destroy()
				bitmap = nil
			end
			const ok, result = pcall(function()
				return game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(w, h) })
			end)
			if not ok or not result then
				return false
			end
			image = image or New("ImageLabel", { BackgroundTransparency = 1, Parent = line })
			image.ImageContent = Content.fromObject(result)
			bitmap, pixels, width, height = result, buffer.create(w * h * 4), w, h
		end
		image.Position = UDim2.fromScale((math.floor(origin.X) - origin.X) / area.X, (math.floor(origin.Y) - origin.Y) / area.Y)
		image.Size = UDim2.fromScale(w / area.X, h / area.Y)
		buffer.fill(pixels, 0, 0)
		paint(pixels, w, h)
		bitmap:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
		return true
	end
end

Library.WatermarkEnabled = false
Library.WatermarkHiddenOptions = {}
Library.WatermarkOptions = Library.WatermarkOptions or { "Game", "Status", "Fps", "Ping" }
Library.WatermarkRefreshRate = Library.WatermarkRefreshRate or 0.1
Library.GameName = Library.GameName or nil

function Library:HasWatermarkOption(name, options)
	local wanted = string.lower(tostring(name or ""))
	if self.WatermarkHiddenOptions[wanted] then
		return false
	end
	options = options or self.WatermarkOptions
	if type(options) == "table" then
		for _, option in options do
			if string.lower(tostring(option)) == wanted then
				return true
			end
		end
		return false
	end
	return string.lower(tostring(options or "")) == wanted
end

function Library:SetWatermarkOptionVisible(name, visible)
	local option = string.lower(tostring(name or ""))
	self.WatermarkHiddenOptions[option] = visible == false or nil
	self:RefreshWatermark()
end

function Library:GetGameName()
	if self.GameName and tostring(self.GameName) ~= "" then
		return tostring(self.GameName)
	end
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(game.PlaceId, Enum.InfoType.Asset)
	end)
	if not ok or type(info) ~= "table" or not info.Name then
		ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(game.PlaceId)
		end)
	end
	local name
	if ok and type(info) == "table" and info.Name then
		name = tostring(info.Name)
	else
		local gamesOk, games = pcall(function()
			local req = request or http_request or (http and http.request)
			if not req then
				return nil
			end
			local response = req({
				Url = "https://games.roblox.com/v1/games?universeIds=" .. game.GameId,
				Method = "GET",
			})
			return response and HttpService:JSONDecode(response.Body)
		end)
		local entry = gamesOk and type(games) == "table" and games.data and games.data[1]
		name = entry and entry.name and tostring(entry.name) or ("place " .. tostring(game.PlaceId))
	end
	name = name:gsub("[\128-\255]", "")
	name = name:gsub("%s+", " ")
	name = name:gsub("^%s*(.-)%s*$", "%1")
	if name == "" then
		name = "place " .. tostring(game.PlaceId)
	end
	self.GameName = name
	return name
end

local watermarkLogoAsset = "rbxassetid://77937935234555"
local watermarkLogoSize, watermarkLogoGap, watermarkSidePadding = 20, 9, 14
local watermarkBrandInset = watermarkLogoSize + watermarkLogoGap
local watermarkContentInset = watermarkSidePadding + watermarkBrandInset
local watermarkHeight, watermarkBubbleGap = 40, 8
local watermarkStatsHeight, watermarkMeterHeight = 40, 48
const watermark_idle_height = 40
const watermark_alert_height = 44
local watermarkIdlePadding = 11
const watermark_switch_space = switch_width + 12
const watermark_loader_width = 44
local watermarkMinWidth = watermarkBrandInset + 2 * watermarkIdlePadding

-- One clear pixel on each side keeps the edges smooth while the icon moves.
const function logo_raster_size(scale)
	return math.max(math.round(watermarkLogoSize * scale), 8) + 2
end

-- Vendored from Fraktality/spr at 665be1721c2a85e5cdfd9d44888d85dfc920626a.
--[==[
MIT License

Copyright (c) 2023 Fractality

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]==]
function Library:_CreateWatermarkSpr()
	--!strict
	--!native
	---------------------------------------------------------------------
	-- spr - Spring-driven motion library
	--
	-- Copyright (c) 2024 Fractality. All rights reserved.
	-- Released under the MIT license.
	--
	-- Docs & license can be found at https://github.com/Fraktality/spr
	--
	-- API Summary:
	--
	-- spr.target(
	--    Instance obj,
	--    number dampingRatio,
	--    number undampedFrequency,
	--    dict<string, Variant> targetProperties)
	--
	--    Animates the given properties towardes the target values,
	--    given damping ratio and undamped frequency.
	--
	--
	-- spr.stop(
	--    Instance obj[,
	--    string property])
	--
	--    Stops the specified property on an Instance from animating.
	--    If no property is specified, all properties of the Instance
	--    will stop animating.
	--
	-- Visualizer: https://www.desmos.com/calculator/rzvw27ljh9
	---------------------------------------------------------------------

	local STRICT_RUNTIME_TYPES = true -- assert on parameter and property type mismatch
	local SLEEP_OFFSET_SQ_LIMIT = (1/3840)^2 -- square of the offset sleep limit
	local SLEEP_VELOCITY_SQ_LIMIT = 1e-2^2 -- square of the velocity sleep limit
	local SLEEP_ROTATION_DIFF = math.rad(0.01) -- rad
	local SLEEP_ROTATION_VELOCITY = math.rad(0.1) -- rad/s
	local EPS = 1e-5 -- epsilon for stability checks around pathological frequency/damping values

	local RunService: RunService = game:GetService("RunService")

	local pi = math.pi
	local exp = math.exp
	local sin = math.sin
	local cos = math.cos
	local min = math.min
	local max = math.max
	local sqrt = math.sqrt
	local atan2 = math.atan2
	local round = math.round

	local function magnitudeSq(vec: {number})
		local out = 0
		for _, v in vec do
			out += v^2
		end
		return out
	end

	local function distanceSq(vec0: {number}, vec1: {number})
		local out = 0
		for i0, v0 in vec0 do
			out += (vec1[i0] - v0)^2
		end
		return out
	end

	type TypeMetadata<T> = {
		springType: (dampingRatio: number, frequency: number, pos: number, typedat: TypeMetadata<T>, rawTarget: T) -> LinearSpring<T>,
		toIntermediate: (T) -> {number},
		fromIntermediate: ({number}) -> T,
	}

	-- Spring for an array of linear values
	local LinearSpring = {}

	type LinearSpring<T> = typeof(setmetatable({} :: {
		d: number,
		f: number,
		g: {number},
		p: {number},
		v: {number},
		typedat: TypeMetadata<T>,
		rawTarget: T,
	}, LinearSpring))

	do
		LinearSpring.__index = LinearSpring

		function LinearSpring.new<T>(dampingRatio: number, frequency: number, pos: T, rawGoal: T, typedat)
			local linearPos = typedat.toIntermediate(pos)
			return setmetatable(
				{
					d = dampingRatio,
					f = frequency,
					g = linearPos,
					p = linearPos,
					v = table.create(#linearPos, 0),
					typedat = typedat,
					rawGoal = rawGoal
				},
				LinearSpring
			)
		end

		function LinearSpring.setGoal<T>(self, goal: T)
			self.rawGoal = goal
			self.g = self.typedat.toIntermediate(goal)
		end

		function LinearSpring.setDampingRatio<T>(self: LinearSpring<T>, dampingRatio: number)
			self.d = dampingRatio
		end

		function LinearSpring.setFrequency<T>(self: LinearSpring<T>, frequency: number)
			self.f = frequency
		end

		function LinearSpring.canSleep<T>(self)
			if magnitudeSq(self.v) > SLEEP_VELOCITY_SQ_LIMIT then
				return false
			end

			if distanceSq(self.p, self.g) > SLEEP_OFFSET_SQ_LIMIT then
				return false
			end

			return true
		end

		function LinearSpring.step<T>(self: LinearSpring<T>, dt: number)
			-- Advance the spring simulation by dt seconds.
			-- Take the damped harmonic oscillator ODE:
			--    f^2*(X[t] - g) + 2*d*f*X'[t] + X''[t] = 0
			-- Where X[t] is position at time t, g is target position,
			-- f is undamped angular frequency, and d is damping ratio.
			-- Apply constant initial conditions:
			--    X[0] = p0
			--    X'[0] = v0
			-- Solve the IVP to get analytic expressions for X[t] and X'[t].
			-- The solution takes one of three forms for 0<=d<1, d=1, and d>1

			local d = self.d
			local f = self.f*(2*pi) -- Hz -> Rad/s
			local g = self.g
			local p = self.p
			local v = self.v

			if d == 1 then -- critically damped
				local q = exp(-f*dt)
				local w = dt*q

				local c0 = q + w*f
				local c2 = q - w*f
				local c3 = w*f*f

				for idx = 1, #p do
					local o = p[idx] - g[idx]
					p[idx] = o*c0 + v[idx]*w + g[idx]
					v[idx] = v[idx]*c2 - o*c3
				end

			elseif d < 1 then -- underdamped
				local q = exp(-d*f*dt)
				local c = sqrt(1 - d*d)

				local i = cos(dt*f*c)
				local j = sin(dt*f*c)

				-- Damping ratios approaching 1 can cause division by very small numbers.
				-- To mitigate that, group terms around z=j/c and find an approximation for z.
				-- Start with the definition of z:
				--    z = sin(dt*f*c)/c
				-- Substitute a=dt*f:
				--    z = sin(a*c)/c
				-- Take the Maclaurin expansion of z with respect to c:
				--    z = a - (a^3*c^2)/6 + (a^5*c^4)/120 + O(c^6)
				--    z ≈ a - (a^3*c^2)/6 + (a^5*c^4)/120
				-- Rewrite in Horner form:
				--    z ≈ a + ((a*a)*(c*c)*(c*c)/20 - c*c)*(a*a*a)/6

				local z
				if c > EPS then
					z = j/c
				else
					local a = dt*f
					z = a + ((a*a)*(c*c)*(c*c)/20 - c*c)*(a*a*a)/6
				end

				-- Frequencies approaching 0 present a similar problem.
				-- We want an approximation for y as f approaches 0, where:
				--    y = sin(dt*f*c)/(f*c)
				-- Substitute b=dt*c:
				--    y = sin(b*c)/b
				-- Now reapply the process from z.

				local y
				if f*c > EPS then
					y = j/(f*c)
				else
					local b = f*c
					y = dt + ((dt*dt)*(b*b)*(b*b)/20 - b*b)*(dt*dt*dt)/6
				end

				for idx = 1, #p do
					local o = p[idx] - g[idx]
					p[idx] = (o*(i + z*d) + v[idx]*y)*q + g[idx]
					v[idx] = (v[idx]*(i - z*d) - o*(z*f))*q
				end

			else -- overdamped
				local c = sqrt(d*d - 1)

				local r1 = -f*(d + c)
				local r2 = -f*(d - c)

				local ec1 = exp(r1*dt)
				local ec2 = exp(r2*dt)

				for idx = 1, #p do
					local o = p[idx] - g[idx]
					local co2 = (v[idx] - o*r1)/(2*f*c)
					local co1 = ec1*(o - co2)

					p[idx] = co1 + co2*ec2 + g[idx]
					v[idx] = co1*r1 + co2*ec2*r2
				end
			end

			return self.typedat.fromIntermediate(self.p)
		end
	end

	local RotationSpring = {} 

	type RotationSpring = typeof(setmetatable({} :: {
		d: number,
		f: number,
		g: CFrame,
		p: CFrame,
		v: Vector3,
	}, RotationSpring))

	do
		RotationSpring.__index = RotationSpring

		function RotationSpring.new(d: number, f: number, p: CFrame, g: CFrame)
			return setmetatable(
				{
					d = d,
					f = f,
					g = g:Orthonormalize(),
					p = p:Orthonormalize(),
					v = Vector3.zero
				},
				RotationSpring
			)
		end

		function RotationSpring.setGoal(self: RotationSpring, value: CFrame)
			self.g = value:Orthonormalize()
		end

		function RotationSpring.setDampingRatio(self: RotationSpring, dampingRatio: number)
			self.d = dampingRatio
		end

		function RotationSpring.setFrequency(self: RotationSpring, frequency: number)
			self.f = frequency
		end

		-- evaluate dot products in high precision
		local function dot(v0: Vector3, v1: Vector3)
			return v0.X*v1.X + v0.Y*v1.Y + v0.Z*v1.Z
		end

		local function areRotationsClose(c0: CFrame, c1: CFrame)
			local rx = dot(c0.XVector, c1.XVector)
			local ry = dot(c0.YVector, c1.YVector)
			local rz = dot(c0.ZVector, c1.ZVector)
			local trace = rx + ry + rz
			return trace > 1 + 2*cos(SLEEP_ROTATION_DIFF)
		end
		
		local function angleDiff(c0: CFrame, c1: CFrame)
			local x = dot(c0.XVector, c1.XVector)
			local y = dot(c0.YVector, c1.YVector)
			local z = dot(c0.ZVector, c1.ZVector)
			local w = x + y + z - 1
			return atan2(sqrt(max(0, 1 - w*w*0.25)), w*0.5)
		end
		
		-- gives approx. 21% accuracy improvement over CFrame.fromAxisAngle near poles
		local function fromAxisAngle(axis: Vector3, angle: number)
			local c = cos(angle)
			local s = sin(angle)
			local x, y, z = axis.X, axis.Y, axis.Z

			local mxy = x*y*(1 - c)
			local myz = y*z*(1 - c)
			local mzx = z*x*(1 - c)

			local rx = Vector3.new(x*x*(1 - c) + c, mxy + z*s, mzx - y*s)
			local ry = Vector3.new(mxy - z*s, y*y*(1 - c) + c, myz + x*s)
			local rz = Vector3.new(mzx + y*s, myz - x*s, z*z*(1 - c) + c)

			return CFrame.fromMatrix(Vector3.zero, rx, ry, rz):Orthonormalize()
		end

		local function rotateAxis(r0: Vector3, c1: CFrame)
			local c0 = CFrame.identity
			local mag = r0.Magnitude
			if mag > 1e-6 then
				c0 = fromAxisAngle(r0.Unit, mag)
			end
			return c0 * c1
		end

		-- axis*angle difference between two cframes
		local function axisAngleDiff(c0: CFrame, c1: CFrame)
			-- use native axis (stable enough)
			local axis = (c0*c1:Inverse()):ToAxisAngle()
			
			-- use full-precision angle calculation to minimize truncation
			local angle = angleDiff(c0, c1)
			return axis.Unit*angle
		end

		function RotationSpring.canSleep(self: RotationSpring)
			local sleepP = areRotationsClose(self.p, self.g)
			local sleepV = self.v.Magnitude < SLEEP_ROTATION_VELOCITY
			return sleepP and sleepV
		end

		function RotationSpring.step(self: RotationSpring, dt: number): CFrame
			local d = self.d
			local f = self.f*(2*pi)
			local g = self.g
			local p0 = self.p
			local v0 = self.v

			local offset = axisAngleDiff(p0, g)
			local decay = exp(-d*f*dt)

			local pt: CFrame
			local vt: Vector3

			if d == 1 then -- critically damped
				pt = rotateAxis((offset*(1 + f*dt) + v0*dt)*decay, g)
				vt = (v0*(1 - dt*f) - offset*(dt*f*f))*decay

			elseif d < 1 then -- underdamped
				local c = sqrt(1 - d*d)

				local i = cos(dt*f*c)
				local j = sin(dt*f*c)

				local y = j/(f*c)
				local z = j/c

				pt = rotateAxis((offset*(i + z*d) + v0*y)*decay, g)
				vt = (v0*(i - z*d) - offset*(z*f))*decay

			else -- overdamped
				local c = sqrt(d*d - 1)

				local r1 = -f*(d + c)
				local r2 = -f*(d - c)

				local co2 = (v0 - offset*r1)/(2*f*c)
				local co1 = offset - co2

				local e1 = co1*exp(r1*dt)
				local e2 = co2*exp(r2*dt)

				pt = rotateAxis(e1 + e2, g)
				vt = e1*r1 + e2*r2
			end

			self.p = pt
			self.v = vt

			return pt
		end
	end

	-- Defined early to be used by CFrameSpring
	local typeMetadata_Vector3 = {
		springType = LinearSpring.new,

		toIntermediate = function(value)
			return {value.X, value.Y, value.Z}
		end,

		fromIntermediate = function(value: {number})
			return Vector3.new(value[1], value[2], value[3])
		end,
	}

	-- Encapsulates a CFrame - Separates translation from rotation
	local CFrameSpring = {}
	do
		CFrameSpring.__index = CFrameSpring

		function CFrameSpring.new(
			dampingRatio: number,
			frequency: number,
			valueCurrent: CFrame,
			valueGoal: CFrame,
			_: any
		)
			return setmetatable(
				{
					rawGoal = valueGoal,
					_position = LinearSpring.new(dampingRatio, frequency, valueCurrent.Position, valueGoal.Position, typeMetadata_Vector3),
					_rotation = RotationSpring.new(dampingRatio, frequency, valueCurrent.Rotation, valueGoal.Rotation)
				},
				CFrameSpring
			)
		end

		function CFrameSpring:setGoal(value: CFrame)
			self.rawGoal = value
			self._position:setGoal(value.Position)
			self._rotation:setGoal(value.Rotation)
		end

		function CFrameSpring:setDampingRatio(value: number)
			self._position.d = value
			self._rotation.d = value
		end

		function CFrameSpring:setFrequency(value: number)
			self._position.f = value
			self._rotation.f = value
		end

		function CFrameSpring:canSleep()
			return self._position:canSleep() and self._rotation:canSleep()
		end

		function CFrameSpring:step(dt): CFrame
			local p: Vector3 = self._position:step(dt)
			local r: CFrame = self._rotation:step(dt)
			return r + p
		end
	end

	-- Color conversions
	local rgbToLuv
	local luvToRgb
	do
		local function inverseGammaCorrectD65(c)
			return c < 0.0404482362771076 and c/12.92 or 0.87941546140213*(c + 0.055)^2.4
		end

		local function gammaCorrectD65(c)
			return c < 3.1306684425e-3 and 12.92*c or 1.055*c^(1/2.4) - 0.055
		end

		function rgbToLuv(value: Color3): {number}
			-- convert RGB to a variant of cieluv space
			local r, g, b = value.R, value.G, value.B

			-- D65 sRGB inverse gamma correction
			r = inverseGammaCorrectD65(r)
			g = inverseGammaCorrectD65(g)
			b = inverseGammaCorrectD65(b)

			-- sRGB -> xyz
			local x = 0.9257063972951867*r - 0.8333736323779866*g - 0.09209820666085898*b
			local y = 0.2125862307855956*r + 0.71517030370341085*g + 0.0722004986433362*b
			local z = 3.6590806972265883*r + 11.4426895800574232*g + 4.1149915024264843*b

			-- xyz -> scaled cieluv
			local l = y > 0.008856451679035631 and 116*y^(1/3) - 16 or 903.296296296296*y

			local u, v
			if z > 1e-14 then
				u = l*x/z
				v = l*(9*y/z - 0.46832)
			else
				u = -0.19783*l
				v = -0.46832*l
			end

			return {l, u, v}
		end

		function luvToRgb(value: {number}): Color3
			-- convert back from modified cieluv to rgb space
			local l = value[1]
			if l < 0.0197955 then
				return Color3.new(0, 0, 0)
			end
			local u = value[2]/l + 0.19783
			local v = value[3]/l + 0.46832

			-- cieluv -> xyz
			local y = (l + 16)/116
			y = y > 0.206896551724137931 and y*y*y or 0.12841854934601665*y - 0.01771290335807126
			local x = y*u/v
			local z = y*((3 - 0.75*u)/v - 5)

			-- xyz -> D65 sRGB
			local r =  7.2914074*x - 1.5372080*y - 0.4986286*z
			local g = -2.1800940*x + 1.8757561*y + 0.0415175*z
			local b =  0.1253477*x - 0.2040211*y + 1.0569959*z

			-- clamp minimum sRGB component
			if r < 0 and r < g and r < b then
				r, g, b = 0, g - r, b - r
			elseif g < 0 and g < b then
				r, g, b = r - g, 0, b - g
			elseif b < 0 then
				r, g, b = r - b, g - b, 0
			end

			-- gamma correction from D65
			-- clamp to avoid undesirable overflow wrapping behavior on certain properties (e.g. BasePart.Color)
			return Color3.new(
				min(gammaCorrectD65(r), 1),
				min(gammaCorrectD65(g), 1),
				min(gammaCorrectD65(b), 1)
			)
		end
	end

	-- Type definitions
	-- Transforms Roblox types into intermediate types, converting
	-- between spaces as necessary to preserve perceptual linearity
	local typeMetadata = {
		boolean = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				return {value and 1 or 0}
			end,

			fromIntermediate = function(value)
				return value[1] >= 0.5
			end,
		},

		number = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				return {value}
			end,

			fromIntermediate = function(value)
				return value[1]
			end,
		},

		NumberRange = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				return {value.Min, value.Max}
			end,

			fromIntermediate = function(value)
				return NumberRange.new(value[1], value[2])
			end,
		},

		UDim = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				return {value.Scale, value.Offset}
			end,

			fromIntermediate = function(value: {number})
				return UDim.new(value[1], round(value[2]))
			end,
		},

		UDim2 = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				local x = value.X
				local y = value.Y
				return {x.Scale, x.Offset, y.Scale, y.Offset}
			end,

			fromIntermediate = function(value: {number})
				return UDim2.new(value[1], round(value[2]), value[3], round(value[4]))
			end,
		},

		Vector2 = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				return {value.X, value.Y}
			end,

			fromIntermediate = function(value: {number})
				return Vector2.new(value[1], value[2])
			end,
		},

		Vector3 = typeMetadata_Vector3,

		Color3 = {
			springType = LinearSpring.new,
			toIntermediate = rgbToLuv,
			fromIntermediate = luvToRgb,
		},

		-- Only interpolates start and end keypoints
		ColorSequence = {
			springType = LinearSpring.new,

			toIntermediate = function(value)
				local keypoints = value.Keypoints

				local luv0 = rgbToLuv(keypoints[1].Value)
				local luv1 = rgbToLuv(keypoints[#keypoints].Value)

				return {
					luv0[1], luv0[2], luv0[3],
					luv1[1], luv1[2], luv1[3],
				}
			end,

			fromIntermediate = function(value: {})
				return ColorSequence.new(
					luvToRgb{value[1], value[2], value[3]},
					luvToRgb{value[4], value[5], value[6]}
				)
			end,
		},

		CFrame = {
			springType = CFrameSpring.new,
			toIntermediate = error, -- custom (CFrameSpring)
			fromIntermediate = error, -- custom (CFrameSpring)
		}
	}

	type PropertyOverride = {
		[string]: {
			class: string,
			get: (any)->(),
			set: (any, any)->(),
		}
	}

	local PSEUDO_PROPERTIES: PropertyOverride = {
		Pivot = {
			class = "PVInstance",
			get = function(inst: PVInstance)
				return inst:GetPivot()
			end,
			set = function(inst: PVInstance, value: CFrame)
				inst:PivotTo(value)
			end
		},
		Scale = {
			class = "Model",
			get = function(inst: Model)
				return inst:GetScale()
			end,
			set = function(inst: Model, value: number)
				local FLOAT_MANTISSA_MIN = 1.402e-45
				local FLOAT_MANTISSA_MAX = 2^24
				value = math.clamp(value, FLOAT_MANTISSA_MIN, FLOAT_MANTISSA_MAX)
				inst:ScaleTo(value)
			end
		}
	}

	local function getProperty(instance: Instance, property: string): any
		local override = PSEUDO_PROPERTIES[property]
		if override and instance:IsA(override.class) then
			return override.get(instance)
		else
			return (instance :: any)[property]
		end
	end

	local function setProperty(instance: Instance, property: string, value: unknown)
		local override = PSEUDO_PROPERTIES[property]
		if override and instance:IsA(override.class) then
			override.set(instance, value)
		else
			(instance :: any)[property] = value
		end
	end

	-- Frame loop
	local springStates_other: {[Instance]: {[string]: any}} = {} -- {[instance] = {[property] = spring}
	local springStates_render: {[Instance]: {[string]: any}} = {} -- {[instance] = {[property] = spring}
	local completedCallbacks: {[Instance]: {()->()}} = {}

	local function processSprings(springStates: typeof(springStates_other), dt: number)
		for instance, state in springStates do
			for propName, spring in state do
				if spring:canSleep() then
					state[propName] = nil
					setProperty(instance, propName, spring.rawGoal)
				else
					setProperty(instance, propName, spring:step(dt))
				end
			end

			if not next(state) then
				springStates[instance] = nil

				-- trigger completed callbacks when all properties finish animating
				local callbackList = completedCallbacks[instance]
				if callbackList then
					-- flush callback list before we run any callbacks in case
					-- one of the callbacks recursively adds another callback
					completedCallbacks[instance] = nil

					for _, callback in callbackList do
						task.spawn(callback)
					end
				end
			end
		end
	end

	RunService.PreSimulation:Connect(function(dt)
		processSprings(springStates_other, dt)
	end)

	RunService.PostSimulation:Connect(function(dt)
		processSprings(springStates_render, dt)
	end)

	local function assertType(argNum: number, fnName: string, expectedType: string, value: unknown)
		if not expectedType:find(typeof(value)) then
			error(`bad argument #{argNum} to {fnName} ({expectedType} expected, got {typeof(value)})`, 3)
		end
	end

	-- API
	local spr = {}

	function spr.target(instance: Instance, dampingRatio: number, frequency: number, properties: {[string]: any})
		if STRICT_RUNTIME_TYPES then
			assertType(1, "spr.target", "Instance", instance)
			assertType(2, "spr.target", "number", dampingRatio)
			assertType(3, "spr.target", "number", frequency)
			assertType(4, "spr.target", "table", properties)
		end

		if dampingRatio ~= dampingRatio or dampingRatio < 0 then
			error(("expected damping ratio >= 0; got %.2f"):format(dampingRatio), 2)
		end

		if frequency ~= frequency or frequency < 0 then
			error(("expected undamped frequency >= 0; got %.2f"):format(frequency), 2)
		end

		local targetRecord = (if instance:IsA("Camera") then springStates_render else springStates_other) :: {[Instance]: {[string]: any}}

		local state = targetRecord[instance]
		if not state then
			state = {}
			targetRecord[instance] = state
		end

		for propName, propTarget in properties do
			local propValue = getProperty(instance, propName)

			if STRICT_RUNTIME_TYPES and typeof(propTarget) ~= typeof(propValue) then
				error(`bad property {propName} to spr.target ({typeof(propValue)} expected, got {typeof(propTarget)})`, 2)
			end

			-- Special case infinite frequency for an instantaneous change
			if frequency == math.huge then
				setProperty(instance, propName, propTarget)
				state[propName] = nil
				continue
			end

			local spring = state[propName]
			if not spring then
				local md = typeMetadata[typeof(propTarget)]
				if not md then
					error("unsupported type: " .. typeof(propTarget), 2)
				end

				spring = md.springType(dampingRatio, frequency, propValue, propTarget, md)
				state[propName] = spring
			end

			spring:setGoal(propTarget)
			spring:setDampingRatio(dampingRatio)
			spring:setFrequency(frequency)
		end

		if not next(state) then
			targetRecord[instance] = nil
		end
	end

	function spr.stop(instance: Instance, property: string?)
		if STRICT_RUNTIME_TYPES then
			assertType(1, "spr.stop", "Instance", instance)
			assertType(2, "spr.stop", "string|nil", property)
		end

		if property then
			local state = springStates_other[instance] or springStates_render[instance]
			if state then
				state[property] = nil
			end
		else
			springStates_other[instance] = nil
			springStates_render[instance] = nil
		end
	end

	function spr.completed(instance: Instance, callback: ()->())
		if STRICT_RUNTIME_TYPES then
			assertType(1, "spr.completed", "Instance", instance)
			assertType(2, "spr.completed", "function", callback)
		end

		local callbackList = completedCallbacks[instance]
		if callbackList then
			table.insert(callbackList, callback)
		else
			completedCallbacks[instance] = {callback}
		end
	end

	return table.freeze(spr)
end

function Library:_GetSpr()
	if self.Addons.Spr == nil then
		local cache = type(shared) == "table" and shared or nil
		local key = "_LayerSpr_665be172"
		local module = cache and cache[key]
		if not module then
			module = self:_CreateWatermarkSpr()
		end
		if type(module) == "table" and type(module.target) == "function" and type(module.stop) == "function" then
			if cache then
				cache[key] = module
			end
			self.Addons.Spr = module
		else
			self.Addons.Spr = false
		end
	end
	return self.Addons.Spr
end

function Library:CreateWatermark(opts)
	if self.WatermarkGui then
		return self.WatermarkPanel
	end

	opts = opts or {}

	if self.Addons.Spr == nil and not self._SprLoading then
		self._SprLoading = true
		task.defer(function()
			self:_GetSpr()
			self._SprLoading = nil
		end)
	end
	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		AutoLocalize = false,
		DisplayOrder = MAX_DISPLAY_ORDER,
		Enabled = false,
	})
	ParentGui(gui)

	local panel = New("Frame", {
		Visible = false,
		Size = UDim2.fromOffset(opts.Width or watermarkMinWidth, watermark_idle_height),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = opts.Position or UDim2.new(0.5, 0, 0, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Parent = gui,
	})
	local surface = New("Frame", {
		Name = "WatermarkSurface",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		Interactable = false,
		Parent = panel,
		ThemeTag = { BackgroundColor3 = false },
	})
	New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = surface })
	const has_halo, halo = pcall(Instance.new, "UIShadow")
	local halo_gradient
	if has_halo then
		halo.Name = "IslandHalo"
		halo.Enabled = false
		halo.Transparency = 1
		halo.BlurRadius = UDim.new(0, 15)
		halo.Spread = UDim2.fromOffset(6, 6)
		halo.Offset = UDim2.fromOffset(0, 0)
		halo.ShowBehindParent = false
		halo.Parent = surface
		self:Tag(halo, { Color = "Highlight" })
		halo_gradient = New("UIGradient", {
			Type = Enum.GradientType.Conical,
			Rotation = -110,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.82),
				NumberSequenceKeypoint.new(0.30, 0.82),
				NumberSequenceKeypoint.new(0.54, 0.42),
				NumberSequenceKeypoint.new(0.70, 0),
				NumberSequenceKeypoint.new(0.82, 0.64),
				NumberSequenceKeypoint.new(1, 0.82),
			}),
			Parent = halo,
		})
	end
	const ripple_face = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = surface,
	})
	New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = ripple_face })
	const _, spread = Ripple(ripple_face, nil, function()
		return self.WatermarkActivity.ShapeSpring.ShapeGoal.X
	end)
	local accent = New("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 0),
		Visible = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 50,
		Parent = panel,
		ThemeTag = { BackgroundColor3 = false },
	})

	local lineGradient = New("UIGradient", {
		Color = ColorSequence.new(Theme.Accent, Theme.Highlight),
		Rotation = 0,
		Parent = accent,
	})
	Library:OnRepaint(function()
		lineGradient.Color = ColorSequence.new(Theme.Accent, Theme.Highlight)
	end, accent)

	local scale = New("UIScale", {
		Scale = 1,
		Parent = panel,
	})
	Library:RegisterStandaloneScale(scale)
	do
		local bitmap
		local image
		local pixels
		local last_size, last_center, last_fill
		local pending = false
		local unavailable = editable_unavailable
		const capacity = Vector2.new(1024, 192)

		const function paint()
			pending = false
			if unavailable or not surface.Parent or not panel.Visible then
				return
			end
			const bounds = gui.AbsoluteSize
			const panel_size = panel.Size
			const size = Vector2.new(
				(bounds.X * panel_size.X.Scale + panel_size.X.Offset) * surface.Size.X.Scale,
				(bounds.Y * panel_size.Y.Scale + panel_size.Y.Offset) * surface.Size.Y.Scale
			) * scale.Scale
			const origin = surface.AbsolutePosition
			const center = panel.AbsolutePosition + panel.AbsoluteSize * 0.5
			const fill = surface.BackgroundColor3
			if size == last_size and center == last_center and fill == last_fill then
				return
			end

			const padding = Vector2.one
			const left = center - size * 0.5 - padding
			const right = center + size * 0.5 + padding
			const start = Vector2.new(math.floor(left.X), math.floor(left.Y))
			const region = Vector2.new(math.ceil(right.X), math.ceil(right.Y)) - start
			if surface.AbsoluteSize.X < 1 or surface.AbsoluteSize.Y < 1 or region.X > capacity.X or region.Y > capacity.Y then
				if image then
					image.Visible = false
					SetVisual(surface, "BackgroundTransparency", 0)
				end
				last_size = nil
				return
			end
			if not bitmap then
				const ok, result = pcall(function()
					return game:GetService("AssetService"):CreateEditableImage({ Size = capacity })
				end)
				if not ok or not result then
					unavailable = true
					return
				end
				bitmap = result
				image = New("ImageLabel", {
					BackgroundTransparency = 1,
					ImageContent = Content.fromObject(bitmap),
					ResampleMode = Enum.ResamplerMode.Pixelated,
					Interactable = false,
					Parent = surface,
				})
				surface.Destroying:Once(function()
					bitmap:Destroy()
				end)
			end

			const count = region.X * region.Y * 4
			if not pixels or buffer.len(pixels) ~= count then
				pixels = buffer.create(count)
			end
			const radius = math.min(size.X, size.Y) * 0.5
			const run = size * 0.5 - Vector2.one * radius
			const local_center = center - start
			const first = math.clamp(math.ceil(local_center.X - run.X - 0.5), 0, region.X)
			const last = math.clamp(math.floor(local_center.X + run.X - 0.5) + 1, first, region.X)
			const solid = math.round(fill.R * 255) + math.round(fill.G * 255) * 256 + math.round(fill.B * 255) * 65536
			const mirror = local_center.Y * 2 == region.Y
			const rows = mirror and math.ceil(region.Y / 2) or region.Y
			for y = 0, rows - 1 do
				const dy = math.max(0, math.abs(y + 0.5 - local_center.Y) - run.Y)
				const row = y * region.X * 4
				local x = 0
				while x < region.X do
					const dx = math.max(0, math.abs(x + 0.5 - local_center.X) - run.X)
					const dist = (dx == 0 and dy or math.sqrt(dx * dx + dy * dy)) - radius
					const alpha = math.clamp(0.5 - dist, 0, 1)
					buffer.writeu32(pixels, row + x * 4, solid + math.round(alpha * 255) * 16777216)
					x += 1
					if x == first + 1 and last > x then
						local span = 1
						while x < last do
							const length = math.min(span, last - x)
							buffer.copy(pixels, row + x * 4, pixels, row + first * 4, length * 4)
							x += length
							span += length
						end
					end
				end
				if mirror and y < region.Y - 1 - y then
					buffer.copy(pixels, (region.Y - 1 - y) * region.X * 4, pixels, row, region.X * 4)
				end
			end
			bitmap:WritePixelsBuffer(Vector2.zero, region, pixels)
			image.ImageRectSize = region
			const rendered = surface.AbsoluteSize
			image.Position = UDim2.fromScale((start.X - origin.X) / rendered.X, (start.Y - origin.Y) / rendered.Y)
			image.Size = UDim2.fromScale(region.X / rendered.X, region.Y / rendered.Y)
			image.Visible = true
			SetVisual(surface, "BackgroundTransparency", 1)
			last_size, last_center, last_fill = size, center, fill
		end

		const function schedule()
			if pending or unavailable then
				return
			end
			pending = true
			task.defer(paint)
		end

		panel:GetPropertyChangedSignal("Size"):Connect(schedule)
		panel:GetPropertyChangedSignal("Visible"):Connect(schedule)
		surface:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)
		surface:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
		surface:GetPropertyChangedSignal("Size"):Connect(schedule)
		surface:GetPropertyChangedSignal("BackgroundColor3"):Connect(schedule)
		scale:GetPropertyChangedSignal("Scale"):Connect(schedule)
	end

	local textLabel = Label(panel, "", Theme.Text, Theme.TextSize - 1, Theme.Font)
	textLabel.Visible = false
	textLabel.ZIndex = 10
	textLabel.Size = UDim2.fromOffset(1, 1)

	local content = New("Frame", {
		Size = UDim2.fromOffset(watermarkBrandInset, watermark_idle_height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, watermark_idle_height * 0.5),
		BackgroundTransparency = 1,
		Parent = panel,
	})

	-- The logo moves relative to a fixed center, independent of the pill's changing bounds.
	local logoLayer = New("Frame", {
		Name = "WatermarkLogoLayer",
		Size = UDim2.fromOffset(watermarkLogoSize, watermarkHeight),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = panel.Position,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = panel.Visible,
		ZIndex = panel.ZIndex + 1,
		Parent = gui,
	})
	local logoScale = New("UIScale", { Scale = scale.Scale, Parent = logoLayer })
	panel:GetPropertyChangedSignal("Position"):Connect(function()
		logoLayer.Position = panel.Position
	end)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		logoLayer.Visible = panel.Visible
	end)
	scale:GetPropertyChangedSignal("Scale"):Connect(function()
		logoScale.Scale = scale.Scale
	end)
	panel.Destroying:Once(function()
		logoLayer:Destroy()
	end)

	local logo = New("ImageLabel", {
		Name = "WatermarkLogo",
		Size = UDim2.fromOffset(watermarkLogoSize, watermarkLogoSize),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.5 - watermarkBrandInset / (2 * watermarkLogoSize), panel.Size.Y.Offset / (2 * watermarkHeight)),
		BackgroundTransparency = 1,
		Image = watermarkLogoAsset,
		ImageColor3 = Theme.Highlight,
		ScaleType = Enum.ScaleType.Fit,
		Parent = logoLayer,
		ThemeTag = { ImageColor3 = "Highlight" },
	})
	-- Outlines from the original Layer SVG, normalized to the icon rasterizer's view box.
	local watermarkLogoPaths = {
		{ {
			122, 0, 234.8, 0, 243, 1.1, 249, 4.1, 253, 8.7, 255.3, 14.4,
			256, 21.1, 256, 133.6, 253.1, 144.7, 245.9, 151.4, 236.6, 153.6, 227.3, 151.4,
			220.1, 144.7, 217.2, 133.6, 217.2, 76.8, 216.8, 66.2, 215.6, 57.7, 213.2, 51,
			209.6, 46, 204.5, 42.5, 197.8, 40.2, 189.2, 39, 178.6, 38.7, 122, 38.7,
			111.1, 35.8, 104.6, 28.6, 102.4, 19.3, 104.6, 10, 111.1, 2.9, 122, 0,
		} },
		{ {
			73, 48.4, 187.1, 48.4, 194.6, 49.4, 200.2, 52.2, 203.9, 56.4, 206, 61.7,
			206.7, 67.8, 206.7, 180.8, 204, 191, 197.4, 197.2, 188.7, 199.2, 180.1, 197.2,
			173.5, 191, 170.8, 180.8, 170.8, 125.6, 170.2, 115.2, 168.5, 106.5, 165.5, 99.3,
			161.1, 93.6, 155.4, 89.2, 148.1, 86.2, 139.3, 84.5, 128.9, 83.9, 73, 83.9,
			63, 81.3, 56.9, 74.7, 54.9, 66.2, 56.9, 57.6, 63, 51, 73, 48.4,
		} },
		{ {
			21, 94, 134.2, 94, 141.8, 94.8, 148.1, 97.1, 153.2, 100.9, 157, 106,
			159.3, 112.3, 160.1, 119.9, 160.1, 233, 158.6, 242.8, 154.3, 250.1, 148.1, 254.6,
			140.7, 256, 132.6, 253.9, 124.5, 248.1, 7.1, 130.9, 2.4, 124.3, 0.2, 117.3,
			0.4, 110.4, 2.8, 104, 7.1, 98.8, 13.3, 95.3, 21, 94,
		} },
	}
	-- Lines up the edges and gaps of the three layers with whole pixels, so small sizes stay sharp.
	const function get_logo_content(size)
		const inner = size - 2
		const bar, gap = math.round(inner * 0.145), math.max(math.round(inner * 0.04), 1)
		const from = { 0, 38.7, 48.4, 83.9, 94, 256 }
		const to = { 0, bar, bar + gap, 2 * bar + gap, 2 * (bar + gap), inner }
		const function fit(coordinate)
			local index = 1
			while index < 5 and coordinate > from[index + 1] do
				index += 1
			end
			const progress = (coordinate - from[index]) / (from[index + 1] - from[index])
			return to[index] + (to[index + 1] - to[index]) * progress
		end
		const paths = {}
		for index, layer in watermarkLogoPaths do
			const points = {}
			for point = 1, #layer[1], 2 do
				points[point] = (1 + inner - fit(256 - layer[1][point])) * 256 / size
				points[point + 1] = (1 + fit(layer[1][point + 1])) * 256 / size
			end
			paths[index] = { points }
		end
		return get_editable_icon("layer-logo-subpixel", paths, size, false, { 140, 196, 255 })
	end
	local raster_size = logo_raster_size(GetFrameRenderScale(logoLayer))
	const logo_content = get_logo_content(raster_size)
	if logo_content then
		logo.ImageTransparency = 1
		const image = New("ImageLabel", {
			BackgroundTransparency = 1,
			ImageColor3 = Theme.Highlight,
			ResampleMode = Enum.ResamplerMode.Default,
			Parent = logoLayer,
			ThemeTag = { ImageColor3 = "Highlight" },
		})
		image.ImageContent = logo_content
		const function paint_logo()
			const scale = GetFrameRenderScale(logoLayer)
			const origin = logoLayer.AbsolutePosition
			const bounds = logoLayer.AbsoluteSize
			const size = Vector2.new(logo.Size.X.Offset, logo.Size.Y.Offset) * scale
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			const target_size = logo_raster_size(scale)
			if target_size ~= raster_size then
				const content = get_logo_content(target_size)
				if content then
					image.ImageContent = content
					raster_size = target_size
				end
			end
			const center = origin + Vector2.new(
				bounds.X * logo.Position.X.Scale + logo.Position.X.Offset * scale + (0.5 - logo.AnchorPoint.X) * size.X,
				bounds.Y * logo.Position.Y.Scale + logo.Position.Y.Offset * scale + (0.5 - logo.AnchorPoint.Y) * size.Y
			)
			-- Drawn at the exact size of its texture, so it is sharp whenever it rests on whole pixels.
			place_subpixel(image, origin, center, Vector2.one * raster_size, raster_size)
		end
		Track(logo:GetPropertyChangedSignal("Position"):Connect(paint_logo))
		Track(logoLayer:GetPropertyChangedSignal("AbsolutePosition"):Connect(paint_logo))
		Track(logoLayer:GetPropertyChangedSignal("AbsoluteSize"):Connect(paint_logo))
		paint_logo()
	else
		attach_editable_icon(logo, watermarkLogoAsset, watermarkLogoPaths, false, { 140, 196, 255 })
	end

	local brand = Label(content, "", Theme.TextBright, Theme.TextSize, Theme.Font)
	brand.Position = UDim2.fromOffset(watermarkBrandInset, 0)
	brand.Size = UDim2.new(1, -watermarkBrandInset, 1, 0)
	brand.RichText = true
	brand.TextTruncate = Enum.TextTruncate.AtEnd
	self:Tag(brand, { TextColor3 = "TextBright" })

	local feedback = New("Frame", {
		Name = "WatermarkActivity",
		Size = panel.Size,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = false,
		Parent = panel,
	})

	local messageInset = watermarkContentInset
	local message = New("Frame", {
		Size = UDim2.new(1, -(messageInset + watermarkSidePadding), 1, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, messageInset, 0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = feedback,
	})
	local activityName = Label(message, "", Theme.TextBright, Theme.TextSize, Theme.Font)
	activityName.Parent = panel
	activityName.AnchorPoint = Vector2.new(0, 0.5)
	activityName.Size = UDim2.fromOffset(1, watermarkHeight)
	activityName.Visible = false
	activityName.RichText = false
	activityName.TextTruncate = Enum.TextTruncate.AtEnd
	self:Tag(activityName, { TextColor3 = "TextBright" })

	const switch = Switch(message, false)
	switch.Box.AnchorPoint = Vector2.new(1, 0.5)
	switch.Box.Position = UDim2.fromScale(1, 0.5)

	local amount = Label(message, "", Theme.TextBright, Theme.TextSize - 1, Theme.Font)
	amount.AnchorPoint = Vector2.new(1, 0.5)
	amount.Position = UDim2.fromScale(1, 0.5)
	amount.TextXAlignment = Enum.TextXAlignment.Right
	amount.TextTruncate = Enum.TextTruncate.AtEnd
	amount.RichText = false
	amount.Visible = false
	self:Tag(amount, { TextColor3 = "TextBright" })

	const meter = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 9),
		Size = UDim2.new(1, -watermark_switch_space, 0, 16),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = message,
	})
	const loader = New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(watermark_loader_width, 20),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = message,
	})
	const done = AttachIcon(message, "check", Theme.Highlight, 20)
	if done then
		done.AnchorPoint = Vector2.new(1, 0.5)
		done.Position = UDim2.new(1, -4, 0.5, 0)
		done.Visible = false
		self:Tag(done, { ImageColor3 = "Highlight" })
	end

	local stats = New("Frame", {
		Name = "WatermarkStats",
		Size = UDim2.fromOffset(132, watermarkStatsHeight),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -watermarkBubbleGap, 0.5, 0),
		BorderSizePixel = 0,
		Visible = false,
		Parent = panel,
		ThemeTag = { BackgroundColor3 = false },
	})
	Corner(stats, watermarkStatsHeight / 2)
	const function paint_surfaces()
		surface.BackgroundColor3 = self:floating_color()
		stats.BackgroundColor3 = self:floating_color()
	end
	self:OnRepaint(paint_surfaces, stats)
	paint_surfaces()
	local statsText = Label(stats, "", Theme.TextDim, Theme.TextSize - 1, Theme.Font)
	statsText.Position = UDim2.fromOffset(16, 0)
	statsText.Size = UDim2.new(1, -32, 1, 0)
	statsText.TextXAlignment = Enum.TextXAlignment.Center
	statsText.TextTruncate = Enum.TextTruncate.AtEnd
	statsText.RichText = false
	self:Tag(statsText, { TextColor3 = "TextDim" })

	self.WatermarkBrand = brand
	self.WatermarkActivity = {
		halo = has_halo and halo or nil,
		halo_gradient = halo_gradient,
		Frame = feedback,
		Logo = logo,
		LogoLayer = logoLayer,
		LogoShift = -watermarkBrandInset / 2,
		Content = message,
		Name = activityName,
		Switch = switch,
		State = switch.Box,
		Amount = amount,
		Meter = meter,
		Loader = loader,
		Done = done,
		Fill = New("NumberValue", { Parent = meter }),
		Wave = New("NumberValue", { Value = 1, Parent = meter }),
		Energy = 0,
		Phase = 0,
		MessageInset = messageInset,
		Revision = 0,
	}
	const activity = self.WatermarkActivity
	function activity.Pulse(key, x)
		const size = ripple_face.AbsoluteSize
		spread(size.X * 0.5, size.Y * 0.5, Theme[key], UDim2.new(x, x == 1 and -30 or 0, 0.5, 0))
	end

	-- A change makes the line wavier for a moment. While something is running, the wave keeps flowing.
	const draw_meter, draw_loader = wave_canvas(meter), wave_canvas(loader)
	local line_motion
	const plain = {}
	local drawn_flat
	-- A plain bar for games that do not allow editable images.
	const function draw_plain(line)
		const bar = plain[line] or New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			BorderSizePixel = 0,
			Parent = line,
			ThemeTag = { BackgroundColor3 = false },
		})
		if not plain[line] then
			plain[line] = bar
			Corner(bar, 3)
		end
		bar.BackgroundColor3 = Theme[line == loader and "Highlight" or activity.MeterKey]
		bar.Size = UDim2.new(line == loader and 1 or activity.Fill.Value, 0, 0, 5)
	end
	const function draw_lines(dt)
		if not panel.Parent or not feedback.Visible or not (meter.Visible or loader.Visible) then
			line_motion:Disconnect()
			line_motion = nil
			return
		end
		activity.Energy *= math.exp(-3.5 * dt)
		if self.Animations.Enabled ~= false and not GuiService.ReducedMotionEnabled then
			activity.Phase = (activity.Phase + dt * (loader.Visible and 7 or 2.6 + 9 * activity.Energy)) % (2 * math.pi)
		end
		const line, draw = loader.Visible and loader or meter, loader.Visible and draw_loader or draw_meter
		if plain[line] then
			draw_plain(line)
			return
		end
		const area, render_scale = line.AbsoluteSize, GetFrameRenderScale(line)
		if area.X < 1 or area.Y < 1 then
			return
		end
		-- A flat line holds still, so it is drawn again only when something about it changes.
		local flat
		if line == meter and activity.Wave.Value == 0 then
			flat = `{activity.Fill.Value} {area} {line.AbsolutePosition} {render_scale} {Theme.Track} {Theme.TextDim}`
			if flat == drawn_flat then
				return
			end
		end
		drawn_flat = flat
		-- Both edges of a flat stroke land on whole pixels, or it looks smeared.
		const thickness = math.max(1, math.round((line == loader and 5 or 4) * render_scale))
		const middle = math.round(line.AbsolutePosition.Y % 1 + (area.Y - thickness) * 0.5) + thickness * 0.5
		const from, to = thickness * 0.5 + 0.5, area.X - thickness * 0.5 - 0.5
		const drawn = draw(function(pixels, w, h)
			if line == loader then
				draw_wave(pixels, w, h, from, to, thickness, Theme.Highlight, 3 * render_scale, 20 * render_scale, activity.Phase, middle)
				return
			end
			const ratio = activity.Fill.Value
			const tip = from + (to - from) * ratio
			const rest = ratio > 0 and tip + thickness + 4 * render_scale or from
			if rest <= to then
				draw_wave(pixels, w, h, rest, to, thickness, Theme.Track, 0, 24, 0, middle)
			end
			if ratio > 0 then
				-- Off is a flat line. The wiggle and the color grow back together when it turns on.
				const wave = activity.Wave.Value
				const amplitude = (1.4 + 1.4 * activity.Energy) * wave * render_scale
				const color = Theme.TextDim:Lerp(Theme.Highlight, wave)
				draw_wave(pixels, w, h, from, tip, thickness, color, amplitude, 24 * render_scale, activity.Phase, middle)
			end
		end)
		if not drawn then
			draw_plain(line)
		end
	end
	function activity.RunLines()
		line_motion = line_motion or RunService.PreRender:Connect(draw_lines)
	end
	self.WatermarkStats = statsText
	self.WatermarkGui = gui
	self.WatermarkPanel = panel
	self.WatermarkText = textLabel
	self.WatermarkContent = content
	self.WatermarkSurface = surface
	self.WatermarkAccent = accent
	self.WatermarkFps = 0
	self.WatermarkPing = 0
	self.WatermarkFrames = 0
	self.WatermarkElapsed = 0
	self.WatermarkLastWidth = opts.Width or watermarkMinWidth
	self.WatermarkStaticWidth = opts.Width
	self.WatermarkDragController = AttachSmoothFrameDrag(panel, panel)

	return panel
end

local function getWatermarkMaxWidth(library)
	local scale = math.max(library:GetInterfaceScale(), 0.05)
	return math.max(96, math.floor(GetDragViewportSize().X / scale) - 36)
end

local function placeWatermarkStats(library, bubble, desiredWidth)
	local panel = library.WatermarkPanel
	local viewport = GetDragViewportSize()
	local scale = math.max(library:GetInterfaceScale(), 0.05)
	local sideWidth = math.floor(panel.AbsolutePosition.X / scale) - watermarkBubbleGap - 14
	if sideWidth >= desiredWidth then
		if bubble.AnchorPoint ~= Vector2.new(1, 0.5) then
			bubble.AnchorPoint = Vector2.new(1, 0.5)
			bubble.Position = UDim2.new(0, -watermarkBubbleGap, 0.5, 0)
		end
		return UDim2.fromOffset(desiredWidth, watermarkStatsHeight)
	end

	local roomBelow = viewport.Y - panel.AbsolutePosition.Y - panel.AbsoluteSize.Y
	local below = roomBelow >= (watermarkStatsHeight + watermarkBubbleGap + 8) * scale
	bubble.AnchorPoint = Vector2.new(0.5, below and 0 or 1)
	bubble.Position = UDim2.new(0.5, 0, below and 1 or 0, below and watermarkBubbleGap or -watermarkBubbleGap)
	local center = panel.AbsolutePosition.X + panel.AbsoluteSize.X / 2
	local room = math.max(1, math.floor(2 * (math.min(center, viewport.X - center) - 8) / scale))
	return UDim2.fromOffset(math.min(desiredWidth, room), watermarkStatsHeight)
end

local function islandEase(progress)
	-- Build speed early, then ease into the target without overshooting.
	local remaining = 1 - progress
	return 1 - remaining ^ 4 * (1 + 4 * progress)
end

local function islandFadeEase(progress)
	return progress * progress * (3 - 2 * progress)
end

local function islandMotionInfo(duration, curve)
	return { Time = duration, ProgressCurve = curve or islandEase }
end

local setWatermarkShape
do
	local function stepShape(motion, dt)
		local duration = motion.ShapeDuration
		motion.ShapeElapsed = math.min(motion.ShapeElapsed + dt, duration)
		local t = motion.ShapeElapsed / duration
		if t >= 1 then
			motion.Layout = motion.ShapeGoal
			motion.text_layout = motion.ShapeGoal
			motion.title_layout = motion.ShapeGoal
			motion.LogoPosition = motion.LogoGoal
			return
		end

		const progress = ExpressiveProgress(t)
		motion.Layout = motion.LayoutStart:Lerp(motion.ShapeGoal, progress)
		motion.text_layout = motion.text_start:Lerp(motion.ShapeGoal, 1 - (1 - t) ^ 4)
		const title_progress = math.min(t / 0.75, 1)
		motion.title_layout = motion.title_start:Lerp(motion.ShapeGoal, 1 - (1 - title_progress) ^ 4)
		motion.LogoPosition = motion.LogoStart:Lerp(motion.LogoGoal, progress)
	end

	-- Moves the resting spot by less than a pixel, so the icon lands on whole pixels.
	local function snap_logo(layer, goal)
		const scale = GetFrameRenderScale(layer)
		const half = logo_raster_size(scale) / 2
		const left = layer.AbsolutePosition.X + (layer.AbsoluteSize.X + watermarkLogoSize * scale) / 2 + goal.X * scale - half
		const top = layer.AbsolutePosition.Y + goal.Y * scale / 2 - half
		return goal + Vector2.new(math.round(left) - left, 2 * (math.round(top) - top)) / scale
	end

	function setWatermarkShape(library, width, duration, height, bounce)
		local activity = library.WatermarkActivity
		local panel, surface = library.WatermarkPanel, library.WatermarkSurface
		local logo = activity.Logo
		width = math.max(1, math.floor(width))
		height = math.max(1, math.floor(height or watermark_idle_height))

		local motion = activity.ShapeSpring
		if not motion then
			local size = panel.Size
			local initialWidth, initialHeight = size.X.Offset, size.Y.Offset
			motion = {
				Layout = Vector2.new(initialWidth, initialHeight),
				text_layout = Vector2.new(initialWidth, initialHeight),
				title_layout = Vector2.new(initialWidth, initialHeight),
				LogoPosition = Vector2.new(activity.LogoShift, initialHeight),
			}
			activity.ShapeSpring = motion
		end

		local active = activity.Active
		local targetShift = active and watermarkSidePadding - width / 2 or -library.WatermarkContent.Size.X.Offset / 2
		local shapeGoal = Vector2.new(width, height)
		local logoGoal = snap_logo(activity.LogoLayer, Vector2.new(targetShift, height))
		if motion.ShapeGoal ~= shapeGoal or motion.LogoGoal ~= logoGoal then
			motion.ShapeGoal = shapeGoal
			motion.LogoStart, motion.LogoGoal = motion.LogoPosition, logoGoal
			motion.LayoutStart = motion.Layout
			motion.text_start = motion.text_layout
			motion.title_start = motion.title_layout
			motion.ShapeElapsed = 0
			motion.ShapeDuration = 0.40
		end

		local function draw()
			local parent = panel.Parent
			if not parent then
				return
			end
			local logoPosition = motion.LogoPosition
			local layout = motion.Layout
			local w, h = math.max(1, layout.X), math.max(1, layout.Y)
			const pulse = motion.pulse or 0
			const stretch = UDim2.fromScale(1 + pulse / w, 1 + pulse * 0.34 / h)
			if surface.Size ~= stretch then
				surface.Size = stretch
			end
			local goal = motion.ShapeGoal
			local size = UDim2.fromOffset(goal.X, goal.Y)
			if layout ~= goal then
				local bounds = parent.AbsoluteSize
				if bounds.X > 0 and bounds.Y > 0 then
					-- Keep fractional dimensions until the renderer samples the frame.
					size = UDim2.new(
						(w - goal.X) / bounds.X, goal.X,
						(h - goal.Y) / bounds.Y, goal.Y
					)
				end
			end
			if panel.Size ~= size then
				panel.Size = size
			end
			const text_size = motion.text_layout
			activity.Frame.Size = UDim2.new(UDim.new(0, text_size.X), activity.Frame.Size.Y)
			const title_size = motion.title_layout
			activity.Name.Position = UDim2.new(UDim.new(0.5, activity.MessageInset - title_size.X * 0.5), activity.Name.Position.Y)
			local anchor = panel.AnchorPoint
			local position = UDim2.fromScale(
				0.5 + (logoPosition.X + (0.5 - anchor.X) * w) / watermarkLogoSize,
				(0.5 - anchor.Y) * logoPosition.Y / watermarkHeight
			)
			if logo.Position ~= position then
				logo.Position = position
			end
			activity.ShapeWidth, activity.ShapeHeight = w, h

			-- The stats pill rides on whole pixels, so its text stays still inside it.
			const stats = library.WatermarkStats.Parent
			if stats.AnchorPoint.X == 1 then
				const scale = GetFrameRenderScale(panel)
				const at = panel.Position.X
				const left = parent.AbsolutePosition.X + parent.AbsoluteSize.X * at.Scale + at.Offset - anchor.X * w * scale
				stats.Position = UDim2.new((math.round(left) - left) / (w * scale), -watermarkBubbleGap, 0.5, 0)
			end
		end

		local function stop()
			if activity.Resize then
				activity.Resize:Disconnect()
				activity.Resize = nil
			end
		end

		if duration <= 0 or library.Animations.Enabled == false then
			stop()
			motion.pulse_time = nil
			motion.pulse = 0
			motion.ShapeElapsed = motion.ShapeDuration
			motion.Layout = motion.ShapeGoal
			motion.text_layout = motion.ShapeGoal
			motion.title_layout = motion.ShapeGoal
			motion.LogoPosition = motion.LogoGoal
			draw()
			return
		end

		if bounce then
			motion.pulse_start = motion.pulse or 0
			motion.pulse_time = 0
		end
		if activity.Resize or (motion.ShapeElapsed == motion.ShapeDuration and not motion.pulse_time) then
			return
		end

		activity.Resize = RunService.PreRender:Connect(function(dt)
			if not panel.Parent then
				stop()
				return
			end
			stepShape(motion, dt)
			if motion.pulse_time then
				motion.pulse_time += dt
				const t = math.min(motion.pulse_time / 0.36, 1)
				if t == 1 then
					motion.pulse_time = nil
					motion.pulse = 0
				else
					const rise = math.min(t * 3, 1)
					const settle = math.max((t * 3 - 1) * 0.5, 0)
					const peak = motion.pulse_start + (6 - motion.pulse_start) * rise * rise * (3 - 2 * rise)
					motion.pulse = peak * (1 - settle * settle * (3 - 2 * settle))
				end
			end
			if motion.ShapeElapsed == motion.ShapeDuration and not motion.pulse_time then
				stop()
			end
			draw()
		end)
	end
end

local function animateWatermarkText(root, _label, show, animate, onComplete)
	const info = islandMotionInfo(animate and (show and 0.24 or 0.12) or 0, function(t)
		return 1 - (1 - t) ^ 4
	end)
	if not _label:IsDescendantOf(root) then
		Fade(_label, show, info, nil, true, true)
	end
	Fade(root, show, info, onComplete, true, true)
end

function Library:SetWatermarkActivityVisible(visible)
	self.WatermarkActivityEnabled = visible ~= false
	if not self.WatermarkActivityEnabled and not (self.WatermarkActivity and self.WatermarkActivity.ongoing) then
		self:FinishWatermarkActivity(true)
	end
end

function Library:_stop_island_glow()
	const activity = self.WatermarkActivity
	if activity.halo_tween then
		activity.halo_tween:Cancel()
		activity.halo_tween = nil
	end
	if activity.halo then
		activity.halo.Enabled = false
		SetVisual(activity.halo, "Transparency", 1)
	end
	if activity.halo_sweep then
		activity.halo_sweep:Cancel()
		activity.halo_sweep = nil
	end
end

function Library:FinishWatermarkActivity(instant)
	local activity = self.WatermarkActivity
	if not activity then
		return
	end
	if activity.Timer then
		task.cancel(activity.Timer)
		activity.Timer = nil
	end
	if not activity.Active and not instant then
		return
	end

	activity.Revision += 1
	local revision = activity.Revision
	local animate = not instant and self.Animations.Enabled ~= false
	activity.Active = false
	activity.Slider = nil
	activity.RefreshSlider = nil
	activity.Returning = true
	if instant or activity.ongoing then
		self:_stop_island_glow()
	end
	activity.ongoing = false
	activity.pending_toggle = nil
	local idleWidth = self.WatermarkLastWidth
	local idleBrandWidth = self.WatermarkContent.Size.X.Offset
	setWatermarkShape(self, idleWidth, animate and 0.36 or 0)

	local function restore()
		if activity.Revision ~= revision then
			return
		end
		if self.WatermarkLastWidth ~= idleWidth or self.WatermarkContent.Size.X.Offset ~= idleBrandWidth then
			setWatermarkShape(self, self.WatermarkLastWidth, animate and 0.24 or 0)
		end
		activity.Returning = false
		Fade(activity.Frame, false, TweenInfo.new(0), nil, true)
	end

	animateWatermarkText(activity.Content, activity.Name, false, animate, restore)
	local function revealBrand()
		if not self.Destroyed and activity.Revision == revision then
			animateWatermarkText(self.WatermarkContent, self.WatermarkBrand, true, animate)
		end
	end
	if animate then
		task.delay(0.07, revealBrand)
	else
		revealBrand()
	end
end

function Library:island_ongoing(name, text: string?)
	const activity = self.WatermarkActivity
	const revision = self:ShowWatermarkToggle(name, true, nil, nil, nil, "ongoing", text)
	if not revision then
		return function() end, "Island is hidden or not initialized"
	end
	self.atmosphere_work += 1
	self:_sync_atmosphere(1)
	local finished = false
	return function(message: string?)
		if not finished then
			finished = true
			self.atmosphere_work -= 1
			if not self.Destroyed then
				self:_sync_atmosphere(1.4)
			end
		end
		if not self.Destroyed and self.WatermarkActivity == activity and activity.Revision == revision then
			self:ShowWatermarkToggle(name, true, nil, nil, nil, "done", message)
		end
	end
end

function Library:ShowWatermarkToggle(name, enabled, read_toggle, readSlider, sliderEdit, phase, subtitle, deadline, source)
	local activity = self.WatermarkActivity
	local panel = self.WatermarkPanel
	if not self.WatermarkEnabled or not activity or not panel or not panel.Visible then
		return
	end
	if not phase and self.WatermarkActivityEnabled == false then
		return
	end
	const ongoing = phase == "ongoing"
	const hold = sliderEdit and 1.35 or 1
	if activity.ongoing and not phase then
		if not sliderEdit then
			activity.pending_toggle = {
				name = name,
				enabled = enabled,
				read_toggle = read_toggle,
				read_slider = readSlider,
				source = source,
				deadline = os.clock() + hold,
			}
		end
		return
	end
	activity.ongoing = phase ~= nil
	local title = tostring(name or "Toggle")
	if sliderEdit and activity.SliderEdit and readSlider and activity.Active and activity.Slider == readSlider
		and activity.Title == title and activity.ToggleState == enabled
	then
		if activity.RefreshSlider then
			activity.RefreshSlider()
		end
		return
	end
	if activity.Timer then
		task.cancel(activity.Timer)
		activity.Timer = nil
	end

	local animate = self.Animations.Enabled ~= false
	local continued = activity.Frame.Visible and not activity.Returning
	const bounce = animate and continued and activity.Active and not phase and not sliderEdit
		and activity.ToggleState ~= enabled
		and activity.toggle_source == (source or title)
	activity.toggle_source = source or title
	local brand = self.WatermarkContent
	activity.Slider = readSlider
	activity.SliderEdit = sliderEdit == true
	activity.Title = title
	activity.ToggleState = enabled
	activity.RefreshSlider = nil
	activity.Active = true
	activity.Returning = false
	activity.Revision += 1
	local revision = activity.Revision

	local function isCurrent()
		return not self.Destroyed and self.WatermarkEnabled and activity.Revision == revision
	end

	local labelWidth = math.ceil(estimate_text_width(title, activity.Name.TextSize))
	local panelWidth, panelHeight

	local function measure()
		local amountText, ratio, toggle_state
		const has_toggle = phase ~= nil or (readSlider == nil and read_toggle ~= nil)
		if phase then
			amountText = subtitle or (ongoing and "Ongoing" or "Done")
		elseif readSlider then
			amountText, ratio = readSlider()
		elseif read_toggle then
			local text
			toggle_state, text = read_toggle()
			if toggle_state then
				amountText = tostring(text or "option")
			end
		end
		local hasMeter = not has_toggle and amountText ~= nil
		const has_amount = amountText ~= nil
		const height = has_amount and watermarkMeterHeight or watermark_alert_height
		local rightInset = phase and watermarkSidePadding + 2 or (height - switch_height) / 2
		local amountWidth = 0
		if has_amount then
			const amount_size = Theme.TextSize - (has_toggle and 2 or 1)
			local measured = estimate_text_width(amountText, amount_size)
			amountWidth = math.clamp(math.ceil(measured) + 2, 24, phase and 420 or has_toggle and 300 or 140)
		end
		local trailingWidth = phase and watermark_loader_width + 14 or hasMeter and amountWidth + 6 + watermark_switch_space or watermark_switch_space
		const text_width = has_toggle and math.max(labelWidth, amountWidth) or labelWidth
		local minimum = hasMeter and 200 or 138
		local width = math.clamp(text_width + activity.MessageInset + rightInset + trailingWidth + 2, minimum, 480)
		width = math.min(math.max(width, self.WatermarkLastWidth), getWatermarkMaxWidth(self))
		-- Text only draws on whole pixels, so the left edge has to rest on one for the wave to line up with it.
		const anchor = panel.AnchorPoint.X
		const left = panel.AbsolutePosition.X + (panel.AbsoluteSize.X - width * GetFrameRenderScale(panel)) * anchor
		if math.abs(left - math.round(left)) > 0.25 then
			width += 1
		end
		return {
			Amount = amountText,
			Ratio = ratio,
			HasMeter = hasMeter,
			has_toggle = has_toggle,
			has_amount = has_amount,
			RightInset = rightInset,
			AmountWidth = amountWidth,
			TrailingWidth = trailingWidth,
			Width = width,
			Height = height,
			Offset = hasMeter and -8 or 0,
		}
	end

	local function resizeFor(layout, initial)
		local width = math.max(panelWidth or 0, layout.Width)
		if panelWidth == width and panelHeight == layout.Height then
			return
		end
		panelWidth, panelHeight = width, layout.Height
		setWatermarkShape(
			self,
			width,
			animate and (initial and 0.32 or 0.20) or 0,
			layout.Height,
			initial and bounce
		)
	end

	local initialLayout = measure()
	local show_layout
	-- The estimate is instant. The exact width can arrive a moment later.
	task.spawn(function()
		const exact = math.ceil(MeasureRenderedTextWidth(activity.Name, title) * 1.06)
		if exact > labelWidth and isCurrent() then
			labelWidth = exact
			initialLayout = measure()
			if show_layout then
				show_layout(initialLayout, false)
			end
		end
	end)

	local showsOutgoing = animate and activity.Frame.Visible and activity.Content.Visible
	local contentFade = Fades[activity.Content]
	local sameTitle = showsOutgoing and continued and activity.Name.Text == title
		and (not contentFade or contentFade.Show)
	local stateOnly = not phase and sameTitle and activity.State.Visible and not readSlider
		and activity.Amount.Visible == initialLayout.has_amount
		and (not initialLayout.has_amount or activity.Amount.Text == initialLayout.Amount)
	local sameMeter = sameTitle and initialLayout.HasMeter and activity.Meter.Visible
		and activity.MeterReader == readSlider and activity.MeterTitle == title
	local keepContent = stateOnly or sameMeter or (phase and sameTitle and activity.Amount.Visible and not activity.State.Visible and not activity.Meter.Visible)
	local startingWidth = activity.ShapeWidth or panel.Size.X.Offset
	local startingHeight = activity.ShapeHeight or panel.Size.Y.Offset
	local function present()
		if not isCurrent() then
			return
		end
		if showsOutgoing and not keepContent then
			animateWatermarkText(activity.Content, activity.Name, false, false)
		end
		activity.Name.Text = title

		local function render(layout, initial)
			const gear_on = layout.has_toggle and layout.has_amount
			activity.Frame.Size = UDim2.new(activity.Frame.Size.X, UDim.new(0, layout.Height))
			const title_offset = gear_on and -7 or layout.Offset
			activity.Name.Position = UDim2.new(activity.Name.Position.X, UDim.new(0, layout.Height * 0.5 + title_offset))
			if layout.has_amount then
				activity.Amount.Text = layout.Amount
				if gear_on then
					activity.Amount.AnchorPoint = Vector2.new(0, 0.5)
					activity.Amount.Position = UDim2.new(0, 0, 0.5, 8)
					activity.Amount.Size = UDim2.new(1, -layout.TrailingWidth, 0, 16)
					activity.Amount.TextXAlignment = Enum.TextXAlignment.Left
				else
					activity.Amount.AnchorPoint = Vector2.new(1, 0.5)
					-- Roblox draws this size one pixel lower than the name, so it moves up to share the name's baseline.
					activity.Amount.Position = UDim2.new(1, layout.HasMeter and -watermark_switch_space or 0, 0.5, layout.Offset - 1)
					activity.Amount.Size = UDim2.fromOffset(layout.AmountWidth, 20)
					activity.Amount.TextXAlignment = Enum.TextXAlignment.Right
				end
				activity.Amount.TextSize = Theme.TextSize - (gear_on and 2 or 1)
				self:Tag(activity.Amount, { TextColor3 = gear_on and "TextDim" or "TextBright" })
			end
			if layout.HasMeter then
				activity.MeterKey = enabled and "Highlight" or "TextDim"
				const new_meter = activity.MeterReader ~= readSlider or activity.MeterTitle ~= title
				if new_meter or activity.MeterRatio ~= layout.Ratio then
					if new_meter and animate then
						activity.Fill.Value = 0
					end
					activity.Energy = 1
					Tween(activity.Fill, { Value = layout.Ratio }, islandMotionInfo(animate and (new_meter and 0.42 or 0.11) or 0))
				end
				activity.MeterReader, activity.MeterTitle, activity.MeterRatio = readSlider, title, layout.Ratio
			else
				activity.MeterReader, activity.MeterTitle, activity.MeterRatio = nil, nil, nil
			end
			activity.State.Visible = not phase
			activity.Amount.Visible = layout.has_amount
			activity.Meter.Visible = layout.HasMeter
			activity.Loader.Visible = ongoing
			if ongoing or layout.HasMeter then
				activity.RunLines()
			end

			-- Measure the final text layout before revealing it, so it doesn't reflow during the spring.
			local width = math.max(panelWidth or 0, layout.Width)
			local contentWidth = math.max(0, width - activity.MessageInset - layout.RightInset)
			activity.Content.Size = UDim2.fromOffset(contentWidth, layout.Height)
			activity.Content.Position = UDim2.fromOffset(activity.MessageInset, layout.Height * 0.5)
			activity.Name.Size = UDim2.fromOffset(math.max(0, contentWidth - layout.TrailingWidth), layout.Height)
			resizeFor(layout, initial)
		end

		render(initialLayout, true)
		show_layout = render
		if activity.Done then
			const finished = phase == "done"
			Fade(activity.Done, finished, TweenInfo.new(finished and animate and 0.2 or 0), nil, true)
		end
		const function paint_name(on, info)
			TweenTheme(activity.Name, "TextColor3", on and "Accent" or "TextBright", info)
		end
		const function paint_wave(on, duration)
			Tween(activity.Wave, { Value = on and 1 or 0 }, islandMotionInfo(animate and duration or 0))
		end
		if phase then
			paint_name(false, sameTitle and EASE_FAST or TweenInfo.new(0))
			activity.Pulse("Highlight", 1)
		elseif sliderEdit then
			activity.Switch.Paint(enabled, TweenInfo.new(0))
			paint_name(enabled, TweenInfo.new(0))
			paint_wave(enabled, 0)
		else
			const switch = activity.Switch
			const function release()
				if isCurrent() then
					switch.Press(false)
				end
			end
			const function flip()
				if isCurrent() then
					const info = TweenInfo.new(animate and 0.28 or 0, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
					switch.Paint(enabled, info)
					paint_name(enabled, info)
					paint_wave(enabled, 0.45)
					-- The thumb stays squeezed while it travels, like a key tap in the menu.
					task.delay(animate and 0.12 or 0, release)
					activity.Pulse(enabled and "Highlight" or "TextDim", 1)
				end
			end
			if not animate then
				flip()
			elseif stateOnly or sameMeter then
				switch.Press(true)
				flip()
			else
				-- The switch shows its old side first, then flips once the island has opened.
				switch.Paint(not enabled, TweenInfo.new(0))
				paint_name(not enabled, TweenInfo.new(0))
				paint_wave(not enabled, 0)
				switch.Press(true)
				task.delay(0.12, flip)
			end
		end
		const halo = activity.halo
		if halo and not animate and activity.halo_sweep then
			self:_stop_island_glow()
		elseif halo and animate and not sliderEdit then
			if activity.halo_tween then
				activity.halo_tween:Cancel()
			end
			const gradient = activity.halo_gradient
			if activity.halo_sweep then
				activity.halo_sweep:Cancel()
			end
			if not halo.Enabled then
				gradient.Rotation = -110
			end
			self:Tag(halo, { Color = (phase or enabled) and "Highlight" or "TextDim" })
			halo.Enabled = true
			activity.halo_sweep = Tween(gradient, { Rotation = gradient.Rotation + 360 }, TweenInfo.new(0.60, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, ongoing and -1 or 0))
			const peak = Tween(halo, { Transparency = ongoing and 0.30 or enabled and 0.16 or 0.32 }, islandMotionInfo(0.09, islandFadeEase))
			activity.halo_tween = peak
			peak.Completed:Once(function(playback)
				if ongoing or playback ~= Enum.PlaybackState.Completed or activity.halo_tween ~= peak or not halo.Parent then
					return
				end
				const fade = Tween(halo, { Transparency = 1 }, islandMotionInfo(0.51, islandFadeEase))
				activity.halo_tween = fade
				fade.Completed:Once(function(status)
					if status == Enum.PlaybackState.Completed and activity.halo_tween == fade and halo.Parent then
						activity.halo_tween = nil
						activity.halo_sweep = nil
						halo.Enabled = false
					end
				end)
			end)
		end
		if not continued then
			Fade(activity.Frame, true, TweenInfo.new(0), nil, true)
		end
		if not keepContent then
			animateWatermarkText(activity.Content, activity.Name, true, animate)
		end

		if ongoing then
			return
		end

		local expiresAt = deadline or os.clock() + hold
		if readSlider then
			local pending = false
			activity.RefreshSlider = function()
				expiresAt = os.clock() + hold
				if pending then
					return
				end
				pending = true
				task.delay(1 / 30, function()
					pending = false
					if isCurrent() then
						render(measure(), false)
					end
				end)
			end
		end
		local function expire()
			activity.Timer = nil
			if not isCurrent() then
				return
			end
			local remaining = expiresAt - os.clock()
			if remaining > 0 then
				activity.Timer = task.delay(remaining, expire)
				return
			end
			const pending = activity.pending_toggle
			if pending and pending.deadline > os.clock() then
				activity.pending_toggle = nil
				activity.ongoing = false
				if self:ShowWatermarkToggle(
					pending.name, pending.enabled, pending.read_toggle, pending.read_slider,
					false, nil, nil, pending.deadline, pending.source
				) then
					return
				end
			end
			self:FinishWatermarkActivity(false)
		end
		activity.Timer = task.delay(math.max(0, expiresAt - os.clock()), expire)
	end

	-- Clear the previous label while the shell starts changing shape.
	local replaceContent = animate and not keepContent and (showsOutgoing or brand.Visible)
	if animate then
		local narrowing = showsOutgoing and (initialLayout.Width < startingWidth or initialLayout.Height < startingHeight)
		if narrowing then
			task.delay(0.04, function()
				if isCurrent() then
					resizeFor(initialLayout, true)
				end
			end)
		else
			resizeFor(initialLayout, true)
		end
	end

	if brand.Visible and (not animate or not Fades[brand] or Fades[brand].Show) then
		animateWatermarkText(brand, self.WatermarkBrand, false, animate)
	end
	if activity.outgoing then
		for _, old in activity.outgoing do
			old:Destroy()
		end
		activity.outgoing = nil
	end
	if replaceContent and showsOutgoing then
		const old_title = activity.Name:Clone()
		old_title.Parent = panel
		const old_content = activity.Content:Clone()
		old_content.Parent = activity.Frame
		const outgoing = { old_title, old_content }
		activity.outgoing = outgoing
		animateWatermarkText(old_content, old_title, false, true, function()
			for _, old in outgoing do
				old:Destroy()
			end
			if activity.outgoing == outgoing then
				activity.outgoing = nil
			end
		end)
	end
	present()
	return revision
end

function Library:BuildWatermarkParts(object)
	local options = object.Options or self.WatermarkOptions
	local parts = {}
	local ordered = type(options) == "table" and options or { options }
	local player = Players.LocalPlayer

	for _, raw in ordered do
		local option = string.lower(tostring(raw or ""))
		if self.WatermarkHiddenOptions[option] then
			continue
		end

		if option == "game" then
			parts[#parts + 1] = {
				Kind = "normal",
				Text = self:GetGameName(),
			}
		elseif option == "status" then
			local status = tostring(object.Status or "")
			if status ~= "" then
				parts[#parts + 1] = {
					Kind = "normal",
					Text = status,
				}
			end
		elseif option == "fps" then
			parts[#parts + 1] = {
				Kind = "fps",
				Text = tostring(math.max(0, math.floor((self.WatermarkFps or 0) + 0.5))) .. " fps",
			}
		elseif option == "ping" then
			parts[#parts + 1] = {
				Kind = "ping",
				Text = tostring(math.max(0, math.floor((self.WatermarkPing or 0) + 0.5))) .. " ms",
			}
		elseif option == "user" or option == "username" then
			parts[#parts + 1] = {
				Kind = "normal",
				Text = player and player.Name or "player",
			}
		elseif option == "time" then
			parts[#parts + 1] = {
				Kind = "normal",
				Text = os.date("%H:%M"),
			}
		end
	end

	return parts
end

function Library:RefreshWatermark()
	local object = self.WatermarkObject
	local panel = self.WatermarkPanel
	if not self.WatermarkEnabled or not object or not panel then
		return
	end

	const name = tostring(object.Name or "layer")
	local brand = name == "layer.app" and "layer" or name
	local brandLabel = self.WatermarkBrand
	local maxWidth = getWatermarkMaxWidth(self)
	local styledBrand = brand:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	if brand:sub(-4) == ".app" then
		local highlight = ToHex(Theme.Highlight):sub(1, 7)
		styledBrand = styledBrand:sub(1, -5) .. string.format('<font color="%s">.app</font>', highlight)
	end
	if brandLabel.Text ~= styledBrand then
		brandLabel.Text = styledBrand
	end
	local measured = self.brand_measure
	const face, size = brandLabel.FontFace, brandLabel.TextSize
	if not measured or measured.text ~= styledBrand or measured.face ~= face or measured.size ~= size then
		const width = MeasureRenderedTextWidth(brandLabel, brand, styledBrand)
		if self.WatermarkObject ~= object or self.WatermarkPanel ~= panel or not self.WatermarkEnabled or brandLabel.Text ~= styledBrand then
			return
		end
		measured = { text = styledBrand, face = face, size = size, width = width }
		self.brand_measure = measured
	end
	const brandWidth = measured.width
	local desiredGroupWidth = brand ~= "" and watermarkBrandInset + math.ceil(brandWidth) + 5 or watermarkLogoSize
	local fitWidth = desiredGroupWidth + 2 * watermarkIdlePadding
	local width = math.min(math.max(fitWidth, tonumber(self.WatermarkStaticWidth) or 0), maxWidth)
	local groupWidth = math.min(desiredGroupWidth, width - 2 * watermarkIdlePadding)
	local activity = self.WatermarkActivity
	local oldGroupWidth = self.WatermarkContent.Size.X.Offset
	brandLabel.TextTruncate = groupWidth < desiredGroupWidth and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None
	if oldGroupWidth ~= groupWidth then
		self.WatermarkContent.Size = UDim2.new(UDim.new(0, groupWidth), self.WatermarkContent.Size.Y)
	end

	self.WatermarkLastWidth = width
	if not activity.Active and not activity.Returning then
		-- Runs on every refresh, so the icon is sharp again after the island is moved or scaled.
		local resizing = activity.Resize ~= nil
		setWatermarkShape(self, width, resizing and self.Animations.Enabled ~= false and 0.18 or 0)
	end

	local parts = object.Auto and self:BuildWatermarkParts(object) or {}
	if not self.WatermarkEnabled or self.WatermarkObject ~= object then
		return
	end
	if not object.Auto and object.SubName ~= "" then
		parts[1] = { Kind = "normal", Text = object.SubName }
	end
	local values, samples = {}, {}
	for index, part in parts do
		values[index] = tostring(part.Text or "")
		samples[index] = part.Kind == "fps" and "888 fps"
			or part.Kind == "ping" and "888 ms"
			or values[index]
	end
	object.SubName = table.concat(values, " · ")
	self.WatermarkText.Text = object.SubName ~= ""
		and string.format('<font color="%s">%s</font>  ·  %s', AccentHex(), brand, object.SubName)
		or string.format('<font color="%s">%s</font>', AccentHex(), brand)

	local statsText = self.WatermarkStats
	local stats = statsText.Parent
	stats.Visible = object.SubName ~= ""
	if stats.Visible then
		if statsText.Text ~= object.SubName then
			statsText.Text = object.SubName
		end
		local sample = table.concat(samples, " · ")
		if sample ~= self.WatermarkStatsSample or self.stats_size ~= statsText.TextSize or self.stats_font ~= Theme.Font then
			self.stats_size = statsText.TextSize
			self.stats_font = Theme.Font
			self.WatermarkStatsSample = sample
			self.WatermarkStatsWidth = math.ceil(estimate_text_width(sample, statsText.TextSize)) + 32
		end
		stats.Size = placeWatermarkStats(self, stats, math.max(92, self.WatermarkStatsWidth))
	end
end

function Library:StartWatermarkUpdates()
	if self.WatermarkConnection then
		return
	end
	self.WatermarkFrames = 0
	self.WatermarkElapsed = 0
	self.WatermarkFps = 0
	self.WatermarkPing = 0
	local refreshElapsed = 0
	local rate = math.max(tonumber(self.WatermarkRefreshRate) or 0.1, 0.05)
	self.WatermarkConnection = RunService.PreRender:Connect(function(dt)
		if not self.WatermarkEnabled then
			return
		end
		dt = math.max(dt, 0)
		self.WatermarkFrames += 1
		self.WatermarkElapsed += dt
		refreshElapsed += dt
		if refreshElapsed >= rate then
			local object = self.WatermarkObject
			local options = object and object.Options or self.WatermarkOptions
			if self.WatermarkElapsed > 0 and self:HasWatermarkOption("Fps", options) then
				self.WatermarkFps = self.WatermarkFrames / self.WatermarkElapsed
			end
			self.WatermarkFrames = 0
			self.WatermarkElapsed = 0
			refreshElapsed = 0
			rate = math.max(tonumber(self.WatermarkRefreshRate) or 0.1, 0.05)
			if self:HasWatermarkOption("Ping", options) then
				local player = Players.LocalPlayer
				if player then
					local ok, ping = pcall(player.GetNetworkPing, player)
					if ok and type(ping) == "number" then
						self.WatermarkPing = ping * 1000
					end
				end
			end
			self:RefreshWatermark()
		end
	end)
end

function Library:StopWatermarkUpdates()
	if self.WatermarkConnection then
		self.WatermarkConnection:Disconnect()
		self.WatermarkConnection = nil
	end
end

function Library:Watermark(params)
	params = params or {}
	self:CreateWatermark(params)
	local object = self.WatermarkObject or {}
	object.Name = params.Name or params.name or object.Name or "layer"
	object.SubName = params.SubName or params.subname or object.SubName or ""
	object.Status = params.Status or params.status or object.Status or object.SubName or ""
	object.Options = params.Options or params.options or object.Options
	object.Auto = params.Auto ~= false and params.auto ~= false
	object.Items = {
		Frame = self.WatermarkPanel,
		Text = self.WatermarkText,
		Accent = self.WatermarkAccent,
	}
	self.WatermarkObject = object
	self.WatermarkStaticWidth = params.Width or params.width or self.WatermarkStaticWidth

	function object:SetText(value)
		self.Name = tostring(value or "")
		Library:RefreshWatermark()
		return self
	end

	function object:SetSubText(value)
		self.SubName = tostring(value or "")
		if not self.Auto then
			Library:RefreshWatermark()
		end
		return self
	end

	function object:SetStatus(value)
		self.Status = tostring(value or "")
		Library:RefreshWatermark()
		return self
	end

	function object:SetOptions(options)
		self.Options = options
		Library:RefreshWatermark()
		return self
	end

	function object:SetAuto(state)
		self.Auto = state ~= false
		Library:RefreshWatermark()
		return self
	end

	function object:SetVisibility(state)
		Library:SetWatermarkVisible(state)
		return self
	end

	function object:SetPosition(position)
		if typeof(position) == "UDim2" and Library.WatermarkPanel then
			Library.WatermarkPanel.Position = position
		end
		return self
	end

	function object:Refresh()
		Library:RefreshWatermark()
		return self
	end

	self:RefreshWatermark()
	return object
end

function Library:SetWatermarkVisible(state)
	state = state == true
	if state == self.WatermarkEnabled then
		if state then
			self:RefreshWatermark()
		end
		return state
	end
	self.WatermarkEnabled = state
	if state then
		if not self.WatermarkObject then
			self:Watermark({ Name = "layer", Status = "" })
		else
			self:CreateWatermark()
		end
		self:FinishWatermarkActivity(true)
		self.WatermarkGui.Enabled = true
		self:RefreshStandaloneScales()
		self:RefreshWatermark()
		self:StartWatermarkUpdates()
		local panel = self.WatermarkPanel
		local info = TweenInfo.new(0.18)
		if self.WatermarkActivity.LogoLayer then
			Fade(self.WatermarkActivity.LogoLayer, true, info)
		end
		Fade(panel, true, info)
	else
		self:StopWatermarkUpdates()
		if self.WatermarkPanel and self.WatermarkPanel.Visible then
			local panel = self.WatermarkPanel
			local info = TweenInfo.new(0.14)
			if self.WatermarkActivity.LogoLayer then
				Fade(self.WatermarkActivity.LogoLayer, false, info)
			end
			Fade(panel, false, info, function()
				if not self.WatermarkEnabled and self.WatermarkGui then
					self.WatermarkGui.Enabled = false
					self:FinishWatermarkActivity(true)
				end
			end)
		elseif self.WatermarkGui then
			self.WatermarkGui.Enabled = false
			self:FinishWatermarkActivity(true)
		end
	end
	return self.WatermarkEnabled
end

Library:OnRepaint(function()
	if Library.WatermarkEnabled then
		Library:RefreshWatermark()
	end
end)

function Library:cursor_hud()
	if self.Destroyed then
		return nil
	end
	if self.CursorHud then
		return self.CursorHud
	end

	local library = self
	local width, radius, inset = 280, 28, 14
	local avatar_size, identity_gap = 44, 12
	local header_top, title_height, subtitle_height = 14, 25, 19
	local header_height = header_top * 2 + avatar_size
	const meter_overlap = 9
	local name_x = inset + avatar_size + identity_gap
	local status_width = 66
	local header_width = width - name_x - inset
	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = MAX_DISPLAY_ORDER - 1,
		Enabled = false,
	})
	local card = New("Frame", {
		Size = UDim2.fromOffset(width, header_height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		Interactable = false,
		Parent = gui,
	})
	local fade_margin = 8
	local fade_group = New("CanvasGroup", {
		Size = UDim2.new(1, 2 * fade_margin, 1, 2 * fade_margin),
		Position = UDim2.fromOffset(-fade_margin, -fade_margin),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Interactable = false,
		Parent = card,
	})
	local viewport = New("Frame", {
		Size = UDim2.new(1, -2 * fade_margin, 1, -2 * fade_margin),
		Position = UDim2.fromOffset(fade_margin, fade_margin),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Interactable = false,
		Parent = fade_group,
	})
	local surface = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = viewport,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(surface, radius)
	local outline = New("Frame", {
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		BackgroundTransparency = 1,
		Active = false,
		Interactable = false,
		ZIndex = 4,
		Parent = surface,
	})
	Corner(outline, radius - 1)
	library:Tag(Stroke(outline, Theme.WindowBorder), { Color = "WindowBorder" })
	const glow = library:floating_glow(gui, outline, radius - 1, 0.05, 0.8)
	const masks = {}
	local face, mask_height
	local unavailable = editable_unavailable

	local function set_mask(height)
		const w, h = width + 12, height + 12
		if not masks[height] then
			const size = Vector2.new(w, h)
			const ok, bitmap = pcall(function()
				return game:GetService("AssetService"):CreateEditableImage({ Size = size })
			end)
			if not ok or not bitmap then
				unavailable = true
				return
			end
			const pixels = buffer.create(w * h * 4)
			for y = 6, h - 7 do
				const dy = math.max(0, math.abs(y + 0.5 - h / 2) - height / 2 + radius)
				buffer.fill(pixels, (y * w + 6 + radius) * 4, 255, (width - 2 * radius) * 4)
				for x = 0, radius - 1 do
					const dx = radius - x - 0.5
					const alpha = math.clamp(radius + 0.5 - math.sqrt(dx * dx + dy * dy), 0, 1)
					const pixel = 0xffffff + math.round(alpha * 255) * 0x1000000
					buffer.writeu32(pixels, (y * w + 6 + x) * 4, pixel)
					buffer.writeu32(pixels, (y * w + w - 7 - x) * 4, pixel)
				end
			end
			bitmap:WritePixelsBuffer(Vector2.zero, size, pixels)
			masks[height] = bitmap
		end
		if not face then
			face = New("ImageLabel", {
				Position = UDim2.fromOffset(-2, -2),
				Size = UDim2.new(1, 4, 1, 4),
				BackgroundTransparency = 1,
				ImageColor3 = Theme.Window,
				ThemeTag = { ImageColor3 = "Window" },
				ZIndex = 2,
				Parent = surface,
			})
		end
		face.ImageContent = Content.fromObject(masks[height])
	end
	local base_scale = library:GetInterfaceScale()
	local scale = New("UIScale", { Scale = base_scale, Parent = card })
	library:RegisterStandaloneScale(scale, 1, false, function(value)
		base_scale = value
	end)

	local content = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = viewport,
	})

	local avatar = New("ImageLabel", {
		Position = UDim2.fromOffset(inset, header_top),
		Size = UDim2.fromOffset(avatar_size, avatar_size),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = content,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(avatar, avatar_size / 2)

	local function caption(text, key, x, y, w, h, size, font, parent)
		local label = Label(parent or content, text, Theme[key], size, font)
		label.Position = UDim2.fromOffset(x, y)
		label.Size = UDim2.fromOffset(w, h)
		label.RichText = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
		Library:Tag(label, { TextColor3 = key })
		return label
	end

	local subtitle_y = header_top + title_height
	local name =
		caption("", "Accent", name_x, header_top, header_width, title_height, Theme.TextSize + 5, Theme.Font)
	local status =
		caption("", "TextDim", width - inset - status_width, header_top, status_width, title_height, Theme.TextSize)
	status.TextXAlignment = Enum.TextXAlignment.Right
	local username = caption("", "TextDim", name_x, subtitle_y, header_width, subtitle_height, Theme.TextSize)
	local info = caption("", "TextDim", name_x, subtitle_y, header_width, subtitle_height, Theme.TextSize)
	local skull = AttachIcon(content, "skull", Theme.Highlight, 12)
	if skull then
		skull.Visible = false
		skull.AnchorPoint = Vector2.new(0, 0.5)
		skull.ZIndex = 3
		library:Tag(skull, { ImageColor3 = "Highlight" })
	end
	local function make_meter(options)
		local row = New("Frame", {
			Size = UDim2.fromOffset(width, options.Height),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = content,
		})
		-- The number sits centered under the avatar and the line starts under the name.
		local amount = caption("", options.TextKey, inset - 6, 0, avatar_size + 12, options.Height, options.TextSize, Theme.Font, row)
		amount.TextXAlignment = Enum.TextXAlignment.Center

		const line = New("Frame", {
			Position = UDim2.fromOffset(name_x, 0),
			Size = UDim2.fromOffset(header_width, options.Height),
			BackgroundTransparency = 1,
			Parent = row,
		})
		return {
			Row = row,
			Amount = amount,
			Line = line,
			Options = options,
			Fill = New("NumberValue", { Value = 0, Parent = row }),
			Trail = New("NumberValue", { Value = 0, Parent = row }),
			Max = 100,
			Ratio = 0,
			Phase = 0,
			Energy = 0,
		}
	end

	local hp = make_meter({
		Height = 34, TextKey = "TextBright", TextSize = Theme.TextSize + 11,
		Key = "Highlight", Thickness = 6, Amplitude = 3.2, Wavelength = 30,
	})
	local armor = make_meter({
		Height = 20, TextKey = "TextDim", TextSize = Theme.TextSize + 1,
		Key = "TextDim", Thickness = 4, Amplitude = 0, Wavelength = 30,
	})

	-- Plain bars for games that do not allow editable images.
	const function draw_plain_line(meter)
		if not meter.Bars then
			meter.Bars = {}
			for index, key in { "Track", "Danger", meter.Options.Key } do
				const bar = New("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					BackgroundColor3 = Theme[key],
					BorderSizePixel = 0,
					ZIndex = index,
					Parent = meter.Line,
					ThemeTag = { BackgroundColor3 = key },
				})
				Corner(bar, meter.Options.Thickness / 2)
				meter.Bars[index] = bar
			end
		end
		for index, value in { 1, meter.Trail.Value, meter.Fill.Value } do
			meter.Bars[index].Size = UDim2.new(value, 0, 0, meter.Options.Thickness)
			meter.Bars[index].Visible = value > 0
		end
	end

	const function draw_line(meter, dt)
		if not meter.Row.Visible then
			return
		end
		if meter.Plain then
			draw_plain_line(meter)
			return
		end
		const options, area = meter.Options, meter.Line.AbsoluteSize
		if area.X < 1 or area.Y < 1 then
			return
		end
		const scale = area.X / header_width
		-- A hit makes the wave taller and faster for a moment, then it settles again.
		meter.Energy *= math.exp(-4 * dt)
		if Library.Animations.Enabled ~= false and not GuiService.ReducedMotionEnabled then
			meter.Phase = (meter.Phase + dt * (2.6 + 9 * meter.Energy)) % (2 * math.pi)
		end
		const fill, trail = meter.Fill.Value, math.max(meter.Trail.Value, meter.Fill.Value)
		const thickness = options.Thickness * scale
		const amplitude = options.Amplitude * scale * (1 + 0.9 * meter.Energy)
		const wavelength = options.Wavelength * scale
		const from, to = thickness * 0.5 + 0.5, area.X - thickness * 0.5 - 0.5
		const length = to - from
		meter.Canvas = meter.Canvas or wave_canvas(meter.Line)
		meter.Plain = not meter.Canvas(function(pixels, w, h)
			const rest = trail > 0 and from + length * trail + thickness + 4 * scale or from
			if rest <= to then
				draw_wave(pixels, w, h, rest, to, thickness, Theme.Track, 0, wavelength, 0)
			end
			if trail > fill then
				draw_wave(pixels, w, h, from, from + length * trail, thickness, Theme.Danger, amplitude, wavelength, meter.Phase)
			end
			if fill > 0 then
				-- The last few pixels thin out, so an emptied line fades from its own center.
				const weight = math.min(1, fill * length / thickness + 0.25)
				draw_wave(pixels, w, h, from, from + length * fill, thickness * weight, Theme[options.Key], amplitude, wavelength, meter.Phase)
			end
		end)
	end
	local meter_info = TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local trail_info = TweenInfo.new(0.42, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, 0.14)

	local function move_meter_trail(meter, previous_ratio)
		if meter.LossTween then
			meter.LossTween:Cancel()
			meter.LossTween = nil
		end
		if previous_ratio == nil then
			meter.Trail.Value = 0
			return
		end

		meter.Trail.Value = math.max(meter.Trail.Value, previous_ratio, meter.Fill.Value)
		meter.LossTween = TweenService:Create(meter.Trail, trail_info, { Value = meter.Ratio })
		meter.LossTween:Play()
	end

	local function move_damage_trail()
		move_meter_trail(hp)
		move_meter_trail(armor)
	end

	local function move_meter(meter, animate)
		if meter.Tween then
			meter.Tween:Cancel()
			meter.Tween = nil
		end
		if animate and Library.Animations.Enabled ~= false and meter.Fill.Value ~= meter.Ratio then
			meter.Tween = TweenService:Create(meter.Fill, meter_info, { Value = meter.Ratio })
			meter.Tween:Play()
		else
			meter.Fill.Value = meter.Ratio
		end
	end

	local function set_meter(meter, value, max, same_target)
		local previous, previousMax, previous_ratio = meter.Value, meter.Max, meter.Ratio
		if same_target == false then
			move_meter_trail(meter)
		end
		if value ~= nil then
			meter.Value = type(value) == "number" and value == value and math.abs(value) < math.huge and value or nil
		end
		if type(max) == "number" and max > 0 and max < math.huge then
			meter.Max = max
		end
		local current = meter.Value
		local animate = gui.Enabled and current ~= nil and same_target ~= false and Library.Animations.Enabled ~= false
		local readout = current and string.format("%.0f", math.round(current)) or ""
		if meter.Amount.Text ~= readout then
			meter.Amount.Text = readout
			-- Long numbers shrink to stay under the avatar.
			meter.Amount.TextSize = math.min(meter.Options.TextSize, math.floor(108 / math.max(#readout, 1)))
		end
		if current == previous and meter.Max == previousMax then
			if same_target == false then
				move_meter(meter, false)
			end
			return
		end
		meter.Row.Visible = current ~= nil
		meter.Ratio = current and math.clamp(current / meter.Max, 0, 1) or 0
		local loss = animate and previous ~= nil and current < previous and meter.Ratio < previous_ratio
		if loss then
			glow:pulse(1.6)
			meter.Energy = 1
			move_meter_trail(meter, previous_ratio)
		elseif previous_ratio ~= meter.Ratio or current == nil then
			move_meter_trail(meter)
		end
		move_meter(meter, animate)
		if meter == hp then
			glow:lean_to(meter.Ratio - 0.5)
		end
	end

	local function layout_header()
		local has_username, has_info = username.Text ~= "", info.Text ~= ""
		local has_status = status.Text ~= ""
		local skull_inset = skull and skull.Visible and 18 or 0
		local top_reserved = has_status and status_width + 8 or 0
		local has_second_line = has_username or has_info
		local name_y = has_second_line and header_top or header_top + math.floor((avatar_size - title_height) / 2)
		name.Position = UDim2.fromOffset(name_x + skull_inset, name_y)
		name.Size = UDim2.fromOffset(header_width - skull_inset - top_reserved, title_height)
		status.Position = UDim2.fromOffset(width - inset - status_width, name_y)
		if skull then
			skull.Position = UDim2.fromOffset(name_x, name_y + math.round(title_height / 2) + 1)
		end
		local info_width = has_username and has_info and math.round(header_width * 0.37) or header_width
		username.Size = UDim2.fromOffset(
			has_username and has_info and header_width - info_width - 6 or header_width,
			subtitle_height
		)
		info.Position = UDim2.fromOffset(has_username and name_x + header_width - info_width or name_x, subtitle_y)
		info.Size = UDim2.fromOffset(info_width, subtitle_height)
		info.TextXAlignment = has_username and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	end

	local function layout_card()
		layout_header()
		local height = header_height
		for _, meter in { hp, armor } do
			if meter.Row.Visible then
				meter.Row.Position = UDim2.fromOffset(0, height - meter_overlap)
				height += meter.Options.Height
			end
		end
		local size = UDim2.fromOffset(width, height)
		if card.Size ~= size then
			card.Size = size
		end
	end

	local hud = { Instance = card, Visible = false }
	local flipX, flipY = false, false

	local followConnection, fade, destroyed
	local pendingUpdate, updateQueued
	local currentPosition
	local last_center, last_size, last_image
	local function follow(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local mouse, viewport = UserInputService:GetMouseLocation(), camera.ViewportSize
		local size = Vector2.new(width, card.Size.Y.Offset) * base_scale
		local maxX = math.max(8, viewport.X - size.X - 8)
		local maxY = math.max(8, viewport.Y - size.Y - 8)
		flipX = mouse.X + 18 > maxX - (flipX and 24 or 0)
		flipY = mouse.Y + 18 > maxY - (flipY and 24 or 0)
		local x = mouse.X + (flipX and -size.X - 18 or 18)
		local y = mouse.Y + (flipY and -size.Y - 18 or 18)
		local target = Vector2.new(math.clamp(x, 8, maxX), math.clamp(y, 8, maxY))
		if currentPosition and dt then
			local eased = currentPosition:Lerp(target, 1 - math.exp(-22 * dt))
			currentPosition = Vector2.new(math.clamp(eased.X, 8, maxX), math.clamp(eased.Y, 8, maxY))
		else
			currentPosition = target
		end
		local slide = 32 * fade_group.GroupTransparency
		local y = math.min(currentPosition.Y + slide, maxY)
		const position = UDim2.fromOffset(math.round(currentPosition.X), math.round(y))
		if card.Position ~= position then
			card.Position = position
		end

		const top = Vector2.new(currentPosition.X, y)
		const offset = top - Vector2.new(position.X.Offset, position.Y.Offset)
		const origin = surface.AbsolutePosition
		const center = origin + surface.AbsoluteSize * 0.5 + offset
		const height = card.Size.Y.Offset
		if center == last_center and size == last_size and avatar.Image == last_image and height == mask_height then
			return
		end
		last_center, last_size, last_image = center, size, avatar.Image
		if height ~= mask_height then
			if not unavailable then
				set_mask(height)
			end
			mask_height = height
			surface.BackgroundTransparency = unavailable and 0 or 1
			if unavailable and face then
				face.Visible = false
			end
		end
		if not unavailable then
			const middle = Vector2.new(width + 12, height + 12) * 0.5
			face.ImageRectOffset = middle + (face.AbsolutePosition - center) / base_scale
			face.ImageRectSize = face.AbsoluteSize / base_scale
		end
		if avatar.Image:find("rbxthumb://type=AvatarHeadShot", 1, true) and avatar.Image:find("&w=150&h=150", 1, true) then
			const crop = Vector2.one - offset
			const ratio = 150 / (math.max(avatar.AbsoluteSize.X, avatar.AbsoluteSize.Y) + 2)
			avatar.ImageRectOffset = crop * ratio
			avatar.ImageRectSize = avatar.AbsoluteSize * ratio
		elseif avatar.ImageRectSize ~= Vector2.zero then
			avatar.ImageRectOffset = Vector2.zero
			avatar.ImageRectSize = Vector2.zero
		end
	end

	local function stopFollowing()
		if followConnection then
			followConnection:Disconnect()
			followConnection = nil
		end
		gui.Enabled = false
		currentPosition = nil
		flipX, flipY = false, false
	end

	local identity_name = { Object = name, Value = "Text", Alpha = "TextTransparency", Target = "" }
	local identity_avatar = { Object = avatar, Value = "Image", Alpha = "ImageTransparency", Target = "" }
	local identity_username = { Object = username, Value = "Text", Alpha = "TextTransparency", Target = "" }
	local target_player, target_character, target_humanoid, target_effects
	local player_removing_connection
	local leaving_players = setmetatable({}, { __mode = "k" })

	local function is_departed_player(player)
		return typeof(player) == "Instance"
			and player:IsA("Player")
			and (leaving_players[player] or player.Parent ~= Players)
	end
	local armor_value, max_armor_value
	local character_connection
	local source_connections = {}
	local watching_sources = false
	local reported_character
	local meter_player, meter_character
	local target_dead = false
	local displayed_name = ""

	local function render_name()
		name.RichText = target_dead
		if target_dead and displayed_name ~= "" then
			local escaped = displayed_name:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
			name.Text = "<s>" .. escaped .. "</s>"
		else
			name.Text = displayed_name
		end
	end

	local function refresh_target_state()
		local dead = target_humanoid ~= nil and target_humanoid.Health <= 0
		if target_dead ~= dead then
			target_dead = dead
			local name_color = dead and "TextDim" or "Accent"
			name.TextColor3 = Theme[name_color]
			library:Tag(name, { TextColor3 = name_color })
			render_name()
			if skull then
				local skull_color = dead and "Danger" or "Highlight"
				skull.ImageColor3 = Theme[skull_color]
				library:Tag(skull, { ImageColor3 = skull_color })
			end
		end
		if skull and skull.Visible ~= dead then
			skull.Visible = dead
			layout_header()
		end
	end

	local function refresh_meters()
		local had_hp, had_armor = hp.Row.Visible, armor.Row.Visible
		local use_reported = reported_character == target_character
		local reported_hp = use_reported and hp.Reported
		local reported_armor = use_reported and armor.Reported
		local health = reported_hp
		local protection = reported_armor
		if target_humanoid and (not use_reported or hp.Reported ~= false) then
			health = target_humanoid.Health
		end
		if armor_value and (not use_reported or armor.Reported ~= false) then
			protection = armor_value.Value
		end
		local same_target = meter_player == target_player and meter_character == target_character
		meter_player, meter_character = target_player, target_character
		set_meter(
			hp,
			health or false,
			(target_humanoid and target_humanoid.MaxHealth) or hp.ReportedMax or 100,
			same_target
		)
		set_meter(
			armor,
			protection or false,
			(max_armor_value and max_armor_value.Value) or armor.ReportedMax or 100,
			same_target
		)
		if hp.Row.Visible ~= had_hp or armor.Row.Visible ~= had_armor then
			layout_card()
		end
	end

	local function refresh_health()
		refresh_target_state()
		refresh_meters()
	end

	local function numeric_child(parent, key)
		local value = parent and parent:FindFirstChild(key)
		if value and (value:IsA("NumberValue") or value:IsA("IntValue")) then
			return value
		end
		return nil
	end

	local function disconnect_sources()
		for _, connection in source_connections do
			connection:Disconnect()
		end
		table.clear(source_connections)
		watching_sources = false
	end

	local function watch_target_character()
		local character = target_player and target_player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local effects = character and character:FindFirstChild("BodyEffects")
		local protection = numeric_child(effects, "Armor")
		local max_protection = numeric_child(effects, "MaxArmor")
		local should_watch = hud.Visible and character ~= nil
		if
			target_character ~= character
			or target_humanoid ~= humanoid
			or target_effects ~= effects
			or armor_value ~= protection
			or max_armor_value ~= max_protection
			or watching_sources ~= should_watch
		then
			disconnect_sources()
			target_character, target_humanoid, target_effects = character, humanoid, effects
			armor_value, max_armor_value = protection, max_protection
			if should_watch then
				watching_sources = true
				table.insert(source_connections, character.ChildAdded:Connect(watch_target_character))
				table.insert(source_connections, character.ChildRemoved:Connect(watch_target_character))
				if effects then
					table.insert(source_connections, effects.ChildAdded:Connect(watch_target_character))
					table.insert(source_connections, effects.ChildRemoved:Connect(watch_target_character))
				end
				if humanoid then
					table.insert(
						source_connections,
						humanoid:GetPropertyChangedSignal("Health"):Connect(refresh_health)
					)
					table.insert(
						source_connections,
						humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh_meters)
					)
				end
				if protection then
					table.insert(
						source_connections,
						protection:GetPropertyChangedSignal("Value"):Connect(refresh_meters)
					)
				end
				if max_protection then
					table.insert(
						source_connections,
						max_protection:GetPropertyChangedSignal("Value"):Connect(refresh_meters)
					)
				end
			end
		end
		refresh_health()
	end

	local function stop_watching_target()
		if character_connection then
			character_connection:Disconnect()
		end
		character_connection = nil
		disconnect_sources()
	end

	local function watch_target()
		if hud.Visible and target_player and not character_connection then
			character_connection = target_player:GetPropertyChangedSignal("Character"):Connect(watch_target_character)
		end
		watch_target_character()
	end

	local function apply_identity(field, value)
		if field == identity_name then
			displayed_name = value
			render_name()
		else
			field.Object[field.Value] = value
			if field == identity_username then
				layout_header()
			end
		end
	end

	local function change_identity(field, value)
		if field.Target == value then
			return
		end
		field.Target = value
		local object = field.Object
		local alpha = field.Alpha
		if gui.Enabled and Library.Animations.Enabled ~= false and field.FadingOut then
			return
		end
		if field.Tween then
			local previous = field.Tween
			field.Tween = nil
			previous:Cancel()
		end
		if not gui.Enabled or Library.Animations.Enabled == false then
			field.FadingOut = false
			apply_identity(field, value)
			object[alpha] = 0
			return
		end

		local function fade_in()
			field.FadingOut = false
			apply_identity(field, field.Target)
			field.Tween =
				TweenService:Create(object, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					[alpha] = 0,
				})
			field.Tween:Play()
		end

		if object[field.Value] == "" then
			object[alpha] = 1
			fade_in()
			return
		end
		field.FadingOut = true
		local tween =
			TweenService:Create(object, TweenInfo.new(0.075, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				[alpha] = 1,
			})
		field.Tween = tween
		tween.Completed:Once(function(state)
			if field.Tween == tween and state == Enum.PlaybackState.Completed and not destroyed then
				fade_in()
			end
		end)
		tween:Play()
	end

	local mode_requested = false
	local clear_pending = false
	local clear_revision = 0
	local awaiting_identity = false

	local function reset_content()
		clear_pending = false
		for _, field in { identity_name, identity_avatar, identity_username } do
			local tween = field.Tween
			field.Tween, field.FadingOut, field.Target = nil, false, ""
			if tween then
				tween:Cancel()
			end
			apply_identity(field, "")
			field.Object[field.Alpha] = 0
		end
		status.Text, info.Text = "", ""
		library:Tag(status, { TextColor3 = "TextDim" })
		status.TextColor3 = Theme.TextDim
		for _, meter in { hp, armor } do
			meter.Reported, meter.ReportedMax = nil, nil
			set_meter(meter, false, 100)
		end
		refresh_target_state()
		layout_card()
	end

	local function finish_hide()
		stopFollowing()
		move_damage_trail()
		if clear_pending then
			reset_content()
		end
	end

	local line_time = 0
	local function render_transition(dt)
		local transition = fade
		if transition then
			if transition.AwaitFirstFrame then
				local camera = workspace.CurrentCamera
				if camera and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
					follow()
					draw_line(hp, 0)
					draw_line(armor, 0)
					transition.AwaitFirstFrame = false
				end
				return
			end
			transition.Elapsed += dt
			local t = math.min(transition.Elapsed / transition.Duration, 1)
			const eased = (1 - 2 ^ (-10 * t)) / (1 - 2 ^ -10)
			fade_group.GroupTransparency = transition.FromAlpha + (transition.ToAlpha - transition.FromAlpha) * eased
			if t == 1 then
				fade = nil
				if not hud.Visible then
					finish_hide()
					return
				end
			end
		end
		follow(dt)
		-- Sixty redraws a second are enough, even when the game runs faster.
		line_time += dt
		if line_time >= 1 / 65 then
			draw_line(hp, line_time)
			draw_line(armor, line_time)
			line_time = 0
		end
	end

	local function sync_visibility()
		local has_content = identity_name.Target ~= ""
			or identity_username.Target ~= ""
			or identity_avatar.Target ~= ""
			or status.Text ~= ""
			or info.Text ~= ""
			or hp.Row.Visible
			or armor.Row.Visible
			or (skull ~= nil and skull.Visible)
		local visible = mode_requested and not clear_pending and has_content
		if hud.Visible == visible then
			return
		end
		local fresh_show = visible and not gui.Enabled
		hud.Visible = visible
		if visible then
			watch_target()
		else
			stop_watching_target()
		end

		if fresh_show then
			fade_group.GroupTransparency = 1
		end
		local target_alpha = visible and 0 or 1
		local start_alpha = fade_group.GroupTransparency
		local distance = math.abs(target_alpha - start_alpha)
		local duration = Library.Animations.Enabled == false and 0
			or (visible and 0.45 or 0.35) * math.sqrt(distance)
		if duration > 0 then
			fade = {
				Elapsed = 0,
				Duration = duration,
				FromAlpha = start_alpha,
				ToAlpha = target_alpha,
				-- The first render delta can include time before this GUI existed.
				AwaitFirstFrame = fresh_show,
			}
		else
			fade = nil
			fade_group.GroupTransparency = target_alpha
			if not visible then
				finish_hide()
				return
			end
		end

		if visible then
			if fresh_show or duration == 0 then
				follow()
			end
			gui.Enabled = true
			followConnection = followConnection or RunService.RenderStepped:Connect(render_transition)
		end
	end

	function hud:mode(visible)
		if destroyed then
			return self
		end
		mode_requested = visible == true
		if not mode_requested then
			pendingUpdate = nil
		end
		sync_visibility()
		return self
	end

	function hud:clear()
		if destroyed then
			return self
		end
		clear_revision += 1
		clear_pending = true
		awaiting_identity = awaiting_identity or target_player ~= nil
		pendingUpdate = nil
		stop_watching_target()
		target_player, target_character, target_humanoid, target_effects = nil, nil, nil, nil
		meter_player, meter_character = nil, nil
		armor_value, max_armor_value, reported_character = nil, nil, nil

		if self.Visible then
			sync_visibility()
		elseif not fade then
			reset_content()
		end
		return self
	end

	function hud:update(data)
		if destroyed or type(data) ~= "table" then
			return self
		end
		local player = data.Player
		if player == false then
			return self:clear()
		end
		if is_departed_player(player) then
			return self
		end
		local validPlayer = typeof(player) == "Instance" and player:IsA("Player")
		if awaiting_identity then
			-- A partial update cannot reopen the HUD for a player that was cleared.
			local id = tonumber(data.UserId)
			local has_identity = validPlayer
				or (id and id > 0 and id % 1 == 0)
				or (data.Name and data.Name ~= "")
				or (data.Username and data.Username ~= "")
				or (type(data.Image) == "string" and data.Image ~= "")
			if not has_identity then
				return self
			end
			awaiting_identity = false
		end
		if clear_pending then
			reset_content()
		end
		if data.Name ~= nil or validPlayer then
			local value = data.Name
			if value == nil then
				value = player.DisplayName
			end
			value = value == false and "" or tostring(value)
			change_identity(identity_name, value)
		end
		if data.Username ~= nil or player ~= nil then
			local value = data.Username
			if value == nil then
				value = validPlayer and player.Name or ""
			end
			value = value == false and "" or tostring(value)
			if value ~= "" and string.sub(value, 1, 1) ~= "@" then
				value = "@" .. value
			end
			change_identity(identity_username, value)
		end
		if data.Image ~= nil or player ~= nil or data.UserId ~= nil then
			local id = tonumber(data.UserId) or (validPlayer and player.UserId)
			local image = data.Image
			if image == nil and id and id > 0 and id % 1 == 0 then
				image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", id)
			end
			if type(image) ~= "string" then
				image = ""
			end
			change_identity(identity_avatar, image)
		end
		if data.Status ~= nil then
			local value = data.Status == false and "" or tostring(data.Status)
			if status.Text ~= value then
				status.Text = value
			end
		end
		if typeof(data.StatusColor) == "Color3" then
			library:Tag(status, { TextColor3 = false })
			status.TextColor3 = data.StatusColor
		elseif data.StatusColor == false then
			library:Tag(status, { TextColor3 = "TextDim" })
			status.TextColor3 = Theme.TextDim
		end
		if data.Info ~= nil then
			local value = data.Info == false and "" or tostring(data.Info)
			if info.Text ~= value then
				info.Text = value
			end
		end
		local previous_player = target_player
		if player ~= nil then
			local selected = validPlayer and player or nil
			if target_player ~= selected then
				stop_watching_target()
				target_player = selected
			end
		end
		local character = target_player and target_player.Character
		if previous_player ~= target_player or reported_character ~= character then
			hp.Reported, armor.Reported = nil, nil
			hp.ReportedMax, armor.ReportedMax = nil, nil
		end
		reported_character = character
		if data.Health ~= nil then
			hp.Reported = data.Health
		end
		if data.Armor ~= nil then
			armor.Reported = data.Armor
		end
		if type(data.MaxHealth) == "number" and data.MaxHealth > 0 and data.MaxHealth < math.huge then
			hp.ReportedMax = data.MaxHealth
		end
		if type(data.MaxArmor) == "number" and data.MaxArmor > 0 and data.MaxArmor < math.huge then
			armor.ReportedMax = data.MaxArmor
		end
		watch_target()
		layout_card()
		sync_visibility()
		return self
	end

	function hud:show(data)
		if type(data) == "table" and is_departed_player(data.Player) then
			return self
		end
		self:update(data)
		return self:mode(true)
	end

	function hud:queue(data)
		if destroyed or (type(data) ~= "table" and type(data) ~= "function") then
			return self
		end
		pendingUpdate = data
		if updateQueued then
			return self
		end
		updateQueued = true
		if
			not library:_QueueTransientFeedback(function()
				local update = pendingUpdate
				pendingUpdate, updateQueued = nil, false
				if destroyed or not update then
					return
				end
				local revision = clear_revision
				if type(update) == "function" then
					update = update()
				end
				if type(update) == "table" and not destroyed and revision == clear_revision then
					hud:show(update)
				end
			end)
		then
			pendingUpdate, updateQueued = nil, false
		end
		return self
	end

	function hud:hide()
		return self:mode(false)
	end

	function hud:destroy()
		if destroyed then
			return
		end
		destroyed = true
		player_removing_connection:Disconnect()
		pendingUpdate = nil
		self.Visible = false
		move_damage_trail()
		stop_watching_target()
		stopFollowing()
		move_damage_trail()
		fade = nil
		for _, field in { identity_name, identity_avatar, identity_username } do
			if field.Tween then
				field.Tween:Cancel()
			end
		end
		for _, meter in { hp, armor } do
			if meter.Tween then
				meter.Tween:Cancel()
			end
		end
		gui:Destroy()
		for _, bitmap in masks do
			bitmap:Destroy()
		end
		if library.CursorHud == self then
			library.CursorHud = nil
		end
	end

	hud.Set = hud.update
	hud.Update = hud.update
	hud.set_visible = hud.mode
	hud.SetVisible = hud.mode
	hud.Show = hud.show
	hud.Queue = hud.queue
	hud.Hide = hud.hide
	hud.Destroy = hud.destroy

	player_removing_connection = Players.PlayerRemoving:Connect(function(player)
		leaving_players[player] = true
		if player == target_player then
			hud:clear()
		end
	end)

	ParentGui(gui)
	self.CursorHud = hud
	return hud
end

Library.CursorHUD = Library.cursor_hud

Library.CursorEnabled = false
-- Compatibility with scripts using the former cursor API.
function Library:SetCursor() return false end
function Library:CreateCursor() return nil end
function Library:Cursor() return nil end
function Library:RefreshCursor() end

Library.PlayerRelations = Library.PlayerRelations or {}

local PLAYER_RELATIONS = {
	neutral = true,
	friendly = true,
	enemy = true,
}

local LEGACY_PLAYER_RELATIONS_FILE = "layer_player_relations.json"
local PLAYER_RELATIONS_FILE = LayerWorkspacePath(LEGACY_PLAYER_RELATIONS_FILE)

local function LoadPlayerRelations()
	local raw = Library.FileSystem:Read(PLAYER_RELATIONS_FILE)
	local migrate = raw == nil
	if migrate then
		raw = Library.FileSystem:Read(LEGACY_PLAYER_RELATIONS_FILE)
	end
	if type(raw) ~= "string" then
		return
	end
	local ok, saved = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(saved) ~= "table" then
		return
	end

	for key, relation in saved do
		local id = tonumber(key)
		if id and id > 0 and id % 1 == 0 and (relation == "friendly" or relation == "enemy") then
			Library.PlayerRelations[id] = relation
		end
	end
	return migrate
end

local playerRelationsSaving, playerRelationsDirty = false, false
local function SavePlayerRelations(library)
	playerRelationsDirty = true
	if playerRelationsSaving then
		return
	end
	playerRelationsSaving = true

	repeat
		playerRelationsDirty = false
		local saved = {}
		for id, relation in library.PlayerRelations do
			if type(id) == "number" and id > 0 and id % 1 == 0 and (relation == "friendly" or relation == "enemy") then
				saved[tostring(id)] = relation
			end
		end
		library.FileSystem:Write(PLAYER_RELATIONS_FILE, HttpService:JSONEncode(saved))
	until not playerRelationsDirty

	playerRelationsSaving = false
end

local function ResolvePlayerSubject(subject)
	if typeof(subject) == "Instance" and subject:IsA("Player") then
		return subject
	end

	local asNumber = tonumber(subject)
	for _, player in Players:GetPlayers() do
		if asNumber and player.UserId == asNumber then
			return player
		end
		if type(subject) == "string" then
			local query = string.lower(subject)
			if string.lower(player.Name) == query or string.lower(player.DisplayName) == query then
				return player
			end
		end
	end
	return nil
end

local function PlayerRelationKey(subject)
	local player = ResolvePlayerSubject(subject)
	if player then
		return player.UserId, player
	end
	local id = tonumber(subject)
	if id then
		return id, nil
	end
	return nil, nil
end

function Library:GetPlayerRelation(subject)
	local id = PlayerRelationKey(subject)
	if not id then
		return "neutral"
	end
	local relation = self.PlayerRelations[id]
	return PLAYER_RELATIONS[relation] and relation or "neutral"
end

Library.GetPlayerStatus = Library.GetPlayerRelation

function Library:SetPlayerRelation(subject, relation)
	local id, player = PlayerRelationKey(subject)
	if not id then
		return false
	end
	relation = string.lower(tostring(relation or "neutral"))
	if not PLAYER_RELATIONS[relation] then
		return false
	end

	local savedRelation = relation ~= "neutral" and relation or nil
	if self.PlayerRelations[id] ~= savedRelation then
		self.PlayerRelations[id] = savedRelation
		SavePlayerRelations(self)
	end

	if self.PlayerMenuApi and self.PlayerMenuApi.RefreshRelation then
		self.PlayerMenuApi:RefreshRelation(player or id)
	end
	return relation
end

function Library:IsFriendly(subject)
	return self:GetPlayerRelation(subject) == "friendly"
end

function Library:IsEnemy(subject)
	return self:GetPlayerRelation(subject) == "enemy"
end

function Library:IsNeutral(subject)
	return self:GetPlayerRelation(subject) == "neutral"
end

function Library:GetPlayersByRelation(relation)
	relation = string.lower(tostring(relation or "neutral"))
	if not PLAYER_RELATIONS[relation] then
		return {}
	end
	local found = {}
	for _, player in Players:GetPlayers() do
		if self:GetPlayerRelation(player) == relation then
			table.insert(found, player)
		end
	end
	return found
end

function Library:PlayerMenu(opts)
	if self.PlayerMenuApi then
		return self.PlayerMenuApi
	end
	opts = opts or {}

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		AutoLocalize = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = MAX_DISPLAY_ORDER - 1,
		Enabled = false,
	})
	ParentGui(gui)

	local width = opts.Width or 384
	local height = opts.Height or 500
	local main = New("Frame", {
		Visible = false,
		Size = UDim2.fromOffset(width, height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = opts.Position or UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		Active = true,
		ClipsDescendants = true,
		Parent = gui,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(main, 24)
	Stroke(main, Theme.WindowBorder)
	const atmosphere = Library:atmosphere(main, 24)
	Track(gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		atmosphere:play(gui.Enabled)
	end))
	local mainScale = New("UIScale", { Scale = 1, Parent = main })
	Library:RegisterStandaloneScale(mainScale, 1, false)
	local visibilityTicket = 0
	local visibility_group, visibility_canvas, visibility_size_connection, visibility_slide_connection
	local function cancelPlayerMenuVisibility()
		if visibility_canvas then
			CancelNativeGroupTween(visibility_canvas)
		end
	end

	local function finish_player_fade(show)
		local group = visibility_group
		main.Visible = show
		main.Interactable = show
		if group then
			visibility_group = nil
			visibility_canvas = nil
			if visibility_size_connection then
				visibility_size_connection:Disconnect()
				visibility_size_connection = nil
			end
			visibility_slide_connection:Disconnect()
			visibility_slide_connection = nil
			main.Position = group.Position
			main.Parent = gui
			group:Destroy()
		end
	end

	local function fade_player_menu(show, info, on_complete)
		const ticket = visibilityTicket
		local function finish()
			if ticket ~= visibilityTicket or Library.Destroyed or not gui.Parent then
				return
			end
			finish_player_fade(show)
			if on_complete then
				on_complete()
			end
		end
		if info.Time <= 0 or (not show and not main.Visible) then
			finish()
			return
		end

		if not visibility_group then
			local center = UDim2.fromScale(0.5, 0.5)
			local host = New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = main.Position,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ZIndex = main.ZIndex,
				Parent = gui,
			})
			local group = New("CanvasGroup", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = center,
				Size = UDim2.fromScale(1, 1),
				Parent = host,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				GroupTransparency = show and 1 or 0,
				ZIndex = main.ZIndex,
			})
			local function fit_group()
				const size = UDim2.fromOffset(main.Size.X.Offset * mainScale.Scale + 8, main.Size.Y.Offset * mainScale.Scale + 8)
				if host.Size ~= size then
					host.Size = size
				end
			end
			fit_group()
			visibility_group = host
			visibility_canvas = group
			visibility_slide_connection = BindPanelVisibilitySlide(group, center)
			main.Parent = group
			main.Position = center
			visibility_size_connection = main:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit_group)
		end

		main.Interactable = false
		main.Visible = true
		TweenGroupTransparency(visibility_canvas, show and 0 or 1, info, finish)
	end

	local function playerMenuFadeInfo(show)
		return PanelSlideInfo(show)
	end

	local modalDimmer = New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(20, 35, 55),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		Active = false,
		ZIndex = 260,
		Parent = main,
		ThemeTag = { BackgroundColor3 = false },
	})
	New("UICorner", { CornerRadius = main:FindFirstChildOfClass("UICorner").CornerRadius, Parent = modalDimmer })

	local topBar = New("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = main,
	})

	local playerTextSize = Theme.TextSize
	local playerRowHeight = 52
	local avatarSize = 36
	local titleRow = New("Frame", {
		Size = UDim2.new(1, -64, 1, 0),
		Position = UDim2.fromOffset(20, 0),
		BackgroundTransparency = 1,
		Parent = topBar,
	})
	List(titleRow, 8, Enum.FillDirection.Horizontal).VerticalAlignment = Enum.VerticalAlignment.Center
	local function titleLabel(text, key, order)
		local label = Label(titleRow, text, Theme[key], playerTextSize + 2, Theme.Font)
		Library:Tag(label, { TextColor3 = key })
		label.Size = UDim2.new(0, 0, 1, 0)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.LayoutOrder = order
		return label
	end
	titleLabel(opts.Title or "players", "Accent", 1)
	local countLabel = titleLabel("0", "Highlight", 2)

	local function avatarImage(player)
		return "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
	end
	local function makeAvatar(parent, size, position, key)
		local avatar = New("ImageLabel", {
			Size = UDim2.fromOffset(size, size),
			Position = position,
			BackgroundColor3 = Theme[key],
			BorderSizePixel = 0,
			Image = "",
			Parent = parent,
			ThemeTag = { BackgroundColor3 = key },
		})
		Corner(avatar, size / 2)
		return avatar
	end

	local closeBtn = New("TextButton", {
		Size = UDim2.fromOffset(28, 28),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		BackgroundColor3 = Theme.FieldHover,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Parent = topBar,
		ThemeTag = { BackgroundColor3 = "FieldHover" },
	})
	Corner(closeBtn, 14)
	local closeBars = {}
	for i = 1, 2 do
		local bar = New("Frame", {
			Size = UDim2.fromOffset(13, 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = i == 1 and 45 or -45,
			BackgroundColor3 = Theme.TextDim,
			BorderSizePixel = 0,
			Parent = closeBtn,
			ThemeTag = { BackgroundColor3 = "TextDim" },
		})
		Corner(bar, 1)
		closeBars[i] = bar
	end

	local searchFrame, searchBox = SearchField(main, opts.SearchPlaceholder or "search players", 36, "Field")
	searchFrame.Size = UDim2.new(1, -20, 0, 36)
	searchFrame.Position = UDim2.fromOffset(10, 48)

	local list = New("ScrollingFrame", {
		Size = UDim2.new(1, -20, 1, -100),
		Position = UDim2.fromOffset(10, 92),
		ScrollHint = { PixelChevron = true },
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		ScrollBarImageTransparency = 1,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		Parent = main,
	})
	List(list, 0)
	local emptyLabel = Label(main, "", Theme.TextDim, playerTextSize)
	emptyLabel.Position = UDim2.fromOffset(10, 112)
	emptyLabel.Size = UDim2.new(1, -20, 0, 24)
	emptyLabel.TextXAlignment = Enum.TextXAlignment.Center
	emptyLabel.Visible = false

	local detailAvatarSize = 48
	local relationHeight = 36
	local detailRelationY = 14 + detailAvatarSize + 12
	local detailToggleY, detailToggleGap = detailRelationY + relationHeight + 8, 6
	local detailActionY = detailToggleY + toggle_row_height + 8
	local detailHeight = detailActionY + button_slot_height + 12
	local detailPanel = New("Frame", {
		Size = UDim2.new(1, -20, 0, 0),
		Position = UDim2.new(0, 10, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Theme.Section,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
		Parent = main,
		ThemeTag = { BackgroundColor3 = "Section" },
	})
	Corner(detailPanel, 20)
	SetGroupTransparency(detailPanel, 0)

	local detailIdentity = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = detailPanel,
	})
	SetGroupTransparency(detailIdentity, 1)

	local api = {
		Gui = gui,
		Frame = main,
		List = list,
		Open = false,
		HostVisible = true,
		AnchorWindow = nil,
		ModalDimmer = modalDimmer,
		ModalDimTween = nil,
		ModalDimmed = false,
		BaseWidth = width,
		BaseHeight = height,
		CurrentHeight = height,
		DockGap = opts.DockGap or 10,
		DockConnection = nil,
		DockConnections = {},
		Rows = {},
		Selected = nil,
		SelectedLeft = false,
		PlayerCount = 0,
		Connections = {},
		RowConnections = {},
		Viewing = nil,
		ViewEnabled = false,
		ViewSession = 0,
		ViewConnection = nil,
		QueuedView = nil,
		QueuedViewConnection = nil,
		ViewTransitioning = false,
		ViewOriginal = nil,
		ViewProxy = nil,
		ViewReturning = false,
		ViewReturnDeadline = nil,
		OnBring = opts.OnBring,
		OnTeleport = opts.OnTeleport,
		OnView = opts.OnView,
	}

	function api:SetModalDimmed(state, transparency)
		state = state == true
		self.ModalDimmed = state

		if self.ModalDimTween then
			self.ModalDimTween:Cancel()
			self.ModalDimTween = nil
		end

		local dimmer = self.ModalDimmer
		if not dimmer or not dimmer.Parent or (not state and not dimmer.Visible) then
			return self
		end

		if state and self.Open and self.HostVisible and gui.Enabled and main.Visible then
			dimmer.Visible = true
			dimmer.Active = true

			local tween = TweenService:Create(
				dimmer,
				AnimationInfo("Modal", false),
				{ BackgroundTransparency = transparency }
			)

			self.ModalDimTween = tween
			tween.Completed:Once(function()
				if self.ModalDimTween == tween then
					self.ModalDimTween = nil
				end
			end)
			tween:Play()

			return self
		end

		dimmer.Active = false

		local tween = TweenService:Create(dimmer, AnimationInfo("Modal", true), { BackgroundTransparency = 1 })

		self.ModalDimTween = tween
		tween.Completed:Once(function(status)
			if status ~= Enum.PlaybackState.Completed then
				return
			end

			if self.ModalDimTween == tween then
				self.ModalDimTween = nil
			end

			if not self.ModalDimmed then
				dimmer.Visible = false
			end
		end)
		tween:Play()

		return self
	end

	Track(modalDimmer.Activated:Connect(function()
		local window = api.AnchorWindow
		local target = window and window.SharedDimmerTarget

		if not target then
			return
		end

		if target.SetOpen then
			target:SetOpen(false)
		elseif target.SetVisible then
			target:SetVisible(false)
		end
	end))

	local function getDockTargetHeight()
		local anchorWindow = api.AnchorWindow
		local anchorFrame = anchorWindow and anchorWindow.Main
		if not anchorFrame or not anchorFrame.Parent then
			return nil
		end
		local anchorHeight = anchorFrame.AbsoluteSize.Y

		local panelScale = math.max(Library:GetInterfaceScale(), 0.0001)
		return math.max(1, (anchorHeight - 1) / panelScale)
	end

	local function syncDockHeight()
		local targetHeight = getDockTargetHeight()
		if not targetHeight then
			return nil
		end
		api.CurrentHeight = targetHeight

		if math.abs(math.abs(main.Size.Y.Offset) - targetHeight) > 0.05 then
			main.Size = UDim2.fromOffset(width, targetHeight)
		end
		return targetHeight
	end

	local function connect(signal, callback, bucket)
		local connection = signal:Connect(callback)
		table.insert(bucket or api.Connections, connection)
		return connection
	end

	local function disconnectBucket(bucket)
		for _, connection in bucket do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(bucket)
	end

	local function getDockAbsolutePosition()
		local anchorWindow = api.AnchorWindow
		local anchorFrame = anchorWindow and anchorWindow.Main
		if not anchorFrame or not anchorFrame.Parent then
			return nil
		end
		return Vector2.new(
			anchorFrame.AbsolutePosition.X + anchorFrame.AbsoluteSize.X + api.DockGap,
			anchorFrame.AbsolutePosition.Y
		)
	end

	local function disconnectDockSync(self)
		for _, connection in self.DockConnections or {} do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(self.DockConnections)
		self.DockConnection = nil
	end

	local function connectDockSync(self)
		disconnectDockSync(self)

		local anchorWindow = self.AnchorWindow
		local anchorFrame = anchorWindow and anchorWindow.Main
		if not anchorFrame or not anchorFrame.Parent then
			return
		end

		local scheduled = false
		local function requestSync()
			if scheduled or self.AnchorDragActive or not self.Open or not self.HostVisible then
				return
			end
			scheduled = true
			task.defer(function()
				scheduled = false
				if self.Open and self.HostVisible and self.AnchorWindow == anchorWindow and anchorFrame.Parent then
					self:SyncToAnchor(true)
				end
			end)
		end

		local function watch(signal)
			local connection = signal:Connect(requestSync)
			table.insert(self.DockConnections, connection)
			return connection
		end

		watch(anchorFrame:GetPropertyChangedSignal("AbsolutePosition"))
		watch(anchorFrame:GetPropertyChangedSignal("AbsoluteSize"))

		if anchorWindow.Scale then
			watch(anchorWindow.Scale:GetPropertyChangedSignal("Scale"))
		end

		self.DockConnection = self.DockConnections[1]
	end

	function api:SetAnchorWindow(_window)
		local previous = self.AnchorWindow
		if self.Open and previous then
			previous:SetPlayerDockVisible(false, self)
		end
		disconnectDockSync(self)
		self.AnchorWindow = nil
		self.PreferredAnchorWindow = nil
		self:SetModalDimmed(false)
		if self.DragController then
			self.DragController:SetEnabled(true)
		end
		return self
	end

	function api:SyncToAnchor(immediate)
		local anchorWindow = self.AnchorWindow
		local anchorFrame = anchorWindow and anchorWindow.Main
		if not immediate and anchorFrame and anchorFrame.Parent and self.Open and self.HostVisible then
			ClampRenderedFrame(anchorFrame)
		end
		local topLeft = getDockAbsolutePosition()
		if not topLeft then
			return self
		end
		if not self.AnchorDragActive then
			syncDockHeight()
		end

		local interfaceScale = math.max(Library:GetInterfaceScale(), 0.0001)
		local fullVisualSize = Vector2.new(width, self.CurrentHeight or height) * interfaceScale
		local anchorScreen = topLeft + fullVisualSize * 0.5
		local anchorLocal = anchorScreen - gui.AbsolutePosition
		local anchorOffsets =
			ScreenPixelsToOffsets(main, anchorLocal, self.AnchorDragActive and self.AnchorDragScale or nil)
		if main.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			main.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		local targetPosition = UDim2.fromOffset(anchorOffsets.X, anchorOffsets.Y)
		local positionFrame = visibility_group or main
		if positionFrame.Position ~= targetPosition then
			positionFrame.Position = targetPosition
		end
		if not immediate then
			ClampRenderedFrameNextFrame(positionFrame)
		end
		return self
	end

	local relationTheme = {
		neutral = "TextDim",
		friendly = "TextCode",
		enemy = "Danger",
	}

	local refreshViewingIndicator = function() end

	local function destroyLocalViewMarker(self)
		if not self then
			return
		end

		if self.LocalViewMarkerConnection then
			self.LocalViewMarkerConnection:Disconnect()
			self.LocalViewMarkerConnection = nil
		end

		local marker = self.LocalViewMarker
		self.LocalViewMarker = nil
		if not marker then
			return
		end

		for _, object in marker do
			pcall(function()
				object:Remove()
			end)
		end
	end

	local function refreshLocalViewMarker(self)
		destroyLocalViewMarker(self)

		if not self or not self.Viewing or self.ViewReturning then
			return
		end
		if not Drawing or type(Drawing.new) ~= "function" then
			return
		end

		local circle = Drawing.new("Circle")
		circle.Visible = false
		circle.ZIndex = 100000
		circle.Transparency = 1
		circle.Color = Theme.Accent
		circle.Radius = 9
		circle.NumSides = 32
		circle.Thickness = 1
		circle.Filled = true

		local textObject = Drawing.new("Text")
		textObject.Visible = false
		textObject.ZIndex = 100000
		textObject.Transparency = 1
		textObject.Color = Theme.TextBright
		textObject.Text = "YOU"
		textObject.Size = 18
		textObject.Center = true
		textObject.Outline = true
		textObject.OutlineColor = Color3.new(0, 0, 0)

		self.LocalViewMarker = {
			Circle = circle,
			Text = textObject,
		}

		local function hide()
			circle.Visible = false
			textObject.Visible = false
		end

		self.LocalViewMarkerConnection = RunService.RenderStepped:Connect(function()
			if not self.Viewing or self.ViewReturning then
				hide()
				return
			end

			local camera = workspace.CurrentCamera
			local localPlayer = Players.LocalPlayer
			local character = localPlayer and localPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not camera or not root then
				hide()
				return
			end

			local screenPoint, onScreen = camera:WorldToViewportPoint(root.Position + Vector3.new(0, 3.35, 0))
			if not onScreen or screenPoint.Z <= 0 then
				hide()
				return
			end

			local position = Vector2.new(screenPoint.X, screenPoint.Y)
			circle.Position = position
			textObject.Position = position + Vector2.new(0, 12)
			circle.Color = Theme.Accent
			textObject.Color = Theme.TextBright
			circle.Visible = true
			textObject.Visible = true
		end)
	end

	local updateSelectedDetail = function() end
	local refreshPlayerMenuLayout = function() end
	local paintRelation = function() end

	local function actionButton(parent, text, callback)
		const button = Elements.Button({ Container = parent }, { Text = text, Font = Theme.Font, Callback = callback })
		button.Instance.Size = UDim2.new(1, -4, 0, button_slot_height)
		button.Instance.Position = UDim2.fromOffset(2, 0)
		return button
	end

	local detailContentX = 14
	local detailAvatar = makeAvatar(detailIdentity, detailAvatarSize, UDim2.fromOffset(detailContentX, 14), "Field")
	local detailTextX = detailContentX + detailAvatarSize + 12

	local detailName = Label(detailIdentity, "", Theme.Accent, playerTextSize + 2)
	detailName.Position = UDim2.fromOffset(detailTextX, 15)
	detailName.Size = UDim2.new(1, -detailTextX - detailContentX, 0, 24)
	detailName.TextTruncate = Enum.TextTruncate.AtEnd

	local detailMeta = Label(detailIdentity, "", Theme.TextDim, playerTextSize - 2)
	detailMeta.Position = UDim2.fromOffset(detailTextX, 40)
	detailMeta.Size = UDim2.new(1, -detailTextX - detailContentX, 0, 18)
	detailMeta.TextTruncate = Enum.TextTruncate.AtEnd

	local relationNames = { "neutral", "friendly", "enemy" }
	local relationReveal = New("Frame", {
		Size = UDim2.new(1, -2 * detailContentX, 0, relationHeight),
		Position = UDim2.fromOffset(detailContentX, detailRelationY),
		BackgroundColor3 = Theme.Field,
		BorderSizePixel = 0,
		Parent = detailPanel,
		ThemeTag = { BackgroundColor3 = "Field" },
	})
	Corner(relationReveal, relationHeight / 2)
	SetGroupTransparency(relationReveal, 1)
	local relationInset = 4
	local relationTrack = New("Frame", {
		Size = UDim2.new(1, -2 * relationInset, 1, -2 * relationInset),
		Position = UDim2.fromOffset(relationInset, relationInset),
		BackgroundTransparency = 1,
		Parent = relationReveal,
	})
	local relationThumb = New("Frame", {
		Size = UDim2.fromScale(1 / #relationNames, 1),
		BackgroundColor3 = Theme.TextDim,
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Parent = relationTrack,
	})
	Corner(relationThumb, relationHeight / 2 - relationInset)
	local relationLabels = {}
	local pickedRelation

	local function pickRelation(relation)
		if pickedRelation == relation then
			return
		end
		local key = relationTheme[relation]
		TweenTheme(relationThumb, "BackgroundColor3", key, EASE)
		SpringTween(
			relationThumb,
			{ Position = UDim2.fromScale((table.find(relationNames, relation) - 1) / #relationNames, 0) },
			pickedRelation and Library.Animations.Enabled ~= false and 0.45 or 0,
			0.78,
			380
		)
		pickedRelation = relation
		for name, label in relationLabels do
			local labelKey = "TextDim"
			if name == relation then
				labelKey = name == "neutral" and "TextBright" or key
			end
			TweenTheme(label, "TextColor3", labelKey, EASE_FAST)
		end
	end

	for index, relation in relationNames do
		local button = New("TextButton", {
			Size = UDim2.fromScale(1 / #relationNames, 1),
			Position = UDim2.fromScale((index - 1) / #relationNames, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 2,
			Parent = relationTrack,
		})
		local label = Label(button, relation, Theme.TextDim, playerTextSize)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		relationLabels[relation] = label
		connect(button.MouseEnter, function()
			if pickedRelation ~= relation then
				TweenTheme(label, "TextColor3", "TextBright", EASE_FAST)
			end
		end)
		connect(button.MouseLeave, function()
			if pickedRelation ~= relation then
				TweenTheme(label, "TextColor3", "TextDim", EASE_FAST)
			end
		end)
		connect(button.Activated, function()
			if api.Selected and pickedRelation ~= relation then
				Library:_play_click()
				api:SetRelation(api.Selected, relation)
			end
		end)
	end
	pickRelation("neutral")

	local detailTogglesReveal = New("Frame", {
		Size = UDim2.new(1, -2 * detailContentX, 0, toggle_row_height),
		Position = UDim2.fromOffset(detailContentX, detailToggleY),
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = detailPanel,
	})

	SetGroupTransparency(detailTogglesReveal, 1)

	local detailTogglesContent = New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = detailTogglesReveal,
	})

	List(detailTogglesContent, detailToggleGap, Enum.FillDirection.Horizontal)

	local detailToggleHost = NewContainer(api.AnchorWindow or Library.Windows[1], detailTogglesContent)

	local loopGotoToggle
	loopGotoToggle = Elements.Toggle(detailToggleHost, {
		Text = "loop goto",
		Flag = false,
		Default = false,
		Callback = function(state)
			api.LoopGoto = state == true
			if api.LoopGoto and not api.Selected then
				api.LoopGoto = false
				task.defer(function()
					loopGotoToggle:Set(false, true)
				end)
			end
		end,
	})

	local viewToggle
	viewToggle = Elements.Toggle(detailToggleHost, {
		Text = "view player",
		Flag = false,
		Default = false,
		Callback = function(state)
			local player = api.Selected
			if not player then
				task.defer(function()
					viewToggle:Set(false, true)
				end)
				return
			end

			if state then
				if api.QueuedView ~= player and (api.Viewing ~= player or api.ViewReturning) then
					api:View(player)
				end
			elseif api.QueuedView == player then
				api:CancelQueuedView()
			elseif api.Viewing == player and not api.ViewReturning then
				api:StopViewing()
			end
		end,
	})

	for order, toggle in { loopGotoToggle, viewToggle } do
		toggle.Instance.Size = UDim2.new(0.5, -detailToggleGap / 2, 0, toggle_row_height)
		toggle.Instance.LayoutOrder = order
	end

	local detailActions = New("Frame", {
		Size = UDim2.new(1, 4 - 2 * detailContentX, 0, button_slot_height),
		Position = UDim2.fromOffset(detailContentX - 2, detailActionY),
		BackgroundTransparency = 1,
		Parent = detailPanel,
	})
	local detailActionGap = 6
	local detailActionList = List(detailActions, detailActionGap, Enum.FillDirection.Horizontal)
	detailActionList.VerticalAlignment = Enum.VerticalAlignment.Center

	local function detailActionSlot(width, order)
		local fraction = width / (58 + 58 + 124 + 86)
		local slot = New("Frame", {
			Size = UDim2.new(fraction, -3 * detailActionGap * fraction, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = detailActions,
		})
		SetGroupTransparency(slot, 1)
		return slot
	end

	local gotoReveal = detailActionSlot(58, 1)
	local gotoButton = actionButton(gotoReveal, "goto", function()
		if api.Selected then
			api:TeleportTo(api.Selected)
		end
	end)

	local bringReveal = detailActionSlot(58, 2)
	local bringButton = actionButton(bringReveal, "bring", function()
		if api.Selected then
			api:Bring(api.Selected)
		end
	end)

	local copyReveal = detailActionSlot(124, 3)
	local copyButton = actionButton(copyReveal, "copy username", function()
		local player = api.Selected
		if not player then
			return
		end
		local copied = false
		if setclipboard then
			copied = pcall(setclipboard, player.Name)
		elseif toclipboard then
			copied = pcall(toclipboard, player.Name)
		end
		Library:Notify({
			Title = "players",
			Text = copied and ("copied @" .. player.Name) or ("username: " .. player.Name),
			Style = copied and "success" or "info",
			Duration = 2,
		})
	end)

	local copyIdReveal = detailActionSlot(86, 4)
	local copyIdButton = actionButton(copyIdReveal, "copy id", function()
		local player = api.Selected
		if not player then
			return
		end
		local id = tostring(player.UserId)
		local copied = false
		if setclipboard then
			copied = pcall(setclipboard, id)
		elseif toclipboard then
			copied = pcall(toclipboard, id)
		end
		Library:Notify({
			Title = "players",
			Text = copied and ("copied id " .. id) or ("user id: " .. id),
			Style = copied and "success" or "info",
			Duration = 2,
		})
	end)

	local function setSelectedPlayerAvailable(available)
		available = available == true

		if not available then
			if api.LoopGoto then
				api.LoopGoto = false
				loopGotoToggle:Set(false, true)
			end
			if api.Viewing and api.Viewing == api.Selected then
				api:StopViewing(nil, true)
			end
			if viewToggle.State then
				viewToggle:Set(false, true)
			end
		end

		loopGotoToggle:SetInputEnabled(available, true)
		viewToggle:SetInputEnabled(available, true)
		gotoButton:SetEnabled(available)
		bringButton:SetEnabled(available)
	end

	local function getHumanoid(player)
		local character = player and player.Character
		return character and character:FindFirstChildOfClass("Humanoid") or nil
	end

	local function getRoot(player)
		local character = player and player.Character
		return character and character:FindFirstChild("HumanoidRootPart") or nil
	end

	local function getViewPoint(player)
		local character = player and player.Character
		if not character then
			return nil
		end
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head.Position
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		return root and root.Position or nil
	end

	local function destroyViewProxy(self)
		if self.ViewConnection then
			self.ViewConnection:Disconnect()
			self.ViewConnection = nil
		end
		if self.ViewProxy then
			pcall(function()
				self.ViewProxy:Destroy()
			end)
			self.ViewProxy = nil
		end
		self.ViewReturning = false
		self.ViewReturnDeadline = nil
		self.ViewTransitioning = false
		self.ViewMotionPlayer, self.ViewMotionPosition, self.ViewMotionSpeed, self.ViewMotionLocked = nil, nil, nil, nil
	end

	local function isLocalCameraUnstable()
		local humanoid = getHumanoid(Players.LocalPlayer)
		if not humanoid or humanoid.Health <= 0 then
			return true
		end
		local state = humanoid:GetState()
		return state == Enum.HumanoidStateType.Dead
			or state == Enum.HumanoidStateType.Physics
			or state == Enum.HumanoidStateType.Ragdoll
			or state == Enum.HumanoidStateType.FallingDown
	end

	local function local_camera_subject()
		local player = Players.LocalPlayer
		local character = player and player.Character
		if not character or not character.Parent then
			return nil
		end
		return character:FindFirstChildOfClass("Humanoid") or character:FindFirstChild("HumanoidRootPart")
	end

	local restore_connections = {}

	local function restoreLocalCamera(self, camera, original, closing)
		disconnectBucket(restore_connections)
		const ticket = self.CameraRestoreTicket
		const original_subject = original and original.CameraSubject

		local function restore()
			if self.CameraRestoreTicket ~= ticket then
				return
			end
			disconnectBucket(restore_connections)
			const current_camera = workspace.CurrentCamera or camera
			const local_subject = local_camera_subject()
			if current_camera then
				const subject = local_subject or (original_subject and original_subject.Parent and original_subject)
				if subject and current_camera.CameraSubject ~= subject then
					current_camera.CameraSubject = subject
				end
				if current_camera.CameraType ~= Enum.CameraType.Custom then
					current_camera.CameraType = Enum.CameraType.Custom
				end
			end
			camera = nil
			if closing or (current_camera and local_subject) then
				return
			end

			connect(workspace:GetPropertyChangedSignal("CurrentCamera"), restore, restore_connections)
			if not local_subject then
				const plr = Players.LocalPlayer
				connect(plr.CharacterAdded, restore, restore_connections)
				const char = plr.Character
				if char then
					connect(char.AncestryChanged, restore, restore_connections)
					connect(char.ChildAdded, function(child)
						if child:IsA("Humanoid") or child.Name == "HumanoidRootPart" then
							restore()
						end
					end, restore_connections)
				end
			end
		end

		restore()
	end

	local function finish_view_return(self, camera)
		local original = self.ViewOriginal
		self.ViewOriginal = nil
		restoreLocalCamera(self, camera, original)
		destroyViewProxy(self)
	end

	local function ensureViewProxy(self, camera)
		if self.ViewProxy and self.ViewProxy.Parent then
			return self.ViewProxy
		end
		local start = getViewPoint(Players.LocalPlayer) or camera.CFrame.Position
		local proxy = Instance.new("Part")
		proxy.Name = RandomName()
		proxy.Size = Vector3.new(1, 1, 1)
		proxy.Anchored = true
		proxy.CanCollide = false
		proxy.CanTouch = false
		proxy.CanQuery = false
		proxy.Transparency = 1
		proxy.CastShadow = false
		proxy.CFrame = CFrame.new(start)
		proxy.Parent = workspace
		self.ViewProxy = proxy
		return proxy
	end

	local function lockViewMotion(self, player, target, dt)
		local previous = self.ViewMotionPlayer == player and self.ViewMotionPosition
		self.ViewMotionPlayer, self.ViewMotionPosition = player, target
		if not previous then
			self.ViewMotionSpeed, self.ViewMotionLocked = 0, false
			return false
		end
		local elapsed = math.max(dt, 1 / 1000)
		local step = (target - previous).Magnitude
		if step >= math.max(12, elapsed * 200) then
			self.ViewMotionSpeed, self.ViewMotionLocked = 0, false
			return true
		end
		-- Smooth replicated position samples and keep separate enter and exit speeds.
		local measured = math.min(step / elapsed, 180)
		local speed = self.ViewMotionSpeed
		speed += (measured - speed) * (1 - math.exp(-elapsed / 0.12))
		self.ViewMotionSpeed = speed
		self.ViewMotionLocked = speed >= (self.ViewMotionLocked and 65 or 90)
		return self.ViewMotionLocked
	end

	local function startViewProxyFollow(self, _camera)
		if self.ViewConnection then
			return
		end
		local bindName = "LayerView_" .. RandomName(6)
		self.ViewConnection = {
			Disconnect = function()
				RunService:UnbindFromRenderStep(bindName)
			end,
		}
		RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value - 1, function(dt)
			local camera = workspace.CurrentCamera
			if self.ViewReturning and os.clock() >= self.ViewReturnDeadline then
				finish_view_return(self, camera)
				return
			end
			if not camera or (not self.ViewReturning and (not self.ViewEnabled or not self.Viewing)) then
				return
			end

			local destinationPlayer = self.ViewReturning and Players.LocalPlayer or self.Viewing
			if not destinationPlayer then
				return
			end

			local proxy = self.ViewProxy
			if not proxy or not proxy.Parent then
				proxy = ensureViewProxy(self, camera)
			end
			if not proxy then
				return
			end

			if camera.CameraType ~= Enum.CameraType.Custom then
				camera.CameraType = Enum.CameraType.Custom
			end
			if camera.CameraSubject ~= proxy then
				camera.CameraSubject = proxy
			end

			local target = getViewPoint(destinationPlayer)
			if self.ViewReturning and not target then
				finish_view_return(self, camera)
				return
			end
			if target then
				local current = proxy.Position
				local distance = (target - current).Magnitude
				if
					self.ViewTransitioning
					and self.ViewTransitionStarted
					and os.clock() - self.ViewTransitionStarted >= 0.25
				then
					self.ViewTransitioning = false
				end
				local locked = not self.ViewReturning and lockViewMotion(self, destinationPlayer, target, dt)
				local speed
				if self.ViewReturning then
					speed = 22
				else
					speed = self.ViewTransitioning and 14 or (28 + math.min(self.ViewMotionSpeed or 0, 80) * 0.2)
				end
				local alpha = math.clamp(1 - math.exp(-dt * speed), 0, 1)
				local nextPosition = locked and target or current:Lerp(target, alpha)
				if locked then
					self.ViewTransitioning = false
				end
				if distance < 0.04 then
					nextPosition = target
				end
				proxy.CFrame = CFrame.new(nextPosition)

				if not self.ViewReturning and distance < 0.18 then
					self.ViewTransitioning = false
				end

				if self.ViewReturning and distance < 0.08 then
					finish_view_return(self, camera)
				end
			end
		end)
	end

	local function clear_view_queue(self)
		if self.QueuedViewConnection then
			self.QueuedViewConnection:Disconnect()
			self.QueuedViewConnection = nil
		end
		local player = self.QueuedView
		self.QueuedView = nil
		return player
	end

	function api:CancelQueuedView()
		local player = clear_view_queue(self)
		if player then
			refreshViewingIndicator(false, true)
			Library:MiniNotify("Spectate queue cancelled for " .. player.Name, 2)
		end
		return self
	end

	function api:StopViewing(fast, keep_queue)
		const queued = not keep_queue and clear_view_queue(self)
		if not self.Viewing and not self.ViewTransitioning and not self.ViewReturning then
			if queued then
				refreshViewingIndicator(false, true)
			end
			self.ViewEnabled = false
			return self
		end
		local old = self.Viewing
		local interrupted = fast == true or self.ViewTransitioning or self.ViewReturning
		self.ViewEnabled = false
		self.ViewSession = (self.ViewSession or 0) + 1

		self.CameraRestoreTicket = (self.CameraRestoreTicket or 0) + 1
		self.Viewing = nil
		self.ViewTransitioning = false
		refreshViewingIndicator(false, true)
		destroyLocalViewMarker(self)

		if self.OnView then
			destroyViewProxy(self)
			Library:SafeCallback("player view", self.OnView, old, false, self)
			return self
		end

		local camera = workspace.CurrentCamera
		local proxy = self.ViewProxy
		local return_point = getViewPoint(Players.LocalPlayer)
		if
			interrupted
			or not camera
			or not proxy
			or not proxy.Parent
			or not return_point
			or isLocalCameraUnstable()
			or (return_point - proxy.Position).Magnitude >= 80
		then
			finish_view_return(self, camera)
			return self
		end

		self.ViewReturning = true
		self.ViewReturnDeadline = os.clock() + 0.30
		startViewProxyFollow(self, camera)
		return self
	end

	function api:TeleportTo(player)
		player = ResolvePlayerSubject(player)
		if not player or player == Players.LocalPlayer then
			return false
		end
		if self.OnTeleport then
			Library:SafeCallback("player teleport", self.OnTeleport, player, self)
			return true
		end
		local localCharacter = Players.LocalPlayer and Players.LocalPlayer.Character
		local targetRoot = getRoot(player)
		if not localCharacter or not targetRoot then
			return false
		end
		local ok = pcall(function()
			localCharacter:PivotTo(targetRoot.CFrame * CFrame.new(0, 0, 3))
		end)
		return ok
	end

	local function can_view_player(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return character
			and character.Parent
			and humanoid
			and humanoid.Health > 0
			and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
			and getViewPoint(player) ~= nil
	end

	local function start_view(self, player, camera)
		disconnectBucket(restore_connections)
		local previous = self.Viewing
		self.ViewEnabled = true
		self.ViewSession = (self.ViewSession or 0) + 1

		self.CameraRestoreTicket = (self.CameraRestoreTicket or 0) + 1
		if self.OnView then
			if previous then
				Library:SafeCallback("player view", self.OnView, previous, false, self)
			end
			self.Viewing = player
			self.ViewTransitioning = false
			refreshViewingIndicator(false, true)
			refreshLocalViewMarker(self)
			Library:SafeCallback("player view", self.OnView, player, true, self)
			return true
		end

		if not self.ViewOriginal then
			self.ViewOriginal = {
				CameraType = camera.CameraType,
				CameraSubject = camera.CameraSubject,
				CFrame = camera.CFrame,
			}
		end

		local proxy = ensureViewProxy(self, camera)
		self.Viewing = player
		self.ViewReturning = false
		refreshViewingIndicator(false, true)
		refreshLocalViewMarker(self)
		self.ViewReturnDeadline = nil
		self.ViewTransitioning = true
		self.ViewTransitionStarted = os.clock()
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = proxy
		startViewProxyFollow(self, camera)
		return true
	end

	function api:View(player)
		player = ResolvePlayerSubject(player)
		if
			not player
			or player == Players.LocalPlayer
			or player.Parent ~= Players
			or (self.RemovingPlayers and self.RemovingPlayers[player])
		then
			return false
		end
		if self.QueuedView == player then
			self:CancelQueuedView()
			return true
		end
		if self.Viewing == player and not self.ViewReturning then
			self:StopViewing(self.ViewTransitioning == true)
			return true
		end

		clear_view_queue(self)
		local camera = workspace.CurrentCamera
		if camera and can_view_player(player) then
			return start_view(self, player, camera)
		end

		self.QueuedView = player
		refreshViewingIndicator(false, true)
		Library:MiniNotify("Spectate queued for " .. player.Name, 3)
		self.QueuedViewConnection = RunService.Heartbeat:Connect(function()
			if self.QueuedView ~= player then
				return
			end
			if player.Parent ~= Players or (self.RemovingPlayers and self.RemovingPlayers[player]) then
				self:CancelQueuedView()
				return
			end
			local current_camera = workspace.CurrentCamera
			if not current_camera or not can_view_player(player) then
				return
			end
			clear_view_queue(self)
			start_view(self, player, current_camera)
			Library:MiniNotify("Now spectating " .. player.Name, 2)
		end)
		return true
	end

	function api:Bring(player)
		player = ResolvePlayerSubject(player)
		if not player or player == Players.LocalPlayer then
			return false
		end
		if type(self.OnBring) ~= "function" then
			Library:Notify({
				Title = "player menu",
				Text = "bring needs an OnBring callback",
				Style = "warning",
				Duration = 3,
			})
			return false
		end
		Library:SafeCallback("player bring", self.OnBring, player, self)
		return true
	end

	function api:SetBringFunction(callback)
		self.OnBring = callback
		return self
	end

	function api:SetTeleportFunction(callback)
		self.OnTeleport = callback
		return self
	end

	function api:SetViewFunction(callback)
		self.OnView = callback
		return self
	end

	function api:GetRelation(player)
		return Library:GetPlayerRelation(player)
	end

	function api:SetRelation(player, relation)
		local result = Library:SetPlayerRelation(player, relation)
		if result and opts.OnRelationChanged then
			Library:SafeCallback("player relation", opts.OnRelationChanged, ResolvePlayerSubject(player), result, self)
		end
		return result
	end

	paintRelation = function(player, row)
		local relation = Library:GetPlayerRelation(player)
		if row.relation == relation then
			return
		end
		row.relation = relation
		-- Neutral is the default, so only the others get a tag.
		local tagged = relation ~= "neutral"
		row.Pill.Visible = tagged
		row.Text.Size = UDim2.new(1, tagged and -154 or -70, 1, 0)
		if tagged then
			local key = relationTheme[relation]
			row.Relation.Text = relation
			TweenTheme(row.Relation, "TextColor3", key, EASE_FAST)
			TweenTheme(row.Pill, "BackgroundColor3", key, EASE_FAST)
		end
	end

	local detailRevealTicket = 0
	local detailRevealControllers = {}

	local function cancelDetailReveal()
		detailRevealTicket = detailRevealTicket + 1
		for _, controller in detailRevealControllers do
			pcall(function()
				controller:Cancel()
			end)
		end
		table.clear(detailRevealControllers)
		return detailRevealTicket
	end

	local detailLeftState = false
	local detailLeftNameMotion

	local function setDetailLeftPill(active, animated)
		active = active == true
		if detailLeftState == active then
			return
		end
		detailLeftState = active

		if detailLeftNameMotion then
			detailLeftNameMotion:Cancel()
			detailLeftNameMotion = nil
		end

		local avatarTransparency = active and 0.55 or 0
		local nameKey = active and "Danger" or "Accent"

		Library:Tag(detailName, { TextColor3 = nameKey })
		if animated then
			local info = TweenInfo.new(active and 0.18 or 0.12, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
			Tween(detailAvatar, { ImageTransparency = avatarTransparency }, info)
			detailLeftNameMotion = Tween(detailName, { TextColor3 = Theme[nameKey] }, info)
			if detailLeftNameMotion then
				local motion = detailLeftNameMotion
				motion.Completed:Once(function()
					if detailLeftNameMotion == motion then
						detailLeftNameMotion = nil
					end
				end)
			end
		else
			SetVisual(detailAvatar, "ImageTransparency", avatarTransparency)
			SetVisual(detailName, "TextColor3", Theme[nameKey])
		end
	end

	local function setViewToggleVisual(active)
		if viewToggle.State ~= (active == true) then
			viewToggle:Set(active == true, true)
		end
	end

	local loopGotoElapsed = 0
	connect(RunService.PreRender, function(dt)
		if not api.LoopGoto then
			loopGotoElapsed = 0
			return
		end

		local player = api.Selected
		if not player or player.Parent ~= Players then
			api.LoopGoto = false
			loopGotoToggle:Set(false, true)
			loopGotoElapsed = 0
			return
		end

		loopGotoElapsed = loopGotoElapsed + dt
		if loopGotoElapsed >= 0.05 then
			loopGotoElapsed = 0
			api:TeleportTo(player)
		end
	end)

	local function refresh_view_detail(player)
		local meta = "@" .. player.Name
		if player.Team then
			meta ..= " · " .. player.Team.Name
		end
		if api.QueuedView == player then
			meta ..= " · spectate queued"
		end
		detailMeta.Text = meta
		local viewing = api.Viewing == player and not api.ViewReturning
		setViewToggleVisual(viewing or api.QueuedView == player)
	end

	updateSelectedDetail = function()
		local player = api.Selected
		if not player then
			detailAvatar.Image = ""
			setDetailLeftPill(false, false)
			setViewToggleVisual(false)
			setSelectedPlayerAvailable(false)
			if api.LoopGoto then
				api.LoopGoto = false
				loopGotoToggle:Set(false, true)
			end
			return
		end

		detailName.Text = player.DisplayName
		local available = api.SelectedLeft ~= true and player.Parent == Players
		setDetailLeftPill(not available, false)
		setSelectedPlayerAvailable(available)
		detailAvatar.Image = avatarImage(player)
		pickRelation(Library:GetPlayerRelation(player))
		refresh_view_detail(player)
	end

	local detailSwitchTicket = 0
	local detailSwitchOut
	local detailSwitchIn
	local function cancelDetailSwitch()
		detailSwitchTicket = detailSwitchTicket + 1
		if detailSwitchOut then
			detailSwitchOut:Cancel()
			detailSwitchOut = nil
		end
		if detailSwitchIn then
			detailSwitchIn:Cancel()
			detailSwitchIn = nil
		end
	end

	local function switchSelectedDetail(player)
		cancelDetailSwitch()
		local ticket = detailSwitchTicket

		detailSwitchOut = TweenGroupTransparency(
			detailIdentity,
			1,
			TweenInfo.new(0.11, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
			function()
				if ticket ~= detailSwitchTicket or api.Selected ~= player or not detailIdentity.Parent then
					return
				end
				detailSwitchOut = nil
				updateSelectedDetail()
				detailSwitchIn = TweenGroupTransparency(
					detailIdentity,
					0,
					TweenInfo.new(0.19, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out),
					function()
						if ticket == detailSwitchTicket then
							detailSwitchIn = nil
						end
					end
				)
			end
		)
	end

	local selectedCardScrollMotion
	local selectedCardScrollTicket = 0
	local lastManualCardScroll = -math.huge
	local selectedCardAnchor
	local selectedCardScrollStarting = false
	local selectedCardAnchorPending = false
	local selectedCardScrollWriting = false
	local function cancelSelectedCardScroll()
		selectedCardScrollTicket = selectedCardScrollTicket + 1
		selectedCardAnchor = nil
		selectedCardScrollStarting = false
		if selectedCardScrollMotion then
			selectedCardScrollMotion:Cancel()
			selectedCardScrollMotion = nil
		end
	end

	local function selectedCardScrollTarget(player, planned)
		local row = api.Rows[player]
		local card = row and row.Frame
		if not card or not row.MatchesSearch or not card.Parent or not card.Visible then
			return nil
		end
		local scale = GetFrameRenderScale(list)
		local viewportHeight = list.AbsoluteSize.Y / scale
		if planned then
			local frameHeight = main.Size.Y.Scale == 0 and main.Size.Y.Offset
				or main.AbsoluteSize.Y / GetFrameRenderScale(main)
			viewportHeight = frameHeight - 100 - (api.Selected and (detailHeight + 10) or 0)
		end
		viewportHeight = math.max(1, viewportHeight)
		local current = list.CanvasPosition.Y
		local function bounds(child)
			local top = current + (child.AbsolutePosition.Y - list.AbsolutePosition.Y) / scale
			return top, child.AbsoluteSize.Y / scale
		end
		local top = bounds(card)
		local contentBottom = 0
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				local childTop, childHeight = bounds(child)
				contentBottom = math.max(contentBottom, childTop + childHeight)
			end
		end
		local padding = list:FindFirstChildOfClass("UIPadding")
		if padding then
			contentBottom = contentBottom + padding.PaddingBottom.Offset + padding.PaddingBottom.Scale * viewportHeight
		end
		return math.clamp(top - 2, 0, math.max(0, contentBottom - viewportHeight))
	end

	local function selectedCardAnchorValid()
		return selectedCardAnchor
			and api.Open
			and api.HostVisible
			and list.Parent ~= nil
			and api.Selected == selectedCardAnchor.Player
	end

	local function preserveSelectedCardAnchor()
		if
			not selectedCardAnchorValid()
			or selectedCardScrollMotion
			or selectedCardScrollStarting
			or selectedCardScrollWriting
			or selectedCardAnchorPending
		then
			return
		end
		selectedCardAnchorPending = true
		local ticket = selectedCardScrollTicket
		task.defer(function()
			RunService.RenderStepped:Wait()
			selectedCardAnchorPending = false
			if
				ticket ~= selectedCardScrollTicket
				or not selectedCardAnchorValid()
				or selectedCardScrollMotion
				or selectedCardScrollStarting
			then
				return
			end
			local target = selectedCardScrollTarget(selectedCardAnchor.Player)
			if target and math.abs(target - list.CanvasPosition.Y) > 0.25 then
				selectedCardScrollWriting = true
				list.CanvasPosition = Vector2.new(list.CanvasPosition.X, target)
				selectedCardScrollWriting = false
			end
		end)
	end

	local function scrollSelectedCardIntoView(player, searchCleared)
		cancelSelectedCardScroll()
		if not player or (not searchCleared and os.clock() - lastManualCardScroll < 0.15) then
			return
		end
		selectedCardAnchor = { Player = player }
		selectedCardScrollStarting = true
		local ticket = selectedCardScrollTicket
		task.defer(function()
			RunService.RenderStepped:Wait()
			if ticket ~= selectedCardScrollTicket then
				return
			end
			if not selectedCardAnchorValid() then
				cancelSelectedCardScroll()
				return
			end
			local target = selectedCardScrollTarget(player, true)
			if target == nil then
				cancelSelectedCardScroll()
				return
			end
			if math.abs(target - list.CanvasPosition.Y) < 0.5 then
				selectedCardScrollStarting = false
				preserveSelectedCardAnchor()
				return
			end
			if list.ResetScrollVelocity then
				list:ResetScrollVelocity()
			end
			selectedCardScrollMotion = BezierTween(
				list,
				{ CanvasPosition = Vector2.new(list.CanvasPosition.X, target) },
				0.28,
				{ 0.16, 1, 0.3, 1 },
				function()
					if ticket ~= selectedCardScrollTicket then
						return
					end
					selectedCardScrollMotion = nil
					preserveSelectedCardAnchor()
				end
			)
			selectedCardScrollStarting = false
		end)
	end

	local function cancelCardScrollForInput(input)
		if not api.Open or not api.HostVisible then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseWheel then
			lastManualCardScroll = os.clock()
			if selectedCardAnchor or selectedCardScrollMotion or selectedCardScrollStarting then
				cancelSelectedCardScroll()
			end
			return
		end
		if kind ~= Enum.UserInputType.Touch or not selectedCardAnchor then
			return
		end
		local point = input.Position
		local position, size = main.AbsolutePosition, main.AbsoluteSize
		if
			point.X >= position.X
			and point.X <= position.X + size.X
			and point.Y >= position.Y
			and point.Y <= position.Y + size.Y
		then
			cancelSelectedCardScroll()
		end
	end
	connect(UserInputService.InputChanged, cancelCardScrollForInput)
	connect(UserInputService.InputBegan, cancelCardScrollForInput)
	connect(list.InputChanged, cancelCardScrollForInput)
	connect(list.InputBegan, cancelCardScrollForInput)
	for _, property in { "AbsoluteSize", "AbsoluteWindowSize", "AbsoluteCanvasSize", "CanvasPosition" } do
		connect(list:GetPropertyChangedSignal(property), preserveSelectedCardAnchor)
	end
	connect(list.Destroying, cancelSelectedCardScroll)

	local listSizeTween, listTargetSize
	local detailTargetVisible = false
	local detailRest = UDim2.new(0, 10, 1, -10)
	local detailGroups = {
		detailIdentity, relationReveal, detailTogglesReveal,
		gotoReveal, bringReveal, copyReveal, copyIdReveal,
	}

	refreshPlayerMenuLayout = function(animated)
		local hasSelection = api.Selected ~= nil
		local animate = animated and api.Open and api.HostVisible and Library.Animations.Enabled ~= false
		local detailSpace = hasSelection and (detailHeight + 10) or 0
		local targetListSize = UDim2.new(1, -20, 1, -(100 + detailSpace))
		local shellInfo = TweenInfo.new(hasSelection and 0.30 or 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

		if targetListSize ~= listTargetSize or not animate then
			listTargetSize = targetListSize
			if listSizeTween then
				listSizeTween:Cancel()
				listSizeTween = nil
			end
			if animate then
				listSizeTween = TweenService:Create(list, shellInfo, { Size = targetListSize })
				listSizeTween:Play()
			else
				list.Size = targetListSize
			end
		end

		if hasSelection ~= detailTargetVisible or not animate then
			detailTargetVisible = hasSelection
			local ticket = cancelDetailReveal()
			-- Keep the resting offset constant so the slide can use fractional positions.
			local panelHeight = math.max(1, main.Size.Y.Offset)
			local detailLowered = UDim2.new(detailRest.X.Scale, detailRest.X.Offset, detailRest.Y.Scale + 30 / panelHeight, detailRest.Y.Offset)
			local targetPosition = hasSelection and detailRest or detailLowered
			local targetAlpha = hasSelection and 0 or 1
			if hasSelection and not detailPanel.Visible then
				detailPanel.Position = detailLowered
				detailPanel.BackgroundTransparency = 1
				for _, group in detailGroups do
					SetGroupTransparency(group, 1)
				end
				detailPanel.Visible = true
			end

			detailPanel.Size = UDim2.new(1, -20, 0, detailHeight)
			detailPanel.Interactable = hasSelection

			if animate and detailPanel.Visible then
				local shell = TweenService:Create(detailPanel, shellInfo, {
					Position = targetPosition,
					BackgroundTransparency = targetAlpha,
				})
				table.insert(detailRevealControllers, shell)
				shell.Completed:Once(function(playbackState)
					if playbackState == Enum.PlaybackState.Completed and ticket == detailRevealTicket and detailPanel.Parent then
						detailPanel.Visible = hasSelection
					end
				end)

				local fadeInfo = TweenInfo.new(hasSelection and 0.26 or 0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
				for _, group in detailGroups do
					table.insert(detailRevealControllers, TweenGroupTransparency(group, targetAlpha, fadeInfo))
				end
				shell:Play()
			else
				detailPanel.Visible = hasSelection
				detailPanel.Position = targetPosition
				detailPanel.BackgroundTransparency = targetAlpha
				for _, group in detailGroups do
					SetGroupTransparency(group, targetAlpha)
				end
			end
		end

		if api.Open and api.AnchorWindow then
			if api.AnchorWindow.Refit then
				api.AnchorWindow:Refit()
			end
			if api.AnchorWindow.Main then
				ClampRenderedFrameNextFrame(api.AnchorWindow.Main)
			end
		end
	end

	function api:SelectPlayer(subject)
		local player = ResolvePlayerSubject(subject)
		if player == Players.LocalPlayer then
			player = nil
		end
		if player == self.Selected then
			player = nil
		end

		local previous = self.Selected
		local switching = previous ~= nil and player ~= nil and previous ~= player and detailPanel.Visible
		if self.LoopGoto and previous ~= player then
			self.LoopGoto = false
			loopGotoToggle:Set(false, true)
		end
		self.Selected = player
		self.SelectedLeft = false
		setDetailLeftPill(false, false)

		if switching then
			refreshViewingIndicator(true)
			switchSelectedDetail(player)
		else
			cancelDetailSwitch()
			updateSelectedDetail()
			refreshViewingIndicator(true)
			refreshPlayerMenuLayout(true)
		end
		scrollSelectedCardIntoView(player)
		return self
	end

	function api:RefreshRelation(subject)
		local player = ResolvePlayerSubject(subject)
		if not player then
			return self
		end
		local row = self.Rows[player]
		if row then
			paintRelation(player, row)
		end
		if self.Selected == player then
			pickRelation(Library:GetPlayerRelation(player))
		end
		return self
	end

	local function paint_row(row, info)
		local transparency = row.Hovered and 0 or 1
		if row.Selected then
			transparency = row.Hovered and 0.74 or 0.8
		end
		if row.Selected or row.Hovered then
			TweenTheme(row.Card, "BackgroundColor3", row.Selected and "Highlight" or "FieldHover", info)
		end
		Tween(row.Card, { BackgroundTransparency = transparency }, info)
	end

	refreshViewingIndicator = function(skipDetail, view_only)
		for player, row in api.Rows do
			local queued = api.QueuedView == player
			local ring = queued and "Accent" or (api.Viewing == player and not api.ViewReturning and "Highlight" or nil)
			if row.ring ~= ring then
				row.ring = ring
				if ring then
					TweenTheme(row.Ring, "Color", ring, EASE_FAST)
				end
				Tween(row.Ring, { Transparency = ring and 0 or 1 }, EASE_FAST)
			end
			local selected = api.Selected == player
			if row.Selected ~= selected then
				row.Selected = selected
				paint_row(row, EASE_FAST)
			end
		end
		if view_only then
			if api.Selected then
				refresh_view_detail(api.Selected)
			end
		elseif not skipDetail then
			updateSelectedDetail()
		end
	end

	local search_row_duration = 0.24
	local player_row_gap = 2
	const full_size = UDim2.new(1, 0, 0, playerRowHeight + player_row_gap)
	const empty_size = UDim2.new(1, 0, 0, 0)
	local row_enter_fade = TweenInfo.new(search_row_duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	local row_exit_fade = TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function set_search_match(row, matches, animate, on_hide)
		if row.MatchesSearch == matches and not on_hide then
			return
		end
		local slot, card = row.Frame, row.Card
		row.MatchesSearch = matches
		row.SearchRevision = (row.SearchRevision or 0) + 1
		local revision = row.SearchRevision
		card.Interactable = false
		if row.SizeMotion then
			row.SizeMotion:Cancel()
			row.SizeMotion = nil
		end

		local function hide()
			slot.Visible = false
			if on_hide then
				on_hide()
			end
		end

		if not animate then
			slot.Size = matches and full_size or empty_size
			SetGroupTransparency(card, matches and 0 or 1)
			if matches then
				slot.Visible = true
				slot.ZIndex = 2
				card.Interactable = true
			else
				hide()
			end
			return
		end

		-- Moving cards pass behind settled rows while their slots reflow.
		slot.ZIndex = 1
		slot.Visible = true
		TweenGroupTransparency(card, matches and 0 or 1, matches and row_enter_fade or row_exit_fade)
		local size = matches and full_size or empty_size
		local function finish()
			if row.SearchRevision ~= revision or not slot.Parent then
				return
			end
			row.SizeMotion = nil
			if matches then
				slot.ZIndex = 2
				card.Interactable = true
			else
				hide()
			end
		end
		if slot.Size == size and matches then
			finish()
		else
			row.SizeMotion = BezierTween(slot, { Size = size }, search_row_duration, nil, finish)
		end
	end

	const ordered_rows = {}
	local function applyFilter(animate, query)
		animate = animate == true and api.Open and api.HostVisible and gui.Enabled and Library.Animations.Enabled ~= false
		query = query or string.lower(searchBox.Text)
		local shown = 0
		for _, row in ordered_rows do
			const visible = query == "" or string.find(row.SearchText, query, 1, true) ~= nil
			if row.MatchesSearch ~= visible then
				set_search_match(row, visible, animate)
			end
			if visible then
				shown += 1
			end
		end
		emptyLabel.Text = #ordered_rows == 0 and "no other players here" or "no players found"
		emptyLabel.Visible = shown == 0
	end

	local function addPlayerRow(player, order, animate)
		local slot = New("Frame", {
			Size = animate and empty_size or full_size,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = order,
			ZIndex = animate and 1 or 2,
			Visible = not animate,
		})
		local row = New("Frame", {
			Size = UDim2.new(1, 0, 0, playerRowHeight),
			BackgroundColor3 = Theme.FieldHover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Interactable = not animate,
			Parent = slot,
			ThemeTag = { BackgroundColor3 = "FieldHover" },
		})
		local rowConnections = {}
		row.Destroying:Once(function()
			disconnectBucket(rowConnections)
		end)
		Corner(row, playerRowHeight / 2)

		local avatarInset = (playerRowHeight - avatarSize) / 2
		local avatar = makeAvatar(row, avatarSize, UDim2.fromOffset(avatarInset, avatarInset), "Field")
		avatar.Image = avatarImage(player)
		local ring = Stroke(avatar, Theme.Highlight, 2, 1)

		local textArea = New("Frame", {
			Position = UDim2.fromOffset(avatarInset + avatarSize + 12, 0),
			Size = UDim2.new(1, -70, 1, 0),
			BackgroundTransparency = 1,
			Parent = row,
		})
		local displayName = Label(textArea, player.DisplayName, Theme.TextBright, playerTextSize)
		displayName.Position = UDim2.fromOffset(0, 7)
		displayName.Size = UDim2.new(1, 0, 0, 20)
		displayName.TextTruncate = Enum.TextTruncate.AtEnd

		local username = Label(textArea, "@" .. player.Name, Theme.TextDim, playerTextSize - 2)
		username.Position = UDim2.fromOffset(0, 27)
		username.Size = UDim2.new(1, 0, 0, 18)
		username.TextTruncate = Enum.TextTruncate.AtEnd

		local relationPill = New("Frame", {
			Size = UDim2.fromOffset(76, 26),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			BackgroundColor3 = Theme.TextDim,
			BackgroundTransparency = 0.84,
			BorderSizePixel = 0,
			Visible = false,
			Parent = row,
		})
		Corner(relationPill, 13)
		local relation = Label(relationPill, "", Theme.TextDim, playerTextSize - 2)
		relation.Size = UDim2.fromScale(1, 1)
		relation.TextXAlignment = Enum.TextXAlignment.Center

		local record = {
			Player = player,
			SearchText = string.lower(player.Name .. " " .. player.DisplayName),
			relation = "neutral",
			Hovered = false,
			Selected = false,
			Frame = slot,
			Card = row,
			MatchesSearch = not animate,
			Pill = relationPill,
			Relation = relation,
			Text = textArea,
			Ring = ring,
			DisplayName = displayName,
			Username = username,
		}
		paintRelation(player, record)

		local hit = New("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 5,
			Parent = row,
		})
		connect(hit.InputBegan, Ripple(row), rowConnections)
		connect(hit.MouseEnter, function()
			record.Hovered = true
			paint_row(record, EASE_FAST)
		end, rowConnections)
		connect(hit.MouseLeave, function()
			record.Hovered = false
			paint_row(record, EASE_FAST)
		end, rowConnections)
		connect(hit.Activated, function()
			if api.Rows[player] ~= record or not record.MatchesSearch then
				return
			end
			api:SelectPlayer(player)
		end, rowConnections)
		connect(hit.MouseButton2Click, function()
			if
				api.Rows[player] ~= record
				or not record.MatchesSearch
				or not IsInteractive(hit)
				or player.Parent ~= Players
				or (api.RemovingPlayers and api.RemovingPlayers[player])
			then
				return
			end
			api:View(player)
		end, rowConnections)

		if animate then
			SetGroupTransparency(row, 1)
		else
			EnsureSoftGroup(row)
		end
		slot.Parent = list
		api.Rows[player] = record
	end

	function api:Refresh(animate)
		animate = animate == true and self.Open and self.HostVisible and gui.Enabled and Library.Animations.Enabled ~= false

		local players = {}
		local present = {}
		for _, player in Players:GetPlayers() do
			if player ~= Players.LocalPlayer and not (self.RemovingPlayers and self.RemovingPlayers[player]) then
				table.insert(players, player)
				present[player] = true
			end
		end
		local sortNames = {}
		local function sortName(player)
			local name = sortNames[player]
			if name == nil then
				name = string.lower(player.DisplayName)
				sortNames[player] = name
			end
			return name
		end

		if self.Selected and not present[self.Selected] and not self.SelectedLeft then
			self.Selected = nil
			cancelSelectedCardScroll()
		end

		self.ExitingRows = self.ExitingRows or {}
		local slots = {}
		for player, rowData in self.Rows do
			table.insert(slots, { Player = player, Data = rowData })
		end
		for rowData, player in self.ExitingRows do
			if rowData.Frame.Parent then
				table.insert(slots, { Player = player, Data = rowData, Exiting = true })
			else
				self.ExitingRows[rowData] = nil
			end
		end
		for _, player in players do
			if not self.Rows[player] then
				table.insert(slots, { Player = player })
			end
		end
		table.sort(slots, function(a, b)
			local aName, bName = sortName(a.Player), sortName(b.Player)
			if aName ~= bName then
				return aName < bName
			end
			if a.Player.UserId ~= b.Player.UserId then
				return a.Player.UserId < b.Player.UserId
			end
			return a.Exiting == true and b.Exiting ~= true
		end)
		for index, slot in slots do
			if slot.Data and slot.Data.Frame.LayoutOrder ~= index then
				slot.Data.Frame.LayoutOrder = index
			end
		end

		for player, rowData in self.Rows do
			if not present[player] then
				self.Rows[player] = nil
				local row = rowData.Frame
				if row and row.Parent then
					if animate and row.Visible then
						self.ExitingRows[rowData] = player
						set_search_match(rowData, false, true, function()
							self.ExitingRows[rowData] = nil
							if row.Parent then
								row:Destroy()
							end
						end)
					else
						row:Destroy()
					end
				end
			end
		end

		table.clear(ordered_rows)
		for index, slot in slots do
			const player = slot.Player
			if slot.Exiting or not present[player] then
				continue
			end
			local rowData = self.Rows[player]
			if not rowData then
				addPlayerRow(player, index, animate)
				rowData = self.Rows[player]
			else
				const username = "@" .. player.Name
				if rowData.DisplayName.Text ~= player.DisplayName or rowData.Username.Text ~= username then
					rowData.DisplayName.Text = player.DisplayName
					rowData.Username.Text = username
					rowData.SearchText = string.lower(player.Name .. " " .. player.DisplayName)
				end
				paintRelation(player, rowData)
			end
			table.insert(ordered_rows, rowData)
		end

		self.PlayerCount = #players
		countLabel.Text = tostring(#players)
		applyFilter(animate)
		refreshViewingIndicator()
		refreshPlayerMenuLayout(self.Open and self.HostVisible)

		return self
	end

	function api:SetVisible(state)
		state = state ~= false
		local actuallyVisible = self.Open and self.HostVisible and gui.Enabled and main.Visible
		if state == self.Open and state == actuallyVisible then
			return self
		end
		visibilityTicket = visibilityTicket + 1
		local ticket = visibilityTicket
		self.HostVisibilityTicket = (self.HostVisibilityTicket or 0) + 1
		cancelPlayerMenuVisibility()
		self.Open = state
		if not state then
			if searchBox:IsFocused() then
				searchBox:ReleaseFocus()
			end
			if self.DragController then
				self.DragController:Cancel()
			end
			cancelSelectedCardScroll()
			RestoreCursorFromPlayerMenu()
		end
		local anchorWindow = self.AnchorWindow
		local dockHeight = getDockTargetHeight()
		if dockHeight then
			self.CurrentHeight = dockHeight
		end
		local fullSize = UDim2.fromOffset(width, self.CurrentHeight or height)

		if state then
			self.HostVisible = not anchorWindow or anchorWindow.Visible
			if anchorWindow then
				anchorWindow:SetPlayerDockVisible(true, self, anchorWindow.UserScale or anchorWindow.BaseScale)
				if anchorWindow.Refit then
					anchorWindow:Refit()
				end
			end

			if self.HostVisible and self.AnchorWindow then
				connectDockSync(self)
			end

			Library:RefreshStandaloneScales()
			if self.HostVisible then
				gui.Enabled = true
				main.Size = fullSize
				task.defer(function()
					if anchorWindow then
						RunService.RenderStepped:Wait()
					end
					if ticket ~= visibilityTicket or not self.Open or not self.HostVisible then
						return
					end
					if anchorWindow and anchorWindow.Main and anchorWindow.Main.Parent then
						ClampRenderedFrame(anchorWindow.Main)
						RunService.RenderStepped:Wait()
					end
					if ticket ~= visibilityTicket or not self.Open or not self.HostVisible then
						return
					end

					self:SyncToAnchor(true)
					RaiseLayerFrame(main)
					local fadeInfo = playerMenuFadeInfo(true)
					fade_player_menu(true, fadeInfo)

					local window = self.AnchorWindow
					self:SetModalDimmed(window ~= nil and window.SharedDimmerTarget ~= nil, 0.78)
				end)
			else
				finish_player_fade(false)
				main.Size = fullSize
				gui.Enabled = false
			end
		else
			self:SetModalDimmed(false, 0.78)
			self.HostVisible = false
			disconnectDockSync(self)
			if anchorWindow then
				anchorWindow:SetPlayerDockVisible(false, self)
				if anchorWindow.Refit then
					anchorWindow:Refit()
				end
			end

			if main.Visible then
				local info = playerMenuFadeInfo(false)

				fade_player_menu(false, info, function()
					if ticket == visibilityTicket and not self.Open then
						gui.Enabled = false
						main.Visible = false
						main.Size = fullSize
					end
				end)
			else
				gui.Enabled = false
				main.Size = fullSize
			end
		end
		Library:RefreshCursor()
		Library:RefreshHotkeys()
		return self
	end

	function api:SetHostVisible(state, info)
		state = state ~= false
		self.HostVisibilityTicket = (self.HostVisibilityTicket or 0) + 1
		local hostTicket = self.HostVisibilityTicket
		visibilityTicket = visibilityTicket + 1
		cancelPlayerMenuVisibility()
		self.HostVisible = state
		if not state then
			if searchBox:IsFocused() then
				searchBox:ReleaseFocus()
			end
			RestoreCursorFromPlayerMenu()
		end
		if not self.Open then
			finish_player_fade(false)
			gui.Enabled = false
			return self
		end

		if state then
			gui.Enabled = true
			if self.AnchorWindow then
				connectDockSync(self)
			end
			local ticket = visibilityTicket
			task.defer(function()
				if self.AnchorWindow then
					RunService.RenderStepped:Wait()
				end
				if
					hostTicket ~= self.HostVisibilityTicket
					or ticket ~= visibilityTicket
					or not self.Open
					or not self.HostVisible
				then
					return
				end
				local anchor = self.AnchorWindow and self.AnchorWindow.Main
				if anchor and anchor.Parent then
					ClampRenderedFrame(anchor)
					RunService.RenderStepped:Wait()
				end
				if
					hostTicket ~= self.HostVisibilityTicket
					or ticket ~= visibilityTicket
					or not self.Open
					or not self.HostVisible
				then
					return
				end
				self:SyncToAnchor(true)
				local fadeInfo = info or playerMenuFadeInfo(true)
				fade_player_menu(true, fadeInfo)

				local window = self.AnchorWindow
				self:SetModalDimmed(window ~= nil and window.SharedDimmerTarget ~= nil, 0.78)
			end)
		else
			disconnectDockSync(self)
			self:SetModalDimmed(false, 0.78)
			local ticket = visibilityTicket
			local fadeInfo = info or playerMenuFadeInfo(false)

			fade_player_menu(false, fadeInfo, function()
				if
					ticket == visibilityTicket
					and hostTicket == self.HostVisibilityTicket
					and self.Open
					and not self.HostVisible
				then
					gui.Enabled = false
					main.Visible = false
				end
			end)
		end
		return self
	end

	function api:Toggle()
		return self:SetVisible(not self.Open)
	end

	function api:Destroy()
		cancelSelectedCardScroll()
		visibilityTicket = visibilityTicket + 1
		self.HostVisibilityTicket = (self.HostVisibilityTicket or 0) + 1
		self.Open = false
		cancelPlayerMenuVisibility()
		finish_player_fade(false)
		RestoreCursorFromPlayerMenu()
		self.ViewEnabled = false
		self.ViewSession = (self.ViewSession or 0) + 1
		self.CameraRestoreTicket = (self.CameraRestoreTicket or 0) + 1
		if self.AnchorWindow then
			self.AnchorWindow:SetPlayerDockVisible(false, self)
			if self.AnchorWindow.Refit then
				self.AnchorWindow:Refit()
			end
		end
		disconnectDockSync(self)
		if self.ModalDimTween then
			self.ModalDimTween:Cancel()
			self.ModalDimTween = nil
		end
		disconnectBucket(restore_connections)
		if self.ViewOriginal and workspace.CurrentCamera then
			restoreLocalCamera(self, workspace.CurrentCamera, self.ViewOriginal, true)
		end
		destroyViewProxy(self)
		destroyLocalViewMarker(self)
		self.ViewOriginal = nil
		self.Viewing = nil
		clear_view_queue(self)
		disconnectBucket(self.RowConnections)
		disconnectBucket(self.Connections)
		table.clear(ordered_rows)
		if gui.Parent then
			gui:Destroy()
		end
		if Library.PlayerMenuApi == self then
			Library.PlayerMenuApi = nil
		end
		Library:RefreshCursor()
	end

	local last_query = string.lower(searchBox.Text)
	connect(searchBox:GetPropertyChangedSignal("Text"), function()
		const query = string.lower(searchBox.Text)
		if query == last_query then
			return
		end
		last_query = query
		const searchCleared = query == ""
		cancelSelectedCardScroll()
		local selected = searchCleared and api.Selected
		applyFilter(true, query)
		if selected then
			local ticket = selectedCardScrollTicket
			local delay = Library.Animations.Enabled == false and 0 or search_row_duration
			task.delay(delay, function()
				if ticket == selectedCardScrollTicket and api.Selected == selected and searchBox.Text == "" and gui.Parent then
					scrollSelectedCardIntoView(selected, true)
				end
			end)
		end
	end)
	connect(closeBtn.Activated, function()
		api:SetVisible(false)
	end)
	connect(closeBtn.MouseEnter, function()
		Tween(closeBtn, { BackgroundTransparency = 0 }, EASE_FAST)
		for _, bar in closeBars do
			TweenTheme(bar, "BackgroundColor3", "TextBright", EASE_FAST)
		end
	end)
	connect(closeBtn.MouseLeave, function()
		Tween(closeBtn, { BackgroundTransparency = 1 }, EASE_FAST)
		for _, bar in closeBars do
			TweenTheme(bar, "BackgroundColor3", "TextDim", EASE_FAST)
		end
	end)
	local refresh_pending = false
	const function queue_refresh()
		if refresh_pending then
			return
		end
		refresh_pending = true
		task.defer(function()
			refresh_pending = false
			if gui.Parent and not Library.Destroyed then
				api:Refresh(true)
			end
		end)
	end

	connect(Players.PlayerAdded, function(player)
		if api.RemovingPlayers then
			api.RemovingPlayers[player] = nil
		end

		local selected = api.Selected
		if api.SelectedLeft and selected and selected.UserId == player.UserId then
			api.Selected = player
			api.SelectedLeft = false
			setDetailLeftPill(false, true)
		end
		queue_refresh()
	end)
	local localPlayer = Players.LocalPlayer
	if localPlayer then
		connect(localPlayer.CharacterAdded, function(character)
			if not api.Viewing or api.ViewReturning then
				return
			end
			task.spawn(function()
				local root = character:WaitForChild("HumanoidRootPart", 5)
				if root and api.Viewing and not api.ViewReturning then
					refreshLocalViewMarker(api)
				end
			end)
		end)
	end

	connect(Players.PlayerRemoving, function(player)
		api.RemovingPlayers = api.RemovingPlayers or setmetatable({}, { __mode = "k" })
		api.RemovingPlayers[player] = true
		if api.Selected == player then
			api.SelectedLeft = true
			setDetailLeftPill(true, true)
			setSelectedPlayerAvailable(false)
		end
		if api.QueuedView == player then
			api:CancelQueuedView()
		end
		if api.Viewing == player then
			api:StopViewing(nil, true)
		end
		queue_refresh()
	end)

	api.DragController = AttachSmoothFrameDrag(main, topBar, nil, function()
		return api.AnchorWindow == nil
	end)
	api.DragController:SetEnabled(api.AnchorWindow == nil)

	self.PlayerMenuApi = api
	api:Refresh()
	if opts.Visible == true then
		api:SetVisible(true)
	end
	return api
end

Library.CreatePlayerMenu = Library.PlayerMenu

function Library:OpenPlayerMenu(opts)
	local menu = self:PlayerMenu(opts)
	menu:SetVisible(true)
	return menu
end

function Window:PlayerMenu(opts)
	return Library:PlayerMenu(opts)
end

function Window:OpenPlayerMenu(opts)
	return Library:OpenPlayerMenu(opts)
end

function Library:ServerBrowser(opts)
	if self.ServerBrowserApi then
		return self.ServerBrowserApi
	end
	opts = opts or {}

	local player = Players.LocalPlayer
	local placeId = opts.PlaceId or game.PlaceId

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		AutoLocalize = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = MAX_DISPLAY_ORDER - 2,
		Enabled = false,
	})
	ParentGui(gui)

	local main = New("Frame", {
		Visible = false,
		Size = UDim2.fromOffset(opts.Width or 340, opts.Height or 420),
		AnchorPoint = opts.Position and Vector2.new(0, 0) or Vector2.new(0.5, 0.5),
		Position = opts.Position or UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Theme.Window,
		BorderSizePixel = 0,
		Active = true,
		Parent = gui,
		ThemeTag = { BackgroundColor3 = "Window" },
	})
	Corner(main, 24)
	local surface, animateSurface = Library:_CreatePopupReveal(main, 24)
	const atmosphere = Library:atmosphere(surface, 24)
	Track(gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		atmosphere:play(gui.Enabled)
	end))
	Stroke(surface, Theme.WindowBorder)
	Shadow(surface, nil, 0.4, 30, nil, UDim2.fromOffset(0, 10))
	local headerHeight, panelInset = 46, 14
	local topBar = New("Frame", {
		Size = UDim2.new(1, 0, 0, headerHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = main,
	})
	local heading = Label(topBar, opts.Title or "servers", Theme.Accent, Theme.TextSize + 2)
	Library:Tag(heading, { TextColor3 = "Accent" })
	heading.Position = UDim2.fromOffset(panelInset + 2, 0)
	heading.Size = UDim2.new(0.68, -110, 1, 0)
	heading.TextTruncate = Enum.TextTruncate.AtEnd

	local statusLabel = Label(topBar, "", Theme.TextDim, Theme.TextSize - 2)
	statusLabel.AnchorPoint = Vector2.new(1, 0.5)
	statusLabel.Position = UDim2.new(1, -80, 0.5, 0)
	statusLabel.Size = UDim2.new(0.32, 0, 1, 0)
	statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
	statusLabel.TextXAlignment = Enum.TextXAlignment.Right

	local refreshBtn = New("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(panelInset + 30), 0.5, 0),
		BackgroundColor3 = Theme.Group,
		ThemeTag = { BackgroundColor3 = "Group" },
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = topBar,
	})
	Corner(refreshBtn, 13)
	local refreshIcon = AttachIcon(refreshBtn, "arrow-clockwise", Theme.Text, 15)
	if refreshIcon then
		refreshIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		refreshIcon.Position = UDim2.fromScale(0.5, 0.5)
	end

	local closeBtn = New("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -panelInset, 0.5, 0),
		BackgroundColor3 = Theme.Group,
		ThemeTag = { BackgroundColor3 = "Group" },
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = topBar,
	})
	Corner(closeBtn, 13)
	local closeBars = {}
	for i = 1, 2 do
		local bar = New("Frame", {
			Size = UDim2.fromOffset(10, 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = i == 1 and 45 or -45,
			BackgroundColor3 = Theme.TextDim,
			BorderSizePixel = 0,
			Parent = closeBtn,
			ThemeTag = { BackgroundColor3 = "TextDim" },
		})
		Corner(bar, 1)
		closeBars[i] = bar
	end

	local outlineGutter = 2
	local list = New("ScrollingFrame", {
		Size = UDim2.new(1, -2 * (panelInset - outlineGutter), 1, -(headerHeight + 2 * panelInset - 2 * outlineGutter)),
		Position = UDim2.fromOffset(panelInset - outlineGutter, headerHeight + panelInset - outlineGutter),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollHint = { Glow = true },
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = Theme.AccentDim,
		ScrollBarImageTransparency = 0.3,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ZIndex = 211,
		Parent = main,
		ThemeTag = { ScrollBarImageColor3 = "AccentDim" },
	})
	List(list, 7)
	Pad(list, outlineGutter, outlineGutter, outlineGutter, outlineGutter)

	local explicitToggleBinding = opts.Toggle ~= nil
		or opts.ToggleControl ~= nil
		or opts.ToggleFlag ~= nil
		or opts.Flag ~= nil
	local api = {
		Gui = gui,
		Frame = main,
		Open = false,
		BoundToggle = opts.Toggle or opts.ToggleControl,
		ToggleFlag = opts.ToggleFlag or opts.Flag or "server browser",
		AnchorWindow = opts.AnchorWindow,
		AnchorConnection = nil,
		ModalRoot = nil,
	}

	local function syncToAnchor()
		local window = api.AnchorWindow or Library.Windows[1]
		local anchor = window and window.Main

		if not anchor or not anchor.Parent then
			if main.Parent ~= gui then
				main.Parent = gui
			end
			main.AnchorPoint = Vector2.new(0.5, 0.5)
			main.Position = UDim2.fromScale(0.5, 0.5)
			return
		end

		api.AnchorWindow = window

		if not api.ModalRoot or not api.ModalRoot.Parent then
			local root = New("Frame", {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0, 0),
				BackgroundTransparency = 1,
				Visible = false,
				ZIndex = 270,
				Parent = anchor,
			})

			api.ModalRoot = root
		end

		if api.ModalRoot.Parent ~= anchor then
			api.ModalRoot.Parent = anchor
		end

		if main.Parent ~= api.ModalRoot then
			main.Parent = api.ModalRoot
		end

		main.AnchorPoint = Vector2.new(0.5, 0.5)
		main.Position = UDim2.fromScale(0.5, 0.5)
		main.ZIndex = 280
	end

	function api:SetAnchorWindow(window)
		self.AnchorWindow = window
		syncToAnchor()
		return self
	end

	local function normalizedToggleName(value)
		return string.lower(tostring(value or "")):gsub("[^%w]", "")
	end

	local function resolveBoundToggle()
		local candidate = api.BoundToggle
		if type(candidate) == "string" then
			local entry = Library.Registry[candidate]
			candidate = entry and entry.Api or nil
		end
		if type(candidate) == "table" and type(candidate.Set) == "function" then
			return candidate
		end

		local wanted = normalizedToggleName(api.ToggleFlag or "server browser")
		for flag, entry in Library.Registry do
			if type(entry) == "table" and entry.Type == "Toggle" and entry.Api then
				if normalizedToggleName(flag) == wanted then
					api.BoundToggle = entry.Api
					return entry.Api
				end
			end
		end

		if not explicitToggleBinding then
			local recent = Library.LastToggleInteraction
			if
				recent
				and type(recent.Api) == "table"
				and type(recent.Api.Set) == "function"
				and recent.State == true
				and os.clock() - (recent.At or 0) <= 2
			then
				api.BoundToggle = recent.Api
				if recent.Flag then
					api.ToggleFlag = recent.Flag
				end
				return recent.Api
			end
		end
		return nil
	end

	local function syncBoundToggle(state)
		local toggle = resolveBoundToggle()
		if toggle and toggle.State ~= state then
			toggle:Set(state, true)
		end
	end

	function api:BindToggle(toggleOrFlag)
		if type(toggleOrFlag) == "string" then
			self.ToggleFlag = toggleOrFlag
			self.BoundToggle = nil
		else
			self.BoundToggle = toggleOrFlag
		end
		syncBoundToggle(self.Open)
		return self
	end

	local loading = false
	local latestServers = {}

	const rows = {}

	local function addRow(server, index)
		-- The list owns the holder, so the card inside is free to move.
		local holder = New("Frame", {
			Size = UDim2.new(1, 0, 0, 58),
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Parent = list,
		})
		local row = New("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Section,
			BorderSizePixel = 0,
			Parent = holder,
			ThemeTag = { BackgroundColor3 = "Section" },
		})
		Corner(row, 18)

		const players = Label(row, "", Theme.TextBright, Theme.TextSize + 2)
		players.Position = UDim2.fromOffset(16, 10)
		players.Size = UDim2.new(1, -180, 0, 20)
		players.TextTruncate = Enum.TextTruncate.AtEnd

		const meta = Label(row, "", Theme.TextCode, Theme.TextSize - 3)
		meta.Position = UDim2.fromOffset(16, 31)
		meta.Size = UDim2.new(1, -180, 0, 18)
		meta.TextTruncate = Enum.TextTruncate.AtEnd

		-- How full the server is, readable at a glance.
		const rail = New("Frame", {
			Size = UDim2.fromOffset(64, 6),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -92, 0.5, 0),
			BackgroundColor3 = Theme.Track,
			BorderSizePixel = 0,
			Parent = row,
			ThemeTag = { BackgroundColor3 = "Track" },
		})
		Corner(rail, 3)
		const fill = New("Frame", {
			BackgroundColor3 = Theme.Highlight,
			BorderSizePixel = 0,
			Parent = rail,
			ThemeTag = { BackgroundColor3 = "Highlight" },
		})
		Corner(fill, 3)

		-- The pill is drawn separately from the button, so it can grow by fractions while the word stays put.
		const pill = New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -44, 0.5, 0),
			BackgroundColor3 = Theme.Field,
			BorderSizePixel = 0,
			Parent = row,
			ThemeTag = { BackgroundColor3 = false },
		})
		Corner(pill, 18)
		subpixel_capsule(pill, false, nil, true)
		const width = New("NumberValue", { Value = 64, Parent = pill })
		const function size_pill()
			const card = row.AbsoluteSize.X / GetFrameRenderScale(row)
			if card > 0 then
				pill.Size = UDim2.fromScale(width.Value / card, 36 / 58)
			end
		end
		Track(width.Changed:Connect(size_pill))
		Track(row:GetPropertyChangedSignal("AbsoluteSize"):Connect(size_pill))
		size_pill()

		local joinFrame = New("Frame", {
			Size = UDim2.fromOffset(64, 36),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Parent = row,
		})
		Corner(joinFrame, 18)

		local joinBtn = New("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			Parent = joinFrame,
		})
		const word = Label(joinBtn, "join", Theme.Window)
		word.Size = UDim2.fromScale(1, 1)
		word.TextXAlignment = Enum.TextXAlignment.Center

		const entry = { frame = holder, card = row, players = players, meta = meta, server = server, fill = fill, full = 0 }
		local best, hovered = false, false
		-- The best server's button is solid. The rest stay quiet until hovered.
		const function paint(animate)
			const solid = best or hovered
			const fill_color = solid and Theme.Highlight or Theme.Field
			const text_color = solid and Library:ReadableThemeColor(Theme.Window, Theme.Highlight, 4.5) or Theme.TextBright
			if animate then
				Tween(pill, { BackgroundColor3 = fill_color }, EASE_FAST)
				Tween(word, { TextColor3 = text_color }, EASE_FAST)
				SpringTween(width, { Value = hovered and 72 or 64 }, 0.34, 0.68, 620)
			else
				pill.BackgroundColor3, word.TextColor3 = fill_color, text_color
			end
		end
		function entry.set_best(value)
			if best ~= value then
				best = value
				paint()
			end
		end
		Library:OnRepaint(function()
			paint()
		end, row)
		paint()

		Track(joinBtn.MouseEnter:Connect(function()
			hovered = true
			paint(true)
		end))
		Track(joinBtn.MouseLeave:Connect(function()
			hovered = false
			paint(true)
		end))
		Track(joinBtn.InputBegan:Connect(Ripple(joinFrame, "TextBright")))
		Track(joinBtn.Activated:Connect(function()
			const server = entry.server
			Library:Notify(opts.Title or "servers", "teleporting...", 3)

			if opts.OnJoin then
				Library:SafeCallback("server browser", opts.OnJoin, server.id, placeId, server)
				return
			end

			local ok, err = pcall(function()
				TeleportService:TeleportToPlaceInstance(placeId, server.id, player)
			end)

			if not ok then
				Library:Error(opts.Title or "servers", tostring(err), 6)
			end
		end))
		return entry
	end

	-- The cards on screen slide in and their bars fill up, wherever the list is scrolled.
	local function play()
		const frames, by_frame = {}, {}
		for _, entry in rows do
			frames[#frames + 1] = entry.frame
			by_frame[entry.frame] = entry
		end
		const entries = {}
		for _, frame in Library:in_view(frames, list) do
			entries[#entries + 1] = by_frame[frame]
		end
		table.sort(entries, function(a, b)
			return a.frame.LayoutOrder < b.frame.LayoutOrder
		end)
		const cards, homes = {}, {}
		for index, entry in entries do
			cards[index] = entry.card
			homes[entry.card] = UDim2.new()
			if Library.Animations.Enabled ~= false then
				entry.fill.Size = UDim2.fromScale(math.min(entry.full, 6 / 64), 1)
				task.delay(0.08 + index * 0.022, function()
					if entry.fill.Parent then
						SpringTween(entry.fill, { Size = UDim2.fromScale(entry.full, 1) }, 0.5, 0.85, 240)
					end
				end)
			end
		end
		Library:cascade(cards, nil, homes)
	end

	local spin
	local function set_spinning(state)
		if not refreshIcon or Library.Animations.Enabled == false then
			return
		end
		if spin then
			spin:Cancel()
			spin = nil
		end
		refreshIcon.Rotation = 0
		if state then
			spin = TweenService:Create(refreshIcon, TweenInfo.new(0.8, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
			spin:Play()
		end
	end

	local function refresh()
		if loading then
			return
		end
		loading = true
		statusLabel.Text = "loading..."
		set_spinning(true)

		task.spawn(function()
			local ok, result = pcall(function()
				local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
				return HttpService:JSONDecode(game:HttpGet(url))
			end)

			if Library.Destroyed or not main.Parent then
				return
			end
			if not ok or type(result) ~= "table" or type(result.data) ~= "table" then
				statusLabel.Text = "request failed"
				set_spinning(false)
				loading = false
				return
			end

			local servers = {}
			for _, srv in result.data do
				if not (placeId == game.PlaceId and srv.id == game.JobId) then
					table.insert(servers, srv)
				end
			end

			table.sort(servers, function(a, b)
				return (a.ping or 999) < (b.ping or 999)
			end)

			latestServers = servers
			const present = {}
			local shown = 0
			for _, srv in servers do
				shown += 1
				const id = srv.id or srv
				present[id] = true
				const entry = rows[id] or addRow(srv, shown)
				rows[id] = entry
				entry.server = srv
				if entry.frame.LayoutOrder ~= shown then
					entry.frame.LayoutOrder = shown
				end
				const ping = srv.ping or 0
				const tint = ping > 150 and "Danger" or ping > 80 and "TextMarked" or "TextCode"
				if entry.tint ~= tint then
					entry.tint = tint
					Library:Tag(entry.meta, { TextColor3 = tint })
				end
				entry.players.Text = string.format("%d / %d players", srv.playing or 0, srv.maxPlayers or 0)
				entry.meta.Text = string.format("%d ms  -  %d fps", math.floor(ping), math.floor(srv.fps or 0))
				const full = math.clamp((srv.playing or 0) / math.max(1, srv.maxPlayers or 0), 0, 1)
				-- A fill narrower than the bar is tall cannot round its ends, so it starts as a dot.
				entry.full = full > 0 and math.max(full, 6 / 64) or 0
				entry.fill.Size = UDim2.fromScale(entry.full, 1)
				entry.fill.Visible = full > 0
				entry.set_best(shown == 1)
				if shown >= (opts.MaxRows or 40) then
					break
				end
			end

			for id, entry in rows do
				if not present[id] then
					rows[id] = nil
					entry.frame:Destroy()
				end
			end
			statusLabel.Text = shown == 1 and "1 server" or shown .. " servers"
			if opts.Height == nil then
				local contentHeight = shown * 58 + math.max(0, shown - 1) * 7
				local height = math.clamp(headerHeight + contentHeight + 2 * panelInset, 180, 420)
				main.Size = UDim2.fromOffset(main.Size.X.Offset, height)
			end
			set_spinning(false)
			loading = false
			if api.Open then
				play()
			end
		end)
	end

	local function serverHop()
		local servers = latestServers

		if #servers == 0 then
			local ok, result = pcall(function()
				local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100"
				return HttpService:JSONDecode(game:HttpGet(url))
			end)

			if ok and type(result) == "table" and type(result.data) == "table" then
				servers = {}
				for _, server in result.data do
					if not (placeId == game.PlaceId and server.id == game.JobId) then
						servers[#servers + 1] = server
					end
				end
				table.sort(servers, function(a, b)
					return (a.ping or 999) < (b.ping or 999)
				end)
				latestServers = servers
			end
		end

		local candidate
		for _, server in servers do
			local playing = tonumber(server.playing) or 0
			local maxPlayers = tonumber(server.maxPlayers) or 0
			if server.id and server.id ~= game.JobId and (maxPlayers <= 0 or playing < maxPlayers) then
				candidate = server
				break
			end
		end

		if not candidate then
			Library:Notify(opts.Title or "servers", "no available server found", 3)
			return
		end

		Library:Notify(opts.Title or "servers", "server hopping...", 3)
		local ok, err = pcall(function()
			TeleportService:TeleportToPlaceInstance(placeId, candidate.id, player)
		end)
		if not ok then
			Library:Error(opts.Title or "servers", tostring(err), 6)
		end
	end

	local function rejoin()
		Library:Notify(opts.Title or "servers", "rejoining...", 3)
		local ok, err = pcall(function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
		end)
		if not ok then
			Library:Error(opts.Title or "servers", tostring(err), 6)
		end
	end

	function api:ServerHop()
		serverHop()
		return self
	end

	function api:Rejoin()
		rejoin()
		return self
	end

	Track(refreshBtn.Activated:Connect(refresh))
	Track(refreshBtn.MouseEnter:Connect(function()
		if refreshIcon then
			Tween(refreshIcon, { ImageColor3 = Theme.Highlight }, EASE_FAST)
		end
	end))
	Track(refreshBtn.MouseLeave:Connect(function()
		if refreshIcon then
			Tween(refreshIcon, { ImageColor3 = Theme.Text }, EASE_FAST)
		end
	end))

	Track(closeBtn.Activated:Connect(function()
		syncBoundToggle(false)
		api:SetVisible(false)
	end))
	Track(closeBtn.MouseEnter:Connect(function()
		for _, bar in closeBars do
			Tween(bar, { BackgroundColor3 = Theme.Danger }, EASE_FAST)
		end
	end))
	Track(closeBtn.MouseLeave:Connect(function()
		for _, bar in closeBars do
			Tween(bar, { BackgroundColor3 = Theme.TextDim }, EASE_FAST)
		end
	end))

	Track(UserInputService.InputBegan:Connect(function(input, gpe)
		if not gpe and not BindingInputBlocked(input) and api.Open and input.KeyCode == Enum.KeyCode.Escape then
			api:SetVisible(false)
		end
	end))

	function api:SetVisible(state)
		state = state ~= false
		local actuallyVisible = self.Open and gui.Enabled and main.Visible

		if state == self.Open and state == actuallyVisible then
			syncBoundToggle(state)
			return self
		end

		self.Open = state
		syncBoundToggle(state)
		Library:RefreshStandaloneScales()

		local info = AnimationInfo("Modal", not state)
		animateSurface(state, info, main.Visible)

		if state then
			syncToAnchor()
			gui.Enabled = true

			if self.AnchorWindow and self.AnchorWindow.SetSharedDimmer then
				self.AnchorWindow:SetSharedDimmer(self, true, 0.78)
			end

			if self.ModalRoot then
				self.ModalRoot.Visible = true
			end

			main.Visible = true

			if self.ModalRoot then
				Fade(self.ModalRoot, true, info, nil, true)
			else
				Fade(main, true, info, nil, true)
			end
		else
			if self.AnchorWindow and self.AnchorWindow.SetSharedDimmer then
				self.AnchorWindow:SetSharedDimmer(self, false, 0.78)
			end


			if self.ModalRoot then
				Fade(self.ModalRoot, false, info, function()
					if not self.Open then
						self.ModalRoot.Visible = false
					end
				end, true)
			else
				Fade(main, false, info, function()
					if not self.Open then
						gui.Enabled = false
					end
				end, true)
			end
		end

		if self.Open and not next(rows) then
			refresh()
		elseif state then
			play()
		end

		return self
	end

	function api:Toggle()
		local actuallyVisible = self.Open and gui.Enabled and main.Visible

		if self.Open and not actuallyVisible then
			self.Open = false
		end

		self:SetVisible(not actuallyVisible)
	end

	function api:Refresh()
		refresh()
	end

	self.ServerBrowserApi = api
	return api
end

function Library:ToggleUI(state)
	if state == nil then
		state = not self.Open
	end
	self.Open = state
	for _, window in self.Windows do
		window:SetVisible(state)
	end
	self:RefreshHotkeys()
	self:RefreshCursor()
	return self.Open
end

function Library:CreateMobileButton(opts)
	if self.MobileGui then
		return self.MobileButton
	end
	opts = opts or {}

	local gui = New("ScreenGui", {
		Name = RandomName(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		AutoLocalize = false,
		DisplayOrder = MAX_DISPLAY_ORDER,
	})
	ParentGui(gui)

	local button = New("TextButton", {
		Size = UDim2.fromOffset(opts.Size or 44, opts.Size or 44),
		Position = opts.Position or UDim2.new(0, 18, 0.5, -22),
		BackgroundColor3 = Theme.Section,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Parent = gui,
		ThemeTag = { BackgroundColor3 = "Section" },
	})
	Corner(button, 12)
	Stroke(button, Theme.Border)
	for i = 1, 3 do
		local bar = New("Frame", {
			Size = UDim2.fromOffset(18, 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, (i - 2) * 6),
			BackgroundColor3 = Theme.Highlight,
			BorderSizePixel = 0,
			Parent = button,
			ThemeTag = { BackgroundColor3 = "Highlight" },
		})
		Corner(bar, 1)
	end

	local moved, origin, startPos
	local lastToggle = 0

	BindDrag(button, function(position)
		const delta = position - origin
		if math.abs(delta.X) > 6 or math.abs(delta.Y) > 6 then
			moved = true
		end
		button.Position = startPos + UDim2.fromOffset(delta.X, delta.Y)
	end, function(position)
		moved = false
		origin = position
		startPos = button.Position
		Tween(button, { BackgroundColor3 = Theme.FieldHover }, EASE_FAST)
	end, function(cancelled)
		Tween(button, { BackgroundColor3 = Theme.Section }, EASE_FAST)
		if not cancelled and not moved and (tick() - lastToggle) > 0.25 then
			lastToggle = tick()
			Library:ToggleUI()
		end
	end)

	self.MobileGui = gui
	self.MobileButton = button
	return button
end

function Library:SetMobileButtonVisible(state)
	if not self.MobileGui then
		if not state then
			return
		end
		self:CreateMobileButton()
	end
	self.MobileGui.Enabled = state and true or false
end

function Library:Mobile(opts)
	if type(opts) == "boolean" then
		self:SetMobileButtonVisible(opts)
		return self.MobileButton
	end

	opts = opts or {}
	local button = self:CreateMobileButton(opts)
	self:SetMobileButtonVisible(opts.Visible ~= false)
	return button
end

Track(UserInputService.InputBegan:Connect(function(input, gpe)
	if KeybindInputProcessed(input, gpe) or BindingInputBlocked(input) then
		return
	end
	local hit = (Library.ToggleKey ~= nil and input.KeyCode == Library.ToggleKey)
		or (Library.ToggleInput ~= nil and input.UserInputType == Library.ToggleInput)
	if hit then
		Library:ToggleUI()
	end
end))

function Library:OnUnload(callback)
	if type(callback) ~= "function" then
		return nil
	end

	table.insert(self.UnloadCallbacks, callback)
	return callback
end

function Library:Destroy()
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	if self.stop_startup then
		self.stop_startup()
	end
	for _, sound in self.click_sounds or {} do
		sound:Destroy()
	end
	self.click_sounds = nil
	self.last_toggle_sound = nil
	if ActiveBindingCapture then
		ActiveBindingCapture.Release()
	end
	for _, key in { "__layer_active_ui", "layer.app", "layer" } do
		if rawget(UIEnvironment, key) == self then
			UIEnvironment[key] = nil
		end
	end
	local callbacks = self.UnloadCallbacks
	self.UnloadCallbacks = {}

	for i = #callbacks, 1, -1 do
		pcall(callbacks[i])
	end

	if self.CursorHud then
		self.CursorHud:destroy()
	end
	self:_ClearTransientFeedback()
	ClearAnimations()
	for _, conn in self.Connections do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(self.Connections)
	table.clear(self.RepaintHooks)
	table.clear(self.RepaintHookOwners)
	table.clear(InlineDropdowns)
	self.DropdownOptionsConnection = nil
	for _, w in self.Windows do
		if w.DragController then
			w.DragController:Cancel()
		end
		w.Gui:Destroy()
	end
	table.clear(self.Windows)
	if self.PlayerMenuApi then
		pcall(function()
			self.PlayerMenuApi:Destroy()
		end)
		self.PlayerMenuApi = nil
	end
	if self.NotifyGui then
		self.NotifyGui:Destroy()
		self.NotifyGui = nil
		self.NotifyScale = nil
	end
	if self.ActiveNotifications then
		table.clear(self.ActiveNotifications)
	end
	if self.DraggableFrames then
		table.clear(self.DraggableFrames)
	end
	if self.MobileGui then
		self.MobileGui:Destroy()
		self.MobileGui = nil
		self.MobileButton = nil
	end
	if self.ServerBrowserApi then
		pcall(function()
			if self.ServerBrowserApi.AnchorConnection then
				self.ServerBrowserApi.AnchorConnection:Disconnect()
				self.ServerBrowserApi.AnchorConnection = nil
			end
			if self.ServerBrowserApi.ModalRoot then
				self.ServerBrowserApi.ModalRoot:Destroy()
				self.ServerBrowserApi.ModalRoot = nil
			end
			self.ServerBrowserApi.Gui:Destroy()
		end)
		self.ServerBrowserApi = nil
	end
	if self.HotkeyGui then
		self.spare_hotkey = nil
		self.HotkeyRowRecords = nil
		self.HotkeyGui:Destroy()
		self.HotkeyGui = nil
		self.HotkeyPanel = nil
		self.HotkeyStroke = nil
		self.HotkeyScale = nil
		self.HotkeyPanelWidth = nil
	end
	if self.WatermarkGui then
		self:StopWatermarkUpdates()
		self:FinishWatermarkActivity(true)
		self.WatermarkGui:Destroy()
		self.WatermarkGui = nil
		self.WatermarkPanel = nil
		self.WatermarkText = nil
		self.WatermarkContent = nil
		self.WatermarkBrand = nil
		self.brand_measure = nil
		self.WatermarkActivity = nil
		self.WatermarkStats = nil
		self.WatermarkStatsSample = nil
		self.WatermarkStatsWidth = nil
		self.WatermarkSurface = nil
		self.WatermarkAccent = nil
		self.WatermarkObject = nil
		self.WatermarkDragController = nil
		self.WatermarkEnabled = false
	end
	for index = #self.Panels, 1, -1 do
		pcall(function()
			self.Panels[index].Gui:Destroy()
		end)
		self.Panels[index] = nil
	end
	table.clear(self.StandaloneScales)
	table.clear(self.HotkeyEntries)
	table.clear(self.Registry)
	table.clear(self.Flags)
end

local FileSystem = {}
FileSystem.Memory = {}
FileSystem.Native = typeof(writefile) == "function" and typeof(readfile) == "function"

function FileSystem:MakeFolder(path)
	if not self.Native then
		return
	end
	if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
		local ok, exists = pcall(isfolder, path)
		if ok and not exists then
			pcall(makefolder, path)
		end
	end
end

function FileSystem:Write(path, text)
	if self.Native and pcall(writefile, path, text) then
		self.Memory[path] = nil
		return true
	end
	self.Memory[path] = text
	return true
end

function FileSystem:Read(path)
	if self.Native and typeof(isfile) == "function" then
		local ok, exists = pcall(isfile, path)
		if ok and exists then
			local read, data = pcall(readfile, path)
			if read then
				return data
			end
		end
	end
	return self.Memory[path]
end

function FileSystem:Delete(path)
	if self.Native and typeof(delfile) == "function" then
		pcall(delfile, path)
	end
	self.Memory[path] = nil
end

function FileSystem:List(folder)
	local names, seen = {}, {}
	if self.Native and typeof(listfiles) == "function" then
		local ok, files = pcall(listfiles, folder)
		if ok and files then
			for _, full in files do
				local name = string.match(full, "[^/\\]+$")
				if name and not seen[name] then
					seen[name] = true
					table.insert(names, name)
				end
			end
		end
	end
	for path in self.Memory do
		if string.sub(path, 1, #folder + 1) == folder .. "/" then
			local name = string.match(path, "[^/\\]+$")
			if name and not seen[name] then
				seen[name] = true
				table.insert(names, name)
			end
		end
	end
	table.sort(names)
	return names
end

function Library:BuildFolders(folder)
	local path = ""
	for _, part in string.split(folder, "/") do
		path = path == "" and part or (path .. "/" .. part)
		FileSystem:MakeFolder(path)
	end
	FileSystem:MakeFolder(folder .. "/configs")
	FileSystem:MakeFolder(folder .. "/settings")
	return folder
end

Library.FileSystem = FileSystem
Library.sidebar_collapsed = FileSystem:Read(LayerWorkspacePath("sidebar_collapsed.txt")) == "true"
if LoadPlayerRelations() then
	SavePlayerRelations(Library)
end

UIEnvironment.__layer_active_ui = Library
UIEnvironment["layer.app"] = Library
UIEnvironment.layer = Library
Library.SaveManager = Library:LoadAddon("SaveManager")
Library.InterfaceManager = Library:LoadAddon("InterfaceManager")
Library.ThemeManager = Library:LoadAddon("ThemeManager")

local function WrapThemeMethod(methodName)
	if type(Library.ThemeManager) ~= "table" then
		return
	end
	local original = Library.ThemeManager[methodName]
	if type(original) ~= "function" or Library.ThemeManager["__layer_wrapped_" .. methodName] then
		return
	end
	Library.ThemeManager["__layer_wrapped_" .. methodName] = true
	Library.ThemeManager[methodName] = function(self, themeName, ...)
		local ok, result = pcall(original, self, themeName, ...)
		if ok and result ~= false and type(themeName) == "string" and themeName ~= "" then
			Library.CurrentThemeName = themeName
			self.Current = themeName
			task.defer(function()
				local detected = Library:DetectThemePresetName() or themeName
				Library:SyncThemePresetControl(detected)
			end)
		end
		if not ok then
			error(result)
		end
		return result
	end
end

WrapThemeMethod("Apply")
WrapThemeMethod("ApplyTheme")
WrapThemeMethod("SetTheme")
WrapThemeMethod("LoadTheme")
Library:EnsureSystemConfigEntries()

function Library:InstallBuiltInThemePresets(manager)
	manager = manager or self.ThemeManager
	if type(manager) ~= "table" or type(manager.Presets) ~= "table" then
		return manager
	end

	local extraThemes = {
		voltage = {
			Bg = Color3.fromRGB(17, 16, 33),
			Accent = Color3.fromRGB(200, 173, 255),
			Highlight = Color3.fromRGB(198, 248, 117),
			Colors = {
				Section = Color3.fromRGB(28, 26, 50),
				Group = Color3.fromRGB(38, 35, 63),
				Field = Color3.fromRGB(48, 45, 76),
				Text = Color3.fromRGB(233, 230, 250),
				TextDim = Color3.fromRGB(187, 182, 213),
				TextBright = Color3.fromRGB(249, 247, 255),
			},
		},
		papaya = {
			Bg = Color3.fromRGB(36, 21, 28),
			Accent = Color3.fromRGB(255, 146, 191),
			Highlight = Color3.fromRGB(255, 170, 121),
			Colors = {
				Section = Color3.fromRGB(49, 30, 38),
				Group = Color3.fromRGB(64, 39, 52),
				Field = Color3.fromRGB(76, 48, 61),
				Text = Color3.fromRGB(248, 223, 227),
				TextDim = Color3.fromRGB(211, 173, 185),
				TextBright = Color3.fromRGB(255, 245, 240),
			},
		},
		tidal = {
			Bg = Color3.fromRGB(9, 31, 44),
			Accent = Color3.fromRGB(255, 193, 132),
			Highlight = Color3.fromRGB(113, 231, 235),
			Colors = {
				Section = Color3.fromRGB(17, 46, 61),
				Group = Color3.fromRGB(25, 59, 76),
				Field = Color3.fromRGB(33, 71, 88),
				Text = Color3.fromRGB(219, 242, 248),
				TextDim = Color3.fromRGB(163, 206, 217),
				TextBright = Color3.fromRGB(242, 253, 255),
			},
		},
		wisteria = {
			Bg = Color3.fromRGB(245, 242, 255),
			Accent = Color3.fromRGB(0, 100, 91),
			Highlight = Color3.fromRGB(87, 49, 152),
			Light = true,
			Colors = {
				Section = Color3.fromRGB(235, 230, 250),
				Group = Color3.fromRGB(225, 218, 242),
				Field = Color3.fromRGB(215, 206, 234),
				Text = Color3.fromRGB(57, 45, 77),
				TextDim = Color3.fromRGB(86, 72, 106),
				TextBright = Color3.fromRGB(33, 22, 51),
			},
		},
		neural = {
			Bg = Color3.fromRGB(252, 252, 252),
			Accent = Color3.fromRGB(36, 112, 232),
			Highlight = Color3.fromRGB(36, 112, 232),
			Light = true,
			Exact = true,
			Colors = {
				TopBar = Color3.fromRGB(251, 252, 253),
				WindowBorder = Color3.fromRGB(198, 207, 220),
				Section = Color3.fromRGB(255, 255, 255),
				SectionBorder = Color3.fromRGB(231, 235, 241),
				Group = Color3.fromRGB(243, 244, 246),
				GroupBorder = Color3.fromRGB(228, 232, 238),
				Field = Color3.fromRGB(239, 241, 244),
				FieldHover = Color3.fromRGB(230, 233, 238),
				Border = Color3.fromRGB(214, 219, 227),
				BorderSoft = Color3.fromRGB(234, 237, 242),
				PopupBg = Color3.fromRGB(247, 248, 250),
				PopupBorder = Color3.fromRGB(218, 223, 231),
				Track = Color3.fromRGB(207, 212, 220),
				Text = Color3.fromRGB(52, 55, 60),
				TextDim = Color3.fromRGB(95, 98, 104),
				TextBright = Color3.fromRGB(32, 33, 36),
			},
		},
		["neural dark"] = {
			Bg = Color3.fromRGB(18, 19, 22),
			Accent = Color3.fromRGB(138, 180, 248),
			Highlight = Color3.fromRGB(138, 180, 248),
			Exact = true,
			Colors = {
				TopBar = Color3.fromRGB(19, 20, 23),
				WindowBorder = Color3.fromRGB(43, 46, 53),
				Section = Color3.fromRGB(32, 34, 38),
				SectionBorder = Color3.fromRGB(42, 45, 51),
				Group = Color3.fromRGB(39, 41, 46),
				GroupBorder = Color3.fromRGB(50, 53, 60),
				Field = Color3.fromRGB(44, 47, 53),
				FieldHover = Color3.fromRGB(56, 60, 67),
				Border = Color3.fromRGB(66, 70, 79),
				BorderSoft = Color3.fromRGB(47, 50, 57),
				PopupBg = Color3.fromRGB(37, 39, 44),
				PopupBorder = Color3.fromRGB(58, 62, 70),
				Track = Color3.fromRGB(72, 77, 87),
				Text = Color3.fromRGB(205, 209, 215),
				TextDim = Color3.fromRGB(166, 171, 179),
				TextBright = Color3.fromRGB(232, 234, 237),
			},
		},
		expressive = {
			Bg = Color3.fromRGB(21, 19, 28),
			Accent = Color3.fromRGB(235, 217, 248),
			Highlight = Color3.fromRGB(206, 187, 255),
			Colors = {
				TopBar = Color3.fromRGB(26, 23, 35),
				WindowBorder = Color3.fromRGB(57, 50, 72),
				Section = Color3.fromRGB(37, 32, 47),
				SectionBorder = Color3.fromRGB(63, 54, 78),
				Group = Color3.fromRGB(44, 37, 56),
				GroupBorder = Color3.fromRGB(75, 63, 92),
				Field = Color3.fromRGB(47, 40, 61),
				FieldHover = Color3.fromRGB(68, 53, 96),
				Border = Color3.fromRGB(101, 88, 120),
				BorderSoft = Color3.fromRGB(50, 43, 64),
				PopupBg = Color3.fromRGB(43, 36, 55),
				PopupBorder = Color3.fromRGB(81, 67, 103),
				Track = Color3.fromRGB(76, 65, 93),
				Text = Color3.fromRGB(226, 219, 236),
				TextDim = Color3.fromRGB(183, 171, 199),
				TextBright = Color3.fromRGB(250, 241, 255),
			},
		},
		harbor = {
			Bg = Color3.fromRGB(17, 26, 34),
			Accent = Color3.fromRGB(177, 225, 249),
			Highlight = Color3.fromRGB(104, 199, 250),
			Colors = {
				TopBar = Color3.fromRGB(19, 31, 41),
				WindowBorder = Color3.fromRGB(43, 61, 75),
				Section = Color3.fromRGB(23, 35, 45),
				SectionBorder = Color3.fromRGB(37, 51, 64),
				Group = Color3.fromRGB(25, 40, 52),
				GroupBorder = Color3.fromRGB(48, 67, 83),
				Field = Color3.fromRGB(29, 44, 56),
				FieldHover = Color3.fromRGB(45, 64, 80),
				Border = Color3.fromRGB(67, 88, 105),
				BorderSoft = Color3.fromRGB(33, 48, 61),
				PopupBg = Color3.fromRGB(24, 37, 48),
				PopupBorder = Color3.fromRGB(51, 73, 91),
				Track = Color3.fromRGB(50, 69, 86),
				Text = Color3.fromRGB(213, 226, 235),
				TextDim = Color3.fromRGB(155, 177, 193),
				TextBright = Color3.fromRGB(241, 248, 252),
			},
		},
		studio = {
			Bg = Color3.fromRGB(13, 14, 15),
			Accent = Color3.fromRGB(247, 248, 249),
			Highlight = Color3.fromRGB(231, 233, 235),
			Colors = {
				TopBar = Color3.fromRGB(15, 16, 17),
				WindowBorder = Color3.fromRGB(35, 37, 39),
				Section = Color3.fromRGB(17, 18, 19),
				SectionBorder = Color3.fromRGB(28, 30, 32),
				Group = Color3.fromRGB(21, 22, 23),
				GroupBorder = Color3.fromRGB(33, 35, 37),
				Field = Color3.fromRGB(23, 24, 26),
				FieldHover = Color3.fromRGB(34, 36, 39),
				Border = Color3.fromRGB(44, 46, 49),
				BorderSoft = Color3.fromRGB(25, 27, 29),
				PopupBg = Color3.fromRGB(19, 20, 22),
				PopupBorder = Color3.fromRGB(38, 40, 43),
				Track = Color3.fromRGB(50, 52, 55),
				Text = Color3.fromRGB(208, 210, 213),
				TextDim = Color3.fromRGB(153, 156, 161),
				TextBright = Color3.fromRGB(243, 244, 245),
			},
		},
		oled = { Bg = Color3.fromRGB(0, 0, 0), Accent = Color3.fromRGB(255, 255, 255) },
		sirmeme = {
			Bg = Color3.fromRGB(0, 0, 0),
			Accent = Color3.fromRGB(230, 48, 210),
			Highlight = Color3.fromRGB(64, 255, 0),
			Colors = {
				TopBar = Color3.fromRGB(7, 7, 7),
				Field = Color3.fromRGB(15, 15, 17),
				FieldHover = Color3.fromRGB(24, 24, 26),
				TextMarked = Color3.fromRGB(230, 48, 210),
				TextCode = Color3.fromRGB(64, 255, 0),
			},
		},
		cobalt = {
			Bg = Color3.fromRGB(10, 17, 34),
			Accent = Color3.fromRGB(231, 155, 105),
			Highlight = Color3.fromRGB(92, 151, 255),
			Colors = {
				Text = Color3.fromRGB(190, 204, 226),
				TextDim = Color3.fromRGB(126, 148, 179),
				TextBright = Color3.fromRGB(235, 243, 255),
			},
		},
		matcha = {
			Bg = Color3.fromRGB(25, 27, 23),
			Accent = Color3.fromRGB(198, 166, 218),
			Highlight = Color3.fromRGB(172, 197, 128),
			Colors = {
				Text = Color3.fromRGB(202, 207, 190),
				TextDim = Color3.fromRGB(139, 149, 125),
				TextBright = Color3.fromRGB(240, 241, 225),
			},
		},
		cherry = {
			Bg = Color3.fromRGB(24, 12, 19),
			Accent = Color3.fromRGB(255, 185, 105),
			Highlight = Color3.fromRGB(244, 93, 122),
			Colors = {
				Text = Color3.fromRGB(208, 190, 198),
				TextDim = Color3.fromRGB(153, 126, 139),
				TextBright = Color3.fromRGB(249, 235, 240),
			},
		},
		porcelain = {
			Bg = Color3.fromRGB(244, 237, 225),
			Accent = Color3.fromRGB(167, 73, 48),
			Highlight = Color3.fromRGB(34, 107, 104),
			Light = true,
			Colors = {
				Text = Color3.fromRGB(74, 67, 59),
				TextDim = Color3.fromRGB(119, 109, 96),
				TextBright = Color3.fromRGB(35, 42, 44),
			},
		},
		graphite = { Bg = Color3.fromRGB(20, 21, 24), Accent = Color3.fromRGB(128, 142, 164) },
		midnight = { Bg = Color3.fromRGB(13, 17, 27), Accent = Color3.fromRGB(95, 133, 214) },
		ocean = { Bg = Color3.fromRGB(12, 24, 29), Accent = Color3.fromRGB(65, 174, 190) },
		forest = { Bg = Color3.fromRGB(16, 25, 20), Accent = Color3.fromRGB(105, 176, 124) },
		ember = { Bg = Color3.fromRGB(28, 18, 16), Accent = Color3.fromRGB(220, 116, 82) },
		lavender = { Bg = Color3.fromRGB(24, 20, 31), Accent = Color3.fromRGB(166, 135, 216) },
		mocha = { Bg = Color3.fromRGB(29, 24, 22), Accent = Color3.fromRGB(190, 143, 112) },
		ice = { Bg = Color3.fromRGB(20, 25, 29), Accent = Color3.fromRGB(139, 190, 214) },
		aurora = { Bg = Color3.fromRGB(13, 24, 25), Accent = Color3.fromRGB(103, 209, 170) },
		sandstone = { Bg = Color3.fromRGB(29, 27, 23), Accent = Color3.fromRGB(203, 166, 104) },
		marigold = {
			Bg = Color3.fromRGB(34, 24, 15),
			Accent = Color3.fromRGB(114, 179, 207),
			Highlight = Color3.fromRGB(249, 191, 78),
			Colors = {
				Text = Color3.fromRGB(220, 204, 180),
				TextDim = Color3.fromRGB(167, 145, 119),
				TextBright = Color3.fromRGB(255, 242, 217),
			},
		},
		glacier = {
			Bg = Color3.fromRGB(228, 239, 247),
			Accent = Color3.fromRGB(124, 65, 141),
			Highlight = Color3.fromRGB(26, 98, 154),
			Light = true,
			Colors = {
				Text = Color3.fromRGB(49, 66, 84),
				TextDim = Color3.fromRGB(76, 99, 119),
				TextBright = Color3.fromRGB(24, 42, 62),
			},
		},
		orchid = {
			Bg = Color3.fromRGB(28, 19, 36),
			Accent = Color3.fromRGB(119, 211, 193),
			Highlight = Color3.fromRGB(231, 146, 208),
			Colors = {
				Text = Color3.fromRGB(217, 197, 223),
				TextDim = Color3.fromRGB(166, 142, 176),
				TextBright = Color3.fromRGB(251, 234, 255),
			},
		},
		oxblood = {
			Bg = Color3.fromRGB(37, 19, 21),
			Accent = Color3.fromRGB(121, 216, 205),
			Highlight = Color3.fromRGB(246, 137, 123),
			Colors = {
				Text = Color3.fromRGB(225, 198, 196),
				TextDim = Color3.fromRGB(174, 140, 141),
				TextBright = Color3.fromRGB(255, 236, 234),
			},
		},
		absinthe = {
			Bg = Color3.fromRGB(25, 29, 12),
			Accent = Color3.fromRGB(244, 159, 185),
			Highlight = Color3.fromRGB(206, 231, 89),
			Colors = {
				Text = Color3.fromRGB(216, 222, 187),
				TextDim = Color3.fromRGB(151, 163, 113),
				TextBright = Color3.fromRGB(246, 252, 224),
			},
		},
		lilac = {
			Bg = Color3.fromRGB(240, 233, 249),
			Accent = Color3.fromRGB(25, 104, 88),
			Highlight = Color3.fromRGB(97, 62, 156),
			Light = true,
			Colors = {
				Text = Color3.fromRGB(65, 55, 81),
				TextDim = Color3.fromRGB(100, 85, 121),
				TextBright = Color3.fromRGB(43, 31, 63),
			},
		},
		lagoon = {
			Bg = Color3.fromRGB(15, 30, 35),
			Accent = Color3.fromRGB(154, 197, 255),
			Highlight = Color3.fromRGB(113, 227, 213),
			Colors = {
				Section = Color3.fromRGB(21, 41, 46),
				Group = Color3.fromRGB(25, 50, 55),
				Field = Color3.fromRGB(29, 59, 64),
				Text = Color3.fromRGB(211, 235, 231),
				TextDim = Color3.fromRGB(164, 193, 191),
				TextBright = Color3.fromRGB(237, 252, 248),
			},
		},
		mulberry = {
			Bg = Color3.fromRGB(36, 22, 35),
			Accent = Color3.fromRGB(212, 187, 255),
			Highlight = Color3.fromRGB(244, 171, 210),
			Colors = {
				Section = Color3.fromRGB(46, 28, 44),
				Group = Color3.fromRGB(56, 35, 54),
				Field = Color3.fromRGB(66, 42, 63),
				Text = Color3.fromRGB(231, 207, 225),
				TextDim = Color3.fromRGB(192, 162, 183),
				TextBright = Color3.fromRGB(255, 240, 251),
			},
		},
		oat = {
			Bg = Color3.fromRGB(247, 241, 228),
			Accent = Color3.fromRGB(75, 96, 50),
			Highlight = Color3.fromRGB(128, 77, 29),
			Light = true,
			Colors = {
				Section = Color3.fromRGB(240, 231, 215),
				Group = Color3.fromRGB(229, 218, 198),
				Field = Color3.fromRGB(220, 207, 184),
				Text = Color3.fromRGB(65, 50, 37),
				TextDim = Color3.fromRGB(106, 87, 67),
				TextBright = Color3.fromRGB(45, 33, 25),
			},
		},
		eucalyptus = {
			Bg = Color3.fromRGB(16, 33, 26),
			Accent = Color3.fromRGB(255, 176, 154),
			Highlight = Color3.fromRGB(132, 230, 167),
			Colors = {
				Section = Color3.fromRGB(22, 44, 35),
				Group = Color3.fromRGB(28, 53, 43),
				Field = Color3.fromRGB(34, 64, 52),
				Text = Color3.fromRGB(215, 236, 222),
				TextDim = Color3.fromRGB(163, 190, 173),
				TextBright = Color3.fromRGB(240, 255, 245),
			},
		},
		bluehour = {
			Bg = Color3.fromRGB(24, 25, 48),
			Accent = Color3.fromRGB(255, 210, 144),
			Highlight = Color3.fromRGB(169, 181, 255),
			Colors = {
				Section = Color3.fromRGB(33, 35, 62),
				Group = Color3.fromRGB(41, 44, 75),
				Field = Color3.fromRGB(48, 52, 87),
				Text = Color3.fromRGB(221, 224, 246),
				TextDim = Color3.fromRGB(176, 182, 218),
				TextBright = Color3.fromRGB(248, 249, 255),
			},
		},
		linen = {
			Bg = Color3.fromRGB(249, 243, 235),
			Accent = Color3.fromRGB(36, 91, 108),
			Highlight = Color3.fromRGB(143, 57, 51),
			Light = true,
			Colors = {
				Section = Color3.fromRGB(243, 233, 222),
				Group = Color3.fromRGB(235, 222, 210),
				Field = Color3.fromRGB(228, 212, 198),
				Text = Color3.fromRGB(63, 46, 43),
				TextDim = Color3.fromRGB(103, 76, 71),
				TextBright = Color3.fromRGB(47, 32, 31),
			},
		},
		synthwave = {
			Bg = Color3.fromRGB(22, 14, 40),
			Accent = Color3.fromRGB(102, 232, 255),
			Highlight = Color3.fromRGB(255, 112, 200),
			Colors = {
				Section = Color3.fromRGB(35, 23, 60),
				Group = Color3.fromRGB(47, 32, 77),
				Field = Color3.fromRGB(59, 41, 92),
				Text = Color3.fromRGB(238, 226, 250),
				TextDim = Color3.fromRGB(192, 175, 216),
				TextBright = Color3.fromRGB(253, 246, 255),
			},
		},
		sakura = {
			Bg = Color3.fromRGB(252, 239, 242),
			Accent = Color3.fromRGB(52, 101, 70),
			Highlight = Color3.fromRGB(161, 43, 91),
			Light = true,
			Colors = {
				Section = Color3.fromRGB(246, 227, 232),
				Group = Color3.fromRGB(239, 215, 222),
				Field = Color3.fromRGB(232, 203, 212),
				Text = Color3.fromRGB(74, 42, 54),
				TextDim = Color3.fromRGB(112, 72, 86),
				TextBright = Color3.fromRGB(52, 26, 37),
			},
		},
	}

	manager.Order = manager.Order or {}
	local existing = {}
	for _, name in manager.Order do
		existing[name] = true
	end

	for _, name in
		{
			"neural",
			"neural dark",
			"voltage",
			"papaya",
			"tidal",
			"wisteria",
			"expressive",
			"harbor",
			"studio",
			"oled",
			"sirmeme",
			"cherry",
			"porcelain",
			"cobalt",
			"matcha",
			"graphite",
			"midnight",
			"ocean",
			"forest",
			"ember",
			"lavender",
			"mocha",
			"ice",
			"aurora",
			"sandstone",
			"marigold",
			"glacier",
			"orchid",
			"oxblood",
			"absinthe",
			"lilac",
			"lagoon",
			"mulberry",
			"oat",
			"eucalyptus",
			"bluehour",
			"linen",
			"synthwave",
			"sakura",
		}
	do
		if not existing[name] then
			table.insert(manager.Order, name)
			existing[name] = true
		end
		manager.Presets[name] = extraThemes[name]
	end

	return manager
end

Library:InstallBuiltInThemePresets(Library.ThemeManager)

if type(Library.ThemeManager) == "table" then
	local manager = Library.ThemeManager
	manager.__layer_original_names = manager.__layer_original_names or manager.Names

	const retired = {
		amethyst = true, rose = true, contrast = true, light = true,
		graphite = true, midnight = true, ocean = true, forest = true, ember = true,
		lavender = true, mocha = true, ice = true, aurora = true, sandstone = true,
	}

	manager.Names = function(self)
		local names = {}
		const seen = table.clone(retired)

		for _, name in self.Order or {} do
			if type(name) == "string" and self.Presets and self.Presets[name] and not seen[name] then
				table.insert(names, name)
				seen[name] = true
			end
		end

		local missing = {}
		for name in self.Presets or {} do
			if type(name) == "string" and not seen[name] then
				table.insert(missing, name)
			end
		end
		table.sort(missing)

		for _, name in missing do
			table.insert(names, name)
		end

		return names
	end
end

Library:OnRepaint(function()
	if Library.theme_fade then
		return
	end
	local detected = Library:DetectThemePresetName()
	if detected then
		Library:SyncThemePresetControl(detected)
	end

	if Library.DirtyBaseline and not Library.LoadingConfig then
		task.defer(function()
			if Library.DirtyBaseline and not Library.LoadingConfig then
				Library:RefreshDirty()
			end
		end)
	end
end)

return Library
end)()
