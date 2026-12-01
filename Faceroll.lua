-- Faceroll: when a Need/Greed roll pops up, show the item's full tooltip
-- in the middle of the screen, as if you were hovering the icon.
-- Only one roll is shown at a time: the oldest roll still waiting for your
-- choice. Other roll windows are made invisible until then. Once you click
-- Need/Greed/Pass, the next one is shown.

local MAX_FRAMES = NUM_GROUP_LOOT_FRAMES or 4

local tip = CreateFrame("GameTooltip", "FacerollRollTip", UIParent, "GameTooltipTemplate")
tip:SetFrameStrata("DIALOG")

-- The open roll window whose roll started first (roll IDs only go up).
local function OldestRollFrame()
    local best
    for i = 1, MAX_FRAMES do
        local frame = _G["GroupLootFrame" .. i]
        if frame and frame:IsShown() and frame.rollID
            and (not best or frame.rollID < best.rollID) then
            best = frame
        end
    end
    return best
end

-- Make a roll window invisible and unclickable (or undo that). We don't
-- Hide() it: Blizzard reuses any hidden GroupLootFrame for new rolls, which
-- would overwrite a roll that is still pending.
local function SetMouseRecursive(obj, conceal)
    if obj.EnableMouse and obj.IsMouseEnabled then
        if conceal then
            if obj.facerollMouse == nil then
                obj.facerollMouse = obj:IsMouseEnabled()
                obj:EnableMouse(false)
            end
        elseif obj.facerollMouse ~= nil then
            obj:EnableMouse(obj.facerollMouse)
            obj.facerollMouse = nil
        end
    end
    for _, child in ipairs({ obj:GetChildren() }) do
        SetMouseRecursive(child, conceal)
    end
end

local function SetConcealed(frame, conceal)
    if (frame.facerollConcealed or false) == conceal then return end
    frame.facerollConcealed = conceal
    frame:SetAlpha(conceal and 0 or 1)
    SetMouseRecursive(frame, conceal)
end

local function Refresh()
    local frame = OldestRollFrame()

    -- Show only the oldest roll window; conceal the rest until it's done.
    for i = 1, MAX_FRAMES do
        local other = _G["GroupLootFrame" .. i]
        if other then
            SetConcealed(other, other:IsShown() and other ~= frame)
        end
    end

    if not frame then
        tip:Hide()
        return
    end

    tip:SetOwner(frame, "ANCHOR_NONE")
    tip:ClearAllPoints()
    tip:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    tip:SetLootRollItem(frame.rollID)
    tip:Show()
end

-- Wait a frame so the default UI has finished showing/hiding roll windows.
local function QueueRefresh()
    C_Timer.After(0, Refresh)
end

local hooked = {}
local function HookFrames()
    for i = 1, MAX_FRAMES do
        local frame = _G["GroupLootFrame" .. i]
        if frame and not hooked[i] then
            hooked[i] = true
            -- Refresh immediately (so a new window never flashes) and again
            -- next frame, once the default UI has settled.
            frame:HookScript("OnShow", function() Refresh(); QueueRefresh() end)
            frame:HookScript("OnHide", function() Refresh(); QueueRefresh() end)
        end
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("START_LOOT_ROLL")
f:RegisterEvent("CANCEL_LOOT_ROLL")
f:SetScript("OnEvent", function()
    HookFrames()
    QueueRefresh()
end)
