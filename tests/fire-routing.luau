local nativeTypeof = typeof
local HAS_DES_VARIANT = false
local nativeType = type
local function typeof(value)
    return nativeType(value) == "table" and value._type or nativeTypeof(value)
end
local function type(value)
    if nativeType(value) == "table" and value._type then return "userdata" end
    return nativeType(value)
end
local vec = {}
local function V(x, y, z)
    return setmetatable({_type="Vector3", x=x, y=y or 0, z=z or 0}, vec)
end
vec.__index = function(v, key)
    local length = math.sqrt(v.x*v.x + v.y*v.y + v.z*v.z)
    if key == "Magnitude" then return length end
    if key == "Unit" then return V(v.x/length, v.y/length, v.z/length) end
end
vec.__sub = function(a, b) return V(a.x-b.x, a.y-b.y, a.z-b.z) end
vec.__unm = function(a) return V(-a.x, -a.y, -a.z) end
vec.__add = function(a, b) return V(a.x+b.x, a.y+b.y, a.z+b.z) end
vec.__div = function(a, b) return V(a.x/b, a.y/b, a.z/b) end
vec.__mul = function(a, b) return V(a.x*b, a.y*b, a.z*b) end
local Vector3 = {zero=V(0)}
local function signal()
    local callbacks = {}
    return {Connect=function(_, callback)
        table.insert(callbacks, callback)
        return {Disconnect=function() end}
    end, Fire=function(_, ...)
        for _, callback in ipairs(callbacks) do callback(...) end
    end}
end
local function track(_) end
local __DES_DEAD = {false}
local function enabled() return true end
local function saMethod() return "ShootGun" end
local clusterOn, rapidOn = false, false
local function cluster() return clusterOn end
local function rapidfire() return rapidOn end
local function extraShots() return 2 end
local function dmgMult() return 1 end
local lp = {Character={Name="Local"}, CharacterAdded=signal()}
local workspace = {DescendantAdded=signal(), CurrentCamera={CFrame={Position=V(0)}}}
local RunService = {Heartbeat=signal(), RenderStepped=signal()}
local Instance = {new=function() return {} end}
local method = "FireServer"
local handle = {_type="Instance", Position=V(0)}
function handle:IsA(name) method="IsA"; return name == "BasePart" end
function handle:FindFirstChild(_) method="FindFirstChild"; return nil end
local calls = {}
local game = {}
game.IsA = function(self, class) return self.ClassName == class end
game.FindFirstChild = function(self, name) return self.Children and self.Children[name] end
game.GetAttribute = function(self, name) return self.Attributes and self.Attributes[name] end
game.FindFirstAncestorOfClass = function(self, class)
    local parent = self.Parent
    while parent do
        if parent.ClassName == class then return parent end
        parent = parent.Parent
    end
end
game.FindFirstChildOfClass = function(self, class)
    for _, child in pairs(self.Children or {}) do if child.ClassName == class then return child end end
end
game.IsDescendantOf = function(self, ancestor)
    local parent = self.Parent
    while parent do
        if parent == ancestor then return true end
        parent = parent.Parent
    end
    return false
end
local RaycastParams = {new=function() return {} end}
local Enum = {RaycastFilterType={Exclude="Exclude"}}
local weapon = {_type="Instance", ClassName="Tool", Parent=lp.Character, Attributes={Range=120}}
local muzzle = {_type="Instance", ClassName="Attachment", WorldPosition=V(5)}
handle.Parent = weapon; handle.ClassName="BasePart"; handle.Children={Muzzle=muzzle}
local remote = {Name="MainRemoteEvent"}
local mt = {__index=function(self, key) return rawget(self, key) end}
mt.__namecall = function(self, ...)
    assert(method == "FireServer", "FireServer lost: method became " .. method)
    assert(self == remote, "wrong remote")
    table.insert(calls, table.pack(...))
    return "sent"
end
local function getrawmetatable(_) return mt end
local function setreadonly(...) end
local function newcclosure(callback) return callback end
local function getnamecallmethod() return method end
local caller = false
local function checkcaller() return caller end
local target_char = {_type="Instance", Parent=workspace}
local target_pos, target_part, targeting = V(100), {_type="Instance", ClassName="BasePart",
    Parent=target_char, Position=V(90), Material="Plastic"}, true
local rayOverride, rayCalls = nil, 0
local expectedOrigin = muzzle.WorldPosition
workspace.Raycast = function(self, origin, direction, params)
    rayCalls += 1
    assert(self == workspace and origin == expectedOrigin, "use weapon origin, not camera")
    local limit = weapon.Children and weapon.Children.Range and weapon.Children.Range.Value or weapon.Attributes.Range
    if game.PlaceId == 106336635595718 then limit = math.min(limit, 200) end
    assert(direction.Magnitude <= limit, "finite segment inside weapon range")
    assert(params.FilterType == Enum.RaycastFilterType.Exclude, "exclude filter")
    assert(params.FilterDescendantsInstances[1] == lp.Character, "exclude shooter")
    assert(table.find(params.FilterDescendantsInstances, target_char), "exclude target only for obstruction checks")
    if rayOverride then return rayOverride(origin, direction, params) end
    return nil
end
local mouse_remote, mouse_arg
local function warn(...) end

-- INSERT_SYNC_BLOCK
-- INSERT_NAMECALL_BLOCK

local function send(args)
    method = "FireServer"
    local before = #calls
    assert(mt.__namecall(remote, table.unpack(args, 1, args.n)) == "sent")
    assert(#calls == before + (rapidOn and 3 or 1), "wrong send count")
    local sent = calls[#calls]
    assert(sent.n == args.n, "argument count changed")
    return sent
end
for _, action in ipairs({"ShootGun", "backdoor"}) do
    local sent = send(table.pack(action, handle, false, nil, V(10), {}, V(-1), nil, 1, nil))
    assert(sent[5] == target_pos and sent[6] == target_part, "single shot fields")
    for _, clustered in ipairs({false, true}) do
        clusterOn = clustered
        local pellets = {{Position=V(10), AimPosition=V(10)}}
        sent = send(table.pack(action, handle, false, pellets, nil, nil, nil, nil, 1, nil))
        assert((sent[4][1].Position-target_pos).Magnitude == 0, "pellet fields")
    end
end
local sent = send(table.pack("ShootGun", handle, false, V(10), {{Position=V(10)}}, nil, nil, nil, 1, nil))
assert(sent[4] == target_pos and (sent[5][1].Position-target_pos).Magnitude == 0, "alternate pellet layout")

local function single(action)
    return table.pack(action or "ShootGun", handle, false, nil, V(10), {}, V(-1), nil, 1, nil)
end
local function expectOriginal(args, label)
    local before = rayCalls
    local result = send(args)
    for i=1,args.n do assert(result[i] == args[i], label .. " argument " .. i) end
    return rayCalls-before
end
local wall = {_type="Instance", Parent=workspace}
rayOverride = function() return {Position=V(30), Instance=wall, Normal=V(-1), Distance=25} end
expectOriginal(single(), "wall blocks single")
expectOriginal(single("backdoor"), "wall blocks alternate action")
for _, clustered in ipairs({false, true}) do
    clusterOn = clustered
    local pellets = {{Position=V(10), AimPosition=V(10)}, {Position=V(11), AimPosition=V(11)}}
    expectOriginal(table.pack("ShootGun", handle, false, pellets), "wall blocks pellets")
end
expectOriginal(table.pack("ShootGun", handle, false, V(10), {{Position=V(10)}}), "wall blocks alternate pellet layout")
rayOverride = function() return nil end
sent = send(single())
assert(sent[5] == target_pos and sent[6] == target_part, "clear predicted point need not intersect current body")
local actualDirection = target_part.Position-muzzle.WorldPosition
rayOverride = function(_, direction)
    if (direction-actualDirection).Magnitude < 0.001 then return nil end
    return {Instance=wall, Position=V(95), Distance=90}
end
expectOriginal(single(), "wall at predicted point blocks otherwise visible target")
rayOverride = function(_, direction)
    if (direction-actualDirection).Magnitude < 0.001 then return {Instance=wall, Position=V(30), Distance=25} end
    return nil
end
expectOriginal(single(), "hidden real target cannot be rescued by clear predicted point")
rayOverride = function() error("simulated raycast failure") end
expectOriginal(single(), "raycast error preserves fire")
rayOverride = nil
target_pos = V(126)
assert(expectOriginal(single(), "out of range") == 0, "reject beyond range before raycasting")
target_pos = V(125)
assert(send(single())[5] == target_pos, "exact muzzle range boundary")
target_pos = V(100)
target_part.Position = V(126)
assert(expectOriginal(single(), "actual target outside range despite in-range prediction") == 0)
target_part.Position = V(90)
weapon.Attributes.Range = 50
assert(expectOriginal(single(), "changed weapon range") == 0, "no stale range cache")
for _, invalid in ipairs({0, -1, math.huge, 0/0}) do
    weapon.Attributes.Range = invalid
    assert(expectOriginal(single(), "invalid range") == 0)
end
weapon.Attributes.Range = nil
assert(expectOriginal(single(), "missing range") == 0)
weapon.Children = {Range={_type="Instance", ClassName="NumberValue", Value=120}}
sent = send(single())
assert(sent[5] == target_pos, "Range NumberValue works without attribute")
weapon.Children.Range.ClassName = "IntValue"
assert(send(single())[5] == target_pos, "Range IntValue works without attribute")
weapon.Attributes.Range = 20
assert(send(single())[5] == target_pos, "value takes precedence over obsolete attribute")
weapon.Children.Range.Value = 70
assert(expectOriginal(single(), "real shotgun range") == 0)
weapon.Children.Range.Value = 250
game.PlaceId = 106336635595718
target_pos = V(206)
assert(expectOriginal(single(), "live handler caps range at 200") == 0)
target_pos = V(205)
assert(send(single())[5] == target_pos, "live 200-stud boundary")
game.PlaceId = nil
target_pos = V(100)
weapon.Children = nil
weapon.Attributes.Range = 120
handle.Children.Muzzle = nil
assert(expectOriginal(single(), "missing muzzle") == 0)
handle.Children.Muzzle = muzzle

-- INSERT_TACTICAL_CASES

rayOverride = nil
sent = send(single())
assert(sent[5] == target_pos and sent[6] == target_part and sent[7].x == -1,
    "preserve prediction after range and both visibility checks")
local originalPellets = {{Position=V(10), AimPosition=V(10)}, {Position=V(10), AimPosition=V(10)}}
local pelletCalls = 0
rayOverride = function()
    pelletCalls += 1
    if pelletCalls == 4 then return {Position=V(30), Instance=wall, Normal=V(-1), Distance=25} end
    return nil
end
sent = send(table.pack("ShootGun", handle, false, originalPellets))
assert(sent[4] ~= originalPellets, "clone redirected array")
assert((sent[4][1].Position-target_pos).Magnitude == 0 and sent[4][1].Distance == 95 and sent[4][1].Material == "Plastic", "validated predicted pellet data")
assert(sent[4][2] ~= originalPellets[2]
    and (sent[4][2].Position-target_pos).Magnitude == 0,
    "blocked spread pellet falls back to validated target center")
assert(originalPellets[1].Position.x == 10, "input pellet not mutated")
rayOverride = nil
local helper = {_type="Instance", ClassName="BasePart", Parent=workspace, CanCollide=false, Transparency=1}
rayOverride = function(_, _, params)
    if not table.find(params.FilterDescendantsInstances, helper) then return {Instance=helper} end
    return nil
end
assert(send(single())[5] == target_pos, "transparent noncolliding helper does not block")
helper.CanCollide = true
expectOriginal(single(), "transparent solid wall still blocks")
helper.CanCollide = false; helper.Transparency = 0
expectOriginal(single(), "visible noncolliding wall still blocks")
helper.Transparency = 1
helper.Parent = {ClassName="Model", Parent=workspace, Children={Humanoid={ClassName="Humanoid"}}}
expectOriginal(single(), "invisible player part still blocks")
rayOverride = nil
if HAS_DES_VARIANT then
clusterOn = false
target_part.Position = V(20)
target_pos = V(25)
local farSpread = {
    {Position=V(10), AimPosition=V(105, 5)},
    {Position=V(10), AimPosition=V(105, -5)},
}
sent = send(table.pack("ShootGun", handle, false, farSpread))
assert(math.abs(sent[4][1].Position.y - 1) < 0.001
    and math.abs(sent[4][2].Position.y + 1) < 0.001,
    "full-range shotgun spread scales to nearby target distance")
clusterOn = true
sent = send(table.pack("ShootGun", handle, false, farSpread))
assert(sent[4][1].Position.y == 0 and sent[4][2].Position.y == 0,
    "cluster mode removes spread")
clusterOn = false
target_part.Position = V(90)
target_pos = V(100)
end
if HAS_DES_VARIANT then
game.PlaceId = 140035373308930
weapon.Attributes.Range = 95
target_part.Position = V(70)
target_pos = V(80)
expectedOrigin = V(2)
local variantPellets = {{Position=V(10), AimPosition=V(10)}}
sent = send(table.pack("ShootGun", handle, expectedOrigin, variantPellets))
assert(sent[4] ~= variantPellets and (sent[4][1].Position-target_pos).Magnitude == 0,
    "shotgun uses the origin sent to the server")
assert(visualShots[#visualShots].origin == expectedOrigin,
    "visual endpoint matches the server shot origin")
game.PlaceId = nil
weapon.Attributes.Range = 120
target_part.Position = V(90)
target_pos = V(100)
expectedOrigin = muzzle.WorldPosition
end
rapidOn = true
send(table.pack("ShootGun", handle, false, nil, V(10), {}, V(-1), nil, 1))
rapidOn = false
targeting = false
local original = V(15)
sent = send(table.pack("ShootGun", handle, false, nil, original, {}, V(-1), nil, 1))
assert(sent[5] == original, "no target passthrough")
caller = true
sent = send(table.pack("OtherAction", nil, nil))
assert(sent[1] == "OtherAction", "caller passthrough")
print("PASS: Range value/attribute resolution, live 200-stud cap, prediction, walls/helpers, per-pellet checks, FireServer forwarding")
