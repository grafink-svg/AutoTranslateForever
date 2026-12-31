-- Simulated WoW client; run from repository root with texlua tests/combat.lua
local root = "addon/AutoTranslateForever/"
unpack = table.unpack or unpack
bit = bit32 or {
    band=function(a,b) return a & b end, bxor=function(a,b) return a ~ b end,
    lshift=function(a,b) return a << b end, rshift=function(a,b) return a >> b end
}
local now, combat, focus, speed = 0, false, nil, 7
function GetUnitSpeed() return speed end
local frames, timers, filters, messages, packets, callbacks = {}, {}, {}, {}, {}, {}
local focusCount, openedChats = 0, {}
function GetTime() return now end
function InCombatLockdown() return combat end
function GetCurrentKeyBoardFocus() return focus end
function GetPhysicalScreenSize() return 1920,1080 end
function UnitGUID() return "player" end
function GetLocale() return "esES" end
function GetAddOnMetadata() return "1.3.6" end
local linkClick
function hooksecurefunc(name, fn) if name=="SetItemRef" then linkClick=fn end end
function ChatFrame_OpenChat(text) openedChats[#openedChats+1]=text end
function issecretvalue(v) return type(v)=="table" and v.secret==true end
SlashCmdList = {}
ChatFontNormal = {GetFont=function() return "Fonts\\ARIALN.TTF",12,"" end}
UIParent = {GetEffectiveScale=function() return 1 end}
DEFAULT_CHAT_FRAME = {AddMessage=function(_, msg) messages[#messages+1]=msg end}
EventRegistry = {RegisterCallback=function(_, e, fn) callbacks[e]=fn end}
ChatFrame_AddMessageEventFilter=function(e, fn) filters[e]=fn end
C_Timer = {After=function(delay, fn) timers[#timers+1]={when=now+delay, fn=fn} end}
local noop=function() end
function CreateFrame(kind,name)
    local f={name=name, shown=true, scripts={}, events={}, text="", colors={}}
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
            -- Reconstruct the pixel packet to check actual wire-level recipient and body.
            local b, acc, bits = {},0,0
            for i=9,#self.colors do
                acc=acc*8+self.colors[i]; bits=bits+3
                if bits>=8 then
                    bits=bits-8
                    local unit=2^bits; local v=math.floor(acc/unit)
                    b[#b+1]=v; acc=acc-v*unit
                end
            end
            local length=b[3]*256+b[4]
            local payload={}
            for i=5,4+length do payload[#payload+1]=string.char(b[i]) end
            packets[#packets+1]={kind=kind,payload=table.concat(payload)}
        end
    end
    function f:Hide() self.shown=false end
    function f:SetText(s) self.text=s end
    function f:GetText() return self.text end
    function f:HasFocus() return focus==self end
    function f:SetFocus() assert(not combat,"receiver focused in combat"); focusCount=focusCount+1; focus=self end
    function f:ClearFocus() if focus==self then focus=nil end end
    function f:CreateTexture()
        self.colors=self.colors or {}
        local i=#self.colors+1
        self.colors[i]=0
        return setmetatable({SetColorTexture=function(_,r,g,b) self.colors[i]=r*4+g*2+b end},{__index=function() return noop end})
    end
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
local function incoming(text,id,event,frame,guid)
    event=event or "CHAT_MSG_PARTY"
    local filter=assert(filters[event])
    return filter(frame or chat,event,text,"Other", "Common",nil,nil,nil,nil,nil,nil,0,id,guid or "other")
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
    for _,k in ipairs(packets) do if k.kind==kind then n=n+1 end end
    return n
end

local function last(kind)
    for i=#packets,1,-1 do if packets[i].kind==kind then return packets[i].payload end end
end
local unknown="The unusual constellation will rise in the east this morning"
local other="Please investigate that unusual constellation near tomorrow's horizon"
local private="Please investigate an unusual astronomical phenomenon this afternoon"
local fakeDraft={}
-- Existing behavior: incoming group, party leader, raid, raid leader, warnings; guild and officer are excluded.
assert(filters.CHAT_MSG_GUILD==nil and filters.CHAT_MSG_OFFICER==nil)
for _,f in ipairs(frames) do
    assert(not f.events.CHAT_MSG_GUILD and not f.events.CHAT_MSG_OFFICER)
end
local beforeGuild=#packets
for i=1,100 do
    fire("CHAT_MSG_GUILD","Estoy en la mazmorra "..i)
    fire("CHAT_MSG_OFFICER","Hola a todos "..i)
end
advance(3)
assert(count(11)==0 and count(12)==0 and focusCount==0 and #packets==beforeGuild)
assert(TF.IsGuildCommand("/G") and TF.IsGuildCommand("/guild") and TF.IsGuildCommand("/o") and TF.IsGuildCommand("/officer") and not TF.IsGuildCommand("/p"))
-- A historical guild hyperlink from 1.3.5 cannot resurrect a translation.
local oldLink = "tforever:987654:9999"
local historical = {
    GetNumMessages=function() return 1 end,
    GetMessageInfo=function()
        return "|Hplayer:Other:9999:CHAT_MSG_GUILD:|h[Other]|h: Hola |cff5fb4d6|H"..oldLink.."|h[ES]|h|r"
    end
}
linkClick(oldLink,nil,nil,historical)
advance(1)
assert(count(11)==0 and count(5)==0 and focusCount==0)
assert(not TF.PrepareIncoming({event="CHAT_MSG_GUILD",label="Guild",author="Other",text="Hola"}))
local events={"PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING"}
for i,event in ipairs(events) do incoming(unknown,i,"CHAT_MSG_"..event) end
-- Duplicate across chat tabs: process only once.
incoming(unknown,1,"CHAT_MSG_PARTY")
-- A player typing must keep the current focus. No automatic kind 5.
focus=fakeDraft
advance(5)
assert(focus==fakeDraft and focusCount==0 and count(11)==5 and count(5)==0)
assert(last(11):find("\nes\nRaid Warning\nOther\n",1,true))
assert(#openedChats==0)
focus=nil
-- Whisper translation is local unless private online permission is explicit.
incoming(private,10,"CHAT_MSG_WHISPER")
advance(0.5)
assert(count(11)==5 and TranslateForeverDB.onlineWhispers==false)
SlashCmdList.TRANSLATEFOREVER("susurros on")
incoming(private,11,"CHAT_MSG_WHISPER")
advance(0.8)
assert(count(11)==6 and last(11):find("Whisper\nOther\n",1,true))
-- Original sender's own message, secret text, outgoing echo: not sent to provider.
incoming(private,12,"CHAT_MSG_WHISPER",chat,"player")
incoming({secret=true},13,"CHAT_MSG_WHISPER")
assert(filters.CHAT_MSG_WHISPER_INFORM==nil)
advance(0.7)
assert(count(11)==6 and focusCount==0)
-- Combat retains cache and one-way online service without replay after combat.
enter()
TranslateForeverDB.memory={entries={["in:es:cached example"]="Ejemplo guardado"},order={"in:es:cached example"}}
incoming("cached example",20,"CHAT_MSG_RAID")
advance(0.4)
assert(messages[#messages]:find("Ejemplo guardado",1,true))
for i=1,100 do fire("CHAT_MSG_GUILD","Estoy en la hermandad "..i) end
incoming(other,21,"CHAT_MSG_PARTY")
advance(0.7)
assert(count(11)==7 and focusCount==0)
leave()
advance(8)
assert(count(5)==0 and count(11)==7 and focusCount==0 and #openedChats==0)
-- Explicit [ES] request still works and goes to the originating chat tab.
local tabMessages={}
local tab={AddMessage=function(_,m) tabMessages[#tabMessages+1]=m end,IsVisible=function() return true end}
incoming(other,31,"CHAT_MSG_RAID",tab)
advance(0.7)
linkClick("tforever:"..TF.LinkSession..":31",nil,nil,tab)
advance(0.2)
assert(focus==rx and count(5)==1)
reply(1,"Traduccion manual")
assert(focus==nil and tabMessages[#tabMessages]:find("Traduccion manual",1,true))
-- Explicit manual request canceled by combat; no delayed replay.
linkClick("tforever:"..TF.LinkSession..":11",nil,nil,chat)
advance(0.8)
assert(focus==rx and count(5)==2)
enter()
assert(focus==nil and not TF.BridgeKnownDown())
leave()
advance(8)
assert(count(5)==2 and not TF.BridgeKnownDown())
-- Revoking permission before the queue is processed must not leak private messages,
-- even when permission is re-authorized immediately.
local before=count(11)
incoming(private,40,"CHAT_MSG_WHISPER")
TF.SetSetting("onlineWhispers",false)
TF.SetSetting("onlineWhispers",true)
advance(1)
assert(count(11)==before)
incoming(other.." again",41,"CHAT_MSG_RAID")
TF.SetSetting("onlineConsent",false)
TF.SetSetting("onlineConsent",true)
advance(2)
assert(count(11)==before)
-- Window control cannot open the hidden EditBox as a delayed diagnostic.
local fc=focusCount
TF.ToggleApp("show")
advance(8)
assert(count(6)>=1 and count(5)==2 and focusCount==fc)
-- Bounded raid flood. Recent messages continue to be processed; no keyboard return.
before=count(11)
for i=100,180 do incoming(unknown.." "..i,i,"CHAT_MSG_RAID") end
advance(30)
assert(count(11)>before and count(11)<=before+40)
assert(count(5)==2 and focusCount==fc and focus==nil)
-- Outgoing whisper protocol: correct exact recipient including a two-word name.
local function box(text,kind,name)
    return {text=text,GetText=function(self) return self.text end,
        SetText=function(self,v) self.text=v end,
        GetChatType=function() return kind end,
        GetAttribute=function(_,key) if key=="tellTarget" then return name end end}
end
local send=assert(callbacks["ChatFrame.OnEditBoxPreSendText"])
local original="Un texto astronómico largo y extremadamente improbable para este diccionario"
-- Native guild messages must remain unchanged, in and out of combat, and
-- must not queue any desktop requests even with translation-on-write enabled.
local guildPackets=#packets
for _,kind in ipairs({"GUILD","OFFICER"}) do
    for _,inCombat in ipairs({false,true}) do
        if inCombat then enter() end
        local b=box(original,kind)
        send(nil,b)
        assert(b.text==original)
        if inCombat then leave() end
    end
end
advance(2)
assert(#packets==guildPackets and not TF.ChatPending())
local outgoing=box(original,"WHISPER","Nombre Apellido")
send(nil,outgoing)
assert(outgoing.text=="")
advance(1)
assert(last(4):find("\n/cw Nombre Apellido\n",1,true))
local wrong=box("An unexpected translated string","GUILD")
send(nil,wrong)
assert(wrong.text=="","pending private message leaked to another channel")
local right=box("The translated string","WHISPER","Nombre Apellido")
send(nil,right)
assert(right.text=="The translated string" and not TF.ChatPending())
-- Timeout no longer opens chat, retries or steals input. Explicit recovery retains destination.
local failed=box(original.." segundo","WHISPER","Otro")
send(nil,failed)
advance(1)
assert(last(4):find("\n/w Otro\n",1,true))
local sends=count(4)
advance(9)
assert(count(4)==sends and #openedChats==0)
SlashCmdList.TRANSLATEFOREVER("recuperar")
assert(openedChats[#openedChats]=="/w Otro "..original.." segundo")
-- In combat outgoing unfamiliar text uses clipboard-only kind 2 with no key injection.
enter()
local c=box(original.." tercero","WHISPER","Otro")
send(nil,c)
advance(1)
assert(count(4)==sends and last(2):find("Whisper > Otro",1,true))
assert(focus==nil and focusCount==fc)
leave()
-- All automatic reception while moving was focus-free.
assert(focusCount==2)
-- Flush outstanding manual clipboard and private queues. New isolated message.
TF.SetSetting("onlineConsent",false)
TF.SetSetting("onlineConsent",true)
advance(1)
local newer="An extraordinary unfamiliar astronomical event is expected in autumn"
local nativeTab={}
local frame={AddMessage=function(_,m) nativeTab[#nativeTab+1]=m end,IsVisible=function() return true end}
incoming(newer,300,"CHAT_MSG_RAID",frame)
advance(5)
assert(focus==nil and count(12)==0)
-- The user stops moving: a short authorization opens automatically.
speed=0
local function untilGrant()
    for i=1,130 do
        if TF.autoGrant then return end
        advance(0.05)
    end
    error("no idle grant")
end
untilGrant()
assert(focus==rx and TF.activeKind==12)
local tok=last(12)
-- Windows sends only a prepared result with the exact grant token.
rx:SetText("[[TFA:"..tok.."]]Traduccion automatica")
rx.scripts.OnEnterPressed(rx)
assert(focus==nil and TF.activeKind~=12)
assert(nativeTab[#nativeTab]:find("Traduccion automatica",1,true))
-- Unanswered grant releases the keyboard in under 0.6 seconds.
local newer2=newer.." with ice crystals"
incoming(newer2,301,"CHAT_MSG_RAID",frame)
untilGrant()
local stale=last(12)
advance(0.65)
assert(focus==nil and TF.autoGrant==nil)
-- Starting to move during a grant removes authorization immediately.
untilGrant()
speed=7
advance(0.05)
assert(focus==nil and TF.activeKind~=12)
-- A stale marker falling in ordinary chat can NEVER be transmitted.
local leaked=box("[[TFA:"..stale.."]]late private result","GUILD")
send(nil,leaked)
assert(leaked.text=="")
-- Combat keeps prefetch active, but no grants, including queued results.
enter()
local c0=count(12)
incoming(newer.." on a new planet",302,"CHAT_MSG_PARTY")
advance(3)
assert(count(12)==c0 and focus==nil)
leave()
advance(3)
assert(count(12)==c0 and focus==nil)
-- No retroactive grant after revocation, even if re-authorized.
TF.SetSetting("onlineConsent",false)
TF.SetSetting("onlineConsent",true)
speed=0
advance(6)
assert(count(12)==c0 and focus==nil)
print("PASS: guild/officer excluded, historical links, incoming preparation without focus while moving/combat, manual link, grant success/expiry/movement cancel, stale marker, consent, whisper routing")
