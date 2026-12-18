-- Find an application's logo from its .desktop file.
--
-- Matches a window's class/instance against installed .desktop files
-- (StartupWMClass, file name, Exec binary, Name), then resolves the file's
-- Icon= to an image path. Searches the usual XDG data dirs plus the nix and
-- flatpak profile dirs, which awesome's own icon lookup does not know about.
--
-- Pure Lua (no awesome APIs) so it can be tested standalone.

local M = {}

local SIZES = { "512x512", "256x256", "128x128", "96x96", "64x64", "48x48", "scalable" }
local EXTS = { "png", "svg" }

local function data_dirs()
	local home = os.getenv("HOME") or ""
	local dirs, seen = {}, {}
	local function add(d)
		if d and d ~= "" and not seen[d] then
			seen[d] = true
			dirs[#dirs + 1] = d
		end
	end
	add(home .. "/.local/share")
	for d in (os.getenv("XDG_DATA_DIRS") or ""):gmatch("[^:]+") do
		add(d)
	end
	add(home .. "/.nix-profile/share")
	add("/nix/var/nix/profiles/default/share")
	add(home .. "/.local/share/flatpak/exports/share")
	add("/var/lib/flatpak/exports/share")
	add("/usr/local/share")
	add("/usr/share")
	return dirs
end

local function readable(path)
	local f = io.open(path, "r")
	if f then
		f:close()
		return true
	end
	return false
end

local function shell_quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Minimal [Desktop Entry] parser: only the keys we need, unlocalised.
local function parse_desktop(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local e, in_entry = {}, false
	for line in f:lines() do
		local section = line:match("^%[(.+)%]%s*$")
		if section then
			in_entry = section == "Desktop Entry"
			if not in_entry and next(e) then
				break
			end
		elseif in_entry then
			local k, v = line:match("^([%w%-]+)=(.*)$")
			if k == "Name" then
				e.name = v
			elseif k == "Icon" then
				e.icon = v
			elseif k == "StartupWMClass" then
				e.wmclass = v
			elseif k == "Exec" then
				e.exec = v
			end
		end
	end
	f:close()
	return e
end

local index -- built lazily on first lookup
local cache = {}

local function add_key(map, key, entry)
	if key and key ~= "" then
		key = key:lower()
		if not map[key] then -- earlier data dirs win
			map[key] = entry
		end
	end
end

local function build_index()
	index = { wmclass = {}, base = {}, exec = {}, name = {} }
	for _, dir in ipairs(data_dirs()) do
		local apps = dir .. "/applications"
		local p = io.popen("ls -1 " .. shell_quote(apps) .. " 2>/dev/null")
		if p then
			for file in p:lines() do
				if file:match("%.desktop$") then
					local e = parse_desktop(apps .. "/" .. file)
					if e and e.icon then
						local base = file:gsub("%.desktop$", "")
						add_key(index.wmclass, e.wmclass, e)
						add_key(index.base, base, e)
						add_key(index.base, base:match("([^%.]+)$"), e) -- com.foo.Bar -> bar
						add_key(index.name, e.name, e)
						local bin = e.exec and e.exec:match("^%S*/?([^%s/]+)")
						add_key(index.exec, bin, e)
					end
				end
			end
			p:close()
		end
	end
end

-- Resolve an Icon= value (absolute path or theme icon name) to a file.
local function resolve_icon(icon)
	if icon:sub(1, 1) == "/" then
		return readable(icon) and icon or nil
	end
	local dirs = data_dirs()
	for _, size in ipairs(SIZES) do
		for _, dir in ipairs(dirs) do
			for _, ext in ipairs(EXTS) do
				local path = string.format("%s/icons/hicolor/%s/apps/%s.%s", dir, size, icon, ext)
				if readable(path) then
					return path
				end
			end
		end
	end
	for _, dir in ipairs(dirs) do
		for _, ext in ipairs({ "png", "svg" }) do
			local path = string.format("%s/pixmaps/%s.%s", dir, icon, ext)
			if readable(path) then
				return path
			end
		end
	end
end

-- names: e.g. { c.class, c.instance }. Returns an image path or nil.
function M.find(names)
	local parts = {}
	for i = 1, 2 do -- class, instance (either may be nil)
		parts[i] = tostring(names[i] or "")
	end
	local key = table.concat(parts, "|")
	local hit = cache[key]
	if hit ~= nil then
		return hit or nil
	end
	if not index then
		build_index()
	end
	local path
	for i = 1, 2 do
		local name = names[i]
		if name and name ~= "" then
			local n = name:lower()
			local e = index.wmclass[n] or index.base[n] or index.exec[n] or index.name[n]
			if e then
				path = resolve_icon(e.icon)
				if path then
					break
				end
			end
		end
	end
	cache[key] = path or false
	return path
end

return M
