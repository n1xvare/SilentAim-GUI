local function row(label, default) return {l=label,d=default} end
local T,S,K,D,B=row,row,row,row,row
-- INSERT_MENU
local menu={}
for _,page in ipairs(PAGES) do
    for _,tab in ipairs(page.tabs) do
        for _,side in ipairs({"left","right"}) do
            for _,spec in ipairs(tab[side] or {}) do
                menu[(page.id or page.name).."/"..(tab.id or tab.name).."/"..spec.l]=spec
            end
        end
    end
end
for _,key in ipairs({"Aim/CHK/Wall Check","Aim/CHK/KO Check","Aim/CHK/Gun Check","Aim/CHK/Friend Check",
    "Aim/CHK/Crew Check","Aim/SA/Show FOV","Aim/SA/FOV Color","Aim/SA/FOV Thickness","Aim/SA/SA Method",
    "Aim/DMG/Damage Boost","Aim/DMG/Damage Mult","Vis/ESP/Box Style","Settings/Loader/Auto Rejoin"}) do
    assert(menu[key],"missing control: "..key)
end
assert(not menu["Aim/SA/Show FOV"].d and not menu["Vis/ESP/Box ESP"].d and not menu["Aim/AV/AimViewer Enabled"].d,
    "visuals opt-in")
local Values={["Aim/TB/KO Check"]=false,["Aim/TB/Wall Check"]=true}
-- INSERT_CHECKS
assert(not kochk() and wallchk(),"migrate old TB checks")
assert(Values["Aim/TB/KO Check"]==nil and Values["Aim/CHK/V2 Checks Migrated"],"migration marker")
local function set(name,value) Values["Aim/CHK/"..name]=value end
set("Wall Check",false)
local now=0
local os={clock=function() return now end}
local jobs={}
local task={spawn=function(f) jobs[#jobs+1]=f end}
local cleanup={}
local function track(c) cleanup[#cleanup+1]=c end
local __SAV2_DEAD={false}
local methods={}
local function node(cls,name,parent)
    local n=setmetatable({ClassName=cls,Name=name,Parent=parent,Children={},Attributes={}},{__index=methods})
    if parent then parent.Children[name]=n end
    return n
end
function methods:IsA(cls) return self.ClassName==cls or cls=="BasePart" and self.ClassName=="Part" end
function methods:FindFirstChild(name) return self.Children[name] end
function methods:FindFirstChildOfClass(cls) for _,v in pairs(self.Children) do if v:IsA(cls) then return v end end end
methods.FindFirstChildWhichIsA=methods.FindFirstChildOfClass
function methods:GetAttribute(k) return self.Attributes[k] end
local vm={}
local function vec(x) return setmetatable({X=x,Y=0,Z=1},vm) end
vm.__sub=function(a,b) return vec(a.X-b.X) end
vm.__index=function(v,k) if k=="Magnitude" then return math.abs(v.X) end end
local Vector2={new=function(x,_) return vec(x) end}
local workspace=node("Workspace","Workspace")
workspace.CurrentCamera={CFrame={Position=vec(0)},WorldToScreenPoint=function(_,p) return p,p.X>=0 end}
local blocked={}
function workspace:Raycast(_,_,params) return blocked[params.FilterDescendantsInstances[2]] and {} or nil end
local Enum={RaycastFilterType={Exclude=1}}
local RaycastParams={new=function() return {} end}
local function player(name,id,x)
    local p=node("Player",name);p.UserId=id;p.Team="Red"
    local ch=node("Model",name,workspace);p.Character=ch
    node("Humanoid","Humanoid",ch).Health=100
    node("Part","Head",ch).Position=vec(x)
    node("Part","HumanoidRootPart",ch).Position=vec(x)
    local effects=node("Folder","BodyEffects",ch)
    node("BoolValue","K.O",effects).Value=false
    local info=node("Folder","Information",node("Folder","DataFolder",p))
    node("StringValue","Crew",info).Value=""
    return p
end
local lp=player("Local",1,0);lp.Team="Blue"
local a=player("Near",2,10)
local b=player("Far",3,20)
local players={lp,a,b}
local Players={GetPlayers=function() return players end}
function lp:IsFriendsWith(id) return id==2 end
local UserInputService={GetMouseLocation=function() return vec(0) end}
local byMouse=true
local function proximity() return byMouse end
local function teamcheck() return true end
local function fov() return 100 end
-- INSERT_TARGETING
assert(getTarget()==a,"normal nearest target")
set("KO Check",true);a.Character.Children.BodyEffects.Children["K.O"].Value=true
assert(getTarget()==b,"KO filter")
a.Character.Children.BodyEffects.Children["K.O"].Value=false
set("Wall Check",true);blocked[a.Character]=true
assert(getTarget()==b,"blocked nearest does not mask visible target")
blocked[a.Character]=nil
set("Gun Check",true);assert(getTarget()==nil,"empty hands blocked")
local tool=node("Tool","[Revolver]",lp.Character)
node("Part","Handle",tool)
node("IntValue","Ammo",tool).Value=6
assert(getTarget()==a,"gun recognized")
tool.Name="Knife";assert(getTarget()==nil,"melee blocked");tool.Name="[Revolver]"
set("Friend Check",true)
assert(getTarget()==nil and #jobs==2,"pending friendships block without yielding")
assert(getTarget()==nil and #jobs==2,"pending requests deduplicated")
for _,job in ipairs(jobs) do job() end
assert(getTarget()==b,"friend filtered after resolution")
set("Friend Check",false)
local function crew(p) return p.Children.DataFolder.Children.Information.Children.Crew end
crew(lp).Value="7";crew(a).Value="7";crew(b).Value="8"
set("Crew Check",true);assert(getTarget()==b,"same crew filtered")
crew(lp).Value="";assert(getTarget()==a,"empty crew does not match")
crew(lp).ClassName="IntValue";crew(lp).Value=7
assert(getTarget()==b,"numeric crew matches string crew")
set("Crew Check",false)
a.Team="Blue";assert(getTarget()==b,"team filter");a.Team="Red"
byMouse=false
a.Character.Children.HumanoidRootPart.Position=vec(30)
b.Character.Children.HumanoidRootPart.Position=vec(5)
-- The physical distance selector uses the selected body part.
a.Character.Children.Head.Position=vec(30);b.Character.Children.Head.Position=vec(5)
assert(getTarget()==b,"physical proximity mode")
a.Character.Children.Head.Position=vec(-10);b.Character.Children.Head.Position=vec(200)
assert(getTarget()==nil,"offscreen/outside FOV excluded")
for _,c in ipairs(cleanup) do c:Disconnect() end
print("PASS: full v2 menu, legacy check migration, KO, wall fallback, gun/melee, friends, crew, teams and FOV")
