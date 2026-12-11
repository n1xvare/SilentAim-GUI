local now=0
local os={clock=function() return now end}
local function signal()
 local list={}
 return {Connect=function(_,callback) local slot={callback=callback,active=true};list[#list+1]=slot;return {Disconnect=function() slot.active=false end} end,
 Fire=function(_,...) for _,slot in ipairs(table.clone(list)) do if slot.active then slot.callback(...) end end end}
end
local methods={}
local function node(class,name,parent)
 local x=setmetatable({ClassName=class,Name=name,Parent=parent,Children={},Enabled=true},{__index=methods})
 if parent then parent.Children[name]=x end
 return x
end
function methods:IsA(class) return self.ClassName==class or class=="BasePart" and self.ClassName=="Part" end
function methods:FindFirstChild(name) return self.Children[name] end
function methods:FindFirstChildOfClass(class) for _,x in pairs(self.Children) do if x:IsA(class) then return x end end end
methods.FindFirstChildWhichIsA=methods.FindFirstChildOfClass
local backpack=node("Backpack","Backpack")
local character=node("Model","Character")
local humanoid=node("Humanoid","Humanoid",character);humanoid.Health=100
local lp={Character=character,Backpack=backpack}
function humanoid:EquipTool(tool)
 for _,x in pairs(table.clone(character.Children)) do if x:IsA("Tool") then character.Children[x.Name]=nil;backpack.Children[x.Name]=x;x.Parent=backpack end end
 backpack.Children[tool.Name]=nil;character.Children[tool.Name]=tool;tool.Parent=character
end
function humanoid:UnequipTools()
 for _,x in pairs(table.clone(character.Children)) do if x:IsA("Tool") then character.Children[x.Name]=nil;backpack.Children[x.Name]=x;x.Parent=backpack end end
end
local fired={}
local consume=true
local function gun(name,ammoCount,cooldown)
 local x=node("Tool",name,backpack)
 x.Activated=signal()
 node("Part","Handle",x)
 node("IntValue","Ammo",x).Value=ammoCount
 node("NumberValue","Range",x).Value=70
 node("NumberValue","ShootingCooldown",x).Value=cooldown
 function x:Activate()
  self.Activated:Fire();fired[#fired+1]=self.Name
  if consume and now >= (self.readyAt or 0) then
   self.Children.Ammo.Value-=1
   self.readyAt=now+cooldown
  end
 end
 function x:Deactivate() self.deactivated=(self.deactivated or 0)+1 end
 return x
end
local rev=gun("[Revolver]",6,0.11)
local db=gun("[Double-Barrel SG]",2,0.11)
local tact=gun("[TacticalShotgun]",6,0.45)
humanoid:EquipTool(rev)
local Values={["Aim/TR/Triple Shot Enabled"]=true,["Aim/TR/Triple Shot Key"]="V",["Aim/TR/Triple Shot Mode"]="Always"}
local UserInputService={InputBegan=signal(),WindowFocusReleased=signal(),WindowFocused=signal(),TextBoxFocused=signal()}
function UserInputService:GetFocusedTextBox() return nil end
function UserInputService:IsKeyDown() return false end
local gui={MenuIsOpen=false}
local game={GetService=function(_,name) assert(name=="GuiService");return gui end}
local RunService={Heartbeat=signal()}
local __DES_DEAD={false}
local cleanup={}
local function track(c) cleanup[#cleanup+1]=c end
local function keyOf(k) return k end
-- INSERT_TRIPLE
local function tick(t) now=t;RunService.Heartbeat:Fire() end
local function press() UserInputService.InputBegan:Fire({KeyCode="V"},false) end
local function manual(tool,t) now=t;humanoid:EquipTool(tool);tool:Activate() end
tick(0);press();tick(0.01)
assert(#fired==0,"Always arms but does not auto-fire")
manual(rev,0.02)
for _,t in ipairs({0.03,0.05,0.07,0.09,0.11,0.13,0.15,0.17}) do tick(t) end
assert(#fired==3 and fired[1]==rev.Name and fired[2]==db.Name and fired[3]==tact.Name,"three native shots in order")
assert(rev.Children.Ammo.Value==5 and db.Children.Ammo.Value==1 and tact.Children.Ammo.Value==5,"real ammo use")
assert(character.Children[rev.Name]==rev,"restore original tool")
assert(db.deactivated==1 and tact.deactivated==1,"release extra pulses")
manual(tact,0.7)
for _,t in ipairs({0.71,0.73,0.75,0.77,0.79,0.81}) do tick(t) end
assert(#fired==6 and fired[4]==tact.Name and fired[5]==rev.Name and fired[6]==db.Name,"any gun triggers the other two")
assert(character.Children[tact.Name]==tact,"restore newly chosen gun")
manual(rev,1)
UserInputService.WindowFocusReleased:Fire();tick(1.02);assert(#fired==7,"focus cancels pending extras")
UserInputService.WindowFocused:Fire()
consume=false
manual(rev,1.5)
for _,t in ipairs({1.51,1.6,1.85}) do tick(t) end
assert(#fired==8,"no initial ammo decrease must not launch extras")
consume=true
db.Children.Ammo.Value=0
manual(rev,2);tick(2.02);assert(#fired==9,"missing gun ammo blocks extras")
db.Children.Ammo.Value=2
rev.Children.Ammo.Value=1
manual(rev,2.5)
for _,t in ipairs({2.52,2.54,2.56,2.58,2.60,2.62,2.64,2.66}) do tick(t) end
assert(#fired==12 and rev.Children.Ammo.Value==0,"last manual bullet still launches two extras")
rev.Children.Ammo.Value=3
db.Children.Ammo.Value=2
manual(tact,3.2)
for _,t in ipairs({3.22,3.24,3.26,3.28,3.30,3.32}) do tick(t) end
assert(#fired==15 and character.Children[tact.Name]==tact,"tactical manual shot completes burst")
manual(rev,3.4)
for _,t in ipairs({3.42,3.44,3.46,3.48,3.52,3.60}) do tick(t) end
assert(#fired==17 and tact.Children.Ammo.Value==2,"tactical waits for manual shot cooldown")
for _,t in ipairs({3.66,3.68}) do tick(t) end
assert(#fired==18 and tact.Children.Ammo.Value==1,"tactical fires after manual cooldown")
for _,connection in ipairs(cleanup) do connection:Disconnect() end
rev.Children.Ammo.Value=1
manual(rev,4);tick(4.02);assert(#fired==19,"unload stops extras")
print("PASS: manual trigger, tactical cooldown/equip settle, ammo, focus and unload")
