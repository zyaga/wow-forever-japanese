-- Core/Slices.lua: long work done a little each frame (docs/architecture/addon-modules.md). Pure: no globals, no
-- frames. A job is a function that does part of its work and says whether work is left; the jobs run one after
-- another, first in first out, for BUDGET_MS of each frame, from a zero-delay timer. Nothing runs in combat.
--   Slices.setDeps({ clock, after, inCombat, log })  clock() in ms; after(seconds, fn); the rest optional
--   Slices.add(name, fn)   fn(over) → true while work is left; `over()` says this frame's time is up. A name
--                          already waiting is not added twice.
--   Slices.step()          the timer's callback
--   Slices.flush()         combat ended: the waiting jobs go on
--   Slices.deferred()      whether there is a timer to defer to
--   Slices.pending()       how many jobs wait
-- Without a timer a job runs to its end inside `add`. A job that raises is dropped and logged; the others go on.
local _, WFJ = ...
local Slices = {}
WFJ.Slices = Slices

Slices.BUDGET_MS = 2 -- of a frame's 16 ms at 60 frames a second

local deps = {}
local queue, waiting, scheduled = {}, {}, false

function Slices.setDeps(d)
  deps = d or {}
  queue, waiting, scheduled = {}, {}, false
end

function Slices.deferred() return type(deps.after) == "function" end

function Slices.pending() return #queue end

local function never() return false end

-- → a function that says whether this slice's time is up. Without a clock a slice ends at the first ask.
local function budget()
  local clock = deps.clock
  if type(clock) ~= "function" then
    local asked = false
    return function()
      local was = asked
      asked = true
      return was
    end
  end
  local stop = clock() + Slices.BUDGET_MS
  return function() return clock() >= stop end
end

local function inCombat()
  return type(deps.inCombat) == "function" and deps.inCombat() == true
end

local function schedule()
  if scheduled or #queue == 0 or inCombat() then return end
  scheduled = true
  deps.after(0, Slices.step)
end

function Slices.add(name, fn)
  if not Slices.deferred() then
    while fn(never) do end
    return
  end
  if waiting[name] then return end
  waiting[name] = true
  queue[#queue + 1] = { name = name, fn = fn }
  schedule()
end

function Slices.step()
  scheduled = false
  if inCombat() then return end
  local over = budget()
  while queue[1] do
    local job = queue[1]
    local ok, more = pcall(job.fn, over)
    if not ok then
      if type(deps.log) == "function" then deps.log(("%s stopped: %s"):format(job.name, tostring(more))) end
      more = false
    end
    if more then break end
    table.remove(queue, 1)
    waiting[job.name] = nil
    if over() then break end
  end
  schedule()
end

function Slices.flush() schedule() end
