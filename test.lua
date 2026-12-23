--[[
	LRXUI Runtime Test Harness (test.lua)
	=====================================

	Tests the public API of an ALREADY-LOADED library.lua.
	DO NOT load library.lua from this file — launch library.lua first,
	then run this test file separately in your authorized private
	testing environment.

	The Library object is expected to be exposed globally via
	getgenv().Library (or _G.Library as fallback), as set by
	library.lua at load time.

	Each test uses pcall and reports PASS / FAIL / SKIPPED.
	Tests clean up all created UI objects and connections.
	Library:Unload() is called ONLY in the final test so all
	preceding tests share the same live Library instance.
]]

local Test = {}
local results = {}
local passed = 0
local failed = 0
local skipped = 0

local function report(name, status, message)
	results[#results + 1] = { name = name, status = status, message = message or "" }
	if status == "PASS" then
		passed += 1
	elseif status == "FAIL" then
		failed += 1
	else
		skipped += 1
	end
	print(string.format("[%s] %s%s", status, name, message ~= "" and " - " .. message or ""))
end

-----------------------------------------------------------------------
-- Resolve the already-loaded Library from its public global reference.
-----------------------------------------------------------------------
local function resolveLibrary()
	local env = _G

	if type(getgenv) == "function" then
		local success, result = pcall(getgenv)

		if success and type(result) == "table" then
			env = result
		end
	end

	local lib = env.Library or env.LRXLibrary

	if not lib and env ~= _G then
		lib = _G.Library or _G.LRXLibrary
	end

	return lib
end

local Library = resolveLibrary()


if not Library then
	report("Library Initialization", "FAIL", "Library object not found in globals — expected getgenv().Library or _G.Library")
	print("[FATAL] Library object not found in globals.")
	print("       Launch library.lua first, then run test.lua.")
	print("       Expected: getgenv().Library or _G.Library")
	return Test
end

-- Confirm Library looks like a real LRXUI framework table
if type(Library) ~= "table" then
	print("[FATAL] Library global is not a table (type: " .. type(Library) .. ")")
	print("       Launch library.lua first, then run test.lua.")
	return Test
end

-- Verify essential Library members before running any tests
local missingMembers = {}
for _, name in ipairs({ "CreateWindow", "Scheme", "GiveSignal", "Signals", "Unload" }) do
	if Library[name] == nil then
		table.insert(missingMembers, name)
	end
end
if #missingMembers > 0 then
	report("Library Initialization", "FAIL", "Library missing required members: " .. table.concat(missingMembers, ", "))
	print("[FATAL] Library object is missing required members: " .. table.concat(missingMembers, ", "))
	print("       The global 'Library' may not be the LRXUI framework, or library.lua was not fully loaded.")
	print("       Launch library.lua first, then run test.lua.")
	return Test
end

if type(Library.CreateWindow) ~= "function" then
	print("[FATAL] Library.CreateWindow is not a function — object may not be the LRXUI framework")
	return Test
end

-----------------------------------------------------------------------
-- TEST 1: Library Initialization (verify already-loaded Library API)
-----------------------------------------------------------------------
local function testLibraryInit()
	-- Check essential public APIs exist
	local required = {
		"CreateWindow",
		"Notify",
		"Dialog",
		"Confirm",
		"InfoPopup",
		"AddTooltip",
		"AddContextMenu",
		"SetWatermark",
		"SetWatermarkVisibility",
		"Unload",
		"OnUnload",
		"SetFont",
		"SetNotifySide",
		"SetDPIScale",
		"GetIcon",
		"Validate",
		"SafeCallback",
		"GiveSignal",
	}
	for _, name in ipairs(required) do
		if type(Library[name]) ~= "function" then
			report("Library Initialization", "FAIL", "Missing Library." .. name)
			return
		end
	end

	-- Check Scheme exists with key colors
	if Library.Scheme == nil then
		report("Library Initialization", "FAIL", "Library.Scheme is nil — Library object missing Scheme field")
		return
	end
	if type(Library.Scheme) ~= "table" then
		report("Library Initialization", "FAIL", "Library.Scheme is not a table (type: " .. type(Library.Scheme) .. ")")
		return
	end
	for _, key in ipairs({ "BackgroundColor", "MainColor", "AccentColor", "FontColor", "OutlineColor" }) do
		if Library.Scheme[key] == nil then
			report("Library Initialization", "FAIL", "Library.Scheme." .. key .. " is nil")
			return
		end
	end

	report("Library Initialization", "PASS", "All core APIs present on live Library")
end

-----------------------------------------------------------------------
-- TEST 2: Window Creation
-----------------------------------------------------------------------
local function testWindowCreation()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({
			Title = "Test Window",
			Footer = "Test Footer",
			Size = UDim2.fromOffset(600, 400),
			CornerRadius = 8,
			AutoShow = false,
		})
		if type(window) ~= "table" then
			error("CreateWindow did not return a table")
		end
		if type(window.AddTab) ~= "function" then
			error("Window missing AddTab method")
		end
		if type(window.SetFooterText) ~= "function" then
			error("Window missing SetFooterText method")
		end
		if type(Library.Toggle) ~= "function" then
			error("CreateWindow did not initialize Library.Toggle")
		end
		-- Verify footer
		window:SetFooterText("Updated Footer")
	end)

	if ok then
		report("Window Creation", "PASS", "Window created, footer updated")
	else
		report("Window Creation", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 3: Tab Creation
-----------------------------------------------------------------------
local function testTabCreation()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Tab Test", AutoShow = false })
		local tab = window:AddTab("Test Tab")
		if type(tab) ~= "table" then
			error("AddTab did not return a table")
		end
		if type(tab.AddGroupbox) ~= "function" then
			error("Tab missing AddGroupbox method")
		end
		if type(tab.Resize) ~= "function" then
			error("Tab missing Resize method")
		end
		if type(tab.Show) ~= "function" or type(tab.Hide) ~= "function" then
			error("Tab missing Show/Hide methods")
		end
	end)

	if ok then
		report("Tab Creation", "PASS", "Tab created with AddGroupbox, Show, Hide, Resize")
	else
		report("Tab Creation", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 4: Groupbox Creation
-----------------------------------------------------------------------
local function testGroupboxCreation()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "GB Test", AutoShow = false })
		local tab = window:AddTab("GB Tab")
		local gb = tab:AddGroupbox({ Name = "Test Groupbox" })
		if type(gb) ~= "table" then
			error("AddGroupbox did not return a table")
		end
		-- Verify groupbox creation methods exist
		local expected = {
			"AddButton",
			"AddCheckbox",
			"AddToggle",
			"AddInput",
			"AddSlider",
			"AddDropdown",
			"AddDivider",
			"AddSpacer",
		"AddLabel",
		"AddValueDropdown",
		"AddViewport",
		"AddImage",
		"AddDependencyBox",
		"AddDependencyGroupbox",
	}
		for _, name in ipairs(expected) do
			if type(gb[name]) ~= "function" then
				error("Groupbox missing " .. name)
			end
		end
		-- Legacy aliases
		for _, name in ipairs({ "AddButtonxx", "AddButton_original", "AddToggle_org", "AddInput_old" }) do
			if type(gb[name]) ~= "function" then
				error("Groupbox missing legacy alias " .. name)
			end
		end
	end)

	if ok then
		report("Groupbox Creation", "PASS", "All groupbox creation methods present")
	else
		report("Groupbox Creation", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 5: Buttons and Callbacks
-----------------------------------------------------------------------
local function testButtons()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Btn Test", AutoShow = false })
		local tab = window:AddTab("Btn Tab")
		local gb = tab:AddGroupbox({ Name = "Btn GB" })

		local clicked = false
		gb:AddButton("Test Button", function()
			clicked = true
		end)

		-- Verify button was created
		if #gb.Elements == 0 then
			error("No button elements created")
		end

		-- Check button has expected methods
		local btn = gb.Elements[1]
		if
			type(btn.SetDisabled) ~= "function"
			or type(btn.SetVisible) ~= "function"
			or type(btn.SetText) ~= "function"
		then
			error("Button missing SetDisabled/SetVisible/SetText")
		end

		-- Test SetDisabled
		btn:SetDisabled(true)
		if btn.Disabled ~= true then
			error("SetDisabled did not set Disabled flag")
		end
		btn:SetDisabled(false)

		-- Test SetVisible
		btn:SetVisible(false)
		if btn.Visible ~= false then
			error("SetVisible did not set Visible flag")
		end
		btn:SetVisible(true)

		-- Test SetText
		btn:SetText("New Text")
		if btn.Text ~= "New Text" then
			error("SetText did not update Text")
		end
	end)

	if ok then
		report("Buttons and Callbacks", "PASS", "Button created, disabled/visible/text toggled")
	else
		report("Buttons and Callbacks", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 6: Checkboxes and Toggles
-----------------------------------------------------------------------
local function testToggles()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Toggle Test", AutoShow = false })
		local tab = window:AddTab("Toggle Tab")
		local gb = tab:AddGroupbox({ Name = "Toggle GB" })

		-- AddToggle
		local toggleVal = false
		local tg = gb:AddToggle("Test Toggle", {
			Default = false,
			Callback = function(v)
				toggleVal = v
			end,
		})
		if type(tg) ~= "table" then
			error("AddToggle did not return a table")
		end
		if
			type(tg.SetValue) ~= "function"
			or type(tg.SetDisabled) ~= "function"
			or type(tg.SetVisible) ~= "function"
		then
			error("Toggle missing methods")
		end

		tg:SetValue(true)
		if toggleVal ~= true then
			error("Toggle callback did not fire or value not updated")
		end
		if tg.Value ~= true then
			error("Toggle.Value not updated")
		end

		tg:SetDisabled(true)
		if tg.Disabled ~= true then
			error("Toggle SetDisabled failed")
		end
		tg:SetDisabled(false)

		-- AddCheckbox (ForceCheckbox path)
		local cbVal = false
		local cb = gb:AddCheckbox("Test Checkbox", {
			Default = false,
			Callback = function(v)
				cbVal = v
			end,
		})
		cb:SetValue(true)
		if cbVal ~= true then
			error("Checkbox callback did not fire")
		end
	end)

	if ok then
		report("Checkboxes and Toggles", "PASS", "Toggle and checkbox created, callbacks fired")
	else
		report("Checkboxes and Toggles", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 7: Inputs
-----------------------------------------------------------------------
local function testInputs()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Input Test", AutoShow = false })
		local tab = window:AddTab("Input Tab")
		local gb = tab:AddGroupbox({ Name = "Input GB" })

		local inputVal = ""
		local inp = gb:AddInput("Test Input", {
			Default = "hello",
			Callback = function(v)
				inputVal = v
			end,
		})
		if type(inp) ~= "table" then
			error("AddInput did not return a table")
		end
		if
			type(inp.SetValue) ~= "function"
			or type(inp.SetDisabled) ~= "function"
			or type(inp.SetVisible) ~= "function"
			or type(inp.SetText) ~= "function"
		then
			error("Input missing methods")
		end

		inp:SetValue("world")
		if inputVal ~= "world" then
			error("Input callback did not fire")
		end
		if inp.Value ~= "world" then
			error("Input.Value not updated")
		end

		inp:SetDisabled(true)
		if inp.Disabled ~= true then
			error("Input SetDisabled failed")
		end
		inp:SetDisabled(false)

		inp:SetVisible(false)
		if inp.Visible ~= false then
			error("Input SetVisible failed")
		end
		inp:SetVisible(true)

		inp:SetText("label text")
		if inp.Text ~= "label text" then
			error("Input SetText failed")
		end
	end)

	if ok then
		report("Inputs", "PASS", "Input created, value/disabled/visible/text toggled")
	else
		report("Inputs", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 8: Sliders
-----------------------------------------------------------------------
local function testSliders()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Slider Test", AutoShow = false })
		local tab = window:AddTab("Slider Tab")
		local gb = tab:AddGroupbox({ Name = "Slider GB" })

		local sliderVal = 0
		local sl = gb:AddSlider("Test Slider", {
			Default = 50,
			Min = 0,
			Max = 100,
			Callback = function(v)
				sliderVal = v
			end,
		})
		if type(sl) ~= "table" then
			error("AddSlider did not return a table")
		end
		if type(sl.SetValue) ~= "function" or type(sl.SetMin) ~= "function" or type(sl.SetMax) ~= "function" then
			error("Slider missing methods")
		end

		sl:SetValue(75)
		if sliderVal ~= 75 then
			error("Slider callback did not fire")
		end
		if sl.Value ~= 75 then
			error("Slider.Value not updated")
		end

		sl:SetMin(10)
		sl:SetMax(90)
		if sl.Min ~= 10 or sl.Max ~= 90 then
			error("Slider Min/Max not updated")
		end

		sl:SetDisabled(true)
		if sl.Disabled ~= true then
			error("Slider SetDisabled failed")
		end
		sl:SetDisabled(false)
	end)

	if ok then
		report("Sliders", "PASS", "Slider created, value/min/max/disabled toggled")
	else
		report("Sliders", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 9: Dropdowns
-----------------------------------------------------------------------
local function testDropdowns()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Dropdown Test", AutoShow = false })
		local tab = window:AddTab("Dropdown Tab")
		local gb = tab:AddGroupbox({ Name = "Dropdown GB" })

		local ddVal = nil
		local dd = gb:AddDropdown("Test Dropdown", {
			Values = { "Option A", "Option B", "Option C" },
			Callback = function(v)
				ddVal = v
			end,
		})
		if type(dd) ~= "table" then
			error("AddDropdown did not return a table")
		end
		if
			type(dd.SetValue) ~= "function"
			or type(dd.SetValues) ~= "function"
			or type(dd.SetDisabled) ~= "function"
		then
			error("Dropdown missing methods")
		end

		dd:SetValue("Option B")
		if ddVal ~= "Option B" then
			error("Dropdown callback did not fire")
		end

		dd:SetValues({ "X", "Y" })
		if #dd.Values ~= 2 then
			error("Dropdown SetValues failed")
		end

		dd:SetDisabled(true)
		if dd.Disabled ~= true then
			error("Dropdown SetDisabled failed")
		end
		dd:SetDisabled(false)
	end)

	if ok then
		report("Dropdowns", "PASS", "Dropdown created, value/values/disabled toggled")
	else
		report("Dropdowns", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 15: Dropdown Compatibility (FormatDisplayValue, Searchable, defaults, SetVisible, SetText, SetValues)
-----------------------------------------------------------------------
local function testDropdownCompat()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Dropdown Compat Test", AutoShow = false })
		local tab = window:AddTab("Dropdown Compat Tab")
		local gb = tab:AddGroupbox({ Name = "Dropdown Compat GB" })

		-- Helper: navigate popup hierarchy to find SearchInput and List
		local function findPopupParts(dropdown)
			local popup = dropdown.Menu and dropdown.Menu.Menu
			if not popup then
				return nil, nil
			end

			local popupBody = nil
			for _, child in ipairs(popup:GetChildren()) do
				if child:IsA("Frame") then
					for _, gc in ipairs(child:GetChildren()) do
						if gc:IsA("TextBox") then
							popupBody = child
							break
						end
					end
				end
				if popupBody then
					break
				end
			end

			if not popupBody then
				return nil, nil
			end

			local searchInput, list = nil, nil
			for _, child in ipairs(popupBody:GetChildren()) do
				if child:IsA("TextBox") then
					searchInput = child
				end
				if child:IsA("ScrollingFrame") then
					list = child
				end
			end

			return searchInput, list
		end

		-- Helper: count visible TextButton entries in a List
		local function countVisibleButtons(list)
			if not list then
				return 0
			end
			local count = 0
			for _, child in ipairs(list:GetChildren()) do
				if child:IsA("TextButton") and child.Visible then
					count = count + 1
				end
			end
			return count
		end

		-- Helper: find a TextButton by exact Text in a List
		local function findButtonText(list, text)
			if not list then
				return nil
			end
			for _, child in ipairs(list:GetChildren()) do
				if child:IsA("TextButton") and child.Text == text then
					return child
				end
			end
			return nil
		end

		-- TEST 1 & 2: FormatDisplayValue closed display + Value preservation
		local dd = gb:AddDropdown("Skin Dropdown", {
			Text = "Skin",
			Values = { "skin_id_1", "skin_id_2", "skin_id_3" },
			Default = "skin_id_1",
			FormatDisplayValue = function(v)
				return "Skin: " .. v
			end,
			Callback = function(v) end,
		})

		-- Default resolution: valid default selected
		if dd.Value ~= "skin_id_1" then
			error("Default value not resolved: expected 'skin_id_1', got " .. tostring(dd.Value))
		end

		-- Value preservation: Value stays raw after Display
		dd:Display()
		if dd.Value ~= "skin_id_1" then
			error("Value was corrupted by Display()")
		end

		-- Closed display shows formatted text via Display button on Holder
		local displayButton = dd.Holder and dd.Holder:FindFirstChildOfClass("TextButton")
		if not displayButton then
			error("Could not find Display button on Holder")
		end
		if displayButton.Text ~= "Skin: skin_id_1" then
			error("Closed display should show formatted text, got: " .. tostring(displayButton.Text))
		end

		-- TEST 3: Popup FormatDisplayValue -- entries show formatted text, Value unchanged
		dd.Menu:Open()
		if not dd.Menu.Active then
			error("Dropdown menu did not open")
		end

		local si, list = findPopupParts(dd)
		if not list then
			error("Could not find List in popup")
		end

		local formattedButton = findButtonText(list, "Skin: skin_id_1")
		if not formattedButton then
			error("Popup entry should show formatted text 'Skin: skin_id_1'")
		end

		-- Underlying Value remains raw after opening popup
		if dd.Value ~= "skin_id_1" then
			error("Value was corrupted after opening popup")
		end

		dd.Menu:Close()

		-- TEST 4: Searchable filtering -- case-insensitive substring match
		local searchDd = gb:AddDropdown("Search Dropdown", {
			Text = "Search",
			Values = { "Apple", "Banana", "Pineapple", "Orange" },
			Searchable = true,
		})

		local ssi, slist = findPopupParts(searchDd)
		if not ssi then
			error("Could not find SearchInput in popup")
		end
		if not slist then
			error("Could not find List in popup")
		end

		searchDd.Menu:Open()
		if not searchDd.Menu.Active then
			error("Search dropdown menu did not open")
		end

		-- All 4 options visible before search
		local beforeCount = countVisibleButtons(slist)
		if beforeCount ~= 4 then
			error("Expected 4 visible options before search, got " .. tostring(beforeCount))
		end

		-- Search for "apple" (case-insensitive substring): Apple + Pineapple match
		ssi.Text = "apple"
		searchDd:BuildDropdownList(true)

		local afterCount = countVisibleButtons(slist)
		if afterCount ~= 2 then
			error("Expected 2 visible options after searching 'apple' (Apple, Pineapple), got " .. tostring(afterCount))
		end

		local appleButton = findButtonText(slist, "Apple")
		local pineappleButton = findButtonText(slist, "Pineapple")
		if not appleButton then
			error("Expected 'Apple' to match search 'apple'")
		end
		if not pineappleButton then
			error("Expected 'Pineapple' to match search 'apple'")
		end

		searchDd.Menu:Close()

		-- TEST 5: Invalid default leaves value nil
		local badDd = gb:AddDropdown("Bad Default Dropdown", {
			Values = { "A", "B", "C" },
			Default = "NotInList",
		})
		if badDd.Value ~= nil then
			error("Invalid default should leave Value nil, got: " .. tostring(badDd.Value))
		end

		-- TEST 6: SetVisible
		dd:SetVisible(false)
		if dd.Holder.Visible ~= false then
			error("SetVisible(false) did not hide Holder")
		end
		dd:SetVisible(true)
		if dd.Holder.Visible ~= true then
			error("SetVisible(true) did not show Holder")
		end

		-- TEST 7: SetText
		dd:SetText("New Label")
		if dd.Text ~= "New Label" then
			error("SetText did not update Text")
		end

		-- TEST 8: SetValues clears stale selection when value no longer available
		dd:SetValue("skin_id_2")
		if dd.Value ~= "skin_id_2" then
			error("SetValue did not work")
		end
		dd:SetValues({ "skin_id_1", "skin_id_3" })
		if dd.Value ~= nil then
			error("SetValues should clear stale selection, got: " .. tostring(dd.Value))
		end

		-- TEST 8b: SetValues preserves valid selection when still available
		dd:SetValue("skin_id_1")
		if dd.Value ~= "skin_id_1" then
			error("SetValue did not work for skin_id_1")
		end
		dd:SetValues({ "skin_id_1", "skin_id_3", "skin_id_2" })
		if dd.Value ~= "skin_id_1" then
			error("SetValues should preserve valid selection, got: " .. tostring(dd.Value))
		end
	end)

	if ok then
		report("Dropdown Compatibility", "PASS", "FormatDisplayValue popup, search filtering, defaults, SetVisible, SetText, SetValues verified")
	else
		report("Dropdown Compatibility", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 10: KeyPicker and ColorPicker
-----------------------------------------------------------------------
local function testKeyPickerColorPicker()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "KP/CP Test", AutoShow = false })
		local tab = window:AddTab("KP/CP Tab")
		local gb = tab:AddGroupbox({ Name = "KP/CP GB" })

		-- KeyPicker on a label (addons supported on Label/Toggle, not Groupbox)
		local kpVal = "None"
		local kpLabel = gb:AddLabel("KeyPicker Label")
		kpLabel:AddKeyPicker("Test KeyPicker", {
			Default = "None",
			Mode = "Toggle",
			Callback = function(v)
				kpVal = v
			end,
		})
		local kp = Library.Options["Test KeyPicker"]
		if type(kp) ~= "table" then
			error("AddKeyPicker did not store picker in Library.Options")
		end
		if type(kp.SetValue) ~= "function" or type(kp.GetState) ~= "function" then
			error("KeyPicker missing methods")
		end

		-- ColorPicker on a label
		local cpVal = Color3.new(1, 0, 0)
		local cpLabel = gb:AddLabel("ColorPicker Label")
		cpLabel:AddColorPicker("Test ColorPicker", {
			Default = Color3.new(1, 0, 0),
			Callback = function(v)
				cpVal = v
			end,
		})
		local cp = Library.Options["Test ColorPicker"]
		if type(cp) ~= "table" then
			error("AddColorPicker did not store picker in Library.Options")
		end
		if type(cp.SetValue) ~= "function" or type(cp.SetValueRGB) ~= "function" then
			error("ColorPicker missing methods")
		end

		cp:SetValueRGB(Color3.new(0, 1, 0), 0)
		if cpVal.R ~= 0 or cpVal.G ~= 1 or cpVal.B ~= 0 then
			error("ColorPicker callback did not fire")
		end
	end)

	if ok then
		report("KeyPicker and ColorPicker", "PASS", "KeyPicker and ColorPicker created")
	else
		report("KeyPicker and ColorPicker", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 11: Notifications
-----------------------------------------------------------------------
local function testNotifications()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Notify Test", AutoShow = false })
		Library:Notify("Test notification", 2)
		Library:Notify({ Title = "Titled Notify", Description = "With description", Time = 2 })
		task.wait(0.5)
	end)

	if ok then
		report("Notifications", "PASS", "Notifications created")
	else
		report("Notifications", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 12: Dialogs and Popups
-----------------------------------------------------------------------
local function testDialogs()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Dialog Test", AutoShow = false })

		-- Confirm dialog
		local confirmed = false
		Library:Confirm({
			Title = "Confirm Test",
			Description = "Are you sure?",
			Callback = function(accepted)
				confirmed = accepted
			end,
		})

		-- Info popup
		Library:InfoPopup("Info Test", "This is info")

		task.wait(0.5)
	end)

	if ok then
		report("Dialogs and Popups", "PASS", "Confirm and InfoPopup created")
	else
		report("Dialogs and Popups", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 13: Tooltips
-----------------------------------------------------------------------
local function testTooltips()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Tooltip Test", AutoShow = false })
		local tab = window:AddTab("Tooltip Tab")
		local gb = tab:AddGroupbox({ Name = "Tooltip GB" })
		gb:AddButton("Tooltip Button", function() end)

		local btn = gb.Elements[1]
		if type(btn) ~= "table" then
			error("No button element for tooltip test")
		end

		-- AddTooltip returns a TooltipTable
		local tt = Library:AddTooltip("Test tooltip", "Disabled tooltip", btn.Base)
		if type(tt) ~= "table" then
			error("AddTooltip did not return a table")
		end
	end)

	if ok then
		report("Tooltips", "PASS", "Tooltip created and attached")
	else
		report("Tooltips", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 14: Mobile UI Behavior (where testable)
-----------------------------------------------------------------------
local function testMobileUI()
	local UserInputService = game:GetService("UserInputService")
	local isMobile = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	if not isMobile then
		report("Mobile UI Behavior", "SKIPPED", "Not running on mobile (no touch or has mouse)")
		return
	end

	local ok, err = pcall(function()
		local minHeight = Library.GetMinTouchHeight and Library:GetMinTouchHeight() or 44
		if minHeight < 44 then
			error("GetMinTouchHeight returned less than 44 on mobile")
		end

		local padX, padY = Library.GetTouchPadding and Library:GetTouchPadding()
		if not padX or not padY then
			error("GetTouchPadding did not return values")
		end
	end)

	if ok then
		report("Mobile UI Behavior", "PASS", "Touch target and padding verified on mobile")
	else
		report("Mobile UI Behavior", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 15: AddLabel (Size Parameter Backward Compatibility)
-----------------------------------------------------------------------
local function testAddLabel()
	local ok, err = pcall(function()
		local window = Library:CreateWindow({ Title = "Label Test", AutoShow = false })
		local tab = window:AddTab("Label Tab")
		local gb = tab:AddGroupbox({ Name = "Label GB" })

		-- Default positional: size 14
		local l1 = gb:AddLabel("Default Size")
		if type(l1) ~= "table" then
			error("AddLabel did not return a table")
		end
		if l1.Type ~= "Label" then
			error("AddLabel returned wrong type: " .. tostring(l1.Type))
		end
		if l1.TextLabel.TextSize ~= 14 then
			error("Default label size should be 14, got " .. tostring(l1.TextLabel.TextSize))
		end

		-- Positional size 12
		local l2 = gb:AddLabel("Small Label", false, 12)
		if l2.TextLabel.TextSize ~= 12 then
			error("Size 12 label should have TextSize 12, got " .. tostring(l2.TextLabel.TextSize))
		end

		-- Positional size 14
		local l3 = gb:AddLabel("Normal Label", false, 14)
		if l3.TextLabel.TextSize ~= 14 then
			error("Size 14 label should have TextSize 14, got " .. tostring(l3.TextLabel.TextSize))
		end

		-- Table form with Size = 12
		local l4 = gb:AddLabel({ Text = "Table Label", Size = 12 })
		if l4.TextLabel.TextSize ~= 12 then
			error("Table label size should be 12, got " .. tostring(l4.TextLabel.TextSize))
		end

		-- SetText updates text
		l1:SetText("Updated Default Size")
		if l1.TextLabel.Text ~= "Updated Default Size" then
			error("SetText did not update label text")
		end

		-- SetVisible changes visibility
		l1:SetVisible(false)
		if l1.TextLabel.Visible ~= false then
			error("SetVisible(false) did not hide label")
		end
		l1:SetVisible(true)
		if l1.TextLabel.Visible ~= true then
			error("SetVisible(true) did not show label")
		end
	end)

	if ok then
		report("AddLabel", "PASS", "Label size, SetText, and SetVisible verified")
	else
		report("AddLabel", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- TEST 16: Unload and Cleanup (runs LAST — unloads the shared Library)
-----------------------------------------------------------------------
local function testUnload()
	local ok, err = pcall(function()
		-- Register an unload callback before unloading
		local unloaded = false
		Library:OnUnload(function()
			unloaded = true
		end)

		Library:Unload()

		if Library.Unloaded ~= true then
			error("Library.Unloaded not set to true")
		end
		if not unloaded then
			error("OnUnload callback did not fire")
		end
	end)

	if ok then
		report("Unload and Cleanup", "PASS", "Unload fired OnUnload callback")
	else
		report("Unload and Cleanup", "FAIL", tostring(err))
	end
end

-----------------------------------------------------------------------
-- Run all tests
-----------------------------------------------------------------------
local function runTests()
	print("========================================")
	print("LRXUI Runtime Test Harness")
	print("========================================")
	print("Using already-loaded Library object")
	print("========================================")

	testLibraryInit()
	testWindowCreation()
	testTabCreation()
	testGroupboxCreation()
	testButtons()
	testToggles()
	testInputs()
	testSliders()
	testDropdowns()
	testKeyPickerColorPicker()
	testNotifications()
	testDialogs()
	testTooltips()
	testMobileUI()
	testAddLabel()
	testDropdownCompat()
	testUnload()

	print("========================================")
	print(string.format("Results: %d PASS, %d FAIL, %d SKIPPED (Total: %d)", passed, failed, skipped, #results))
	print("========================================")

	for _, r in ipairs(results) do
		print(string.format("  [%s] %s", r.status, r.name))
	end
end

-- Auto-run when loaded in Roblox
runTests()

return Test
