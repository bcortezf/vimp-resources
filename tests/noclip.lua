-- From the repository root: lua tests/noclip.lua (Lua 5.4).
-- Load the actual trainer and exercise the same NUI callback used by F1.
local dir = 'resources/vimp-trainer/'
local events, callbacks, commands, threads, raw = {}, {}, {}, {}, {}
local now, inputs = 0, {}
local frame, keys, stick, pad, ped, car, driver, dead, focus, paused, blocked
local frozen, disabled, pos, camera, writes, controls = {}, {}, {}, {}, 0, {}
frame, keys, stick, pad, ped, car, driver = 1/60, {}, {0,0}, 0, 1, 0, 1
camera.x, camera.z = 0, 0
pos.x, pos.y, pos.z = 5, 0, 8
function RegisterRawKeymap(_,down,up,vk) raw[vk]={down,up} end
function GetVimpMovementInput(k) return not blocked and keys[k]==true, tonumber(keys[k]) or 0 end
function RegisterNUICallback(k,f) callbacks[k]=f end
function RegisterCommand(k,f) commands[k]=f end
function RegisterNetEvent(k,f) events[k]=f end
AddEventHandler=RegisterNetEvent
function CreateThread(f)
	for i=1,30 do
		local name=debug.getupvalue(f,i)
		if not name then break end
		if name=='fly' then threads.flight=coroutine.create(f) end
		if name=='menuStick' then threads.menu=coroutine.create(f) end
	end
end
Wait=coroutine.yield
function GetCurrentResourceName() return 'vimp-trainer' end
function PlayerPedId() return ped end
function GetVehiclePedIsIn() return car end
function GetPedInVehicleSeat(_,seat) assert(seat==-1); return driver end
function GetEntityModel() return 123 end
function DoesEntityExist(e) return e>0 end
function IsEntityDead() return dead end
function GetFrameTime() return frame end
function GetGameplayCamRot(order) assert(order==2); return camera end
function GetEntityCoords() return pos end
function GetGamepadButtons() return pad end
function GetControlNormal(_,name) return stick[name:match('LR$') and 1 or 2] end
function SetEntityCoordsNoOffset(e,x,y,z,a,b,c,d)
	assert(frozen[e] and disabled[e] and not a and not b and not c and d==-1)
	pos.x,pos.y,pos.z=x,y,z
	writes=writes+1
end
function SetEntityCollision(e,on) disabled[e]=not on end
function FreezeEntityPosition(e,on) frozen[e]=on end
function IsEntityFrozen(e) return frozen[e] end
function GetEntityCollisionDisabled(e) return disabled[e] end
function SetGameKeyboardBlocked(on) blocked=on end
function SetNuiFocus(on) focus=on end
function IsNuiFocused() return focus end
function IsPauseMenuActive() return paused end
function SetEntityVelocity(_,x,y,z) assert(x==0 and y==0 and z==0) end
function SetPedMoveRateOverride(e,rate)
	assert(e~=2 and rate==(frozen[e] and 0 or 1))
end
function GetResourceKvpString() end
function AddStateBagChangeHandler() end
function RegisterKeyMapping() end
function GetGameTimer() return now end
function SendNUIMessage(m)
	if m.type=='pad' and not m.up then inputs[#inputs+1]=m.key end
end
function TriggerServerEvent() end
Citizen={InvokeNative=function(id,group,name,on)
	assert(id==0xF863094301664992 and group==0 and on)
	controls[name]=true
end}
dofile(dir..'config.lua')
Config.RememberOptions=false
dofile(dir..'client.lua')
local function toggle(on,expected)
	local result
	callbacks.action({id='noclip',value=on},function(r) result=r end)
	assert(result and result.ok==(expected~=false),result and result.text)
	return result.state and result.state.opts.noclip
end
local function tick(n)
	for _=1,n or 1 do
		local ok,err=coroutine.resume(threads.flight)
		assert(ok,err)
	end
end
local function near(a,b) assert(math.abs(a-b)<1e-6,('%f ~= %f'):format(a,b)) end
local function restored(e) assert(not frozen[e] and not disabled[e] and not blocked) end
commands.trainer()
assert(toggle(true) and not blocked)
keys[87]=true
tick()
assert(writes==0 and controls.INPUT_MOVE_LR and not controls.INPUT_LOOK_LR)
callbacks.close({},function() end)
for _,fps in ipairs({30,60,144}) do
	frame=1/fps
	pos.y=0
	tick(fps)
	near(pos.y,15); near(pos.z,8)
end
frame=1/60
keys={[68]=true}
tick(60); near(pos.x,20); near(pos.z,8)
keys={[65]=true,[83]=true,[16]=true}
tick(60); near(pos.x,20-60/math.sqrt(2)); near(pos.y,15-60/math.sqrt(2))
keys={[32]=true}; tick(60); near(pos.z,23)
keys={[17]=true}; tick(60); near(pos.z,8)
keys={[87]=10}; pos.y=0; tick(); near(pos.y,0.15)
keys={[87]=true}; camera.x=math.pi/2; tick(60); near(pos.z,23)
camera.x,camera.z=0,math.pi/2; pos.x=0; tick(60); near(pos.x,-15)
camera.z=0; keys={}; local count=writes
stick={0.05,-0.05}; tick(100); assert(writes==count)
stick={0,-1}; pos.y=0; tick(60); near(pos.y,15)
stick={0.59,0}; tick(60); near(pos.x,-7.5)
-- Direct stick axes still work when the game suppresses all locomotion.
function GetControlNormal() return 0 end
function GetGamepadAxes() return stick[1],stick[2],0,0 end
stick={0,1}; tick(60); near(pos.y,30); near(pos.z,23)
stick={0,-1}; tick(60); near(pos.y,15)
stick={-1,0}; tick(60); near(pos.x,-22.5)
stick={1,0}; tick(60); near(pos.x,-7.5)
stick={0,0}; tick(60); near(pos.x,-7.5); near(pos.y,15)
stick={0,1}; pad=0x40; tick(60); near(pos.y,75)
pad=0; tick(60); near(pos.y,90)
pad=0x200; tick(60); near(pos.y,105)
stick={0,0}; pad=0x1040; tick(60); near(pos.z,83)
pad=0x2000; tick(60); near(pos.z,68)
paused=true; tick(); paused=false; tick(2); near(pos.z,68)
pad=0; tick(); pad=0x1000; tick(); near(pos.z,68.25)
pad=nil; tick(); near(pos.z,68.25)
assert(not toggle(false)); restored(1)
car=2; driver=4; assert(not toggle(true,false)); restored(2)
driver=1; assert(toggle(true)); tick(); car=0; tick(); restored(2)
assert(toggle(true)); ped=3; tick(); restored(1)
assert(toggle(true)); dead=true; tick(); restored(3); dead=false
assert(toggle(true)); events['vimp-trainer:rights']({player=false}); restored(3)
assert(not toggle(true,false)); events['vimp-trainer:rights']({player=true})
frozen[3]=true; assert(not toggle(true,false)); assert(frozen[3]); frozen[3]=false
GetVimpMovementInput=nil
assert(toggle(true)); raw[87][1](); pos.y=0; tick(60); near(pos.y,15); raw[87][2]()
events.onClientResourceStop('other'); assert(frozen[3])
events.onClientResourceStop('vimp-trainer'); restored(3)
assert(toggle(true)); events.onResourceStop('vimp-trainer'); restored(3)
local function menu(buttons, x, y, elapsed)
	pad,stick,now=buttons,{x,y},now+(elapsed or 16)
	local ok,err=coroutine.resume(threads.menu)
	assert(ok,err)
end
menu(0,0,0)
menu(0x200,0,1)
menu(0x202,0,1)
assert(focus and #inputs==0)
menu(0,0,1,500); assert(#inputs==0)
menu(0,0,0)
menu(0,0,-1); menu(0,0,-0.53,390); assert(#inputs==1)
menu(0,0,-1,20); menu(0,0,0)
menu(1,0,0); menu(0,0,0)
menu(0,1,0); menu(0,1,0,500); menu(0,0,0)
menu(0x1000,0,0); menu(0,0,0); menu(0x2000,0,0); menu(0,0,0)
assert(table.concat(inputs,',')=='ArrowDown,ArrowDown,ArrowUp,ArrowRight,Enter,Backspace')
assert(toggle(true)); local before=writes
menu(0x202,0,1); assert(not focus); tick(5)
menu(0x1000,0,1); tick(5); assert(writes==before)
menu(0,0,0); tick(); menu(0x40,0,1); tick(); assert(writes==before+1)
assert(not toggle(false)); restored(3)
print('PASS: RB + down, stick and D-pad navigation, repeat, A/B, menu handoff, L3 boost and release')
print('PASS: trainer callback, 30/60/144 Hz, camera, WASD, taps, pad, focus, vehicle, death, rights, stop')
