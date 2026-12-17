local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

local c = {
	bg = "#0F1220",
	bar = "#0B0E18",
	fg = "#7F88A8",
	dim = "#66708F",
	bright = "#EEF0F8",
	sel = "#23293D",
	tab_active = "#232A44",
	tab_hover = "#20263A",
	tab_idle = "#141827",
	purple = "#B88BDC",
	cyan = "#79CCD4",
	blue = "#7092E6",
}

config.window_decorations = "RESIZE"
config.window_padding = { left = 10, right = 10, top = 8, bottom = 8 }
config.inactive_pane_hsb = { saturation = 0.58, brightness = 0.50 }
-- Windows 11 only: blurs the desktop behind the transparency
-- config.win32_system_backdrop = "Acrylic"

config.animation_fps = 60
config.max_fps = 120

config.default_cursor_style = "BlinkingBar"
config.cursor_blink_rate = 700
config.cursor_blink_ease_in = "EaseOut"
config.cursor_blink_ease_out = "EaseOut"

config.audible_bell = "Disabled"
config.visual_bell = {
	fade_in_function = "EaseIn",
	fade_in_duration_ms = 75,
	fade_out_function = "EaseOut",
	fade_out_duration_ms = 200,
}

-- Desktop show-through = (1 - GIF_OPACITY) * (1 - TINT_OPACITY), ~9% here
local GIF_OPACITY = 0.55
local TINT_OPACITY = 0.80 -- navy layer over the GIF; higher = more readable text
local GIF_BRIGHTNESS = 0.6

-- Lives next to this config file (Windows side, not inside WSL)
local gif_path = wezterm.config_dir .. "/background.gif"

local function file_exists(path)
	local f = io.open(path, "r")
	if f then
		f:close()
		return true
	end
	return false
end

local gif_layers = {
	{
		source = { File = { path = gif_path, speed = 1.0 } }, -- speed: 0.5 = half speed
		width = "Cover", -- fills the window, cropping edges if the aspect differs
		height = "Cover",
		horizontal_align = "Center",
		vertical_align = "Middle",
		repeat_x = "NoRepeat",
		repeat_y = "NoRepeat",
		opacity = GIF_OPACITY,
		hsb = { brightness = GIF_BRIGHTNESS, saturation = 0.9, hue = 1.0 },
	},
	{
		source = { Color = c.bg },
		width = "100%",
		height = "100%",
		opacity = TINT_OPACITY,
	},
}

-- Used when there's no GIF, or it's toggled off with Ctrl+Shift+B
local plain_layers = {
	{
		source = { Color = c.bg },
		width = "100%",
		height = "100%",
		opacity = 0.97,
	},
	{
		source = {
			Gradient = {
				colors = { c.bg, "#1B1633", c.bg, "#10203A" },
				orientation = { Linear = { angle = -45.0 } },
			},
		},
		width = "100%",
		height = "100%",
		opacity = 0.25,
	},
}

local function build_background(use_gif)
	if use_gif and file_exists(gif_path) then
		return gif_layers
	end
	return plain_layers
end

config.background = build_background(true)

config.colors = {
	foreground = c.fg,
	background = c.bg,
	cursor_bg = "#C8D0F0",
	cursor_border = "#C8D0F0",
	selection_bg = c.sel,
	selection_fg = "#FFFFFF",
	visual_bell = c.sel,

	ansi = { "#0F1220", "#C95B65", "#6FA77E", "#B79B52", "#4F73C9", "#9F73C9", "#5FAFB7", "#9AA3C6" },
	brights = { "#31384F", "#E97B84", "#86C793", "#D7BF76", "#7092E6", "#B88BDC", "#79CCD4", "#F2F4FF" },

	tab_bar = {
		background = c.bar,
		active_tab = { bg_color = c.tab_active, fg_color = c.bright },
		inactive_tab = { bg_color = c.bar, fg_color = c.dim },
		inactive_tab_hover = { bg_color = c.tab_hover, fg_color = "#FFFFFF" },
		new_tab = { bg_color = c.bar, fg_color = c.dim },
		new_tab_hover = { bg_color = c.tab_hover, fg_color = "#FFFFFF" },
	},
}

config.enable_tab_bar = true
config.hide_tab_bar_if_only_one_tab = false
config.use_fancy_tab_bar = false -- fancy bar doesn't render the pill edges cleanly
config.tab_max_width = 32
config.show_new_tab_button_in_tab_bar = true

-- Nerd Font glyphs (bundled with WezTerm)
local PILL_L = "\u{E0B6}"
local PILL_R = "\u{E0B4}"

-- Matched against the tab title; add your own tools here
local function icon_for(title)
	local t = title:lower()
	if t:find("n?vim") then
		return "\u{E62B}"
	end
	if t:find("git") then
		return "\u{E702}"
	end
	if t:find("python") then
		return "\u{E73C}"
	end
	if t:find("node") or t:find("npm") then
		return "\u{E718}"
	end
	if t:find("ssh") then
		return "\u{F0318}"
	end
	if t:find("htop") or t:find("btop") then
		return "\u{F0EC}"
	end
	return "\u{F489}"
end

wezterm.on("format-tab-title", function(tab, _, _, _, hover, max_width)
	local title = tab.active_pane.title or "Pane"
	local icon = icon_for(title)
	title = wezterm.truncate_right(title, max_width - 6)

	local bg, fg, icon_fg = c.tab_idle, c.dim, c.dim
	if tab.is_active then
		bg, fg, icon_fg = c.tab_active, c.bright, c.purple
	elseif hover then
		bg, fg, icon_fg = c.tab_hover, "#FFFFFF", c.cyan
	end

	return {
		{ Background = { Color = c.bar } },
		{ Foreground = { Color = bg } },
		{ Text = PILL_L },
		{ Background = { Color = bg } },
		{ Foreground = { Color = icon_fg } },
		{ Text = icon .. " " },
		{ Foreground = { Color = fg } },
		{ Text = title },
		{ Background = { Color = c.bar } },
		{ Foreground = { Color = bg } },
		{ Text = PILL_R .. " " },
	}
end)

-- Status bar animation frame rate (ms per frame)
config.status_update_interval = 250

local frame = 0
local sparkles = { "✦", "✧", "⋆", "✧" }
local TRACK = 8

local function bouncing_dot(f)
	local span = 2 * (TRACK - 1)
	local pos = f % span
	if pos >= TRACK then
		pos = span - pos
	end
	local s = ""
	for i = 0, TRACK - 1 do
		s = s .. (i == pos and "●" or "∙")
	end
	return s
end

wezterm.on("update-status", function(window, _)
	frame = frame + 1
	local sparkle = sparkles[(math.floor(frame / 2) % #sparkles) + 1]
	local colon = (math.floor(frame / 4) % 2 == 0) and ":" or " "
	local clock = wezterm.strftime("%H") .. colon .. wezterm.strftime("%M")

	window:set_right_status(wezterm.format({
		{ Foreground = { Color = c.purple } },
		{ Text = sparkle .. " " },
		{ Foreground = { Color = c.blue } },
		{ Text = bouncing_dot(frame) .. "  " },
		{ Foreground = { Color = c.bright } },
		{ Text = clock .. "  " },
	}))
end)

local gif_on = true

config.keys = {
	-- Toggle GIF background
	{
		key = "B",
		mods = "CTRL|SHIFT",
		action = wezterm.action_callback(function(window, _)
			gif_on = not gif_on
			local overrides = window:get_config_overrides() or {}
			overrides.background = build_background(gif_on)
			window:set_config_overrides(overrides)
		end),
	},
	{ key = "P", mods = "CTRL|SHIFT", action = act.ActivateCommandPalette },
}

config.default_domain = "WSL:Ubuntu-26.04"

return config
