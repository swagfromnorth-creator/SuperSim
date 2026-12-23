local rs=game:GetService("ReplicatedStorage")
local run=game:GetService("RunService")
local player=game:GetService("Players").LocalPlayer
local gui=Instance.new("ScreenGui")
gui.Name="TestingStats"
gui.ResetOnSpawn=false
local label=Instance.new("TextLabel")
label.AnchorPoint=Vector2.new(1,1)
label.Position=UDim2.new(1,-8,1,-8)
label.Size=UDim2.fromOffset(110,20)
label.BackgroundColor3=Color3.fromRGB(20,23,28)
label.BackgroundTransparency=0.25
label.Font=Enum.Font.Code
label.TextSize=13
label.TextColor3=Color3.fromRGB(220,235,245)
label.Parent=gui
local connection
local function sync()
 if connection then connection:Disconnect(); connection=nil end
 local enabled=rs:GetAttribute("LiveTesting")==true
 gui.Parent=if enabled then player:WaitForChild("PlayerGui") else nil
 if enabled then
  local elapsed,frames=0,0
  label.Text="TESTING"
  connection=run.RenderStepped:Connect(function(dt)
   elapsed+=dt
   frames+=1
   if elapsed>=1 then
    label.Text=string.format("TEST • %d FPS",math.round(frames/elapsed))
    elapsed,frames=0,0
   end
  end)
 end
end
rs:GetAttributeChangedSignal("LiveTesting"):Connect(sync)
sync()
