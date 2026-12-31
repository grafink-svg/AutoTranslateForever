-- TranslateForever: sohbet çeviri köprüsü.
--
-- Eklentiler internete çıkamaz. Bu yüzden:
--   Oyun -> uygulama : çevrilecek metin, oyun penceresinin sol üst köşesinde kısa süre gösterilen
--                      renkli bir piksel karesine kodlanır; masaüstü uygulaması onu ekrandan okur.
--   Uygulama -> oyun : uygulama çeviriyi panoya koyup oyuna Ctrl+V ve Enter yollar; metin ya
--                      sohbet kutusuna (giden mesaj) ya da gizli alıcı kutusuna (gösterilecek
--                      çeviri) düşer. "Tuş gönderimi" kapalıysa çeviri panoda / masaüstü
--                      penceresinde kalır.

local ADDON_NAME = ...
local TF = {}
_G.TranslateForever = TF

local DB                                         -- kayıtlı ayarlar (ADDON_LOADED ile gelir)

-- Explicit opt-in before exposing chat or quest text to the companion.
local function OnlineAllowed()
    return DB ~= nil and DB.onlineConsent == true
end
TF.OnlineAllowed = OnlineAllowed

-- Arayüz yazıları kaynakta Türkçedir; dil İngilizce seçiliyse Locale.lua'daki karşılığı gösterilir.
local EN = (TranslateForeverLocale and TranslateForeverLocale.en) or {}
local ES = (TranslateForeverLocale and TranslateForeverLocale.es) or {}
local function T(text)
    if DB and DB.uiLanguage == "es" then return ES[text] or EN[text] or text end
    if DB and DB.uiLanguage == "en" then return EN[text] or text end
    if text:sub(1, 4) == "ATF_" then return EN[text] or ES[text] or text end
    return text
end
TF.T = T

-- Sürüm numarası .toc dosyasındaki "## Version" satırından gelir (pencere başlığında ve ayar sayfasında görünür).
local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local okVersion, version = pcall(function() return GetMetadata and GetMetadata(ADDON_NAME, "Version") end)
TF.VERSION = okVersion and type(version) == "string" and version or ""

--------------------------------------------------------------------------------------------
-- Piksel protokolü (app/bridge.py ile birebir aynı olmalı)
--------------------------------------------------------------------------------------------
local COLS, MAX_ROWS, CELL = 64, 16, 4          -- hücre ızgarası; CELL = fiziksel piksel
local LOCATOR = { 7, 0, 4, 2, 1, 0, 7, 0 }      -- beyaz, siyah, kırmızı, yeşil, mavi, siyah, beyaz, siyah
local HEADER_BYTES, CRC_BYTES = 4, 2
local MAX_PAYLOAD = math.floor((COLS * MAX_ROWS - #LOCATOR) * 3 / 8) - HEADER_BYTES - CRC_BYTES
local HOLD = 0.30                               -- bir karenin ekranda kalma süresi (sn)
-- Kare her zaman oyun penceresinin sol üst köşesinde, oyundaki bütün çerçevelerin üstünde gösterilir.
-- (Önceki sürümlerdeki üst kenar şeridi bazen okunamıyordu; köprü onu eski eklentiler için hâlâ okur.)

local KIND_INCOMING = 1          -- "etiket\nyazan\nmetin": çevir, masaüstü penceresinde göster
local KIND_OUTGOING = 2          -- "etiket\nmetin": çevir, panoya koy
local KIND_PING = 3
local KIND_OUTGOING_AUTO = 4     -- "etiket\nönek\nmetin": çevir, sohbet kutusuna "önek çeviri" yazıp gönder
local KIND_REQUEST = 5           -- "no\nhedef\netiket\nmetin": çevir, "[[TF:no]]çeviri" olarak geri yapıştır
local KIND_APP_TOGGLE = 6        -- masaüstü penceresini göster/gizle
local KIND_TYPE = 7              -- "satır": köprü sohbet kutusunu açıp satırı yazar ve gönderir (çeviri yok)
local KIND_PART = 8              -- "no\nsıra\ntoplam\nparça": tek kareye sığmayan isteğin bir parçası;
                                 -- köprü parçaları birleştirip KIND_REQUEST gibi işler (görev çevirisi)
local KIND_PREPARE, KIND_GRANT = 11, 12 -- asynchronous incoming preparation and short idle delivery grant
local KIND_LANGS = 9             -- "benim dilim\noyun dili": dilleri eklenti seçer, köprü kendi ayarını buna
                                 -- göre düzeltir (eski köprü bu türü tanımaz, kareyi okumadan atlar)
-- Never publish new requests that ask the desktop to inject keys in combat.
function TF.InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

function TF.KeyboardKind(kind)
    return kind == KIND_REQUEST or kind == KIND_PART or kind == KIND_OUTGOING_AUTO or kind == KIND_TYPE or kind == KIND_GRANT
end

local LANGS_FLAG = "L"           -- istek numarasının sonunda ("12L"): yanıtta iki dil de yazılsın, "[[TF:12L:tr>ru]]"

local RETURN_MARK = "[[TF:"            -- "[[TF:no]]çeviri": alıcı kutusuna dönen yanıt
local RAW_MARK = "[[TF>]]"              -- "[[TF>]]metin": köprünün yazdığı hazır çeviri; işaret silinip olduğu gibi gönderilir
local RETURN_WAIT = 6.5          -- geri dönüş en fazla bu kadar beklenir (sn); RETRY_AT'te yinelenen kareye
                                 -- köprünün yanıt süresi (3,3 sn) ve karenin görünme süresi kadar yer kalır
local LONG_WAIT = 15             -- uzun metin (görev) çevirisi, parçalar gösterildikten sonra en fazla bu kadar beklenir
local LONG_LIMIT = 2400          -- uzun istekte gönderilen en fazla bayt
local TYPE_WAIT = 7              -- köprünün sohbete yazması en fazla bu kadar beklenir (sn)
local RETRY_AT = 2.5             -- köprü bu sürede yanıt vermediyse giden mesajın ya da isteğin karesi bir kez daha gösterilir
local OUT_HOLD = 0.6             -- giden mesajın karesi daha uzun görünür: köprünün kaçırma olasılığı azalır
local RETRY_MARK = "\226\134\187 "    -- "↻ ": yinelenen karenin etiketinin başında
local PASTE_WAIT = 45            -- pano modunda çeviriyi elle yapıştırmak için tanınan süre (sn)
local APP_RETRY = 60             -- yanıt vermeyen uygulama bu süre boyunca yeniden denenmez (sn)

local band, bxor, lshift, rshift = bit.band, bit.bxor, bit.lshift, bit.rshift

-- CRC-16/CCITT-FALSE (Python: binascii.crc_hqx(data, 0xFFFF))
local function Crc16(s)
    local crc = 0xFFFF
    for i = 1, #s do
        crc = bxor(crc, lshift(s:byte(i), 8))
        for _ = 1, 8 do
            if band(crc, 0x8000) ~= 0 then
                crc = band(bxor(lshift(crc, 1), 0x1021), 0xFFFF)
            else
                crc = band(lshift(crc, 1), 0xFFFF)
            end
        end
    end
    return crc
end

-- Hücre değerleri dizisi döndürür: her hücre 0..7 (R=4, G=2, B=1).
local function Encode(kind, seq, payload)
    local body = string.char(kind, seq, rshift(#payload, 8), band(#payload, 255)) .. payload
    local crc = Crc16(body)
    body = body .. string.char(rshift(crc, 8), band(crc, 255))

    local cells = {}
    for i = 1, #LOCATOR do cells[i] = LOCATOR[i] end
    local acc, nbits = 0, 0
    for i = 1, #body do
        acc = acc * 256 + body:byte(i)
        nbits = nbits + 8
        while nbits >= 3 do
            nbits = nbits - 3
            local unit = 2 ^ nbits
            local sym = math.floor(acc / unit)
            cells[#cells + 1] = sym
            acc = acc - sym * unit
        end
    end
    if nbits > 0 then cells[#cells + 1] = acc * 2 ^ (3 - nbits) end
    return cells
end

-- Bir UTF-8 karakterini ortadan bölmeden en fazla n bayta kısaltır.
local function Utf8Cut(s, n)
    if #s <= n then return s end
    while n > 0 do
        local b = s:byte(n + 1)
        if b < 128 or b >= 192 then break end
        n = n - 1
    end
    return s:sub(1, n)
end

-- Renk kodlarını, bağlantıları ve simgeleri atıp düz metni bırakır.
local function Clean(s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|cn[^:|]*:", "")
    s = s:gsub("|r", "")
    s = s:gsub("|H.-|h(.-)|h", "%1")
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|A.-|a", "")
    s = s:gsub("|K.-|k", "")
    s = s:gsub("||", "|")
    s = s:gsub("%c", " ")
    return s
end

-- Eşya, görev, büyü... bağlantıları çevrilmez. Çeviriye yalnızca görünen adları ([Ad]) gider; çeviri
-- bu adları olduğu gibi bırakır, dönen metinde ad yeniden bağlantının kendisiyle değiştirilir.
-- Bağlantı, önündeki renk koduyla (|cffxxxxxx ya da |cnIQ3:) ve sonundaki |r ile birlikte alınır.
local function FindLinks(text)
    local links, pos = {}, 1
    while true do
        local s, e = text:find("|H.-|h.-|h", pos)
        if not s then break end
        local full, before = text:sub(s, e), text:sub(1, s - 1)
        local color = before:match("|c%x%x%x%x%x%x%x%x$") or before:match("|cn[^:|]*:$")
        if color and text:sub(e + 1, e + 2) == "|r" then full = color .. full .. "|r" end
        links[#links + 1] = { link = full, shown = full:match("|H.-|h(.-)|h") }
        pos = e + 1
    end
    return links
end

-- Mesaj bağlantılardan başka bir şey içermiyor mu (yalnızca boşluk ve noktalama)?
local function OnlyLinks(text)
    if not text:find("|H", 1, true) then return false end
    local rest = Clean((text:gsub("|H.-|h.-|h", "")))
    return not rest:find("[%w\128-\255]")
end

-- Çeviride görünen adları ([Speedsteel Rapier]) asıl mesajdaki bağlantılarla değiştirir.
local function RestoreLinks(result, source)
    local saved = {}
    for i, item in ipairs(FindLinks(source)) do
        local s, e
        if item.shown and item.shown ~= "" then s, e = result:find(item.shown, 1, true) end
        if s then
            saved[i] = item.link
            result = result:sub(1, s - 1) .. "\1" .. i .. "\1" .. result:sub(e + 1)
        end
    end
    return (result:gsub("\1(%d+)\1", function(n) return saved[tonumber(n)] end))
end
TF.RestoreLinks = RestoreLinks

-- Dışarıdan gelen metni sohbette/pencerede güvenle göstermek için kaçış karakterini etkisizleştirir.
local function Escape(s)
    return (s:gsub("|", "||"))
end

TF.Encode, TF.Clean, TF.Utf8Cut, TF.Escape, TF.MAX_PAYLOAD = Encode, Clean, Utf8Cut, Escape, MAX_PAYLOAD
TF.LONG_LIMIT = LONG_LIMIT

--------------------------------------------------------------------------------------------
-- Piksel karesi
--------------------------------------------------------------------------------------------
local bridge = CreateFrame("Frame", "TranslateForeverBridge", UIParent)
bridge:SetFrameStrata("TOOLTIP")
bridge:SetFrameLevel(9000)                          -- başka eklentilerin ipucu ve pencereleri kareyi örtmesin
bridge:Hide()

local textures = {}
local queue = {}
local remaining = 0
local seq = 0
TF.activeKind = nil

-- Kareyi, UI ölçeği ne olursa olsun 1 birim = 1 fiziksel piksel olacak şekilde yerleştirir.
local function Layout()
    local _, height = GetPhysicalScreenSize()
    if not height or height <= 0 then return end
    local scale = (768 / height) / UIParent:GetEffectiveScale()
    bridge:SetScale(scale)
    bridge:ClearAllPoints()
    bridge:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
end

local function Texture(owner, list, i, cols, size, relayout)
    local tex = list[i]
    if not tex then
        tex = owner:CreateTexture(nil, "ARTWORK")
        if tex.SetSnapToPixelGrid then tex:SetSnapToPixelGrid(false) end
        if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
        tex:SetSize(size, size)
        list[i] = tex
        relayout = true
    end
    if relayout then
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", owner, "TOPLEFT", ((i - 1) % cols) * size, -math.floor((i - 1) / cols) * size)
    end
    return tex
end

local function Paint(owner, list, cells, cols, size)
    local rows = math.ceil(#cells / cols)
    local total = rows * cols
    local relayout = list.cols ~= cols          -- pencere genişliği değişti: hücreler yeniden dizilir
    list.cols = cols
    owner:SetSize(cols * size, rows * size)
    for i = 1, total do
        local v = cells[i] or 0
        local tex = Texture(owner, list, i, cols, size, relayout)
        tex:SetColorTexture(v >= 4 and 1 or 0, v % 4 >= 2 and 1 or 0, v % 2, 1)
        tex:Show()
    end
    for i = total + 1, #list do list[i]:Hide() end
end

local function ShowNext()
    local item = table.remove(queue, 1)
    while item and TF.InCombat() and TF.KeyboardKind(item.kind) do
        item = table.remove(queue, 1)
    end
    if not item then
        TF.activeKind = nil
        TF.activePrivate = nil
        bridge:Hide()
        return
    end
    TF.activeKind = item.kind
    TF.activePrivate = item.private
    Paint(bridge, textures, item.cells, COLS, CELL)
    remaining = item.hold
    bridge:Show()
    bridge:Raise()
end

bridge:SetScript("OnUpdate", function(_, elapsed)
    remaining = remaining - elapsed
    if TF.activeKind == KIND_GRANT and TF.CheckAutoGrant then
        TF.CheckAutoGrant(remaining <= 0)
    elseif remaining <= 0 then
        ShowNext()
    end
end)

-- hold verilirse (tanılama karesi) kare o kadar, yoksa HOLD kadar ekranda kalır.
local function SendToApp(kind, payload, hold, private)
    if TF.InCombat() and TF.KeyboardKind(kind) then return false end
    -- Only non-personal diagnostics, language codes and window controls may pass
    -- without consent. All user text (including ready lines) is gated.
    if not OnlineAllowed() and kind ~= KIND_PING and kind ~= KIND_APP_TOGGLE
        and kind ~= KIND_LANGS then return false end
    seq = seq % 255 + 1
    queue[#queue + 1] = { kind = kind, cells = Encode(kind, seq, Utf8Cut(payload, MAX_PAYLOAD)), hold = hold or HOLD, private = private }
    if not bridge:IsShown() then
        Layout()
        ShowNext()
    end
    return true
end

-- Bir karenin en çok ne kadar ekranda kalacağı (istek bekleme süreleri için).
local function FrameTime()
    return HOLD
end

-- Tek kareye sığmayan isteği UTF-8 karakterlerini bölmeden parçalara ayırıp sırayla gösterir.
-- Her parça "no\nsıra\ntoplam\nparça" biçimindedir; parça sayısını döndürür.
local function SendLong(id, payload)
    local size = MAX_PAYLOAD - 16                    -- "no\nsıra\ntoplam\n" başlığına yer kalsın
    local parts, i = {}, 1
    while i <= #payload do
        local piece = Utf8Cut(payload:sub(i), size)
        if piece == "" then break end
        parts[#parts + 1] = piece
        i = i + #piece
    end
    for n, piece in ipairs(parts) do
        SendToApp(KIND_PART, id .. "\n" .. n .. "\n" .. #parts .. "\n" .. piece)
    end
    return #parts
end

--------------------------------------------------------------------------------------------
-- Yardımcılar
--------------------------------------------------------------------------------------------
local playerGUID

-- Arayüz (UI.lua) bu olayları dinler: "original", "translation", "bridge", "settings", "replies", "notify".
local listeners = {}
function TF.On(event, fn)
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], fn)
end
local function Fire(event, ...)
    for _, fn in ipairs(listeners[event] or {}) do fn(...) end
end

local function PrintChat(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff5fb4d6AutoTranslate Forever:|r " .. msg)
end

-- Bilgi ve uyarılar sohbeti kaydırmasın diye ekranın üstünde kısa süre görünen bildirimle verilir.
local function Print(msg)
    if listeners.notify then Fire("notify", msg) else PrintChat(msg) end
end
TF.Print = Print

-- Eklentinin kendi hataları oyunda görünmez; yakalanıp kaydedilir (TranslateForeverDB.errors) ve
-- bildirimle gösterilir. fallback: hata olursa döndürülecek değer.
local function Safe(fn, fallback)
    return function(...)
        local results = { pcall(fn, ...) }
        if results[1] then return unpack(results, 2) end
        local message = tostring(results[2])
        if TF.rethrow then error(message, 0) end          -- testlerde hata gizlenmez
        if DB then
            DB.errors = DB.errors or {}
            table.insert(DB.errors, 1, (date and date("%H:%M:%S ") or "") .. message)
            DB.errors[21] = nil
        end
        Print(T("|cffdd6666Hata:|r ") .. message:gsub("|", "||"))
        return fallback
    end
end
TF.Safe = Safe

local function IsSecret(v)
    return type(issecretvalue) == "function" and issecretvalue(v)
end

local function CharCount(s)
    return strlenutf8 and strlenutf8(s) or #s
end

-- Guild and officer chat remain native: never enqueue them for translation.
local function IsGuildChat(kind)
    return kind == "GUILD" or kind == "OFFICER"
        or kind == "CHAT_MSG_GUILD" or kind == "CHAT_MSG_OFFICER"
end

local LABELS = {
    SAY = "Say", YELL = "Yell", EMOTE = "Emote", WHISPER = "Whisper", BN_WHISPER = "BNet",
    PARTY = "Party", PARTY_LEADER = "Party", RAID = "Raid", RAID_LEADER = "Raid",
    RAID_WARNING = "Raid Warning", INSTANCE_CHAT = "Instance", INSTANCE_CHAT_LEADER = "Instance",
    GUILD = "Guild", OFFICER = "Officer", CHANNEL = "Channel",
}

--------------------------------------------------------------------------------------------
-- Geri dönüş kanalı: uygulama çeviriyi gizli alıcı kutusuna yapıştırır
--------------------------------------------------------------------------------------------
local receiver = CreateFrame("EditBox", "TranslateForeverReceiver", UIParent)
receiver:SetSize(10, 10)
receiver:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
receiver:SetAlpha(0)
receiver:SetAutoFocus(false)
receiver:EnableMouse(false)
receiver:SetFontObject(ChatFontNormal)
receiver:SetMaxLetters(0)
receiver:Hide()

local pending, pendingCount, lastRequest = {}, 0, 0
local appDownAt             -- uygulamanın yanıt vermediği an; APP_RETRY boyunca yeniden denenmez

-- Masaüstü köprüsü (TranslateForever.exe) çalışmıyorsa eklenti çeviri yapamaz ve sohbete yazamaz.
-- Bunu kullanıcıya açıkça söyleriz: ilk seferde (ve NOTICE_GAP'te bir) indirme adresiyle birlikte.
local DOWNLOAD_URL = "ATF_DOWNLOAD_PAGE"
local NOTICE_GAP = 300
local noticeAt

local function BridgeKnownDown()
    return appDownAt ~= nil and GetTime() - appDownAt < APP_RETRY
end
TF.BridgeKnownDown = function() return BridgeKnownDown() end

local aliveAt                     -- köprünün en son yanıt verdiği an; yanıt vermediği görülünce silinir

local function BridgeDown()
    appDownAt = GetTime()
    aliveAt = nil                 -- yeniden yanıt verene kadar kendiliğinden istek gönderilmez (TF.BridgeAlive)
    Fire("bridge", false)
end

local function BridgeUp()
    appDownAt = nil
    aliveAt = GetTime()
    Fire("bridge", true)
end

-- short: uzun uyarı yakın zamanda gösterildiyse onun yerine verilecek kısa bildirim.
local function BridgeNotice(short)
    local now = GetTime()
    if not noticeAt or now - noticeAt > NOTICE_GAP then
        noticeAt = now
        Print(T("|cffdd6666Masaüstü programı yanıt vermiyor.|r Çeviri ve hazır mesajlar için bilgisayarda TranslateForever.exe çalışıyor olmalı ve penceresi oyunun sol üst köşesini örtmemeli. İndirme: ")
            .. T(DOWNLOAD_URL))
    elseif short then
        Print(short)
    end
end

-- Çevrimdışı çeviri (Offline.lua, eklentinin içindeki sözlük): "her zaman çevrimdışı" seçiliyse ya da
-- köprü yanıt vermiyorsa kullanılır. Diller DB.offlineMy (benim dilim) ve DB.offlineGame (oyun dili).
local function OfflineAlways() return not OnlineAllowed() or (DB and DB.offlineAlways and true or false) end
local function UseOffline() return OfflineAlways() or BridgeKnownDown() end
TF.UseOffline = UseOffline

-- Köprü bu oturumda yanıt verdi ve şu an kapalı bilinmiyor. Kullanıcının tıklamadığı (kendiliğinden) istekler
-- yalnızca o zaman gönderilir: programı kullanmayan oyuncu boşuna bekletilmez, uyarı da görmez.
function TF.BridgeAlive()
    return aliveAt ~= nil and not UseOffline()
end

-- Benim dilimden oyun diline: çeviri ve kapsama (0-1); sözlükte hiçbir şey yoksa nil.
-- Gelen çeviri cümle olarak kullanılabilir mi, Offline.Whole söyler; kullanılamazsa yalnızca tanınan
-- sözcüklerin anlamları gösterilir. Giden mesajda ayrıca sözcüklerin en az OUTGOING_FULL'u tanınmalıdır:
-- kendi mesajınızdaki bilinmeyen sözcük çoğunlukla bir ad değil, sözlükte olmayan bir sözcüktür
-- ("kılıç satan var mı" -> "anyone selling kılıç" gönderilmez, mesaj yazıldığı gibi gider).
local OUTGOING_FULL = 0.8
local function OfflineToGame(text)
    if not (TF.Offline and DB) then return nil, 0 end
    return TF.Offline.Translate(text, DB.offlineMy, DB.offlineGame)
end
TF.OfflineToGame = OfflineToGame

-- Köprü açıkken de servise sorulmayan iki yol (anında gelir, çeviri servisi ve token harcanmaz):
--   1. Sözlük cümlesi: sözlüğün baştan sona tanıdığı kısa mesaj ("selam", "need tank for sm", "ty"),
--      Offline.Translate'in son dönüşü. Dil sözlükte yoksa bu yol kullanılmaz.
--   2. Çeviri belleği: köprünün yaptığı kısa çeviriler hesap genelinde saklanır (DB.memory); aynı mesaj
--      yeniden yazılınca ya da başka satırda tıklanınca buradan gelir. Bağlantı içeren ya da uzun mesaj
--      saklanmaz.
-- Gelen mesajın hedefi köprünün bildirdiği "kendi dilim"dir (DB.bridgeMy). Giden mesajda ikisi yalnızca
-- ProgramFollows() iken kullanılır: diller eklentide seçildi ve köprü onlara uyuyor, yani oyun dili
-- bilinir. Önceden oyun dilini yalnızca köprü biliyordu; programda Rusça seçiliyken sözlük "selam"ı
-- eklentinin dilinde, İngilizce gönderiyordu.
local function ProgramFollows()
    return DB ~= nil and DB.languagesSet == true and DB.bridgeFollows == true
end

local function MyLanguage()
    if not (TF.Offline and DB) then return nil end
    local my = DB.bridgeMy or DB.offlineMy
    return TF.Offline.IS_LANG[my] and my or nil
end

local function PhraseToMine(text)
    local my = MyLanguage()
    if not my then return nil end
    local result, _, _, _, _, _, phrase = TF.Offline.Incoming(text, my)
    if result and phrase then return result end
    return nil
end

local MEMORY_MAX, MEMORY_TEXT = 600, 120     -- en fazla bu kadar çeviri; en fazla bu kadar baytlık mesaj

-- Yalnızca A-Z küçültülür: string.lower sistemin diline göre UTF-8 baytlarını bozabilir ("ı" -> geçersiz)
local function LowerAscii(text)
    return (text:gsub("[A-Z]", string.lower))
end

local function MemoryKey(direction, text)
    if not DB or type(text) ~= "string" or #text > MEMORY_TEXT or text:find("|", 1, true) then return nil end
    local plain = LowerAscii(text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "))
    if plain == "" then return nil end
    -- Giden çevirinin dili, köprü eklentinin dillerine uyuyorsa bilinir: anahtarda iki dil de durur
    -- ("out:tr>ru:selam"). Yoksa yalnızca kendi dilim (dili bilinmeyen eski kayıtlar gibi).
    local langs = DB.bridgeMy or ""
    if direction == "out" and ProgramFollows() then langs = DB.offlineMy .. ">" .. DB.offlineGame end
    return direction .. ":" .. langs .. ":" .. plain
end

local function MemoryGet(direction, text)
    local key = MemoryKey(direction, text)
    local memory = DB and DB.memory
    if not key or type(memory) ~= "table" or type(memory.entries) ~= "table" then return nil end
    return memory.entries[key]
end

-- direction: "in" (gelen mesaj, kendi dilime) ya da "out" (giden mesaj, oyun diline)
local function MemoryPut(direction, text, result)
    local key = MemoryKey(direction, text)
    if not key or type(result) ~= "string" or not result:find("%S") or #result > 255 then return end
    local memory = DB.memory
    if type(memory) ~= "table" or type(memory.entries) ~= "table" or type(memory.order) ~= "table" then
        memory = { entries = {}, order = {} }
        DB.memory = memory
    end
    if memory.entries[key] == nil then
        memory.order[#memory.order + 1] = key
        while #memory.order > MEMORY_MAX do                -- en eskisi çıkar
            memory.entries[table.remove(memory.order, 1)] = nil
        end
        memory.entries[key] = result
        Fire("memory")
        return
    end
    memory.entries[key] = result
end

-- Giden mesajın servise sorulmadan çevirisi (bellekten ya da sözlük cümlesi); yoksa nil.
local function OutgoingShortcut(text)
    if not (TF.Offline and ProgramFollows()) then return nil end
    local known = MemoryGet("out", text)
    if known then return known end
    if DB.offlineMy == DB.offlineGame then return nil end
    local result, _, _, _, _, phrase = TF.Offline.Translate(text, DB.offlineMy, DB.offlineGame)   -- sözlükte yoksa nil
    if result and phrase then return result end
    return nil
end

function TF.MemoryCount()
    local memory = DB and DB.memory
    return (type(memory) == "table" and type(memory.order) == "table") and #memory.order or 0
end

function TF.ClearMemory()
    local removed = TF.MemoryCount()
    if DB then DB.memory = nil end
    Fire("settings")
    return removed
end

-- Bellekteki çeviriler kendi sözlüğüne eklenir (DB.userPhrases): masaüstü programı kapalıyken de
-- çevrilir, Sözlük penceresinde görünür, bellek temizlense de kalır. Dil: giden mesajda kaynak benim
-- dilim, çevirinin dili tahmin edilir (bulunamazsa sözlüğün oyun dili); gelen mesajda tersi.
-- Döner: yeni eklenen sayısı.
function TF.AddMemoryToDictionary()
    local Offline = TF.Offline
    local memory = DB and DB.memory
    if not Offline or type(memory) ~= "table" or type(memory.entries) ~= "table" then return 0 end
    if type(DB.userPhrases) ~= "table" then DB.userPhrases = {} end
    local list, have = DB.userPhrases, {}
    for _, item in ipairs(list) do
        for lang, text in pairs(item) do
            if type(text) == "string" then have[lang .. ":" .. LowerAscii(text)] = true end
        end
    end
    local game, added = DB.offlineGame, 0
    for _, key in ipairs(memory.order or {}) do
        local direction, langs, source = key:match("^(%a+):([^:]*):(.*)$")
        local mine, theirs = (langs or ""):match("^([^>]*)>?(.*)$")   -- "tr" ya da "tr>ru" (oyun dili biliniyordu)
        local result = memory.entries[key]
        if mine == "" then mine = DB.offlineMy end     -- köprünün dili bilinmiyordu: eklentinin "benim dilim"i
        local from, to
        if not Offline.IS_LANG[mine] then             -- köprünün dili sözlükte yok: eklenmez
            direction = nil
        elseif direction == "out" then
            from, to = mine, (theirs ~= "" and theirs) or Offline.Detect(result, game) or game
            if to == from then to = game end
        elseif direction == "in" then
            from, to = Offline.Detect(source, game) or game, mine
            if from == to then from = game end
        end
        local usable = from and to and from ~= to and Offline.IS_LANG[from] and Offline.IS_LANG[to]
            and type(result) == "string" and not (source .. result):find("[%%|]")
        if usable and not have[from .. ":" .. source] then
            have[from .. ":" .. source] = true
            list[#list + 1] = { [from] = source, [to] = result }
            added = added + 1
        end
    end
    if added > 0 then
        Offline.SetUserPhrases(list)
        Fire("settings")
    end
    return added
end

function TF.UserPhraseCount()
    return (DB and type(DB.userPhrases) == "table") and #DB.userPhrases or 0
end

-- Çeviri dilleri: masaüstü programındakilerin aynısı, aynı sırada (app/translator.py LANGUAGES; test
-- karşılaştırır). { kod, Türkçe adı, İngilizce adı }. Çevrimdışı sözlük bunların sekizini bilir
-- (Offline.LANGS); ötekiler yalnızca masaüstü programıyla çevrilir.
local LANGUAGES = {
    { "tr", "Türkçe", "Turkish" }, { "en", "İngilizce", "English" }, { "de", "Almanca", "German" },
    { "fr", "Fransızca", "French" }, { "es", "İspanyolca", "Spanish" }, { "pt", "Portekizce", "Portuguese" },
    { "it", "İtalyanca", "Italian" }, { "ru", "Rusça", "Russian" }, { "pl", "Lehçe", "Polish" },
    { "nl", "Felemenkçe", "Dutch" }, { "sv", "İsveççe", "Swedish" }, { "da", "Danca", "Danish" },
    { "no", "Norveççe", "Norwegian" }, { "fi", "Fince", "Finnish" }, { "cs", "Çekçe", "Czech" },
    { "hu", "Macarca", "Hungarian" }, { "ro", "Rumence", "Romanian" }, { "bg", "Bulgarca", "Bulgarian" },
    { "el", "Yunanca", "Greek" }, { "uk", "Ukraynaca", "Ukrainian" }, { "sr", "Sırpça", "Serbian" },
    { "hr", "Hırvatça", "Croatian" }, { "az", "Azerice", "Azerbaijani" }, { "kk", "Kazakça", "Kazakh" },
    { "ar", "Arapça", "Arabic" }, { "fa", "Farsça", "Persian" }, { "he", "İbranice", "Hebrew" },
    { "hi", "Hintçe", "Hindi" }, { "id", "Endonezce", "Indonesian" }, { "vi", "Vietnamca", "Vietnamese" },
    { "th", "Tayca", "Thai" }, { "zh-CN", "Çince (Basitleştirilmiş)", "Simplified Chinese" },
    { "zh-TW", "Çince (Geleneksel)", "Traditional Chinese" }, { "ja", "Japonca", "Japanese" },
    { "ko", "Korece", "Korean" },
}
TF.LANGUAGES = {}                                -- kodlar, sırayla (dil listesi düğmeleri)
local LANGUAGE_BY_CODE = {}
for _, language in ipairs(LANGUAGES) do
    TF.LANGUAGES[#TF.LANGUAGES + 1] = language[1]
    LANGUAGE_BY_CODE[language[1]] = language
end

function TF.IsLanguage(code) return LANGUAGE_BY_CODE[code] ~= nil end

function TF.LanguageName(code)
    local language = LANGUAGE_BY_CODE[code]
    if not language then return tostring(code) end
    if DB and DB.uiLanguage == "es" then
        local spanish = {
            tr="Turco", en="Inglés", de="Alemán", fr="Francés", es="Español",
            pt="Portugués", it="Italiano", ru="Ruso", pl="Polaco", nl="Neerlandés",
            sv="Sueco", da="Danés", no="Noruego", fi="Finés", cs="Checo", hu="Húngaro",
            ro="Rumano", bg="Búlgaro", el="Griego", uk="Ucraniano", sr="Serbio", hr="Croata",
            az="Azerí", kk="Kazajo", ar="Árabe", fa="Persa", he="Hebreo", hi="Hindi",
            id="Indonesio", vi="Vietnamita", th="Tailandés", ["zh-CN"]="Chino simplificado",
            ["zh-TW"]="Chino tradicional", ja="Japonés", ko="Coreano",
        }
        return spanish[code] or language[3]
    end
    return (DB and DB.uiLanguage == "en") and language[3] or language[2]
end

-- Yazılan dil kodunu tanır, büyük/küçük harf fark etmez ("zh-cn" -> "zh-CN"). Bilinmiyorsa nil.
function TF.LanguageCode(text)
    if type(text) ~= "string" then return nil end
    local wanted = LowerAscii(text)
    for _, code in ipairs(TF.LANGUAGES) do
        if LowerAscii(code) == wanted then return code end
    end
    return nil
end

--------------------------------------------------------------------------------------------
-- Diller eklentide seçilir; masaüstü programı onlara uyar
--------------------------------------------------------------------------------------------
-- DB.offlineMy (benim dilim) ve DB.offlineGame (oyun dili), programın 35 dilinden biridir. (Adları
-- eskidir: önceden yalnızca çevrimdışı sözlüğün diliydiler, programın dilleri kendi Ayarlar'ındaydı.)
-- DB.languagesSet: diller eklentide seçildi ya da ilk kez programdan alındı. O zamandan sonra eklenti
--   onları programa gönderir (KIND_LANGS: girişte, değişince, program yanlış bildirince) ve program
--   kendi ayarını buna göre düzeltir.
-- DB.bridgeFollows: son yanıtı dilleri yazan yeni program verdi. Eski program gönderilen dilleri
--   bilmez, kendi Ayarlar'ındakini kullanır.
local languagesAgainAt, languagesResentAt, oldProgramNoted

local function LanguagesPayload() return DB.offlineMy .. "\n" .. DB.offlineGame end

-- again: kare kaçırılmasın diye RETRY_AT sonra bir kez daha (o anki dillerle) gösterilir.
local function SendLanguages(again)
    if not (DB and DB.languagesSet) then return end
    SendToApp(KIND_LANGS, LanguagesPayload(), OUT_HOLD)
    if not again then return end
    local at = GetTime()
    languagesAgainAt = at
    C_Timer.After(RETRY_AT, function()
        if languagesAgainAt == at then SendToApp(KIND_LANGS, LanguagesPayload(), OUT_HOLD) end
    end)
end

-- Benim dilim ve oyun dilini seçer (nil olan değişmez). Döner: true ya da (dil tanınmadıysa) false.
function TF.SetLanguages(my, game)
    if not DB then return false end
    my, game = my or DB.offlineMy, game or DB.offlineGame
    if not (TF.IsLanguage(my) and TF.IsLanguage(game)) then return false end
    DB.offlineMy, DB.offlineGame, DB.languagesSet = my, game, true
    -- Program yeni dile geçer: sohbet etiketi ([BG]), görev dili ve bellek de hemen. Program eskiyse
    -- (dilleri bilmiyorsa) ilk yanıtı kendi dilini bildirir ve bu yeniden düzelir.
    DB.bridgeMy = my
    SendLanguages(true)
    Fire("settings")
    return true
end

-- Yanıttaki diller: "[[TF:12L:tr>ru]]" (game boşsa yanıtı eski program verdi ya da dil yazılmadı).
local function ProgramLanguages(my, game)
    if game == "" then
        if my == "" then return end                     -- dil yazılmayan yanıt: bilgi yok
        DB.bridgeFollows = false
        if DB.languagesSet and not oldProgramNoted then
            oldProgramNoted = true
            Print(T("Masaüstü programı eski sürüm: oyunda seçtiğiniz dilleri bilmiyor, kendi Ayarlar'ındakini kullanıyor. Güncelleyin: ")
                .. T(DOWNLOAD_URL))
        end
        return
    end
    DB.bridgeFollows = true
    if not DB.languagesSet then
        -- Önceki sürümlerde diller masaüstü programında seçiliyordu: ilk yanıtta oradakiler alınır.
        if TF.IsLanguage(my) and TF.IsLanguage(game) then
            DB.offlineMy, DB.offlineGame, DB.languagesSet = my, game, true
            Print(T("Diller masaüstü programından alındı: ") .. TF.LanguageName(my) .. " > " .. TF.LanguageName(game)
                .. T(". Artık oyunda seçilir: TranslateForever penceresi > Ayarlar."))
            Fire("settings")
        end
        return
    end
    if my ~= DB.offlineMy or game ~= DB.offlineGame then
        -- Program gönderilen kareyi kaçırdı ya da dil kendi penceresinden değiştirildi: oyundaki seçim geçerlidir.
        local now = GetTime()
        if not languagesResentAt or now - languagesResentAt > 10 then
            languagesResentAt = now
            SendLanguages()
        end
    end
end

local LOCALES = { trTR = "tr", deDE = "de", frFR = "fr", esES = "es", esMX = "es", itIT = "it", ptBR = "pt",
                  ptPT = "pt", ruRU = "ru", koKR = "ko", zhCN = "zh-CN", zhTW = "zh-TW" }
local function LocaleLanguage()
    local locale = type(GetLocale) == "function" and GetLocale() or ""
    return LOCALES[locale] or "en"
end

local function ReleaseReceiver()
    if pendingCount > 0 or TF.autoGrant then return end
    receiver:SetText("")
    receiver:ClearFocus()
    receiver:Hide()
end

-- why: yanıt gelmediyse nedeni; "nobridge" = köprü hiç yanıt vermedi (kullanıcıya zaten söylendi).
local function Resolve(id, result, why)
    local callback = pending[id]
    if not callback then return false end
    pending[id] = nil
    pendingCount = pendingCount - 1
    ReleaseReceiver()
    if why then callback(result, why) else callback(result) end
    return true
end

-- "[[TF:12]]çeviri", "[[TF:12:ru]]çeviri" ya da "[[TF:12L:tr>ru]]çeviri" biçimindeki yanıtı bekleyen isteğe
-- teslim eder ("L": eklenti iki dili de istedi; yeni köprü "kendi dilim>oyun dili" yazar, eskisi yalnızca
-- kendi dilimi). Kendi dilim gelen mesajlardaki etikette görünür ([RU] gibi).
-- Artık beklenmeyen bir isteğin yanıtı (yinelenen kareyi eski bir köprü ikinci kez çevirdiyse) yok
-- sayılır: yanıt olduğu için true döner, bekleyen başka istekler iptal edilmez.
local function HandleReturn(text)
    local id, lang, game, flag, result = text:match("%[%[TF:(%d+)L?:?([%a%-]*)>?([%a%-]*)(:?s?)%]%](.*)$")
    if not id then return false end
    if lang ~= "" and DB then DB.bridgeMy = lang end
    if DB then ProgramLanguages(lang, game) end
    BridgeUp()
    Resolve(tonumber(id), result)
    return true
end

local function CancelAll(why)
    local ids = {}
    for id in pairs(pending) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do Safe(Resolve)(id, nil, why) end
end

receiver:SetScript("OnEnterPressed", Safe(function(self)
    local text = self:GetText()
    self:SetText("")
    if TF.HandleAutoReturn and TF.HandleAutoReturn(text) then return end
    if TF.autoGrant and TF.CancelAutoGrant then TF.CancelAutoGrant() end
    if not HandleReturn(text) then CancelAll() end      -- kullanıcı Enter'a bastı: beklemeyi bırak
end))
receiver:SetScript("OnEscapePressed", function()
    if TF.CancelAutoGrant then TF.CancelAutoGrant() end
    CancelAll()
end)
receiver:SetScript("OnKeyDown", function(_, key)
    if not TF.autoGrant then return end
    -- Allow only the bridge's Ctrl+A, Ctrl+V and Enter sequence. Ordinary
    -- movement/typing immediately withdraws the visible authorization.
    local ctrl = IsControlKeyDown and IsControlKeyDown()
    if key == "ENTER" or key == "LCTRL" or key == "RCTRL" or key == "CTRL" or
        (ctrl and (key == "A" or key == "V")) then return end
    if TF.CancelAutoGrant then TF.CancelAutoGrant() end
end)
receiver:SetScript("OnEditFocusLost", function()
    if TF.autoGrant and TF.CancelAutoGrant then TF.CancelAutoGrant() end
end)
receiver:SetScript("OnTextChanged", function(self, userInput)
    if not userInput then return end                    -- klavyeden yazılan tek harfler yutulur
    local text = self:GetText()
    if TF.autoGrant and not IsSecret(text) and type(text) == "string" and text ~= ""
        and not text:find("[[TFA:", 1, true) then
        TF.CancelAutoGrant()
        return
    end
    if not IsSecret(text) and type(text) == "string" and text ~= "" and CharCount(text) <= 1 then self:SetText("") end
end)

-- Çeviriyi oyuna geri almak şu an mümkün mü? (Klavye odağını kısa süre alıcı kutusu tutar.)
-- Olmuyorsa ikinci değer nedenini söyler; köprü az önce yanıt vermediyse üçüncü değer "down" olur.
local function CanReturn()
    if not (DB and DB.autosend) then return false, T("tuş gönderimi kapalı") end
    if TF.InCombat() then return false, T("savaştasınız"), "combat" end
    if pendingCount > 0 or TF.autoGrant or (TF.ChatPending and TF.ChatPending()) then return false, T("ATF_AUTO_BUSY"), "busy" end
    if BridgeKnownDown() then return false, T("köprü az önce yanıt vermedi"), "down" end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if IsSecret(focus) or (focus ~= nil and focus ~= receiver) then return false, T("bir yazı kutusu açık") end
    return true
end

-- Metni uygulamaya çevirtir; callback(çeviri) ya da zaman aşımında callback(nil) çağrılır.
-- target: "my" (kendi dilim), "game" (oyun dili) ya da "quest" (görev metni: kendi dilime; satır
-- sonları "<br>" olarak korunur, metin birkaç kareye bölünerek gönderilir). Kanal kullanılamıyorsa
-- false, neden ve (köprü az önce yanıt vermediyse) "down" döner.
function TF.Request(target, meta, text, callback)
    if not OnlineAllowed() then return false, T("ATF_CONSENT_REQUIRED"), "consent" end
    local ok, reason, code = CanReturn()
    if not ok then return false, reason, code end
    lastRequest = lastRequest % 9999 + 1
    local id = lastRequest
    pending[id] = callback
    pendingCount = pendingCount + 1
    local backlog = bridge:IsShown() and math.max(0, remaining) or 0
    for _, item in ipairs(queue) do backlog = backlog + item.hold end
    local wait = RETURN_WAIT
    local wid = id .. LANGS_FLAG                     -- yeni köprü yanıtta iki dili de yazar
    if target == "quest" then
        local parts = SendLong(id, wid .. "\nquest\n" .. Utf8Cut(meta, 90) .. "\n" .. Utf8Cut(text, LONG_LIMIT))
        wait = LONG_WAIT + parts * FrameTime()
    else
        -- "my:lang": eski köprü bunu "my" gibi okur; yenisi yanıtta dilin kodunu da yazar.
        local wire = target == "my" and "my:lang" or target
        local rest = "\n" .. Utf8Cut(text, 255)
        meta = Utf8Cut(meta, 90)
        SendToApp(KIND_REQUEST, wid .. "\n" .. wire .. "\n" .. meta .. rest, OUT_HOLD)
        -- Köprü kareyi kaçırdıysa (o an ekranın sol üstünü bir şey örttüyse) bir kez daha gösterilir:
        -- tek kaçan kare köprüyü bir dakikalığına "kapalı" saydırmasın. Köprü çeviriyi yapıştırmaya
        -- başladıysa (alıcıda yazı var) ya da alıcı odağı kaybettiyse yinelenmez. İşaretli kareyi
        -- köprü, ilkini zaten aldıysa atlar.
        C_Timer.After(backlog + RETRY_AT, function()
            if TF.InCombat() or not OnlineAllowed() or pending[id] ~= callback or not receiver:HasFocus() or receiver:GetText() ~= "" then return end
            SendToApp(KIND_REQUEST, wid .. "\n" .. wire .. "\n" .. RETRY_MARK .. meta .. rest, OUT_HOLD)
        end)
    end
    receiver:Show()
    receiver:SetText("")
    receiver:SetFocus()
    C_Timer.After(backlog + wait, function()
        if pending[id] == callback then
            if TF.InCombat() then
                Resolve(id, nil, "combat")
                return
            end
            -- Yanıt neden gelmedi? Alıcı kutusu odağı kaybettiyse ya da içinde yarım metin kaldıysa belli olur.
            local text = receiver:GetText()
            local focused = receiver:HasFocus()
            TF.returnDiag = T("alıcı odakta: ") .. (focused and T("evet") or T("hayır"))
                .. T(", alıcıdaki metin: ") .. (type(text) == "string" and #text or "?") .. T(" bayt")
            -- A user changing focus isn't evidence that the companion is down.
            local nobridge = focused and text == ""
            if nobridge then
                BridgeDown()
                BridgeNotice()
            end
            Resolve(id, nil, nobridge and "nobridge" or nil)
        end
    end)
    return true
end

--------------------------------------------------------------------------------------------
-- Gelen mesajlar: kendi dilimin kodunu gösteren bağlantı ([TR], [RU]...)
--------------------------------------------------------------------------------------------
local LINK_TYPE = "tforever"
-- Bağlantı "tforever:<oturum>:<satır>" biçimindedir. Satır numaraları her oturumda baştan başlar; sohbet
-- geçmişini saklayan istemci ya da eklentiler eski satırları yeniden gösterince eski bağlantı yeni bir
-- mesajla karışmasın diye oturum numarası da yazılır. Başka oturumun satırı bellekte değildir: metni
-- sohbet penceresindeki satırın kendisinden okunur.
local SESSION = tostring(math.floor((type(time) == "function" and time() or 0) % 1000000))
local MARKER = " |cff5fb4d6|H" .. LINK_TYPE .. ":" .. SESSION .. ":%d|h[%s]|h|r"
TF.LinkSession = SESSION

-- Etikette görünen dil: çevirinin yapılacağı "kendi dilim" ([TR], [RU], [DE]...). Köprü kullanılıyorsa
-- köprünün dili (oyunda seçilen ya da köprünün son yanıtta bildirdiği); çevrimdışı çeviride "benim dilim".
-- Sohbette önceden yazılmış satırların etiketi değişmez: etiket satır gelirken metne eklenir.
local function MyTag()
    local code = DB and ((not OfflineAlways() and DB.bridgeMy) or DB.offlineMy) or "tr"
    return (code:match("^%a+") or "tr"):upper()
end
TF.MyTag = MyTag
local STORE_LIMIT = 300

local store, order = {}, {}
local autoStats = {}
local function Stats(event)
    event = event or "OTHER"
    if not autoStats[event] then
        autoStats[event] = {seen=0, automatic=0, online=0, returned=0, localResult=0, desktop=0, failed=0, manual=0}
    end
    return autoStats[event]
end
function TF.AutoDiagnostic()
    local names = {"PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "WHISPER"}
    PrintChat(T("ATF_DIAG_HEADER"))
    for _, name in ipairs(names) do
        local d = Stats("CHAT_MSG_" .. name)
        PrintChat(name .. ": " ..
            T("ATF_DIAG_SEEN") .. "=" .. d.seen .. " / " ..
            T("ATF_DIAG_AUTO") .. "=" .. d.automatic .. " / " ..
            T("ATF_DIAG_ONLINE") .. "=" .. d.online .. " / " ..
            T("ATF_DIAG_RETURN") .. "=" .. d.returned .. " / " ..
            T("ATF_DIAG_LOCAL") .. "=" .. d.localResult .. " / " ..
            T("ATF_DIAG_DESKTOP") .. "=" .. d.desktop .. " / " ..
            T("ATF_DIAG_FAILED") .. "=" .. d.failed .. " / " ..
            T("ATF_DIAG_MANUAL") .. "=" .. d.manual)
    end
end

local function Remember(lineID, event, msg, author, channelName, foreign)
    local kind = event:sub(10)                       -- "CHAT_MSG_" sonrası
    local label = LABELS[kind] or kind
    if kind == "CHANNEL" and type(channelName) == "string" and channelName ~= "" then
        label = channelName
    end
    store[lineID] = {
        event = event,
        label = Utf8Cut(Clean(label), 40),
        author = Utf8Cut(Clean(type(author) == "string" and author or ""), 40),
        text = Utf8Cut(Clean(msg), 255),
        foreign = foreign,
        private = kind == "WHISPER",
    }
    order[#order + 1] = lineID
    if #order > STORE_LIMIT then store[table.remove(order, 1)] = nil end
end

-- Mesaj karakterin bilmediği bir oyun dilinde mi (karşı fraksiyonun Common ya da Orcish dili gibi)?
-- Öyleyse asıl sözcükler oyuna hiç gelmez, oyun yerine o dilin uydurma sözcüklerini gösterir
-- ("Aesire tiras majis..."); hiçbir servis bunu çeviremez. Döner: dilin adı ya da nil. Karakterin
-- bildiği diller, oyunun sohbet menüsündeki dil listesidir; liste henüz yoksa karar verilmez.
-- 0 numaralı dil (Universal) herkesçe anlaşılır.
local function UnknownLanguage(name, id)
    if type(name) ~= "string" or IsSecret(name) or name == "" then return nil end
    if IsSecret(id) or id == 0 or not (GetNumLanguages and GetLanguageByIndex) then return nil end
    local count = GetNumLanguages()
    if type(count) ~= "number" or count < 1 then return nil end
    for i = 1, count do
        local known, knownID = GetLanguageByIndex(i)
        if known == name or (type(id) == "number" and id > 0 and knownID == id) then return nil end
    end
    return name
end

-- Blizzard bu filtreyi yalnızca mesaj içeriği eklentilere açıkken çağırır.
local OnLinkClicked
local QueueAutomatic

-- Save the actual frame receiving the original message. A party chat in a
-- different tab must not silently send its translation to General.
local function VisibleFrame(frame)
    if type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return false end
    if type(frame.IsVisible) == "function" then
        local ok, visible = pcall(frame.IsVisible, frame)
        if ok then return visible and true or false end
    end
    return true
end
local function CaptureFrame(m, frame)
    if type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return end
    if not m.chatFrame or (not VisibleFrame(m.chatFrame) and VisibleFrame(frame)) then
        m.chatFrame = frame
    end
end

local function MessageFilter(chatFrame, event, msg, author, ...)
    if not DB or IsGuildChat(event) then return false end
    if IsSecret(msg) or IsSecret(author) or type(msg) ~= "string" or msg == "" then return false end
    local language, channelName, languageID = select(1, ...), select(2, ...), select(8, ...)
    local lineID, guid = select(9, ...), select(10, ...)
    if IsSecret(lineID) or IsSecret(guid) or IsSecret(channelName) then return false end
    if type(lineID) ~= "number" or lineID <= 0 then return false end
    if guid ~= nil and guid == playerGUID then return false end
    if OnlyLinks(msg) then return false end           -- yalnızca bağlantı: çevrilecek metin yok
    if not store[lineID] then
        Remember(lineID, event, msg, author, channelName, UnknownLanguage(language, languageID))
        Stats(event).seen = Stats(event).seen + 1
        CaptureFrame(store[lineID], chatFrame)
        if QueueAutomatic then QueueAutomatic(store[lineID]) end
    else
        CaptureFrame(store[lineID], chatFrame)
    end
    if DB.marker then
        return false, msg .. MARKER:format(lineID, MyTag()), author, ...
    end
    return false
end

-- Gelen mesajın çevrimdışı çevirisini sohbete yazar.
local function ShowOffline(m, chatFrame, quiet)
    if not TF.Offline then return end
    local my = DB.offlineMy
    if not TF.Offline.IS_LANG[my] then
        if not quiet then Print(TF.LanguageName(my) .. T(" çevrimdışı sözlükte yok; gelen mesajlar yalnızca masaüstü programıyla çevrilir.")) end
        return
    end
    local result, from, _, why, glosses, loose = TF.Offline.Incoming(m.text, my)
    local note = T("çevrimdışı")
    if result and not TF.Offline.Whole(loose) then
        -- Yarım çeviri yanlış anlaşılır: cümle yerine tanınan sözcüklerin anlamları gösterilir.
        local list = {}
        for _, pair in ipairs(glosses or {}) do list[#list + 1] = pair[1] .. " = " .. pair[2] end
        result = #list > 0 and table.concat(list, ", ") or nil
        note = T("çevrimdışı, sözcükler")
    end
    if not result then
        if not quiet then
            Print(why == "same" and T("Bu mesaj zaten sizin dilinizde görünüyor.")
                or T("Çevrimdışı sözlükte bu mesajın karşılığı yok."))
        end
        return
    end
    result = Escape(result)
    Fire("translation", m, result)
    local target = (type(chatFrame) == "table" and chatFrame.AddMessage) and chatFrame or DEFAULT_CHAT_FRAME
    target:AddMessage("|cff5fb4d6[" .. my:upper() .. "]|r |cffffd100" .. Escape(m.author) .. ":|r " .. result
        .. " |cff999999(" .. note .. " " .. from:upper() .. ">" .. my:upper() .. ")|r")
    return true
end

-- Gelen mesajın (köprünün, bellekteki ya da sözlükteki) çevirisini sohbete yazar. note: "bellek",
-- "sözlük" gibi kısa not (gri, parantez içinde).
local function ShowResult(m, result, chatFrame, note)
    result = Escape(result)
    Fire("translation", m, result)
    local target = (type(chatFrame) == "table" and chatFrame.AddMessage) and chatFrame or DEFAULT_CHAT_FRAME
    target:AddMessage("|cff5fb4d6[" .. MyTag() .. "]|r |cffffd100" .. Escape(m.author) .. ":|r " .. result
        .. (note and (" |cff999999(" .. note .. ")|r") or ""))
end

-- Sohbet satırından mesaj: yazanın adı oyuncu bağlantısından, metin ondan sonraki ": " işaretinden
-- sonrası (sondaki dil bağlantısı çıkarılır). Kanal türü oyuncu bağlantısında yazar.
local function ParseChatLine(line)
    line = line:gsub("%s*|c%x%x%x%x%x%x%x%x|H" .. LINK_TYPE .. ":[%d:]+|h.-|h|r", "")
    local _, stop, data, shown = line:find("|H%a*player:([^|]*)|h(.-)|h")
    local body = line:sub((stop or 0) + 1):match("^.-:%s(.*)$")
    if not body or not body:find("%S") then return nil end
    local kind = data and data:match("^[^:]*:[^:]*:([%u_]+)")
    -- Old hyperlinks must identify a supported channel; do not recover guild
    -- messages or ambiguous historical lines from the chat history.
    if not kind or IsGuildChat(kind) then return nil end
    kind = kind:gsub("^CHAT_MSG_", "")
    if kind ~= "PARTY" and kind ~= "PARTY_LEADER" and kind ~= "RAID" and kind ~= "RAID_LEADER"
        and kind ~= "RAID_WARNING" and kind ~= "WHISPER" then return nil end
    local author = shown and Clean(shown):gsub("^%[(.*)%]$", "%1") or ""
    return {
        label = Utf8Cut(LABELS[kind] or T("Sohbet"), 40),
        private = kind == "WHISPER",
        author = Utf8Cut(author, 40),
        text = Utf8Cut(Clean(body), 255),
    }
end

local function FromChatLine(chatFrame, needle)
    local frames = {}
    if type(chatFrame) == "table" then frames[1] = chatFrame end
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local f = _G["ChatFrame" .. i]
        if type(f) == "table" and f ~= chatFrame then frames[#frames + 1] = f end
    end
    for _, f in ipairs(frames) do
        if type(f.GetNumMessages) == "function" and type(f.GetMessageInfo) == "function" then
            local ok, count = pcall(f.GetNumMessages, f)
            for i = (ok and tonumber(count) or 0), 1, -1 do
                local found, line = pcall(f.GetMessageInfo, f, i)
                if found and type(line) == "string" and not IsSecret(line) and line:find(needle, 1, true) then
                    return ParseChatLine(line)
                end
            end
        end
    end
end

-- Automatic translation is prepared in Windows without keyboard input.
-- Only when idle outside combat may a short, visibly authorized return occur.
local function DesktopIncoming(m)
    -- Avoid growing the visual bridge queue indefinitely during a burst.
    if #queue >= 40 then return false end
    return SendToApp(KIND_INCOMING, m.label .. "\n" .. m.author .. "\n" .. m.text, nil, m.private)
end

do
local returns, returnTimer, serial, idleSince = {}, false, 0, nil
TF.returnQueue = returns
function TF.ResetAutoIdle() idleSince = nil end
local grantSession = SESSION .. tostring(math.floor(GetTime() * 1000))
local GRANT_HOLD = 0.55
local RETURN_POLL = 0.20
local PumpReturns

local function ScheduleReturns()
    if returnTimer or #returns == 0 then return end
    returnTimer = true
    C_Timer.After(RETURN_POLL, Safe(function()
        returnTimer = false
        PumpReturns()
    end))
end

local function Stationary()
    -- Fail safe if the client doesn't provide a readable movement speed.
    if TF.InCombat() or type(GetUnitSpeed) ~= "function" then return false end
    if type(IsPlayerMoving) == "function" then
        local okMove, moving = pcall(IsPlayerMoving)
        if not okMove or IsSecret(moving) or moving then return false end
    end
    local ok, speed = pcall(GetUnitSpeed, "player")
    return ok and not IsSecret(speed) and type(speed) == "number" and speed == 0
end

function TF.CancelAutoGrant()
    local item = TF.autoGrant
    if not item then return end
    TF.autoGrant = nil
    if TF.activeKind == KIND_GRANT then
        TF.activeKind, TF.activePrivate = nil, nil
        bridge:Hide()
        if #queue > 0 then ShowNext() end
    end
    ReleaseReceiver()
    item.nextAt = GetTime() + 4
    idleSince = nil
    ScheduleReturns()
end

function TF.CheckAutoGrant(expired)
    local item = TF.autoGrant
    if expired or not item or not Stationary() or not receiver:HasFocus()
        or not OnlineAllowed() or DB.offlineAlways or not DB.autosend
        or item.lang ~= DB.offlineMy
        or (item.message.private and not DB.onlineWhispers) then
        if item then TF.CancelAutoGrant() elseif TF.activeKind == KIND_GRANT then ShowNext() end
    end
end

function TF.HandleAutoReturn(text)
    if type(text) ~= "string" or not text:find("[[TFA:", 1, true) then return false end
    local token, result = text:match("^%[%[TFA:([%d%-]+)%]%](.*)$")
    local item = TF.autoGrant
    -- Stale or misplaced result markers are always consumed, never sent.
    if not token or not item or token ~= item.token or not Stationary()
        or not OnlineAllowed() or DB.offlineAlways or not DB.autosend
        or item.lang ~= DB.offlineMy
        or (item.message.private and not DB.onlineWhispers) then return true end
    local m = item.message
    m.autoState = "done"
    TF.CancelAutoGrant()
    if result ~= "" then
        if not m.private then MemoryPut("in", m.text, result) end
        Stats(m.event).returned = Stats(m.event).returned + 1
        BridgeUp()
        ShowResult(m, result, m.chatFrame)
    end
    return true
end

PumpReturns = function()
    local now = GetTime()
    for i = #returns, 1, -1 do
        local item = returns[i]
        if item ~= TF.autoGrant and (item.message.autoState ~= "prepared" or now - item.at > 75
            or item.attempts >= 3 or not OnlineAllowed() or DB.offlineAlways
            or item.lang ~= DB.offlineMy or not item.message.onlineAtArrival
            or (item.message.private and not DB.onlineWhispers)) then
            if item.message.autoState == "prepared" then item.message.autoState = "done" end
            table.remove(returns, i)
        end
    end
    if #returns == 0 then idleSince = nil return end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local idle = Stationary() and not IsSecret(focus) and focus == nil and pendingCount == 0
        and not (TF.ChatPending and TF.ChatPending()) and DB.autosend and not TF.autoGrant
    if not idle then
        idleSince = nil
    else
        idleSince = idleSince or now
        if now - idleSince >= 0.7 and #queue == 0 and not bridge:IsShown() then
            local item
            for _, candidate in ipairs(returns) do
                if now >= candidate.nextAt then item = candidate break end
            end
            if item then
                item.attempts = item.attempts + 1
                TF.autoGrant = item
                receiver:Show()
                receiver:SetText("")
                receiver:SetFocus()
                if not receiver:HasFocus() or not SendToApp(KIND_GRANT, item.token, GRANT_HOLD, item.message.private) then
                    TF.CancelAutoGrant()
                else
                    Stats(item.message.event).online = Stats(item.message.event).online + 1
                end
            end
        end
    end
    ScheduleReturns()
end

function TF.PrepareIncoming(m)
    if IsGuildChat(m.event) then return false end
    if #queue >= 40 then return false end
    serial = serial + 1
    local token = grantSession .. "-" .. serial
    local lang = DB.offlineMy or DB.bridgeMy or "es"
    local payload = token .. "\n" .. lang .. "\n" .. m.label .. "\n" .. m.author .. "\n" .. m.text
    if not SendToApp(KIND_PREPARE, payload, 0.65, m.private) then return false end
    if #returns >= 40 then
        local idx = returns[1] == TF.autoGrant and 2 or 1
        local old = table.remove(returns, idx)
        if old then old.message.autoState = "done" end
    end
    local delay = 2.5
    for _, q in ipairs(queue) do delay = delay + q.hold end
    returns[#returns+1] = {token=token, lang=lang, message=m, at=GetTime(), nextAt=GetTime()+delay, attempts=0}
    m.autoState = "prepared"
    ScheduleReturns()
    return true
end

end -- automatic return scope

local function TranslateIncoming(m, chatFrame, automatic)
    if IsGuildChat(m.event) then return true end
    local stats = Stats(m.event)
    local target = chatFrame or m.chatFrame
    local function Finish(status)
        if automatic then m.autoState = "done" end
        if status then Fire("translation", m, Escape(status)) end
        return true
    end
    if m.foreign then
        if not automatic then
            Print(T("Bu mesaj ") .. Escape(m.foreign)
                .. T(" dilinde. Karakteriniz bu dili bilmediği için oyun asıl yazıyı göstermiyor; çevrilemez."))
        end
        return Finish()
    end
    Fire("original", m)

    -- Cached and dictionary results need no keyboard or external provider.
    local localOnly = OfflineAlways() or (automatic and
        (not m.onlineAtArrival or (m.private and not DB.onlineWhispers)))
    if localOnly then
        if ShowOffline(m, target, automatic) then
            stats.localResult = stats.localResult + 1
            return Finish()
        end
        return Finish(T("ATF_AUTO_LOCAL"))
    end
    local known = MemoryGet("in", m.text)
    if known then
        ShowResult(m, known, target, T("bellek"))
        stats.localResult = stats.localResult + 1
        return Finish()
    end
    known = PhraseToMine(m.text)
    if known then
        ShowResult(m, known, target, T("sözlük"))
        stats.localResult = stats.localResult + 1
        return Finish()
    end

    if automatic then
        -- A complete local dictionary result is preferable to a delayed
        -- provider result. Partial word lists are not passed off as sentences.
        local my = MyLanguage()
        if my then
            local result, from, coverage, _, _, loose = TF.Offline.Incoming(m.text, my)
            if result and from ~= my and coverage == 1 and TF.Offline.Whole(loose) then
                ShowResult(m, result, target, T("sözlük"))
                stats.localResult = stats.localResult + 1
                return Finish()
            end
        end
        if TF.PrepareIncoming(m) then
            stats.desktop = stats.desktop + 1
            Fire("translation", m, Escape(T("ATF_AUTO_PREPARING")))
            return true
        end
        stats.failed = stats.failed + 1
        return Finish(T("ATF_AUTO_LOCAL"))
    end

    -- Only an intentional click on the language marker can request return
    -- into the game's chat frame. CanReturn still refuses combat/open drafts.
    local sent, reason, code = TF.Request("my", "[" .. m.label .. "] " .. m.author, m.text, function(result, why)
        if not result then
            stats.failed = stats.failed + 1
            if why == "consent" then return end
            if why == "combat" or why == "nobridge" then
                if why == "combat" and OnlineAllowed() and DesktopIncoming(m) then
                    stats.desktop = stats.desktop + 1
                else
                    ShowOffline(m, target)
                end
            else
                Print(T("Çeviri oyuna ulaşmadı. Masaüstü köprüsü açık mı? (Çeviri orada görünüyor olabilir.)"))
            end
            return
        end
        -- Avoid persisting the content of private incoming messages in SavedVariables.
        if not m.private then MemoryPut("in", m.text, result) end
        stats.returned = stats.returned + 1
        ShowResult(m, result, target)
    end)
    if sent then
        stats.online = stats.online + 1
    elseif code ~= "consent" then
        if code == "down" then
            ShowOffline(m, target)
            BridgeNotice()
        elseif DesktopIncoming(m) then
            stats.desktop = stats.desktop + 1
            Print(T("ATF_AUTO_DESKTOP"))
        else
            Print(reason or T("ATF_AUTO_LOCAL"))
        end
    end
    return true
end

OnLinkClicked = function(link, chatFrame)
    link = tostring(link)
    local session, lineID = link:match("^" .. LINK_TYPE .. ":(%d+):(%d+)")
    if not session then lineID = link:match("^" .. LINK_TYPE .. ":(%d+)") end   -- önceki sürümün bağlantısı
    lineID = tonumber(lineID)
    if not lineID then return false end
    local m = (session == nil or session == SESSION) and store[lineID] or nil
    if not m then m = FromChatLine(chatFrame, "|H" .. link .. "|h") end
    if not m then
        Print(T("Bu mesaj artık bellekte değil."))
        return true
    end
    Stats(m.event).manual = Stats(m.event).manual + 1
    if TF.autoGrant then TF.CancelAutoGrant() end
    if m.autoState == "waiting" or m.autoState == "prepared" then
        m.autoState = "manual"
    end
    return TranslateIncoming(m, chatFrame, false)
end

-- Schedule outside the chat filter so repeated firings for separate chat tabs
-- deduplicate. A bounded queue prevents raids from flooding the bridge.
local autoQueue, autoTimer = {}, false
local AUTO_LIMIT = 40
local AUTO_POLL = 0.30
local PumpAutomatic
local function SchedulePump(delay)
    if autoTimer or not C_Timer or not C_Timer.After then return end
    autoTimer = true
    C_Timer.After(delay, Safe(function()
        autoTimer = false
        PumpAutomatic()
    end))
end

PumpAutomatic = function()
    local item = table.remove(autoQueue, 1)
    if not item then return end
    local m = item.message
    if #autoQueue > 0 then SchedulePump(AUTO_POLL) end
    if m.autoState ~= "waiting" then return end
    m.autoState = "working"
    local stats = Stats(m.event)
    stats.automatic = stats.automatic + 1
    if not Safe(TranslateIncoming)(m, m.chatFrame, true) then
        m.autoState = "done"
        stats.failed = stats.failed + 1
    end
end

QueueAutomatic = function(m)
    if IsGuildChat(m.event) then return end
    if m.autoState then return end
    m.autoState = "waiting"
    m.onlineAtArrival = OnlineAllowed() and (not m.private or DB.onlineWhispers == true)
    if #autoQueue >= AUTO_LIMIT then
        local old = table.remove(autoQueue, 1).message
        if old.autoState == "waiting" then
            old.autoState = "done"
            Stats(old.event).failed = Stats(old.event).failed + 1
        end
    end
    autoQueue[#autoQueue + 1] = {message=m}
    SchedulePump(0.10)
end

local FILTER_EVENTS = {
    "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "WHISPER",
}

-- Battleground maçında, boss savaşında ve Mythic+ zindanında oyun sohbet mesajlarını eklentilerden
-- gizler (C_ChatInfo.InChatMessagingLockdown: mesajın yazısı "gizli değer" olur). Blizzard o sürede
-- eklentinin sohbet filtresini hiç çağırmaz; gelen mesajlarda dil bağlantısı olmaz, mesaj okunamaz ve
-- çevrilemez. Oyuncu eklentinin bozulduğunu sanmasın diye böyle ilk mesaj geldiğinde oturumda bir kez
-- açıklanır. Olay yalnızca mesajın geldiğini bildirmek için dinlenir; gizli yazıya dokunulmaz.
local function WatchHiddenChat()
    local told = false
    local watch = CreateFrame("Frame")
    for _, name in ipairs(FILTER_EVENTS) do watch:RegisterEvent("CHAT_MSG_" .. name) end
    watch:SetScript("OnEvent", Safe(function(self, _, msg)
        if told or not IsSecret(msg) or not (DB and DB.marker) then return end
        told = true
        self:UnregisterAllEvents()
        Print(T("Oyun şu an sohbet yazılarını eklentilerden gizliyor (battleground maçı ya da boss savaşı gibi). Bu sürede gelen mesajlarda ")
            .. "[" .. MyTag() .. "]" .. T(" bağlantısı olmaz ve mesajlar çevrilemez; maç ya da savaş bitince yeniden çalışır."))
    end))
end

local function SetupIncoming()
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if addFilter then
        local filter = Safe(MessageFilter, false)
        for _, name in ipairs(FILTER_EVENTS) do addFilter("CHAT_MSG_" .. name, filter) end
    end
    if type(issecretvalue) == "function" then WatchHiddenChat() end     -- Classic Era'da bu kısıtlama yok

    if LinkUtil and LinkUtil.RegisterLinkHandler then
        if not LinkUtil.IsLinkHandlerRegistered(LINK_TYPE) then
            LinkUtil.RegisterLinkHandler(LINK_TYPE, Safe(function(link, _, _, context)
                OnLinkClicked(link, type(context) == "table" and context.frame or nil)
            end))
        end
    elseif hooksecurefunc then
        hooksecurefunc("SetItemRef", function(link, _, _, chatFrame) OnLinkClicked(link, chatFrame) end)
    end
end

--------------------------------------------------------------------------------------------
-- Giden mesajlar: gönderilmeden yakala
--------------------------------------------------------------------------------------------
-- Eklentiler sohbete kendileri mesaj gönderemez (C_ChatInfo.AreOutgoingAddonChatMessagesRestricted).
-- Bu yüzden çeviriyi köprü yazar: Enter ile sohbet kutusunu açar, "/1 Hello" gibi kanal önekiyle
-- yapıştırır ve Enter'a basar. Kanalı oyunun kendi komut ayrıştırıcısı seçer.
local TRANSLATABLE = {
    SAY = true, YELL = true, EMOTE = true, WHISPER = true, BN_WHISPER = true, PARTY = true, RAID = true,
    RAID_WARNING = true, INSTANCE_CHAT = true, CHANNEL = true,
}
local SLASH = {
    SAY = "/s", YELL = "/y", EMOTE = "/e", PARTY = "/p", RAID = "/raid", RAID_WARNING = "/rw",
    INSTANCE_CHAT = "/i", GUILD = "/g", OFFICER = "/o",
}

local passUntil         -- bu ana kadar gönderilen ilk mesaj beklenen çeviridir: dokunulmaz
local passPrefix, passPrivate, recoverDraft
local passSource        -- köprüye çevirmesi için gönderilen mesaj (gelen çeviriyle belleğe yazılır)
local passText, passTextUntil   -- köprünün yazacağı hazır mesaj: birebir eşleşirse dokunulmaz
local pasteBox          -- "Sohbete yaz" ile doldurulan kutu: içindeki mesaj dokunulmadan gider
local hintShown

-- Köprünün sohbete yazacağı bir çeviri ya da hazır mesaj bekleniyor. O sırada kendiliğinden istek gönderilmez:
-- alıcı kutusu klavye odağını alırsa köprünün Enter'ı sohbet yerine ona gider.
function TF.ChatPending()
    return (passUntil ~= nil and GetTime() < passUntil) or passText ~= nil
end
local passSentAt

-- Kutunun kanalını seçen komut: "/p", "/1", "/w İsim". Bilinmiyorsa nil.
local function ChannelPrefix(box, chatType)
    if SLASH[chatType] then return SLASH[chatType] end
    if chatType == "WHISPER" then
        local name = box:GetAttribute("tellTarget")
        if IsSecret(name) or type(name) ~= "string" or name == "" or name:find("[%c|]") then return nil end
        local prefix = (name:find(" ", 1, true) and "/cw " or "/w ") .. name
        return #prefix <= 60 and prefix or nil
    elseif chatType == "CHANNEL" then
        local id = GetChannelName(box:GetAttribute("channelTarget") or 0)
        if type(id) == "number" and id > 0 then return "/" .. id end
    end
    return nil
end

-- Blizzard bu bildirimi, komutlar işlendikten sonra ve metin okunmadan hemen önce yollar;
-- kutuyu boşaltmak gönderimi iptal eder.
-- Çevrimdışı gönderim beklemesizdir: çeviri cümle olarak kullanılabiliyorsa (Offline.Whole) mesaj
-- çevirisiyle, değilse yazıldığı gibi gider (yarım yamalak bir karışım gönderilmez).
-- Çevrilemeyen mesaj yazıldığı gibi gider ve bildirilir ki kendi dilinizde gittiği fark edilsin.
-- Tanınmayan sözcüğü olmayan (yalnızca ad, sayı, bağlantı) ya da zaten oyun dilinde yazılmış
-- mesaj bildirilmez.
local alwaysHintShown              -- "her zaman çevrimdışı" hatırlatması oturumda bir kez
local function OfflineSend(box, text)
    local IS_LANG = TF.Offline.IS_LANG
    local missing = (not IS_LANG[DB.offlineMy] and DB.offlineMy) or (not IS_LANG[DB.offlineGame] and DB.offlineGame)
    if missing then                                   -- sözlük o dili bilmiyor: yazıldığı gibi gider
        Print(TF.LanguageName(missing) .. T(" çevrimdışı sözlükte yok; mesajınız yazıldığı gibi gönderildi."))
        return
    end
    local result, coverage, _, unknown, loose = OfflineToGame(text)
    if result and coverage >= OUTGOING_FULL and TF.Offline.Whole(loose) then
        box:SetText(result)                           -- oyun kutudakini gönderir
    elseif (unknown or 0) > 0 and TF.Offline.Detect(text, DB.offlineMy) ~= DB.offlineGame then
        Print(T("Çevrimdışı sözlükte karşılığı yok; mesajınız yazıldığı gibi gönderildi."))
        if OfflineAlways() and not alwaysHintShown then  -- masaüstü programı açıkken neden kullanılmadığı
            alwaysHintShown = true
            Print(T("\"Her zaman çevrimdışı çevir\" açık, masaüstü programı kullanılmıyor. Kapatmak için: /tf offline"))
        end
    end
end

-- Never reopen a chat box from a timeout. Recovery is an explicit user action
-- and preserves the original channel/whisper target.
local function RetainDraft(text, prefix)
    if not text then return end
    recoverDraft = (prefix and prefix .. " " or "") .. text
    Print(T("ATF_RECOVER_DRAFT"))
end

function TF.RecoverOutgoing()
    if not recoverDraft then Print(T("ATF_NO_DRAFT")); return end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if TF.InCombat() or IsSecret(focus) or focus ~= nil or TF.ChatPending() then
        Print(T("ATF_RECOVER_BUSY"))
        return
    end
    local text = recoverDraft
    recoverDraft = nil
    TF.PutInChat(text, true)
end

local function ClearPass()
    passUntil, passSource, passPrefix, passPrivate, passSentAt = nil, nil, nil, nil, nil
end

-- Kind 4 includes the exact channel command in the frame sent to Windows.
-- Do not retry unacknowledged sends automatically: they might already have
-- gone out, and a late retry could open chat while the player is moving.
local function SendAuto(text, label, prefix, private)
    if not SendToApp(KIND_OUTGOING_AUTO, Utf8Cut(label, 60) .. "\n" .. prefix .. "\n" .. Clean(text), OUT_HOLD) then
        RetainDraft(text, prefix)
        return
    end
    local deadline = GetTime() + TYPE_WAIT
    passUntil, passSource, passPrefix, passPrivate = deadline, text, prefix, private
    passSentAt = GetTime()
    C_Timer.After(TYPE_WAIT, function()
        if passUntil ~= deadline then return end
        ClearPass()
        RetainDraft(text, prefix)
    end)
end

local function OnPreSendText(_, box)
    if not (DB and box) then return end
    local text = box:GetText()
    if IsSecret(text) or type(text) ~= "string" or not text:find("%S") then return end
    local chatType = box:GetChatType()
    if IsSecret(chatType) then return end

    -- Alıcı kutusu için gelen yanıt yanlışlıkla sohbet kutusuna düştüyse asla sohbete gitmesin.
    local automaticMark = text:find("[[TFA:", 1, true)
    if automaticMark then
        local draft = text:sub(1, automaticMark - 1)
        box:SetText("")
        TF.HandleAutoReturn(text:sub(automaticMark))
        if draft:find("%S") then RetainDraft(draft, ChannelPrefix(box, chatType)) end
        return
    end
    local mark = text:find(RETURN_MARK, 1, true)
    if mark then
        local draft = text:sub(1, mark - 1)
        box:SetText("")
        HandleReturn(text:sub(mark))
        if draft:find("%S") then
            RetainDraft(draft, ChannelPrefix(box, chatType))
        end
        return
    end

    if passUntil and GetTime() >= passUntil then ClearPass() end
    local currentPrefix = ChannelPrefix(box, chatType)
    local sameDestination = currentPrefix == passPrefix or
        (currentPrefix and passPrefix and LowerAscii(currentPrefix) == LowerAscii(passPrefix))
    if passUntil and passPrivate and not sameDestination then
        box:SetText("")
        Print(T("ATF_WHISPER_TARGET_MISMATCH"))
        return
    end

    if text:sub(1, #RAW_MARK) == RAW_MARK then        -- masaüstü penceresinden yazılıp çevrilmiş mesaj
        box:SetText(text:sub(#RAW_MARK + 1))
        ClearPass()
        pasteBox = nil
        BridgeUp()
        return
    end
    if passText and text == passText then             -- köprünün yazdığı hazır mesaj
        local onTime = GetTime() < passTextUntil
        passText = nil
        if onTime then
            BridgeUp()
            return
        end
    end

    -- Zaten çevrilmiş mesajlar (Shift hâlâ basılı olsa bile yeniden çevrilmez):
    if pasteBox == box then                           -- "Sohbete yaz" ile konan hazır çeviri
        pasteBox = nil
        return
    end
    if passUntil and sameDestination then  -- confirmed original destination
        local onTime = GetTime() < passUntil
        local source, private = passSource, passPrivate
        ClearPass()
        if onTime then
            BridgeUp()
            if source and source:find("|H", 1, true) then   -- çeviride düz ad olarak dönen bağlantılar
                local restored = RestoreLinks(text, source)
                if restored ~= text then box:SetText(restored) end
            end
            if source and text ~= source and not private then MemoryPut("out", source, text) end
            return
        end
    end

    -- Guild/officer text is sent exactly as written, without dictionary or bridge.
    -- Keep the protocol-marker and pending-private checks above this bypass.
    if IsGuildChat(chatType) then return end

    -- Çevrilsin mi? "Çevir" kapalıyken (varsayılan) Enter olduğu gibi gönderir, Shift+Enter çevirir.
    -- "Çevir" açıkken tersi: Enter çevirir, Shift+Enter olduğu gibi gönderir.
    if not TRANSLATABLE[chatType] then return end
    local shift = (IsShiftKeyDown and IsShiftKeyDown()) and true or false
    if (DB.auto and true or false) == shift then return end
    if text:sub(1, 1) == "!" then                     -- "!" ile başlayan mesaj hiçbir zaman çevrilmez
        box:SetText(text:sub(2))
        return
    end
    if OnlyLinks(text) then return end                -- yalnızca eşya/görev bağlantısı: çevrilecek metin yok

    local prefix = currentPrefix
    if chatType == "WHISPER" and not prefix then
        box:SetText("")
        -- Without a known recipient never create a draft in the current channel.
        PrintChat(T("ATF_WHISPER_TARGET_MISSING") .. " " .. Escape(text))
        return
    end
    local label = LABELS[chatType] or chatType
    if chatType == "WHISPER" and prefix then label = label .. " > " .. Clean(prefix:match("^%S+%s+(.*)$") or "") end

    if UseOffline() then                              -- köprü yok ya da çevrimdışı seçili: sözlükle
        if not OfflineAlways() then BridgeNotice() end
        OfflineSend(box, text)
        return
    end
    local known = OutgoingShortcut(text)
    if known then                                     -- daha önce çevrildi ya da sözlük cümlesi: hemen gider
        box:SetText(known)
        return
    end
    box:SetText("")
    if passUntil then
        RetainDraft(text, prefix)
        return
    end
    local private = chatType == "WHISPER"
    if DB.autosend and prefix and not TF.InCombat() then
        SendAuto(text, label, prefix, private)
    else
        if not SendToApp(KIND_OUTGOING, Utf8Cut(label, 80) .. "\n" .. Clean(text)) then
            RetainDraft(text, prefix)
            return
        end
        passSource, passPrefix, passPrivate = text, prefix, private
        passUntil = GetTime() + PASTE_WAIT
        passSentAt = nil
        local deadline = passUntil
        C_Timer.After(PASTE_WAIT, function()
            if passUntil == deadline then
                ClearPass()
                RetainDraft(text, prefix)
            end
        end)
        if private then Print(T("ATF_WHISPER_PASTE") .. Escape(prefix)) end
        if not hintShown then
            hintShown = true
            Print(T("Çeviri panoya geliyor: |cffffffffEnter|r, |cffffffffCtrl+V|r, |cffffffffEnter|r."))
        end
    end
end

local function OnFocusLost(_, box)
    if pasteBox == box then pasteBox = nil end
end

local function SetupOutgoing()
    if not (EventRegistry and EventRegistry.RegisterCallback) then
        Print(T("Bu istemci giden mesaj yakalamayı desteklemiyor; penceredeki yazı kutusunu kullanın."))
        return
    end
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText", Safe(OnPreSendText), TF)
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxFocusLost", Safe(OnFocusLost), TF)
end

--------------------------------------------------------------------------------------------
-- Sohbet yazma kutusunun ve konuşma balonlarının yazı tipi
--------------------------------------------------------------------------------------------
-- Oyunun arayüz yazı tipinde (Friz Quadrata) ve süslü yazı tiplerinde ş, ğ gibi harfler yoktur;
-- yerlerine kutucuk çizilir. Konuşma balonları oyunun kendi ayarıyla bu yazı tipini kullanır
-- (ChatBubbleFont); arayüz eklentileri de (ör. FlareUI, varsayılan ayarıyla) sohbet yazma kutusuna
-- onu verir. Kutunun (ve başındaki "Say:" yazısının) ya da balonların yazı tipi bunlardan biriyse
-- sohbetin kendi yazı tipiyle değiştirilir; boyut ve kenarlık aynı kalır. Kullanıcının seçtiği
-- başka yazı tiplerine dokunulmaz.
local NO_TURKISH = {
    ["fonts\\frizqt__.ttf"] = true, ["fonts\\frizqt___cyr.ttf"] = true,
    ["fonts\\morpheus.ttf"] = true, ["fonts\\morpheus_cyr.ttf"] = true,
    ["fonts\\skurri.ttf"] = true, ["fonts\\skurri_cyr.ttf"] = true,
}
local FALLBACK_FONT = "Fonts\\ARIALN.TTF"
local fontHooked, fontSwapped, fontFixing = {}, {}, false    -- nesne -> true / özgün dosya

local function LacksTurkish(file)
    return type(file) == "string" and NO_TURKISH[file:lower():gsub("/", "\\")] == true
end

local function FixFont(target)
    if fontFixing or type(target) ~= "table" or not (DB and DB.fixFont) then return end
    local ok, file, size, flags = pcall(target.GetFont, target)
    if not ok or type(size) ~= "number" or not LacksTurkish(file) then return end
    local good = ChatFontNormal:GetFont()
    if type(good) ~= "string" or LacksTurkish(good) then good = FALLBACK_FONT end
    fontFixing = true
    local set = pcall(target.SetFont, target, good, size, type(flags) == "string" and flags or "")
    fontFixing = false
    if set then fontSwapped[target] = file end
end

local function WatchFont(target)
    if type(target) ~= "table" or not (target.GetFont and target.SetFont) or fontHooked[target] then return end
    fontHooked[target] = true
    -- başka bir eklenti yazı tipini sonradan yeniden verirse düzeltme yinelenir
    hooksecurefunc(target, "SetFont", Safe(FixFont))
    if target.SetFontObject then hooksecurefunc(target, "SetFontObject", Safe(FixFont)) end
end

-- Konuşma balonlarının yazı tipi bir ailedir: Latin harfli (Türkçe dahil) metni "roman" üyesi çizer.
local function BubbleFonts()
    local family = _G.ChatBubbleFont
    if type(family) ~= "table" then return {} end
    local fonts = { family }
    if family.GetFontObjectForAlphabet then
        local ok, member = pcall(family.GetFontObjectForAlphabet, family, "roman")
        if ok and type(member) == "table" and member ~= family then fonts[2] = member end
    end
    return fonts
end

-- Bütün sohbet pencerelerinin yazma kutularını ve konuşma balonlarını düzeltir; ayar kapalıysa
-- özgün yazı tipini geri verir.
local function FixChatFonts()
    if not DB then return end
    if not DB.fixFont then
        for target, file in pairs(fontSwapped) do
            local ok, _, size, flags = pcall(target.GetFont, target)
            if ok and type(size) == "number" then pcall(target.SetFont, target, file, size, flags or "") end
        end
        fontSwapped = {}
        return
    end
    for _, target in ipairs(BubbleFonts()) do
        WatchFont(target)
        FixFont(target)
    end
    local count = (Constants and Constants.ChatFrameConstants and Constants.ChatFrameConstants.MaxChatWindows)
        or NUM_CHAT_WINDOWS or 10
    for i = 1, count do
        local chatFrame = _G["ChatFrame" .. i]
        local box = _G["ChatFrame" .. i .. "EditBox"] or (type(chatFrame) == "table" and chatFrame.editBox) or nil
        if type(box) == "table" then
            for _, target in ipairs({ box, box.header }) do
                WatchFont(target)
                FixFont(target)
            end
        end
    end
end

--------------------------------------------------------------------------------------------
-- Pencerenin kullandığı işlemler
--------------------------------------------------------------------------------------------
-- Metni sohbet kutusuna koyar (Enter size kalır). keepTranslating verilmezse metin hazır çeviri
-- sayılır ve gönderirken yeniden çevrilmez.
function TF.PutInChat(text, keepTranslating)
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if not open then return end
    local box = open(text)
    if not box then
        box = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
            or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
    end
    if not keepTranslating then pasteBox = box end
end

-- Metni oyun diline çevirir: köprüyle; köprü yoksa ya da çevrimdışı seçiliyse eklentinin sözlüğüyle.
-- callback(çeviri, nasıl): nasıl = "offline" ise sözlükle ya da bellekten geldi (çeviri nil olabilir).
-- Döner: "offline", true (köprüye gitti) ya da false ve neden.
function TF.TranslateToGame(text, meta, callback)
    if UseOffline() then
        callback((OfflineToGame(text)), "offline")
        return "offline"
    end
    local known = OutgoingShortcut(text)
    if known then
        callback(known, "offline")
        return "offline"
    end
    return TF.Request("game", meta, text, function(result, why)
        if result then MemoryPut("out", text, result) end
        if not result and why == "nobridge" then
            callback((OfflineToGame(text)), "offline")
        elseif why then
            callback(result, why)
        else
            callback(result)
        end
    end)
end

-- Pencereden yazılan metni oyun diline çevirir. Geri dönüş kanalı yoksa çeviri panoya gelir.
function TF.TranslateOutgoing(text, callback)
    local how = TF.TranslateToGame(text, T("[pencere] sen"), callback)
    if how == "offline" then return "offline" end
    if how then return "request" end
    SendToApp(KIND_OUTGOING, "Pencere\n" .. Clean(text))
    return "clipboard"
end

-- Masaüstü penceresi açılmak istendiğinde köprü çalışıyor mu? Yakın zamanda yanıt vermediyse kısa bir
-- "[ping]" sorulur (köprü çevirmeden hemen yanıtlar). Yanıt yoksa programın kapalı olduğu söylenir.
-- Masaüstü penceresini gösterir/gizler. state: "show" · "hide" · "settings" · nil (değiştir)
function TF.ToggleApp(state)
    TF.appControl = (TF.appControl or 0) + 1
    local control = TF.appControl
    SendToApp(KIND_APP_TOGGLE, state or "toggle", 0.9)
    -- Explicit show/hide is idempotent; retry once for a companion waking up.
    -- Never repeat "toggle", which could undo a successful first click.
    if state == "show" or state == "hide" then
        C_Timer.After(1.5, function()
            if control == TF.appControl then SendToApp(KIND_APP_TOGGLE, state, 0.9) end
        end)
    end
    if state ~= "hide" then SendToApp(KIND_PING, "ping") end
end

-- "/1 merhaba" -> "/1", "merhaba";  "/w Jaina selam" -> "/w Jaina", "selam";  önek yoksa nil, metin
function TF.IsGuildCommand(prefix)
    if type(prefix) ~= "string" then return false end
    local cmd = prefix:lower()
    if cmd == "/g" or cmd == "/guild" or cmd == "/o" or cmd == "/officer" then return true end
    for _, kind in ipairs({"GUILD", "OFFICER"}) do
        for i = 1, 20 do
            local alias = _G["SLASH_CHAT_" .. kind .. i]
            if type(alias) == "string" and alias:lower() == cmd then return true end
        end
    end
    return false
end

local NAME_WORDS = { ["/w"] = 1, ["/whisper"] = 1, ["/t"] = 1, ["/tell"] = 1, ["/cw"] = 2 }
function TF.SplitCommand(text)
    text = text:match("^%s*(.-)%s*$")
    local command = text:match("^(/%S+)%s")
    if not command then return nil, text end
    local prefix, rest = command, text:sub(#command + 1):match("^%s*(.*)$")
    for _ = 1, NAME_WORDS[command:lower()] or 0 do
        local word, tail = rest:match("^(%S+)%s+(.*)$")
        if not word then return nil, text end
        prefix, rest = prefix .. " " .. word, tail
    end
    if rest == "" then return nil, text end
    return prefix, rest
end

--------------------------------------------------------------------------------------------
-- Hazır mesajlar
--------------------------------------------------------------------------------------------
local MAX_REPLIES = 10
local DEFAULT_REPLIES = {       -- Türkçe etiket · gönderilecek İngilizce
    { T("Selam"), "Hello!" }, { T("Hazırım"), "Ready!" }, { T("Bir saniye"), "One sec, brb" },
    { T("Mana bekleyin"), "Wait for mana please" }, { T("Summon lütfen"), "Summon please" },
    { T("Teşekkürler"), "Thanks!" }, { T("Özür dilerim"), "My bad, sorry" }, { T("İyi oyundu"), "Thanks, GG!" },
}
TF.MAX_REPLIES = MAX_REPLIES

-- Seçilebilir simgeler; ilk onu yeni mesajlara sırayla atanır.
local ICON_NAMES = {
    "Spell_Holy_WordFortitude", "Ability_Warrior_BattleShout", "INV_Misc_PocketWatch_01", "INV_Drink_07",
    "Spell_Shadow_Twilight", "INV_Misc_Gift_01", "Ability_Rogue_FeignDeath", "Spell_Holy_GreaterBlessingofKings",
    "INV_Misc_Note_01", "INV_Misc_QuestionMark",
    "Spell_Holy_Heal", "Spell_Holy_Resurrection", "Spell_Holy_PowerWordShield", "Spell_Nature_HealingTouch",
    "Spell_Nature_Bloodlust", "Ability_Defend", "Ability_Warrior_Charge", "Ability_Stealth",
    "INV_Sword_04", "Ability_Hunter_SniperShot", "Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02",
    "Spell_Frost_FrostNova", "Spell_Nature_Lightning", "Spell_Shadow_ShadowBolt", "Spell_Nature_Polymorph",
    "Spell_Arcane_Blink", "Spell_Arcane_PortalOrgrimmar", "INV_Misc_Rune_01", "Ability_Mount_RidingHorse",
    "INV_Misc_Food_15", "INV_Potion_54", "INV_Potion_76", "INV_Misc_Bag_08",
    "INV_Misc_Coin_01", "INV_Misc_Key_03", "INV_Misc_Map_01", "INV_Misc_Bone_HumanSkull_01",
    "Spell_Holy_SealOfMight", "INV_Misc_Head_Dragon_01",
}
TF.ICONS = {}
for i, name in ipairs(ICON_NAMES) do TF.ICONS[i] = "Interface\\Icons\\" .. name end
for i = 1, 8 do TF.ICONS[#TF.ICONS + 1] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i end   -- oyunun işaret simgeleri

function TF.ReplyIcon(index)
    local reply = DB and DB.replies[index]
    return (reply and reply.icon) or TF.ICONS[(index - 1) % 10 + 1]
end

function TF.GetReplies() return DB and DB.replies or {} end

function TF.AddReply(label, text)
    if #DB.replies >= MAX_REPLIES then
        Print(T("En fazla ") .. MAX_REPLIES .. T(" hazır mesaj olabilir; önce birini silin (Shift+sağ tık)."))
        return false
    end
    DB.replies[#DB.replies + 1] = { label = Utf8Cut(label, 60), text = Utf8Cut(text, 255), icon = TF.ICONS[#DB.replies % 10 + 1] }
    Fire("replies")
    Print(T("Hazır mesaj eklendi: ") .. Escape(label) .. " |cff999999->|r " .. Escape(text))
    return true
end

-- field: "label" (çarkta görünen yazı) · "text" (gönderilecek mesaj) · "icon" (doku yolu)
function TF.UpdateReply(index, field, value)
    local reply = DB.replies[index]
    if not reply or type(value) ~= "string" or value == "" then return end
    if field == "label" then value = Utf8Cut(value, 60) elseif field == "text" then value = Utf8Cut(value, 255) end
    if reply[field] == value then return end
    reply[field] = value
    Fire("replies")
end

function TF.MoveReply(index, delta)
    local other = index + delta
    if not (DB.replies[index] and DB.replies[other]) then return end
    DB.replies[index], DB.replies[other] = DB.replies[other], DB.replies[index]
    Fire("replies")
end

function TF.RemoveReply(index)
    local removed = table.remove(DB.replies, index)
    if removed then
        Fire("replies")
        Print(T("Hazır mesaj silindi: ") .. Escape(removed.label))
    end
end

-- Hazır mesajı sohbetin o anki kanalına gönderir. Eklentiler sohbete mesaj gönderemediği için
-- satırı köprü yazar; tuş gönderimi kapalıysa ya da bir yazı kutusu açıksa mesaj sohbet kutusuna
-- konur ve Enter size kalır. Köprüye verildiyse true döner.
--
-- Oyun, kısa sürede çok sayıda ya da art arda aynı mesajı spam sayar ve sohbet sunucusundan
-- düşürür ("disconnected from the Chat Server"). Bu yüzden hazır mesajlar seyreltilir.
local READY_GAP, READY_REPEAT_GAP = 2, 15        -- iki mesaj arası / aynı mesajın tekrarı arası (sn)
local lastReadyAt, lastReadyText = -1000, nil

function TF.SendNow(text)
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if TF.InCombat() or not DB.autosend or IsSecret(focus) or focus ~= nil then
        TF.PutInChat(text)
        return false
    end
    if OfflineAlways() then                           -- çevrimdışı: satırı yazacak köprü yok, Enter size kalır
        TF.PutInChat(text)
        return false
    end
    local typeIt = T("Masaüstü programı yanıt vermiyor; mesaj sohbet kutusuna kondu, Enter ile gönderin.")
    if BridgeKnownDown() then                         -- köprü yok: satırı yazacak kimse yok, Enter size kalır
        TF.PutInChat(text)
        BridgeNotice(typeIt)
        return false
    end

    local now = GetTime()
    if text == lastReadyText and now - lastReadyAt < READY_REPEAT_GAP then
        Print(T("Bu mesajı az önce gönderdiniz. Aynı mesajı art arda göndermek oyunun spam korumasını tetikler."))
        return false
    elseif now - lastReadyAt < READY_GAP then
        Print(T("Çok hızlı: hazır mesajlar arasında birkaç saniye bekleyin."))
        return false
    end
    lastReadyAt, lastReadyText = now, text

    local box = (ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend and ChatFrameUtil.ChooseBoxForSend())
        or (ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend())
        or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    local chatType = box and box.GetAttribute and box:GetAttribute("chatType")
    if IsSecret(chatType) or type(chatType) ~= "string" then chatType = "SAY" end
    if chatType == "PARTY" and not IsInGroup() then chatType = "SAY" end
    if (chatType == "RAID" or chatType == "RAID_WARNING") and not IsInRaid() then chatType = "SAY" end
    if (chatType == "GUILD" or chatType == "OFFICER") and not IsInGuild() then chatType = "SAY" end
    if chatType == "INSTANCE_CHAT" and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then chatType = "SAY" end

    local prefix = box and ChannelPrefix(box, chatType)        -- nil ise oyundaki son kanala gider
    local deadline = GetTime() + TYPE_WAIT
    passText, passTextUntil = text, deadline
    SendToApp(KIND_TYPE, (prefix and prefix .. " " or "") .. text)
    C_Timer.After(TYPE_WAIT, function()               -- köprü yazmadıysa mesaj sohbet kutusuna konur
        if passText ~= text or passTextUntil ~= deadline then return end
        passText = nil
        if TF.InCombat() then
            Print(T("ATF_COMBAT_OUTGOING") .. Escape(text))
            return
        end
        RetainDraft(text, prefix)
    end)
    return true
end

-- Uçtan uca dener: metin uygulamaya gider, çevirisi oyuna geri gelir.
function TF.Test()
    appDownAt = nil
    if not OnlineAllowed() then
        Print(T("ATF_TEST_CONSENT"))
        SendToApp(KIND_PING, "ping", 5)
        return
    end
    local sent = TF.Request("my", "[test]", "The connection works.", function(result)
        if result then
            Print(T("|cff66dd66Bağlantı çalışıyor.|r Gelen çeviri: ") .. Escape(result))
        else
            Print(T("|cffdd6666Köprü yanıt vermedi|r (") .. (TF.returnDiag or "?") .. T("). TranslateForever.exe çalışıyor mu?"))
        end
    end)
    if not sent then
        SendToApp(KIND_PING, "ping", 5)
        Print(T("Tek yönlü test: kare 5 saniye sol üst köşede; masaüstü penceresinde \"Oyun bağlantısı çalışıyor\" yazmalı."))
    end
end

function TF.GetSetting(key) return DB and DB[key] end

-- Arayüz dilini değiştirir ("tr" ya da "en"). Hazır gelen mesajların hâlâ değiştirilmemiş
-- etiketleri de yeni dile çevrilir. Yazılar kurulurken okunduğu için arayüz yeniden yüklenir.
-- Localización de etiquetas predeterminadas; los textos enviados y los mensajes personalizados no cambian.
local function LocalizeDefaultReplies(language)
    for _, reply in ipairs(DB.replies or {}) do
        for _, default in ipairs(DEFAULT_REPLIES) do
            local turkish, english, spanish = default[1], EN[default[1]], ES[default[1]]
            if reply.text == default[2] and
               (reply.label == turkish or reply.label == english or reply.label == spanish) then
                reply.label = (language == "es" and spanish) or (language == "en" and english) or turkish
                break
            end
        end
    end
end
function TF.SetLanguage(language)
    DB.askLanguage = nil
    if (language ~= "tr" and language ~= "en" and language ~= "es") or language == DB.uiLanguage then
        Fire("settings")
        return
    end
    LocalizeDefaultReplies(language)
    DB.uiLanguage = language
    Print(T("Arayüz dili değişiyor; arayüz yeniden yükleniyor."))
    if ReloadUI then ReloadUI() end
end

function TF.SetSetting(key, value)
    DB[key] = value
    if key == "onlineConsent" then
        DB.onlineConsentChosen = true
        if not value then
            -- Stop unpublished queued frames and future retries immediately.
            queue = {}
            bridge:Hide()
            TF.activeKind, TF.activePrivate = nil, nil
            -- No message waiting when consent was revoked may later go online.
            if TF.autoGrant then TF.CancelAutoGrant() end
            for _, item in ipairs(autoQueue) do item.message.onlineAtArrival = false end
            for _, item in ipairs(TF.returnQueue) do item.message.onlineAtArrival = false end
            local ids = {}
            for id in pairs(pending) do ids[#ids + 1] = id end
            for _, id in ipairs(ids) do Resolve(id, nil, "consent") end
            ReleaseReceiver()
            if passSource and passUntil then RetainDraft(passSource, passPrefix) end
            ClearPass()
            passText, pasteBox = nil, nil
        else
            SendLanguages()
        end
        Print(T(value and "ATF_CONSENT_ON" or "ATF_CONSENT_OFF"))
    end
    if key == "onlineWhispers" and not value then
        if TF.autoGrant and TF.autoGrant.message.private then TF.CancelAutoGrant() end
        for _, item in ipairs(TF.returnQueue) do
            if item.message.private then item.message.onlineAtArrival = false end
        end
        for _, item in ipairs(autoQueue) do
            if item.message.private then item.message.onlineAtArrival = false end
        end
        for i = #queue, 1, -1 do
            if queue[i].private then table.remove(queue, i) end
        end
        if TF.activePrivate then
            TF.activeKind, TF.activePrivate = nil, nil
            bridge:Hide()
            if #queue > 0 then ShowNext() end
        end
    end
    if (key == "autosend" and not value) or (key == "offlineAlways" and value) then
        if TF.autoGrant then TF.CancelAutoGrant() end
    end
    if key == "auto" or key == "autosend" then
        if passSource and passUntil then RetainDraft(passSource, passPrefix) end
        ClearPass()
        passText, pasteBox = nil, nil
    end
    if key == "fixFont" then FixChatFonts() end
    Fire("settings")
end

-- First-run authorization. Keep onlineConsent false until the player accepts.
-- A previous explicit choice is respected, including a refusal.
local consentPromptID = "AUTOTRANSLATEFOREVER_ONLINE_CONSENT"
local consentPromptShown = false
function TF.ShowConsentPrompt()
    if not DB or DB.onlineConsentChosen or consentPromptShown then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then
        Print(T("ATF_CONSENT_START"))
        return
    end
    StaticPopupDialogs[consentPromptID] = {
        text = T("ATF_FIRST_RUN_TEXT"),
        button1 = T("ATF_ALLOW_ONLINE"),
        button2 = T("ATF_LOCAL_ONLY"),
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
        OnAccept = function() TF.SetSetting("onlineConsent", true) end,
        OnCancel = function() TF.SetSetting("onlineConsent", false) end,
    }
    -- Only flag the dialog as shown if the client allocated a popup.
    consentPromptShown = not not StaticPopup_Show(consentPromptID)
end

--------------------------------------------------------------------------------------------
-- Komutlar ve başlangıç
--------------------------------------------------------------------------------------------
local function OnOff(v) return v and T("|cff66dd66açık|r") or T("|cffdd6666kapalı|r") end

local function Toggle(key, label)
    TF.SetSetting(key, not DB[key])
    Print(label .. ": " .. OnOff(DB[key]))
end

SLASH_TRANSLATEFOREVER1 = "/tf"
SLASH_TRANSLATEFOREVER2 = "/translateforever"
SLASH_TRANSLATEFOREVER3 = "/autotranslateforever"
SlashCmdList.TRANSLATEFOREVER = Safe(function(msg)
    -- Yalnızca A-Z küçültülür: string.lower bazı yerel ayarlarda UTF-8 baytlarını bozar ("sözlük" tanınmaz).
    local cmd = (msg or ""):match("^%s*(%S*)"):gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)
    if cmd == "diagnostico" or cmd == "diag" then
        TF.AutoDiagnostic()
        return
    end
    if cmd == "recuperar" or cmd == "recover" then
        TF.RecoverOutgoing()
        return
    end
    if cmd == "susurros" or cmd == "whispers" then
        local action = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if action == "on" or action == "si" then
            TF.SetSetting("onlineWhispers", true)
        elseif action == "off" or action == "no" then
            TF.SetSetting("onlineWhispers", false)
        end
        Print(T(DB.onlineWhispers and "ATF_WHISPERS_ON" or "ATF_WHISPERS_OFF"))
        return
    end
    if cmd == "privacy" or cmd == "privacidad" then
        local action = (msg or ""):lower():match("^%s*%S+%s+(%S+)")
        if action == "on" or action == "si" then
            TF.SetSetting("onlineConsent", true)
        elseif action == "off" or action == "no" then
            TF.SetSetting("onlineConsent", false)
        else
            Print(T("ATF_CONSENT_INFO"))
            Print(T("ATF_CONSENT_COMMAND"))
        end
        return
    end
    if cmd == "lang" or cmd == "dil" or cmd == "language" or cmd == "idioma" then
        local language = (msg or ""):lower():match("^%s*%S+%s+(%a+)")
        language = ({ tr = "tr", turkce = "tr", ["türkçe"] = "tr", en = "en", english = "en", ingilizce = "en", es = "es", espanol = "es", spanish = "es" })[language]
        if language then TF.SetLanguage(language) else Print(T("Kullanım: |cffffffff/tf lang tr|r ya da |cffffffff/tf lang en|r")) end
        return
    end
    if cmd == "hata" or cmd == "errors" then
        local errors = DB.errors or {}
        PrintChat(#errors == 0 and T("Kayıtlı hata yok.") or (#errors .. T(" hata kayıtlı; en yenisi: ") .. errors[1]:gsub("|", "||")))
        return
    end
    if cmd == "" and TF.ToggleWindow then
        TF.ToggleWindow()
    elseif cmd == "auto" or cmd == "oto" then
        Toggle("auto", T("Her mesajı çevir (kapalıyken yalnızca Shift+Enter çevirir)"))
    elseif cmd == "gonder" or cmd == "gönder" or cmd == "keys" then
        Toggle("autosend", T("Tuş gönderimi (çeviriyi oyuna yaz / otomatik gönder)"))
    elseif cmd == "etiket" or cmd == "tr" or cmd == "marker" then
        Toggle("marker", T("Mesajlardaki dil bağlantısı ([TR], [RU]...)"))
    elseif cmd == "offline" or cmd == "cevrimdisi" or cmd == "çevrimdışı" then
        local first, second = (msg or ""):match("^%s*%S+%s+([%a%-]+)%s+([%a%-]+)")
        local my, game = TF.LanguageCode(first), TF.LanguageCode(second)
        local extra = (msg or ""):match("^%s*%S+%s+(%S)")
        if my and game then
            TF.SetLanguages(my, game)
            Print(T("Diller: ") .. TF.LanguageName(my) .. " > " .. TF.LanguageName(game))
        elseif extra then
            Print(T("Kullanım: |cffffffff/tf offline tr en|r  (benim dilim, oyun dili: tr, en, de, fr, es, it, pt, ru, pl, ja...)"))
        else
            Toggle("offlineAlways", T("Her zaman çevrimdışı çevir"))
        end
    elseif cmd == "sözlük" or cmd == "sozluk" or cmd == "dict" or cmd == "dictionary" or cmd == "diccionario" then
        -- Sözlük penceresi (UI.lua); /tf sözlük <sözcük> aramayla açar.
        if TF.ShowDictionary then TF.ShowDictionary((msg or ""):match("^%s*%S+%s+(.-)%s*$")) end
    elseif cmd == "görev" or cmd == "gorev" or cmd == "quest" or cmd == "mision" then
        if TF.TranslateQuest then TF.TranslateQuest() end
    elseif cmd == "test" then
        TF.Test()
    elseif cmd == "kare" or cmd == "frame" then
        SendToApp(KIND_PING, "ping", 5)
        Print(T("Tanılama karesi 5 saniye sol üst köşede."))
    elseif cmd == "uygulama" or cmd == "app" or cmd == "windows" then
        TF.ToggleApp()
    elseif cmd == "servis" or cmd == "service" then
        TF.ToggleApp("settings")
        Print(T("Çeviri servisinin ayarları masaüstünde açıldı (Alt+Tab): servis ve anahtar. Diller oyunda seçilir: /tf ayar."))
    elseif cmd == "kilit" or cmd == "lock" then
        Toggle("chatBarLocked", T("Sohbet düğmeleri kilidi"))
    elseif cmd == "ayar" or cmd == "ayarlar" or cmd == "settings" or cmd == "options" or cmd == "ajustes" then
        if TF.OpenOptions then TF.OpenOptions() end
    elseif cmd == "cark" or cmd == "çark" or cmd == "wheel" or cmd == "rueda" then
        if TranslateForever_Wheel then TranslateForever_Wheel("down") end
    elseif cmd == "ekle" or cmd == "add" or cmd == "anadir" then
        local label = (msg or ""):match("^%s*%S+%s+(.-)%s*$") or ""
        if label == "" then
            Print(T("Kullanım: |cffffffff/tf ekle mesaj|r  (kendi dilinizde yazın; oyun diline otomatik çevrilir)"))
        elseif not TF.TranslateToGame(label, T("[hazır mesaj]"), function(result, how)
            if result then
                TF.AddReply(label, result)
            elseif how == "offline" then
                Print(T("Çevrimdışı sözlükte karşılık bulunamadı; hazır mesaj eklenmedi."))
            else
                Print(T("Çeviri gelmedi; hazır mesaj eklenmedi."))
            end
        end) then
            Print(T("Şu an çeviri alınamıyor (savaş, açık yazı kutusu ya da tuş gönderimi kapalı)."))
        end
    else
        PrintChat(T("Her mesajı çevir ") .. OnOff(DB.auto) .. T(" (kapalıyken Shift+Enter çevirir), tuş gönderimi ") .. OnOff(DB.autosend) .. T(", dil bağlantısı ") .. OnOff(DB.marker))
        PrintChat(T("|cffffffff/tf|r pencere  ·  |cffffffff/tf ayar|r ayarlar ve çark düzeni  ·  |cffffffff/tf cark|r hazır mesaj çarkı  ·  |cffffffff/tf ekle <mesaj>|r  ·  |cffffffff/tf auto|r  ·  |cffffffff/tf gonder|r  ·  |cffffffff/tf etiket|r  ·  |cffffffff/tf test|r  ·  |cffffffff/tf offline|r çevrimdışı  ·  |cffffffff/tf sözlük|r çevrimdışı sözlük  ·  |cffffffff/tf görev|r açık görevi çevir  ·  |cffffffff/tf uygulama|r masaüstü penceresi  ·  |cffffffff/tf lang en|r English"))
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", Safe(function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        TranslateForeverDB = TranslateForeverDB or {}
        DB = TranslateForeverDB
        if DB.onlineConsent == true then
            DB.onlineConsentChosen = true
        else
            DB.onlineConsent = false
        end
        DB.stripOK = nil                                 -- önceki sürümün şerit kaydı (artık kullanılmıyor)
        -- Migración única desde ChatTraductor 1.0; respeta después el idioma que el usuario elija.
        if not DB.autoTranslateSpanishUI then
            DB.uiLanguage = "es"
            DB.askLanguage = nil
            LocalizeDefaultReplies("es")
            DB.autoTranslateSpanishUI = true
        elseif DB.uiLanguage ~= "es" and DB.uiLanguage ~= "tr" and DB.uiLanguage ~= "en" then
            DB.uiLanguage = "es"
        end
        if not DB.shiftEnterTranslates then
            DB.shiftEnterTranslates = true
        end
        if DB.auto == nil then DB.auto = true end     -- Instalación nueva: Enter traduce.
        if DB.marker == nil then DB.marker = true end
        if DB.onlineWhispers == nil then DB.onlineWhispers = false end
        if DB.autosend == nil then DB.autosend = true end
        if DB.chatBar == nil then DB.chatBar = true end
        if DB.chatBarLocked == nil then DB.chatBarLocked = true end
        if DB.fixFont == nil then DB.fixFont = true end
        if DB.offlineAlways == nil then DB.offlineAlways = false end
        if DB.questAuto == nil then DB.questAuto = true end   -- görevler kendiliğinden çevrilir (ayarlardan kapatılır)
        if not TF.IsLanguage(DB.offlineMy) then DB.offlineMy = (DB.uiLanguage == "es" and "es") or (DB.uiLanguage == "tr" and "tr") or LocaleLanguage() end
        if not TF.IsLanguage(DB.offlineGame) then DB.offlineGame = "en" end
        -- Diller oyunda seçildiyse program onlara uyar: etiket, görev dili ve bellek baştan seçilen dille
        -- başlar, programın ilk yanıtı beklenmez. Program eski sürümse (bridgeFollows false) onun dili kalır.
        if DB.languagesSet and DB.bridgeFollows ~= false then DB.bridgeMy = DB.offlineMy end
        if TF.Offline and TF.Offline.SetUserPhrases then TF.Offline.SetUserPhrases(DB.userPhrases) end
        if type(DB.replies) ~= "table" then
            DB.replies = {}
            for i, reply in ipairs(DEFAULT_REPLIES) do DB.replies[i] = { label = T(reply[1]), text = reply[2] } end
        end
        for i, reply in ipairs(DB.replies) do            -- simgesi olmayan eski kayıtlara sırasına göre simge
            if not reply.icon then reply.icon = TF.ICONS[(i - 1) % 10 + 1] end
        end
        Fire("settings")
    elseif event == "PLAYER_LOGIN" then
        playerGUID = UnitGUID("player")
        if not OnlineAllowed() then Print(T("ATF_CONSENT_START")) end
        Layout()
        SetupIncoming()
        SetupOutgoing()
        FixChatFonts()
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        C_Timer.After(3, function()
            SendToApp(KIND_PING, "ping")
            SendLanguages()                              -- program dilleri oyundan alır (seçildiyse)
        end)
        -- The optional Windows launcher may still be starting the companion.
        -- Retry only the non-personal handshake, without stealing focus.
        C_Timer.After(10, function()
            if not aliveAt then
                SendToApp(KIND_PING, "ping")
                SendLanguages()
            end
        end)
        C_Timer.After(1, Safe(FixChatFonts))             -- sonradan oluşturulan yazma kutuları için
        if not DB.onlineConsentChosen then
            C_Timer.After(1.5, Safe(TF.ShowConsentPrompt))
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if TF.autoGrant then TF.CancelAutoGrant() end
        TF.ResetAutoIdle()
        -- A request sent immediately before combat might never return through
        -- the hidden edit box. Release it without marking Windows offline.
        for i = #queue, 1, -1 do
            if TF.KeyboardKind(queue[i].kind) then table.remove(queue, i) end
        end
        if TF.KeyboardKind(TF.activeKind) then
            TF.activeKind = nil
            bridge:Hide()
        end
        CancelAll("combat")
        -- Stop pending outbound retries too. An action the companion has
        -- already received cannot be recalled, so never re-send it.
        if passUntil and passSentAt then
            if passSource then RetainDraft(passSource, passPrefix) end
            ClearPass()
        end
        if passText then
            Print(T("ATF_COMBAT_OUTGOING") .. Escape(passText))
            passText = nil
        end
        if #queue > 0 and not bridge:IsShown() then ShowNext() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        TF.ShowConsentPrompt()
    else
        Layout()
    end
end))
