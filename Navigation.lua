local _,R=...
local groups={
    {"My buffs",135987,"loadouts poisons batch library weapons helper manager grid templates blessings tracker"},
    {"Preparation",134062,"shopping pull supplies raidplan coordination center readiness duties optimize practice"},
    {"Reminders",135932,"rules alerts effects why strategy priority assistant reminders notices"},
    {"More",134939,"guide11 summary social etiquette tools people emotes history caster preferences modules insights personal classic guide stats tools24 health reset setup news performance help7 archive compare situations sharing sections"},
    [6]={"Appearance",134400,"themes hudstyle panels dash workshop floating designer displays monitor nextpanel visual appearance"}
}
local icons={home=134414,self=135987,party=135932,others=134327,weapons=135274,supplies=134062,library=133739,effects=136116,alerts=132485,tracker=134376}
local lookup={}
for i,g in pairs(groups) do
    for key in g[3]:gmatch("%S+") do lookup[key]=i end
end
local fixed={home=true,self=true,party=true,others=true}
local function group(p)
    if fixed[p.id] then return 0 end
    local reg=R.TFTB.OPTIONS_REGISTRY or {}
    if p.id==reg.Profiles then return 4 end
    if p.id==reg.Diagnostics then return 4 end
    return lookup[p.id] or 4
end
local function settings()
    local c=R.Config()
    if type(c.starred)~="table" then c.starred={} end
    if type(c.fold)~="table" then c.fold={false,true,true,true,false,true} end
    if not c.nav8 then c.fold[6]=true c.nav8=true end
    return c
end
local function style(b,w,h)
    b:SetSize(w,h)
    R.StyleButton(b)
    local t=b:GetFontString()
    t:SetWidth(w-10)
    t:SetWordWrap(false)
end
function R.Navigation(nav,scroll,list,query,active,choose,rebuild,reveal)
    local c=settings()
    local rows={[0]={},{},{},{},{},{},{}}
    local function place(b)
        b:SetHeight(c.compactNav and 23 or 27)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",0,-nav.cursor)
        b:Show()
        nav.cursor=nav.cursor+b:GetHeight()+3
    end
    nav.searching=query~=""
    nav.cursor=1
    nav.headings=nav.headings or {}
    for _,b in pairs(nav.headings) do b:Hide() end
    for _,page in ipairs(list) do
        local item=page
        local slot=group(item)
        if slot~=0 and c.starred[item.id] then slot=5 end
        if not item.button then
            local b=CreateFrame("Button",nil,nav,"UIPanelButtonTemplate")
            style(b,184,29)
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:SetScript("OnClick",function(_,which)
                if which=="RightButton" and not fixed[item.id] then
                    local s=settings().starred
                    s[item.id]=not s[item.id] or nil
                    rebuild(item)
                else choose(item) end
            end)
            b:HookScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(item.label)
                if not fixed[item.id] then GameTooltip:AddLine(settings().starred[item.id] and "Right-click to unpin" or "Right-click to pin") end
                GameTooltip:Show()
            end)
            b:HookScript("OnLeave",function() GameTooltip:Hide() end)
            item.button=b
        end
        item.button:Hide()
        if (item==reveal or query~="" or not R.ShowPage or R.ShowPage(item.id)) and (not item.visible or item.visible()) and (query=="" or R.SearchMatch(item.id,item.label,query)) then
            table.insert(rows[slot],item)
            if item==reveal and slot>0 then c.fold[slot]=false end
        end
    end
    local first,y
    for _,index in ipairs({0,5,1,2,3,6,4}) do
        local i=index
        local g=groups[i] or {"Favorites",135981}
        local closed=query=="" and c.fold[i] and i~=0
        if i~=0 and #rows[i]>0 then
            local b=nav.headings[i]
            if not b then
                b=CreateFrame("Button",nil,nav,"UIPanelButtonTemplate")
                style(b,184,31)
                b:SetScript("OnClick",function()
                    if nav.searching then return end
                    local state=settings().fold
                    state[i]=not state[i]
                    rebuild()
                end)
                nav.headings[i]=b
            end
            nav.cursor=nav.cursor+5
            b:SetText(("|T%d:17:17|t  |cffffd16a%s|r  %s"):format(g[2],g[1],closed and "+" or "-"))
            place(b)
        end
        if not closed then
            for _,p in ipairs(rows[i]) do
                local b=p.button
                if p==reveal then y=nav.cursor end
                first=first or p
                local icon=icons[p.id] or g[2]
                b:SetText((i==5 and "|cffffd16a*|r " or icon and ("|T"..icon..":14:14|t ") or "")..p.label)
                R.Theme.select(b,p==active)
                place(b)
            end
        end
    end
    nav:SetHeight(math.max(1,nav.cursor+3))
    if y then
        local top=scroll:GetVerticalScroll()
        if y<top or y+32>top+scroll:GetHeight() then scroll:SetVerticalScroll(math.max(0,y-34)) end
    end
    nav.first=first
end
