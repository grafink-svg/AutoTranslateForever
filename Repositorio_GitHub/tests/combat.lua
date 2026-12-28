-- Simulated WoW client; run from repository root with texlua tests/combat.lua
local root = "addon/AutoTranslateForever/"
unpack = table.unpack or unpack
bit = bit32 or {
    band=function(a,b) return a & b end, bxor=function(a,b) return a ~ b end,
    lshift=function(a,b) return a << b end, rshift=function(a,b) return a >> b end
}
local now, combat, focus = 0, false, nil
local frames, timers, filters, messages, packets = {}, {}, {}, {}, {}
function GetTime() return now end
function InCombatLockdown() return combat end
function GetCurrentKeyBoardFocus() return focus end
function GetPhysicalScreenSize() return 1920,1080 end
function UnitGUID() return "player" end
function GetLocale() return "esES" end
function GetAddOnMetadata() return "1.3.3" end
function hooksecurefunc() end
function issecretvalue(v) return type(v)=="table" and v.secret==true end
SlashCmdList = {}
ChatFontNormal = {GetFont=function() return "Fonts\\ARIALN.TTF",12,"" end}
UIParent = {GetEffectiveScale=function() return 1 end}
DEFAULT_CHAT_FRAME = {AddMessage=function(_, msg) messages[#messages+1]=msg end}
EventRegistry = {RegisterCallback=function() end}
ChatFrame_AddMessageEventFilter=function(e, fn) filters[e]=fn end
C_Timer = {After=function(delay, fn) timers[#timers+1]={when=now+delay, fn=fn} end}
local noop=function() end
function CreateFrame(kind,name)
    local f={name=name, shown=true, scripts={}, events={}, text=""}
    function f:SetScript(k,v) self.scripts[k]=v end
    function f:RegisterEvent(e) self.events[e]=true end
    function f:UnregisterEvent(e) self.events[e]=nil end
    function f:UnregisterAllEvents() self.events={} end
    function f:IsShown() return self.shown end
    function f:Show()
        self.shown=true
        if self.name=="TranslateForeverBridge" then
            local kind=TranslateForever.activeKind
            assert(not (combat and TranslateForever.KeyboardKind(kind)), "typing frame emitted in combat")
            packets[#packets+1]=kind
        end
    end
    function f:Hide() self.shown=false end
    function f:SetText(s) self.text=s end
    function f:GetText() return self.text end
    function f:HasFocus() return focus==self end
    function f:SetFocus() assert(not combat,"receiver focused in combat"); focus=self end
    function f:ClearFocus() if focus==self then focus=nil end end
    function f:CreateTexture() return setmetatable({}, {__index=function() return noop end}) end
    setmetatable(f,{__index=function() return noop end})
    frames[#frames+1]=f
    if name then _G[name]=f end
    return f
end
local function fire(e,...)
    for _,f in ipairs(frames) do
        if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f,e,...) end
    end
end
local function advance(dt)
    local finish=now+dt
    while now+0.001<finish do
        local d=math.min(0.05,finish-now)
        now=now+d
        for _,f in ipairs(frames) do
            if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f,d) end
        end
        for i=#timers,1,-1 do
            local item=timers[i]
            if item.when<=now then table.remove(timers,i); item.fn() end
        end
    end
end
assert(loadfile(root.."Locale.lua"))()
assert(loadfile(root.."Core.lua"))("AutoTranslateForever")
assert(loadfile(root.."OfflineData.lua"))()
assert(loadfile(root.."Offline.lua"))()
local TF=TranslateForever
TF.rethrow=true
TranslateForeverDB={onlineConsent=true,onlineConsentChosen=true,autoTranslateSpanishUI=true,uiLanguage="es",offlineMy="es",offlineGame="en",bridgeMy="es",languagesSet=true,bridgeFollows=true, fixFont=false}
fire("ADDON_LOADED","AutoTranslateForever")
fire("PLAYER_LOGIN")
local rx=TranslateForeverReceiver
local chat={AddMessage=function(_,msg) messages[#messages+1]=msg end,IsVisible=function() return true end}
local function incoming(text,id)
    local filter=assert(filters.CHAT_MSG_PARTY)
    filter(chat,"CHAT_MSG_PARTY",text,"Other", "Common",nil,nil,nil,nil,nil,nil,0,id,"other")
end
local function reply(id,text)
    assert(focus==rx,"no receiver focus")
    rx:SetText("[[TF:"..id.."L:es>en]]"..text)
    rx.scripts.OnEnterPressed(rx)
end
local function enter()
    combat=true
    fire("PLAYER_REGEN_DISABLED")
end
local function leave()
    combat=false
    fire("PLAYER_REGEN_ENABLED")
end
local function count(kind)
    local n=0
    for _,k in ipairs(packets) do if k==kind then n=n+1 end end
    return n
end
-- First request interrupted by combat must not lock or mark the bridge offline.
incoming("Please investigate that unusual constellation near tomorrow's horizon",1)
advance(0.2)
assert(focus==rx)
assert(count(5)==1)
local second,_,busyCode=TF.Request("my","test","not allowed to replace a request",function() end)
assert(not second and busyCode=="busy" and focus==rx)
enter()
assert(focus==nil and not TF.BridgeKnownDown())
advance(7)
assert(not TF.BridgeKnownDown())
assert(#TF.combatQueue==1 and count(1)==1)
-- Cached line still displays in combat, unknown lines are deferred.
TranslateForeverDB.memory={entries={["in:es:cached example"]="Ejemplo guardado"},order={"in:es:cached example"}}
incoming("cached example",2)
advance(0.3)
assert(messages[#messages]:find("Ejemplo guardado",1,true))
incoming("The unusual constellation will rise in the east this morning",3)
advance(0.5)
assert(#TF.combatQueue==2 and focus==nil)
assert(count(1)==2)
local ok,why,code=TF.Request("my","test","test",function() end)
assert(not ok and code=="combat")
-- Secret chat is not read or queued.
incoming({secret=true},4)
assert(#TF.combatQueue==2)
-- Recover the pending messages one at a time in the actual chat tab.
leave()
advance(0.8)
assert(#TF.combatQueue==0 and focus==rx)
reply(2,"Primera traduccion")
advance(0.9)
assert(focus==rx)
reply(3,"Segunda traduccion")
advance(1)
assert(focus==nil and not TF.BridgeKnownDown())
assert(messages[#messages]:find("Segunda traduccion",1,true))
-- Revoking consent clears pending online work, even if re-authorized before leaving combat.
enter()
incoming("This very unusual cloud cannot be explained",5)
advance(0.5)
assert(#TF.combatQueue==1)
TF.SetSetting("onlineConsent",false)
TF.SetSetting("onlineConsent",true)
local before=count(5)
leave()
advance(2)
assert(count(5)==before,"revoked message leaked")
assert(not TF.BridgeKnownDown() and focus==nil)
-- Explicit controls must not focus the receiver in combat.
enter()
TF.ToggleApp("show")
advance(3)
assert(count(6)>=1 and focus==nil)
leave()
-- A large raid burst cannot grow the combat replay queue without limit.
enter()
for i=10,60 do incoming("A quite exceptional message about celestial mathematics "..i,i) end
advance(12)
assert(#TF.combatQueue==40, "combat queue is not bounded")
assert(focus==nil and not TF.BridgeKnownDown())
TF.SetSetting("onlineConsent",false)
leave()
advance(15)
assert(focus==nil)
print("PASS: interrupted request, receiver serialization, recovery, local cache, secret chat, consent, desktop control, bounded raid burst")
