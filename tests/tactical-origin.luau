-- Inserted into the actual v2 shot-router fixture; other games retain their strict Muzzle requirement.
game.PlaceId = 113928134622362
weapon.Name = "[TacticalShotgun]"
weapon.Children = {Range={_type="Instance", ClassName="NumberValue", Value=80}}
handle.Position = V(10)
handle.Children.Muzzle = nil
expectedOrigin = handle.Position
target_pos, target_part.Position = V(80), V(75)
local tacticalContext = shotContext(handle, target_char, target_part)
assert(tacticalContext and tacticalContext.origin == handle.Position and tacticalContext.range == 80,
    "Tactical shares Handle fallback with trigger validation")
assert(send(single())[5] == target_pos, "Tactical single-shot redirect without Muzzle")
local tacticalPellets = {{Position=V(20), AimPosition=V(20)}, {Position=V(20), AimPosition=V(20)}}
local tacticalSent = send(table.pack("ShootGun", handle, false, tacticalPellets))
assert(tacticalSent[4] ~= tacticalPellets and tacticalSent[4][1].Distance == 70, "Tactical pellets redirect from Handle")
assert(tacticalSent[4][2].Instance == target_part, "all clear Tactical pellets redirect")
target_pos = V(90)
assert(send(single())[5] == target_pos, "Tactical exact 80-stud boundary")
target_pos = V(90.01)
assert(expectOriginal(single(), "Tactical beyond 80 studs") == 0)
target_pos = V(80);target_part.Position = V(91)
assert(expectOriginal(single(), "Tactical actual target beyond range") == 0)
target_part.Position = V(75)
rayOverride = function() return {Instance=wall, Position=V(30), Normal=V(-1)} end
expectOriginal(single(), "Tactical wall still blocks")
rayOverride = nil
weapon.Name = "[Revolver]"
assert(expectOriginal(single(), "no fallback for unverified weapon") == 0)
weapon.Name = "[TacticalShotgun]";game.PlaceId = 72718817924627
assert(expectOriginal(single(), "no fallback for unverified place") == 0)
game.PlaceId = 113928134622362
handle.Children.Muzzle = {ClassName="Part"}
assert(expectOriginal(single(), "wrong-class muzzle does not trigger fallback") == 0)
handle.Children.Muzzle = muzzle;expectedOrigin = muzzle.WorldPosition
assert(shotContext(handle, target_char, target_part).origin == muzzle.WorldPosition, "real muzzle takes precedence")
game.PlaceId = nil;weapon.Name = nil;weapon.Children = nil;weapon.Attributes.Range = 120
handle.Position = V(0);target_pos = V(100);target_part.Position = V(90)
print("PASS: scoped Tactical Handle origin, pellets, 80-stud range, walls and Muzzle precedence")
