-- Client-only cloud bank showcase. Existing sky clouds remain unchanged.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local Bank = {}
local started = false
local rng = Random.new(1728)
local center = Vector3.new(0, 285, 0)
local puffs = {}
local wake = {}
local folder
local template
local last, lastMark, lastBurst = nil, nil, 0
local clock = 0
local lastRibbon = 0
local cool = Color3.fromRGB(177, 196, 222)
local warm = Color3.fromRGB(250, 248, 238)
local function puff(pos, size, shade)
 local part = template:Clone()
 part.Name = "Billow"
 part.Anchored = true
 part.CanCollide = false
 part.CanTouch = false
 part.CanQuery = false
 part.Size = size
 local turn = CFrame.Angles(rng:NextNumber(-0.18,0.18),rng:NextNumber(0,6.28),rng:NextNumber(-0.16,0.16))
 part.CFrame = CFrame.new(pos) * turn
 part.Color = cool:Lerp(warm, math.clamp(shade,0,1))
 part.Transparency = 0
 part.Parent = folder
 -- Soft vapor around selected billows breaks up the hard mesh silhouette.
 if #puffs%4==0 then
  local mist=Instance.new("ParticleEmitter")
  mist.Name="BillowMist"
  mist.Texture="rbxassetid://12565968570"
  mist.Rate=1.2
  mist.Lifetime=NumberRange.new(7,11)
  mist.Speed=NumberRange.new(0.15,0.5)
  mist.SpreadAngle=Vector2.new(180,180)
  mist.Shape=Enum.ParticleEmitterShape.Sphere
  mist.ShapeStyle=Enum.ParticleEmitterShapeStyle.Surface
  mist.Size=NumberSequence.new(size.Y*0.65,size.Y*1.1)
  mist.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.2,0.72),NumberSequenceKeypoint.new(0.75,0.78),NumberSequenceKeypoint.new(1,1)})
  mist.Color=ColorSequence.new(part.Color)
  mist.Rotation=NumberRange.new(0,360)
  mist.RotSpeed=NumberRange.new(-4,4)
  mist.LightInfluence=0.4
  mist.Parent=part
 end
 table.insert(puffs,{part=part, pos=pos, size=size, turn=turn, offset=Vector3.zero, cut=0})
end
local function vapor(pos, dir, strength)
 local a = Instance.new("Attachment")
 a.Parent = workspace.Terrain
 a.WorldCFrame = CFrame.lookAlong(pos,dir,if math.abs(dir.Y)>0.95 then Vector3.xAxis else Vector3.yAxis)
 local e = Instance.new("ParticleEmitter")
 e.Enabled = false
 e.Texture = "rbxassetid://12565968570"
 e.EmissionDirection = Enum.NormalId.Front
 e.SpreadAngle = Vector2.new(75,75)
 e.Speed = NumberRange.new(5+strength*6,12+strength*20)
 e.Drag = 3
 e.Lifetime = NumberRange.new(0.65,1.6)
 e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0,2+strength*2),NumberSequenceKeypoint.new(0.5,6+strength*4),NumberSequenceKeypoint.new(1,9+strength*5)})
 e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0.48),NumberSequenceKeypoint.new(0.35,0.64),NumberSequenceKeypoint.new(1,1)})
 e.Rotation = NumberRange.new(0,360)
 e.RotSpeed = NumberRange.new(-40,40)
 e.Color = ColorSequence.new(warm,cool)
 e.LightInfluence = 0.35
 e.Parent = a
 e:Emit(math.floor(4+strength*14))
 Debris:AddItem(a,1.8)
end
local function ring(pos, dir, radius)
 local frame = CFrame.lookAlong(pos,dir,if math.abs(dir.Y)>0.95 then Vector3.xAxis else Vector3.yAxis)
 local holder = Instance.new("Part")
 holder.Name = "Condensation"
 holder.Anchored=true; holder.CanCollide=false; holder.CanQuery=false; holder.CanTouch=false
 holder.Transparency=1; holder.CFrame=frame; holder.Parent=folder
 local points = {}
 for i=1,17 do
  local a = Instance.new("Attachment")
  local angle=(i-1)/16*math.pi*2
  a.Position=Vector3.new(math.cos(angle)*radius,math.sin(angle)*radius,0)
  a.Parent=holder
  points[i]=a
 end
 for i=1,16 do
  local beam=Instance.new("Beam")
  beam.Attachment0=points[i]; beam.Attachment1=points[i+1]
  beam.FaceCamera=true; beam.Width0=0.75; beam.Width1=0.75
  beam.Color=ColorSequence.new(warm); beam.Transparency=NumberSequence.new(0.48)
  beam.Parent=holder
  Tween:Create(beam,TweenInfo.new(0.8),{Width0=0.02,Width1=0.02}):Play()
 end
 local grow=Instance.new("NumberValue")
 grow.Value=1;grow.Parent=holder
 local initial={}
 for i,a in points do initial[i]=a.Position end
 grow.Changed:Connect(function(v)
  for i,a in points do a.Position=initial[i]*v end
 end)
 Tween:Create(grow,TweenInfo.new(0.8,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Value=2.8}):Play()
 Debris:AddItem(holder,0.9)
end
local function ribbon(a,b,power)
 if (b-a).Magnitude<0.5 then return end
 local holder=Instance.new("Part")
 holder.Name="VaporRibbon"
 holder.Anchored=true;holder.CanCollide=false;holder.CanQuery=false;holder.CanTouch=false
 holder.Transparency=1;holder.CFrame=CFrame.new(a);holder.Parent=folder
 local p0=Instance.new("Attachment");p0.Parent=holder
 local p1=Instance.new("Attachment");p1.Position=b-a;p1.Parent=holder
 local beam=Instance.new("Beam")
 beam.Attachment0=p0;beam.Attachment1=p1
 beam.FaceCamera=true;beam.Segments=8
 beam.Width0=1.5+power*2;beam.Width1=0.3
 beam.Color=ColorSequence.new(warm)
 beam.Transparency=NumberSequence.new(0.65)
 beam.Parent=holder
 Tween:Create(beam,TweenInfo.new(1.5,Enum.EasingStyle.Sine),{Width0=0.1,Width1=0.01}):Play()
 Debris:AddItem(holder,1.6)
end
local function segmentDistance(p,a,b)
 local d=b-a
 local t=if d:Dot(d)>0.001 then math.clamp((p-a):Dot(d)/d:Dot(d),0,1) else 0
 local nearest=a+d*t
 return (p-nearest).Magnitude,nearest
end
local function update(dt)
 clock+=dt
 if clock<0.05 then return end
 local step=clock;clock=0
 local player=Players.LocalPlayer
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local here=if root and root:IsA("BasePart") then root.Position else nil
 local flying=char and char:GetAttribute("Flying")==true
 local speed=if root and root:IsA("BasePart") then root.AssemblyLinearVelocity.Magnitude else 0
 local strength=math.clamp((speed-8)/105,0,1)
 local inside=false
 if here and flying and (here-center).Magnitude<350 then
  for _,p in puffs do
   local q=p.turn:VectorToObjectSpace(here-p.pos)
   local n=Vector3.new(q.X/(p.size.X*0.55),q.Y/(p.size.Y*0.55),q.Z/(p.size.Z*0.55))
   if n.Magnitude<1 then inside=true;break end
  end
 end
 local near=inside
 if near and here then
  local prev=last or here
  local delta=here-prev
  if delta.Magnitude>60 then prev=here;delta=Vector3.zero;lastMark=nil end
  if delta.Magnitude>0.1 then
   local dir=delta.Unit
   if not lastMark or (here-lastMark).Magnitude>4 then
    table.insert(wake,{a=lastMark or prev,b=here,at=os.clock(),power=strength,dir=dir})
    lastMark=here
    if strength>0.15 then vapor(here-dir*3,-dir,strength) end
    if strength>0.55 and os.clock()-lastRibbon>0.16 then
     ribbon(prev,here,strength)
     lastRibbon=os.clock()
    end
   end
   if strength>0.72 and os.clock()-lastBurst>1.5 then
    ring(here,dir,6+strength*5)
    lastBurst=os.clock()
   end
  end
 else
  lastMark=nil
 end
 last=here
 local now=os.clock()
 for i=#wake,1,-1 do
  if now-wake[i].at>8+wake[i].power*17 then table.remove(wake,i) end
 end
 local cam=workspace.CurrentCamera
 for _,p in puffs do
  local push=Vector3.zero
  local cut=0
  for _,w in wake do
   local dist,point=segmentDistance(p.pos,w.a,w.b)
   local radius=5+w.power*20+math.min(p.size.Y,30)*0.38
   if dist<radius then
    local age=now-w.at
    local life=8+w.power*17
    local amount=(1-dist/radius)*(1-math.clamp(age/life,0,1))^1.5
    local side=p.pos-point
    if side.Magnitude<0.1 then side=w.dir:Cross(Vector3.yAxis) end
    if side.Magnitude<0.1 then side=Vector3.xAxis end
    push+=side.Unit*amount*(7+w.power*23)
    cut=math.max(cut,amount)
   end
  end
  if push.Magnitude>35 then push=push.Unit*35 end
  local blend=1-math.exp(-step*3)
  p.offset=p.offset:Lerp(push,blend)
  p.cut+=(cut-p.cut)*blend
  local drift=Vector3.new(math.sin(now*0.12+p.pos.Z)*0.3,0,0)
  local pos=p.pos+p.offset+drift
  p.part.CFrame=CFrame.new(pos)*p.turn
  p.part.Size=p.size*(1-p.cut*0.45)
  local cameraGap=if cam then (cam.CFrame.Position-pos).Magnitude else 100
  local fade=1-math.clamp((cameraGap-p.size.Magnitude*0.23)/12,0,1)
  p.part.Transparency=math.max(p.cut*0.7,fade*0.94)
 end
end
function Bank.start()
 if started then return end
 started=true
 template=RS:WaitForChild("Lump")
 folder=Instance.new("Folder");folder.Name="CloudBankShowcase";folder.Parent=workspace
 -- Broad, overlapping tiers with rounded secondary billows.
 for layer=1,3 do
  local count=if layer==1 then 15 elseif layer==2 then 13 else 9
  for i=1,count do
   local x=(i/(count+1)*2-1)*165
   local height=1-math.abs(x/190)^1.5
   local pos=center+Vector3.new(x, (layer-2)*15*height+rng:NextNumber(-4,4),rng:NextNumber(-27,27))
   local r=rng:NextNumber(18,29)*height+7
   puff(pos,Vector3.new(r*2.1,r*1.45,r*1.9),0.36+layer*0.19)
   for j=1,3 do
    local angle=rng:NextNumber(0,6.28)
    local sub=pos+Vector3.new(math.cos(angle)*r*0.75,rng:NextNumber(-0.45,0.7)*r,math.sin(angle)*r*0.75)
    local k=rng:NextNumber(0.32,0.56)*r
    puff(sub,Vector3.new(k*2,k*1.7,k*2),0.37+layer*0.18+rng:NextNumber(-0.08,0.08))
   end
  end
 end
 Run.Heartbeat:Connect(update)
end
return Bank