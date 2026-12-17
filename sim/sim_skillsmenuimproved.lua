-- Offline test of Skills Menu: Improved 1.0 (no game needed): fake UE4SS globals and a fake skills screen filled from
-- the real 3.12 skill dump. Drives it the way the game does (screen made, Update Items, group tabs, hover and clicks
-- on the tag pills, refills, scrolling, recycled cards, settings and tags.ini changes, screen gone) and checks the
-- tag picker, the list order, the greying out and our chips on the cards. Like the game: a card's PreviewSkillData is
-- always the same skill (Annihilation), the card's real skill is only its list item's ItemData; the chip's UpdateTrait
-- makes it hit-test invisible (and a hit-test invisible widget is never hovered); every 7 ms "frame" the list gives
-- its cards their items and a card refills its tag box (ClearChildren, AddChildToWrapBox: hooks fire). Every path
-- lookup (StaticFindObject) is counted: the mod must never look up a widget made while it runs (in the game the first
-- lookup of a new path scans every object, ~11 ms) and must not look up paths that are gone (~21 ms each).
-- Run: python sim/run_sim.py <pydeps> SkillsMenuImproved/Scripts sim/sim_skillsmenuimproved.lua
-- Env: MM_SIM_OUT = an empty scratch folder; SMI_SKILLS = skills_dump.tsv (default H:/PD3Modding/catalog/3.12/).
local OUT = (os.getenv("MM_SIM_OUT") or "."):gsub("\\", "/")
local SKILLS = (os.getenv("SMI_SKILLS") or "H:/PD3Modding/catalog/3.12/skills_dump.tsv"):gsub("\\", "/")
local SCRIPTS = package.path:match("^(.-)%?%.lua")
local SRC = SCRIPTS:gsub("Scripts/$", "")
local MOD = OUT .. "/SkillsMenuImproved/"

local function mkdir(p) os.execute('mkdir "' .. p:gsub("/", "\\") .. '" 2>nul') end
local function read(p)
    local h = io.open(p, "rb")
    if not h then return nil end
    local s = h:read("a"); h:close(); return (s:gsub("\r\n", "\n"))
end
local function write(p, s) local h = assert(io.open(p, "wb")); h:write(s); h:close() end
mkdir(MOD .. "Scripts")
for _, f in ipairs({ "settings.ini", "tags.ini", "settings.schema.json" }) do write(MOD .. f, assert(read(SRC .. f), f)) end
write(MOD .. "Scripts/main.lua", assert(read(SCRIPTS .. "main.lua")))
local settingsText = read(MOD .. "settings.ini")
local tagsText = read(MOD .. "tags.ini")

-- Scheduler: later() lands here; pump() runs due callbacks in time order.
local now, queue = 0, {}
local function sched(ms, fn) queue[#queue + 1] = { t = now + ms, fn = fn } end
local function pump(ms)
    local stop = now + ms
    while true do
        table.sort(queue, function(a, b) return a.t < b.t end)
        local q = queue[1]
        if not q or q.t > stop then break end
        table.remove(queue, 1)
        now = q.t
        q.fn()
    end
    now = stop
end
ExecuteInGameThreadWithDelay = sched
ExecuteWithDelay = sched
ExecuteInGameThread = function(fn) fn() end
os.clock = function() return now / 1000 + 100 end
local printed = {}
local realPrint = print
print = function(s) printed[#printed + 1] = s end
local function logHas(s) return table.concat(printed):find(s, 1, true) ~= nil end

local fails, checks = 0, 0
local function check(cond, what)
    checks = checks + 1
    if not cond then fails = fails + 1; realPrint("FAIL " .. what) end
end

-- Names, texts, arrays, params.
local function N(s) return { ToString = function() return s end, __s = s } end
FText, FName = N, N
local function A(items)
    return { items = items, ForEach = function(self, fn)
        for i, v in ipairs(self.items) do fn(i, { get = function() return v end }) end
    end }
end
local function P(v) return { get = function() return v end } end

-- Objects by path (StaticFindObject).
local objects = {}
local NULL = { IsValid = function() return false end }
local seq = 1000
local function slot()
    local s = { ZOrder = 3, bAutoSize = false, Padding = { Left = 0, Top = 0, Right = 0, Bottom = 0 },
        HorizontalAlignment = 0, VerticalAlignment = 0, LayoutData = {
        Anchors = { Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } },
        Offsets = { Left = 0, Top = 0, Right = 0, Bottom = 0 }, Alignment = { X = 0, Y = 0 } } }
    s.IsValid = function() return true end
    s.SetAnchors = function(_, a) s.LayoutData.Anchors = a end
    s.SetOffsets = function(_, o) s.LayoutData.Offsets = o end
    s.SetAlignment = function(_, a) s.LayoutData.Alignment = a end
    s.SetZOrder = function(_, z) s.ZOrder = z end
    s.SetAutoSize = function(_, b) s.bAutoSize = b end
    s.SetPadding = function(_, p) s.Padding = p end
    s.SetHorizontalAlignment = function(_, v) s.HorizontalAlignment = v end
    s.SetVerticalAlignment = function(_, v) s.VerticalAlignment = v end
    s.SetSize = function(_, v) s.Size = v end
    return s
end
local WORLD = { IsValid = function() return true end }
local function obj(cls, nm, path, fields)
    local o = fields or {}
    o.__cls, o.__name, o.__path = cls, nm, path
    o.IsValid = function() return not o.__dead end
    o.GetFName = function() return N(nm) end
    o.GetClass = function() return cls end
    o.GetFullName = function() return cls.short .. " " .. path end
    o.__vis = o.__vis or 0
    o.__op = 1.0
    o.GetVisibility = function() return o.__vis end
    o.SetVisibility = function(_, v) o.__vis = v end
    o.SetRenderOpacity = function(_, v) o.__op = v end
    o.SetRenderTranslation = function(_, t) o.__tr = t end
    o.SetRenderScale = function(_, v) o.__scale = v end
    o.SetClipping = function(_, v) o.__clip = v end
    o.ForceLayoutPrepass = o.ForceLayoutPrepass or function() end
    o.GetRenderOpacity = function() return o.__op end
    o.IsHovered = function() return o.__hover == true and o.__vis == 0 end   -- only hit-testable widgets get hovered
    o.GetWorld = function() return o.__world or NULL end
    o.__world = o.__world or WORLD
    o.GetParent = function() return o.__parent or NULL end
    o.GetOwningPlayer = function() return NULL end
    objects[path] = o
    if cls.init then cls.init(o) end
    return o
end
local function new(cls, outer)
    seq = seq + 1
    local nm = cls.short .. "_" .. seq
    local o = obj(cls, nm, (outer or "/Engine/Transient") .. "." .. nm)
    o.__made = true   -- made while running: never to be looked up by path
    return o
end
local function class(path, init)
    local c = { short = path:match("[%.]([%w_]+)$"), init = init }
    c.IsValid = function() return true end
    c.GetFName = function() return N(c.short) end
    c.GetFullName = function() return "Class " .. path end
    objects[path] = c
    return c
end
local lookups, misses = {}, {}
StaticFindObject = function(p)
    lookups[p] = (lookups[p] or 0) + 1
    local o = objects[p]
    if not o or o.__dead then misses[#misses + 1] = p return NULL end
    return o
end
local ROOT = "/Engine/Transient.SBZGameEngine_1:PD3_GameInstance_C_1.WBP_UI_SM_GameStart_C_1.WidgetTree_1."

local function panel(o)
    o.__kids = {}
    o.AddChild = function(_, w)
        if w.__parent and w.__parent.__kids then w.__parent:RemoveChild(w) end
        o.__kids[#o.__kids + 1] = w
        w.__parent = o
        w.Slot = slot()
        return w.Slot
    end
    o.RemoveChild = function(_, w)
        for i, x in ipairs(o.__kids) do if x == w then table.remove(o.__kids, i); w.__parent = nil; return true end end
        return false
    end
    o.ClearChildren = function() for _, x in ipairs(o.__kids) do x.__parent = nil end o.__kids = {} end
    o.GetChildrenCount = function() return #o.__kids end
    o.GetChildAt = function(_, i) return o.__kids[i + 1] or NULL end
end
local K = {}
K.canvas = class("/Script/UMG.CanvasPanel", panel)
K.vbox = class("/Script/UMG.VerticalBox", panel)
K.wrap = class("/Script/UMG.WrapBox", function(o)
    panel(o)
    o.bUseExplicitWrapSize, o.WrapSize = false, 500
    o.SetInnerSlotPadding = function(_, v) o.__inner = v end
end)
K.hbox = class("/Script/UMG.HorizontalBox", panel)
K.spacer = class("/Script/UMG.Spacer")
K.border = class("/Script/UMG.Border", function(o)
    panel(o)
    o.SetBrushColor = function(_, c) o.__color = c end
    o.SetPadding = function(_, p) o.__pad = p end
end)
K.scroll = class("/Script/UMG.ScrollBox", function(o)
    panel(o)
    for _, m in ipairs({ "SetOrientation", "SetScrollBarVisibility", "SetAllowOverscroll", "SetAnimateWheelScrolling",
        "SetScrollWhenFocusChanges", "SetConsumeMouseWheel", "SetAlwaysShowScrollbar", "SetScrollbarThickness" }) do o[m] = function(_, v) o["__" .. m] = v end end
    o.ScrollToStart = function() end
end)
K.text = class("/Script/Starbreeze.SBZUITextBlock", function(o)
    o.Font = { Size = 12, TypefaceFontName = N("BoldPro"), FontObject = { __name = "DINPro-CondMedium_Font" } }
    o.SetText = function(_, t) o.__text = t.__s end
    o.GetText = function() return N(o.__text or "") end
    -- like the game: the font is copied in (changing the text's Font afterwards changes only this text)
    o.SetFont = function(_, f) o.Font = { Size = f.Size, TypefaceFontName = f.TypefaceFontName, FontObject = f.FontObject } end
    o.SetColorAndOpacity = function(_, c) o.__color = c.SpecifiedColor end
    o.SetAutoWrapText = function(_, b) o.__wrap = b end
    o.SetTextTransformPolicy = function(_, v) o.__transform = v end
    o.GetParent = function() return o.__parent or NULL end
end)
K.sizebox = class("/Script/UMG.SizeBox", function(o)
    panel(o)
    o.SetHeightOverride = function(_, v) o.__h = v end
    o.SetWidthOverride = function(_, v) o.__w = v end
    o.SetMinDesiredWidth = function(_, v) o.__minw = v end
end)
K.navbtn = class("/Game/UI/Widgets/StateMachine/Loadout/WeaponCustomization/WBP_Local_Navbar_Button.WBP_Local_Navbar_Button_C", function(o)
    o.Title_T = new(K.text, o.__path)
    o.Root_SB = new(K.sizebox, o.__path)
    o.Root_SB.__minw = 167
    o.MinWidth, o.IsSecondLayer = 0, false
    o.InitializeButton = function(_, t) o.Title_T:SetText(t) end
    o.SetActive = function(_, b) o.__active = b end
    o.SetButtonDisabled = function(_, b) o.__disabled = b end
end)
K.overlay = class("/Script/UMG.Overlay", panel)
K.info = class("/Game/DLCs/00272-InfoPanel/UI/WBP_Infopanel.WBP_Infopanel_C")
K.namesec = class("/Game/DLCs/00272-InfoPanel/UI/Sections/WBP_InfoPanelSection_Name.WBP_InfoPanelSection_Name_C")
K.traits = class("/Game/DLCs/00272-InfoPanel/UI/Sections/WBP_InfoPanel_Section_Traits.WBP_InfoPanel_Section_Traits_C")
K.dyn = class("/Script/UMG.DynamicEntryBox")
K.blur = class("/Script/UMG.BackgroundBlur", function(o)
    panel(o)
    o.SetBlurStrength = function(_, v) o.__blur = v end
end)
K.image = class("/Script/UMG.Image", function(o)
    o.SetColorAndOpacity = function(_, c) o.__color = c end
end)
K.chip = class("/Game/DLCs/00272-InfoPanel/UI/Traits/WBP_InfoPanel_Trait.WBP_InfoPanel_Trait_C", function(o)
    o.__vis = 4   -- the game's chips are hit-test invisible
    o.Text = new(K.text, o.__path)
    local root, inner = new(K.vbox, o.__path), new(K.hbox, o.__path)   -- Overlay_0 > HorizontalBox_0 > Text
    root:AddChild(inner)
    inner:AddChild(o.Text)
    o.Background_Image = new(K.image, o.__path)
    o.Img_Equipped = new(K.image, o.__path)
    o.Img_Equipped.__vis = 1
    -- like the game's: UpdateTrait makes the chip hit-test invisible again
    o.UpdateTrait = function(_, t, eq)
        o.Text:SetText(t); o.DefaultText = t; o.__equipped = eq; o.__vis = 4
        o.Img_Equipped.__vis = eq and 0 or 1
    end
    o.ForceLayoutPrepass = function() end
    o.GetDesiredSize = function() return { X = 22 + 9 * #(o.Text.__text or "") + (o.__equipped and 16 or 0), Y = 20 } end
end)
K.event = class("/Script/AkAudio.AkAudioEvent")
K.nav = class("/Game/UI/Widgets/StateMachine/Loadout/WeaponCustomization/WBP_Local_Navbar.WBP_Local_Navbar_C")
K.tile = class("/Script/Starbreeze.SBZTileView")
K.deco = class("/Script/Starbreeze.SBZInventoryItemDecorator")
K.skill = class("/Script/Starbreeze.SBZSkillData")
K.card = class("/Game/DLCs/00267-Roles/UI/Widgets/WBP_SkillButton.WBP_SkillButton_C")
K.screen = class("/Game/DLCs/00267-Roles/UI/Widgets/WBP_SkillPerkScreen.WBP_SkillPerkScreen_C")

-- Skills from the real dump.
local skills, byName = {}, {}
do
    local text = assert(read(SKILLS), "no skill dump at " .. SKILLS)
    local first = true
    for line in text:gmatch("[^\n]+") do
        if first then first = false else
            local f = {}
            for c in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = c end
            if f[1] == "skill" then
                local tags, group, game = {}, nil, {}
                for t in f[9]:gmatch("[^,]+") do
                    tags[#tags + 1] = { TagName = N(t) }
                    group = group or t:match("^UI%.SkillPerk%.(.+)$")
                    game[#game + 1] = t:match("^UI%.Prerequisite%.(.+)$")
                end
                local sk = obj(K.skill, f[2], "/Game/Skills/" .. f[2] .. "." .. f[2],
                    { AdditionalContextTagContainer = { GameplayTags = A(tags) }, __group = group, __title = f[4], __game = game,
                      PerkCost = tonumber(f[6]) or 0 })
                skills[#skills + 1] = sk
                byName[f[4]] = sk
            end
        end
    end
end
check(#skills == 148, "148 skills in the dump (" .. #skills .. ")")
-- our tags as tags.ini has them (lower case)
local ours = {}
for line in tagsText:gmatch("[^\n]+") do
    local k, v = line:gsub(";.*$", ""):match("^%s*([^=]-)%s*=%s*(.-)%s*$")
    if k and k ~= "order" and not k:lower():match("^group ") then
        ours[k:lower()] = {}
        for t in v:gmatch("[^,]+") do ours[k:lower()][#ours[k:lower()] + 1] = t:gsub("^%s+", ""):gsub("%s+$", "") end
    end
end
local function oursOf(sk) return ours[sk.__name:lower()] or {} end
-- a game tag's GEAR group: our tag of that name matches it too
local GROUP_OF = {}
for grp, list in pairs({ weapons = { "AR", "SMG", "LMG", "Shotgun", "Pistol", "Revolver", "Marksman" },
    ["weapon traits"] = { "Versatile", "Bruiser", "Mayhem", "Precision", "Tactical", "CQC", "Cannon" },
    deployables = { "Sentry", "AmmoBag", "MedicBag", "ArmorBag" }, tools = { "ECM", "Snitch", "Snowy" },
    throwables = { "Frag", "Flashbang", "Smoke", "Shock", "Knife", "BolaWrap" } }) do
    for _, g in ipairs(list) do GROUP_OF[g] = grp end
end
local function has(sk, tag)
    for _, t in ipairs(oursOf(sk)) do if t:lower() == tag:lower() then return true end end
    for _, g in ipairs(sk.__game) do if "g:" .. g == tag or GROUP_OF[g] == tag then return true end end
    return false
end
local GROUPS = { [0] = nil, "Cunning", "Firepower", "Logistics", "Ordnance", "Survival" }
-- the game's chip texts (as seen in the game; Snitch is longer than the mod's guess, to see it learned and the picker
-- laid out again)
local CHIP_TEXT = { AR = "Assault Rifle", SMG = "SMG", LMG = "LMG", Shotgun = "Shotgun", Pistol = "Pistol",
    Revolver = "Revolver", Marksman = "Marksman", Versatile = "Versatile", Bruiser = "Brutal", Mayhem = "Wild",
    Precision = "Precision", Tactical = "Tactical", CQC = "CQC", Cannon = "Lethal", Sentry = "Sentry Turret",
    AmmoBag = "Ammo Bag", MedicBag = "Medic Bag", ArmorBag = "Armor Bag", ECM = "ECM Jammer", Snitch = "Snitch Drone",
    Snowy = "Snowy", Frag = "Frag Grenade", Flashbang = "Flashbang Grenade", Smoke = "Smoke Grenade",
    Shock = "Shock Grenade", Knife = "Throwing Knife", BolaWrap = "Bola Wrangler" }

-- Hooks, key binds, new objects.
local hooks, notify, binds = {}, {}, {}
RegisterHook = function(path, fn) hooks[path] = fn; return 1, 2 end
NotifyOnNewObject = function(path, fn) notify[#notify + 1] = { path = path, fn = fn } end
Key = { LEFT_MOUSE_BUTTON = 1 }
RegisterKeyBind = function(k, fn) binds[k] = fn end
local hooksOn = true
local function fire(fn, lv) if hooksOn and hooks["/Script/UMG.ListView:" .. fn] then hooks["/Script/UMG.ListView:" .. fn](P(lv)) end end
local updates = 0
local chipsMade = 0
objects["/Script/UMG.Default__WidgetBlueprintLibrary"] = { IsValid = function() return true end,
    Create = function(_, ctx, cls)
        if cls == K.chip then chipsMade = chipsMade + 1 end
        return new(cls, ctx.__path .. ".WidgetTree")
    end }
local function firePanel(fn, box)
    local h = hooks[fn]
    if hooksOn and h then h(P(box)) end
end
StaticConstructObject = function(cls, outer) return new(cls, outer.__path or ROOT) end
local played = {}
objects["/Script/Starbreeze.Default__SBZSoundLibrary"] = { IsValid = function() return true end,
    Play2DSound = function(_, ev) played[#played + 1] = ev.__name; return 1 end }
-- the UI scale of a 2560 wide screen (the user's): a ticker moves in steps of 1 / 1.333
local UI_SCALE = 2560 / 1920
objects["/Script/UMG.Default__WidgetLayoutLibrary"] = { IsValid = function() return true end,
    GetViewportScale = function() return UI_SCALE end }
objects["/Script/UMG.Default__UserObjectListEntryLibrary"] = { IsValid = function() return true end,
    GetListItemObject = function(_, card) return card.__item or NULL end }
local SND_FOCUS = obj(K.event, "PLACEHOLDER_UI_highlight", "/Game/WwiseAudio/Events/UI/PLACEHOLDER_UI_highlight.PLACEHOLDER_UI_highlight")
local SND_CLICK = obj(K.event, "UI_Gen_Click", "/Game/WwiseAudio/Events/UI/UI_Gen_Click.UI_Gen_Click")

-- the frames: lists give their cards their items
local lists = {}
local function frame()
    for _, lv in ipairs(lists) do if not lv.__dead then lv.frame() end end
    sched(7, frame)
end
sched(7, frame)

local function newScreen(n)
    local sp = ROOT .. "WBP_SkillPerkScreen_C_" .. n
    local scr = obj(K.screen, "WBP_SkillPerkScreen_C_" .. n, sp)
    local wt = sp .. ".WidgetTree_" .. n
    scr.WidgetTree = { IsValid = function() return true end, __path = wt }
    local canvas = obj(K.canvas, "CanvasPanel_0", wt .. ".CanvasPanel_0")
    local lv = obj(K.tile, "ListView", wt .. ".ListView", { items = {}, EntryWidth = 215 })   -- 4 cards a row
    canvas:AddChild(lv)
    lv.Slot.LayoutData = { Anchors = { Minimum = { X = 0.5, Y = 0 }, Maximum = { X = 0.5, Y = 1 } },
        Offsets = { Left = -864, Top = 310, Right = 860, Bottom = 104 }, Alignment = { X = 0, Y = 0 } }
    lv.Slot.ZOrder = 0
    local nav = obj(K.nav, "Navbar_SubCategory", wt .. ".Navbar_SubCategory", { ActiveIndex = 0 })
    canvas:AddChild(nav)
    local info = obj(K.info, "WBP_Infopanel", wt .. ".WBP_Infopanel")
    canvas:AddChild(info)
    info.Slot.LayoutData = { Anchors = { Minimum = { X = 0.5, Y = 0 }, Maximum = { X = 0.5, Y = 1 } },
        Offsets = { Left = 864, Top = 300, Right = 400, Bottom = 100 }, Alignment = { X = 1, Y = 0.5 } }   -- as in the game
    -- its insides (as probed live): VBox_Header > [HBox > Name section (Text), Traits section > DynamicEntryBox]; the
    -- skill it shows in ItemDeco.ItemData. The game shows the skill under the mouse (cards never say they're hovered):
    -- info.__show(skill) fills the box again with the game's chips (long names), collapsed for a skill without any.
    scr.WBP_Infopanel = info
    info.VBox_Header = obj(K.vbox, "VBox_Header", wt .. ".WBP_Infopanel.VBox_Header")
    local hb = new(K.hbox, wt)
    info.VBox_Header:AddChild(hb)
    local ns = new(K.namesec, wt)
    hb:AddChild(ns)
    ns.Text = new(K.text, ns.__path)
    local ts = new(K.traits, wt)
    info.VBox_Header:AddChild(ts)
    ts.__vis = 1
    local dyn = new(K.dyn, ts.__path)
    ts.DynamicEntryBox = dyn
    dyn.__entries = {}
    dyn.GetAllEntries = function() local t = {} for i, e in ipairs(dyn.__entries) do t[i] = e end return t end
    dyn.BP_CreateEntry = function()
        local e = new(K.chip, dyn.__path)
        dyn.__entries[#dyn.__entries + 1] = e
        return e
    end
    dyn.RemoveEntry = function(_, w)
        for i, e in ipairs(dyn.__entries) do if e == w then table.remove(dyn.__entries, i) return end end
    end
    info.ItemDeco = { IsValid = function() return true end, ItemData = NULL }
    info.__traits, info.__dyn = ts, dyn
    info.__show = function(sk)
        info.ItemDeco.ItemData = sk
        ns.Text:SetText(N(sk.__title:upper()))
        dyn.__entries = {}
        for _, g in ipairs(sk.__game) do
            local e = new(K.chip, dyn.__path)
            e:UpdateTrait(N(CHIP_TEXT[g] or g), false)
            dyn.__entries[#dyn.__entries + 1] = e
        end
        ts.__vis = #sk.__game > 0 and 4 or 1
    end
    nav.Slot.LayoutData = { Anchors = { Minimum = { X = 0.5, Y = 0 }, Maximum = { X = 0.5, Y = 0 } },
        Offsets = { Left = -864, Top = 230, Right = 1114, Bottom = 50 }, Alignment = { X = 0, Y = 0 } }
    nav.Panel_ButtonContainer = obj(K.hbox, "Panel_ButtonContainer", wt .. ".Navbar_SubCategory.Panel")
    -- the group tabs as in the game: WidgetTree.RootWidget (Root_SB) > Content_O (an overlay), the title in Title_T
    local TAB_NAMES = { "All", "Cunning", "Firepower", "Logistics", "Ordnance", "Survival" }
    for i = 1, 6 do
        local b = new(K.navbtn, wt)
        b.FocusedAudioEvent, b.ClickedAudioEvent = SND_FOCUS, SND_CLICK
        b.Title_T:SetText(N(TAB_NAMES[i]))
        b.Content_O = new(K.overlay, b.__path)
        b.Root_SB:AddChild(b.Content_O)
        b.WidgetTree = { IsValid = function() return true end, __path = b.__path .. ".WidgetTree", RootWidget = b.Root_SB }
        nav.Panel_ButtonContainer:AddChild(b)
    end
    -- the points ring (WBP_RoleCardRibbon > WBP_SkillPointText > Text_Skillpoints)
    local ribbon = obj(K.overlay, "WBP_RoleCardRibbon", wt .. ".WBP_RoleCardRibbon")
    ribbon.WBP_SkillPointText = obj(K.overlay, "WBP_SkillPointText", wt .. ".WBP_RoleCardRibbon.WBP_SkillPointText")
    ribbon.WBP_SkillPointText.Text_Skillpoints = new(K.text, ribbon.WBP_SkillPointText.__path)
    ribbon.WBP_SkillPointText.Text_Skillpoints:SetText(N("0"))
    scr.WBP_RoleCardRibbon = ribbon
    scr.ListView, scr.Navbar_SubCategory = lv, nav
    lv.GetNumItems = function() return #lv.items end
    lv.GetItemAt = function(_, i) return lv.items[i + 1] or NULL end
    lv.GetIndexForItem = function(_, it) for i, x in ipairs(lv.items) do if x == it then return i - 1 end end return -1 end
    lv.RemoveItem = function(_, it) for i, x in ipairs(lv.items) do if x == it then table.remove(lv.items, i) return end end end
    lv.ClearListItems = function() lv.items = {}; fire("ClearListItems", lv) end
    lv.AddItem = function(_, it) lv.items[#lv.items + 1] = it; fire("AddItem", lv) end
    lv.ScrollToTop = function() lv.__top = (lv.__top or 0) + 1 end
    -- 12 cards on screen, recycled: each frame a card shows the item at (scroll offset + its place); a new item clears
    -- its tag box and adds the game's chips
    lv.cards, lv.offset = {}, 0
    for i = 1, 12 do
        local c = obj(K.card, "WBP_SkillButton_C_" .. i, wt .. ".WBP_SkillButton_C_" .. i)
        c.WBox_Tags = obj(K.wrap, "WBox_Tags", c.__path .. ".WidgetTree.WBox_Tags")
        c.WBP_InfoPanel_Trait_Elipsis = new(K.chip, c.__path .. ".WidgetTree")
        c.WBP_InfoPanel_Trait_Elipsis.__vis = 2
        c.PreviewSkillData = byName["Annihilation"]   -- the designer preview: the same on every card
        c.IsHovered = function() return false end   -- as in the game: the info panel follows the mouse instead
        lv.cards[i] = c
    end
    lv.frame = function()
        for i, c in ipairs(lv.cards) do
            local it = lv.items[lv.offset + i]
            if c.__item ~= it then
                c.__item = it
                if it then
                    lv.clears = (lv.clears or 0) + 1
                    c.WBox_Tags:ClearChildren()
                    firePanel("/Script/UMG.PanelWidget:ClearChildren", c.WBox_Tags)
                    c.WBP_InfoPanel_Trait_Elipsis.__vis = 2
                    for _, g in ipairs(it.ItemData.__game) do
                        local chip = new(K.chip, c.__path .. ".WidgetTree")
                        chip:UpdateTrait(N(CHIP_TEXT[g] or g), false)
                        c.WBox_Tags:AddChild(chip)
                        firePanel("/Script/UMG.WrapBox:AddChildToWrapBox", c.WBox_Tags)
                    end
                end
            end
        end
    end
    lists[#lists + 1] = lv
    lv.GetDisplayedEntryWidgets = function()
        local out = {}
        for _, c in ipairs(lv.cards) do if c.__item then out[#out + 1] = P(c) end end
        return out
    end
    scr["Update Items"] = function()
        updates = updates + 1
        local g = GROUPS[nav.ActiveIndex]
        lv:ClearListItems()
        for _, sk in ipairs(skills) do
            if not g or sk.__group == g then
                seq = seq + 1
                lv:AddItem(obj(K.deco, "Deco_" .. seq, "/Engine/Transient.Deco_" .. seq,
                    { ItemData = sk, bIsEquipped = sk.__equipped == true, bIsDefault = sk.__free == true, Cost = 0 }))
            end
        end
    end
    return scr, lv, nav, canvas
end

-- ---------------------------------------------------------------- run

dofile(MOD .. "Scripts/main.lua")
check(logHas("1.0 loaded") and logHas("match all, cards animated)"), "loaded line (match all, cards animated)")
check(logHas("3 columns,"), "three columns by default")
check(logHas("tags.ini read: 148 skills"), "tags.ini: 148 skills (group lines aren't skills)")
check(not logHas("more than two tags"), "no skill over two tags")
check(hooks["/Script/UMG.ListView:AddItem"] ~= nil and hooks["/Script/UMG.PanelWidget:ClearChildren"] ~= nil and
    hooks["/Script/UMG.WrapBox:AddChildToWrapBox"] ~= nil, "list and tag box hooks registered")
check(binds[Key.LEFT_MOUSE_BUTTON] ~= nil, "mouse bind registered")

local tmpl = obj(K.screen, "Default__WBP_SkillPerkScreen_C", "/Game/DLCs/00267-Roles/UI/Widgets/WBP_SkillPerkScreen.Default__WBP_SkillPerkScreen_C")
notify[1].fn(tmpl)
local scr, lv, nav, canvas = newScreen(1)
scr.__vis = 1
notify[1].fn(scr)
pump(1000)
check(#canvas.__kids == 3, "nothing added in the hidden screen's first second")
pump(1000)
check(#canvas.__kids == 4, "picker built ahead while the screen is still hidden (" .. #canvas.__kids .. ")")
local panel = canvas.__kids[4]
check(panel and panel.__op == 0, "picker invisible while the screen is hidden")
check(logHas("screen still hidden") and logHas("400 wide, 3 columns, 52 pills, 2 tabs, blurred"), "log: built while hidden, 400 wide, 52 pills, blurred")

-- the parts, as the skill info panel: blur > black at half > [// FILTER, count | RESET, green line, text, tabs, pages]
local shade = panel.__kids and panel.__kids[1]
local box = shade and shade.__kids and shade.__kids[1]
check(panel.__cls == K.blur and panel.__blur == 30, "the info panel's blur (30)")
check(shade and shade.__cls == K.border and shade.__color and shade.__color.A == 0.5 and shade.__color.R == 0 and
    shade.__pad and shade.__pad.Left == 16 and shade.__pad.Top == 16, "black at half over it, 16 around the content")
check(box and box.__cls == K.vbox and #box.__kids == 6, "the picker's box: six parts (" .. (box and #box.__kids or 0) .. ")")
local typeRow, nameRow, bar, desc, tabRow, sb = table.unpack(box.__kids)
local typeT, matchB = typeRow.__kids[1], typeRow.__kids[2]
local countT, resetB = nameRow.__kids[1], nameRow.__kids[2]
-- a drawn button: SizeBox > Overlay > [fill, 4 lines, 8 marks (two a corner: TL, TR, BL, BR), a row of label texts]
local LOOK = {
    match = { fill = { R = 0.003, G = 0.007, B = 0.005, A = 0.92 }, line = { R = 0.12, G = 0.13, B = 0.13, A = 1 },
        mark = { R = 1, G = 1, B = 1, A = 1 }, text = { R = 0.4, G = 0.41, B = 0.41, A = 1 } },
    reset = { fill = { R = 0.05, G = 0.008, B = 0.002, A = 0.92 }, line = { R = 0.8, G = 0.117, B = 0.021, A = 0.45 },
        mark = { R = 0.8, G = 0.117, B = 0.021, A = 1 }, text = { R = 1, G = 0.88, B = 0.82, A = 1 } },
}
local function same(c, d)
    return c and d and math.abs(c.R - d.R) < 1e-6 and math.abs(c.G - d.G) < 1e-6 and math.abs(c.B - d.B) < 1e-6 and
        math.abs(c.A - d.A) < 1e-6
end
local function btnRow(b) local ov = b.__kids[1]; return ov.__kids[#ov.__kids] end
local function btnLabel(b)
    local t = {}
    for _, x in ipairs(btnRow(b).__kids) do t[#t + 1] = x.__text end
    return table.concat(t, " ")
end
local function btnFill(b) return b.__kids[1].__kids[1] end
local function btnMark(b, i) return b.__kids[1].__kids[5 + i] end
local function btnOk(b, label, look)
    local ov = b.__kids and b.__kids[1]
    if not (b.__cls == K.sizebox and b.__minw == 120 and b.__w == nil and b.__h == 28 and ov and ov.__cls == K.overlay and
        #ov.__kids == 14) then return false, "shape" end
    local fill = ov.__kids[1]
    if not (fill.__cls == K.border and same(fill.__color, look.fill) and fill.Slot.Padding.Left == 3 and
        fill.Slot.HorizontalAlignment == 0 and fill.Slot.VerticalAlignment == 0 and fill.__vis == 0) then return false, "fill" end
    local top, left = ov.__kids[2], ov.__kids[4]
    if not (top.__pad.Top == 1 and top.Slot.VerticalAlignment == 1 and top.Slot.HorizontalAlignment == 0 and
        left.__pad.Left == 1 and left.Slot.HorizontalAlignment == 1 and top.__vis == 3 and same(top.__color, look.line)) then
        return false, "outline" end
    for i = 6, 13 do
        local m = ov.__kids[i]
        if not (same(m.__color, look.mark) and m.Slot.Padding.Left == 3 and (m.__pad.Left == 5 or m.__pad.Top == 5)) then
            return false, "mark " .. i end
    end
    local row = ov.__kids[14]
    if not (row.__cls == K.hbox and row.Slot.HorizontalAlignment == 2 and row.Slot.VerticalAlignment == 2 and
        row.Slot.Padding.Left == 14 and row.Slot.Padding.Right == 14 and row.__vis == 3) then return false, "label row" end
    if btnLabel(b) ~= label then return false, "label " .. btnLabel(b) end
    local t = row.__kids[1]
    if not (t.Font.Size == 12 and t.Font.TypefaceFontName.__s == "MediumPro" and same(t.__color, look.text)) then
        return false, "label font" end
    return true
end
local tabE, tabG = tabRow.__kids[1], tabRow.__kids[2]
local pageE, pageG = sb.__kids[1], sb.__kids[2]
check(typeRow.__cls == K.hbox and typeT.Slot.Size.SizeRule == 1 and typeRow.Slot.Padding.Bottom == 4, "first line: // FILTER filling it, MATCH at its right")
check(typeT.__cls == K.text and typeT.__text == "// FILTER" and typeT.Font.Size == 12 and
    typeT.Font.TypefaceFontName.__s == "MediumPro" and typeT.__color.R < 0.2 and typeT.__vis == 3 and
    typeT.Font.FontObject.__name == "DINPro-CondMedium_Font", "// FILTER: the game's font, MediumPro 12, grey, not in the mouse's way")
check(countT.__cls == K.text and countT.Font.Size == 18 and countT.Font.TypefaceFontName.__s == "BoldPro" and
    countT.__color.R == 1 and countT.Slot.Size.SizeRule == 1 and countT.Slot.VerticalAlignment == 2, "the count: BoldPro 18, white, fills its row")
local bOk, bWhy = btnOk(resetB, "RESET", LOOK.reset)
check(bOk, "RESET drawn like UNEQUIP in orange: outline, dark fill set in, corner marks, at least 120 wide, 28 tall " .. tostring(bWhy))
bOk, bWhy = btnOk(matchB, "MATCH ALL", LOOK.match)
check(bOk, "MATCH drawn the same in grey and white, says MATCH ALL " .. tostring(bWhy))
local mval = btnRow(matchB).__kids[2]
check(mval.Font.TypefaceFontName.__s == "BoldPro" and mval.Font.Size == 12 and mval.__color.G == 1 and mval.__color.R == 0.036 and
    mval.Slot.Padding.Left == 5, "MATCH's value: BoldPro 12, green, a little apart")
check(resetB.__op == 0.3 and matchB.__op == 1, "RESET faded out without picks, MATCH not")
check(lv.__op == 0, "the list hidden with the hidden screen (its cards come in when it shows)")
check(bar.__kids[1].__cls == K.border and bar.__kids[1].__color.G == 1 and bar.__kids[1].__pad.Top == 2 and
    bar.__kids[1].Slot.VerticalAlignment == 1 and bar.__kids[2].__color.A == 0.5 and bar.__kids[2].__pad.Top == 1 and
    bar.__kids[2].Slot.VerticalAlignment == 2 and bar.Slot.Padding.Top == 8 and bar.Slot.Padding.Bottom == 8,
    "the green line: thick 2 px on top, thin 1 px at half in the middle, 8 above and below")
local function share() return bar.__kids[1].Slot.Size.Value end
check(math.abs(share() - 0.3) < 1e-6 and math.abs(bar.__kids[2].Slot.Size.Value - 0.7) < 1e-6, "no picks: thick part 0.3 (the info panel's)")
check(desc.__cls == K.text and desc.Font.Size == 13 and desc.__wrap == true and math.abs(desc.__color.G - 0.815) < 0.001 and
    desc.__transform == 0 and desc.__text == "Pick tags to move the skills with them to the top.", "the text: MediumPro 13, warm, wrapped, as written")
check(tabE.__cls == K.navbtn and tabG.__cls == K.navbtn and tabE.Title_T.__text == "Effects" and tabG.Title_T.__text == "Gear" and
    tabE.Root_SB.__h == 34 and tabE.Root_SB.__minw == 0 and tabE.Slot.Size.SizeRule == 1 and tabG.Slot.Size.SizeRule == 1,
    "two tabs: Effects, Gear (34 tall, sharing the row)")
check(tabE.__active == true and tabG.__active == false and tabRow.__vis == 4, "Effects tab lit")
check(sb.__cls == K.scroll and sb.__SetOrientation == 1 and sb.Slot.Size.SizeRule == 1 and #sb.__kids == 2,
    "a scroll box with a page per tab, taking the rest of the height")
check(sb.__SetScrollBarVisibility == 0 and sb.__SetAlwaysShowScrollbar == false, "scroll bar only when the pills don't fit")
check(pageE.__vis == 4 and pageG.__vis == 1, "Effects page shown, Gear page collapsed")
local L = panel.Slot.LayoutData
check(L.Offsets.Left == 14 and L.Offsets.Right == 400 and L.Offsets.Top == 300 and L.Offsets.Bottom == 100 and
    L.Anchors.Minimum.Y == 0 and L.Anchors.Maximum.Y == 1, string.format("picker right of the list, 400 wide, top and bottom as the info panel's (L%s R%s T%s B%s)",
    L.Offsets.Left, L.Offsets.Right, L.Offsets.Top, L.Offsets.Bottom))
check(lv.Slot.LayoutData.Offsets.Top == 310, "list left where it was")

-- screen shown: the picker fades and slides in, the pills rise in row by row
local UNIT = (400 - 32 - 4 - 2 * 4) / 3
local function pills(pg)
    local out = {}
    local function walk(w)
        if w.__cls == K.chip then out[#out + 1] = w end
        for _, k in ipairs(w.__kids or {}) do walk(k) end
    end
    walk(pg or sb)
    return out
end
local function pill(label)
    for _, w in ipairs(pills()) do if w.Text.__text == label then return w end end
    return nil
end
local firstP, lastP = pageE.__kids[2].__kids[1], pageE.__kids[#pageE.__kids].__kids[1]
scr.__vis = 0
scr["Update Items"](scr)
pump(80)
check(panel.__op > 0.2 and panel.__op < 1 and panel.__tr.X > 0, string.format("screen shown: the picker fades and slides in (%.2f, %.1f)", panel.__op, panel.__tr.X))
check(firstP.__op > 0 and firstP.__op < 1 and lastP.__op == 0 and lastP.__tr and lastP.__tr.Y == 8,
    string.format("pills rise in row by row (first row %.2f, last row %.2f, %s px down)", firstP.__op, lastP.__op, tostring(lastP.__tr and lastP.__tr.Y)))
check(lv.__op == 1 and lv.cards[12].__op < 1 and lv.cards[12].__tr and lv.cards[12].__tr.Y > 0,
    string.format("screen shown: the cards come in (last card %.2f, %.1f down)", lv.cards[12].__op, lv.cards[12].__tr and lv.cards[12].__tr.Y or -1))
pump(520)
check(lv.cards[1].__op == 1 and lv.cards[12].__op == 1 and lv.cards[1].__tr.Y == 0 and lv.cards[12].__tr.Y == 0, "cards in place")
check(panel.__op == 1 and panel.__tr.X == 0, "picker in place")
check(firstP.__op == 1 and lastP.__op == 1 and firstP.__tr.Y == 0 and lastP.__tr.Y == 0, "pills in place")

local function status() return countT.__text end
local function layoutCheck(pg)
    local titles, pillRows, rowsOk, wide = {}, 0, true, {}
    for i, w in ipairs(pg.__kids) do
        if w.__cls == K.text then
            titles[#titles + 1] = w.__text
            if not (w.Font.Size == 12 and w.__color.R < 0.2 and w.Slot.Padding.Bottom == 6 and
                w.Slot.Padding.Top == (i == 1 and 0 or 10)) then rowsOk = false end
        else
            pillRows = pillRows + 1
            local sum = 0
            for _, k in ipairs(w.__kids or {}) do
                sum = sum + k.Slot.Size.Value + k.Slot.Padding.Left + k.Slot.Padding.Right
                if k.__cls == K.chip and k.Slot.Size.Value > UNIT + 0.01 then wide[#wide + 1] = k.Text.__text end
            end
            if math.abs(sum - (3 * UNIT + 2 * 4)) > 0.01 then rowsOk = false end
        end
    end
    return titles, pillRows, rowsOk, wide
end
local tE, rE, okE, wE = layoutCheck(pageE)
local tG, rG, okG, wG = layoutCheck(pageG)
check(table.concat(tE, "|") == "// OFFENSE|// SURVIVAL|// CONTROL|// STEALTH|// UTILITY", "Effects groups from tags.ini: " .. table.concat(tE, "|"))
check(table.concat(tG, "|") == "// WEAPONS|// WEAPON TRAITS|// DEPLOYABLES|// TOOLS|// THROWABLES", "Gear groups: " .. table.concat(tG, "|"))
check(okE and okG, "rows line up with the three columns, group titles small and grey")
check(#pills(pageE) == 25 and #pills(pageG) == 27 and #wE + #wG == 0 and rE == 10 and rG == 11,
    string.format("25 + 27 pills in 10 + 11 rows, none wider than a column (%d + %d pills, %d + %d rows, wide: %s)",
    #pills(pageE), #pills(pageG), rE, rG, table.concat(wE, ", ") .. table.concat(wG, ", ")))
check(pageE.__kids[2].__kids[1].Text.__text == "Damage" and pageE.__kids[2].__kids[2].Text.__text == "Headshots" and
    pageE.__kids[2].__kids[3].Text.__text == "Anti-armor", "first row: Damage | Headshots | Anti-armor")
check(pill("Deployables") and pill("Tools") and pill("Deployables").__parent.__parent == pageE, "new tags Deployables and Tools on Effects")
check(pill("Flash") and pill("Assault") and pill("Bola") and pill("Flashbang Grenade") == nil, "short picker names (Assault, Flash, Bola)")
check(pill("Misc") ~= nil, "Misc tag in the picker")
local inner = pill("Damage").Text.__parent
check(inner.Slot.HorizontalAlignment == 2 and inner.Slot.Padding.Top == 2 and inner.Slot.Padding.Bottom == 2,
    "pill labels centered, pills a bit taller than card chips")
local function anyPicked()
    for _, w in ipairs(pills()) do if w.__equipped then return w.Text.__text end end
    return nil
end
local allVisible = true
for _, w in ipairs(pills()) do if w.__vis ~= 0 then allVisible = false end end
check(allVisible, "pills hit-testable (visible) although UpdateTrait made them invisible")
check(resetB.__op == 0.3 and matchB.__op == 1 and not anyPicked(), "nothing picked: RESET faded")
check(pill("Damage").__op == 1.0 and pill("Sentry").__op == 1.0, "All group: everything available")
check(status() == "148 SKILLS", "count without picks: " .. tostring(status()))

-- group Cunning: Damage and Sentry fade to grey, Stealth and Assault not
nav.ActiveIndex = 1
scr["Update Items"](scr)
check(lv.__op == 0, "another group: the list hidden at once (before it's drawn)")
pump(60)
check(lv.__op == 1 and lv.cards[1].__op > 0 and lv.cards[12].__op < 1, string.format("another group: its cards come in (%.2f, %.2f)", lv.cards[1].__op, lv.cards[12].__op))
check(pill("Damage").__op < 1 and pill("Damage").__op > 0.3, string.format("greying fades (%.2f)", pill("Damage").__op))
pump(340)
check(pill("Damage").__op == 0.3 and pill("Sentry").__op == 0.3, "Cunning: Damage, Sentry greyed")
check(pill("Stealth").__op == 1.0 and pill("Assault").__op == 1.0, "Cunning: Stealth, Assault available")
check(status() == "29 SKILLS", "Cunning count (counted down to it): " .. tostring(status()))
pump(200)
check(lv.cards[12].__op == 1 and lv.cards[12].__tr.Y == 0, "another group: cards in place")

-- hover: lighter (eased), the tabs' hover sound; not on a greyed pill, not on the hidden tab
local buttons = { resetB, matchB, tabE, tabG }
local function hover(w)
    for _, x in ipairs(pills()) do x.__hover = false end
    for _, x in ipairs(buttons) do x.__hover = false end
    panel.__hover = w ~= nil
    if w then w.__hover = true end
    pump(250)
end
played = {}
hover(pill("Stealth"))
check(pill("Stealth").Background_Image.__color and pill("Stealth").Background_Image.__color.R == 2.4, "hovered pill lighter")
check(played[1] == "PLACEHOLDER_UI_highlight" and #played == 1, "hover sound once (" .. table.concat(played, ",") .. ")")
hover(pill("Damage"))
check(pill("Stealth").Background_Image.__color.R == 1 and pill("Damage").Background_Image.__color.R == 1, "greyed pill: no hover look")
check(#played == 1, "greyed pill: no hover sound")
hover(pill("Assault"))
check(pill("Assault").Background_Image.__color.R == 1 and #played == 1, "a pill of the hidden Gear tab: no hover")
hover(matchB)
check(btnFill(matchB).__color.G > 0.04 and matchB.__kids[1].__kids[2].__color.R == 0.5 and #played == 2,
    "MATCH hovered: lighter fill and outline (eased), hover sound")
check(btnMark(matchB, 1).__tr.X == -2 and btnMark(matchB, 1).__tr.Y == -2 and btnMark(matchB, 8).__tr.X == 2 and
    btnMark(matchB, 8).__tr.Y == 2 and math.abs(btnMark(matchB, 1).__color.G - 1) < 1e-6 and math.abs(btnMark(matchB, 1).__color.R - 0.036) < 1e-6,
    "MATCH hovered: its corner marks open outward and turn green")
hover(resetB)
check(same(btnFill(resetB).__color, LOOK.reset.fill) and same(btnFill(matchB).__color, LOOK.match.fill) and #played == 2 and
    btnMark(matchB, 1).__tr.X == 0, "RESET without picks: no hover; MATCH back")
hover(nil)

local fadeAtClick
local function click(w)
    hover(w)
    binds[Key.LEFT_MOUSE_BUTTON]()
    fadeAtClick = lv.__op
    hover(nil)
    pump(700)
end

-- the Gear tab: its page, its button lit, its pills rise in; our buttons play no sound of ours (theirs do)
played = {}
hover(tabG)
binds[Key.LEFT_MOUSE_BUTTON]()
pump(40)
local gearFirst = pageG.__kids[2].__kids[1]
check(pageG.__vis == 4 and pageE.__vis == 1 and tabG.__active == true and tabE.__active == false, "Gear tab: its page shown, its button lit")
check(gearFirst.__op < 1 and gearFirst.__tr.Y > 0, string.format("Gear pills rise in (%.2f, %.1f)", gearFirst.__op, gearFirst.__tr.Y))
hover(nil)
pump(600)
check(gearFirst.__op == 1 and gearFirst.__tr.Y == 0 and #played == 0, "Gear pills in place, no sound of ours for the tab")
check(gearFirst.Text.__text == "Assault", "Gear starts with Assault")
click(pill("ECM Jammer"))
check(pill("ECM Jammer").__equipped == true and tabG.Title_T.__text == "Gear (1)" and tabE.Title_T.__text == "Effects",
    "a Gear pick: the tab says so (" .. tabG.Title_T.__text .. ")")
check(desc.__text == "Pick tags to move the skills with them to the top.", "the text stays as it is")
click(pill("ECM Jammer"))
check(pill("ECM Jammer").__equipped == false and tabG.Title_T.__text == "Gear", "unpicked")
hover(pill("Stealth"))
check(pill("Stealth").Background_Image.__color.R == 1, "Effects pills not hovered while Gear shows")
click(tabE)
check(pageE.__vis == 4 and pageG.__vis == 1 and tabE.__active == true and tabG.__active == false, "back on Effects")

-- what the picker should show, from the skill data: the Cunning skills with every pick, the tags found on them
local SIM_PICK = { AR = "Assault", Sentry = "Sentry", Frag = "Frag", Flashbang = "Flash", Smoke = "Smoke",
    Shock = "Shock", Knife = "Knife", BolaWrap = "Bola" }
local labelKey = { Snitch = "g:Snitch" }
for g, t in pairs(CHIP_TEXT) do labelKey[SIM_PICK[g] or t] = "g:" .. g end
local function keyOfLabel(l) return labelKey[l] or l:lower() end
local function hasAll(sk, tags)
    for _, t in ipairs(tags) do if not has(sk, keyOfLabel(t)) then return false end end
    return true
end
local function availWith(tags, group)
    local a = {}
    for _, sk in ipairs(skills) do
        if (group == nil or sk.__group == group) and hasAll(sk, tags) then
            for _, o in ipairs(oursOf(sk)) do a[o:lower()] = true end
            for _, g in ipairs(sk.__game) do a["g:" .. g] = true; if GROUP_OF[g] then a[GROUP_OF[g]] = true end end
        end
    end
    return a
end
local function greyRight(tags, group)
    local a = availWith(tags, group == nil and "Cunning" or group or nil)
    local picked = {}
    for _, t in ipairs(tags) do picked[keyOfLabel(t)] = true end
    for _, w in ipairs(pills()) do
        local l = w.Text.__text
        local k = keyOfLabel(l)
        local want = (not picked[k] and not a[k]) and 0.3 or 1.0
        if w.__op ~= want then return false, l .. " " .. tostring(w.__op) end
    end
    return true
end
local function order(tags, group)
    -- the list must be: skills with every pick first, then the most picks, the game's order otherwise
    local n, prevM = 0, math.huge
    local game = {}
    for _, sk in ipairs(skills) do if group == false or sk.__group == (group or "Cunning") then game[#game + 1] = sk end end
    local pos = {}
    for i, sk in ipairs(game) do pos[sk] = i end
    local ok, lastPos = true, 0
    for _, it in ipairs(lv.items) do
        local m = 0
        for _, t in ipairs(tags) do if has(it.ItemData, keyOfLabel(t)) then m = m + 1 end end
        if m > prevM then ok = false end
        if m == prevM and pos[it.ItemData] < lastPos then ok = false end
        if m == #tags and m > 0 then n = n + 1 end
        prevM, lastPos = m, pos[it.ItemData]
    end
    return ok, n
end
local u0 = updates
played = {}
click(pill("Stealth"))
check(updates == u0 + 1, "a pick refills the list once (" .. (updates - u0) .. ")")
check(pill("Stealth").__equipped == true and resetB.__op == 1, "Stealth picked (equipped look), RESET lit")
check(pill("Stealth").Img_Equipped.__vis == 1, "three columns: a picked pill is green without the check")
check(pill("Stealth").__vis == 0, "picked pills still clickable")
check(played[#played] == "UI_Gen_Click", "click sound")
check(lv.__op == 1.0 and lv.__tr.Y == 0, "the list back in place after a pick (" .. tostring(lv.__op) .. ")")
-- how many Cunning skills have every one of the tags (from tags.ini, so a tag edit doesn't break the counts)
local function cunningWith(...)
    local c = 0
    for _, sk in ipairs(skills) do
        if sk.__group == "Cunning" then
            local all = true
            for _, t in ipairs({ ... }) do if not has(sk, t) then all = false end end
            if all then c = c + 1 end
        end
    end
    return c
end
local nStealth = cunningWith("stealth")
local ok, n = order({ "Stealth" })
check(ok and n == nStealth and n > 10 and #lv.items == 29, "Stealth: " .. nStealth .. " matches on top, all 29 still listed (" .. n .. ")")
check(status() == nStealth .. " OF 29 SKILLS", "count: " .. tostring(status()))
check(tabE.Title_T.__text == "Effects (1)", "tab: " .. tabE.Title_T.__text)
check(math.abs(share() - nStealth / 29) < 1e-6 and math.abs(bar.__kids[2].Slot.Size.Value - (29 - nStealth) / 29) < 1e-6,
    string.format("the green line: thick part = the share that matches (%.3f)", share()))
local gOk, gWhy = greyRight({ "Stealth" })
check(gOk, "Stealth picked: only tags found with Stealth stay lit " .. tostring(gWhy))
check(pill("Hacking").__op == 1.0 and pill("ECM Jammer").__op == 1.0 and pill("Flash").__op == 1.0 and
    pill("Throwables").__op == 1.0 and pill("Tools").__op == 1.0 and pill("Hostages").__op == 0.3 and pill("Misc").__op == 0.3,
    "with Stealth: Hacking, ECM Jammer, Flash, Throwables, Tools (ECM skills) lit; Hostages, Misc greyed")
check(lv.__top and lv.__top >= 1, "list back to the top on a new pick")
local function dimmedRight(tags)
    for _, c in ipairs(lv.cards) do
        if c.__item then
            local hit = hasAll(c.__item.ItemData, tags)
            if c.__op ~= (hit and 1.0 or 0.4) then return false, c.__item.ItemData.__title end
        end
    end
    return true
end
local dOk, dWhy = dimmedRight({ "Stealth" })
check(dOk, "cards without Stealth greyed out to 0.4, the others not " .. tostring(dWhy))

-- a second pick narrows down: both. The cards: the list fades and lifts away, is filled again (hidden), then its
-- cards fade and rise in, one diagonal of the grid after the other, to their opacity
hover(pill("Marking"))
local u5 = updates
binds[Key.LEFT_MOUSE_BUTTON]()
pump(40)
check(lv.__op > 0 and lv.__op < 1 and lv.__tr.Y < 0 and updates == u5, string.format("a pick: the list fades and lifts away first (%.2f, %.1f)", lv.__op, lv.__tr.Y))
pump(60)
check(updates == u5 + 1, "then it's filled again, once")
pump(30)
local c1, c12 = lv.cards[1], lv.cards[12]
check(lv.__op == 1 and lv.__tr.Y == 0 and c1.__op > 0 and c1.__tr.Y < 16 and c12.__op == 0 and c12.__tr.Y == 16,
    string.format("then the cards come in, first card first (%.2f %.1f, last %.2f %.1f)", c1.__op, c1.__tr.Y, c12.__op, c12.__tr.Y))
hover(nil)
pump(700)
local inPlace = true
for _, c in ipairs(lv.cards) do if c.__tr.Y ~= 0 then inPlace = false end end
check(inPlace and lv.__op == 1, "all cards in place")
ok, n = order({ "Stealth", "Marking" })
check(ok and n == 1, "Stealth and Marking: 1 match, then the skills with one of them (" .. n .. ")")
check(lv.items[1].ItemData.__title == "Relay Node", "Relay Node (Marking + Stealth) first: " .. lv.items[1].ItemData.__title)
check(status() == "1 OF 29 SKILLS", "count: " .. tostring(status()))
check(tabE.Title_T.__text == "Effects (2)", "tab: " .. tabE.Title_T.__text)
check(math.abs(share() - 1 / 29) < 1e-6, string.format("the green line shrinks (%.3f)", share()))
gOk, gWhy = greyRight({ "Stealth", "Marking" })
check(gOk, "Stealth + Marking: only Relay Node's tags stay lit " .. tostring(gWhy))
dOk, dWhy = dimmedRight({ "Stealth", "Marking" })
check(dOk, "the cards came in to their opacity (greyed or not) " .. tostring(dWhy))
pump(1200)
check(pill("Snitch Drone") ~= nil, "the Snitch chip text learned from the cards (pill says Snitch Drone)")
check(pill("Snitch Drone") and math.abs(pill("Snitch Drone").Slot.Size.Value - (2 * UNIT + 4)) < 0.01,
    "picker laid out again: the longer label gets two columns")
check(pill("Stealth").__equipped == true and pill("Stealth").__vis == 0 and pill("Marking").__equipped == true, "picks kept")
check(pageE.__vis == 4 and pageG.__vis == 1 and tabE.__active == true, "laid out again: still on Effects")
tE, rE, okE = layoutCheck(pageE)
tG, rG, okG = layoutCheck(pageG)
check(okE and okG, "rows still line up")

-- our chips on the cards: each card's own skill (not the preview), game chips first (short names)
local shortSeen = 0
-- what a card should show: the game's chips (short names), then ours with the picked ones first; all of them, or as
-- many as fit with a "+N" chip for the rest (N = how many are left out), or just the game's and "..."; a hovered card
-- with more than fit: a ticker with all of them
local function picked(label) local pl = pill(label); return pl and pl.__equipped == true end
local function chipsRight()
    for _, c in ipairs(lv.cards) do
        local sk = c.__item and c.__item.ItemData
        if sk then
            local texts, tick = {}, false
            for _, ch in ipairs(c.WBox_Tags.__kids) do
                if ch.__vis ~= 1 and ch.__vis ~= 2 then
                    if ch.__cls == K.sizebox then
                        tick = true
                        for _, x in ipairs(ch.__kids[1].__kids) do if x.__vis ~= 1 and x.__vis ~= 2 then texts[#texts + 1] = x.Text.__text end end
                    else
                        texts[#texts + 1] = (ch.Text and ch.Text.__text)
                    end
                end
            end
            local game = {}
            for _, g in ipairs(sk.__game) do
                game[#game + 1] = SIM_PICK[g] or CHIP_TEXT[g] or g
                if SIM_PICK[g] then shortSeen = shortSeen + 1 end
            end
            local o = {}
            for _, x in ipairs(oursOf(sk)) do if picked(x) then o[#o + 1] = x end end
            for _, x in ipairs(oursOf(sk)) do if not picked(x) then o[#o + 1] = x end end
            local ell = c.WBP_InfoPanel_Trait_Elipsis.__vis ~= 2
            local t = table.concat(texts, ",")
            local ok = false
            for k = #o, 0, -1 do
                local want = { table.unpack(game) }
                for i = 1, k do want[#want + 1] = o[i] end
                if k < #o and not tick then want[#want + 1] = "+" .. (#o - k) end
                if t == table.concat(want, ",") and not ell and (k == #o or not tick) then ok = true break end
            end
            if not ok and #o > 0 and ell and t == table.concat(game, ",") then ok = true end
            if not ok then
                return false, sk.__title .. ": " .. t .. " / want " .. table.concat(game, ",") .. " + " .. table.concat(o, ",") .. " ... " .. tostring(ell)
            end
        end
    end
    return true
end
local cOk, cWhy = chipsRight()
check(cOk, "cards: game chips (short names), then the card's own tags, \"...\" when they don't fit " .. tostring(cWhy))
local damages = 0
for _, c in ipairs(lv.cards) do
    for _, ch in ipairs(c.WBox_Tags.__kids) do if (ch.Text and ch.Text.__text) == "Damage" and ch.__vis ~= 1 then damages = damages + 1 end end
end
check(damages == 0, "no Damage chips from the preview skill (Annihilation) in Cunning (" .. damages .. ")")

-- scrolling: cards get new skills; their chips follow in the next frame; chips are made only for cards that changed
pump(1000)
local made0, clears0 = chipsMade, lv.clears or 0
for step = 1, 17 do
    lv.offset = step
    pump(8)   -- one frame: the cards get their items, the tag box hooks fire
    pump(8)   -- the next frame: our chips
    local sOk, sWhy = chipsRight()
    if not sOk then check(false, "scroll step " .. step .. ": chips right one frame later " .. tostring(sWhy)) break end
    if not dimmedRight({ "Stealth", "Marking" }) then check(false, "scroll step " .. step .. ": greying right") break end
end
local madeN, changed = chipsMade - made0, (lv.clears or 0) - clears0
local maxOurs, maxAll = 0, 0
for _, sk in ipairs(skills) do
    maxOurs = math.max(maxOurs, #oursOf(sk)); maxAll = math.max(maxAll, #oursOf(sk) + #sk.__game)
end
-- per card at most: its plain chips, a ticker and its row (all of the card's chips, twice)
check(changed > 0 and madeN <= (maxOurs + 2 + 2 * maxAll) * changed, string.format("scrolling: chips made only for cards with a new skill (%d for %d cards)", madeN, changed))
check(shortSeen > 0, "short names checked on cards (" .. shortSeen .. ")")
local most = 0
for _, c in ipairs(lv.cards) do
    if c.__item then most = math.max(most, #c.WBox_Tags.__kids - #c.__item.ItemData.__game) end
end
check(most <= maxOurs + 1, "no card holds more chips of ours than its tags plus a ticker (" .. most .. ")")
lv.offset = 0
pump(100)

-- unpick Stealth; a greyed tag does nothing
local u1 = updates
click(pill("Stealth"))
ok, n = order({ "Marking" })
check(pill("Stealth").__equipped == false and ok and n == cunningWith("marking"), "click again unpicks Stealth: Marking only, " .. cunningWith("marking") .. " matches (" .. n .. ")")
gOk, gWhy = greyRight({ "Marking" })
check(gOk, "Marking alone: the tags found with Marking lit " .. tostring(gWhy))
local greyed
for _, w in ipairs(pills(pageE)) do if w.__op == 0.3 then greyed = w.Text.__text break end end
played = {}
click(pill(greyed))
check(greyed and pill(greyed).__equipped ~= true and updates == u1 + 1 and #played == 0,
    "a greyed tag (" .. tostring(greyed) .. ", never with Marking) can't be picked (no sound)")
local second
for _, w in ipairs(pills(pageE)) do
    local l = w.Text.__text
    if l ~= "Marking" and w.__op == 1.0 and not labelKey[l] then second = l break end
end
click(pill(second))
check(pill(second).__equipped == true, "a tag found with Marking picked: " .. tostring(second))
local both = 0
for _, it in ipairs(lv.items) do if hasAll(it.ItemData, { "Marking", second }) then both = both + 1 end end

-- an equip refills the list: the order stays, the list isn't hidden (same group and sort)
scr["Update Items"](scr)
check(lv.__op == 1, "an equip: the list stays (no cards coming in)")
pump(300)
ok, n = order({ "Marking", second })
check(ok and n == both and n > 0, "refill keeps the order (" .. n .. ")")
-- without hooks the checks still catch a refill and the cards
hooksOn = false
scr["Update Items"](scr)
pump(300)
ok, n = order({ "Marking", second })
check(ok and n == both, "no hooks: refill caught by the check (" .. n .. ")")
pump(200)
cOk, cWhy = chipsRight()
check(cOk, "no hooks: cards right after the check " .. tostring(cWhy))
hooksOn = true

-- RESET clears: game order, nothing greyed, the plain count; no sound of ours (the button plays its own)
played = {}
click(resetB)
ok, n = order({})
pump(200)
local undimmed = true
for _, c in ipairs(lv.cards) do if c.__op ~= 1.0 then undimmed = false end end
check(not anyPicked() and undimmed and ok and resetB.__op == 0.3 and played[#played] == "UI_Gen_Click" and resetB.__scale.X == 1,
    "RESET clears picks and greying (click sound), then fades")
check(status() == "29 SKILLS" and desc.__text == "Pick tags to move the skills with them to the top." and
    tabE.Title_T.__text == "Effects" and math.abs(share() - 0.3) < 1e-6, "after RESET: plain count, text, tab and line")
check(same(btnFill(resetB).__color, LOOK.reset.fill), "RESET doesn't stay lit")

-- a card animation setting the opacity back: greyed again
click(pill("Marking"))
pump(200)
local victim
for _, c in ipairs(lv.cards) do if c.__item and not has(c.__item.ItemData, "marking") then victim = c break end end
victim.__op = 1.0
pump(200)
check(victim.__op == 0.4, "a card set back to full opacity by the game is greyed again")
click(resetB)

-- MATCH ANY: each pick adds its skills; only tags no skill of the group has are greyed out; back to MATCH ALL
local function orderAny(tags)
    local n, prevM, ok, lastPos = 0, math.huge, true, 0
    local pos = {}
    local game = {}
    for _, sk in ipairs(skills) do if sk.__group == "Cunning" then game[#game + 1] = sk end end
    for i, sk in ipairs(game) do pos[sk] = i end
    for _, it in ipairs(lv.items) do
        local m = 0
        for _, t in ipairs(tags) do if has(it.ItemData, keyOfLabel(t)) then m = m + 1 end end
        if m > prevM or (m == prevM and pos[it.ItemData] < lastPos) then ok = false end
        if m > 0 then n = n + 1 end
        prevM, lastPos = m, pos[it.ItemData]
    end
    return ok, n
end
played = {}
local u2 = updates
hover(matchB)
binds[Key.LEFT_MOUSE_BUTTON]()
pump(20)
check(matchB.__scale.X < 1 and btnRow(matchB).__kids[2].__tr.Y < 0 and btnRow(matchB).__kids[2].__op < 1 and
    btnFill(matchB).__color.G > 0.1, string.format("MATCH clicked: a flash, a little smaller, ANY drops in (%.3f)", matchB.__scale.X))
hover(nil)
pump(700)
check(matchB.__scale.X == 1 and btnRow(matchB).__kids[2].__tr.Y == 0 and btnRow(matchB).__kids[2].__op == 1, "MATCH back as it was")
check(btnLabel(matchB) == "MATCH ANY" and played[#played] == "UI_Gen_Click" and updates == u2, "MATCH: says MATCH ANY, click sound, no refill without picks")
click(pill("Stealth"))
click(pill("Defense"))
local want2 = 0
for _, sk in ipairs(skills) do if sk.__group == "Cunning" and (has(sk, "stealth") or has(sk, "defense")) then want2 = want2 + 1 end end
ok, n = orderAny({ "Stealth", "Defense" })
check(ok and n == want2 and n > 14, string.format("MATCH ANY: Stealth or Defense, %d skills first, most picks first (%d)", want2, n))
check(status() == want2 .. " OF 29 SKILLS", "count: " .. tostring(status()))
local inGroup = availWith({}, "Cunning")
local greyOk = true
for _, w in ipairs(pills()) do
    local k = keyOfLabel(w.Text.__text)
    if w.__op ~= (inGroup[k] and 1.0 or 0.3) then greyOk = false end
end
check(greyOk, "MATCH ANY: only tags no Cunning skill has are greyed out")
local dimOk = true
for _, c in ipairs(lv.cards) do
    if c.__item then
        local hit = has(c.__item.ItemData, "stealth") or has(c.__item.ItemData, "defense")
        if c.__op ~= (hit and 1.0 or 0.4) then dimOk = false end
    end
end
check(dimOk, "MATCH ANY: cards with neither greyed out")
local u3 = updates
click(matchB)
ok, n = order({ "Stealth", "Defense" })
check(btnLabel(matchB) == "MATCH ALL" and updates == u3 + 1 and ok and status() == n .. " OF 29 SKILLS",
    "back to MATCH ALL with picks: ordered again (" .. n .. " with both)")
click(resetB)

-- Deployables also matches the skills with a deployable of the game's (Sentry, bags): group All
nav.ActiveIndex = 0
scr["Update Items"](scr)
pump(300)
click(pill("Deployables"))
local want = 0
for _, sk in ipairs(skills) do if has(sk, "deployables") then want = want + 1 end end
ok, n = order({ "Deployables" }, false)
local sentryOnly = byName["Shields Up"]
local at
for i, it in ipairs(lv.items) do if it.ItemData == sentryOnly then at = i end end
check(ok and n == want and n > 6 and at and at <= n, string.format("Deployables: %d matches, Shields Up (Sentry, no tag of ours) among them", n))
gOk, gWhy = greyRight({ "Deployables" }, false)
check(gOk, "Deployables: the tags found with it lit " .. tostring(gWhy))
click(resetB)

-- nothing looked up by path that was made while running, nothing looked up that's gone
local bad = {}
for p in pairs(lookups) do if objects[p] and objects[p].__made then bad[#bad + 1] = p end end
check(#bad == 0, "no path lookups of widgets made while running (" .. #bad .. ": " .. tostring(bad[1]) .. ")")
check(#misses == 0, "no lookups of paths that are gone (" .. #misses .. ": " .. tostring(misses[1]) .. ")")

-- the screen hides and shows again: the picker slides in again, the pills rise in again
scr.__vis = 1
pump(200)
check(panel.__op == 0, "screen hidden: picker invisible, ready to slide in again")
scr.__vis = 0
pump(100)
check(panel.__op > 0 and panel.__op < 1 and panel.__tr.X > 0 and lastP and pageE.__kids[#pageE.__kids].__kids[1].__op < 1,
    string.format("shown again: sliding in, pills rising (%.2f)", panel.__op))
pump(600)
check(panel.__op == 1 and panel.__tr.X == 0 and pageE.__kids[#pageE.__kids].__kids[1].__op == 1, "shown again: in place")

-- settings: no chips on cards, no game tags in the picker, picker off and on
write(MOD .. "settings.ini", settingsText:gsub("card_tags = true", "card_tags = false"))
pump(2500)
local function oursShown()
    for _, c in ipairs(lv.cards) do
        if c.__item then
            local shownN = 0
            for _, ch in ipairs(c.WBox_Tags.__kids) do if ch.__vis ~= 1 and ch.__vis ~= 2 then shownN = shownN + 1 end end
            if shownN ~= #c.__item.ItemData.__game then return true end
        end
    end
    return false
end
check(not oursShown(), "card_tags off: only the game's chips")
write(MOD .. "settings.ini", settingsText:gsub("match = all", "match = any"))
pump(2500)
check(btnLabel(matchB) == "MATCH ANY", "match = any in settings.ini: MATCH ANY")
write(MOD .. "settings.ini", settingsText:gsub("card_tags = true", "card_tags = false"))
pump(2500)
check(btnLabel(matchB) == "MATCH ALL", "match back to all")
write(MOD .. "settings.ini", settingsText:gsub("animate_cards = true", "animate_cards = false"))
pump(2500)
click(pill("Stealth"))
check(fadeAtClick == 0.5 and lv.__op == 1.0 and lv.cards[12].__tr.Y == 0, "animate_cards off: the list only dims while it's ordered (" .. tostring(fadeAtClick) .. ")")
click(pill("Stealth"))
click(tabG)
write(MOD .. "settings.ini", settingsText:gsub("game_tags = true", "game_tags = false"))
pump(2500)
check(#pills() == 25 and #pageG.__kids == 0 and tabRow.__vis == 1 and pageE.__vis == 4,
    "game_tags off: 25 pills, no Gear tab, back on Effects (" .. #pills() .. ")")
click(pill("Stealth"))
write(MOD .. "settings.ini", settingsText:gsub("enabled = true", "enabled = false"))
pump(2500)
undimmed = true
for _, c in ipairs(lv.cards) do if c.__op ~= 1.0 then undimmed = false end end
local longBack = true
for _, c in ipairs(lv.cards) do
    for _, ch in ipairs(c.WBox_Tags.__kids) do
        if ch.__vis ~= 1 and ch.__vis ~= 2 then
            for _, short in pairs(SIM_PICK) do if (ch.Text and ch.Text.__text) == short then longBack = false end end
        end
    end
end
check(panel.__vis == 1 and undimmed and not oursShown() and lv.__op == 1.0, "off: picker hidden, nothing greyed, our chips hidden")
check(longBack, "off: the game's long chip names back")
write(MOD .. "settings.ini", settingsText)
pump(2500)
check(panel.__vis == 0 and panel.__op == 1 and not anyPicked() and resetB.__op == 0.3 and tabRow.__vis == 4 and
    #pills(pageG) == 27, "on again: picker back with both tabs, no picks")
cOk, cWhy = chipsRight()
check(cOk, "on again: our chips back " .. tostring(cWhy))

-- a tag added in tags.ini shows up in the picker, under More
write(MOD .. "tags.ini", tagsText:gsub("DA_Firepower_Crackshot = Damage", "DA_Firepower_Crackshot = Damage, Favorites"))
pump(2500)
tE = layoutCheck(pageE)
check(pill("Favorites") ~= nil and tE[#tE] == "// MORE", "new tag in the picker, under More (" .. tostring(tE[#tE]) .. ")")

-- more tags than room on a card: as many as fit and "+N", nothing moves; the card under the mouse: a ticker (clipped)
-- rests at its start, slides at a steady pace until its last chip shows, rests, fades out and starts over
local function tickerOf(c)
    for _, ch in ipairs(c.WBox_Tags.__kids) do if ch.__cls == K.sizebox and ch.__vis ~= 1 then return ch end end
end
local function plusCard(needGame)
    for _, c in ipairs(lv.cards) do
        local sk = c.__item and c.__item.ItemData
        if sk and (not needGame or #sk.__game > 0) then
            for _, ch in ipairs(c.WBox_Tags.__kids) do
                if ch.__cls ~= K.sizebox and ch.__vis ~= 1 and ch.__vis ~= 2 and ch.Text and
                    tostring(ch.Text.__text or ""):match("^%+%d+$") then return c end
            end
        end
    end
end
-- the mouse over a card: the info panel shows its skill (the game's way of following the mouse)
local info = scr.WBP_Infopanel
local function hover(c) info.__show(c.__item.ItemData) end
local function quietCard()
    for _, c in ipairs(lv.cards) do
        local sk = c.__item and c.__item.ItemData
        if sk and #oursOf(sk) > 0 then
            local plus = false
            for _, ch in ipairs(c.WBox_Tags.__kids) do
                if ch.__cls ~= K.sizebox and ch.__vis ~= 1 and ch.__vis ~= 2 and ch.Text and
                    tostring(ch.Text.__text or ""):match("^%+%d+$") then plus = true end
            end
            if not plus then return c end
        end
    end
end
-- the info panel: the game's chips, then all of ours (picked first); its section shown when it has any
local function panelRight(sk)
    local texts = {}
    for _, e in ipairs(info.__dyn.__entries) do texts[#texts + 1] = e.Text.__text end
    local want = {}
    for _, g in ipairs(sk.__game) do want[#want + 1] = CHIP_TEXT[g] or g end
    for _, x in ipairs(oursOf(sk)) do if picked(x) then want[#want + 1] = x end end
    for _, x in ipairs(oursOf(sk)) do if not picked(x) then want[#want + 1] = x end end
    local t, w = table.concat(texts, ","), table.concat(want, ",")
    local secOk = (#want > 0) == (info.__traits.__vis ~= 1)
    return t == w and secOk, t .. " / want " .. w .. " / section " .. tostring(info.__traits.__vis)
end
nav.ActiveIndex = 5   -- Survival
scr["Update Items"](scr)
pump(1000)
local still = true
for _, c in ipairs(lv.cards) do if tickerOf(c) then still = false end end
local pc = plusCard()
check(still and pc ~= nil, "no tickers without the mouse; a Survival card shows \"+N\"")
local tk
if pc then
    hover(pc)
    pump(40)
    tk = tickerOf(pc)
    if tk then
        -- it opens from the still row's width; the chips that were behind "+N" fade in
        local w0 = tk.__w
        local hidden = 0
        for _, c in ipairs(tk.__kids[1].__kids) do if c.__vis ~= 1 and c.__op < 0.5 then hidden = hidden + 1 end end
        check(w0 and w0 < 244 and hidden >= 1, string.format("hover: the strip opens from the still row (%.0f wide, %d chips fading in)", w0 or -1, hidden))
        pump(300)
        local faint = 0
        for _, c in ipairs(tk.__kids[1].__kids) do if c.__vis ~= 1 and c.__op < 1 then faint = faint + 1 end end
        check(tk.__w == 244 and faint == 0, string.format("... to all the room (%.0f), every chip shown", tk.__w or -1))
    end
    local pOk, pWhy = panelRight(pc.__item.ItemData)
    check(pOk, "info panel: the game's chips, then all of ours " .. pWhy)
end
check(tk ~= nil and tk.__clip == 1 and tk.__w == 244 and tk.__h == 20, "the hovered card: all its tags in a ticker (clipped, all the tag room)")
local others = true
for _, c in ipairs(lv.cards) do if c ~= pc and tickerOf(c) then others = false end end
check(others, "only the hovered card's tags move")
if tk then
    local row = tk.__kids[1]
    local function x() return row.__tr and row.__tr.X or 0 end
    local function a() return row.__op or 1 end
    -- the row's width: its shown chips and the gaps between them
    local span, n = 0, 0
    for _, c in ipairs(row.__kids) do
        if c.__vis ~= 1 then
            n = n + 1
            span = span + c.GetDesiredSize().X + ((c.Slot and c.Slot.Padding and c.Slot.Padding.Right) or 0)
        end
    end
    local d = span - tk.__w
    check(n >= 3 and d > 0, string.format("its chips once in a row (%d), wider than the strip by %.0f", n, d))
    -- wait for it to fade in at its start (a new round), then for the fade to end
    local t0 = 0
    while not (x() == 0 and a() < 1) and t0 < 20000 do pump(25); t0 = t0 + 25 end
    while a() < 1 and t0 < 20000 do pump(25); t0 = t0 + 25 end
    pump(400)
    check(x() == 0 and a() == 1, string.format("it rests at its start (%.1f)", x()))
    local minX, wentBack, faded, whole, steady, prev = 0, false, false, true, true, 0
    for _ = 1, 400 do
        pump(25)
        -- 25 ms at 22 px/s = 0.55: a step is one whole pixel at most (0.75 at 1.333 pixels a unit), no easing jumps
        if x() < prev and prev - x() > 1 / UI_SCALE + 1e-6 then steady = false end
        prev = x()
        local px = x() * UI_SCALE
        if math.abs(px - math.floor(px + 0.5)) > 1e-6 then whole = false end
        if x() < minX then minX = x() end
        if a() < 1 then faded = true end
        if faded and minX < -1 and x() == 0 then wentBack = true break end
    end
    check(math.abs(minX + d) < 1 / UI_SCALE + 0.01, string.format("it slides until its last chip shows (to %.1f of %.1f)", minX, -d))
    check(faded and wentBack, "then fades out and starts over at its start")
    check(whole, "it moves in whole pixels")
    check(steady, "at one steady pace")
    local q = quietCard()
    if q then hover(q) end
    pump(40)
    local box = pc.WBox_Tags
    check(box.__op < 1, string.format("mouse gone: the still row fading back in (%.2f)", box.__op))
    pump(300)
    check(box.__op == 1, "... and fully back")
    local pOk, pWhy = panelRight(q.__item.ItemData)
    check(pOk, "info panel follows to another skill " .. pWhy)
    cOk, cWhy = chipsRight()
    check(not tickerOf(pc) and cOk, "mouse gone: still again, with \"+N\" " .. tostring(cWhy))
end
cOk, cWhy = chipsRight()
check(cOk, "cards right after a hover " .. tostring(cWhy))

-- a card with game chips and a ticker: the game's chips ride in the ticker (collapsed in the box), lit ones stay lit;
-- the game lighting (and so showing) its chip again: the ticker copies it, the chip collapsed again
nav.ActiveIndex = 1   -- Cunning
scr["Update Items"](scr)
pump(1000)
local gCard, gTk = plusCard(true), nil
if gCard then
    hover(gCard)
    pump(400)
    gTk = tickerOf(gCard)
end
check(gCard ~= nil and gTk ~= nil and gTk.__w == 244, "a hovered Cunning card with game chips: in a ticker as wide as all the tag room")
if gCard then
    local sk = gCard.__item.ItemData
    local gChip = gCard.WBox_Tags.__kids[1]
    local row = gTk.__kids[1].__kids
    local want0 = SIM_PICK[sk.__game[1]] or CHIP_TEXT[sk.__game[1]] or sk.__game[1]
    check(gChip.__vis == 1 and row[1].Text.__text == want0 and not row[1].__equipped,
        "the game's chip collapsed, first in the ticker (" .. tostring(row[1].Text.__text) .. ")")
    gChip:UpdateTrait(N(gChip.Text.__text), true)   -- the game lights it (an equip): shown again
    pump(2500)
    check(gChip.__vis == 1 and row[1].__equipped and row[1].Img_Equipped.__vis == 0,
        "lit by the game: collapsed again, lit in the ticker")
    gChip:UpdateTrait(N(gChip.Text.__text), false)
    pump(2500)
    check(gChip.__vis == 1 and not row[1].__equipped, "unlit again: in the ticker too")
    local q = quietCard()
    if q then hover(q) end
    pump(200)
    check(gChip.__vis ~= 1 and not tickerOf(gCard), "mouse gone: the game's chip back in the box")
end
cOk, cWhy = chipsRight()
check(cOk, "Cunning cards right with tickers " .. tostring(cWhy))

-- weapon chips lit green when the loadout has that weapon type or trait (the game only lights gear)
local LOADOUT = { GameplayTags = A({ { TagName = N("UI.Prerequisite.ECM") }, { TagName = N("Weapon.Trait.CQC") },
    { TagName = N("Weapon.Family.SMG") }, { TagName = N("Weapon.Family.Sidearm.Pistol") }, { TagName = N("Weapon.Family.AssaultRifle") } }) }
for _, c in ipairs(lv.cards) do c.LoadoutContextTags = LOADOUT end
nav.ActiveIndex = 2   -- Firepower
scr["Update Items"](scr)
pump(600)
local lit, wrong = 0, 0
for _, c in ipairs(lv.cards) do
    for _, ch in ipairs(c.WBox_Tags.__kids) do
        local t = (ch.Text and ch.Text.__text)
        local should = t == "CQC" or t == "SMG" or t == "Pistol" or t == "Assault"
        if should and ch.__equipped == true then lit = lit + 1 end
        if ch.__equipped and not should then wrong = wrong + 1 end
    end
end
check(lit > 0 and wrong == 0, string.format("loadout weapons: %d weapon chips lit green, %d others", lit, wrong))
cOk, cWhy = chipsRight()
check(cOk, "chips still right with lit weapon chips " .. tostring(cWhy))

-- points per group on the group tabs: an equip changes the ring without refilling the list; the tabs follow (a free
-- skill of the role counts nothing)
do
    nav.ActiveIndex = 0
    scr["Update Items"](scr)
    pump(1000)
    local function tabNum(i)
        local content = nav.Panel_ButtonContainer.__kids[i + 1].Content_O
        for _, c in ipairs(content.__kids) do if c.__vis ~= 1 and c.__vis ~= 2 then return c.__text end end
    end
    check(tabNum(1) == "0" and tabNum(5) == "0" and tabNum(0) == nil, "tabs: 0 points in every group, none on ALL (" ..
        tostring(tabNum(1)) .. ")")
    local want = 0
    for _, it in ipairs(lv.items) do
        local t = it.ItemData.__title
        if t == "Power Recycle" or t == "Cam Distortion" or t == "Blend In" then
            it.bIsEquipped = true
            if t == "Blend In" then it.bIsDefault = true else want = want + it.ItemData.PerkCost end
        end
    end
    scr.WBP_RoleCardRibbon.WBP_SkillPointText.Text_Skillpoints:SetText(N(tostring(want)))
    pump(500)
    check(want > 0 and tabNum(1) == tostring(want) and tabNum(2) == "0", string.format(
        "equip (the ring changed, no refill): Cunning shows %s of %d", tostring(tabNum(1)), want))
    for _, it in ipairs(lv.items) do it.bIsEquipped, it.bIsDefault = false, false end
    scr.WBP_RoleCardRibbon.WBP_SkillPointText.Text_Skillpoints:SetText(N("0"))
    pump(500)
    check(tabNum(1) == "0", "unequip: back to 0")
end

-- the screen goes away (one lookup that misses, then the loop stops); a new screen gets its own picker
scr.__dead = true
pump(1000)
local missed = #misses
check(missed >= 1 and missed <= 3, "screen gone: looked up " .. missed .. " time(s), then no more")
local scr2, lv2, nav2, canvas2 = newScreen(2)
notify[1].fn(scr2)
scr2["Update Items"](scr2)
pump(600)
check(#canvas2.__kids == 4 and #lv2.items == 148, "second screen: picker added")
check(#misses == missed, "no more lookups of the gone screen")
check(not logHas("failed") and not logHas("loop error") and not logHas("hover:") and not logHas("cards:") and
    not logHas("easing:") and not logHas("show:") and not logHas("couldn't be made"), "nothing failed")

realPrint(string.format("%d checks, %d failed", checks, fails))
if fails > 0 then
    realPrint("--- log")
    for _, s in ipairs(printed) do realPrint((s:gsub("\n$", ""))) end
    error("sim failed")
end
