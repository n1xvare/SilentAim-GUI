local now = 1
local os = {clock=function() return now end}
local function signal()
    local slots={}
    return {Connect=function(_,f) local s={f=f,on=true};table.insert(slots,s);return {Disconnect=function() s.on=false end} end,
        Fire=function(_,...) for _,s in ipairs(table.clone(slots)) do if s.on then s.f(...) end end end}
end
local methods={}
local function node(class,name,parent)
    local n=setmetatable({ClassName=class,Name=name,Parent=parent,Children={},Enabled=true,Transparency=0,CanCollide=true},{__index=methods})
    if parent then parent.Children[name]=n end
    return n
end
function methods:IsA(c) return self.ClassName==c or c=="BasePart" and self.ClassName=="Part" end
function methods:FindFirstChild(n) return self.Children[n] end
function methods:FindFirstChildOfClass(c) for _,v in pairs(self.Children) do if v:IsA(c) then return v end end end
function methods:GetAttribute(k) return (self.Attributes or {})[k] end
function methods:IsDescendantOf(p) local n=self.Parent;while n do if n==p then return true end;n=n.Parent end;return false end
function methods:Activate() self.activations=(self.activations or 0)+1 end
function methods:Deactivate() self.deactivations=(self.deactivations or 0)+1 end
local vm={}
local function vec(x) return setmetatable({x=x,_type="Vector3"},vm) end
vm.__index=function(v,k) if k=="Magnitude" then return math.abs(v.x) elseif k=="Unit" then return vec(v.x>=0 and 1 or -1) end end
vm.__sub=function(a,b) return vec(a.x-b.x) end
vm.__mul=function(a,b) return vec(a.x*b) end
local nativeTypeof=typeof
local function typeof(v) return type(v)=="table" and v._type or nativeTypeof(v) end
local workspace=node("Workspace","Workspace")
local own=node("Model","Local",workspace)
local hum=node("Humanoid","Humanoid",own);hum.Health=100
local lp={Character=own}
local enemy=node("Model","Enemy",workspace)
local enemyHum=node("Humanoid","Humanoid",enemy);enemyHum.Health=100
local head=node("Part","Head",enemy);head.Position=vec(50)
local player={Character=enemy}
local c={model=enemy,hum=enemyHum,plr=player,head=head}
local function weapon(name)
    local t=node("Tool",name,own)
    local h=node("Part","Handle",t)
    local m=node("Attachment","Muzzle",h);m.WorldPosition=vec(0)
    node("NumberValue","Range",t).Value=70
    node("IntValue","Ammo",t).Value=6
    node("NumberValue","ShootingCooldown",t).Value=0.3
    return t
end
local tool=weapon("Gun");local equipped=tool
local UIS={WindowFocusReleased=signal(),WindowFocused=signal(),TextBoxFocused=signal(),InputEnded=signal()}
local typing=false
function UIS:GetFocusedTextBox() return typing and {} or nil end
function UIS:IsMouseButtonPressed() return true end
local gui={MenuIsOpen=false}
local game={GetService=function() return gui end}
local Enum={RaycastFilterType={Exclude="Exclude"},UserInputType={MouseButton2=2}}
local RaycastParams={new=function() return {} end}
local RunService={RenderStepped=signal()}
local cleanups={}
local function track(cn) table.insert(cleanups,cn) end
local wall=node("Part","Wall",workspace)
local helper=node("Part","Helper",workspace);helper.CanCollide=false;helper.Transparency=1
local blocker=nil
local cursor=head
function workspace:Raycast(origin,direction,params)
    if direction.Magnitude==15000 then return cursor and {Instance=cursor} or nil end
    assert(origin.x==0,"muzzle origin")
    if blocker and not table.find(params.FilterDescendantsInstances,blocker) then return {Instance=blocker} end
    return nil
end
local F={gun=function() return equipped end,downed=function() return false end,suspended=function() return false end}
local active=true
function F.active() return active end
function F.bound() return true end
function F.mods() return 1,"Normal" end
local reload=false
local function reloading() return reload end
local allowed=true
local function staticOk() return allowed end
local function junk() return {} end
local function cursorPos() return vec(0) end
local function V2(x,_) return vec(x) end
local cam={WorldToViewportPoint=function(_,pos) return {X=pos.x,Y=0,Z=1},true end,
    ViewportPointToRay=function() return {Origin=vec(0),Direction=vec(1)} end}
local function commonGate() return true end
local silentSettings={["Enable Silent Aim"]=true,["Silent FOV"]=160,["Maximum Distance"]=0,["Hit Chance"]=100}
local sil={get=function(_,k) return silentSettings[k] end}
local cur={c=c,part=head,tool=tool}
local rollAt,rollOk=0,true
local originals=0
local function orig(...) originals+=1;return "original",... end
local jobs={}
local task={spawn=function(f) table.insert(jobs,f) end}
function lp:IsFriendsWith(_) return false end
-- INSERT_FRIENDS
assert(isFriend(player) and #jobs==1,"pending lookup blocks without yielding")
assert(isFriend(player) and #jobs==1,"pending lookup deduplicated")
jobs[1]();assert(not isFriend(player),"friend result cached")
-- INSERT_HELPERS
-- INSERT_WRAPPER
local dir,distance=wrapper(vec(0),70)
assert(typeof(dir)=="Vector3" and distance==50,"valid silent shot")
assert(wrapper(vec(0),40)=="original","requested range limits shot")
assert(wrapper(vec(0),0)=="original","zero requested range")
assert(wrapper(vec(0),-1)=="original","negative requested range")
assert(wrapper(vec(0),70)~="original","range recovers")
head.Position=vec(71);assert(wrapper(vec(0),1000)=="original","weapon range remains authoritative")
head.Position=vec(70);assert(wrapper(vec(0),70)~="original","exact range boundary")
head.Position=vec(50)
blocker=wall;assert(wrapper(vec(0),70)=="original","solid wall")
blocker=helper;assert(wrapper(vec(0),70)~="original","transparent noncolliding helper")
helper.CanCollide=true;assert(wrapper(vec(0),70)=="original","transparent solid wall")
helper.CanCollide=false;blocker=nil
silentSettings["Maximum Distance"]=30;assert(wrapper(vec(0),70)=="original","configured limit")
silentSettings["Maximum Distance"]=0
silentSettings["Enable Silent Aim"]=false
local a,b,d,e=wrapper(vec(0),70,"extra")
assert(a=="original" and b.x==0 and d==70 and e=="extra","delegate all arguments and returns")
silentSettings["Enable Silent Aim"]=true
allowed=false;assert(wrapper(vec(0),70)=="original","changed player filters")
allowed=true
local tool2=weapon("Second")
equipped=tool2;assert(wrapper(vec(0),70)=="original","cached target belongs to old weapon")
equipped=tool
UIS.WindowFocusReleased:Fire();assert(wrapper(vec(0),70)=="original","window focus")
UIS.WindowFocused:Fire()
player.Character=nil;assert(wrapper(vec(0),70)=="original","stale character")
player.Character=enemy
local settings={["Enable Triggerbot"]=true,["Activation Key"]="Z",["Key Mode"]="Hold",["Must See Target"]=true,
    ["Reaction Speed"]=0,["Forcefield Check"]=true}
local trig={get=function(_,k) return settings[k] end}
local aim={}
local speedAt,mouseSpeed=0,0
local candByModel={[enemy]=c}
local function rebuild() end
local function sameTeam() return false end
local warnings={}
local function warn(e) table.insert(warnings,e) end
-- INSERT_BOOM_TRIGGER
local function tick(t) now=t;RunService.RenderStepped:Fire();assert(#warnings==0,table.concat(warnings,";")) end
local function shots() return tool.activations or 0 end
tick(2);tick(2.05);assert(shots()==0,"reaction waits")
tick(2.061);assert(shots()==1,"valid trigger")
tick(2.07);assert(tool.deactivations==1,"pulse releases")
tick(2.2);assert(shots()==1,"weapon cooldown")
active=false;UIS.InputEnded:Fire();tick(2.4);assert(shots()==1,"hold release")
active=true;tick(2.5);tick(2.561);assert(shots()==2,"new acquisition")
cursor=nil;tick(2.6);tick(3);assert(shots()==2,"target loss never fires a stale shot")
cursor=head;tick(3.1);blocker=wall;tick(3.2);assert(shots()==2,"wall cancels")
blocker=nil;tick(3.3);reload=true;tick(3.4);assert(shots()==2,"reload cancels")
reload=false;tool.Children.Ammo.Value=0;tick(3.5);assert(shots()==2,"ammo blocks")
tool.Children.Ammo.Value=6;tick(3.6)
tool.Children.Ammo.Value=5;tick(3.65);tick(3.8);assert(shots()==2,"manual ammo decrease sets cooldown")
tick(3.951);assert(shots()==3,"manual cooldown expires")
settings["Enable Triggerbot"]=false;tick(4);settings["Enable Triggerbot"]=true;tick(4.01)
tick(4.05);assert(shots()==3,"disable resets reaction")
tick(4.071);assert(shots()==3,"per-weapon cooldown survives reset")
tick(4.3);assert(shots()==4,"resume after cooldown")
typing=true;UIS.TextBoxFocused:Fire();tick(5);assert(shots()==4,"typing blocks")
typing=false;tick(5.1);UIS.WindowFocusReleased:Fire();tick(5.2);assert(shots()==4,"focus cancels")
UIS.WindowFocused:Fire();tick(5.3);tick(5.361);assert(shots()==5,"focus re-acquisition")
settings["Must See Target"]=false;cursor=nil
tick(6);tick(6.061);assert(shots()==6,"explicit silent-target mode")
F.silentCandidate=nil;tick(6.5);assert(shots()==6,"no blind nearest-target shot")
cursor=head;tick(7);equipped=tool2;tick(7.05);tick(7.09);assert(not tool2.activations,"tool swap restarts reaction")
tick(7.111);assert(tool2.activations==1,"new weapon fires after delay")
equipped=tool;tick(8)
for _,cn in ipairs(cleanups) do cn:Disconnect() end
tick(8.5);assert(shots()==6,"unload cancels")
print("Boom: silent range/walls/fallback/state and trigger timing/cancellation/cooldown tests passed")
