local function node(class,name,parent)
 local self={ClassName=class,Name=name,Children={}}
 function self:FindFirstChild(key) return self.Children[key] end
 function self:IsA(expected) return self.ClassName==expected end
 if parent then parent.Children[name]=self end
 return self
end
local game=node("DataModel","game")
local rs=node("ReplicatedStorage","ReplicatedStorage",game)
local ws=node("Workspace","Workspace",game)
local ignored=node("Folder","Ignored",ws)
node("Folder","Drop",ignored)
node("RemoteEvent","MainEvent",rs)
local env={}
local function getgenv() return env end
-- INSERT_LOADER
local function chosen() local g=find(); return g and g.id end
game.PlaceId=90883047064852;game.GameId=10784501025
node("Folder","Stands",rs);node("ModuleScript","MainModule",rs)
assert(chosen()=="deshood","new Des clone with Boom-like map must use Des")
game.PlaceId=0;game.GameId=0
assert(chosen()=="deshood","new IDs still use Des")
rs.Children.Stands=nil
assert(chosen()==nil,"generic MainEvent/Drop alone is ambiguous")
local modules=node("Folder","Modules",rs)
node("ModuleScript","GunModule",modules)
assert(chosen()=="boomhood","GunModule protocol selects Boom")
node("RemoteEvent","ZHDModWarn",rs)
assert(chosen()=="zhd","ZHD marker takes priority over generic gun module")
rs.Children.Modules=nil
assert(chosen()=="zhd","ZHD fingerprint")
rs.Children.ZHDModWarn=nil
game.PlaceId=113928134622362
assert(chosen()=="silentaim","existing v2 place preserves profile")
game.PlaceId=106336635595718
assert(chosen()=="deshood","existing Des place")
game.PlaceId=140035373308930;game.GameId=10787537586
assert(chosen()=="deshood","shotgun-origin Des variant without Stands")
game.PlaceId=0
assert(chosen()=="deshood","shotgun-origin Des universe id")
game.PlaceId=0;game.GameId=0
env.EXORA_GAME="zhd"
assert(chosen()=="zhd","explicit force preserved")
print("PASS: new Des clone, distinct Boom/ZHD, ambiguous fallback, known IDs and force")
