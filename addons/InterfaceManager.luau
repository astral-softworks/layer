return function(Library)
	local InterfaceManager = {}
	InterfaceManager.Library = Library
	InterfaceManager.Folder = "layer.app"
	InterfaceManager.Flags = {
		"interface_menu_key",
		"interface_scale",
	}

	function InterfaceManager:SetLibrary(lib)
		self.Library = lib or Library
	end

	function InterfaceManager:SetWindow(window)
		self.Window = window
	end

	function InterfaceManager:SetFolder(folder)
		self.Folder = folder
		self.Library:BuildFolders(folder)
	end

	function InterfaceManager:GetWindow()
		return self.Window or self.Library.Windows[1]
	end

	function InterfaceManager:BuildInterfaceSection(tab, column)
		self.Settings = self.Settings or {
			MenuKey = self.Library:GetToggleKeyValue(),
			Scale = 100,
			Hotkeys = false,
			Watermark = true,
		}

		self.Settings.MenuKey = self.Library:GetToggleKeyValue()

		local section = tab:Section("interface", column or 1)

		local menuKey = section:Keybind({
			Text = "menu key",
			Flag = "interface_menu_key",
			MenuToggle = true,
			Default = self.Settings.MenuKey,
			OnChanged = function(key)
				self.Settings.MenuKey = key or ""
			end,
		})

		section:Keybind({
			Text = "players key",
			Flag = "interface_players_key",
			PlayersToggle = true,
			Default = self.Settings.PlayersKey,
			OnChanged = function(key) self.Settings.PlayersKey = key or "" end,
			Callback = function() self.Library:TogglePlayers(self:GetWindow()) end,
		})

		local scale = section:Slider({
			Text = "ui scale",
			Flag = "interface_scale",
			Min = 70,
			Max = 130,
			Suffix = "%",
			Default = self.Settings.Scale,
			Callback = function(v)
				self.Settings.Scale = v
				local win = self:GetWindow()
				if win then
					win:SetUserScale(v / 100)
				end
			end,
		})

		local hotkeys = section:Toggle({
			Text = "hotkeys panel",
			Flag = "interface_hotkeys",
			Hint = "shows active keybinds on screen",
			Default = self.Settings.Hotkeys == true,
			Callback = function(state)
				self.Settings.Hotkeys = state
				self.Library:SetHotkeysVisible(state)
			end,
		})

		local watermark = section:Toggle({
			Text = "dynamic island",
			Flag = "interface_watermark",
			Hint = "shows the island and its side bubbles",
			Default = self.Settings.Watermark ~= false,
			Callback = function(state)
				self.Settings.Watermark = state
				self.Library:SetWatermarkVisible(state)
			end,
		})

		watermark:Gear(function(options)
			options:Toggle({
				Text = "toggle activity",
				Flag = "interface_watermark_activity",
				Default = self.Library.WatermarkActivityEnabled ~= false,
				Callback = function(state)
					self.Library:SetWatermarkActivityVisible(state)
				end,
			})

			local fields = {
				{ Key = "fps", Label = "show FPS" },
				{ Key = "ping", Label = "show ping" },
				{ Key = "game", Label = "show game" },
				{ Key = "status", Label = "show status" },
			}
			for _, field in fields do
				local key = field.Key
				options:Toggle({
					Text = field.Label,
					Flag = "interface_watermark_" .. key,
					Default = not self.Library.WatermarkHiddenOptions[key],
					Callback = function(state)
						self.Library:SetWatermarkOptionVisible(key, state)
					end,
				})
			end
		end)

		section:ButtonRow({
			{
				Text = "server hop",
				Callback = function()
					self.Library:ServerBrowser():ServerHop()
				end,
			},
			{
				Text = "rejoin",
				Callback = function()
					self.Library:ServerBrowser():Rejoin()
				end,
			},
		})

		section:Button({
			Text = "unload",
			Callback = function()
				local window = self:GetWindow()
				if not window then
					return self.Library:Destroy()
				end
				window:Confirm({
					Title = "unload",
					Text = "Unload the interface? Unsaved changes will be lost.",
					Confirm = "unload",
					Cancel = "cancel",
					OnConfirm = function()
						self.Library:Destroy()
					end,
				})
			end,
		})

		scale:Set(self.Settings.Scale)
		hotkeys:Set(self.Settings.Hotkeys == true)
		watermark:Set(self.Settings.Watermark ~= false)

		self.Section = section
		return section
	end

	function Library:Warn(title, text, duration)
		return self:Notify({
			Title = title,
			Text = text,
			Duration = duration,
			Style = "warning",
		})
	end

	function Library:Error(title, text, duration)
		return self:Notify({
			Title = title,
			Text = text,
			Duration = duration,
			Style = "danger",
		})
	end

	function Library:Success(title, text, duration)
		return self:Notify({
			Title = title,
			Text = text,
			Duration = duration,
			Style = "success",
		})
	end

	return InterfaceManager
end
