-- Skills Menu: Improved 1.1 (PAYDAY 3 3.12 Skills and Roles, UE4SS 3.0.1)
--
-- A tag picker to the right of the skill list, built like the game's skill info panel next to it (and as tall: same
-- top and bottom): blurred, half black, and on top the info panel's header: "// FILTER" small and grey, then how
-- many skills match in large letters, the green line under it (its thick part shows the share of the skills that
-- match), and a line of text saying what picks do. At the right of the first two lines, two buttons drawn like the
-- info panel's UNEQUIP (a thin outline, a dark fill with corner marks), as wide as their labels: MATCH ALL / MATCH ANY
-- (MATCH grey, ALL / ANY green: picks narrow down, or each pick adds its skills) and RESET (the game's orange: clears
-- the picks). Below, two tabs (the game's tab buttons):
-- EFFECTS, our tags (what a skill gives: Stealth, Hostages, Damage, ... from tags.ini, in its groups: Offense,
-- Survival, ...) and GEAR, the game's own tags (Assault, ECM Jammer, ...) in groups (Weapons, Deployables, Tools,
-- ...). Each group: a small grey title, then its tags as pills in three columns (two with columns = 2); a label too
-- long for one column gets more. A tab shows how many of its tags are picked.
-- MATCH ALL (the default; setting match): a skill matches when it has every picked tag; a pill is greyed out (and
-- can't be picked) when no skill of the shown group has it together with the picks so far, so a pick never ends at no
-- skills. MATCH ANY: a skill matches when it has any picked tag; only tags no skill of the group has are greyed out.
-- Matching skills move to the top of the list (the ones with most of the picks first, in the game's own order), the
-- others stay below, greyed out. A tag of ours named like a GEAR group (Deployables, Tools, Throwables) also matches
-- every skill with a tag of that group (Sentry, ECM Jammer, Frag, ...): a skill for one item is in that item's group
-- too. And the other way round (1.1): a skill for a whole group (Scavenger: any throwable) matches each of the group's
-- items, after the skills that name the item; a skill the game ties to one item (Mad Bomber: Frag) matches only that
-- one. Our tags also show on the skill cards as the game's own tag chips, after the game's chips; when they don't all
-- fit, as many as fit and a "+N" chip for the rest (picked tags first, so they show). On the card under the mouse, all
-- its chips (the game's too, lit ones still lit) go in a ticker: a clipped strip that rests, slides left at a steady
-- pace until its last chip shows, rests, fades out and starts over. The info panel (right) lists all of the shown
-- skill's tags after the game's. The card's own "..." chip only when not even "+N" fits.
-- The game's long chip names are shortened on the cards as in the picker (Flashbang Grenade -> Flash).
--
-- Everything on screen is the game's own widgets or built to its recipe: the pills and the card chips are the game's
-- trait chips (WBP_InfoPanel_Trait); a picked pill has the chip's equipped look (green; the check only with two
-- columns, where it fits); the tabs are the game's tab buttons (they play their own sounds); texts in the game's
-- font, sizes and colors. Hover lights a pill or button up and plays the tab buttons' hover sound, a click plays
-- their click sound. Changes ease in: the picker fades and slides in with the screen, the pills of a tab rise in row by
-- row, hover and greying fade, the green line grows and shrinks with the matches, the count counts to its new number;
-- a hovered button lights up and opens its corner marks, a click flashes it, RESET fades out without picks, MATCH's new
-- ALL / ANY drops in. The skill cards (setting animate_cards): on a pick the list fades and lifts away, is filled
-- again, then its cards fade and rise in, one diagonal of the grid after the other; the same when the game shows
-- another group or sort (seen in the list hooks: the group tabs' ActiveIndex, the screen's SortMode and
-- SortingTagIndex; the list is hidden before it's drawn) and when the screen shows again (the list hid with it).
--
-- Speed: UE4SS's StaticFindObject scans every object the first time it looks up a path (about 11 ms; a path that's
-- gone: about 21 ms, every time). So only the screen is looked up by path (its first lookup happens while it's
-- still hidden in the main menu); everything else is reached from it: the list and the group tabs are the screen's
-- fields, the picker is a child of the list's canvas (kept by its index), its parts are the children of its box in
-- a fixed order, a pill is found by its tab, row and column, the cards are the list's displayed entries, our chips
-- on a card are found by walking its tag box. The tab button's class is the group tabs' own, the texts' class and
-- font the group tabs' title's.
--
-- How the list is ordered: the screen's blueprint ("Update Items") fills the list; afterwards the matching skills are
-- moved up (ListView RemoveItem + AddItem). A pick asks the screen to fill the list again first. This UE4SS build can't
-- hook blueprint functions, so a refill is heard through the native list functions the blueprint calls (ListView
-- BP_SetListItems / AddItem / ClearListItems), and a check of the list every 100 ms while the screen is up.
-- A card's skill is its list item's ItemData (the card's own PreviewSkillData is a designer preview: always the same).
-- Card chips: a card's blueprint refilling its tag box (native ClearChildren / AddChild / AddChildToWrapBox, heard
-- through hooks) brings our chips in the next frame. A chip is made when a card needs one (a fraction of a
-- millisecond); a card keeps its chips until the game clears its tag box.
-- Clicks: a left mouse button key bind + IsHovered (as Shando's Mod Menu does). The chip's UpdateTrait makes it
-- hit-test invisible: every pill is made visible again after it. The picker can't be reached with a gamepad.
--
-- Rules carried over from the other mods: only path strings and plain values are kept between ticks, never objects;
-- blueprint templates (paths with "Default__" or "_C:") are never touched; no object scans (no FindObject: without a
-- class it crashes UE4SS); our tags live in a Lua table (custom gameplay tags can't be made from Lua); no Lua tables
-- holding arrays of structs are given to the game.
local VERSION = "1.1"

local BASE = (function()
    local src = debug and debug.getinfo and debug.getinfo(1, "S").source or ""
    local dir = src:match("^@(.*)[/\\]Scripts[/\\]main%.lua$")
    return dir and (dir .. "/") or "ue4ss/Mods/SkillsMenuImproved/"
end)()
local CFG_FILE = BASE .. "settings.ini"
local TAGS_FILE = BASE .. "tags.ini"
local DEV = BASE .. "dev/"

local SCREEN_CLASS = "WBP_SkillPerkScreen_C"
local CHIP_CLASS = "/Game/DLCs/00272-InfoPanel/UI/Traits/WBP_InfoPanel_Trait.WBP_InfoPanel_Trait_C"
local ENTRY_LIB = "/Script/UMG.Default__UserObjectListEntryLibrary"
local SOUNDS = "/Script/Starbreeze.Default__SBZSoundLibrary"
local HBOX, VBOX, BORDER = "/Script/UMG.HorizontalBox", "/Script/UMG.VerticalBox", "/Script/UMG.Border"
local SCROLL, SPACER, BLUR = "/Script/UMG.ScrollBox", "/Script/UMG.Spacer", "/Script/UMG.BackgroundBlur"
local OVERLAY, SIZEBOX = "/Script/UMG.Overlay", "/Script/UMG.SizeBox"
local VISIBLE, COLLAPSED, HIDDEN, HIT_INVISIBLE, SELF_HIT_INVISIBLE = 0, 1, 2, 3, 4   -- ESlateVisibility
local V_FILL, V_TOP, V_CENTER, V_BOTTOM = 0, 1, 2, 3                -- EVerticalAlignment
local H_FILL, H_LEFT, H_CENTER, H_RIGHT = 0, 1, 2, 3                -- EHorizontalAlignment
local CARD_CHIPS = 2          -- chips that fit on a skill card
local AUTO_WIDTH = { [2] = 320, [3] = 400 }   -- the picker's width when menu_width = 0, by columns
local PANEL_GAP = 18          -- between the skill list and the picker
-- the skill info panel's recipe: blur 30 behind black at half, 16 around the content
local PANEL_BLUR = 30
local PANEL_SHADE = { R = 0, G = 0, B = 0, A = 0.5 }
local PANEL_PAD = 16
local SCROLLBAR = 4
local PILL_GAP = 4            -- space between pills, both ways
local PILL_PAD_Y = 2          -- pills this much taller than the game's chips, above and below (24 instead of 20)
local PILL_GREY = 0.3         -- opacity of a pill the shown group doesn't have
-- the info panel's texts: font (typeface, size) and color
local GREY = { R = 0.138, G = 0.141, B = 0.141, A = 1 }             -- "// SKILL"
local WHITE = { R = 1, G = 1, B = 1, A = 1 }                        -- the skill's name
local WARM = { R = 0.905, G = 0.815, B = 0.776, A = 1 }             -- the description
local GREEN = { R = 0.036, G = 1, B = 0.342, A = 1 }                -- the line under the name
local GREEN_THIN = { R = 0.036, G = 1, B = 0.342, A = 0.5 }
local TYPE_FONT, NAME_FONT, DESC_FONT = { "MediumPro", 12 }, { "BoldPro", 18 }, { "MediumPro", 13 }
local BAR_SHARE = 0.3         -- the thick part of the green line without picks (the info panel's)
local DESC_TEXT = "Pick tags to move the skills with them to the top."
-- the picker's tabs: the game's tab buttons, in the second layer's look
local TABS = { "Effects", "Gear" }
local TAB_H = 34
local TAB_SECOND = true
-- MATCH and RESET, drawn like the info panel's UNEQUIP: outline, fill set in from it, marks on the fill's corners; as
-- wide as their label needs (at least W, so both are the same), MATCH in the info panel's colors with its value in
-- green, RESET in the game's orange (tables: the main chunk has room for 200 locals)
local BTN = {
    W = 120, H = 28, GAP = 4, PAD_X = 14,                           -- least width, height, MATCH to RESET, label to edge
    INSET = 3, MARK = 5, MARK_W = 2, SPREAD = 2,                    -- the fill set in, the marks, how far they open on hover
    FONT = { "MediumPro", 12 }, VALUE_FONT = { "BoldPro", 12 }, VALUE_GAP = 5,
    OFF = 0.3,                                                      -- RESET's opacity without picks
    PRESS = 0.05,                                                   -- a click: the button this much smaller for a moment
    SWAP = 6,                                                       -- MATCH's new ALL / ANY drops in from this far up
    CORNERS = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } },       -- which way each corner's two marks open
    match = {
        line = { R = 0.12, G = 0.13, B = 0.13, A = 1 }, lineHover = { R = 0.5, G = 0.52, B = 0.52, A = 1 },
        fill = { R = 0.003, G = 0.007, B = 0.005, A = 0.92 }, fillHover = { R = 0.025, G = 0.05, B = 0.035, A = 0.95 },
        fillPress = { R = 0.02, G = 0.3, B = 0.1, A = 1 },
        mark = WHITE, markHover = GREEN, text = { R = 0.4, G = 0.41, B = 0.41, A = 1 }, value = GREEN,
    },
    reset = {
        line = { R = 0.8, G = 0.117, B = 0.021, A = 0.45 }, lineHover = { R = 1, G = 0.2, B = 0.05, A = 1 },
        fill = { R = 0.05, G = 0.008, B = 0.002, A = 0.92 }, fillHover = { R = 0.2, G = 0.032, B = 0.006, A = 0.95 },
        fillPress = { R = 0.6, G = 0.09, B = 0.015, A = 1 },
        mark = { R = 0.8, G = 0.117, B = 0.021, A = 1 }, markHover = { R = 1, G = 0.35, B = 0.12, A = 1 },
        text = { R = 1, G = 0.88, B = 0.82, A = 1 },
    },
}
-- the parts of the picker: children of its box, in this order
local P = { TYPE = 0, NAME = 1, BAR = 2, DESC = 3, TABS = 4, PAGES = 5 }
-- the pill's background (the game's tint) times this: lighter while hovered
local TINT_PLAIN = { R = 1, G = 1, B = 1, A = 1 }
local TINT_HOVER = { R = 2.4, G = 2.4, B = 2.4, A = 1.5 }
local TINT_HOVER_PICKED = { R = 1.4, G = 1.4, B = 1.4, A = 1 }
-- easing: time constants in seconds (a change is mostly done after twice that)
local TAU = { HOVER = 0.035, GREY = 0.06, INTRO = 0.07, LIST = 0.08, BAR = 0.09, RISE = 0.06, BTN = 0.04, PRESS = 0.1,
    OFF = 0.08, SWAP = 0.05, COUNT = 0.05, CARD = 0.07, OUT = 0.03 }
-- The skill cards going out and coming in (setting animate_cards); its functions are in here too.
local FX = {
    OUT = 0.09,        -- a pick: the list fades out and lifts this long (seconds), then it's filled again
    LIFT = 6,          -- how far it lifts
    DROP = 16,         -- the cards come in from this far below, ...
    STEP = 0.035,      -- ... one diagonal of the grid after the other, this far apart at most, ...
    SPAN = 0.3,        -- ... the last one starting at most this late
    FRAME = 0.012,     -- the list ordered: this long until its cards show their new skills (a frame)
    WAIT = 0.5,        -- longest wait for the cards (then the list just fades back in)
    COLS = 4,          -- cards per row, when the list doesn't say
    TAG_ROOM = 244,    -- room for chips on a card (measured live: the card's Overlay_0 is ~260 wide, the tag box has 4
                       -- padding a side: ~252; a little margin kept)
    TAG_GAP = 2,       -- between chips (the tag box's inner padding)
    -- The hovered card's ticker: rests at its start, slides at a steady pace until its last chip shows, rests, fades
    -- out, fades in at its start; over again while the mouse stays.
    TICK_SPEED = 22,   -- pixels a second
    TICK_HOLD = 0.6,   -- the rest at the start
    TICK_END = 1.2,    -- the rest at the end
    TICK_FADE = 0.25,  -- each fade
    TICK_GROW = 0.25,  -- a hover: the strip opens from the still row's width to all the room (the hidden tags fade in)
    TICK_BACK = 0.18,  -- the mouse gone: the still row fades back in
    TAG_H = 20,        -- a chip's height
    -- The game lights a card's chip green (with a check) when the loadout has it, comparing the card's
    -- LoadoutContextTags with the skill's UI.Prerequisite tags. Gear matches (UI.Prerequisite.ECM on both sides), but
    -- the loadout's weapons come as Weapon.Family.SMG / Weapon.Family.Sidearm.Pistol / Weapon.Trait.CQC and never
    -- match: their last part (letters only, lower case) -> the skills' name for it, and those chips are lit here.
    WEAPON = { assaultrifle = "AR", ar = "AR", smg = "SMG", submachinegun = "SMG", lmg = "LMG", lightmachinegun = "LMG",
        shotgun = "Shotgun", pistol = "Pistol", revolver = "Revolver", marksman = "Marksman", marksmanrifle = "Marksman",
        dmr = "Marksman", versatile = "Versatile", bruiser = "Bruiser", brutal = "Bruiser", mayhem = "Mayhem",
        wild = "Mayhem", precision = "Precision", tactical = "Tactical", cqc = "CQC", closequarters = "CQC",
        cannon = "Cannon", lethal = "Cannon" },
}
local INTRO_SLIDE = 24        -- the picker slides in from this far to the right
local RISE = 8                -- a tab's pills rise in from this far below, row by row
local RISE_STEP = 0.014       -- seconds between one row and the next
local LIST_FADE = 0.5         -- the list's opacity right after a pick, until it's ordered (then eased back)
local LIST_HOLD = 0.15        -- longest wait for the ordering before the list fades back in anyway
local PREBUILD_TICKS = 30     -- the picker is built after the hidden screen has been around this many ticks (1 s)
local QUIET_CHECKS = 5        -- checks without card changes before a stale picker is laid out again

-- The game's own skill tags (UI.Prerequisite.<name>), in menu order, with the text its chips show. Texts marked
-- seen = read off the game's chips; the rest are guesses until a card with that tag has been on screen (the mod
-- learns them from the cards and logs them).
local GAME_TAGS = {
    { "AR", "Assault Rifle", seen = true }, { "SMG", "SMG" }, { "LMG", "LMG", seen = true }, { "Shotgun", "Shotgun" },
    { "Pistol", "Pistol" }, { "Revolver", "Revolver" }, { "Marksman", "Marksman", seen = true },
    { "Versatile", "Versatile" }, { "Bruiser", "Brutal" }, { "Mayhem", "Wild" }, { "Precision", "Precision" },
    { "Tactical", "Tactical", seen = true }, { "CQC", "CQC", seen = true }, { "Cannon", "Lethal" },
    { "Sentry", "Sentry Turret" }, { "AmmoBag", "Ammo Bag" }, { "MedicBag", "Medic Bag" }, { "ArmorBag", "Armor Bag" },
    { "ECM", "ECM Jammer", seen = true }, { "Snitch", "Snitch", seen = true }, { "Snowy", "Snowy" },
    { "Frag", "Frag Grenade" }, { "Flashbang", "Flashbang Grenade", seen = true }, { "Smoke", "Smoke Grenade" },
    { "Shock", "Shock Grenade" }, { "Knife", "Throwing Knife" }, { "BolaWrap", "Bola Wrangler" },
}
local gameLabel = {}   -- internal name -> chip text
for _, g in ipairs(GAME_TAGS) do gameLabel[g[1]] = g[2] end
-- Shorter names, in the picker and on the cards.
local PICK_LABEL = { AR = "Assault", Sentry = "Sentry", Frag = "Frag", Flashbang = "Flash", Smoke = "Smoke",
    Shock = "Shock", Knife = "Knife", BolaWrap = "Bola" }
local function pickLabel(internal) return PICK_LABEL[internal] or gameLabel[internal] end
-- A card chip's text -> its short name, and back (the long one is what the mod learns from).
local SHORT_CHIP, LONG_OF = {}, {}
local function shortName(internal, long)
    local short = PICK_LABEL[internal]
    if short and long and long ~= short then SHORT_CHIP[long] = short; LONG_OF[short] = long end
end
for _, g in ipairs(GAME_TAGS) do shortName(g[1], g[2]) end
-- The GEAR tab's groups (the game files keep the bags and the turret as placeables, the ECM Jammer as a tool; Snitch
-- is thrown, Snowy is deployed). A tag of ours with a group's name (Deployables, ...) also matches every skill with a tag of
-- that group.
local GAME_GROUPS = {
    { "Weapons", { "AR", "SMG", "LMG", "Shotgun", "Pistol", "Revolver", "Marksman" } },
    { "Weapon traits", { "Versatile", "Bruiser", "Mayhem", "Precision", "Tactical", "CQC", "Cannon" } },
    { "Deployables", { "Sentry", "AmmoBag", "MedicBag", "ArmorBag", "Snowy" } },
    { "Tools", { "ECM" } },
    { "Throwables", { "Frag", "Flashbang", "Smoke", "Shock", "Knife", "BolaWrap", "Snitch" } },
}
local GROUP_KEY = {}   -- internal game tag -> its group's name in lower case (the key of our tag of that name)
for _, grp in ipairs(GAME_GROUPS) do
    for _, internal in ipairs(grp[2]) do GROUP_KEY[internal] = grp[1]:lower() end
end
-- Skills for a whole group by their tag, but not for every item in it: asset in lower case -> { what it's not for }.
-- Stockpile: Bags, + and ++ add charges to the deployable bags, which the Sentry and Snowy aren't.
local NOT_FOR = {
    da_stockpile_deployablebagchargei = { Sentry = true, Snowy = true },
    da_stockpile_deployablebagchargeii = { Sentry = true, Snowy = true },
    da_stockpile_deployablebagchargeiii = { Sentry = true, Snowy = true },
}

-- ---------------------------------------------------------------- helpers

local function log(msg) print("[SkillsMenuImproved] " .. msg .. "\n") end
local function valid(o)
    local ok, v = pcall(function() return o ~= nil and o:IsValid() end)
    return ok and v
end
local function later(ms, fn)
    if ExecuteInGameThreadWithDelay and pcall(ExecuteInGameThreadWithDelay, ms, fn) then return end
    ExecuteWithDelay(ms, function() ExecuteInGameThread(fn) end)
end
local function name(o)
    local s = "-"
    if valid(o) then s = "?"; pcall(function() s = o:GetFName():ToString() end) end
    return s
end
local function clsName(o)
    local s = "-"
    if valid(o) then s = "?"; pcall(function() s = o:GetClass():GetFName():ToString() end) end
    return s
end
local function pathOf(o)
    local p
    if valid(o) then pcall(function() p = o:GetFullName():match("^%S+%s+(.+)$") end) end
    return p
end
-- Only for paths found before (classes, the libraries, sounds, the screen): a first lookup scans every object.
local function find(path)
    if not path then return nil end
    local o
    pcall(function() o = StaticFindObject(path) end)
    if valid(o) then return o end
    return nil
end
local function get(o, field)
    local ok, v = pcall(function() return o[field] end)
    if ok then return v end
    return nil
end
local function obj(o, field)
    if not o then return nil end
    local v = get(o, field)
    if valid(v) then return v end
    return nil
end
local function isTemplate(p)
    return p == nil or p:find("Default__", 1, true) ~= nil or p:find("_C:", 1, true) ~= nil
end
local function worldOf(o)
    local w
    if valid(o) then pcall(function() w = o:GetWorld() end) end
    if valid(w) then return w end
    return nil
end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function readAll(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local t = f:read("*a")
    f:close()
    return t
end
local function vis(w)
    local v
    if w then pcall(function() v = w:GetVisibility() end) end
    return v
end
local function setVis(w, v)
    if w and vis(w) ~= v then pcall(function() w:SetVisibility(v) end) end
end
local function shown(w)
    local v = vis(w)
    return v ~= nil and v ~= COLLAPSED and v ~= HIDDEN
end
local function textOf(w)
    local s = ""
    if w then pcall(function() s = w:GetText():ToString() end) end
    return type(s) == "string" and s or ""
end
local function kids(p)
    local n = 0
    if p then pcall(function() n = p:GetChildrenCount() end) end
    return type(n) == "number" and n or 0
end
local function childAt(p, i)
    if not (p and i) then return nil end
    local c
    pcall(function() c = p:GetChildAt(i) end)
    if valid(c) then return c end
    return nil
end
local function parentOf(w)
    local par
    if w then pcall(function() par = w:GetParent() end) end
    if valid(par) then return par end
    return nil
end
local function isHovered(w)
    local h = false
    if w then pcall(function() h = w:IsHovered() end) end
    return h == true
end
local function sound(path)
    local ev = find(path)
    local lib = ev and find(SOUNDS)
    if lib then pcall(function() lib:Play2DSound(ev) end) end
end
local function ms(t0) return (os.clock() - t0) * 1000 end

-- ---------------------------------------------------------------- settings and tags

local cfg = { enabled = true, gameTags = true, cardTags = true, dim = 0.4, columns = 3, menuWidth = 0, dev = false,
    matchAny = false, animateCards = true }
local mode = { any = false }   -- MATCH ANY now (the button switches it; a changed match setting sets it again)
local cfgRaw
local function readCfg()
    local text = readAll(CFG_FILE)
    if not text or text == cfgRaw then return false end
    cfgRaw = text
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r", ""):gsub(";.*$", "")
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if k then
            local b
            if v:lower() == "true" then b = true elseif v:lower() == "false" then b = false end
            local n = tonumber(v)
            if k == "enabled" and b ~= nil then cfg.enabled = b
            elseif k == "game_tags" and b ~= nil then cfg.gameTags = b
            elseif k == "card_tags" and b ~= nil then cfg.cardTags = b
            elseif k == "dim" and n then cfg.dim = math.max(0, math.min(1, n))
            elseif k == "columns" and n then cfg.columns = n >= 3 and 3 or 2
            elseif k == "menu_width" and n then cfg.menuWidth = n
            elseif k == "match" then cfg.matchAny = v:lower() == "any"
            elseif k == "animate_cards" and b ~= nil then cfg.animateCards = b
            elseif k == "dev" and b ~= nil then cfg.dev = b end
        end
    end
    if cfg.matchAny ~= mode.cfgAny then mode.cfgAny, mode.any = cfg.matchAny, cfg.matchAny end
    return true
end

-- T.byAsset[asset in lower case] = { labels }, T.order = { labels }, T.groups = { { name, tags } },
-- T.canon[label in lower case] = label
local T = { byAsset = {}, order = {}, groups = {}, canon = {} }
local tagsRaw
local function readTags()
    local text = readAll(TAGS_FILE)
    if not text then
        if tagsRaw ~= false then log("no tags.ini in " .. BASE .. ": only the game's own tags") end
        tagsRaw = false
        T = { byAsset = {}, order = {}, groups = {}, canon = {} }
        return true
    end
    if text == tagsRaw then return false end
    tagsRaw = text
    local t = { byAsset = {}, order = {}, groups = {}, canon = {} }
    local function canon(label)
        local l = label:lower()
        if not t.canon[l] then t.canon[l] = label end
        return t.canon[l]
    end
    local skills = 0
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        line = line:gsub("\r", ""):gsub(";.*$", "")
        local k, v = line:match("^%s*([^=]-)%s*=%s*(.-)%s*$")
        if k and k ~= "" then
            local list = {}
            for tag in v:gmatch("[^,]+") do
                tag = trim(tag)
                if tag ~= "" then list[#list + 1] = canon(tag) end
            end
            local group = k:match("^[Gg][Rr][Oo][Uu][Pp]%s+(.+)$")
            if k:lower() == "order" then
                t.order = list
            elseif group then
                t.groups[#t.groups + 1] = { name = trim(group), tags = list }
            else
                t.byAsset[k:lower()] = list
                skills = skills + 1
            end
        end
    end
    T = t
    log("tags.ini read: " .. skills .. " skills")
    return true
end

-- Our tags in menu order: the order line, then the others alphabetically.
local function ourTagList()
    local out, seen = {}, {}
    for _, label in ipairs(T.order) do
        local l = label:lower()
        if not seen[l] then seen[l] = true; out[#out + 1] = label end
    end
    local extra = {}
    for _, list in pairs(T.byAsset) do
        for _, label in ipairs(list) do
            local l = label:lower()
            if not seen[l] then seen[l] = true; extra[#extra + 1] = label end
        end
    end
    table.sort(extra)
    for _, label in ipairs(extra) do out[#out + 1] = label end
    return out
end
-- The EFFECTS tab's groups: tags.ini's group lines, then "More" for our tags in none of them (no group lines: one
-- group without a title).
local function ourGroups()
    local all = ourTagList()
    if #T.groups == 0 then return { { tags = all } } end
    local out, used = {}, {}
    for _, g in ipairs(T.groups) do
        local tags = {}
        for _, label in ipairs(g.tags) do
            local l = label:lower()
            if not used[l] then used[l] = true; tags[#tags + 1] = label end
        end
        if #tags > 0 then out[#out + 1] = { name = g.name, tags = tags } end
    end
    local rest = {}
    for _, label in ipairs(all) do
        if not used[label:lower()] then rest[#rest + 1] = label end
    end
    if #rest > 0 then out[#out + 1] = { name = "More", tags = rest } end
    return out
end
-- The GEAR tab's groups (game tags in no group: "More").
local function gameGroups()
    local out, used = {}, {}
    for _, grp in ipairs(GAME_GROUPS) do
        local tags = {}
        for _, internal in ipairs(grp[2]) do
            if gameLabel[internal] and not used[internal] then used[internal] = true; tags[#tags + 1] = internal end
        end
        if #tags > 0 then out[#out + 1] = { name = grp[1], tags = tags } end
    end
    local rest = {}
    for _, g in ipairs(GAME_TAGS) do if not used[g[1]] then rest[#rest + 1] = g[1] end end
    if #rest > 0 then out[#out + 1] = { name = "More", tags = rest } end
    return out
end

-- ---------------------------------------------------------------- the skills

-- The game's own tags of a skill (they never change): asset in lower case -> { internal names }
local gameTagCache = {}
local function gameTagsOf(data, key)
    local g = gameTagCache[key]
    if g then return g end
    g = {}
    pcall(function()
        data.AdditionalContextTagContainer.GameplayTags:ForEach(function(_, e)
            local tn = ""
            pcall(function() tn = e:get().TagName:ToString() end)
            local short = tn:match("^UI%.Prerequisite%.(.+)$")
            if short then g[#g + 1] = short end
        end)
    end)
    gameTagCache[key] = g
    return g
end
-- Menu keys of a skill: our labels in lower case, the game's as "g:<internal name>", and for a game tag of a GEAR
-- group the key of our tag named like the group (a Sentry skill matches Deployables). A skill with our tag of a group
-- and no game tag of it is for the whole group: it has the group's game tags too, as "group" instead of true.
local function keysOf(data)
    if not valid(data) then return nil, {} end
    local key = name(data):lower()
    local keys = {}
    for _, label in ipairs(T.byAsset[key] or {}) do keys[label:lower()] = true end
    for _, g in ipairs(gameTagsOf(data, key)) do
        keys["g:" .. g] = true
    end
    for _, grp in ipairs(GAME_GROUPS) do
        local gk, named = grp[1]:lower(), false
        for _, g in ipairs(grp[2]) do named = named or keys["g:" .. g] == true end
        if named then
            keys[gk] = true
        elseif keys[gk] then
            for _, g in ipairs(grp[2]) do
                if not (NOT_FOR[key] and NOT_FOR[key][g]) then keys["g:" .. g] = "group" end
            end
        end
    end
    return key, keys
end
-- The skill a card shows: its list item's ItemData.
local function cardSkill(card)
    local lib = find(ENTRY_LIB)
    local it
    if lib then pcall(function() it = lib:GetListItemObject(card) end) end
    if not valid(it) then return nil end
    return obj(it, "ItemData")
end

-- What tells one fill of the list from another: count, first and last item.
local function sigOf(lv)
    local n = 0
    pcall(function() n = lv:GetNumItems() end)
    if n == 0 then return "0" end
    local a, b
    pcall(function() a = lv:GetItemAt(0) end)
    pcall(function() b = lv:GetItemAt(n - 1) end)
    return n .. "|" .. tostring(pathOf(a)) .. "|" .. tostring(pathOf(b))
end
-- The cards on screen.
local function displayed(lv)
    local out, list = {}, nil
    if lv then pcall(function() list = lv:GetDisplayedEntryWidgets() end) end
    if type(list) ~= "table" then return out end
    for _, e in pairs(list) do
        local card = e
        pcall(function() if e.get then card = e:get() end end)
        if valid(card) then out[#out + 1] = card end
    end
    return out
end

-- ---------------------------------------------------------------- state

-- Paths and plain values only. screen: the live skills screen; list: its ListView (for the hooks); panel: our
-- picker, a child of the list's canvas at panelIdx (depth: widgets from the panel down to its box: 2 with the blur,
-- 1 without); pills: { key, label, kind = "ours" | "game", tab, row, col (where it sits: its tab's page, the row
-- there, its place in the row), i (its index), sel, greyed, op / glow / rise (eased opacity, hover, how far down), wait
-- (when its row starts to rise in) }; tab: the tab shown, tabs: how many there are; picked / avail: keys (avail =
-- nil: not known yet, all available); hover: the index of the pill under the mouse; cards: card path -> { skill,
-- wantKey, box, kids, mine = { our chip paths }, shortAt / shortText (a game chip we shortened), ellipsis,
-- ellipsisWas }; ours: our card chips (path -> true); chipText: our chip path -> its text; intro / listFade / bar:
-- eased values of the picker, the list and the green line; head: the header's texts as last set; count: the count's
-- eased number (countFmt: its line); btn: the drawn buttons (reset, match: kind (its look in BTN), off = does nothing
-- now, eased: glow = hover, press = a click's flash, vis = opacity, swap = MATCH's new value dropping in); btnHover:
-- the drawn button under the mouse. Cards going out and coming in: cardFx: card path -> { a, y (eased opacity, how far
-- down), wait (when it starts) }; moved: cards left moved (path -> true); outEnd: when the list's way out ends;
-- expectIn: the cards come in after the next ordering, wantIn: from then on, awaitIn: the list is back by then
-- anyway; hiddenList: the list hid with the screen; viewKey: the group and sort the list was last ordered for.
local S = {}
local function resetState(screenPath)
    S = {
        screen = screenPath, built = false, ready = false, buildTries = 0, pills = {}, picked = {}, avail = nil,
        sig = nil, pending = false, busy = false, polls = 0, ticks = 0, off = false, cards = {}, ours = {},
        chipText = {}, quiet = 0, adding = false, pickKey = "", orderedKey = nil, cols = 3, check = false,
        tab = 1, tabs = 1, depth = 1, head = {}, moved = {},
        btn = {
            reset = { kind = "reset", off = true, glow = { cur = 0, to = 0 }, press = { cur = 0, to = 0 },
                vis = { cur = BTN.OFF, to = BTN.OFF } },
            match = { kind = "match", glow = { cur = 0, to = 0 }, press = { cur = 0, to = 0 }, vis = { cur = 1, to = 1 },
                swap = { cur = 0, to = 0 } },
        },
    }
end
resetState(nil)
local function pickCount()
    local n = 0
    for _ in pairs(S.picked) do n = n + 1 end
    return n
end
local function pickKeyOf()
    local t = {}
    for k in pairs(S.picked) do t[#t + 1] = k end
    table.sort(t)
    return table.concat(t, ",")
end
local function available(key) return S.avail == nil or S.avail[key] == true end

-- The screen and our widgets, for this call only: the screen is looked up by its path, the rest reached from it.
local function ui()
    local scr = find(S.screen)
    if not scr then return nil end
    local u = { scr = scr, lv = obj(scr, "ListView"), nav = obj(scr, "Navbar_SubCategory"), rows = {}, parts = {},
        pages = {} }
    if S.ready and u.lv then
        local canvas = parentOf(u.lv)
        local panel = childAt(canvas, S.panelIdx)
        if panel and pathOf(panel) ~= S.panel then
            panel = nil
            for i = 0, kids(canvas) - 1 do
                local c = childAt(canvas, i)
                if c and pathOf(c) == S.panel then panel, S.panelIdx = c, i break end
            end
        end
        if panel then
            u.panel = panel
            local box = panel
            for _ = 1, S.depth do box = childAt(box, 0) end
            u.box = box
        end
    end
    return u
end
-- A part of the picker (P.NAME, ...): a child of its box.
local function part(u, i)
    if not (u and u.box) then return nil end
    local w = u.parts[i]
    if w == nil then
        w = childAt(u.box, i) or false
        u.parts[i] = w
    end
    return w or nil
end
local function nameText(u) return childAt(part(u, P.NAME), 0) end
local function resetButton(u) return childAt(part(u, P.NAME), 1) end
local function matchButton(u) return childAt(part(u, P.TYPE), 1) end
local function tabButton(u, k) return childAt(part(u, P.TABS), k - 1) end
-- A tab's page: a child of the scroll box.
local function page(u, k)
    if not u then return nil end
    local w = u.pages[k]
    if w == nil then
        w = childAt(part(u, P.PAGES), k - 1) or false
        u.pages[k] = w
    end
    return w or nil
end
-- A pill's widget: its tab's page, the row there, its place in the row.
local function pillW(u, b)
    if not (u and u.box and b and b.row) then return nil end
    local key = b.tab * 1000 + b.row
    local row = u.rows[key]
    if row == nil then
        row = childAt(page(u, b.tab), b.row) or false
        u.rows[key] = row
    end
    return row and childAt(row, b.col) or nil
end

-- ---------------------------------------------------------------- layout

local function readLayout(slot)
    local t
    pcall(function()
        local L = slot.LayoutData
        t = { aMinX = L.Anchors.Minimum.X, aMinY = L.Anchors.Minimum.Y, aMaxX = L.Anchors.Maximum.X, aMaxY = L.Anchors.Maximum.Y,
            left = L.Offsets.Left, top = L.Offsets.Top, right = L.Offsets.Right, bottom = L.Offsets.Bottom,
            alX = L.Alignment.X, alY = L.Alignment.Y }
    end)
    if t then
        pcall(function() t.z = slot.ZOrder end)
        pcall(function() t.auto = slot.bAutoSize end)
    end
    return t
end
local function writeLayout(slot, t)
    pcall(function() slot:SetAnchors({ Minimum = { X = t.aMinX, Y = t.aMinY }, Maximum = { X = t.aMaxX, Y = t.aMaxY } }) end)
    pcall(function() slot:SetOffsets({ Left = t.left, Top = t.top, Right = t.right, Bottom = t.bottom }) end)
    pcall(function() slot:SetAlignment({ X = t.alX, Y = t.alY }) end)
end
local function fmtLayout(t)
    if not t then return "?" end
    return string.format("anchors (%.2f,%.2f)-(%.2f,%.2f) offsets L%.0f T%.0f R%.0f B%.0f align (%.2f,%.2f) z %s auto %s",
        t.aMinX, t.aMinY, t.aMaxX, t.aMaxY, t.left, t.top, t.right, t.bottom, t.alX, t.alY, tostring(t.z), tostring(t.auto))
end
-- The picker: right of the list, as tall as the list.
local function menuLayout(L)
    if L.aMinX ~= L.aMaxX then return nil end
    local left = L.left - L.alX * L.right + L.right + PANEL_GAP
    local width = cfg.menuWidth > 0 and cfg.menuWidth or AUTO_WIDTH[S.cols]
    return { aMinX = L.aMinX, aMaxX = L.aMinX, aMinY = L.aMinY, aMaxY = L.aMaxY, left = left, right = width,
        top = L.top, bottom = L.bottom, alX = 0, alY = L.alY }, width
end
-- Width of one column of pills.
local function cellUnit()
    local inner = S.menuW - 2 * PANEL_PAD - SCROLLBAR
    return (inner - (S.cols - 1) * PILL_GAP) / S.cols
end
-- How many columns a label needs. Its width is estimated (the chip font, BoldPro 12, upper case): a chip can't be
-- measured before it's on screen, and the picker is built before that.
local function spanOf(label)
    local need = 6 + 9.6 * #label + (S.check and 16 or 0)
    local unit, s = cellUnit(), 1
    while s < S.cols and s * unit + (s - 1) * PILL_GAP < need do s = s + 1 end
    return s
end

-- ---------------------------------------------------------------- making widgets

local function create(ctx, cls)
    if not (valid(ctx) and valid(cls) and worldOf(ctx)) then return nil end
    local wbl = find("/Script/UMG.Default__WidgetBlueprintLibrary")
    if not wbl then return nil end
    local pc
    pcall(function() pc = ctx:GetOwningPlayer() end)
    local w
    local ok, err = pcall(function() w = wbl:Create(ctx, cls, pc) end)
    if not ok then log("making a widget failed: " .. tostring(err)) return nil end
    if valid(w) then return w end
    return nil
end
local function construct(clsPath, outer)
    local cls = find(clsPath)
    if not (cls and valid(outer)) then return nil end
    local w
    pcall(function() w = StaticConstructObject(cls, outer) end)
    if valid(w) then return w end
    return nil
end
local function addToBox(box, w, pad)
    if not (box and w) then return nil end
    local slot
    pcall(function() slot = box:AddChild(w) end)
    if not valid(slot) then return nil end
    if pad then pcall(function() slot:SetPadding(pad) end) end
    return slot
end
-- A text of the given typeface, size and color, of the class and font of src (the group tabs' title); not added
-- anywhere yet: its font is set before the game makes it.
local function makeText(wt, label, src, font, color, wrap)
    if not src then return nil end
    local cls
    pcall(function() cls = src:GetClass() end)
    local t
    if valid(cls) then pcall(function() t = StaticConstructObject(cls, wt) end) end
    if not valid(t) then return nil end
    if not pcall(function() t:SetFont(src.Font) end) then return nil end   -- in a foreign font: better none
    pcall(function() t.Font.TypefaceFontName = FName(font[1]) end)
    pcall(function() t.Font.Size = font[2] end)
    pcall(function() t:SetTextTransformPolicy(0) end)   -- as written (the game's titles make theirs upper case)
    pcall(function() t:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 }) end)
    if wrap then pcall(function() t:SetAutoWrapText(true) end) end
    pcall(function() t:SetText(FText(label)) end)
    pcall(function() t:SetVisibility(HIT_INVISIBLE) end)
    return t
end
-- A tab button (the group tabs' own class); its label again and its size come once it's added (sizeTab).
local function makeTab(scr, cls, label)
    local w = create(scr, cls)
    if not w then return nil end
    if TAB_SECOND then pcall(function() w.IsSecondLayer = true end) end
    pcall(function() w:InitializeButton(FText(label)) end)
    return w
end
local function sizeTab(w, label, height)
    pcall(function() w:InitializeButton(FText(label)) end)
    local sb = obj(w, "Root_SB")
    if sb then
        pcall(function() sb:SetMinDesiredWidth(0) end)   -- the group tabs' is 167
        pcall(function() sb:SetHeightOverride(height) end)
    end
    pcall(function() w:SetActive(false) end)
end
-- A button drawn like the info panel's UNEQUIP: SizeBox (its height; as wide as its label needs, at least BTN.W) >
-- Overlay > [the fill (set in from the edge), the outline (4 lines), marks on the fill's corners (8: two a corner, in
-- BTN.CORNERS' order), the label (last: a row of one or two texts, e.g. MATCH + ALL)], in the colors of look (one of
-- BTN's). Not added anywhere yet.
local function drawButton(wt, look, src, label, value)
    local root, ov = construct(SIZEBOX, wt), construct(OVERLAY, wt)
    if not (root and ov and pcall(function() root:AddChild(ov) end)) then return nil end
    pcall(function() root:SetMinDesiredWidth(BTN.W) end)
    pcall(function() root:SetHeightOverride(BTN.H) end)
    local function put(w, ha, va, pad)
        local s
        pcall(function() s = ov:AddChild(w) end)
        if valid(s) then
            pcall(function() s:SetHorizontalAlignment(ha) end)
            pcall(function() s:SetVerticalAlignment(va) end)
            pcall(function() s:SetPadding(pad) end)
        end
    end
    -- a box of one color: no content, its padding is its size
    local function piece(color, w, h, ha, va, pad, hitInvisible)
        local b = construct(BORDER, wt)
        if not b then return end
        pcall(function() b:SetBrushColor(color) end)
        pcall(function() b:SetPadding({ Left = w, Top = h, Right = 0, Bottom = 0 }) end)
        if hitInvisible then pcall(function() b:SetVisibility(HIT_INVISIBLE) end) end
        put(b, ha, va, pad)
    end
    local none = { Left = 0, Top = 0, Right = 0, Bottom = 0 }
    local inset = { Left = BTN.INSET, Top = BTN.INSET, Right = BTN.INSET, Bottom = BTN.INSET }
    piece(look.fill, 0, 0, H_FILL, V_FILL, inset)   -- the mouse finds the button on it
    piece(look.line, 0, 1, H_FILL, V_TOP, none, true)
    piece(look.line, 0, 1, H_FILL, V_BOTTOM, none, true)
    piece(look.line, 1, 0, H_LEFT, V_FILL, none, true)
    piece(look.line, 1, 0, H_RIGHT, V_FILL, none, true)
    for _, c in ipairs({ { H_LEFT, V_TOP }, { H_RIGHT, V_TOP }, { H_LEFT, V_BOTTOM }, { H_RIGHT, V_BOTTOM } }) do
        piece(look.mark, BTN.MARK, BTN.MARK_W, c[1], c[2], inset, true)
        piece(look.mark, BTN.MARK_W, BTN.MARK, c[1], c[2], inset, true)
    end
    local row = construct(HBOX, wt)
    if row then
        pcall(function() row:SetVisibility(HIT_INVISIBLE) end)
        local function add(text, font, color, gap)
            local t = makeText(wt, text, src, font, color)
            local s
            if t then pcall(function() s = row:AddChild(t) end) end
            if valid(s) then
                pcall(function() s:SetVerticalAlignment(V_CENTER) end)
                pcall(function() s:SetPadding({ Left = gap, Top = 0, Right = 0, Bottom = 0 }) end)
            end
        end
        add(label, BTN.FONT, look.text, 0)
        if value then add(value, BTN.VALUE_FONT, look.value, BTN.VALUE_GAP) end
        put(row, H_CENTER, V_CENTER, { Left = BTN.PAD_X, Top = 0, Right = BTN.PAD_X, Bottom = 0 })
    end
    return root
end
-- A drawn button's parts: its fill, its outline (4 lines), its marks (8), its label's texts (the second: a value).
local function buttonParts(w)
    local ov = childAt(w, 0)
    local lines, marks = {}, {}
    for i = 1, 4 do lines[#lines + 1] = childAt(ov, i) end
    for i = 1, 8 do marks[#marks + 1] = childAt(ov, 4 + i) end
    local row = childAt(ov, kids(ov) - 1)
    return childAt(ov, 0), lines, marks, childAt(row, 0), childAt(row, 1)
end

-- ---------------------------------------------------------------- easing

-- An eased value { cur, to }: moves cur toward to; true while it moved.
local function ease(v, dt, tau, eps)
    if not v or v.cur == v.to then return false end
    v.cur = v.cur + (v.to - v.cur) * (1 - math.exp(-dt / tau))
    if math.abs(v.to - v.cur) < (eps or 0.01) then v.cur = v.to end
    return true
end
local function mix(a, b, t)
    return { R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t, A = a.A + (b.A - a.A) * t }
end
local function applyPill(w, b)
    if not w then return end
    pcall(function() w:SetRenderOpacity(b.op.cur) end)
    local c = b.glow.cur > 0 and mix(TINT_PLAIN, b.sel and TINT_HOVER_PICKED or TINT_HOVER, b.glow.cur) or TINT_PLAIN
    pcall(function() w.Background_Image:SetColorAndOpacity(c) end)
    if b.rise then pcall(function() w:SetRenderTranslation({ X = 0, Y = b.rise.cur * RISE }) end) end
end
local function applyIntro(panel)
    if not (panel and S.intro) then return end
    pcall(function() panel:SetRenderOpacity(S.intro.cur) end)
    pcall(function() panel:SetRenderTranslation({ X = (1 - S.intro.cur) * INTRO_SLIDE, Y = 0 }) end)
end
-- A drawn button as it is now (eased): hovered = lighter, its marks open outward; a click = a flash of its fill and a
-- little smaller for a moment; faded out while it does nothing; MATCH's value dropping in after a switch.
local function applyButton(w, b)
    if not (w and b) then return end
    local look = BTN[b.kind]
    local fill, lines, marks, _, value = buttonParts(w)
    local g, p = b.glow.cur, b.press.cur
    if fill then
        local c = mix(look.fill, look.fillHover, g)
        if p > 0 then c = mix(c, look.fillPress, p) end
        pcall(function() fill:SetBrushColor(c) end)
    end
    local lc = mix(look.line, look.lineHover, g)
    for _, l in ipairs(lines) do pcall(function() l:SetBrushColor(lc) end) end
    local mc, d = mix(look.mark, look.markHover, g), g * BTN.SPREAD
    for i, m in ipairs(marks) do
        local dir = BTN.CORNERS[math.floor((i - 1) / 2) + 1]
        pcall(function() m:SetBrushColor(mc) end)
        pcall(function() m:SetRenderTranslation({ X = dir[1] * d, Y = dir[2] * d }) end)
    end
    if value and b.swap then
        pcall(function() value:SetRenderOpacity(1 - b.swap.cur) end)
        pcall(function() value:SetRenderTranslation({ X = 0, Y = -b.swap.cur * BTN.SWAP }) end)
    end
    pcall(function() w:SetRenderOpacity(b.vis.cur) end)
    local s = 1 - p * BTN.PRESS
    pcall(function() w:SetRenderScale({ X = s, Y = s }) end)
end
-- The green line: its thick part is the share that matches.
local function applyBar(u)
    local bar = part(u, P.BAR)
    if not (bar and S.bar) then return end
    local thick, thin = obj(childAt(bar, 0), "Slot"), obj(childAt(bar, 1), "Slot")
    local share = S.bar.cur
    if thick then pcall(function() thick:SetSize({ SizeRule = 1, Value = share }) end) end
    if thin then pcall(function() thin:SetSize({ SizeRule = 1, Value = 1 - share }) end) end
end
local function setText(w, key, s)
    if not w or S.head[key] == s then return end
    S.head[key] = s
    pcall(function() w:SetText(FText(s)) end)
end

-- The list as it is now: its opacity, and on its way out, lifted.
function FX.list(lv, f)
    pcall(function() lv:SetRenderOpacity(f.cur) end)
    if f.lift then pcall(function() lv:SetRenderTranslation({ X = 0, Y = -(1 - f.cur) * FX.LIFT }) end) end
end
-- A card coming in, as it is now.
function FX.apply(card, fx, p)
    pcall(function() card:SetRenderOpacity(fx.a.cur) end)
    pcall(function() card:SetRenderTranslation({ X = 0, Y = fx.y.cur * FX.DROP }) end)
    S.moved[p] = fx.y.cur ~= 0 or nil
end

-- One step per frame while something eases.
local frame
local function animate()
    if S.animating then return end
    S.animating = true
    S.lastFrame = os.clock()
    later(1, function()
        local ok, err = pcall(frame)
        if not ok then
            S.animating = false
            if not S.animErr then S.animErr = true; log("easing: " .. tostring(err)) end
        end
    end)
end
frame = function()
    S.animating = false
    if not S.ready or S.off then return end
    local t = os.clock()
    local dt = math.max(0.001, math.min(0.05, t - (S.lastFrame or t)))
    local u = ui()
    if not (u and u.box) then return end
    local more = false
    for _, b in ipairs(S.pills) do
        if b.wait and t < b.wait then
            more = true   -- its row hasn't started yet
        else
            b.wait = nil
            local a, c, r = ease(b.op, dt, TAU.GREY), ease(b.glow, dt, TAU.HOVER), ease(b.rise, dt, TAU.RISE)
            if a or c or r then applyPill(pillW(u, b), b); more = true end
        end
    end
    if ease(S.intro, dt, TAU.INTRO) then applyIntro(u.panel); more = true end
    if ease(S.bar, dt, TAU.BAR) then applyBar(u); more = true end
    for k, b in pairs(S.btn) do
        local g, p, v = ease(b.glow, dt, TAU.BTN), ease(b.press, dt, TAU.PRESS), ease(b.vis, dt, TAU.OFF)
        local s = ease(b.swap, dt, TAU.SWAP)
        if g or p or v or s then applyButton(k == "match" and matchButton(u) or resetButton(u), b); more = true end
    end
    if ease(S.count, dt, TAU.COUNT, 0.5) then
        setText(nameText(u), "name", string.format(S.countFmt, math.floor(S.count.cur + 0.5)))
        more = true
    end
    -- the tickers on the cards slide on (all together)
    if S.tickAny and S.up then
        FX.tickers(u, t)
        more = true
    end
    -- the list: on its way out (a pick), back in (0.8's dim, or no cards came in)
    local f = S.listFade
    if f then
        if t < (f.hold or 0) then
            more = true
        elseif ease(f, dt, f.tau or TAU.LIST) then
            FX.list(u.lv, f)
            more = true
        else
            S.listFade = nil
        end
    end
    if S.outEnd then more = true end
    if S.awaitIn then
        if t >= S.awaitIn then
            S.awaitIn, S.expectIn, S.wantIn = nil, nil, nil
            S.listFade = { cur = 0, to = 1 }
            pcall(function() u.lv:SetRenderTranslation({ X = 0, Y = 0 }) end)
            if cfg.dev then log("card animation: no cards came in, the list fades back") end
        end
        more = true
    end
    -- the cards coming in, each when its diagonal's turn comes
    if S.cardFx then
        local busy = false
        for _, card in ipairs(displayed(u.lv)) do
            local p = pathOf(card)
            local fx = p and S.cardFx[p]
            if fx then
                if fx.wait and t < fx.wait then
                    busy = true
                else
                    fx.wait = nil
                    local a, y = ease(fx.a, dt, TAU.CARD), ease(fx.y, dt, TAU.CARD)
                    if a or y then FX.apply(card, fx, p); busy = true else S.cardFx[p] = nil end
                end
            end
        end
        if busy then more = true else S.cardFx = nil end
    end
    if more then animate() end
end

-- ---------------------------------------------------------------- the tag picker

-- A pill as it should look: picked = the chip's equipped look; greyed = the group doesn't have the tag (a picked tag
-- stays clickable, to unpick it); hovered = lighter. Opacity and hover ease to their new values (force: at once).
-- UpdateTrait makes the chip hit-test invisible again: after it, the pill is made visible to the mouse once more.
local function setPill(u, b, force, w)
    w = w or pillW(u, b)
    if not w then return end
    local sel, enabled = S.picked[b.key] == true, available(b.key)
    local greyed = not enabled and not sel
    local relook = force or b.sel ~= sel
    if relook then
        b.sel = sel
        pcall(function() w:UpdateTrait(FText(b.label), sel) end)
        if sel and not S.check then setVis(obj(w, "Img_Equipped"), COLLAPSED) end   -- three columns: green only
        pcall(function() w:SetVisibility(VISIBLE) end)
    end
    b.greyed = greyed
    b.op.to = greyed and PILL_GREY or 1.0
    b.glow.to = (S.hover == b.i and not greyed) and 1 or 0
    if force and not b.wait then b.op.cur, b.glow.cur = b.op.to, b.glow.to end
    if relook then applyPill(w, b) end
    if b.op.cur ~= b.op.to or b.glow.cur ~= b.glow.to then animate() end
end
local function updatePills(u)
    for _, b in ipairs(S.pills) do setPill(u, b) end
end

-- The header and the buttons as the picks are: the count (counting to its new number), the green line, MATCH's value,
-- the tabs (with their picks; their titles are set every time: the button may set its own when it changes its look),
-- RESET faded out without picks.
local function updateHeader(u)
    if not (u and u.box) then return end
    local picks, total = pickCount(), S.total
    if total then
        local n = picks > 0 and (S.hits or 0) or total
        S.countFmt = picks > 0 and ("%d OF " .. total .. " SKILLS") or "%d SKILLS"
        if not S.count then
            S.count = { cur = n, to = n }
        elseif S.count.to ~= n then
            S.count.to = n
            animate()
        end
        setText(nameText(u), "name", string.format(S.countFmt, math.floor(S.count.cur + 0.5)))
    else
        setText(nameText(u), "name", "")
    end
    local perTab = {}
    for _, b in ipairs(S.pills) do
        if S.picked[b.key] then perTab[b.tab] = (perTab[b.tab] or 0) + 1 end
    end
    local _, _, _, _, mvalue = buttonParts(matchButton(u))
    setText(mvalue, "match", mode.any and "ANY" or "ALL")
    local share = BAR_SHARE
    if picks > 0 and total and total > 0 then share = math.max(0.02, math.min(1, (S.hits or 0) / total)) end
    if not S.bar then
        S.bar = { cur = share, to = share }
        applyBar(u)
    elseif S.bar.to ~= share then
        S.bar.to = share
        animate()
    end
    for k = 1, S.tabs do
        local n = perTab[k] or 0
        local title = obj(tabButton(u, k), "Title_T")
        if title then pcall(function() title:SetText(FText(TABS[k] .. (n > 0 and (" (" .. n .. ")") or ""))) end) end
    end
    local r = S.btn.reset
    if r.off ~= (picks == 0) then
        r.off = picks == 0
        r.vis.to = r.off and BTN.OFF or 1
        if r.off then r.glow.to = 0 end
        animate()
    end
end

-- A tab's pills rise in, row by row.
local function cascade(u, tab)
    local t = os.clock()
    for _, b in ipairs(S.pills) do
        if b.tab == tab then
            b.op.cur = 0
            b.rise = { cur = 1, to = 0 }
            b.wait = t + b.row * RISE_STEP
            applyPill(pillW(u, b), b)
        end
    end
    animate()
end
-- The tab k shown: its page, its button lit (rise: its pills rise in).
local function showTab(u, k, rise)
    if not (u and u.box) then return end
    if not k or k < 1 or k > S.tabs then k = 1 end
    local changed = k ~= S.tab
    S.tab = k
    for j = 1, #TABS do
        setVis(page(u, j), j == k and SELF_HIT_INVISIBLE or COLLAPSED)
        local btn = tabButton(u, j)
        if btn then pcall(function() btn:SetActive(j == k) end) end
    end
    if changed then pcall(function() part(u, P.PAGES):ScrollToStart() end) end
    local old = S.hover and S.pills[S.hover]
    if old and old.tab ~= k then S.hover = nil; setPill(u, old) end
    updateHeader(u)
    if rise then cascade(u, k) end
end

-- A group's title: small and grey, as the info panel's "// SKILL".
local function putTitle(box, wt, title, src, first)
    local t = makeText(wt, "// " .. title:upper(), src, TYPE_FONT, GREY)
    addToBox(box, t, { Left = 0, Top = first and 0 or 10, Right = 0, Bottom = 6 })
end
-- A pill, made: its label in the middle, a little taller than a card's chip. Its look comes when it's placed.
local function makePill(scr, cls, key, label, kind)
    local w = create(scr, cls)
    if not w then return nil end
    local sl = obj(parentOf(obj(w, "Text")), "Slot")   -- the chip's HorizontalBox_0 in its Overlay_0
    if sl then
        pcall(function() sl:SetHorizontalAlignment(H_CENTER) end)
        local pad
        pcall(function()
            local q = sl.Padding
            pad = { Left = q.Left, Top = q.Top + PILL_PAD_Y, Right = q.Right, Bottom = q.Bottom + PILL_PAD_Y }
        end)
        if pad then pcall(function() sl:SetPadding(pad) end) end
    end
    return w, { key = key, label = label, kind = kind, op = { cur = 1, to = 1 }, glow = { cur = 0, to = 0 } }
end
-- A row of pills: cells { w, span (columns), pill = its record }. Each cell gets its columns' share of the row and
-- the gaps between them, so every row lines up with the others.
local function putRow(box, wt, cells, tab)
    local row = construct(HBOX, wt)
    if not (row and addToBox(box, row, { Left = 0, Top = 0, Right = 0, Bottom = PILL_GAP })) then return end
    local r = kids(box) - 1
    local unit, g, col = cellUnit(), PILL_GAP, 0
    for _, c in ipairs(cells) do
        local slot
        if c.w then pcall(function() slot = row:AddChild(c.w) end) end
        if valid(slot) then
            local s = c.span
            pcall(function() slot:SetSize({ SizeRule = 1, Value = s * unit + (s - 1) * g }) end)
            pcall(function() slot:SetPadding({ Left = col > 0 and g / 2 or 0, Top = 0,
                Right = col + s < S.cols and g / 2 or 0, Bottom = 0 }) end)
            if c.pill then
                local b = c.pill
                b.tab, b.row, b.col = tab, r, kids(row) - 1
                S.pills[#S.pills + 1] = b
                b.i = #S.pills
                setPill(nil, b, true, c.w)
            end
        end
        col = col + c.span
    end
end
-- A group: its title, then its pills, row by row.
local function addGroup(box, wt, scr, cls, tab, title, entries, src, first)
    if title then putTitle(box, wt, title, src, first) end
    local cells, used = {}, 0
    local function flush()
        if used == 0 then return end
        if used < S.cols then cells[#cells + 1] = { w = construct(SPACER, wt), span = S.cols - used } end
        putRow(box, wt, cells, tab)
        cells, used = {}, 0
    end
    for _, e in ipairs(entries) do
        local w, b = makePill(scr, cls, e.key, e.label, e.kind)
        if w then
            local s = spanOf(e.label)
            if used + s > S.cols then flush() end
            cells[#cells + 1] = { w = w, span = s, pill = b }
            used = used + s
        end
    end
    flush()
end

-- The texts' class and font: the group tabs' title.
local function textSource(nav)
    return obj(childAt(obj(nav, "Panel_ButtonContainer"), 0), "Title_T")
end

-- (Re)fills the tabs' pages: EFFECTS with our tags, GEAR with the game's, group by group.
local function fillMenu(u)
    local scr, cls = u and u.scr, find(CHIP_CLASS)
    if not (u and u.box and scr and cls) then return end
    local t0 = os.clock()
    local wt = obj(scr, "WidgetTree")
    local src = textSource(u.nav)
    S.adding = true
    local ok, err = pcall(function()
        S.pills, S.hover = {}, nil
        local tabs = { {}, {} }
        for _, g in ipairs(ourGroups()) do
            local entries = {}
            for _, label in ipairs(g.tags) do entries[#entries + 1] = { key = label:lower(), label = label, kind = "ours" } end
            tabs[1][#tabs[1] + 1] = { name = g.name, entries = entries }
        end
        S.tabs = 1
        if cfg.gameTags then
            S.tabs = 2
            for _, g in ipairs(gameGroups()) do
                local entries = {}
                for _, internal in ipairs(g.tags) do
                    entries[#entries + 1] = { key = "g:" .. internal, label = pickLabel(internal), kind = "game" }
                end
                tabs[2][#tabs[2] + 1] = { name = g.name, entries = entries }
            end
        end
        for k = 1, #TABS do
            local pg = page(u, k)
            if pg then
                pg:ClearChildren()
                for gi, g in ipairs(k <= S.tabs and tabs[k] or {}) do
                    addGroup(pg, wt, scr, cls, k, g.name, g.entries, src, gi == 1)
                end
            end
        end
    end)
    S.adding = false
    if not ok then log("filling the tag picker failed: " .. tostring(err)) end
    -- picks of tags that are gone
    local listed = {}
    for _, b in ipairs(S.pills) do listed[b.key] = true end
    for k in pairs(S.picked) do if not listed[k] then S.picked[k] = nil end end
    S.pickKey = pickKeyOf()
    u.rows = {}
    setVis(part(u, P.TABS), S.tabs > 1 and SELF_HIT_INVISIBLE or COLLAPSED)
    updatePills(u)
    showTab(u, S.tab, false)
    pcall(function() part(u, P.PAGES):ScrollToStart() end)
    if cfg.dev then log(string.format("tag picker: %d pills in %d tabs (%.0f ms)", #S.pills, S.tabs, ms(t0))) end
end

-- A learned chip text for a game tag: the pill follows (unless it has its own short name), and so does the card's
-- short name. A label that needs more columns now: the picker is laid out again once nothing scrolls.
local function relabel(internal, text, u)
    local old = gameLabel[internal]
    if old == text then return end
    gameLabel[internal] = text
    shortName(internal, text)
    log("game tag " .. internal .. " shows as \"" .. text .. "\"")
    if PICK_LABEL[internal] then return end
    for _, b in ipairs(S.pills) do
        if b.key == "g:" .. internal then
            if spanOf(text) > spanOf(b.label) then S.menuStale = true end
            b.label = text
            setPill(u, b, true)
        end
    end
end

-- ---------------------------------------------------------------- ordering the list

local function schedule(why, ms) end   -- defined below
local function cardsSoon() end         -- defined below

-- Asks the screen to fill its list again (the game's own way: its "Update Items"); the ordering follows the refill.
local function refill(u, why)
    local scr = u and u.scr
    if not scr then return end
    local ok, err = pcall(function() scr["Update Items"](scr) end)
    if not ok then
        if not S.refillFailLogged then log("Update Items failed (" .. tostring(err) .. "); the group tabs are asked instead") end
        S.refillFailLogged = true
        local i = u.nav and get(u.nav, "ActiveIndex")
        if type(i) == "number" then pcall(function() u.nav:UpdateIndex(i, true, true) end) end
    end
    schedule(why, 1)
end

local function refresh(why)
    S.pending = false
    if S.off or not cfg.enabled or not S.ready then return end
    local u = ui()
    local lv = u and u.lv
    if not lv then return end
    S.viewKey = FX.viewKey(u.scr, u.nav)
    local sig = sigOf(lv)
    local fresh = sig ~= S.sig
    -- the points: on every refill (an equip refills the list with the same skills: not "fresh")
    FX.notePoints(lv)
    FX.tabPoints(u)
    local any = mode.any
    local pk = pickKeyOf() .. (any and "|any" or "")
    if not fresh and S.orderedKey == pk then FX.ready() return end   -- nothing new (cards waiting: they come in)
    local t0 = os.clock()

    -- the skills in the list with their keys, and how many picked tags each has; the tags still worth picking: those
    -- of the skills that have every pick (MATCH ALL; all the group's tags without picks), all the group's (MATCH ANY)
    local items = {}
    local n = 0
    pcall(function() n = lv:GetNumItems() end)
    local avail = {}
    local picks = pickCount()
    for i = 0, n - 1 do
        local it
        pcall(function() it = lv:GetItemAt(i) end)
        if valid(it) then
            local _, keys = keysOf(obj(it, "ItemData"))
            local m, d = 0, 0   -- picks it has; those it names itself (not through its group)
            for k, how in pairs(keys) do
                if S.picked[k] then m = m + 1; if how == true then d = d + 1 end end
            end
            if any or m == picks then
                for k in pairs(keys) do avail[k] = true end
            end
            items[#items + 1] = { o = it, m = m, d = d, i = #items + 1 }
        end
    end
    S.avail = avail

    -- most picked tags first, of those the skills that name the picks, otherwise the game's order
    local moved = 0
    if picks > 0 then
        local want = {}
        for _, e in ipairs(items) do want[#want + 1] = e end
        table.sort(want, function(a, b)
            if a.m ~= b.m then return a.m > b.m end
            if a.d ~= b.d then return a.d > b.d end
            return a.i < b.i
        end)
        local k = 1
        while k <= #want and want[k] == items[k] do k = k + 1 end
        S.busy = true
        for j = k, #want do
            local o = want[j].o
            if pcall(function() lv:RemoveItem(o) end) then
                pcall(function() lv:AddItem(o) end)
                moved = moved + 1
            end
        end
        S.busy = false
    end
    -- back to the top for new picks (not for MATCH switched without picks)
    if pk ~= S.orderedKey and (picks > 0 or S.orderedPicks ~= "") then pcall(function() lv:ScrollToTop() end) end
    S.orderedKey, S.orderedPicks = pk, pickKeyOf()
    S.sig = sigOf(lv)
    if S.listFade then S.listFade.hold = 0; animate() end   -- ordered: the list fades back in
    local hits = 0
    for _, e in ipairs(items) do
        if picks > 0 and ((any and e.m > 0) or e.m == picks) then hits = hits + 1 end
    end
    S.hits, S.total = hits, #items
    updatePills(u)
    updateHeader(u)
    cardsSoon()
    FX.ready()
    if cfg.dev then
        log(string.format("order (%s): picks [%s], %d of %d skills match, %d moved (%.0f ms)", tostring(why), pk, hits,
            #items, moved, ms(t0)))
    end
end

schedule = function(why, ms)
    if S.pending then return end
    S.pending = true
    later(ms or 1, function()
        local ok, err = pcall(refresh, why)
        if not ok then S.pending = false; S.busy = false; log("ordering failed: " .. tostring(err)) end
    end)
end

-- The picks changed: pills, header, then the list. Cards animated: the list fades and lifts away, is filled again
-- (hidden), and its cards come in once it's ordered; picks while it goes out or waits for its cards join that refill.
-- Otherwise: the list dims until it's in its new order, then fades back in (not while the game animates it).
local function afterPick(u, why)
    S.pickKey = pickKeyOf()
    updatePills(u)
    updateHeader(u)
    if cfg.dev then log("picks: [" .. S.pickKey .. "]") end
    if cfg.animateCards then
        if S.outEnd then return end
        if S.expectIn then refill(u, why) return end
        local cur
        pcall(function() cur = u.lv:GetRenderOpacity() end)
        S.listFade = { cur = type(cur) == "number" and cur or 1, to = 0, tau = TAU.OUT, lift = true }
        S.outEnd = os.clock() + FX.OUT
        animate()
        later(math.floor(FX.OUT * 1000), function()
            local ok, err = pcall(function()
                S.outEnd = nil
                if S.off or not S.up then return end   -- off, or the screen closed meanwhile
                local v = ui()
                if not (v and v.lv) then return end
                FX.hide(v.lv)
                refill(v, why)
            end)
            if not ok then log("card animation: " .. tostring(err)) end
        end)
        return
    end
    local cur
    pcall(function() cur = u.lv:GetRenderOpacity() end)
    if S.listFade or (type(cur) == "number" and cur > 0.99) then
        S.listFade = { cur = LIST_FADE, to = 1, hold = os.clock() + LIST_HOLD }
        pcall(function() u.lv:SetRenderOpacity(LIST_FADE) end)
        animate()
    end
    refill(u, why)
end
-- A click on a pill.
local function toggle(u, i)
    local b = S.pills[i]
    if not b or S.off then return end
    if S.picked[b.key] then
        S.picked[b.key] = nil
    elseif available(b.key) then
        S.picked[b.key] = true
    else
        return   -- greyed out
    end
    sound(S.sndClick)
    afterPick(u, "pick")
end
-- RESET.
local function resetPicks(u)
    if S.off or pickCount() == 0 then return end
    S.picked = {}
    sound(S.sndClick)
    local b = S.btn.reset
    b.press.cur = 1
    applyButton(resetButton(u), b)
    afterPick(u, "reset")
end
-- MATCH: ALL <-> ANY (for this game session; the match setting is the start). The new value drops in.
local function toggleMatch(u)
    if S.off then return end
    mode.any = not mode.any
    sound(S.sndClick)
    local b = S.btn.match
    b.press.cur, b.swap.cur = 1, 1
    applyButton(matchButton(u), b)
    animate()
    if pickCount() > 0 then
        afterPick(u, "match")
    else
        updateHeader(u)
        schedule("match", 1)   -- the tags worth picking
    end
end

-- The pill under the mouse (its index), of the tab shown: the last one first, then all of them (for the hover only
-- while the mouse is over the picker; a click looks at every pill).
local function hoveredPill(u, anywhere)
    if not (u and u.box) then return nil end
    if S.hover and isHovered(pillW(u, S.pills[S.hover])) then return S.hover end
    if not anywhere then
        local over = true
        pcall(function() over = u.panel:IsHovered() end)
        if over == false then return nil end
    end
    for i, b in ipairs(S.pills) do
        if b.tab == S.tab and isHovered(pillW(u, b)) then return i end
    end
    return nil
end
-- The drawn button under the mouse: lit (eased), the hover sound.
local function buttonHover(u)
    local over
    for _, k in ipairs({ "match", "reset" }) do
        local w = k == "match" and matchButton(u) or resetButton(u)
        if not S.btn[k].off and isHovered(w) then over = k end
    end
    if over == S.btnHover then return end
    S.btnHover = over
    for k, b in pairs(S.btn) do b.glow.to = (k == over) and 1 or 0 end
    if over then sound(S.sndFocus) end
    animate()
end
local function hoverPass(u)
    if S.off or not S.ready then return end
    buttonHover(u)
    local h = hoveredPill(u, false)
    if h == S.hover then return end
    local old = S.pills[S.hover]
    S.hover = h
    if old then setPill(u, old) end
    local b = S.pills[h]
    if b then
        setPill(u, b)
        if not b.greyed then sound(S.sndFocus) end
    end
end

-- A click in the picker: MATCH, RESET, a tab, a pill. The game's tab buttons may change their own look when
-- clicked: theirs is set again a moment later.
local function click(u)
    local what
    if isHovered(matchButton(u)) then
        what = "MATCH"
        toggleMatch(u)
    elseif isHovered(resetButton(u)) then
        what = "RESET"
        resetPicks(u)
    else
        for k = 1, S.tabs do
            if isHovered(tabButton(u, k)) then
                what = "tab " .. TABS[k]
                showTab(u, k, k ~= S.tab)
                later(80, function()
                    local v = ui()
                    if v and v.box and not S.off then pcall(showTab, v, S.tab, false) end
                end)
                break
            end
        end
    end
    if not what then
        local i = hoveredPill(u, true)
        what = i and S.pills[i].label or nil
        if i then toggle(u, i) end
    end
    if cfg.dev then log("click: " .. (what or "nothing of ours under the mouse")) end
end

-- ---------------------------------------------------------------- the skill cards

local chipTextCandidates = {}   -- internal game tag -> { text = true } (narrowed card by card)
local function learn(gameTags, texts, u)
    if #gameTags == 0 or #gameTags ~= #texts then return end
    for _, g in ipairs(gameTags) do
        local cand = chipTextCandidates[g]
        local now = {}
        for _, t in ipairs(texts) do if not cand or cand[t] then now[t] = true end end
        chipTextCandidates[g] = now
        local only, count = nil, 0
        for t in pairs(now) do only = t; count = count + 1 end
        if count == 1 then relabel(g, only, u) end
    end
end

-- A card back to the game's own: our chips hidden (it keeps them for its next skill), the game's long names, its
-- "..." as the game had it.
local function hideChips(card, rec)
    local box = obj(card, "WBox_Tags")
    pcall(function() box:SetRenderOpacity(1) end)   -- a fade back in cut short
    rec.backT0, rec.grow = nil, nil
    for i = 0, kids(box) - 1 do
        local c = childAt(box, i)
        local cp = c and pathOf(c)
        if cp and S.ours[cp] then
            setVis(c, COLLAPSED)
        elseif c then
            if cp and S.tucked and S.tucked[cp] then
                setVis(c, S.tucked[cp].vis)
                S.tucked[cp] = nil
            end
            local t = obj(c, "Text")
            local long = LONG_OF[textOf(t)]
            if long then pcall(function() t:SetText(FText(long)) end) end
            if cp and S.lit and S.lit[cp] then
                S.lit[cp] = nil
                pcall(function() c:UpdateTrait(FText(long or textOf(t)), false) end)
            end
        end
    end
    rec.skill, rec.kids, rec.shortAt = nil, nil, nil
    if rec.ellipsis then
        setVis(obj(card, "WBP_InfoPanel_Trait_Elipsis"), rec.ellipsisWas or HIDDEN)
        rec.ellipsis = false
    end
end

-- The game chip we shortened on a card still says so (the game sets a card's chips again when it gets a skill).
local function shortKept(box, rec)
    if not rec.shortAt then return true end
    return textOf(obj(childAt(box, rec.shortAt), "Text")) == rec.shortText
end

-- Our tags on one card: the game's chips first (long names shortened, a loadout weapon lit green), then ours (picked
-- ones first), as many as fit in FX.TAG_ROOM, and a "+N" chip for the rest. The card under the mouse (S.hoverKey), when
-- they don't all fit: everything in a ticker (a strip FX.TAG_ROOM wide, clipped: the game's chips, green ones still
-- green, and ours; FX.tickers slides it), the game's own chips collapsed meanwhile (S.tucked). Ours are the box's
-- children with our paths (chips, the "+N" chip last, a ticker), never looked up by path.
local function cardChips(card, data, key, rec, u)
    local box = obj(card, "WBox_Tags")
    if not box then return rec end
    local bp = pathOf(box)
    local want = FX.ordered((cfg.cardTags and T.byAsset[key]) or {})
    local hov = key == S.hoverKey
    local wantKey = table.concat(want, ",") .. (hov and "|hover" or "")
    local n = kids(box)
    rec = rec or { mine = {} }
    S.tucked = S.tucked or {}
    if rec.skill == key and rec.wantKey == wantKey and rec.box == bp and rec.kids == n and shortKept(box, rec) and
        (not rec.ticker or rec.litKey == FX.litKey(box)) then
        return rec   -- as we left it (a ticker: the game's chips still lit as copied)
    end
    -- the box: our chips and ticker, the game's chips (shortened, measured, their texts learned), and whether ours
    -- come after the game's
    local mine, inBox, texts, gameSlot, lastGame, firstMine, ticker = {}, {}, {}, nil, -1, nil, nil
    local gameW, game = 0, {}
    rec.shortAt, rec.shortText = nil, nil
    local loadout = FX.loadout(card)
    for i = 0, n - 1 do
        local c = childAt(box, i)
        local cp = c and pathOf(c)
        if cp and S.ours[cp] then
            if clsName(c) == "SizeBox" then ticker = c else mine[#mine + 1] = c end
            inBox[cp] = true
            firstMine = firstMine or i
        elseif cp and (shown(c) or S.tucked[cp]) then
            local t = obj(c, "Text")
            local s = textOf(t)
            local short = SHORT_CHIP[s]
            if short then
                pcall(function() t:SetText(FText(short)) end)
                rec.shortAt, rec.shortText = i, short
            end
            texts[#texts + 1] = LONG_OF[s] or s
            FX.lightWeapon(c, LONG_OF[s] or s, short or s, loadout)
            local w = S.tucked[cp] and S.tucked[cp].w or FX.width(c, short or s)
            gameW = gameW + w + FX.TAG_GAP
            game[#game + 1] = { c = c, path = cp, w = w, text = short or s, on = shown(obj(c, "Img_Equipped")) }
            gameSlot = gameSlot or obj(c, "Slot")
            lastGame = i
        end
    end
    -- ours the game took out of the box (it cleared it): gone
    for _, p in ipairs(rec.mine) do
        if not inBox[p] then S.ours[p], S.chipText[p] = nil, nil end
    end
    learn(gameTagsOf(data, key), texts, u)
    S.quiet = 0
    local room = FX.TAG_ROOM - gameW
    local slots = #want > 0 and #want + 1 or 0   -- ours, and the "+N" chip
    local cls = #mine < slots and find(CHIP_CLASS)
    while #mine < slots do
        local w = cls and create(card, cls)
        if not w then break end
        mine[#mine + 1] = w
        S.ours[pathOf(w) or "?"] = true
    end
    local reorder = firstMine ~= nil and firstMine < lastGame
    local function intoBox(w)
        local slot
        pcall(function() slot = box:AddChild(w) end)
        if valid(slot) and gameSlot then
            pcall(function() slot:SetPadding(gameSlot.Padding) end)
            pcall(function() slot:SetHorizontalAlignment(gameSlot.HorizontalAlignment) end)
            pcall(function() slot:SetVerticalAlignment(gameSlot.VerticalAlignment) end)
        end
    end
    local function say(w, text)
        local p = pathOf(w)
        if S.chipText[p] ~= text then
            pcall(function() w:UpdateTrait(FText(text), false) end)
            S.chipText[p] = text
        end
        setVis(w, SELF_HIT_INVISIBLE)
    end
    S.adding = true
    -- our chips, with their texts, measured
    local paths, widths, all = {}, {}, 0
    for i, w in ipairs(mine) do
        local p = pathOf(w)
        paths[#paths + 1] = p
        if reorder or not inBox[p] then intoBox(w) end
        if i <= #want then
            say(w, want[i])
            widths[i] = FX.width(w, want[i])
            all = all + widths[i] + (i > 1 and FX.TAG_GAP or 0)
        end
    end
    local tick = hov and #want > 0 and all > room
    -- not all of them fit: as many as do with the "+N" chip after them
    local k, plusN = #want, 0
    local plus = mine[#want + 1]
    local wStill = gameW + all   -- the still row's width (a ticker opens from it)
    if all > room and plus then
        say(plus, "+" .. #want)
        local pw = FX.width(plus, "+" .. #want)
        local used = 0
        k = 0
        for i = 1, #want do
            local nxt = used + (i > 1 and FX.TAG_GAP or 0) + widths[i]
            if nxt + FX.TAG_GAP + pw > room then break end
            k, used = i, nxt
        end
        plusN = (pw <= room) and (#want - k) or -1
        if plusN > 0 then say(plus, "+" .. plusN) end
        wStill = gameW + used + (plusN > 0 and ((k > 0 and FX.TAG_GAP or 0) + pw) or 0)
    end
    for i, w in ipairs(mine) do
        local keep
        if i <= #want then keep = not tick and i <= k else keep = not tick and plusN > 0 end
        if not keep then setVis(w, COLLAPSED) end
    end
    if tick and not ticker then
        ticker = FX.makeTicker(card)
        if ticker then S.ours[pathOf(ticker) or "?"] = true end
    end
    if tick and not rec.ticker then
        -- a new hover: from its start, opening from the still row (its chips after those shown fade in)
        rec.tickKey = nil
        rec.grow = { from = math.min(wStill, FX.TAG_ROOM), show = #game + k }
    elseif rec.ticker and not tick then
        rec.grow, rec.backT0 = nil, os.clock()   -- the mouse gone: the still row fades back in
        pcall(function() box:SetRenderOpacity(0) end)
    end
    -- the game's chips: in the ticker while it runs, back in the box otherwise
    for _, g in ipairs(game) do
        if tick and ticker then
            if not S.tucked[g.path] then S.tucked[g.path] = { vis = vis(g.c), w = g.w } end
            setVis(g.c, COLLAPSED)
        elseif S.tucked[g.path] then
            setVis(g.c, S.tucked[g.path].vis)
            S.tucked[g.path] = nil
        end
    end
    if ticker then
        local tp = pathOf(ticker)
        paths[#paths + 1] = tp
        if reorder or not inBox[tp] then intoBox(ticker) end
        if tick then
            local items = {}
            for _, g in ipairs(game) do items[#items + 1] = { text = g.text, on = g.on } end
            for i = 1, #want do items[#items + 1] = { text = want[i], on = false } end
            FX.fillTicker(card, ticker, items, FX.TAG_ROOM, rec)
            setVis(ticker, SELF_HIT_INVISIBLE)
        else
            setVis(ticker, COLLAPSED)
        end
    end
    S.adding = false
    rec.mine = paths
    rec.ticker = tick and ticker ~= nil
    if rec.ticker then
        for i = 0, kids(box) - 1 do if childAt(box, i) and pathOf(childAt(box, i)) == pathOf(ticker) then rec.tickAt = i end end
        rec.tickPath = pathOf(ticker)
        rec.litKey = FX.litKey(box)
    end
    -- "..." when not even "+N" fits (or no ticker could be made)
    local e = obj(card, "WBP_InfoPanel_Trait_Elipsis")
    if ((tick and not ticker) or plusN < 0) and e then
        if not shown(e) then
            if not rec.ellipsis then rec.ellipsisWas = vis(e) end
            rec.ellipsis = true
            setVis(e, SELF_HIT_INVISIBLE)
        end
    elseif rec.ellipsis then
        setVis(e, rec.ellipsisWas or HIDDEN)
        rec.ellipsis = false
    end
    rec.skill, rec.wantKey, rec.box, rec.kids = key, wantKey, bp, kids(box)
    return rec
end

-- ---------------------------------------------------------------- the cards going out and coming in

-- What the loadout has, by the skills' names for it (UI.Prerequisite.<name>): the card's LoadoutContextTags, its
-- weapon tags translated (FX.WEAPON). Weapon tags it doesn't know: logged once (dev).
function FX.loadout(card)
    local have = {}
    local c = card and get(card, "LoadoutContextTags")
    if not c then return have end
    pcall(function()
        c.GameplayTags:ForEach(function(_, t)
            local tag = t:get().TagName:ToString()
            local pre = tag:match("^UI%.Prerequisite%.(.+)$")
            if pre then have[pre] = true end
            if tag:find("^Weapon%.") then
                local last = tag:match("([^%.]+)$"):lower():gsub("[^%a]", "")
                local internal = FX.WEAPON[last]
                if internal then
                    have[internal] = true
                elseif cfg.dev and not (S.unknownWeapon or {})[tag] then
                    S.unknownWeapon = S.unknownWeapon or {}
                    S.unknownWeapon[tag] = true
                    log("loadout tag the mod doesn't match to a skill tag: " .. tag)
                end
            end
        end)
    end)
    return have
end
-- A game chip of a weapon type or trait the loadout has: lit green with the check, as the game does for gear.
function FX.lightWeapon(chip, long, shownText, loadout)
    if not next(loadout) then return end
    local internal
    for k, v in pairs(gameLabel) do if v == long then internal = k break end end
    if not internal then return end
    local weapon = false
    for _, v in pairs(FX.WEAPON) do if v == internal then weapon = true break end end
    if not (weapon and loadout[internal]) then return end
    if shown(obj(chip, "Img_Equipped")) then return end
    pcall(function() chip:UpdateTrait(FText(shownText), true) end)
    S.lit = S.lit or {}
    S.lit[pathOf(chip) or "?"] = true
end
-- A widget's width (its desired size, laid out now); a guess from its text when it has none yet.
function FX.width(w, text)
    local x
    pcall(function() w:ForceLayoutPrepass() end)
    pcall(function() x = w:GetDesiredSize().X end)
    if type(x) == "number" and x > 0 then return x end
    return 16 + 9.8 * #(text or "")
end
-- A ticker: a SizeBox (as wide as the room, clipped) > a row of chips, not added anywhere yet.
function FX.makeTicker(card)
    local wt = obj(card, "WidgetTree") or card
    local sb, row = construct(SIZEBOX, wt), construct(HBOX, wt)
    if not (sb and row) then return nil end
    local s
    pcall(function() s = sb:AddChild(row) end)
    if valid(s) then pcall(function() s:SetHorizontalAlignment(H_LEFT) end) end
    pcall(function() sb:SetClipping(1) end)   -- clip to bounds
    pcall(function() sb:SetHeightOverride(FX.TAG_H) end)
    pcall(function() sb:SetVisibility(SELF_HIT_INVISIBLE) end)
    return sb
end
-- The game's chips on a card, shown or not and lit or not: a ticker copies them and keeps them collapsed, so it's made
-- again when one changes (the game's UpdateTrait, on an equip, shows a chip again).
function FX.litKey(box)
    local k = ""
    for i = 0, kids(box) - 1 do
        local c = childAt(box, i)
        local cp = c and pathOf(c)
        if cp and not S.ours[cp] then
            k = k .. (shown(c) and "v" or "c") .. (shown(obj(c, "Img_Equipped")) and "1" or "0")
        end
    end
    return k
end
-- A ticker's chips: items ({ text, on = lit green }) in a row; rec.span: the row's width, rec.room: the strip's;
-- rec.tickT0: when it started.
function FX.fillTicker(card, sb, want, room, rec)
    local row = childAt(sb, 0)
    if not row then return end
    if rec.tickPath ~= pathOf(sb) then rec.tickText = {} end
    rec.tickText = rec.tickText or {}
    local need = #want
    local cls = kids(row) < need and find(CHIP_CLASS)
    while kids(row) < need do
        local w = cls and create(card, cls)
        local s
        if w then pcall(function() s = row:AddChild(w) end) end
        if not valid(s) then break end
        pcall(function() s:SetVerticalAlignment(V_CENTER) end)
    end
    local cycle = 0
    for i = 0, kids(row) - 1 do
        local c = childAt(row, i)
        if i < need then
            local k = i % #want + 1
            local it = want[k]
            local was = it.text .. (it.on and "+" or "")
            if rec.tickText[i] ~= was then
                pcall(function() c:UpdateTrait(FText(it.text), it.on) end)
                rec.tickText[i] = was
            end
            setVis(c, SELF_HIT_INVISIBLE)
            local gap = k == #want and 0 or FX.TAG_GAP
            pcall(function() c.Slot:SetPadding({ Left = 0, Top = 0, Right = gap, Bottom = 0 }) end)
            cycle = cycle + FX.width(c, it.text) + gap
        else
            setVis(c, COLLAPSED)
        end
    end
    local key = table.concat(rec.tickText, "|", 0, math.max(0, need - 1))
    if rec.tickKey ~= key or rec.tickPath ~= pathOf(sb) then
        -- new chips or a new hover: from its start
        rec.tickKey, rec.tickT0, rec.tickX, rec.tickA = key, os.clock(), 0, 1
        rec.tickOff = rec.grow and FX.TICK_GROW or 0
        pcall(function() row:SetRenderTranslation({ X = 0, Y = 0 }) end)
        pcall(function() row:SetRenderOpacity(1) end)
        pcall(function() sb:SetWidthOverride(rec.grow and rec.grow.from or room) end)
        for i = 0, need - 1 do
            local c = childAt(row, i)
            local a = (rec.grow and i >= rec.grow.show) and 0 or 1
            if c then pcall(function() c:SetRenderOpacity(a) end) end
        end
    end
    rec.span, rec.room = cycle, room
end
-- Where a ticker is (x, opacity) this long after it started: rests, slides at a steady pace until its last chip
-- shows, rests, fades out, fades in at its start; over again.
function FX.tickAt(rec, dt)
    local d = math.max(0, rec.span - rec.room)
    local run = d / FX.TICK_SPEED
    local f, h, e = FX.TICK_FADE, FX.TICK_HOLD, FX.TICK_END
    local p = dt % (h + run + e + f + f)
    if p < h then return 0, 1 end
    p = p - h
    if p < run then return -p * FX.TICK_SPEED, 1 end
    p = p - run
    if p < e then return -d, 1 end
    p = p - e
    if p < f then return -d, 1 - p / f end
    return 0, (p - f) / f
end
-- Our tags in order: the picked ones first (they matter now), and with a game tag picked its group's (Flash:
-- Throwables, why a skill for all throwables matches); the rest as in tags.ini.
function FX.ordered(tags)
    if not next(S.picked) then return tags end
    local first, out = {}, {}
    for k in pairs(S.picked) do
        first[k] = true
        local grp = GROUP_KEY[k:match("^g:(.+)$") or ""]
        if grp then first[grp] = true end
    end
    for _, t in ipairs(tags) do if first[t:lower()] then out[#out + 1] = t end end
    for _, t in ipairs(tags) do if not first[t:lower()] then out[#out + 1] = t end end
    return out
end
-- Screen pixels per slate unit (the UI's scale), so a ticker moves in whole pixels: its chips' boxes and texts (which
-- the renderer puts on whole pixels) move together, without a jitter between them.
function FX.pixelScale(u)
    if S.pxScale then return S.pxScale end
    local v
    local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
    if lib then pcall(function() v = lib:GetViewportScale(u.scr) end) end
    S.pxScale = (type(v) == "number" and v > 0) and v or 1
    if cfg.dev then log(string.format("UI scale %.3f (tickers move in whole pixels)", S.pxScale)) end
    return S.pxScale
end
-- Every ticker on screen, slid to where it is now.
function FX.tickers(u, t)
    local px = FX.pixelScale(u)
    for _, card in ipairs(displayed(u.lv)) do
        local rec = S.cards[pathOf(card) or "?"]
        if rec and rec.ticker and rec.span and rec.tickT0 then
            local sb = childAt(obj(card, "WBox_Tags"), rec.tickAt)
            if sb and pathOf(sb) == rec.tickPath then
                local row = childAt(sb, 0)
                local dt = t - rec.tickT0
                local g = rec.grow
                if g then
                    -- opening: the strip widens (eased out), the chips that were hidden fade in
                    local e = math.min(1, dt / FX.TICK_GROW)
                    local s = 1 - (1 - e) ^ 3
                    local w = e >= 1 and rec.room or math.floor((g.from + (rec.room - g.from) * s) * px + 0.5) / px
                    if w ~= rec.tickW then
                        rec.tickW = w
                        pcall(function() sb:SetWidthOverride(w) end)
                    end
                    for i = g.show, kids(row) - 1 do
                        local c = childAt(row, i)
                        if c then pcall(function() c:SetRenderOpacity(s) end) end
                    end
                    if e >= 1 then rec.grow = nil end
                else
                    local x, a = FX.tickAt(rec, math.max(0, dt - (rec.tickOff or 0)))
                    x = math.floor(x * px + 0.5) / px
                    if row and (x ~= rec.tickX or a ~= rec.tickA) then
                        rec.tickX, rec.tickA = x, a
                        pcall(function() row:SetRenderTranslation({ X = x, Y = 0 }) end)
                        pcall(function() row:SetRenderOpacity(a) end)
                    end
                end
            end
        elseif rec and rec.backT0 then
            -- the mouse gone: the still row fades back in
            local a = math.min(1, (t - rec.backT0) / FX.TICK_BACK)
            pcall(function() obj(card, "WBox_Tags"):SetRenderOpacity(a) end)
            if a >= 1 then rec.backT0 = nil end
        end
    end
end
-- A card's opacity: greyed out when tags are picked and it doesn't match them (MATCH ALL: every pick, ANY: one).
function FX.base(data)
    if not next(S.picked) then return 1.0 end
    local _, keys = keysOf(data)
    local has, all = 0, 0
    for k in pairs(S.picked) do
        all = all + 1
        if keys[k] then has = has + 1 end
    end
    if (mode.any and has == 0) or (not mode.any and has < all) then return cfg.dim end
    return 1.0
end
-- What the list shows: the group (the group tabs' ActiveIndex) and the sort (the screen's SortMode, SortingTagIndex).
function FX.viewKey(scr, nav)
    local function v(o, f)
        local x = o and get(o, f)
        return (type(x) == "number" or type(x) == "string") and tostring(x) or "?"
    end
    return v(nav, "ActiveIndex") .. "|" .. v(scr, "SortMode") .. "|" .. v(scr, "SortingTagIndex")
end
-- ---------------------------------------------------------------- points spent per group
-- Each skill's cost and whether it's equipped, from every list the game shows: asset -> { g = group, cost, on }. The ALL
-- tab lists every skill, and a skill can only be equipped or unequipped in the list shown, so this stays right once a
-- group was seen. Cost: the skill's PerkCost, 0 for the role's free skills (bIsDefault); the list item's own Cost is
-- the price on the card, 0 once equipped. Checked live: the sum is the points ring's number (43).
FX.pts, FX.grp, FX.seenG = {}, {}, {}
FX.PTS_FONT = { "MediumPro", 11 }
FX.PTS_GREY = { R = 0.4, G = 0.41, B = 0.41, A = 1 }   -- like MATCH's label
FX.PTS_ON = { R = 1, G = 1, B = 1, A = 0.8 }            -- on the shown group's (green) tab
FX.PTS_PAD = 22                                          -- from the tab's right edge (clear of its slant)
-- A skill's group (its UI.SkillPerk.<Group> tag), lower case.
function FX.groupOf(data, key)
    local g = FX.grp[key]
    if g then return g end
    g = "?"
    pcall(function()
        data.AdditionalContextTagContainer.GameplayTags:ForEach(function(_, e)
            local tn = ""
            pcall(function() tn = e:get().TagName:ToString() end)
            local m = tn:match("^UI%.SkillPerk%.(%a+)$")
            if m then g = m:lower() end
        end)
    end)
    FX.grp[key] = g
    return g
end
-- Notes the costs and equipped states of the skills in the list.
function FX.notePoints(lv)
    local n = 0
    pcall(function() n = lv:GetNumItems() end)
    for i = 0, n - 1 do
        local it
        pcall(function() it = lv:GetItemAt(i) end)
        local data = valid(it) and obj(it, "ItemData")
        if data then
            local key = name(data):lower()
            local c = get(data, "PerkCost")
            if get(it, "bIsDefault") == true or type(c) ~= "number" then c = 0 end
            local g = FX.groupOf(data, key)
            FX.seenG[g] = true
            FX.pts[key] = { g = g, cost = c, on = get(it, "bIsEquipped") == true }
        end
    end
end
-- Points spent per group (lower case name -> points), from what was noted.
function FX.groupPoints()
    local sum = {}
    for _, e in pairs(FX.pts) do
        if e.on then sum[e.g] = (sum[e.g] or 0) + math.max(e.cost, 0) end
    end
    return sum
end

-- The points ring's number (WBP_RoleCardRibbon > WBP_SkillPointText > Text_Skillpoints). An equip changes it without
-- refilling the list the way the hooks see: when it changes, the points are counted again (and once more a little
-- later, the game may still be updating its items). Dev: logged when our total and the ring disagree.
function FX.ringText(u)
    local r = obj(u.scr, "WBP_RoleCardRibbon")
    return textOf(obj(obj(r, "WBP_SkillPointText"), "Text_Skillpoints"))
end
function FX.ringCheck(u)
    local ring = FX.ringText(u)
    if not ring or ring == S.ringText then return end
    S.ringText = ring
    local function recount()
        local u2 = ui()
        if not (u2 and u2.lv) or S.off then return end
        FX.notePoints(u2.lv)
        FX.tabPoints(u2)
        if cfg.dev then
            local total = 0
            for _, e in pairs(FX.pts) do if e.on then total = total + e.cost end end
            if tonumber(ring) and tonumber(ring) ~= total then
                log(string.format("points: the ring says %s, the groups add up to %d", ring, total))
            end
        end
    end
    recount()
    later(300, recount)
end

-- The points spent in each group on the game's group tabs: a small number at the right of each tab (not ALL), grey, light
-- on the shown group's tab; none for a group not seen yet, and none while the mod is off (show = false). Ours is a text
-- in the tab button's Content_O overlay, known by its path (S.ours).
function FX.tabPoints(u, show)
    local box = u and obj(u.nav, "Panel_ButtonContainer")
    if not box then return end
    local sum = FX.groupPoints()
    local active = get(u.nav, "ActiveIndex")
    for i = 1, kids(box) - 1 do
        local b = childAt(box, i)
        local title = obj(b, "Title_T")
        local root = b and get(obj(b, "WidgetTree"), "RootWidget")
        local content = root and childAt(root, 0)
        if title and content then
            local mine
            for k = 0, kids(content) - 1 do
                local c = childAt(content, k)
                if c and S.ours[pathOf(c) or "?"] then mine = c end
            end
            local g = (textOf(title) or ""):lower()
            local want = show ~= false and cfg.enabled and FX.seenG[g] and tostring(sum[g] or 0) or nil
            if want and not mine then
                mine = makeText(obj(b, "WidgetTree") or b, want, title, FX.PTS_FONT, FX.PTS_GREY)
                local slot
                if mine then pcall(function() slot = content:AddChild(mine) end) end
                if valid(slot) then
                    S.ours[pathOf(mine) or "?"] = true
                    pcall(function() slot:SetHorizontalAlignment(H_RIGHT) end)
                    pcall(function() slot:SetVerticalAlignment(V_CENTER) end)
                    pcall(function() slot:SetPadding({ Left = 0, Top = 0, Right = FX.PTS_PAD, Bottom = 0 }) end)
                else
                    mine = nil
                end
            end
            if mine then
                if want then
                    if textOf(mine) ~= want then pcall(function() mine:SetText(FText(want)) end) end
                    local c = (i == active) and FX.PTS_ON or FX.PTS_GREY
                    pcall(function() mine:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 }) end)
                    setVis(mine, HIT_INVISIBLE)
                else
                    setVis(mine, COLLAPSED)
                end
            end
        end
    end
end

-- The list hidden at once (before it's drawn again); its cards come in after the next ordering, or the list fades back
-- in after FX.WAIT anyway.
-- ---------------------------------------------------------------- hover and the info panel
-- The skill the info panel shows (its ItemDeco's ItemData; else the card whose skill's name the panel's name shows), the
-- panel's name text and its traits section.
function FX.panelParts(u)
    local ip = obj(u.scr, "WBP_Infopanel")
    local header = ip and obj(ip, "VBox_Header")
    if not header then return nil end
    local sec, nameT
    for i = 0, kids(header) - 1 do
        local c = childAt(header, i)
        local cn = c and clsName(c)
        if cn == "WBP_InfoPanel_Section_Traits_C" then
            sec = c
        elseif cn == "HorizontalBox" then
            local nm = childAt(c, 0)
            if nm and clsName(nm) == "WBP_InfoPanelSection_Name_C" then nameT = obj(nm, "Text") end
        end
    end
    local data = obj(get(ip, "ItemDeco"), "ItemData")
    if data and not S.ipWay then S.ipWay = "item"; if cfg.dev then log("info panel: its skill read from ItemDeco") end end
    if not data and nameT then
        local shown = (textOf(nameT) or ""):upper()
        for _, card in ipairs(displayed(u.lv)) do
            local d = cardSkill(card)
            local dn
            pcall(function() dn = d.DisplayName:ToString() end)
            if dn and dn:upper() == shown then data = d break end
        end
        if data and not S.ipWay then S.ipWay = "name"; if cfg.dev then log("info panel: its skill found by its name") end end
    end
    return data, sec, nameT
end
-- The card under the mouse: a card that says it's hovered; until one ever has, the info panel's skill (it follows the
-- mouse).
function FX.hoverKey(u, panelData)
    for _, card in ipairs(displayed(u.lv)) do
        local h
        pcall(function() h = card:IsHovered() end)
        if h then
            if not S.hoverWorks then S.hoverWorks = true; if cfg.dev then log("cards say when they're hovered") end end
            local d = cardSkill(card)
            return d and name(d):lower()
        end
    end
    if S.hoverWorks then return nil end
    return panelData and name(panelData):lower()
end
-- Our entries in the info panel's traits (a DynamicEntryBox the game fills again for each skill): all the shown skill's
-- tags of ours after the game's. Made again when the skill changes or the game filled the box again (its count changed).
function FX.panelChips(u, data, sec)
    local box = sec and obj(sec, "DynamicEntryBox")
    if not box then return end
    local key = data and name(data):lower()
    local want = (not S.off and cfg.enabled and cfg.cardTags and key and FX.ordered(T.byAsset[key] or {})) or {}
    local wantKey = (key or "") .. "|" .. table.concat(want, ",")
    local entries = {}
    pcall(function()
        local arr = box:GetAllEntries()
        for _, e in ipairs(arr or {}) do
            local w = e
            pcall(function() if e.get then w = e:get() end end)
            if valid(w) then entries[#entries + 1] = w end
        end
    end)
    local st = S.ipChips   -- (not S.panel: that is our picker's path)
    if st and st.key == wantKey and st.n == #entries then return end
    -- ours still in it (the game didn't fill it again yet): out first
    local mine = st and st.mine or {}
    for _, w in ipairs(entries) do
        if mine[pathOf(w) or "?"] then pcall(function() box:RemoveEntry(w) end) end
    end
    local now = {}
    local game = 0
    for _, w in ipairs(entries) do if not mine[pathOf(w) or "?"] then game = game + 1 end end
    for _, label in ipairs(want) do
        local w
        pcall(function() w = box:BP_CreateEntry() end)
        if valid(w) then
            pcall(function() w:UpdateTrait(FText(label), false) end)
            now[pathOf(w) or "?"] = true
        elseif not S.panelErr then
            S.panelErr = true
            log("info panel: couldn't add a tag chip (BP_CreateEntry)")
            break
        end
    end
    -- the section: shown while it has chips (the game collapses it for a skill without tags of its own)
    local count = game
    for _ in pairs(now) do count = count + 1 end
    if count > 0 then
        if not shown(sec) then setVis(sec, SELF_HIT_INVISIBLE) end
    elseif st and st.opened then
        setVis(sec, COLLAPSED)
    end
    local n = 0
    pcall(function() n = #box:GetAllEntries() end)
    S.ipChips = { key = wantKey, n = n, mine = now, opened = count > 0 and game == 0 }
end
-- Every 33 ms while the screen shows: the hovered card (its ticker) and the info panel's chips.
function FX.panelPass(u)
    local data, sec = FX.panelParts(u)
    FX.panelChips(u, data, sec)
    local hk = (not S.off) and FX.hoverKey(u, data) or nil
    if hk ~= S.hoverKey then
        S.hoverKey = hk
        FX.cardPass(u)
    end
end

function FX.hide(lv)
    S.listFade = nil
    pcall(function() lv:SetRenderOpacity(0) end)
    pcall(function() lv:SetRenderTranslation({ X = 0, Y = 0 }) end)
    S.expectIn, S.awaitIn = true, os.clock() + FX.WAIT
    animate()
end
-- The game fills its list (heard in a list hook): for another group or sort, the list is hidden right away and its
-- cards come in once it's ordered. A refill for the same group and sort (an equip) changes nothing.
function FX.groupChange(lv)
    if not (cfg.animateCards and S.ready and S.up and S.viewKey) or S.off or S.expectIn then return end
    local scr = find(S.screen)
    if not scr then return end
    local key = FX.viewKey(scr, obj(scr, "Navbar_SubCategory"))
    if key == S.viewKey then return end
    S.viewKey = key
    FX.hide(lv)
    if cfg.dev then log("list: another group or sort (" .. key .. "), its cards come in") end
end
-- The list ordered: its cards come in once they show their new skills (the next frame).
function FX.ready()
    if not S.expectIn then return end
    S.expectIn = nil
    S.wantIn = os.clock() + FX.FRAME
    cardsSoon()
end
-- The cards on screen come in: from below and invisible to their place and opacity, one diagonal of the grid after
-- the other (a card's place: its item's index in the list; cards per row: the list's width over a card's).
function FX.start(u)
    S.wantIn, S.awaitIn = nil, nil
    local lib = find(ENTRY_LIB)
    local list, first = {}, nil
    for _, card in ipairs(displayed(u.lv)) do
        local it, idx
        if lib then pcall(function() it = lib:GetListItemObject(card) end) end
        if valid(it) then pcall(function() idx = u.lv:GetIndexForItem(it) end) end
        if type(idx) ~= "number" or idx < 0 then idx = nil end
        if idx and (not first or idx < first) then first = idx end
        local data = valid(it) and obj(it, "ItemData")
        list[#list + 1] = { card = card, idx = idx, base = data and FX.base(data) or 1.0 }
    end
    local cols, last = S.listCols or FX.COLS, 0
    for _, e in ipairs(list) do
        if e.idx then
            local r = e.idx - first
            e.rank = math.floor(r / cols) + r % cols
            last = math.max(last, e.rank)
        end
    end
    local step = math.min(FX.STEP, FX.SPAN / math.max(1, last))
    local t = os.clock()
    S.cardFx, S.fxSince = {}, t
    for _, e in ipairs(list) do
        local p = pathOf(e.card)
        if p then
            local fx = { a = { cur = 0, to = e.base }, y = { cur = 1, to = 0 }, wait = t + (e.rank or last) * step }
            S.cardFx[p] = fx
            FX.apply(e.card, fx, p)
        end
    end
    S.listFade = nil
    pcall(function() u.lv:SetRenderOpacity(1) end)
    pcall(function() u.lv:SetRenderTranslation({ X = 0, Y = 0 }) end)
    animate()
    if cfg.dev then log(string.format("cards in (%d, %d diagonals, %.0f ms apart)", #list, last + 1, step * 1000)) end
end

-- Every card on screen: its chips, and greyed out when tags are picked and it doesn't match them (a card coming in
-- eases to that instead). Cards waiting to come in: they do once the list shows its new order.
local function cardPass(u)
    if S.off or not S.ready or not (u and u.lv) then return end
    local t0 = os.clock()
    -- cards still coming in long after they started (the easing stopped): as they should be, here
    if S.cardFx and t0 - (S.fxSince or t0) > 2 then S.cardFx = nil end
    for _, card in ipairs(displayed(u.lv)) do
        local cp = pathOf(card)
        local data = cp and cardSkill(card)
        local key = data and name(data):lower()
        if key then
            S.cards[cp] = cardChips(card, data, key, S.cards[cp], u)
            local op = FX.base(data)
            local fx = S.cardFx and S.cardFx[cp]
            if fx then
                fx.a.to = op
            else
                if S.moved[cp] then   -- left on its way in (scrolled away meanwhile)
                    pcall(function() card:SetRenderTranslation({ X = 0, Y = 0 }) end)
                    S.moved[cp] = nil
                end
                -- the actual opacity: the card's own animations may set it too
                local cur
                pcall(function() cur = card:GetRenderOpacity() end)
                if type(cur) ~= "number" or math.abs(cur - op) > 0.01 then
                    pcall(function() card:SetRenderOpacity(op) end)
                end
            end
        end
    end
    local tick = false
    for _, card in ipairs(displayed(u.lv)) do
        local rec = S.cards[pathOf(card) or "?"]
        if rec and (rec.ticker or rec.backT0) then tick = true break end
    end
    S.tickAny = tick
    if tick then animate() end
    local took = ms(t0)
    if cfg.dev and took >= 4 then log(string.format("cards: %.0f ms", took)) end
    if S.wantIn then
        if os.clock() >= S.wantIn then FX.start(u) else cardsSoon() end
    end
end

FX.cardPass = cardPass

-- A card's tag box changed (the game refilled it): its chips in the next frame, not at the next check.
cardsSoon = function()
    if S.cardsSoon then return end
    S.cardsSoon = true
    later(1, function()
        S.cardsSoon = false
        local u = ui()
        if not (u and shown(u.scr)) then return end
        local ok, err = pcall(cardPass, u)
        if not ok then log("cards: " .. tostring(err)) end
    end)
end

-- ---------------------------------------------------------------- building

-- The group tabs' sounds (hover, click), from their first button.
local function findSounds(nav)
    local btn = nav and childAt(obj(nav, "Panel_ButtonContainer"), 0)
    if btn then
        S.sndFocus = pathOf(obj(btn, "FocusedAudioEvent"))
        S.sndClick = pathOf(obj(btn, "ClickedAudioEvent"))
    end
end

-- The picker's parts, into its box in their order (a part that can't be made leaves a spacer, so the others keep
-- their places): "// FILTER"; the count and RESET; the green line; what the picks do; the tabs; the scroll box with
-- a page per tab. Returns what's missing, for the log.
local function buildParts(scr, wt, box, nav)
    local first = childAt(obj(nav, "Panel_ButtonContainer"), 0)
    local btnCls
    pcall(function() btnCls = first:GetClass() end)
    if not valid(btnCls) then btnCls = nil end
    local src = textSource(nav)
    local missing = {}
    local function put(w, pad, what)
        if not w then missing[#missing + 1] = what; w = construct(SPACER, wt) end
        return addToBox(box, w, pad), w
    end
    local none = { Left = 0, Top = 0, Right = 0, Bottom = 0 }
    -- a row: a text filling it, a drawn button at its right
    local function textAndButton(what, text, look, label, value, pad)
        local _, row = put(construct(HBOX, wt), pad, what .. " row")
        local s1
        pcall(function() s1 = row:AddChild(text or construct(SPACER, wt)) end)
        if valid(s1) then
            pcall(function() s1:SetSize({ SizeRule = 1, Value = 1 }) end)
            pcall(function() s1:SetVerticalAlignment(V_CENTER) end)
        end
        local b = drawButton(wt, look, src, label, value)
        if not b then missing[#missing + 1] = label end
        local s2
        pcall(function() s2 = row:AddChild(b or construct(SPACER, wt)) end)
        if valid(s2) then pcall(function() s2:SetVerticalAlignment(V_CENTER) end) end
    end
    textAndButton("title", makeText(wt, "// FILTER", src, TYPE_FONT, GREY), BTN.match, "MATCH",
        mode.any and "ANY" or "ALL", { Left = 0, Top = 0, Right = 0, Bottom = BTN.GAP })
    textAndButton("count", makeText(wt, "", src, NAME_FONT, WHITE), BTN.reset, "RESET", nil, none)

    local _, bar = put(construct(HBOX, wt), { Left = 0, Top = 8, Right = 0, Bottom = 8 }, "line")
    for _, c in ipairs({ { GREEN, 2, V_TOP, BAR_SHARE }, { GREEN_THIN, 1, V_CENTER, 1 - BAR_SHARE } }) do
        local line = construct(BORDER, wt) or construct(SPACER, wt)
        pcall(function() line:SetBrushColor(c[1]) end)
        pcall(function() line:SetPadding({ Left = 0, Top = c[2], Right = 0, Bottom = 0 }) end)   -- no content: that tall
        pcall(function() line:SetVisibility(HIT_INVISIBLE) end)
        local s
        pcall(function() s = bar:AddChild(line) end)
        if valid(s) then
            pcall(function() s:SetSize({ SizeRule = 1, Value = c[4] }) end)
            pcall(function() s:SetVerticalAlignment(c[3]) end)
        end
    end

    put(makeText(wt, DESC_TEXT, src, DESC_FONT, WARM, true), { Left = 0, Top = 0, Right = 0, Bottom = 12 }, "text")

    local _, tabs = put(construct(HBOX, wt), { Left = 0, Top = 0, Right = 0, Bottom = 10 }, "tab row")
    for k, label in ipairs(TABS) do
        local b = btnCls and makeTab(scr, btnCls, label)
        if not b then missing[#missing + 1] = label end
        local ok = b ~= nil
        b = b or construct(SPACER, wt)
        local s
        pcall(function() s = tabs:AddChild(b) end)
        if valid(s) then
            pcall(function() s:SetSize({ SizeRule = 1, Value = 1 }) end)
            pcall(function() s:SetPadding({ Left = k > 1 and 2 or 0, Top = 0, Right = k < #TABS and 2 or 0, Bottom = 0 }) end)
        end
        if ok then sizeTab(b, label, TAB_H) end
    end

    local sb = construct(SCROLL, wt)
    if sb then
        pcall(function() sb:SetOrientation(1) end)                 -- vertical
        pcall(function() sb:SetScrollBarVisibility(VISIBLE) end)
        pcall(function() sb:SetAlwaysShowScrollbar(false) end)     -- only when the pills don't all fit
        pcall(function() sb:SetScrollbarThickness({ X = SCROLLBAR, Y = SCROLLBAR }) end)
        pcall(function() sb:SetAllowOverscroll(false) end)
        pcall(function() sb:SetAnimateWheelScrolling(true) end)
    end
    local ss = put(sb, none, "scroll box")
    if ss and sb then pcall(function() ss:SetSize({ SizeRule = 1, Value = 1 }) end) end   -- the rest of the height
    for _ = 1, #TABS do
        local pg = construct(VBOX, wt)
        if not (sb and pg and pcall(function() sb:AddChild(pg) end)) then missing[#missing + 1] = "page" end
    end
    return missing
end

local function build(scr)
    S.buildTries = S.buildTries + 1
    local lv, nav = obj(scr, "ListView"), obj(scr, "Navbar_SubCategory")
    local canvas = parentOf(lv)
    local chipCls = find(CHIP_CLASS)
    if not (lv and nav and canvas and chipCls and worldOf(scr)) then
        if S.buildTries == 1 or S.buildTries == 20 then log("skills screen not ready yet (list " .. tostring(lv ~= nil) ..
            ", group tabs " .. tostring(nav ~= nil) .. ", tag chip " .. tostring(chipCls ~= nil) .. ")") end
        return false
    end
    local t0 = os.clock()
    S.built = true
    S.list = pathOf(lv)
    S.cols = cfg.columns
    S.check = S.cols < 3   -- the check only fits two columns
    findSounds(nav)
    local L, N = readLayout(obj(lv, "Slot")), readLayout(obj(nav, "Slot"))
    local ml, width
    if L then ml, width = menuLayout(L) end
    if not ml then log("can't place the tag picker (skill list: " .. fmtLayout(L) .. ")") return true end
    S.menuW = width
    -- top and bottom as the skill info panel's (when it's anchored as the list is)
    local I
    for i = 0, kids(canvas) - 1 do
        local c = childAt(canvas, i)
        if name(c) == "WBP_Infopanel" then I = readLayout(obj(c, "Slot")) break end
    end
    -- (a panel stretched top to bottom ignores its vertical alignment: the info panel's is 0.5, the list's 0)
    if I and I.aMinY == L.aMinY and I.aMaxY == L.aMaxY and (I.aMinY ~= I.aMaxY or I.alY == L.alY) then
        ml.top, ml.bottom = I.top, I.bottom
    end

    -- the info panel's recipe: blur > black at half (16 around) > the box with the parts
    local wt = obj(scr, "WidgetTree")
    local blur, shade, box = construct(BLUR, wt), construct(BORDER, wt), construct(VBOX, wt)
    if not (shade and box) then log("making the tag picker's boxes failed") return true end
    pcall(function() shade:SetBrushColor(PANEL_SHADE) end)
    pcall(function() shade:SetPadding({ Left = PANEL_PAD, Top = PANEL_PAD, Right = PANEL_PAD, Bottom = PANEL_PAD }) end)
    pcall(function() shade:AddChild(box) end)
    local panel = shade
    S.depth = 1
    if blur then
        pcall(function() blur:SetBlurStrength(PANEL_BLUR) end)
        local bs
        pcall(function() bs = blur:AddChild(shade) end)
        if valid(bs) then panel, S.depth = blur, 2 end
    end
    local slot
    pcall(function() slot = canvas:AddChild(panel) end)
    if not valid(slot) then log("adding the tag picker to the screen failed") return true end
    writeLayout(slot, ml)
    pcall(function() slot:SetZOrder((L.z or 0) + 1) end)
    pcall(function() slot:SetAutoSize(false) end)
    S.panel, S.panelIdx = pathOf(panel), kids(canvas) - 1
    S.ready = true
    local missing = buildParts(scr, wt, box, nav)
    local u = { scr = scr, lv = lv, nav = nav, panel = panel, box = box, rows = {}, parts = {}, pages = {} }
    fillMenu(u)
    applyButton(resetButton(u), S.btn.reset)
    applyButton(matchButton(u), S.btn.match)
    -- cards per row (for the cards coming in): the list's width over a card's
    local ew = get(lv, "EntryWidth")
    if type(ew) == "number" and ew > 0 and L.aMinX == L.aMaxX then S.listCols = math.max(1, math.floor(L.right / ew)) end
    -- in with the screen: now if it's up, else when it shows (the list too, its cards coming in)
    local up = shown(scr)
    S.intro = { cur = 0, to = up and 1 or 0 }
    applyIntro(panel)
    if up then
        cascade(u, S.tab)
    elseif cfg.animateCards then
        pcall(function() lv:SetRenderOpacity(0) end)
        S.hiddenList = true
    end

    log(string.format("tag picker added (%.0f wide, %d columns, %d pills, %d tabs, %s, %.0f ms, screen %s)", width,
        S.cols, #S.pills, S.tabs, S.depth == 2 and "blurred" or "no blur", ms(t0), up and "shown" or "still hidden"))
    if #missing > 0 then log("tag picker parts that couldn't be made: " .. table.concat(missing, ", ")) end
    log("skill list: " .. fmtLayout(L) .. ", cards per row " .. tostring(S.listCols or ("? (" .. FX.COLS .. ")")))
    log("group tabs: " .. fmtLayout(N))
    log("info panel: " .. fmtLayout(I))
    log("tag picker: " .. fmtLayout(ml))
    S.sig = nil
    if up then schedule("start", 1) end
    return true
end

-- ---------------------------------------------------------------- the loop

local function setOff(off, u)
    if S.off == off then return end
    S.off = off
    setVis(u.panel, off and COLLAPSED or VISIBLE)
    if off then
        S.picked, S.pickKey, S.hover, S.listFade = {}, "", nil, nil
        S.cardFx, S.moved, S.outEnd, S.expectIn, S.wantIn, S.awaitIn, S.hiddenList = nil, {}, nil, nil, nil, nil, nil
        pcall(function() u.lv:SetRenderOpacity(1.0) end)
        pcall(function() u.lv:SetRenderTranslation({ X = 0, Y = 0 }) end)
        for _, card in ipairs(displayed(u.lv)) do
            pcall(function() card:SetRenderOpacity(1.0) end)
            pcall(function() card:SetRenderTranslation({ X = 0, Y = 0 }) end)
            local rec = S.cards[pathOf(card) or "?"]
            if rec then hideChips(card, rec) end
        end
        updatePills(u)
        updateHeader(u)
        FX.tabPoints(u, false)
        pcall(FX.panelPass, u)
        refill(u, "off")
    else
        S.intro = { cur = 0, to = 1 }
        applyIntro(u.panel)
        if u.box then cascade(u, S.tab) else animate() end
        S.sig = nil
        schedule("on", 1)
    end
end

-- The screen shows (the picker slides in, its pills rise in, the list is ordered again and its cards come in) or
-- hides (the picker waits, invisible, and so does the list: no cards on screen before they come in).
local function onShow(u, up)
    if not S.ready or S.off then return end
    S.hover = nil
    S.intro = { cur = 0, to = up and 1 or 0 }
    applyIntro(u.panel)
    if up then
        if not S.sndClick then findSounds(u.nav) end
        if u.box then cascade(u, S.tab) else animate() end
        S.sig = nil
        if S.hiddenList then
            S.hiddenList = nil
            if cfg.animateCards then
                S.expectIn, S.awaitIn = true, os.clock() + FX.WAIT
                animate()
                schedule("show", 1)
            else
                pcall(function() u.lv:SetRenderOpacity(1) end)
            end
        end
    elseif cfg.animateCards then
        S.cardFx, S.outEnd, S.listFade, S.expectIn, S.wantIn, S.awaitIn = nil, nil, nil, nil, nil, nil
        pcall(function() u.lv:SetRenderOpacity(0) end)
        pcall(function() u.lv:SetRenderTranslation({ X = 0, Y = 0 }) end)
        S.hiddenList = true
    end
end

local function poll(u, up)
    -- settings.ini and tags.ini as they are now (read again about every 2 s while the screen is up)
    if up and os.clock() - (S.readAt or 0) >= 2 then
        S.readAt = os.clock()
        local gameBefore, anyBefore = cfg.gameTags, mode.any
        local c, t = readCfg(), readTags()
        if S.ready then
            if c then setOff(not cfg.enabled, u) end
            if c and anyBefore ~= mode.any and not S.off then
                updateHeader(u)
                S.sig = nil
                refill(u, "match setting")
            end
            if t or (c and gameBefore ~= cfg.gameTags) then
                fillMenu(u)
                for _, rec in pairs(S.cards) do rec.wantKey = "?" end   -- chips again
                if not S.off then S.sig = nil; refill(u, "settings") end
            end
        end
    end
    if not S.built then
        -- built ahead while the screen is hidden (in the main menu), or at once when it shows
        if cfg.enabled and S.buildTries < 100 and (up or S.ticks >= PREBUILD_TICKS) then build(u.scr) end
        return
    end
    if S.off or not S.ready or not up then return end
    FX.ringCheck(u)
    if u.lv and not S.pending and sigOf(u.lv) ~= S.sig then schedule("check", 1) end
    S.quiet = S.quiet + 1
    cardPass(u)

    if S.menuStale and S.quiet >= QUIET_CHECKS then
        S.menuStale = false
        fillMenu(u)
    end
end

-- Every 33 ms while the screen exists: shown or not, and the hover; the rest every 100 ms (every 400 ms hidden).
local looping = false
local function startLoop()
    if looping then return end
    looping = true
    local function tick()
        S.ticks = S.ticks + 1
        local u = ui()
        if not u then
            looping = false
            if cfg.dev then log("skills screen gone") end
            resetState(nil)
            return
        end
        local up = shown(u.scr)
        if up ~= S.up then
            S.up = up
            local ok, err = pcall(onShow, u, up)
            if not ok then log("show: " .. tostring(err)) end
        end
        if (up and S.ticks % 3 == 0) or S.ticks % 12 == 0 then
            local ok, err = pcall(poll, u, up)
            if not ok and not S.loopErr then S.loopErr = true; log("loop error: " .. tostring(err)) end
            if S.ready and not u.box then u = ui() end   -- just built
        end
        if up and S.ready and u and u.box then
            local ok, err = pcall(hoverPass, u)
            if not ok and not S.hoverErr then S.hoverErr = true; log("hover: " .. tostring(err)) end
            ok, err = pcall(FX.panelPass, u)
            if not ok and not S.panelPassErr then S.panelPassErr = true; log("info panel: " .. tostring(err)) end
        end
        later(33, tick)
    end
    later(100, tick)
end

-- ---------------------------------------------------------------- setup

readCfg()
readTags()

-- A new skills screen (made with its menu: the main menu, again after each heist).
pcall(NotifyOnNewObject, "/Script/Starbreeze.SBZMenuStackScreenWidget", function(o)
    local ok, err = pcall(function()
        if clsName(o) ~= SCREEN_CLASS then return end
        local p = pathOf(o)
        if isTemplate(p) then return end
        resetState(p)
        if cfg.dev then log("skills screen made: " .. p) end
        startLoop()
    end)
    if not ok then log("new screen: " .. tostring(err)) end
end)

-- The screen's blueprint fills its list through these native list functions: the ordering follows.
for _, fn in ipairs({ "BP_SetListItems", "AddItem", "ClearListItems" }) do
    local ok, err = pcall(RegisterHook, "/Script/UMG.ListView:" .. fn, function(self)
        if not S.list or S.pending or S.busy then return nil end
        local o
        pcall(function() o = self:get() end)
        if name(o) == "ListView" and pathOf(o) == S.list then
            local ok2, err2 = pcall(FX.groupChange, o)
            if not ok2 and not S.fxErr then S.fxErr = true; log("card animation: " .. tostring(err2)) end
            schedule(fn, 1)
        end
        return nil
    end)
    if not ok then log("hook ListView:" .. fn .. " failed: " .. tostring(err):match("^[^\n]*")) end
end

-- A card scrolled into view gets its skill's chips from its blueprint (its tag box is cleared and filled): our chips
-- follow in the next frame.
for _, fn in ipairs({ "/Script/UMG.PanelWidget:ClearChildren", "/Script/UMG.PanelWidget:AddChild",
    "/Script/UMG.WrapBox:AddChildToWrapBox" }) do
    local ok, err = pcall(RegisterHook, fn, function(self)
        if not S.ready or S.adding or S.off then return nil end
        local o
        pcall(function() o = self:get() end)
        if name(o) == "WBox_Tags" then cardsSoon() end
        return nil
    end)
    if not ok then log("hook " .. fn .. " failed: " .. tostring(err):match("^[^\n]*")) end
end

-- The mouse on the picker (nothing of the game's listens to our pills and buttons).
if Key and Key.LEFT_MOUSE_BUTTON then
    pcall(RegisterKeyBind, Key.LEFT_MOUSE_BUTTON, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(function()
                if not S.ready or S.off then return end
                local u = ui()
                if not (u and u.box and shown(u.scr)) then return end
                click(u)
            end)
            if not ok then log("click failed: " .. tostring(err)) end
        end)
    end)
end

-- ---------------------------------------------------------------- self-test probes (dev = true)

local devT0 = os.clock()
local function devPrint(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    local line = table.concat(parts, " ")
    local f = io.open(DEV .. "out.txt", "a")
    if f then f:write(string.format("[%8.2f] %s\n", os.clock() - devT0, line)) f:close() end
    log("dev: " .. line)
end
local devEnv = setmetatable({}, { __index = _G })
for k, v in pairs({
    p = devPrint, log = log, valid = valid, later = later, name = name, clsName = clsName, pathOf = pathOf,
    find = find, get = get, obj = obj, worldOf = worldOf, cfg = cfg, DEV = DEV, textOf = textOf,
    state = function() return S end, tags = function() return T end, refresh = refresh, refill = refill,
    schedule = schedule, sigOf = sigOf, readLayout = readLayout, fmtLayout = fmtLayout, toggle = toggle,
    fillMenu = fillMenu, cardPass = cardPass, cardSkill = cardSkill, gameLabel = gameLabel, hoveredPill = hoveredPill,
    ui = ui, pillW = pillW, childAt = childAt, kids = kids, displayed = displayed, ms = ms, part = part, page = page,
    showTab = showTab, resetPicks = resetPicks, updateHeader = updateHeader, click = click, tabButton = tabButton,
    resetButton = resetButton, nameText = nameText, matchButton = matchButton, toggleMatch = toggleMatch,
    mode = mode, FX = FX, applyButton = applyButton, buttonParts = buttonParts,
}) do devEnv[k] = v end
local function runProbe(text)
    local chunk, err = load(text, "=probe", "t", devEnv)
    if not chunk then devPrint("probe compile error: " .. tostring(err)) return end
    local res = table.pack(pcall(chunk))
    if not res[1] then devPrint("probe error: " .. tostring(res[2])) return end
    for i = 2, res.n do res[i] = tostring(res[i]) end
    if res.n > 1 then devPrint("=>", table.concat(res, " ", 2, res.n)) end
    devPrint("probe done")
end
local function devLoop()
    local f = io.open(DEV .. "cmd.lua", "r")
    if f then
        local text = f:read("*a")
        f:close()
        os.remove(DEV .. "cmd.lua")
        local ok, err = pcall(runProbe, text)
        if not ok then devPrint("probe failed: " .. tostring(err)) end
    end
    later(200, devLoop)
end
if cfg.dev then
    log("dev: probes on (" .. DEV .. "cmd.lua)")
    later(200, devLoop)
end

log(VERSION .. " loaded (tag picker " .. (cfg.enabled and "on" or "off") .. ", game tags " .. (cfg.gameTags and "on" or "off") ..
    ", card tags " .. (cfg.cardTags and "on" or "off") .. ", " .. cfg.columns .. " columns, match " ..
    (mode.any and "any" or "all") .. ", cards " .. (cfg.animateCards and "animated" or "still") .. ")")
