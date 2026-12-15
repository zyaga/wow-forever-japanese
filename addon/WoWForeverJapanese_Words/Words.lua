-- WoWForeverJapanese_Words/Words.lua: the word data of WoW Forever Japanese, a folder the addon loads on demand
-- (ADR-119). The generated files after this one call WFJ.Data.add; in this folder that is the addon's entry point,
-- which takes only the word data's rows.
local _, WFJ = ...
WFJ.Data = WFJ_WordData
