local _,R=...
local W,T=R.WellMet.WM,R.TFTB
local cfg,map=R.Config,R.Map
local colors={Charcoal={.045,.045,.06},Black={0,0,0},Navy={.03,.08,.16},Gold={1,.79,.35},Silver={.7,.73,.82},White={1,1,1},Teal={.15,.8,.75}}
local presets={
    ["BAFO Signature"]={"Charcoal","Gold",2,90,13,32,5},
    ElvUI={"Black","Silver",1,83,12,28,3},
    ["Blizzard Classic"]={"Charcoal","Gold",4,95,14,36,6},
    Minimal={"Black","Silver",0,0,12,26,3},
    ["Class Color"]={"Black","Class",2,82,13,32,4},
    ["Raid Leader"]={"Black","Teal",1,87,11,24,2},
    Accessibility={"Black","White",3,100,17,44,8}
}
local names={"BAFO Signature","ElvUI","Blizzard Classic","Minimal","Class Color","Raid Leader","Accessibility"}
local targets={"Shared","Personal","HUD","Monitor","Next Buff","Reminders","Self strip","Party strip"}
local function style(key)
    local list=map(cfg(),"displayStyles")
    local name=type(list[key])=="table" and list[key].custom and key or "Shared"
    return map(list,name)
end
local function number(x,d,lo,hi) return math.min(hi,math.max(lo,tonumber(x) or d)) end
function R.DisplayStyle(key)
    local t=style(key)
    local p=presets[t.preset] or presets["BAFO Signature"]
    local border=t.border or p[2]
    local class=RAID_CLASS_COLORS[select(2,UnitClass("player"))]
    local color=border=="Class" and class and {class.r,class.g,class.b} or colors[border] or colors.Gold
    return {bg=colors[t.bg] or colors[p[1]],border=color,edge=number(t.edge,p[3],0,6),alpha=number(t.alpha,p[4],0,100)/100,
        font=number(t.font,p[5],10,20),size=number(t.size,p[6],20,64),gap=number(t.gap,p[7],0,16),scale=number(t.scale,100,65,150)/100,
        horizontal=t.horizontal,crop=number(t.crop,5,0,18)/100,outline=t.outline,shadow=t.shadow~=false,
        face=t.face=="Number" and STANDARD_TEXT_FONT or t.face=="Heading" and GameFontNormal:GetFont() or GameFontHighlight:GetFont(),
        texture=t.texture=="Solid" and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-StatusBar",
        classic=t.preset=="Blizzard Classic",active=t.enabled or key=="Personal"}
end
function R.StyleText(text,s)
    if not text or type(text)=="function" then return end
    text:SetFont(s.face,s.font,s.outline and "OUTLINE" or "")
    text:SetShadowOffset(s.shadow and 1 or 0,s.shadow and -1 or 0)
end
function R.StyleRow(h,s)
    local c=s.crop
    h.icon:SetTexCoord(c,1-c,c,1-c)
    R.StyleText(h.label or h.top,s) R.StyleText(h.time or h.mark,s)
end
local styled=setmetatable({},{__mode="k"})
function R.SkinDisplay(f,key)
    local s=R.DisplayStyle(key)
    if cfg().match10 and R.Theme10 then
        local bg,a=R.Theme10(cfg())
        if bg then s.bg=bg s.border=a if cfg().skin=="Minimal" then s.alpha=.45 s.edge=0 end end
    end
    if not s.active then
        if styled[f] then
            f:SetScale(1)
            if key=="Reminders" or key=="Self strip" or key=="Party strip" then f:SetBackdrop(nil)
            else R.Theme.paint(f,"panel") end
            styled[f]=nil
        end
        return
    end
    styled[f]=true
    f:SetScale(s.scale)
    if f.SetBackdrop then
        local edge=s.classic and "Interface\\DialogFrame\\UI-DialogBox-Border" or "Interface\\Buttons\\WHITE8X8"
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile=edge,edgeSize=s.classic and 14 or math.max(1,s.edge)})
        f:SetBackdropColor(s.bg[1],s.bg[2],s.bg[3],s.alpha)
        f:SetBackdropBorderColor(s.border[1],s.border[2],s.border[3],s.edge==0 and 0 or 1)
    end
    if f.title and type(f.title)~="function" then R.StyleText(f.title,s) end
    return s
end
local budgets={}
function R.Budget(name,ms)
    local p=budgets[name] or {mean=ms,n=0}
    p.n=p.n+1 p.mean=.9*p.mean+.1*ms budgets[name]=p
end
function R.Timings8()
    local rows={}
    for _,name in ipairs({"Personal tracker","Readiness","Spell strips","Roster","Buff history","HUD"}) do
        local v=budgets[name]
        if v then rows[#rows+1]={ms=v.mean,label=("%s    %.3f ms"):format(name,v.mean)} end
    end
    table.sort(rows,function(a,b) return a.ms>b.ms end)
    return rows
end
function R.Delay(name,normal)
    local v=budgets[name]
    local limit=tonumber(cfg().budget) or 2
    return v and v.mean>limit and math.min(10,normal*2) or normal
end
local function diagnostics()
    local checks={}
    local function add(name,ok) checks[#checks+1]=(ok and "|cff85e199OK|r  " or "|cffffbc63Check|r  ")..name end
    add("Database and active profile",T.db and T.db.profile and R.Character())
    add("Personal tracker and aura lookup",R.ReadAura and C_UnitAuras.GetAuraDataBySpellName)
    add("Readiness Center",R.ScanReady)
    add("Analytics and retention",R.InsightReport)
    add("Display workshop",R.DisplayStyle and R.LayoutData)
    add("Social and caster tooltips",T and R.NewBuffWhoDis)
    add("Profile backup and import",R.Snapshot and C_EncodingUtil and C_EncodingUtil.DeserializeCBOR)
    if W then
        add("Buff key",GetBindingKey(R.WellMet.CLICK_ACTION))
        add("Prediction, reminders and floating assistant",R.Queue and R.ShowFloat and W.strip and not R.panelError)
        if not W.caster.selfOnly then
            add("Assignments and raid coordination",R.ManagerApply and R.ListenDuties and W.db.party)
        end
    end
    if cfg().personal then
        local count=0
        for _,v in pairs(R.ReminderBook()) do if type(v)=="table" and v.enabled then count=count+1 end end
        add("At least one selected personal buff",count>0)
    end
    return table.concat(checks,"\n")
end
R.ModuleCheck=diagnostics
local function changed()
    R.RefreshTracker() R.RefreshHUD()
end
R.ExtraKeywords.workshop="theme font texture size accessibility presets preview shared designer"
R.SuitePage("workshop","Display workshop",2.34,842,function(f,text,b,cycle)
    local selected={target="Shared"}
    local function get() return map(map(cfg(),"displayStyles"),selected.target) end
    local function apply() local t=get() t.enabled=true t.custom=true changed() end
    cycle(18,58,277,"Display",function() return selected end,"target",targets,"Shared")
    cycle(307,58,277,"Preset",get,"preset",names,"BAFO Signature",function()
        local t=get() local p=t.preset wipe(t) t.preset=p
        local defaults=presets[p]
        t.bg,t.border,t.edge,t.alpha,t.font,t.size,t.gap=unpack(defaults)
        apply()
    end)
    local function opt(i,label,k,values,d)
        cycle(18+i%2*289,102+math.floor(i/2)*39,277,label,get,k,values,d,apply)
    end
    local toggles={false,true}
    opt(0,"Background","bg",{"Charcoal","Black","Navy"},"Charcoal")
    opt(1,"Opacity %","alpha",{0,25,50,70,85,90,100},90)
    opt(2,"Border","border",{"Gold","Class","Silver","White","Teal","Black"},"Gold")
    opt(3,"Thickness","edge",{0,1,2,3,4,5,6},2)
    opt(4,"Font","face",{"Regular","Heading","Number"},"Regular")
    opt(5,"Font size","font",{10,11,12,13,14,15,16,17,18},13)
    opt(6,"Outline","outline",toggles,false)
    opt(7,"Shadow","shadow",toggles,true)
    opt(8,"Icon size","size",{24,28,32,36,40,44,48,56},32)
    opt(9,"Crop (%)","crop",{0,3,5,8,10,15},5)
    opt(10,"Spacing","gap",{0,2,3,4,5,6,8,10,12},5)
    opt(11,"Horizontal","horizontal",toggles,false)
    opt(12,"Scale (%)","scale",{70,80,90,100,110,120,130,140},100)
    opt(13,"Bar texture","texture",{"Classic","Solid"},"Classic")
    local preview=CreateFrame("Frame",nil,f,"BackdropTemplate")
    R.Theme.paint(preview,"panel")
    preview:SetPoint("TOPLEFT",20,-414) preview:SetSize(360,107)
    preview.title=preview:CreateFontString(nil,"OVERLAY","GameFontNormal") preview.title:SetPoint("TOPLEFT",10,-10)
    preview.title:SetText("BAFO     4 / 5 covered")
    local art=preview:CreateTexture(nil,"ARTWORK") art:SetPoint("TOPLEFT",10,-38) art:SetTexture(135987)
    local bar=CreateFrame("StatusBar",nil,preview) bar:SetSize(238,9) bar:SetPoint("TOPLEFT",86,-74)
    bar:SetMinMaxValues(0,1) bar:SetValue(.8) bar:SetStatusBarColor(.32,.8,.58)
    local label=preview:CreateFontString(nil,"OVERLAY","GameFontHighlight") label:SetPoint("TOPLEFT",86,-42) label:SetText("Fortitude   18:42")
    text(18,580,564,function()
        local s=R.DisplayStyle(selected.target)
        R.SkinDisplay(preview,selected.target)
        art:SetSize(s.size,s.size) R.StyleRow({icon=art,label=label},s) bar:SetStatusBarTexture(s.texture)
        return "Live sample    ·    "..selected.target.."    ·    "..s.font.." pt    ·    "..s.size.." px icons"
    end)
    b(18,625,275,"Use shared / reset",function() wipe(get()) changed() end)
    b(306,625,276,"Move and align",R.Position)
    cycle(18,770,275,"Class-colored names",cfg,"classNames",{false,true},true,changed)
    text(18,684,563,"Shared changes apply unless a display has its own style. Options follow the display type. Use Monitor layout for raid columns and Reminder designer for spell order. Personal buffs and icon strips support horizontal layouts.")
end)
R.ExtraKeywords.modules="modules diagnostics specialization profile performance budgets lightweight"
R.SuitePage("modules","Modules & checks",7.44,930,function(f,text,b,cycle)
    local result=""
    local opts={{"Personal tracker","personal"},{"Analytics","analytics"},{"Ready checks","autoReady"},{"Lightweight","lightweight"}}
    if W then
        table.insert(opts,{"Next Buff","nextBuff"}) table.insert(opts,{"Floating assistant","floating"})
        if not W.caster.selfOnly then table.insert(opts,{"Monitor","monitor"}) table.insert(opts,{"Duty sharing","raidShare"}) end
    end
    for i,v in ipairs(opts) do
        cycle(18+(i-1)%2*288,56+math.floor((i-1)/2)*39,278,v[1],cfg,v[2],{false,true},false,function()
            R.Listen() R.SessionChanged() changed()
        end)
    end
    cycle(18,220,277,"Budget (ms)",cfg,"budget",{1,2,3,5,8,10},2)
    b(307,220,275,"Run diagnostics",function() result=diagnostics() end)
    text(18,272,565,function() return result end)
    text(18,469,565,function() return R.AuraStats() end,"GameFontNormal")
    text(18,503,565,function()
        local list={}
        for k,v in pairs(budgets) do list[#list+1]=("%s  %.2f ms"):format(k,v.mean) end
        table.sort(list)
        return table.concat(list,"     ")
    end)
    text(18,570,565,"The soft budget slows periodic scans of busy modules. Keypress checks stay immediate. Set a profile for each specialization below. Enable auto profiles under Situations and turn off manual override to use these routes.")
    for i=1,2 do
        b(18+(i-1)*288,668,278,function()
            return "Spec "..i.."   "..(map(R.Character(),"specRoutes")[i] or "Situation rules")
        end,function()
            local choices=T.db:GetProfiles() table.sort(choices)
            local routes=map(R.Character(),"specRoutes")
            local nextName=choices[1]
            for j,name in ipairs(choices) do if routes[i]==name then nextName=choices[j+1] break end end
            routes[i]=nextName
        end)
    end
    b(18,787,278,"Practice mode",function() R.OpenOptionsWindow("practice") end)
    b(307,787,278,"Buff analytics",function() R.OpenOptionsWindow("insights") end)
    b(18,723,278,"Situations",function() R.OpenOptionsWindow("situations") end)
    b(307,723,278,"Health & safe mode",function() R.OpenOptionsWindow("health") end)
end)

