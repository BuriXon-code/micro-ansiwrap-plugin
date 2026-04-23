--[[
Name: ansiwrap
Author: Kamil BuriXon Burek
Version: 1.0.0

Description:
This plugin allows inserting and manipulating ANSI escape sequences
directly inside the Micro editor.

It supports both:
- literal sequences (e.g. \033[31m) for use in scripts
- real ESC characters for immediate terminal coloring

Features:
- Wrap selected text with ANSI codes
- Insert escape sequences at cursor position
- Toggle wrapping on selected text
- Strip all ANSI escape sequences from text
- Supports styles (bold, underline, etc.)
- Supports 256 colors and truecolor (RGB)
- Intelligent argument parsing with error handling

Examples:
  033 bold red
  033 toggle underline blue
  033 strip
  033 -0 bold
  033 196
  033 R255 G100 B0
  033 123 -1 -3

  ESC bold green
  ESC toggle bg 200
  ESC strip
  ESC R100 G150 B200 -1 -5
]]

VERSION = "1.0.0"

local config = import("micro/config")
local buffer = import("micro/buffer")
local micro = import("micro")

local ESC_REAL = string.char(27)

local STYLE_ON = {
	bold = "1",
	dim = "2",
	italic = "3",
	underline = "4",
	blink = "5",
	reverse = "7",
	hidden = "8",
	strike = "9",
}

local STYLE_OFF = {
	bold = "21",
	dim = "22",
	italic = "23",
	underline = "24",
	blink = "25",
	reverse = "27",
	hidden = "28",
	strike = "29",
}

local STYLE_ALIAS = {
	["-1"] = "bold",
	["-2"] = "dim",
	["-3"] = "italic",
	["-4"] = "underline",
	["-5"] = "blink",
	["-7"] = "reverse",
	["-8"] = "hidden",
	["-9"] = "strike",
	["-0"] = "__reset__",
}

local FG_NAMES = {
	black = "30",
	red = "31",
	green = "32",
	yellow = "33",
	blue = "34",
	magenta = "35",
	cyan = "36",
	white = "37",
}

local BG_NAMES = {
	black = "40",
	red = "41",
	green = "42",
	yellow = "43",
	blue = "44",
	magenta = "45",
	cyan = "46",
	white = "47",
}

local RESET_WORDS = {
	clear = true,
	reset = true,
}

local function trim(s)
	s = tostring(s or "")
	s = s:gsub("^%s+", "")
	s = s:gsub("%s+$", "")
	return s
end

local function lower(s)
	return trim(s):lower()
end

local function copyLoc(loc)
	return buffer.Loc(tonumber(loc.X), tonumber(loc.Y))
end

local function sgr_literal(codes)
	return "\\033[" .. table.concat(codes, ";") .. "m"
end

local function sgr_real(codes)
	return ESC_REAL .. "[" .. table.concat(codes, ";") .. "m"
end

local function getRange(bp, wholeLineIfNoSelection)
	local c = bp.Cursor

	if c:HasSelection() then
		local a = copyLoc(c.CurSelection[1])
		local b = copyLoc(c.CurSelection[2])

		if a.Y > b.Y or (a.Y == b.Y and a.X > b.X) then
			a, b = b, a
		end

		return a, b, true
	end

	if wholeLineIfNoSelection then
		local y = c.Loc.Y
		local line = bp.Buf:Line(y) or ""
		return buffer.Loc(0, y), buffer.Loc(#line, y), false
	end

	local p = copyLoc(c.Loc)
	return p, p, false
end

local function getText(bp, a, b)
	if a.Y == b.Y then
		local line = bp.Buf:Line(a.Y) or ""
		return line:sub(a.X + 1, b.X)
	end

	local out = {}
	out[#out + 1] = (bp.Buf:Line(a.Y) or ""):sub(a.X + 1)

	for y = a.Y + 1, b.Y - 1 do
		out[#out + 1] = bp.Buf:Line(y) or ""
	end

	out[#out + 1] = (bp.Buf:Line(b.Y) or ""):sub(1, b.X)
	return table.concat(out, "\n")
end

local function isHex(s)
	return s:match("^#?[0-9a-fA-F]+$") ~= nil
end

local function hexToRgb(s)
	s = s:gsub("^#", "")
	if #s == 3 then
		s = s:sub(1, 1) .. s:sub(1, 1) .. s:sub(2, 2) .. s:sub(2, 2) .. s:sub(3, 3) .. s:sub(3, 3)
	end

	if #s ~= 6 then
		return nil
	end

	local r = tonumber(s:sub(1, 2), 16)
	local g = tonumber(s:sub(3, 4), 16)
	local b = tonumber(s:sub(5, 6), 16)

	if not r or not g or not b then
		return nil
	end

	return r, g, b
end

local function parseColorToken(token, target)
	token = lower(token)

	if token == "default" or token == "normal" then
		return target == "bg" and "49" or "39"
	end

	local name = target == "bg" and BG_NAMES[token] or FG_NAMES[token]
	if name then
		return name
	end

	if token:match("^%d+$") then
		local n = tonumber(token)
		if n and n >= 0 and n <= 255 then
			if target == "bg" then
				return "48;5;" .. tostring(n)
			end
			return "38;5;" .. tostring(n)
		end
	end

	local r, g, b = token:match("^rgb%((%d+),(%d+),(%d+)%)$")
	if r and g and b then
		r = tonumber(r)
		g = tonumber(g)
		b = tonumber(b)
		if r and g and b and r >= 0 and r <= 255 and g >= 0 and g <= 255 and b >= 0 and b <= 255 then
			if target == "bg" then
				return "48;2;" .. r .. ";" .. g .. ";" .. b
			end
			return "38;2;" .. r .. ";" .. g .. ";" .. b
		end
	end

	if isHex(token) then
		local rr, gg, bb = hexToRgb(token)
		if rr then
			if target == "bg" then
				return "48;2;" .. rr .. ";" .. gg .. ";" .. bb
			end
			return "38;2;" .. rr .. ";" .. gg .. ";" .. bb
		end
	end

	return nil
end

local function stripAnsi(text)
	text = tostring(text or "")
	text = text:gsub(ESC_REAL .. "%[[0-9;:]*[A-Za-z]", "")
	text = text:gsub("\\033%[[0-9;:]*[A-Za-z]", "")
	text = text:gsub("\\e%[[0-9;:]*[A-Za-z]", "")
	text = text:gsub(ESC_REAL .. "%][^\7]*\7", "")
	text = text:gsub(ESC_REAL .. "P.-" .. ESC_REAL .. "\\", "")
	text = text:gsub(ESC_REAL .. "_.-" .. ESC_REAL .. "\\", "")
	return text
end

local function parse(args)
	local tokens = {}
	for i = 1, #args do
		tokens[#tokens + 1] = tostring(args[i])
	end

	if #tokens == 0 then
		return nil, "Invalid ANSI specification."
	end

	local mode = "wrap"
	local first = lower(tokens[1])

	if first == "toggle" or first == "strip" then
		mode = first
		table.remove(tokens, 1)
	end

	if mode == "strip" then
		if #tokens > 0 then
			return nil, "strip takes no arguments."
		end
		return { mode = "strip" }
	end

	if #tokens == 0 then
		return nil, "Invalid ANSI specification."
	end

	local resetWanted = false
	local clearMode = false
	local styleCodes = {}
	local seenStyleCodes = {}
	local colorCode = nil
	local pendingTarget = nil
	local rgb = nil

	local function addStyle(code)
		if code and not seenStyleCodes[code] then
			seenStyleCodes[code] = true
			styleCodes[#styleCodes + 1] = code
		end
	end

	local function setColor(code)
		if not code then
			return false
		end
		if colorCode then
			return false
		end
		colorCode = code
		return true
	end

	for i = 1, #tokens do
		local raw = trim(tokens[i])
		local t = lower(raw)

		if t ~= "" then
			if t == "-0" then
				clearMode = true

			elseif RESET_WORDS[t] then
				if #tokens == 1 then
					resetWanted = true
				else
					clearMode = true
				end

			elseif STYLE_ALIAS[t] then
				local name = STYLE_ALIAS[t]
				if name == "__reset__" then
					clearMode = true
				elseif clearMode then
					addStyle(STYLE_OFF[name])
				else
					addStyle(STYLE_ON[name])
				end

			elseif STYLE_ON[t] then
				if clearMode then
					addStyle(STYLE_OFF[t])
				else
					addStyle(STYLE_ON[t])
				end

			elseif t == "fg" or t == "color" or t == "colour" then
				pendingTarget = "fg"

			elseif t == "bg" or t == "on" or t == "background" then
				pendingTarget = "bg"

			else
				local prefix, value = t:match("^(fg|bg|on|color|colour|background)[:=](.+)$")
				if prefix then
					local target = (prefix == "bg" or prefix == "on" or prefix == "background") and "bg" or "fg"
					local code = parseColorToken(value, target)
					if not code then
						return nil, "Invalid color value: " .. raw
					end
					if clearMode then
						return nil, "Clear mode accepts styles only."
					end
					if not setColor(code) then
						return nil, "Only one color specification is allowed."
					end
					pendingTarget = nil
				else
					local ch, num = t:match("^([rgb])(%d+)$")
					if ch and num then
						if clearMode then
							return nil, "Clear mode accepts styles only."
						end

						if not rgb then
							rgb = {
								target = pendingTarget or "fg",
								r = nil,
								g = nil,
								b = nil,
							}
						end

						if ch == "r" and rgb.r ~= nil then
							return nil, "Duplicate RGB channel: R."
						elseif ch == "g" and rgb.g ~= nil then
							return nil, "Duplicate RGB channel: G."
						elseif ch == "b" and rgb.b ~= nil then
							return nil, "Duplicate RGB channel: B."
						end

						if ch == "r" then
							rgb.r = tonumber(num)
						elseif ch == "g" then
							rgb.g = tonumber(num)
						else
							rgb.b = tonumber(num)
						end
					else
						local code = parseColorToken(raw, pendingTarget or "fg")
						if code then
							if clearMode then
								return nil, "Clear mode accepts styles only."
							end
							if not setColor(code) then
								return nil, "Only one color specification is allowed."
							end
							pendingTarget = nil
						else
							return nil, "Unknown token: " .. raw
						end
					end
				end
			end
		end
	end

	if rgb then
		if rgb.r == nil or rgb.g == nil or rgb.b == nil then
			return nil, "Incomplete RGB color. Use R255 G255 B255."
		end
		if colorCode then
			return nil, "Only one color specification is allowed."
		end

		local r = tonumber(rgb.r)
		local g = tonumber(rgb.g)
		local b = tonumber(rgb.b)

		if not r or not g or not b or r < 0 or r > 255 or g < 0 or g > 255 or b < 0 or b > 255 then
			return nil, "RGB values must be between 0 and 255."
		end

		if rgb.target == "bg" then
			colorCode = "48;2;" .. r .. ";" .. g .. ";" .. b
		else
			colorCode = "38;2;" .. r .. ";" .. g .. ";" .. b
		end
	end

	if resetWanted then
		return { mode = "reset" }
	end

	if pendingTarget and not colorCode and not rgb then
		return nil, "Missing color value after " .. pendingTarget .. "."
	end

	if clearMode and #styleCodes == 0 and not colorCode then
		return { mode = "reset" }
	end

	if #styleCodes == 0 and not colorCode then
		return nil, "Nothing to apply."
	end

	local codes = {}

	for i = 1, #styleCodes do
		codes[#codes + 1] = styleCodes[i]
	end

	if colorCode then
		codes[#codes + 1] = colorCode
	end

	return {
		mode = mode,
		codes = codes,
	}
end

local function wrapText(text, codes, literal)
	local openSeq = literal and sgr_literal(codes) or sgr_real(codes)
	local closeSeq = literal and "\\033[0m" or ESC_REAL .. "[0m"
	return openSeq .. text .. closeSeq, openSeq, closeSeq
end

local function isWrapped(text, openSeq, closeSeq)
	return text:sub(1, #openSeq) == openSeq and text:sub(-#closeSeq) == closeSeq
end

local function apply(bp, args, literal)
	local spec, err = parse(args)

	if not spec then
		micro.InfoBar():Error(err or "Invalid ANSI specification.")
		return
	end

	local wholeLineIfNoSelection = (spec.mode == "strip")
	local a, b, hasSel = getRange(bp, wholeLineIfNoSelection)

	if spec.mode == "strip" then
		local text = getText(bp, a, b)
		bp.Buf:Replace(a, b, stripAnsi(text))
		return
	end

	if spec.mode == "reset" then
		if literal then
			bp.Buf:Insert(a, "\\033[0m")
		else
			bp.Buf:Insert(a, ESC_REAL .. "[0m")
		end
		return
	end

	local text = getText(bp, a, b)
	local wrapped, openSeq, closeSeq = wrapText(text, spec.codes, literal)

	if spec.mode == "toggle" and hasSel then
		if isWrapped(text, openSeq, closeSeq) then
			bp.Buf:Replace(a, b, text:sub(#openSeq + 1, #text - #closeSeq))
		else
			bp.Buf:Replace(a, b, wrapped)
		end
		return
	end

	if hasSel then
		bp.Buf:Replace(a, b, wrapped)
	else
		bp.Buf:Insert(a, openSeq)
	end
end

function cmd033(bp, args)
	apply(bp, args, true)
end

function cmdESC(bp, args)
	apply(bp, args, false)
end

function init()
	config.MakeCommand("033", cmd033, config.NoComplete)
	config.MakeCommand("ESC", cmdESC, config.NoComplete)
	config.MakeCommand("esc", cmdESC, config.NoComplete)
end
