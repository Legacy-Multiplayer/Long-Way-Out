-- Text that players type. The server's Lua has no utf8 library, so letters of several bytes are counted here.
local Text = {}

--- The letters of a text as { first byte of each }, or nil if it isn't valid UTF-8.
local function letters(t)
    local at, i, n = {}, 1, #t
    while i <= n do
        local b, more, least = t:byte(i), 0, 0
        if b >= 0xF0 and b <= 0xF4 then
            b, more, least = b - 0xF0, 3, 0x10000
        elseif b >= 0xE0 and b < 0xF0 then
            b, more, least = b - 0xE0, 2, 0x800
        elseif b >= 0xC2 and b < 0xE0 then
            b, more, least = b - 0xC0, 1, 0x80
        elseif b >= 0x80 then
            return nil
        end
        at[#at + 1] = i
        for k = i + 1, i + more do
            local c = t:byte(k)
            if not c or c < 0x80 or c > 0xBF then return nil end
            b = b * 64 + c - 0x80
        end
        if b < least or b > 0x10FFFF or (b >= 0xD800 and b <= 0xDFFF) then return nil end
        i = i + more + 1
    end
    return at
end

--- One line of at most max letters without control characters; nil when nothing is left or it isn't text.
function Text.line(t, max)
    if type(t) ~= "string" or #t > max * 8 or not letters(t) then return nil end
    t = t:gsub("%c", " "):match("^%s*(.-)%s*$")
    local at = letters(t)
    if #at > max then
        t = t:sub(1, at[max + 1] - 1)
    end
    return t ~= "" and t or nil
end

--- The same for a name: no signs that mean something in a page, single spaces.
function Text.name(t, max)
    return type(t) == "string" and #t <= max * 8 and Text.line(t:gsub('[%c<>\\"]', " "):gsub("%s+", " "), max) or nil
end

--- A string literal for the pages, without the signs that could end it.
function Text.js(text) return '"' .. tostring(text):gsub('[%c<>\\"]', "") .. '"' end

return Text
