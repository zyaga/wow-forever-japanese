-- Core/Slices: long work done a little each frame. Pure: loaded with no WoW globals.
local H = require("tests.lua.spec.helpers")

-- A clock the jobs move by hand and a timer that keeps its callbacks until the spec runs a frame.
local function world(opts)
  opts = opts or {}
  local w = { now = 0, timers = {}, combat = false, logged = {} }
  local WFJ = {}
  H.loadPure("Core/Slices.lua", "WoWForeverJapanese", WFJ)
  w.Slices = WFJ.Slices
  w.Slices.setDeps({
    clock = not opts.noClock and function() return w.now end or nil,
    after = not opts.noTimer and function(_, fn) w.timers[#w.timers + 1] = fn end or nil,
    inCombat = function() return w.combat end,
    log = function(message) w.logged[#w.logged + 1] = message end,
  })
  -- one frame: every timer due runs once, and the clock starts a new frame. → how many ran
  function w.frame()
    local due = w.timers
    w.timers = {}
    for _, fn in ipairs(due) do fn() end
    return #due
  end
  -- a job of `n` units, each taking `ms` of the clock; it asks `over` after every unit
  function w.job(n, ms, log, name)
    local done = 0
    return function(over)
      while done < n do
        done = done + 1
        w.now = w.now + ms
        log[#log + 1] = name or done
        if over() then return done < n end
      end
      return false
    end
  end
  return w
end

describe("Core/Slices", function()
  it("stops a slice when its 2 ms are up and goes on from a zero-delay timer", function()
    local w, log = world(), {}
    assert.are.equal(2, w.Slices.BUDGET_MS)
    w.Slices.add("count", w.job(5, 1, log))
    assert.are.same({}, log) -- nothing runs where it was added
    assert.are.equal(1, w.frame())
    assert.are.same({ 1, 2 }, log)
    w.frame()
    assert.are.same({ 1, 2, 3, 4 }, log)
    w.frame()
    assert.are.same({ 1, 2, 3, 4, 5 }, log)
    assert.are.equal(0, w.Slices.pending())
    assert.are.equal(0, w.frame()) -- no timer is left behind once the work is done
  end)

  it("runs the jobs first in, first out, and shares one frame's time between them", function()
    local w, log = world(), {}
    w.Slices.add("a", w.job(1, 0.5, log, "a"))
    w.Slices.add("b", w.job(3, 1, log, "b"))
    w.frame()
    assert.are.same({ "a", "b", "b" }, log) -- a's half millisecond, then b until the frame's 2 ms are gone
    w.frame()
    assert.are.same({ "a", "b", "b", "b" }, log)
  end)

  it("does not queue a name that is already waiting", function()
    local w, log = world(), {}
    w.Slices.add("count", w.job(1, 1, log, "first"))
    w.Slices.add("count", w.job(1, 1, log, "second"))
    w.frame()
    w.frame()
    assert.are.same({ "first" }, log)
    w.Slices.add("count", w.job(1, 1, log, "again")) -- done: the name is free
    w.frame()
    assert.are.same({ "first", "again" }, log)
  end)

  it("runs nothing in combat, and goes on when the fight is over", function()
    local w, log = world(), {}
    w.combat = true
    w.Slices.add("count", w.job(3, 1, log))
    assert.are.equal(0, w.frame()) -- not even a timer
    w.combat = false
    w.Slices.flush()
    w.frame()
    assert.are.same({ 1, 2 }, log)
    w.combat = true -- a fight starts with a timer already set: its slice does nothing
    w.frame()
    assert.are.same({ 1, 2 }, log)
    w.combat = false
    w.Slices.flush()
    w.frame()
    assert.are.same({ 1, 2, 3 }, log)
  end)

  it("drops a job that raises, logs it, and runs the others", function()
    local w, log = world(), {}
    w.Slices.add("bad", function() error("boom") end)
    w.Slices.add("good", w.job(1, 1, log, "good"))
    w.frame()
    assert.are.same({ "good" }, log)
    assert.are.equal(1, #w.logged)
    assert.is_truthy(w.logged[1]:find("bad stopped", 1, true))
    assert.is_truthy(w.logged[1]:find("boom", 1, true))
    assert.are.equal(0, w.Slices.pending())
  end)

  it("ends a slice at the first ask when there is no clock", function()
    local w, log = world({ noClock = true }), {}
    w.Slices.add("count", w.job(3, 1, log))
    w.frame()
    assert.are.same({ 1, 2 }, log) -- the first ask says go on, the second says stop
    w.frame()
    assert.are.same({ 1, 2, 3 }, log)
  end)

  it("runs a job to its end where it is added when there is no timer", function()
    local w, log = world({ noTimer = true }), {}
    assert.is_false(w.Slices.deferred())
    w.Slices.add("count", w.job(4, 5, log))
    assert.are.same({ 1, 2, 3, 4 }, log)
    assert.are.equal(0, w.Slices.pending())
  end)
end)
