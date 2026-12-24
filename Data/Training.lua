-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Training = {}
-- Stable skill-line identifiers. Numeric APIs avoid localized skill names.
AC.Training.WeaponSkills = {
    [0]=44, [1]=172, [2]=45, [3]=46, [4]=54, [5]=160,
    [6]=229, [7]=43, [8]=55, [10]=136, [13]=473, [15]=173,
    [16]=176, [18]=226, [19]=228,
}
AC.Training.Plate = 293
AC.Training.Mail = 413
AC.Training.DualWield = 118
AC.Training.Shield = 433

-- Missing/zero rank is not evidence of proficiency. Do not open or expand
-- the skill UI; only query the player's skill records by stable ID.
function AC.Training.Read()
    local api = C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID
    if not api then return nil end
    local ids = { 293, 413, 118, 433 }
    for _, id in pairs(AC.Training.WeaponSkills) do ids[#ids+1] = id end
    local learned, observed, available = {}, {}, false
    for _, id in ipairs(ids) do
        local ok, info = pcall(api, id)
        if not ok then return nil end
        if type(info) == "table" and info.skillID == id
            and type(info.rank) == "number" and info.rank >= 0 then
            available = true
            if info.rank > 0 then learned[id] = true; observed[id] = true
            else observed[id] = false end
        end
    end
    return available and learned or nil, available and observed or nil
end
