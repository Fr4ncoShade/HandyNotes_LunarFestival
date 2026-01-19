-- Addon declaration
HandyNotes_LunarFestival = LibStub("AceAddon-3.0"):NewAddon("HandyNotes_LunarFestival","AceEvent-3.0")
local HNLF = HandyNotes_LunarFestival
local L = LibStub("AceLocale-3.0"):GetLocale("HandyNotes_LunarFestival")

---------------------------------------------------------
-- Our db upvalue and db defaults
local db
local defaults = {
	profile = {
		icon_scale				= 1.0,
		icon_alpha				= 1.0,
		completed 				= false,
		onlyActive			 	= false,
		showExtra   			= true,
	},
}

---------------------------------------------------------
-- Localize some globals
local next = next
local select = select
local string_find = string.find
local GameTooltip = GameTooltip
local WorldMapTooltip = WorldMapTooltip
local HandyNotes = HandyNotes
local CalendarGetDate = CalendarGetDate

local tonumber = tonumber
local strsplit = strsplit

---------------------------------------------------------
-- Constants and icons
local defkey = "default"
local iconDB = {

	["LunarFestival"]   = "Interface\\AddOns\\HandyNotes_LunarFestival\\CoinOfAncestryLightBlue.tga",
	["LunarFestivalExtra"] = "Interface\\AddOns\\HandyNotes_LunarFestival\\CoinOfAncestryDeepPink.tga",
	
	--["LunarFestival"]   = "Interface\\AddOns\\HandyNotes_LunarFestival\\CoinOfAncestryDeepRed.tga",
	--["LunarFestival"]   = "Interface\\Icons\\inv_misc_elvencoins",
	--["LunarFestival"]   = "Interface\\AddOns\\HandyNotes_LunarFestival\\CoinOfAncestry.tga",
	--["LunarFestivalExtra"] = "Interface\\AddOns\\HandyNotes_LunarFestival\\CoinOfAncestry.tga",
	[defkey] = "Interface\\Icons\\INV_Misc_QuestionMark", -- default fallback icon
}

setmetatable(iconDB, {__index = function(t, k)
		local v = t[defkey]
		rawset(t, k, v)
		return v
	end
})

---------------------------------------------------------
local completedQuests = {}

local frame = CreateFrame("Frame")
frame:RegisterEvent("QUEST_QUERY_COMPLETE")
frame:RegisterEvent("QUEST_FINISHED")
frame:SetScript("OnEvent", function(self, event)
    if event == "QUEST_FINISHED" then
        QueryQuestsCompleted()
        return
    end

    wipe(completedQuests)
    local t = {}
    GetQuestsCompleted(t)
    for questID, done in pairs(t) do
        if done then
            completedQuests[questID] = true
        end
    end
    HNLF:SendMessage("HandyNotes_NotifyUpdate", "LunarFestival")
end)

---------------------------------------------------------
-- Plugin Handlers to HandyNotes
local HNLFHandler = {}

local function createWaypoint(button, mapFile, coord)
	local c, z = HandyNotes:GetCZ(mapFile)
	local x, y = HandyNotes:getXY(coord)
	local vType, vName, vGuild = strsplit(":", HNLF_Data[mapFile][coord])
	
	if TomTom then
		TomTom:AddZWaypoint(c, z, x*100, y*100, vName)
	elseif Cartographer_Waypoints then
		Cartographer_Waypoints:AddWaypoint(NotePoint:new(HandyNotes:GetCZToZone(c, z), x, y, vName))
	end
end

local clickedNote, clickedNoteZone
local info = {}
local function generateMenu(button, level)
	if (not level) then return end
	for k in pairs(info) do info[k] = nil end
	if (level == 1) then
		info.isTitle      = 1
		info.text         = L["HandyNotes"]
		info.notCheckable = 1
		UIDropDownMenu_AddButton(info, level)

		if TomTom or Cartographer_Waypoints then
			info.disabled     = nil
			info.isTitle      = nil
			info.notCheckable = nil
			info.text = L["Create waypoint"]
			info.icon = nil
			info.func = createWaypoint
			info.arg1 = clickedNoteZone
			info.arg2 = clickedNote
			UIDropDownMenu_AddButton(info, level)
		end

		info.text         = L["Close"]
		info.icon         = nil
		info.func         = function() CloseDropDownMenus() end
		info.arg1         = nil
		info.arg2         = nil
		info.notCheckable = 1
		UIDropDownMenu_AddButton(info, level)
	end
end

local HNLF_Dropdown = CreateFrame("Frame", "HandyNotes_LunarFestivalDropdownMenu")
HNLF_Dropdown.displayMode = "MENU"
HNLF_Dropdown.initialize = generateMenu

function HNLFHandler:OnClick(button, down, mapFile, coord)
	if TomTom or Cartographer_Waypoints then
		if button == "RightButton" and not down then
			clickedNoteZone = mapFile
			clickedNote = coord
			ToggleDropDownMenu(1, nil, HNLF_Dropdown, self, 0, 0)
		end
	end
end

function HNLFHandler:OnEnter(mapFile, coord)
    local tooltip = self:GetParent() == WorldMapButton and WorldMapTooltip or GameTooltip

    if self:GetCenter() > UIParent:GetCenter() then
        tooltip:SetOwner(self, "ANCHOR_LEFT")
    else
        tooltip:SetOwner(self, "ANCHOR_RIGHT")
    end

    local raw = HNLF_Data[mapFile] and HNLF_Data[mapFile][coord]
    if not raw then return end

    local vType, vName, vGuild, questID = string.match(raw, "([^:]+):([^:]+):([^:]*):?(%d*)")

    if vName then
        tooltip:AddLine("|cffe0e0e0" .. vName .. "|r")
    end
    if vGuild and vGuild ~= "" then
        --tooltip:AddLine(vGuild)
		tooltip:AddLine("|cffe0e0e0" .. vGuild .. "|r")
    end

    if questID and questID ~= "" then
        local qID = tonumber(questID)
        if qID then
            local completed = completedQuests[qID] or false
            if completed then
                tooltip:AddLine("|cff00ff00Completed|r")
            else
                tooltip:AddLine("|cffff0000Not completed|r")
            end
        else
            tooltip:AddLine("|cffff0000Invalid quest ID|r")
        end
    end

    tooltip:Show()
end

function HNLFHandler:OnLeave(mapFile, coord)
	if self:GetParent() == WorldMapButton then
		WorldMapTooltip:Hide()
	else
		GameTooltip:Hide()
	end
end

local function iter(t, prestate)
    if not t then return nil end
    local state, value = next(t, prestate)
    while state do
        if value then
            local vType, vName, vGuild, questID = strsplit(":", value)
            local isCompleted = false
            if questID and questID ~= "" then
                isCompleted = completedQuests[tonumber(questID)] or false
            end

		if vType == "LunarFestivalExtra" and not db.profile.showExtra then
			elseif db.profile.completed or not isCompleted then
				local icon = iconDB[vType]
				return state, nil, icon, db.profile.icon_scale, db.profile.icon_alpha
			end
        end
        state, value = next(t, state)
    end
    return nil, nil, nil, nil
end

----------
local function IsActive()
    local _, month, day = CalendarGetDate()
    return (month == 1 and day >= 19) or (month == 2 and day <= 9)
end

function HNLFHandler:GetNodes(mapFile)
--print("HandyNotes SummerFestival GetNodes mapFile:", mapFile)
	--if not IsActive() then
	if db.profile.onlyActive and not IsActive() then
		return function() return nil end, nil, nil
	end
	return iter, HNLF_Data[mapFile], nil
end

---------------------------------------------------------
-- Options table

local options = {
	type = "group",
	name = L["Title"],
	desc = L["Desc"],
	get = function(info) return db.profile[info.arg] end,
	set = function(info, v)
		db.profile[info.arg] = v
		HNLF:SendMessage("HandyNotes_NotifyUpdate", "LunarFestival")
	end,
	args = {
		desc = {
			name = L["Setting desc"], 
			type = "description",
			order = 0,
		},
		icon_scale = {
			type = "range",
			name = L["Icon Scale"],
			desc = L["The scale of the icons"],
			min = 0.25, max = 2, step = 0.01,
			arg = "icon_scale",
			order = 10,
		},
		icon_alpha = {
			type = "range",
			name = L["Icon Alpha"],
			desc = L["The alpha transparency of the icons"],
			min = 0, max = 1, step = 0.01,
			arg = "icon_alpha",
			order = 20,
		},
		show_on_continent = {
			type = "toggle",
			name = L["Show completed"],
			desc = L["Already visited"],
			arg = "completed",
			order = 30,			
		},
		onlyActive = {
			type = "toggle",
			name = L["Show only during"], 
			desc = L["Display only when active"], 
			arg = "onlyActive",
			order = 40,
		},
		showExtra = {
	type = "toggle",
	name = L["Show extra"],
	desc = L["Extra desc"],
	--name = "Show extra",
	--desc = "Show additional Lunar Festival markers",
	arg = "showExtra",
	order = 50,
},

	},
}

---------------------------------------------------------
-- Addon initialization

function HNLF:OnInitialize()
	db = LibStub("AceDB-3.0"):New("HandyNotes_LunarFestivalDB", defaults)
	self.db = db
--[[
	local faction = UnitFactionGroup("player")
	if faction == "Alliance" then
		HNLF_Data = HNLF_Alliance
	elseif faction == "Horde" then
		HNLF_Data = HHE_Horde
	end
]]
	HandyNotes:RegisterPluginDB("LunarFestival", HNLFHandler, options)
	QueryQuestsCompleted()
end

function HNLF:OnEnable()
	HNLF:SendMessage("HandyNotes_NotifyUpdate", "LunarFestival")
end