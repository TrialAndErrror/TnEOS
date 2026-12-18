local gears = require("gears")
local awful = require("awful")
local hotkeys_popup = require("awful.hotkeys_popup")
local naughty = require("naughty")
local menubar = require("menubar")

local config = require("modules.config")
local mymainmenu = require("modules.menu")

local function notifyCurrentVolume()
	awful.spawn.easy_async("pactl get-sink-volume @DEFAULT_SINK@", function(stdout)
		local volume = stdout:match("(%d+%%)")
		if volume then
			naughty.notify({ title = "Volume", text = "Current volume: " .. volume })
		else
			naughty.notify({ title = "Volume", text = "Unable to get volume" })
		end
	end)
end

local function notifyMuteStatus()
	awful.spawn.easy_async("pactl get-sink-mute @DEFAULT_SINK@", function(stdout)
		local is_muted = stdout:match("yes") and "Muted" or "Unmuted"
		naughty.notify({ title = "Sound", text = "Volume " .. is_muted })
	end)
end

root.buttons(gears.table.join(
	awful.button({}, 3, function()
		mymainmenu:toggle()
	end),
	awful.button({}, 4, awful.tag.viewnext),
	awful.button({}, 5, awful.tag.viewprev)
))

local default_keys = gears.table.join(
	awful.key({ modkey }, "s", hotkeys_popup.show_help, { description = "show help", group = "awesome" }),
	awful.key({ modkey }, "Left", awful.tag.viewprev, { description = "view previous", group = "tag" }),
	awful.key({ modkey }, "Right", awful.tag.viewnext, { description = "view next", group = "tag" }),
	awful.key({ modkey }, "Escape", awful.tag.history.restore, { description = "go back", group = "tag" }),

	awful.key({ modkey }, "j", function()
		awful.client.focus.byidx(1)
	end, { description = "focus next by index", group = "client" }),
	awful.key({ modkey }, "k", function()
		awful.client.focus.byidx(-1)
	end, { description = "focus previous by index", group = "client" }),
	awful.key({ modkey }, "w", function()
		mymainmenu:show()
	end, { description = "show main menu", group = "awesome" }),

	-- Layout manipulation
	awful.key({ modkey, "Shift" }, "j", function()
		awful.client.swap.byidx(1)
	end, { description = "swap with next client by index", group = "client" }),
	awful.key({ modkey, "Shift" }, "k", function()
		awful.client.swap.byidx(-1)
	end, { description = "swap with previous client by index", group = "client" }),
	awful.key({ modkey, "Control" }, "j", function()
		awful.screen.focus_relative(1)
	end, { description = "focus the next screen", group = "screen" }),
	awful.key({ modkey, "Control" }, "k", function()
		awful.screen.focus_relative(-1)
	end, { description = "focus the previous screen", group = "screen" }),
	awful.key({ modkey }, "u", awful.client.urgent.jumpto, { description = "jump to urgent client", group = "client" }),
	awful.key({ modkey }, "Tab", function()
		awful.client.focus.history.previous()
		if client.focus then
			client.focus:raise()
		end
	end, { description = "go back", group = "client" }),

	awful.key({ modkey }, "l", function()
		awful.tag.incmwfact(0.05)
	end, { description = "increase master width factor", group = "layout" }),
	awful.key({ modkey }, "h", function()
		awful.tag.incmwfact(-0.05)
	end, { description = "decrease master width factor", group = "layout" }),
	awful.key({ modkey, "Shift" }, "h", function()
		awful.tag.incnmaster(1, nil, true)
	end, { description = "increase the number of master clients", group = "layout" }),
	awful.key({ modkey, "Shift" }, "l", function()
		awful.tag.incnmaster(-1, nil, true)
	end, { description = "decrease the number of master clients", group = "layout" }),
	awful.key({ modkey, "Control" }, "h", function()
		awful.tag.incncol(1, nil, true)
	end, { description = "increase the number of columns", group = "layout" }),
	awful.key({ modkey, "Control" }, "l", function()
		awful.tag.incncol(-1, nil, true)
	end, { description = "decrease the number of columns", group = "layout" }),
	awful.key({ modkey }, "space", function()
		awful.layout.inc(1)
	end, { description = "select next", group = "layout" }),
	awful.key({ modkey, "Shift" }, "space", function()
		awful.layout.inc(-1)
	end, { description = "select previous", group = "layout" }),

	awful.key({ modkey, "Control" }, "n", function()
		local c = awful.client.restore()
		if c then
			c:emit_signal("request::activate", "key.unminimize", { raise = true })
		end
	end, { description = "restore minimized", group = "client" }),

	awful.key({ modkey }, "r", function()
		awful.spawn.with_shell("rofi -show drun -theme " .. config.drun_theme)
	end, { description = "show menubar", group = "launcher" }),

	awful.key({ modkey }, "x", function()
		awful.prompt.run({
			prompt = "Run Lua code: ",
			textbox = awful.screen.focused().mypromptbox.widget,
			exe_callback = awful.util.eval,
			history_path = awful.util.get_cache_dir() .. "/history_eval",
		})
	end, { description = "lua execute prompt", group = "awesome" }),

	awful.key({ modkey, "Shift" }, "a", function()
		awful.spawn.with_shell(editor_cmd .. " ~/.config/awesome/rc.lua")
	end, { description = "open Awesome Config", group = "awesome" }),

	awful.key({ modkey, "Control" }, "r", awesome.restart, { description = "reload awesome", group = "awesome" })
)

local system_keys = gears.table.join(
	awful.key({ modkey, "Shift" }, "c", function()
		awful.spawn.with_shell(" ~/.config/rofi/custom/config-loader.sh")
	end, { description = "Edit Config Files", group = "system" }),

	awful.key({ modkey, "Shift" }, "q", function()
		awful.spawn.with_shell(config.powermenu_command)
	end, { description = "Power Options", group = "awesome" }),

	awful.key({ modkey, "Shift" }, "s", function()
		awful.spawn.with_shell("flameshot gui")
	end, { description = "Screenshot Menu", group = "system" }),

	awful.key({ modkey, "Control" }, "s", function()
		awful.spawn.with_shell("bash ~/.config/rofi/custom/toggle-screen-blank.sh")
	end, { description = "Toggle Screensaver", group = "system" }),

	awful.key({ modkey, "Control" }, "s", function()
		awful.spawn.with_shell("bash ~/.config/rofi/custom/toggle-screen-blank.sh")
	end, { description = "Toggle Screensaver", group = "custom" }),

	awful.key({ modkey, "Shift" }, "b", function()
		awful.spawn.with_shell("~/.config/rofi/custom/rofi_bluetooth.sh")
	end, { description = "Bluetooth Menu", group = "system" }),

	awful.key({ modkey, "Shift" }, "w", function()
		awful.spawn.with_shell("~/.config/rofi/custom/display_picker.sh")
	end, { description = "Switch screen layout", group = "system" }),

	awful.key({ modkey, "Shift" }, "i", function(c)
		awful.spawn.with_shell(config.wifi_command)
	end, { description = "Run Wifi Menu", group = "system" }),

	-- Screen Brightness
	awful.key({}, "XF86MonBrightnessDown", function(c)
		awful.spawn.with_shell("brightnessctl set 10% && xrandr --output eDP-1 --brightness .3")
	end, { description = "Brightness Low", group = "system" }),
	awful.key({}, "XF86MonBrightnessUp", function(c)
		awful.spawn.with_shell("brightnessctl set 60% && xrandr --output eDP-1 --brightness 1")
	end, { description = "Brightness High", group = "system" }),
	awful.key({ "Shift" }, "XF86MonBrightnessDown", function(c)
		awful.spawn.with_shell("brightnessctl set 10-%")
	end, { description = "Brightness Down", group = "system" }),
	awful.key({ "Shift" }, "XF86MonBrightnessUp", function(c)
		awful.spawn.with_shell("brightnessctl set +10%")
	end, { description = "Brightness Up", group = "system" }),

	-- Volume controls
	awful.key({}, "XF86AudioRaiseVolume", function()
		awful.spawn.easy_async("pactl -- set-sink-volume @DEFAULT_SINK@ +10%", notifyCurrentVolume)
	end, { description = "Volume Up", group = "system" }),

	awful.key({}, "XF86AudioLowerVolume", function()
		awful.spawn.easy_async("pactl -- set-sink-volume @DEFAULT_SINK@ -10%", notifyCurrentVolume)
	end, { description = "Volume Down", group = "system" }),

	awful.key({}, "XF86AudioMute", function()
		awful.spawn.easy_async("pactl set-sink-mute @DEFAULT_SINK@ toggle", notifyMuteStatus)
	end, { description = "Toggle mute", group = "system" })
)

local launcher_keys = gears.table.join(
	awful.key({ modkey }, "Return", function()
		awful.spawn(config.terminal)
	end, { description = "open terminal", group = "launcher" }),

	awful.key({ modkey }, "z", function()
		awful.spawn(config.terminal .. " -e sh -c 'zellij'")
	end, { description = "open Zellij (terminal multiplexer)", group = "launcher" }),

	awful.key({ modkey }, "e", function()
		awful.spawn(config.editor_cmd)
	end, { description = "open default editor", group = "launcher" }),

	awful.key({ modkey }, "b", function()
		awful.spawn(browser)
	end, { description = "open default browser", group = "launcher" }),

	awful.key({ modkey, "Shift" }, "e", function()
		awful.spawn.with_shell(file_manager)
	end, { description = "open default file explorer", group = "launcher" }),

	awful.key({ modkey }, "v", function()
		awful.spawn.with_shell("~/.config/rofi/custom/project_picker.sh")
	end, { description = "open Project Picker", group = "launcher" }),

	awful.key({ modkey, "Shift" }, "r", function()
		awful.spawn.with_shell("~/.config/rofi/custom/remote-server-explorer.sh")
	end, { description = "Open Remote Server", group = "launcher" }),

	awful.key({ modkey }, "p", function()
		menubar.show()
	end, { description = "show the menubar", group = "launcher" })
)

local globalkeys = gears.table.join(default_keys, system_keys, launcher_keys)

for i = 1, 9 do
	globalkeys = gears.table.join(
		globalkeys,
		awful.key({ modkey }, "#" .. i + 9, function()
			local screen = awful.screen.focused()
			local tag = screen.tags[i]
			if tag then
				tag:view_only()
			end
		end, { description = "view tag #" .. i, group = "tag" }),
		awful.key({ modkey, "Control" }, "#" .. i + 9, function()
			local screen = awful.screen.focused()
			local tag = screen.tags[i]
			if tag then
				awful.tag.viewtoggle(tag)
			end
		end, { description = "toggle tag #" .. i, group = "tag" }),
		awful.key({ modkey, "Shift" }, "#" .. i + 9, function()
			if client.focus then
				local tag = client.focus.screen.tags[i]
				if tag then
					client.focus:move_to_tag(tag)
				end
			end
		end, { description = "move focused client to tag #" .. i, group = "tag" }),
		awful.key({ modkey, "Control", "Shift" }, "#" .. i + 9, function()
			if client.focus then
				local tag = client.focus.screen.tags[i]
				if tag then
					client.focus:toggle_tag(tag)
				end
			end
		end, { description = "toggle focused client on tag #" .. i, group = "tag" })
	)
end

clientkeys = gears.table.join(
	awful.key({ modkey }, "f", function(c)
		c.fullscreen = not c.fullscreen
		c:raise()
	end, { description = "toggle fullscreen", group = "client" }),

	awful.key({ modkey }, "c", function(c)
		c:kill()
	end, { description = "close", group = "client" }),

	awful.key(
		{ modkey, "Control" },
		"space",
		awful.client.floating.toggle,
		{ description = "toggle floating", group = "client" }
	),

	awful.key({ modkey, "Control" }, "Return", function(c)
		c:swap(awful.client.getmaster())
	end, { description = "move to master", group = "client" }),

	awful.key({ modkey }, "o", function(c)
		c:move_to_screen()
	end, { description = "move to screen", group = "client" }),

	awful.key({ modkey }, "t", function(c)
		c.ontop = not c.ontop
	end, { description = "toggle keep on top", group = "client" }),

	awful.key({ modkey }, "n", function(c)
		c.minimized = true
	end, { description = "minimize", group = "client" }),

	awful.key({ modkey }, "m", function(c)
		c.maximized = not c.maximized
		c:raise()
	end, { description = "(un)maximize", group = "client" }),

	awful.key({ modkey, "Control" }, "m", function(c)
		c.maximized_vertical = not c.maximized_vertical
		c:raise()
	end, { description = "(un)maximize vertically", group = "client" }),

	awful.key({ modkey, "Shift" }, "m", function(c)
		c.maximized_horizontal = not c.maximized_horizontal
		c:raise()
	end, { description = "(un)maximize horizontally", group = "client" }),

	awful.key({ modkey, "Shift" }, "p", function(c)
		c.sticky = not c.sticky
	end, { description = "toggle sticky", group = "client" })
)

clientbuttons = gears.table.join(
	awful.button({}, 1, function(c)
		c:emit_signal("request::activate", "mouse_click", { raise = true })
	end),
	awful.button({ modkey }, 1, function(c)
		c:emit_signal("request::activate", "mouse_click", { raise = true })
		awful.mouse.client.move(c)
	end),
	awful.button({ modkey }, 3, function(c)
		c:emit_signal("request::activate", "mouse_click", { raise = true })
		awful.mouse.client.resize(c)
	end)
)

-- Hold modkey to float tag numbers above the tag bubbles
globalkeys = gears.table.join(globalkeys, require("modules.taglist").setup(modkey))

require("modules.taglist").track(globalkeys)
root.keys(globalkeys)
