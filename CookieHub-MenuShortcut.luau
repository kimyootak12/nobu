-- Right Shift toggles the Cookie Hub window in PlayerGui.
-- UI-only companion. No requests, key storage, permission changes or external script execution.
-- Put this in StarterPlayerScripts as a LocalScript, or run once in a compatible client.
local KEY = Enum.KeyCode.RightShift

local input = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
assert(player, "The menu shortcut requires a local player.")
local root = player:WaitForChild("PlayerGui")
local state = shared or _G
local old = state.__MenuShortcut_CookieHub_V1
if type(old) == "table" and old.root == root and old.key == KEY
        and old.connection and old.connection.Connected then
    return
end
if type(old) == "table" and type(old.disconnect) == "function" then
    old.disconnect()
end

local function compact(name)
    return string.lower((name:gsub("[%s_%-]", "")))
end

local windowNames = {
    cookiehub = true, cookiehubui = true, cookiehubgui = true, cookiehubmenu = true,
    cookiehubmain = true, cookiehubwindow = true, cookiehubscreen = true,
    cookiehubmainui = true, cookiehubscreengui = true,
}
local skip = {
    cookiehubprogress = true, cookiehubunsupportedgame = true,
    cookiehubnotification = true, cookiehubnotifications = true,
    cookiehubtoast = true, cookiehuboverlay = true,
    chat = true, robloxgui = true, textchatservice = true,
}

local function branded(label)
    if not label:IsA("TextLabel") then return false end
    local value = label.Text
    if #value > 160 then return false end
    if label.RichText then value = value:gsub("<[^>]*>", "") end
    value = compact(value)
    return value == "cookiehub" or value == "cookiehub(staging)"
        or value:match("^cookiehubv%d+[%d%.]*$") ~= nil
end

local function score(screen)
    local name = compact(screen.Name)
    if skip[name] then return 0 end
    -- The official access window shares its generic name with unrelated UI.
    if name == "scriptaccess" then
        local card = screen:FindFirstChild("Card")
        local header = card and card:FindFirstChild("Header")
        if header then
            for _, label in ipairs(header:GetChildren()) do
                if branded(label) then return 3 end
            end
        end
        return 0
    end
    if windowNames[name] then return 2 end
    -- For custom screen names, require a branded title or header, never arbitrary text.
    for _, item in ipairs(screen:GetDescendants()) do
        if item:IsA("TextLabel") and item.Parent then
            local holder = compact(item.Parent.Name)
            local field = compact(item.Name)
            local title = field == "title" or field == "windowtitle" or field == "hubtitle"
            if (title or holder == "header" or holder == "topbar" or holder == "titlebar")
                and branded(item) then return 1 end
        end
    end
    return 0
end

local hidden
local function toggle()
    -- A login screen can be destroyed and replaced by a new menu at any time.
    if hidden and hidden.Parent == root and not hidden.Enabled then
        hidden.Enabled = true
        hidden = nil
        return
    end
    hidden = nil
    local target, best = nil, 0
    for _, screen in ipairs(root:GetChildren()) do
        if screen:IsA("ScreenGui") and screen.Enabled then
            local rating = score(screen)
            if rating > best then
                target, best = screen, rating
            elseif rating == best and rating ~= 0 then
                target = nil -- Do not guess between two equally likely windows.
            end
        end
    end
    if target then
        hidden = target
        target.Enabled = false
    else
        warn("Cookie Hub 메뉴를 하나로 식별할 수 없어 화면을 변경하지 않았어요.")
    end
end

local held = false
local function matches(event)
    return event.UserInputType == Enum.UserInputType.Keyboard and event.KeyCode == KEY
end

local began = input.InputBegan:Connect(function(event, processed)
    if not matches(event) or held then return end
    held = true
    if processed or input:GetFocusedTextBox() then return end
    toggle()
end)
local ended = input.InputEnded:Connect(function(event)
    if matches(event) then held = false end
end)
local blurred = input.WindowFocusReleased:Connect(function() held = false end)
local binding = { root = root, key = KEY, connection = began }
local cleanup
function binding.disconnect()
    began:Disconnect()
    ended:Disconnect()
    blurred:Disconnect()
    if cleanup then cleanup:Disconnect() end
    if hidden and hidden.Parent == root then hidden.Enabled = true end
    hidden = nil
    if state.__MenuShortcut_CookieHub_V1 == binding then state.__MenuShortcut_CookieHub_V1 = nil end
end
state.__MenuShortcut_CookieHub_V1 = binding
cleanup = root.Destroying:Connect(binding.disconnect)
