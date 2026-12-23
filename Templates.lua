local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local built={
    {"Solo","Self only. Keep your personal spell choices.",false,false,0,false},
    {"Dungeon","Self and party. Prefer assigned tanks and healers.",true,false,10,true},
    {"Raid","Self and raid. Prioritize roles and protect existing coverage.",true,false,15,true},
    {"PvP","Self and group. Keeps your PvP safety setting unchanged.",true,false,5,false},
    {"Leveling","Self and party. Reserve mana and skip early refreshes.",true,false,35,false},
    {"Social","Self, group and nearby friendly players. Reserve 20% mana.",true,true,20,false},
}
local function library()
    local c=R.Config()
    if type(c.templates)~="table" then c.templates={} end
    local id=W.classToken
    if type(c.templates[id])~="table" then c.templates[id]={} end
    return c.templates[id]
end
local function names()
    local all={}
    for k,v in pairs(library()) do if type(k)=="string" and type(v)=="table" then all[#all+1]=k end end
    table.sort(all)
    for i=#built,1,-1 do table.insert(all,1,built[i][1]) end
    return all
end
local function snapshot()
    return R.FilterTemplate({helper=W.db,spec=N.SelfSetup(W.db),options=R.Config()})
end
local function find(name)
    for _,v in ipairs(built) do if v[1]==name then return v end end
end
local function resolve(name)
    local v=find(name)
    if not v then return R.FilterTemplate(assert(library()[name])) end
    local data=snapshot()
    local h,p=data.helper,data.options
    h.self.enabled=true
    h.party.enabled=v[3] and not W.caster.selfOnly
    h.others.enabled=v[4] and not W.caster.selfOnly
    p.minMana=v[5]
    p.roles=v[6]
    p.protect=true
    h.refresh.enabled=name~="Leveling"
    p.priority=name=="PvP" and "PSFO" or "Default"
    return data
end
local options={"minMana","roles","protect","priority","reagents","groupSpell"}
local function apply(name)
    local d=resolve(name)
    local h=d.helper
    W.db.self.enabled=h.self.enabled
    for _,k in ipairs({"party","others","refresh"}) do R.CopyInto(W.db[k],h[k]) end
    R.CopyInto(N.SelfSetup(W.db),d.spec)
    for _,k in ipairs(options) do R.Config()[k]=d.options[k] end
    if W.refreshOptions then W.refreshOptions() end
    if W.refreshSelfOptions then W.refreshSelfOptions() end
    R.RefreshHUD()
end
local function store(name,data)
    assert(type(name)=="string" and name:match("%S") and #name<=40 and not name:find("[|%c]"))
    assert(not find(name) and not library()[name] and #names()<36)
    library()[name]=R.FilterTemplate(data)
end
local function encode(name)
    local data=resolve(name)
    local h=data.helper
    h.requests=nil h.minimap=nil h.strip=nil h.emotes=nil
    local p={}
    for _,k in ipairs(options) do p[k]=data.options[k] end
    data.options=p
    return "BAFOT3-"..W.classToken.."-"..C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR(data))
end
local function decode(code,name)
    local class,body=code:match("^BAFOT3%-(%u+)%-(.+)$")
    assert(class==W.classToken and #body<50000)
    store(name,C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(body)))
end
R.Template={apply=apply,save=function(name) store(name,snapshot()) end,encode=encode,decode=decode}
R.ExtraKeywords.templates="buff assignment preset dungeon leveling duplicate import export"
R.SuitePage("templates","Buff templates",8,615,function(f,text,b)
    local choice="Solo"
    local message=""
    local function field(y,limit)
        local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
        e:SetSize(540,28) e:SetPoint("TOPLEFT",28,-y) e:SetAutoFocus(false) e:SetMaxLetters(limit)
        e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        return e
    end
    local name,code=field(315,40),field(461,50020)
    local function action(fn)
        if InCombatLockdown() then return end
        local ok,status=pcall(fn)
        message=ok and status or "Check the code, class or name. Use a new name for each copy."
    end
    for i,v in ipairs(built) do
        b(18+(i-1)%3*192,58+math.floor((i-1)/3)*38,184,v[1],function()
            choice=v[1] apply(choice) message="Applied "..choice..". Use Undo to revert."
        end)
    end
    text(18,144,560,"Built-ins apply immediately. They keep your spell choices. Custom copies include assignments for this class and the active spec.")
    b(18,205,276,function() return "Browse   ·   "..choice end,function()
        local all=names()
        for i,k in ipairs(all) do if k==choice then choice=all[i%#all+1] message="" return end end
        choice="Solo"
    end)
    b(307,205,268,"Apply selected",function() action(function() apply(choice) return "Applied "..choice end) end)
    text(18,251,560,function() local v=find(choice) return v and v[2] or "Custom template for "..W.classToken end)
    text(18,286,560,"New name","GameFontNormal")
    for i,op in ipairs({"Save current","Duplicate","Rename"}) do
        b(18+(i-1)*192,360,184,op,function()
            action(function()
                local key=name:GetText()
                if op=="Rename" then assert(not find(choice)) end
                store(key,op=="Save current" and snapshot() or resolve(choice))
                if op=="Rename" then library()[choice]=nil end
                choice=key
                return "Saved "..key
            end)
        end)
    end
    text(18,425,565,"Template code   ·   Use Ctrl+C or Ctrl+V","GameFontNormal")
    b(18,505,184,"Export selected",function() action(function()
        code:SetText(encode(choice)) code:SetFocus() code:HighlightText() return "Copy the selected code."
    end) end)
    b(210,505,184,"Import as new",function() action(function()
        decode(code:GetText(),name:GetText()) choice=name:GetText() return "Imported without applying."
    end) end)
    b(402,505,184,"Undo",function() message=R.Undo() end)
    text(18,560,565,function() return message end,"GameFontNormal")
end,function() return W~=nil end)
