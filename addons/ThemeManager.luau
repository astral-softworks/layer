 

return function(Library)
	local HttpService = game:GetService("HttpService")
	local Theme = Library.Theme

	local ThemeManager = {}
	ThemeManager.Library = Library
	ThemeManager.Folder = "Facility"
	ThemeManager.Flags = { "theme_preset", "theme_accent" }
	ThemeManager.AutoSave = false
	ThemeManager.Current = "facility"

	ThemeManager.Keys = {
		{ "Accent", "accent" },
		{ "Highlight", "highlight" },
		{ "AccentSoft", "accent hover" },
		{ "AccentDim", "accent dim" },
		{ "Window", "window bg" },
		{ "WindowBorder", "window border" },
		{ "TopBar", "topbar bg" },
		{ "Section", "card bg" },
		{ "SectionBorder", "card border" },
		{ "Group", "group bg" },
		{ "GroupBorder", "group border" },
		{ "Field", "control bg" },
		{ "FieldHover", "control hover" },
		{ "Border", "control border" },
		{ "BorderSoft", "divider" },
		{ "PopupBg", "popup bg" },
		{ "PopupBorder", "popup border" },
		{ "Track", "slider track" },
		{ "Text", "text" },
		{ "TextDim", "text dim" },
		{ "TextBright", "text bright" },
		{ "TextMarked", "text warning" },
		{ "TextCode", "text success" },
		{ "Danger", "text danger" },
	}

	ThemeManager.Order = {
		"facility",
		"amethyst", "rose", "contrast", "light",
	}

	ThemeManager.Aliases = { aqua = "ocean", plum = "rose", darker = "midnight", typewriter = "forest" }

	ThemeManager.Presets = {
		facility   = { Bg = Color3.fromRGB(26, 26, 28),    Accent = Color3.fromRGB(232, 161, 168) },
		amethyst   = { Bg = Color3.fromRGB(18, 4, 32),     Accent = Color3.fromRGB(177, 51, 255) },
		rose       = { Bg = Color3.fromRGB(30, 18, 22),    Accent = Color3.fromRGB(200, 120, 170) },
		contrast   = { Bg = Color3.fromRGB(0, 0, 0),       Accent = Color3.fromRGB(86, 156, 214) },
		light      = { Bg = Color3.fromRGB(238, 238, 240), Accent = Color3.fromRGB(0, 103, 192), Light = true },
	}

	local function shade(color, amount)
		return Color3.fromRGB(
			math.clamp(color.R * 255 + amount, 0, 255),
			math.clamp(color.G * 255 + amount, 0, 255),
			math.clamp(color.B * 255 + amount, 0, 255))
	end

	local function tint(color, saturation, value)
		local h, s, v = color:ToHSV()
		return Color3.fromHSV(h, math.clamp(s * saturation, 0, 1), math.clamp(v * value, 0, 1))
	end

	local function toHex(color, alpha)
		return string.format("#%02X%02X%02X%02X",
			math.floor(color.R * 255 + 0.5),
			math.floor(color.G * 255 + 0.5),
			math.floor(color.B * 255 + 0.5),
			math.floor(math.clamp(alpha or 1, 0, 1) * 255 + 0.5))
	end

	local function fromHex(text)
		if typeof(text) == "Color3" then return text, 1 end
		if type(text) ~= "string" then return nil end
		local hex = string.gsub(string.gsub(text, "#", ""), "%s", "")
		if #hex < 6 then return nil end
		local r = tonumber(string.sub(hex, 1, 2), 16)
		local g = tonumber(string.sub(hex, 3, 4), 16)
		local b = tonumber(string.sub(hex, 5, 6), 16)
		if not r or not g or not b then return nil end
		local a = 255
		if #hex >= 8 then a = tonumber(string.sub(hex, 7, 8), 16) or 255 end
		return Color3.fromRGB(r, g, b), a / 255
	end

	function ThemeManager:SetLibrary(lib)
		self.Library = lib or Library
	end

	function ThemeManager:SetFolder(folder)
		self.Folder = folder
		self.Library:BuildFolders(folder)
	end

	function ThemeManager:Path()
		return self.Folder .. "/settings/theme.json"
	end

	function ThemeManager:Names()
		local names = {}
		for index, name in self.Order do names[index] = name end
		return names
	end

	function ThemeManager:SetAccent(color)
		color = fromHex(color)
		if not color then return false end
		Theme.Accent = color
		local preset = self.Presets[self.Current]
		Theme.Highlight = preset and preset.Highlight or color
		Theme.AccentSoft = tint(color, 0.78, 1.08)
		Theme.AccentDim = tint(color, 0.72, 0.64)
		self.Library:Repaint()
		if self.AutoSave then self:Save() end
		return true
	end

	function ThemeManager:Apply(name)
		self.Library:finish_theme_fade()
		name = self.Aliases[name] or name
		local preset = self.Presets[name]
		if not preset then return false end

		local bg = preset.Bg
		local step = preset.Light and -1 or 1

		Theme.Window = bg
		Theme.TopBar = shade(bg, 5 * step)
		Theme.Section = shade(bg, 3 * step)
		Theme.Group = shade(bg, 8 * step)
		Theme.Field = shade(bg, 14 * step)
		Theme.FieldHover = shade(bg, 22 * step)
		Theme.PopupBg = shade(bg, 12 * step)
		Theme.Track = shade(bg, 32 * step)

		Theme.WindowBorder = shade(bg, 26 * step)
		Theme.SectionBorder = shade(bg, 20 * step)
		Theme.GroupBorder = shade(bg, 28 * step)
		Theme.Border = shade(bg, 34 * step)
		Theme.BorderSoft = shade(bg, 19 * step)
		Theme.PopupBorder = shade(bg, 36 * step)

		if preset.Light then
			Theme.Text = Color3.fromRGB(70, 70, 76)
			Theme.TextDim = Color3.fromRGB(122, 122, 130)
			Theme.TextBright = Color3.fromRGB(24, 24, 28)
			Theme.TextMarked = Color3.fromRGB(158, 132, 30)
			Theme.TextCode = Color3.fromRGB(38, 138, 60)
			Theme.Danger = Color3.fromRGB(196, 58, 58)
		else
			Theme.Text = Color3.fromRGB(174, 174, 178)
			Theme.TextDim = Color3.fromRGB(108, 108, 113)
			Theme.TextBright = Color3.fromRGB(228, 228, 232)
			Theme.TextMarked = Color3.fromRGB(198, 198, 122)
			Theme.TextCode = Color3.fromRGB(96, 200, 96)
			Theme.Danger = Color3.fromRGB(226, 102, 102)
		end

		for key, color in preset.Colors or {} do
			if Theme[key] ~= nil and typeof(color) == "Color3" then
				Theme[key] = color
			end
		end

		if self.Library.RefinePresetSurfaces and not preset.Exact then
			self.Library:RefinePresetSurfaces(preset.Light == true)
		end

		self.Current = name
		self:SetAccent(preset.Accent)
		return true
	end

	function ThemeManager:Save()
		self.Library:finish_theme_fade()
		local alphas = self.Library.ThemeAlpha or {}
		local colors = {}
		for _, entry in self.Keys do
			colors[entry[1]] = toHex(Theme[entry[1]], alphas[entry[1]])
		end
		local ok, encoded = pcall(function()
			return HttpService:JSONEncode({
				Preset = self.Current,
				Colors = colors,
			})
		end)
		if ok then self.Library.FileSystem:Write(self:Path(), encoded) end
		return ok
	end

	function ThemeManager:Load()
		local raw = self.Library.FileSystem:Read(self:Path())
		if not raw then return false end
		local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
		if not ok or type(data) ~= "table" then return false end

		if data.Preset then self:Apply(data.Preset) end
		local repaint = false
		for key, hex in data.Colors or {} do
			local color, alpha = fromHex(hex)
			if color and Theme[key] ~= nil then
				self.Library:SetColor(key, color, alpha, true)
				repaint = true
			end
		end
		if repaint then
			self.Library:Repaint()
		end
		return true
	end

	function ThemeManager:Mount(window)
		window = window or self.Library.Windows[1]
		if not window then return nil end

		local alphas = self.Library.ThemeAlpha or {}
		local defaults = {}
		for _, entry in self.Keys do
			defaults[entry[1]] = Theme[entry[1]]
		end

		local modal = window:Modal({ Title = "theme", Width = 300, Height = 0.82, Dim = 0, Blur = 0 })
		local content = modal.Content
		local pickers = {}
		local presetBox
		local snapshot, snapshotAlphas, snapshotPreset
		local dirty = false

		local function syncPickers()
			for key, picker in pickers do
				picker:Set(Theme[key], alphas[key] or 1, true)
			end
		end

		local function takeSnapshot()
			snapshot, snapshotAlphas = {}, {}
			for _, entry in self.Keys do
				snapshot[entry[1]] = Theme[entry[1]]
				snapshotAlphas[entry[1]] = alphas[entry[1]] or 1
			end
			snapshotPreset = self.Current
			dirty = false
		end

		local function restoreSnapshot()
			if not snapshot then return end
			self.Library:finish_theme_fade()
			for key, color in snapshot do
				Theme[key] = color
				alphas[key] = snapshotAlphas[key]
			end
			self.Current = snapshotPreset
			self.Library:Repaint()
			syncPickers()
			if presetBox and snapshotPreset then presetBox:Set(snapshotPreset, true) end
			dirty = false
		end

		local grid
		local colorRows = {}
		content:Segmented({
			Options = { "presets", "colors" },
			Callback = function(view)
				grid.Instance.Visible = view == "presets"
				for _, row in colorRows do
					row.Visible = view == "colors"
				end
				syncPickers()
				modal.Scroller.CanvasPosition = Vector2.zero
				if view == "presets" then
					grid:Play(modal.Scroller)
				else
					self.Library:slide_in(colorRows)
				end
			end,
		})

		-- Hidden, but configs still save and load the preset through it.
		presetBox = content:Dropdown({
			Text = "preset",
			Flag = "theme_preset",
			Options = self:Names(),
			Default = self.Current,
			Search = false,
			Callback = function(name)
				if self:Apply(name) then
					syncPickers()
					dirty = true
				end
			end,
		})

		presetBox.Instance.Visible = false

		grid = content:ThemeGrid({
			Names = self:Names(),
			Presets = self.Presets,
			Current = function()
				return self.Current
			end,
			Callback = function(name)
				self.Library:fade_theme(function()
					presetBox:Set(name)
				end)
			end,
		})

		for _, entry in self.Keys do
			local key, label = entry[1], entry[2]
			pickers[key] = content:ColorPicker({
				Text = label,
				Tonal = true,
				Flag = false,
				Default = Theme[key],
				DefaultAlpha = alphas[key] or 1,
				Callback = function(color, alpha)
					-- SetAccent repaints after updating all of its derived colors.
					self.Library:SetColor(key, color, alpha, key == "Accent")
					dirty = true
					if key == "Accent" then
						self:SetAccent(color)
						syncPickers()
					elseif self.AutoSave then
						self:Save()
					end
				end,
			})
		end

		local reset = content:Button({
			Text = "reset colors",
			Callback = function()
				for key in defaults do
					alphas[key] = 1
				end
				if not self:Apply(self.Current) then
					for key, color in defaults do
						Theme[key] = color
					end
					self.Library:Repaint()
				end
				syncPickers()
				dirty = true
			end,
		})

		for _, entry in self.Keys do
			table.insert(colorRows, pickers[entry[1]].Instance)
		end
		table.insert(colorRows, reset.Instance)
		for _, row in colorRows do
			row.Visible = false
		end

		modal.OnClose = function()
			if not dirty or self.AutoSave then
				dirty = false
				return
			end
			window:Confirm({
				Title = "theme",
				Text = "Save the colour changes?",
				Confirm = "save",
				Cancel = "discard",
				OnConfirm = function()
					self:Save()
					dirty = false
				end,
				OnCancel = restoreSnapshot,
			})
		end

		window:IconAction("paintbrush", function()
			const opening = not modal.Open
			if opening then
				takeSnapshot()
				syncPickers()
				presetBox:Set(self.Current, true)
				grid.Refresh()
			end
			modal:Toggle()
			if not opening then
				return
			end
			if grid.Instance.Visible then
				grid:Play(modal.Scroller)
			else
				self.Library:slide_in(self.Library:in_view(colorRows, modal.Scroller))
			end
		end)

		self.Modal = modal
		self.Pickers = pickers
		return modal
	end

	return ThemeManager
end
