local now = 0
local os = {clock=function() return now end}
local function signal()
    local slots = {}
    return {Connect=function(_, callback)
        local slot = {callback=callback, active=true}
        table.insert(slots, slot)
        return {Disconnect=function() slot.active=false end}
    end, Fire=function(_, ...)
        for _, slot in ipairs(table.clone(slots)) do if slot.active then slot.callback(...) end end
    end}
end
local methods = {}
local function node(class, name, parent)
    local value = setmetatable({ClassName=class, Name=name, Parent=parent, Children={},
        ChildAdded=signal(), ChildRemoved=signal()}, {__index=methods})
    if parent then parent.Children[name]=value end
    return value
end
function methods:IsA(class) return self.ClassName==class or (class=="BasePart" and self.ClassName=="Part") end
function methods:FindFirstChild(name) return self.Children[name] end
function methods:FindFirstChildOfClass(class)
    for _, child in pairs(self.Children) do if child:IsA(class) then return child end end
end
methods.FindFirstChildWhichIsA = methods.FindFirstChildOfClass
function methods:GetAttribute(key) return (self.Attributes or {})[key] end
function methods:Activate() self.activations=(self.activations or 0)+1 end
function methods:Deactivate() self.deactivations=(self.deactivations or 0)+1 end
local V = {}
V.__index = function(v, key) if key=="Magnitude" then return math.abs(v.x) end end
V.__sub = function(a,b) return setmetatable({x=a.x-b.x}, V) end
local function vec(x) return setmetatable({x=x}, V) end
local workspace = node("Workspace", "Workspace")
local Players = node("Players", "Players")
function Players:GetPlayerFromCharacter(character)
    for _, player in pairs(self.Children) do if player.Character==character then return player end end
end
local lp = node("Player", "Local", Players)
lp.CharacterAdded = signal(); lp.Team="Blue"; lp.UserId=1
local friendshipCalls = 0
function lp:IsFriendsWith(id) friendshipCalls+=1; return id==3 end
local function character(player, name)
    local char=node("Model",name,workspace)
    local h=node("Humanoid","Humanoid",char); h.Health=100; h.Died=signal()
    local head=node("Part","Head",char);head.Position=vec(50)
    node("Part","UpperTorso",char).Position=vec(50)
    player.Character=char
    return char,head
end
local own=character(lp,"LocalCharacter")
local enemy=node("Player","Enemy",Players);enemy.Team="Red";enemy.UserId=2
local enemyChar,head=character(enemy,"EnemyCharacter")
local enemy2=node("Player","Enemy2",Players);enemy2.Team="Red";enemy2.UserId=4
local enemy2Char,head2=character(enemy2,"EnemyCharacter2")
local effects=node("Folder","BodyEffects",own)
local reload=node("BoolValue","Reload",effects);reload.Value=false
local tool=node("Tool","[Revolver]",own);tool.Enabled=true
local handle=node("Part","Handle",tool)
local ammo=node("IntValue","Ammo",tool);ammo.Value=6
local cooldown=node("NumberValue","ShootingCooldown",tool);cooldown.Value=0.3
local UserInputService={InputBegan=signal(),InputEnded=signal(),WindowFocusReleased=signal(),
    WindowFocused=signal(),TextBoxFocused=signal(),held={}}
local textFocus=nil
function UserInputService:GetFocusedTextBox() return textFocus end
function UserInputService:IsKeyDown(key) return self.held[key] == true end
local gui={MenuIsOpen=false}
local game={GetService=function(_,name) assert(name=="GuiService");return gui end}
local RunService={Heartbeat=signal(),RenderStepped=signal()}
local Drawing={new=function() error("Drawing unavailable in fixture") end}
local _G={}
local Values={
    ["Aim/TB/Triggerbot Enabled"]=true,["Aim/TB/Trigger Mode"]="Toggle",["Aim/TB/Delay (ms)"]=100,
    ["Aim/TB/Shot Interval (ms)"]=30,["Aim/TB/Magnetic FOV"]=false,["Aim/TB/Magnetic Radius"]=140,
}
local function set(key,value) Values["Aim/TB/"..key]=value end
local __DES_DEAD={false}
local cleanup={}
local function track(connection) table.insert(cleanup,connection) end
local function keyOf(name) return name end
local mouse2={Target=head,Hit={Position=head.Position}}
local sa=false
local targeting,target_char,target_part,target_pos=true,enemyChar,head,head.Position
local function enabled() return sa end
local function saMethod() return "ShootGun" end
local function isAlive(char) local h=char and char:FindFirstChildOfClass("Humanoid");return h and h.Health>0 end
local function kochk() return true end
local function isKOd(player) return player.ko==true end
local function teamcheck() return true end
local checkFriend,checkCrew=false,false
local function friendchk() return checkFriend end
local function crewchk() return checkCrew end
local function sameCrew(player) return player.sameCrew==true end
local marked={}
local STATUS={get=function(player) return marked[player] end,set=function(player,status) marked[player]=status end}
local blocked=false
local function shotContext(_,char,part) return {range=200,character=char,part=part} end
local function validatedTargetHit(context,aim) return not blocked and aim.x <= context.range and {} or nil end
local asyncJobs={}
local task={spawn=function(callback) table.insert(asyncJobs,callback) end}
local function flushAsync() local jobs=asyncJobs;asyncJobs={};for _,job in ipairs(jobs) do job() end end
local warnings={}
local function warn(...) table.insert(warnings,table.pack(...)) end

-- INSERT_TRIGGER_STATE
-- INSERT_TRIGGERBOT

local function tickAt(time) now=time;RunService.Heartbeat:Fire();assert(#warnings==0,"unexpected runtime error") end
local function shots() return tool.activations or 0 end
local function aim(part) mouse2.Target=part;mouse2.Hit={Position=part and part.Position} end
local function press(key) UserInputService.held[key]=true;UserInputService.InputBegan:Fire({KeyCode=key},false) end
local function release(key) UserInputService.held[key]=false;UserInputService.InputEnded:Fire({KeyCode=key}) end
assert(Values["Aim/TB/Target FOV Radius"]==140 and Values["Aim/TB/Magnetic Radius"]==nil,"migration")
tickAt(0);tickAt(0.099);assert(shots()==0,"reaction waits")
tickAt(0.101);assert(shots()==1,"single reaction delay")
tickAt(0.11);assert(tool.deactivations==1,"activation pulse released")
tickAt(0.3);assert(shots()==1,"respect weapon cooldown")
tickAt(0.402);assert(shots()==2,"repeat after cooldown")

aim(nil);tickAt(1);aim(head);tickAt(1.1);aim(head2);tickAt(1.15)
tickAt(1.201);assert(shots()==2,"new person restarts reaction")
tickAt(1.251);assert(shots()==3,"stable second person fires")
set("Trigger Mode","Hold");press("Z");aim(head);tickAt(2);release("Z");tickAt(2.2)
assert(shots()==3,"released hold cancels pending shot")
press("Z");tickAt(2.3);tickAt(2.401);assert(shots()==4,"held trigger fires")
UserInputService.WindowFocusReleased:Fire();tickAt(2.8);assert(shots()==4,"focus loss stops")
UserInputService.WindowFocused:Fire();tickAt(3);assert(shots()==4,"focus return needs new hold press")
release("Z");press("Z");tickAt(3.1)
textFocus={};UserInputService.TextBoxFocused:Fire(textFocus);tickAt(3.3);assert(shots()==4,"typing cancels")
textFocus=nil;release("Z");set("Trigger Mode","Toggle")

tickAt(4);set("Triggerbot Enabled",false);tickAt(4.2);assert(shots()==4,"disable cancels")
set("Triggerbot Enabled",true);tickAt(4.3);reload.Value=true;tickAt(4.5)
assert(shots()==4,"reload cancels")
reload.Value=false;ammo.Value=0;tickAt(5);assert(shots()==4,"empty ammo blocks")
ammo.Value=6;tickAt(5.1);blocked=true;tickAt(5.3);assert(shots()==4,"wall cancels")
blocked=false;set("Max Distance",20);tickAt(5.5);assert(shots()==4,"range blocks")
set("Max Distance",500);tickAt(5.6);ammo.Value=5;tickAt(5.7)
tickAt(5.8);assert(shots()==4,"manual shot cooldown observed")
tickAt(6.01);assert(shots()==5,"manual cooldown expires")

set("Single Shot per Target",true);aim(nil);tickAt(7);aim(head);tickAt(7.1);tickAt(7.201)
assert(shots()==6,"one-shot first")
tickAt(8);assert(shots()==6,"one-shot no repeat")
aim(nil);tickAt(8.1);aim(head);tickAt(8.2);tickAt(8.301);assert(shots()==7,"one-shot rearm after leaving")
set("Single Shot per Target",false)
enemy.Team="Blue";tickAt(9);tickAt(9.2);assert(shots()==7,"team check")
enemy.Team="Red";enemy.ko=true;tickAt(9.3);assert(shots()==7,"KO check")
enemy.ko=false;local ff=node("ForceField","Shield",enemyChar);tickAt(9.4);assert(shots()==7,"forcefield")
enemyChar.Children.Shield=nil;ff.Parent=nil
set("Priority Only",true);tickAt(9.5);assert(shots()==7,"priority check")
set("Priority Only",false);checkCrew=true;enemy.sameCrew=true;tickAt(9.6);assert(shots()==7,"crew check")
checkCrew=false;checkFriend=true;enemy.UserId=3;tickAt(10);assert(#asyncJobs==1 and shots()==7,"friend lookup does not yield/fire")
tickAt(10.1);assert(#asyncJobs==1,"deduplicate pending friend lookup")
flushAsync();tickAt(10.2);assert(shots()==7 and friendshipCalls==1,"friend blocked and cached")
checkFriend=false
set("Hit Region","Head");aim(enemyChar.Children.UpperTorso);tickAt(11);assert(shots()==7,"head region")
set("Hit Region","Any");set("Allowed Weapon","Tactical");aim(head);tickAt(11.1);assert(shots()==7,"weapon filter")
set("Allowed Weapon","Any")

local accessory=node("Model","NestedAccessory",enemyChar)
local accessoryPart=node("Part","Handle",accessory);accessoryPart.Position=vec(50)
aim(accessoryPart);tickAt(12);tickAt(12.101);assert(shots()==8,"nested accessory resolves character")
sa=true;target_char=enemy2Char;target_part=head2;target_pos=head2.Position
tickAt(13);assert(shots()==8,"cursor and silent disagreement blocks")
set("Use Silent Aim Target",true);tickAt(13.1);tickAt(13.201);assert(shots()==9,"explicit silent target mode")
set("Use Silent Aim Target",false);sa=false

aim(head);tickAt(14);tool.Parent=nil;own.Children[tool.Name]=nil;own.ChildRemoved:Fire(tool)
tickAt(14.2);assert(shots()==9,"unequip cancels")
tool.Parent=own;own.Children[tool.Name]=tool;own.ChildAdded:Fire(tool)
tickAt(14.3);tickAt(14.401);assert(shots()==10,"reequip restarts reaction")
set("Kill Tracking",true)
own.Children.Humanoid.Died:Fire();assert(next(marked)==nil,"no nearest-player killer guessing")
local tag=node("ObjectValue","creator",own.Children.Humanoid);tag.Value=enemy2
own.Children.Humanoid.Died:Fire();assert(marked[enemy2]=="enemy","confirmed creator tag")
aim(nil);tickAt(15);aim(head);tickAt(15.1)
for _,connection in ipairs(cleanup) do connection:Disconnect() end
tickAt(15.3);assert(shots()==10,"unload cancels reaction")
flushAsync();assert(#warnings==0)

-- Direct state checks cover cooldown continuity across tool switches and policies.
local state=newTriggerState();local a={player={},character={},tool={}};local b={player=a.player,character=a.character,tool={}}
assert(state:ready(0,a,"Toggle",0,false));state:consume(0,a.tool,1)
assert(state:ready(0.1,b,"Toggle",0,false));state:consume(0.1,b.tool,1)
assert(not state:ready(0.2,a,"Toggle",0,false),"switching tools cannot erase cooldown")
assert(not state:ready(1.1,a,"Hold",0.1,false),"mode switch restarts delay")
assert(state:ready(1.21,a,"Hold",0.1,false));state:stop()
assert(not state:ready(99,a,"Hold",0,false),"stopped controller never fires")
print("PASS: reaction, cancellation, cooldown/ammo/reload, focus/typing, one-shot, filters, nested targets, silent agreement, killer tags, cleanup")
