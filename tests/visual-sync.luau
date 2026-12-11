local now = 0
local os = {clock = function() return now end}
local nativeTypeof = typeof
local function typeof(value)
    return type(value) == "table" and value._type or nativeTypeof(value)
end
local vec = {}
vec.__index = function(v, key)
    if key == "Magnitude" then return math.sqrt(v.x*v.x + v.y*v.y + v.z*v.z) end
end
local function V(x, y, z) return setmetatable({_type="Vector3", x=x, y=y or 0, z=z or 0}, vec) end
vec.__sub = function(a, b) return V(a.x-b.x, a.y-b.y, a.z-b.z) end
local function signal()
    local callbacks = {}
    return {
        Connect = function(_, callback)
            table.insert(callbacks, callback)
            return {Disconnect=function() end}
        end,
        Fire = function(_, ...)
            for _, callback in ipairs(callbacks) do callback(...) end
        end,
    }
end
local cleanup = {}
local function track(connection) table.insert(cleanup, connection) end
local __DES_DEAD = {false}
local isEnabled = true
local targeting = true
local function enabled() return isEnabled end
local function saMethod() return "ShootGun" end
local lp = {Character={Name="Local"}, CharacterAdded=signal()}
local workspace = {DescendantAdded=signal()}
local RunService = {Heartbeat=signal(), RenderStepped=signal()}
local Instance = {new=function() return {} end}
local function makeBeam(owner, endpoint, ready)
    local ray = {Name="BULLET_RAYS", Parent=workspace, GetAttribute=function() return owner end}
    local beam = {Parent=ray, Enabled=true, IsA=function(_, name) return name == "Beam" end}
    beam.Attachment0 = {WorldPosition=V(0)}
    if ready ~= false then beam.Attachment1 = {WorldPosition=endpoint} end
    return beam
end

-- INSERT_SYNC_BLOCK

local function expect(beam, position, label)
    assert((beam.Attachment1.WorldPosition-position).Magnitude < 0.001, label)
end
local before = makeBeam("Local", V(10))
workspace.DescendantAdded:Fire(before)
assert(not before.Enabled, "hide original direction immediately")
RunService.RenderStepped:Fire()
assert(not before.Enabled, "stay hidden when render precedes shot data")
queueVisualShot(V(10), V(20))
expect(before, V(10), "queue does not touch Instances inside namecall")
RunService.RenderStepped:Fire()
expect(before, V(20), "visual before remote")
assert(before.Enabled, "reveal corrected direction before rendering")
assert(before.Attachment1.Parent == before.Parent, "endpoint lifetime follows ray")

queueVisualShot(V(30), V(40))
local foreign = makeBeam("Other", V(30))
workspace.DescendantAdded:Fire(foreign)
assert(foreign.Enabled, "foreign beam stays visible")
expect(foreign, V(30), "foreign visual untouched")
assert(#visualShots == 1, "foreign visual does not consume shot")
local after = makeBeam("Local", V(30))
workspace.DescendantAdded:Fire(after)
assert(not after.Enabled, "hide even when shot already queued")
RunService.Heartbeat:Fire()
expect(after, V(40), "remote before visual")
assert(after.Enabled, "reveal after heartbeat correction")

queueVisualShot(V(50), V(60))
local late = makeBeam("Local", V(50), false)
workspace.DescendantAdded:Fire(late)
assert(#visualShots == 1, "unready visual does not consume shot")
RunService.RenderStepped:Fire()
assert(not late.Enabled, "unready attachment never flashes")
late.Attachment1 = {WorldPosition=V(50)}
RunService.Heartbeat:Fire()
expect(late, V(60), "late attachment")
assert(late.Enabled, "late attachment reveals corrected beam")

local disabled = makeBeam("Local", V(61))
disabled.Enabled = false
workspace.DescendantAdded:Fire(disabled)
queueVisualShot(V(61), V(62))
RunService.RenderStepped:Fire()
expect(disabled, V(62), "originally disabled beam corrected")
assert(not disabled.Enabled, "originally disabled beam remains disabled")

targeting = false
local untargeted = makeBeam("Local", V(63))
workspace.DescendantAdded:Fire(untargeted)
assert(untargeted.Enabled and #visualBeams == 0, "normal shot stays visible")
targeting = true

queueVisualShot(V(70), V(80))
now = 1
local expired = makeBeam("Local", V(70))
workspace.DescendantAdded:Fire(expired)
RunService.Heartbeat:Fire()
expect(expired, V(70), "expired shot not reused")
queueVisualShot(V(90), V(100))
local cleared = makeBeam("Local", V(90))
workspace.DescendantAdded:Fire(cleared)
assert(not cleared.Enabled, "pending beam hidden")
isEnabled = false
RunService.Heartbeat:Fire()
assert(#visualShots == 0 and #visualBeams == 0, "disable clears buffers")
assert(cleared.Enabled, "disable restores pending visual")
isEnabled = true
queueVisualShot(V(90), V(100))
lp.CharacterAdded:Fire()
assert(#visualShots == 0, "respawn clears buffers")
for i=1,200 do queueVisualShot(V(i), V(i+1)) end
assert(#visualShots == VISUAL_LIMIT, "bounded queue")
local unloading = makeBeam("Local", V(200))
workspace.DescendantAdded:Fire(unloading)
for _, connection in ipairs(cleanup) do connection:Disconnect() end
assert(unloading.Enabled, "unload restores pending visual")
workspace.DescendantAdded:Fire(makeBeam("Local", V(200)))
assert(#visualShots == 0 and #visualBeams == 0, "unload prevents deferred work")
print("PASS: no uncorrected visible frame, both event orders, late attachments, enabled state, foreign/normal shots, expiry, cleanup")
