local gears = require("gears")
local awful = require("awful")
local wibox = require("wibox")
local menubar = require("menubar")
local desktop_icons = require("modules.desktop_icons")

-- Bubble-style taglist: one round, icon-bearing bubble per tag, coloured along
-- a blue -> green gradient. Hold the modkey to float each tag's number above
-- its bubble.

local M = {}

M.tags = {
	{ name = "term", icon = "" },
	{ name = "web", icon = "" },
	{ name = "code", icon = "" },
	{ name = "chat", icon = "" },
	{ name = "files", icon = "" },
	{ name = "music", icon = "" },
	{ name = "mail", icon = "" },
	{ name = "games", icon = "" },
	{ name = "misc", icon = "" },
}

M.bubble_size = 34
M.app_icon_size = 22
M.max_app_icons = 4
M.icon_font = "JetBrainsMono Nerd Font 14"
M.hue_start = 215 -- blue
M.hue_end = 145 -- green
M.tap_badges = true -- tap Super to toggle number badges (needs a Super_L grab, see setup())
M.show_time = 3 -- seconds the badges stay before fading
M.fade_time = 0.5

M.names = {}
for i, t in ipairs(M.tags) do
	M.names[i] = t.name
end

local function hsv_to_hex(h, s, v)
	local c = v * s
	local hp = (h % 360) / 60
	local x = c * (1 - math.abs(hp % 2 - 1))
	local r, g, b = 0, 0, 0
	if hp < 1 then r, g, b = c, x, 0
	elseif hp < 2 then r, g, b = x, c, 0
	elseif hp < 3 then r, g, b = 0, c, x
	elseif hp < 4 then r, g, b = 0, x, c
	elseif hp < 5 then r, g, b = x, 0, c
	else r, g, b = c, 0, x end
	local m = v - c
	local function byte(v)
		return math.floor(v * 255 + 0.5)
	end
	return string.format("#%02x%02x%02x", byte(r + m), byte(g + m), byte(b + m))
end

local function blend(a, b, t) -- t = amount of a
	local function parse(hex)
		return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
	end
	local ar, ag, ab = parse(a)
	local br, bg, bb = parse(b)
	return string.format(
		"#%02x%02x%02x",
		math.floor(ar * t + br * (1 - t) + 0.5),
		math.floor(ag * t + bg * (1 - t) + 0.5),
		math.floor(ab * t + bb * (1 - t) + 0.5)
	)
end

local n = #M.tags
local function color_for(i)
	local f = n > 1 and (i - 1) / (n - 1) or 0
	return hsv_to_hex(M.hue_start + (M.hue_end - M.hue_start) * f, 0.62, 0.95)
end

-- ─── Per-window icons ───────────────────────────────────────────────────────

-- Category glyphs (Nerd Font) by window class/instance. First match wins, so
-- more specific entries come first. Names are matched as lowercase substrings.
-- Windows that match nothing fall back to their own icon.
M.categories = {
	{ glyph = "\u{f1c0}", names = { "dbeaver", "datagrip", "pgadmin", "sqlitebrowser" } }, -- database
	{ glyph = "\u{f121}", names = { -- code / IDE
		"jetbrains", "idea", "pycharm", "webstorm", "clion", "goland", "rider", "phpstorm",
		"rubymine", "androidstudio", "vscode", "code-oss", "codium", "code", "sublime",
		"neovide", "nvim", "emacs", "zed", "kate", "gedit", "geany",
	} },
	{ glyph = "\u{f0ac}", names = { -- browser
		"firefox", "chrom", "brave", "vivaldi", "opera", "librewolf", "zen-browser", "zen-alpha", "epiphany",
		"qutebrowser", "falkon", "msedge", "microsoft-edge",
	} },
	{ glyph = "\u{f120}", names = { -- terminal
		"kitty", "alacritty", "xterm", "wezterm", "foot", "konsole", "terminator", "tilix",
		"urxvt", "term",
	} },
	{ glyph = "\u{f07b}", names = { "caja", "nautilus", "thunar", "dolphin", "nemo", "pcmanfm", "ranger", "spacefm" } }, -- files
	{ glyph = "\u{f03d}", names = { "zoom", "meet", "webex", "skype" } }, -- video call
	{ glyph = "\u{f075}", names = { "slack", "discord", "telegram", "signal", "element", "teams", "whatsapp", "mattermost" } }, -- chat
	{ glyph = "\u{f0e0}", names = { "thunderbird", "evolution", "geary", "mailspring", "kmail" } }, -- mail
	{ glyph = "\u{f001}", names = { "spotify", "rhythmbox", "lollypop", "clementine", "strawberry", "deadbeef" } }, -- music
	{ glyph = "\u{f008}", names = { "vlc", "mpv", "celluloid", "totem", "smplayer" } }, -- video
	{ glyph = "\u{f15c}", names = { "libreoffice", "okular", "evince", "zathura", "xreader", "atril", "onlyoffice" } }, -- documents
	{ glyph = "\u{f03e}", names = { "gimp", "inkscape", "krita", "eog", "feh", "shotwell", "flameshot" } }, -- images
	{ glyph = "\u{f249}", names = { "obsidian", "notion", "joplin", "simplenote" } }, -- notes
	{ glyph = "\u{f023}", names = { "bitwarden", "keepass", "1password" } }, -- passwords
	{ glyph = "\u{f013}", names = { "pavucontrol", "nm-connection", "blueman", "lxappearance", "systemsettings", "gnome-control" } }, -- settings
}

local function category_glyph(c)
	for _, name in ipairs({ c.class, c.instance }) do
		if name and name ~= "" then
			name = name:lower()
			for _, cat in ipairs(M.categories) do
				for _, pattern in ipairs(cat.names) do
					if name:find(pattern, 1, true) then
						return cat.glyph
					end
				end
			end
		end
	end
end

-- Logos (anything that is not a category glyph) are drawn full-colour on a
-- small light tile so they stay visible on any bubble colour.
local function logo_tile(w, size, dim)
	local tile = wibox.widget({
		{ w, margins = 2, widget = wibox.container.margin },
		bg = dim and "#e6e8eb66" or "#e6e8eb",
		shape = function(cr, width, height)
			gears.shape.rounded_rect(cr, width, height, 5)
		end,
		forced_width = size,
		forced_height = size,
		widget = wibox.container.background,
	})
	-- The layout hands each icon the full bubble height; centre the tile so it
	-- keeps its own size instead of stretching.
	return wibox.widget({
		tile,
		valign = "center",
		halign = "center",
		widget = wibox.container.place,
	})
end

-- Category glyph in `color` when the window's kind is known (centered, crisp at
-- any size). Otherwise its logo on a light tile, found from the app's .desktop
-- file, then the window's own icon, then an icon-theme lookup. Last resort: a
-- generic glyph.
local function app_icon(c, size, color, dim)
	if dim == nil then
		dim = c.minimized
	end
	local glyph = category_glyph(c)
	if glyph then
		-- Pango reads an 8-digit hex colour as #rrggbbaa: dim minimized windows
		local fg = dim and (color .. "80") or color
		return wibox.widget({
			{
				{
					markup = string.format('<span foreground="%s">%s</span>', fg, glyph),
					font = M.icon_font,
					align = "center",
					valign = "center",
					widget = wibox.widget.textbox,
				},
				widget = wibox.container.place,
			},
			forced_width = size,
			forced_height = size,
			widget = wibox.container.constraint,
		})
	end

	local path = desktop_icons.find({ c.class, c.instance })
	if path then
		return logo_tile(wibox.widget({ image = path, resize = true, widget = wibox.widget.imagebox }), size, dim)
	elseif c.icon then
		return logo_tile(awful.widget.clienticon(c), size, dim)
	end
	for _, name in ipairs({ c.class or "", c.instance or "" }) do
		if name ~= "" then
			path = menubar.utils.lookup_icon(name) or menubar.utils.lookup_icon(name:lower())
			if path then
				return logo_tile(wibox.widget({ image = path, resize = true, widget = wibox.widget.imagebox }), size, dim)
			end
		end
	end
	return wibox.widget({
		markup = "\u{f2d0}",
		font = M.icon_font,
		align = "center",
		forced_width = size,
		forced_height = size,
		widget = wibox.widget.textbox,
	})
end

local BASE = "#2b2b2b"
local DARK = "#101418"

local function style(self, t, index)
	local base = color_for(index)
	local bubble = self:get_children_by_id("bubble")[1]
	local icon = self:get_children_by_id("icon")[1]
	local bg, fg
	if t.selected then
		bg, fg = base, DARK
	elseif #t:clients() > 0 then
		bg, fg = blend(base, BASE, 0.4), blend(base, "#ffffff", 0.75)
	else
		bg, fg = blend(base, BASE, 0.14), blend(base, BASE, 0.55)
	end
	for _, c in ipairs(t:clients()) do
		if c.urgent then
			bg, fg = "#e0003c", "#ffffff"
			break
		end
	end
	bubble.bg = bg
	local apps = self:get_children_by_id("apps")[1]
	apps:reset()
	local clients = t:clients()
	-- One icon per category (or per app, for windows with no known category),
	-- in order of first appearance. Dimmed only if all its windows are minimized.
	local groups, by_key = {}, {}
	for _, c in ipairs(clients) do
		local key = category_glyph(c) or ("app:" .. tostring(c.class or c.instance or c.window))
		local g = by_key[key]
		if not g then
			g = { client = c, all_minimized = true }
			by_key[key] = g
			groups[#groups + 1] = g
		end
		g.all_minimized = g.all_minimized and c.minimized
	end
	for i = 1, math.min(#groups, M.max_app_icons) do
		apps:add(app_icon(groups[i].client, M.app_icon_size, fg, groups[i].all_minimized))
	end
	if #groups > M.max_app_icons then
		apps:add(wibox.widget({
			markup = string.format('<span foreground="%s">+%d</span>', fg, #groups - M.max_app_icons),
			font = "JetBrainsMono Nerd Font 10",
			widget = wibox.widget.textbox,
		}))
	end
	-- Empty tag: a plain circle. Occupied tag: just the category icons, padded
	-- so a single icon still sits centred in a round bubble.
	icon.markup = ""
	local pad = #clients > 0 and math.floor((M.bubble_size - M.app_icon_size) / 2) or 0
	self:get_children_by_id("lead")[1].forced_width = #clients > 0 and pad or M.bubble_size
	self:get_children_by_id("pad")[1].forced_width = pad
	self.tag_index = index
end

function M.create(s)
	return awful.widget.taglist({
		screen = s,
		filter = awful.widget.taglist.filter.all,
		buttons = M.buttons,
		layout = { spacing = 0, layout = wibox.layout.fixed.horizontal },
		widget_template = {
			{
				{
					{
						{
							{ id = "icon", font = M.icon_font, align = "center", widget = wibox.widget.textbox },
							id = "lead",
							forced_width = M.bubble_size,
							widget = wibox.container.place,
						},
						{
							id = "apps",
							spacing = 4,
							layout = wibox.layout.fixed.horizontal,
						},
						{ id = "pad", forced_width = 0, widget = wibox.container.constraint },
						layout = wibox.layout.fixed.horizontal,
					},
					id = "bubble",
					forced_height = M.bubble_size,
					shape = gears.shape.rounded_bar,
					widget = wibox.container.background,
				},
				left = 3,
				right = 3,
				widget = wibox.container.margin,
			},
			widget = wibox.container.background,
			create_callback = function(self, t, index)
				awful.tooltip({ objects = { self }, text = t.name })
				style(self, t, index)
			end,
			update_callback = style,
		},
	})
end

-- ─── Window list (middle-click a bubble, or the list keybinding) ────────────

local list_popup
local list_grabber

local function close_list()
	if list_grabber then
		list_grabber:stop()
		list_grabber = nil
	end
	if list_popup then
		list_popup.visible = false
		list_popup = nil
	end
end

local ignored_keys = {
	Shift_L = true, Shift_R = true, Control_L = true, Control_R = true,
	Alt_L = true, Alt_R = true, Super_L = true, Super_R = true, Meta_L = true, Meta_R = true,
}

-- Show every window on screen `s` grouped by tag, or only those on `only_tag`.
function M.show_list(s, only_tag)
	close_list()
	s = s or awful.screen.focused()
	local rows = { layout = wibox.layout.fixed.vertical, spacing = 4 }
	for i, t in ipairs(s.tags) do
		local clients = t:clients()
		if #clients > 0 and (not only_tag or only_tag == t) then
			local color = color_for(i)
			rows[#rows + 1] = {
				{
					{
						markup = string.format(
							'<span foreground="%s">%s  %s</span>',
							color,
							M.tags[i] and M.tags[i].icon or "",
							gears.string.xml_escape(t.name)
						),
						font = M.icon_font,
						widget = wibox.widget.textbox,
					},
					left = 6,
					top = i == 1 and 0 or 8,
					widget = wibox.container.margin,
				},
				widget = wibox.container.background,
			}
			for _, c in ipairs(clients) do
				local row = wibox.widget({
					{
						{
							app_icon(c, 28, "#e6e8eb"),
							{
								markup = string.format(
									'%s  <span foreground="#8a8f98" size="small">%s</span>',
									gears.string.xml_escape((c.name or ""):sub(1, 70)),
									gears.string.xml_escape(c.class or "")
								),
								widget = wibox.widget.textbox,
							},
							spacing = 10,
							layout = wibox.layout.fixed.horizontal,
						},
						margins = 6,
						widget = wibox.container.margin,
					},
					bg = "#00000000",
					fg = c.minimized and "#777c85" or "#e6e8eb",
					shape = gears.shape.rounded_rect,
					forced_width = 460,
					widget = wibox.container.background,
				})
				row:connect_signal("mouse::enter", function(w)
					w.bg = blend(color, "#1e2227", 0.28)
				end)
				row:connect_signal("mouse::leave", function(w)
					w.bg = "#00000000"
				end)
				row:buttons(gears.table.join(awful.button({}, 1, function()
					close_list()
					c:jump_to()
				end)))
				rows[#rows + 1] = row
			end
		end
	end
	if #rows == 0 then
		rows[1] = wibox.widget({ markup = "  No windows open  ", widget = wibox.widget.textbox })
	end
	list_popup = awful.popup({
		widget = { rows, margins = 14, widget = wibox.container.margin },
		screen = s,
		ontop = true,
		placement = awful.placement.centered,
		shape = function(cr, w, h)
			gears.shape.rounded_rect(cr, w, h, 16)
		end,
		bg = "#1e2227",
		fg = "#e6e8eb",
		border_width = 2,
		border_color = "#3a4048",
	})
	list_grabber = awful.keygrabber({
		keypressed_callback = function(_, _, key)
			if not ignored_keys[key] then
				close_list()
			end
		end,
	})
	list_grabber:start()
end

-- Re-render a window's tags when its icon/class/name arrives or changes (many
-- apps set these after the window first appears).
local function refresh_client(c)
	for _, t in ipairs(c:tags()) do
		t:emit_signal("property::name")
	end
end
client.connect_signal("property::icon", refresh_client)
client.connect_signal("property::class", refresh_client)
client.connect_signal("property::minimized", refresh_client)

-- ─── Number badges (shown while the modkey is held) ─────────────────────────

local badges = {} -- [screen index][tag index] = wibox
local generation = 0

local function bubble_geometries(s)
	local bar = s.mywibox
	local found = {}
	local y = math.floor(bar.height / 2)
	for x = 0, bar.width, 6 do
		for _, h in ipairs(bar:find_widgets(x, y)) do
			local idx = h.widget.tag_index
			if idx and not found[idx] then
				found[idx] = { x = bar.x + h.x, y = bar.y + h.y, width = h.width, height = h.height }
			end
		end
	end
	return found
end

local shown = false

local function hide()
	generation = generation + 1
	shown = false
	for _, per_screen in pairs(badges) do
		for _, b in pairs(per_screen) do
			b.visible = false
			b.opacity = 1
		end
	end
end

-- Fade the badges out over M.fade_time, unless something else touched them.
local function fade_out(mine)
	local steps = 10
	local step = 0
	gears.timer.start_new(M.fade_time / steps, function()
		if generation ~= mine then
			return false
		end
		step = step + 1
		if step >= steps then
			hide()
			return false
		end
		for _, per_screen in pairs(badges) do
			for _, b in pairs(per_screen) do
				b.opacity = 1 - step / steps
			end
		end
		return true
	end)
end

local function show()
	local s = awful.screen.focused()
	if not (s and s.mywibox) then
		return
	end
	hide()
	badges[s.index] = badges[s.index] or {}
	local size = 24
	for idx, g in pairs(bubble_geometries(s)) do
		local color = color_for(idx)
		local b = badges[s.index][idx]
		if not b then
			b = wibox({
				ontop = true,
				type = "dock",
				width = size,
				height = size,
				bg = "#00000000",
				shape = gears.shape.circle,
				widget = wibox.widget({
					{ id = "num", align = "center", valign = "center", widget = wibox.widget.textbox },
					id = "bg",
					shape = gears.shape.circle,
					shape_border_width = 2,
					widget = wibox.container.background,
				}),
			})
			badges[s.index][idx] = b
		end
		local bg = b.widget
		bg.bg = DARK
		bg.fg = color
		bg.shape_border_color = color
		b.widget:get_children_by_id("num")[1].markup = "<b>" .. idx .. "</b>"
		b.x = g.x + 3 + math.floor((M.bubble_size - size) / 2)
		b.y = g.y - size + 4
		b.opacity = 1
		b.visible = true
	end
	shown = true
	local mine = generation
	gears.timer.start_new(M.show_time, function()
		if generation == mine then
			fade_out(mine)
		end
		return false
	end)
end

-- Tapping Super toggles the badges. A press only counts as a tap if no other
-- global key fired while it was down (otherwise Mod+c etc. would flash them).
local held, used = false, false

local function on_press()
	if not held then
		held, used = true, false
	end
end

local function on_release()
	if not held then
		return
	end
	held = false
	if used then
		return
	end
	if shown then
		hide()
	else
		show()
	end
end

local function hold_keys(modkey)
	local keys = {}
	for _, k in ipairs({ "Super_L", "Super_R" }) do
		keys = gears.table.join(
			keys,
			awful.key({}, k, on_press),
			awful.key({ modkey }, k, nil, on_release),
			awful.key({}, k, nil, on_release)
		)
	end
	return keys
end

local function mark_used(keys)
	for _, k in ipairs(keys) do
		if not (k.key or ""):match("^Super_") then
			k:connect_signal("press", function()
				used = true
			end)
		end
	end
	return keys
end

-- Grabbing the Super key globally (above) has a side effect: while it is held,
-- X routes later key events to the root window, where awesome only consults
-- *global* keys, so per-client bindings (Mod+c, Mod+f, ...) stop firing.
-- Mirror every client key as a global key that acts on the focused client.
local function mirror_client_keys()
	local mirrored = {}
	for _, k in ipairs(clientkeys or {}) do
		local g = key({ modifiers = k.modifiers, key = k.key })
		g:connect_signal("press", function()
			local c = client.focus
			if c then
				k:emit_signal("press", c)
			end
		end)
		mirrored[#mirrored + 1] = g
	end
	return mirrored
end

function M.setup(modkey)
	local keys = awful.key({ modkey }, "a", function()
		M.show_list(awful.screen.focused())
	end, { description = "list all windows by tag", group = "tag" })
	if M.tap_badges then
		-- A bare Super_L binding is a passive X key grab: awesome owns the
		-- keyboard for as long as Super is held (and if the release is lost,
		-- e.g. when focus jumps between monitors, typing gets swallowed), so
		-- this is opt-in.
		keys = gears.table.join(hold_keys(modkey), mark_used(mirror_client_keys()), keys)
	end
	M.hold_keys = keys
	return keys
end

-- Call with the final globalkeys so any other global key cancels a Super tap.
function M.track(keys)
	return mark_used(keys)
end

return M
