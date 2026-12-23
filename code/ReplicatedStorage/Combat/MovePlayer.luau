--!strict
-- Client only. Shows a fight move on any character: animation and sound.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MoveTracks = require(script.Parent:WaitForChild("MoveTracks"))
local Moves = require(script.Parent:WaitForChild("Moves"))
local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("Effects"))
local Sounds = require(game:GetService("ReplicatedStorage"):WaitForChild("Sounds")) -- every recording and how loud it is

local SOUND_FOR = { RightPunch = "Swing", LeftPunch = "Swing", HitFront = "Smack", HitBack = "Smack", Knockdown = "Smack", Smack = "Smack",
	Dive = "Swing", Tackled = "Smack", TackledBack = "Smack",
	PinPunchRight = "Swing", PinPunchLeft = "Swing", PinnedHitRight = "Smack", PinnedHitLeft = "Smack",
	PinnedPunchRight = "Swing", PinnedPunchLeft = "Swing", PinRockedRight = "Smack", PinRockedLeft = "Smack",
	PinnedEscape = "Swing" }
-- Every stun from Combat.Moves.
local ALL_STUNS: { string } = {}
for _, list in Moves.stuns do
	for _, name in list do
		SOUND_FOR[name] = "Smack"
		table.insert(ALL_STUNS, name)
	end
end

-- Every strike whooshes unless it says otherwise above.
for name, move in Moves.all do
	if move.kind == "strike" and not SOUND_FOR[name] then
		SOUND_FOR[name] = "Swing"
	end
end

SOUND_FOR.BlockHit = "BlockHit"
SOUND_FOR.Held = "Grab"
SOUND_FOR.Startled, SOUND_FOR.Wary = "Gasp", "Gasp"
for name, move in Moves.all do
	if move.kind == "reaction" and (string.find(name, "^StreetHit") or string.find(name, "^Stumble") or string.find(name, "^Reel") or name == "HitWall") then
		SOUND_FOR[name] = "Smack"
	end
end

-- Moves that take over from others.
local ENDS: { [string]: { string } } = {
	Tackle = { "Dive", "Run" },
	DiveMiss = { "Dive" },
	Tackled = ALL_STUNS,
	TackledBack = ALL_STUNS,
	PinnedTurn = { "TackledBack" },
	Pin = { "Tackle" },
	Pinned = { "Tackled" },
	PinFinish = { "PinHold", "Pin" },
	PinThrown = { "PinHold", "Pin", "PinRockedRight", "PinRockedLeft", "PinPunchRight", "PinPunchLeft" },
	PinnedFinish = { "Pinned", "PinnedPunchRight", "PinnedPunchLeft" },
	PinnedEscape = { "Pinned", "PinnedPunchRight", "PinnedPunchLeft" },
	PinRockedRight = { "PinPunchRight", "PinPunchLeft" },
	PinRockedLeft = { "PinPunchRight", "PinPunchLeft" },
	PinnedHitRight = { "PinnedPunchRight", "PinnedPunchLeft" },
	PinnedHitLeft = { "PinnedPunchRight", "PinnedPunchLeft" },
	GetUp = { "Knockdown", "Tackled", "TackledBack", "PinnedFinish", "PinnedEscape", "PinThrown", "BodySlammed", "Dazed" },
	Knockdown = { "Dazed" },
	GetUpFast = { "Knockdown", "Tackled", "TackledBack", "PinnedFinish", "PinnedEscape", "PinThrown", "BodySlammed", "Dazed" },
	GetUpFront = { "Knockdown", "Tackled", "TackledBack", "PinnedFinish", "PinnedEscape", "PinThrown", "BodySlammed", "Dazed" },
	DazedOff = { "Dazed" }, -- not a move: just stops the Dazed loop
}
-- Moves that end on the floor and stay there until GetUp.
local STAYS_DOWN = { Knockdown = true, Tackled = true, TackledBack = true, PinnedFinish = true, PinnedEscape = true, PinThrown = true, BodySlammed = true }

local MovePlayer = {}

local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local voiced: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastGasp = 0

-- pitch, volume: multipliers. Lower and louder sounds heavier.
function MovePlayer.sound(model: Model, kind: string, pitch: number?, volume: number?)
	local root = model.PrimaryPart
	if not root then
		return
	end
	-- The hit itself has just been heard (Combat.Impact, below).
	if kind == "Smack" and os.clock() - (struck[model] or 0) < 0.25 then
		return
	end
	Sounds.play(kind, root, { pitch = pitch, volume = volume })
end

-- A grunt, more likely the harder they were hit. Everyone keeps their own pitch.
function MovePlayer.grunt(model: Model, power: number)
	local root = model.PrimaryPart
	local now = os.clock()
	if not root or now - (voiced[model] or 0) < 1.1 or model:GetAttribute("LifeState") == "Dead" or math.random() > 0.25 + 0.22 * power then
		return
	end
	voiced[model] = now
	local owner = Players:GetPlayerFromCharacter(model)
	local gender = (if owner then owner else model):GetAttribute("Gender")
	local own = 0
	for _, letter in { string.byte(model.Name .. tostring(model:GetAttribute("CitizenId") or ""), 1, -1) } do
		own = (own * 31 + letter) % 101
	end
	Sounds.play(if gender == "Female" then "FemaleHurt" else "MaleHurt", root, { pitch = 0.94 + 0.12 * own / 100, volume = math.clamp(0.6 + 0.15 * power, 0.6, 1.15), delay = 0.05 })
end

-- Every blow that lands, on anyone: what it sounds like depends on the strike.
if RunService:IsClient() and RunService:IsRunning() then
	(script.Parent:WaitForChild("Impact") :: RemoteEvent).OnClientEvent:Connect(function(model: Model?, _way: Vector3, power: number, what: string?)
		local root = model and model.PrimaryPart
		if not model or not root or what == "Wall" or what == "Blocked" or what == "Stomp" then
			return -- walls: BodyHits; blocks have their own; stomps are silent
		end
		struck[model] = os.clock()
		Sounds.play(Sounds.strikeKind(what), root, { volume = math.clamp(0.75 + 0.12 * power, 0.75, 1.2) })
		local move = what and (Moves.all[what] :: any)
		if move and move.finisher then
			Sounds.play("BoneCrack", root, { volume = 0.8, delay = 0.03 })
		end
		MovePlayer.grunt(model, power)
	end)
end

local watched: { [AnimationTrack]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local sliceTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function playSlice(model: Model, humanoid: Humanoid, from: number, to: number)
	local track = MoveTracks.get(humanoid, "FridgeSnack")
	if not track then return end
	local token = (sliceTokens[model] or 0) + 1
	sliceTokens[model] = token
	track:Stop(0)
	track.TimePosition = from
	track:Play(0.08)
	task.delay(to - from + 0.08, function()
		if sliceTokens[model] == token and track.IsPlaying then
			track:Stop(0.12)
		end
	end)
end

function MovePlayer.play(model: Model, move: string, soundOnly: boolean?)
	local kind = SOUND_FOR[move]
	if kind == "Gasp" then
		-- A crowd doesn't gasp all at once.
		if os.clock() - lastGasp > 1.5 and math.random() < 0.6 then
			lastGasp = os.clock()
			MovePlayer.sound(model, kind)
		end
	elseif kind then
		MovePlayer.sound(model, kind)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if soundOnly or move == "Smack" or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end
	if move == "DazedOff" then
		local dazed = MoveTracks.get(humanoid, "Dazed")
		if dazed and dazed.IsPlaying then
			dazed:Stop(0.25)
		end
		return
	elseif move == "FridgeGrab" then
		playSlice(model, humanoid, 0, 1.95) -- reach in, take the bar, close the door
		return
	elseif move == "SnackBite" then
		playSlice(model, humanoid, 2.04, 2.54)
		return
	elseif move == "SnackEatAll" then
		playSlice(model, humanoid, 2.04, 2.98)
		return
	end
	local speed = 1
	if move == "GetUpFast" then
		move, speed = "GetUp", 2 -- high health: straight back up
	end
	local track = MoveTracks.get(humanoid, move)
	if not track then
		return
	end
	if (STAYS_DOWN[move] or move == "DiveMiss") and not watched[track] then
		watched[track] = true
		for _, marker in { "Land", "Slam" } do
			track:GetMarkerReachedSignal(marker):Connect(function()
				MovePlayer.sound(model, "BodyFall")
				if move == "BodySlammed" then
					MovePlayer.sound(model, "Crush")
				elseif move == "PinnedFinish" then
					MovePlayer.sound(model, "BoneCrack")
				end
				local torso = model:FindFirstChild("Torso")
				if torso and torso:IsA("BasePart") then
					Effects.body(torso.Position, marker == "Slam")
				end
			end)
		end
		track:GetMarkerReachedSignal("Down"):Connect(function()
			track:AdjustSpeed(0) -- stay on the floor until told to get up
		end)
	end
	if move == "PinnedTurn" then
		MovePlayer.play(model, "Pinned") -- underneath, for once they're on their back
	end
	if move == "Pin" then
		local hold = MoveTracks.get(humanoid, "PinHold")
		if hold then
			hold:Play(0) -- underneath, for between punches
		end
	end
	track:Play(if move == "GetUp" or move == "GetUpFront" or move == "TackledBack" then 0 elseif move == "Pinned" then 0.15 else 0.04)
	track:AdjustSpeed(speed)
	if move == "Pinned" then
		-- The only sign of who is winning: they thrash harder as they get closer to escaping.
		local function thrash()
			track:AdjustSpeed(0.7 + 1.9 * ((model:GetAttribute("Struggle") :: number?) or 0.4))
		end
		thrash()
		local connection = model:GetAttributeChangedSignal("Struggle"):Connect(thrash)
		track.Stopped:Once(function()
			connection:Disconnect()
		end)
	end
	for _, name in ENDS[move] or {} do
		local other = MoveTracks.get(humanoid, name)
		if other and other.IsPlaying then
			other:Stop(0.1)
		end
	end
end

return MovePlayer
