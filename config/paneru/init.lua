---@diagnostic disable: undefined-global

paneru.setup({
	options = {
		focus_follows_mouse = true,
		mouse_follows_focus = true,
		preset_column_widths = { 0.25, 0.33, 0.5, 0.66, 0.75 },
		animation_speed = 20.0,
		create_virtual_workspace_automatically = true,
		reap_empty_workspaces = true,
	},
	padding = {
		top = 0,
		bottom = 10,
		left = 10,
		right = 10,
	},
	swipe = {
		sensitivity = 0.2,
		deceleration = 8.0,
		continuous = true,
		scroll = {
			modifier = "alt",
			vertical_modifier = "ctrl + alt",
		},
	},
	bindings = {
		["window focus west"] = "alt - h",
		["window focus east"] = "alt - l",
		["window focus north"] = "alt - k",
		["window focus south"] = "alt - j",
		["window swap west"] = "alt + cmd + shift - h",
		["window swap east"] = "alt + cmd + shift - l",
		["window swap north"] = "alt + shift - k",
		["window swap south"] = "alt + shift - j",
		["window center"] = "alt - c",
		["window grow"] = "alt - r",
		["window shrink"] = "alt + shift - r",
		["window fullwidth"] = "alt - f",
		["window manage"] = "alt + shift - t",
		["window stack"] = "alt - [",
		["window unstack"] = "alt - ]",
		["window tabbeddisplay"] = "alt - t",
		["window equalize"] = "alt + shift - e",
		["window virtual north"] = "cmd + alt - k",
		["window virtual south"] = "cmd + alt - j",
		["window virtualmove north"] = "cmd + alt + shift - k",
		["window virtualmove south"] = "cmd + alt + shift - j",
		["quit"] = "ctrl + alt - q",
	},
	decorations = {
		workspace_menu_status = false,
		workspace_popup_status = false,
		active = {
			border = {
				enabled = true,
				color = "#ffa500",
				width = 2.0,
				radius = 12.0,
			},
		},
		tab_indicator = {
			enabled = true,
			position = "left",
			width = 6.0,
			gap = 2.0,
			segment_gap = 4.0,
			active_color = "#00FFFF",
			inactive_color = "#666666",
		},
	},
	windows = {
		finder = {
			title = ".*",
			bundle_id = "com.apple.finder",
			floating = true,
		},
		reminders = {
			title = ".*",
			bundle_id = "com.apple.reminders",
			floating = true,
		},
		messages = {
			title = ".*",
			bundle_id = "com.apple.MobileSMS",
			floating = true,
		},
		notes = {
			title = ".*",
			bundle_id = "com.apple.Notes",
			floating = true,
		},
		settings = {
			title = ".*",
			bundle_id = "com.apple.systempreferences",
			floating = true,
		},
		raycast = {
			title = ".*",
			bundle_id = "com.raycast.macos",
			floating = true,
		},
		helium_bitwarden = {
			title = "Bitwarden",
			bundle_id = "net.imput.helium",
			floating = true,
		},
		kitty = {
			title = "INBOX",
			bundle_id = "net.kovidgoyal.kitty",
			floating = true,
		},
		stickies = {
			title = ".*",
			bundle_id = "com.apple.Stickies",
			floating = true,
		},
		thaw = {
			title = ".*",
			bundle_id = "com.stonerl.Thaw",
			floating = true,
		},
		hammerspoon = {
			title = ".*",
			bundle_id = "org.hammerspoon.Hammerspoon",
			floating = true,
		},
		pip = {
			title = "Picture.*(in)?.*[Pp]icture",
			floating = true,
		},
		tv = {
			title = ".*",
			bundle_id = "com.apple.TV",
			floating = true,
		},
		iina = {
			title = ".*",
			bundle_id = "com.colliderli.iina",
			floating = true,
		},
		all = {
			title = ".*",
			horizontal_padding = 6,
			vertical_padding = 6,
		},
	},
})

-- A window stacked in the same column as `id`, or nil if `id` is not stacked.
-- Compares rows because native macOS tabs share a column AND a row.
local function stack_sibling(id)
	for _, workspace in ipairs(paneru.query_state().virtual_workspaces) do
		local me
		for _, win in ipairs(workspace.windows) do
			if win.window_id == id and type(win.column) == "number" then
				me = win
			end
		end
		if me then
			for _, win in ipairs(workspace.windows) do
				if win.column == me.column and win.row ~= me.row then
					return win.window_id
				end
			end
		end
	end
end

-- Whether `id` is in a column displayed as tabs.
local function is_tabbed(id)
	for _, workspace in ipairs(paneru.query_state().virtual_workspaces) do
		for _, win in ipairs(workspace.windows) do
			if win.window_id == id and win.tabbed then
				return true
			end
		end
	end
	return false
end

-- Move the focused window west/east without swapping:
--   stacked     -> pull it out into its own column on that side
--   not stacked -> stack it at the bottom of the neighboring column, as the
--                  visible tab if that column is tabbed
local function move_window(direction)
	return function(ws)
		local id = ws:focused()
		if not id then
			return
		end

		local sibling = stack_sibling(id)
		if sibling then
			-- unstack() always puts the window to the right of its old column.
			local moved = ws:unstack(id)
			if direction == "west" then
				moved = moved:swap(id, sibling)
			end
			return moved
		end

		local onto = ws[direction](ws, id)
		if not onto then
			return -- no column in that direction
		end

		local moved = ws:stack(id, onto)
		if is_tabbed(onto) then
			-- stack() turned the column's tabs off; turn them back on with the
			-- moved window in front.
			moved = moved:tab(id, onto)
		end
		return moved
	end
end

paneru.bind("alt + shift - h", move_window("west"))
paneru.bind("alt + shift - l", move_window("east"))

