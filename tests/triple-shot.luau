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
 node("Part","Handle",x)
 node("IntValue","Ammo",x).Value=ammoCount
 node("NumberValue","Range",x).Value=70
 node("NumberValue","ShootingCooldown",x).Value=cooldown
 function x:Activate() fired[#fired+1]=self.Name;if consume then self.Children.Ammo.Value-=1 end end
 function x:Deactivate() self.deactivated=(self.deactivated or 0)+1 end
 return x
end
local rev=gun("[Revolver]",6,0.11)
local db=gun("[Double-Barrel SG]",2,0.11)
local tact=gun("[TacticalShotgun]",6,0.45)
humanoid:EquipTool(rev)
local Values={["Aim/TR/Triple Shot Enabled"]=true,["Aim/TR/Triple Shot Key"]="V"}
local UserInputService={InputBegan=signal(),WindowFocusReleased=signal(),WindowFocused=signal(),TextBoxFocused=signal()}
function UserInputService:GetFocusedTextBox() return nil end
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
press()
for _,t in ipairs({0,0.02,0.05,0.08,0.10,0.15,0.18,0.21,0.25,0.28,0.31,0.35}) do tick(t) end
assert(#fired==3 and fired[1]==rev.Name and fired[2]==db.Name and fired[3]==tact.Name,"three native shots in order")
assert(rev.Children.Ammo.Value==5 and db.Children.Ammo.Value==1 and tact.Children.Ammo.Value==5,"real ammo use")
assert(character.Children[rev.Name]==rev,"restore original tool")
assert(rev.deactivated==1 and db.deactivated==1 and tact.deactivated==1,"release each pulse")
press();tick(0.4);tick(0.45);assert(#fired==3,"weapon cooldown blocks immediate repeat")
UserInputService.WindowFocusReleased:Fire();tick(0.5);assert(#fired==3,"focus cancels")
UserInputService.WindowFocused:Fire()
consume=false
now=1
press();for _,t in ipairs({1,1.05,1.08,1.11,1.2,1.4,1.5}) do tick(t) end
assert(#fired==4,"no ammo decrease stops before next gun: "..#fired.." phase="..tostring(triplePhase))
assert(character.Children[rev.Name]==rev,"restore after failed shot")
consume=true
db.Children.Ammo.Value=0
press();tick(2);assert(#fired==4,"missing ammo blocks whole sequence")
db.Children.Ammo.Value=2
for _,connection in ipairs(cleanup) do connection:Disconnect() end
press();tick(3);assert(#fired==4,"unload stops sequence")
print("PASS: triple native shots, ammo confirmation, cooldown, focus, restore and unload")
