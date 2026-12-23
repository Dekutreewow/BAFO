local _,R=...
local T,N=R.TFTB,R.WellMet
-- Portable settings never include macros, message text, personal lists or player IDs.
local fields={
    bafo={hudPos={x=0,y=0},hudSolo="",hudParty="",hudRaid="",hudSize="",hudClass=true,hudAlpha=90,hudScale=100,hudHover=true,hudCollapse=true,hudExpand=true,hudLocked=true,floating=true,overviewPanel="",queue=true,hideDone=true,rebuff=true,economy=true,backoff=true,filter="",autoGrid=true,boardScale=100,boardAlpha=100,blessingFirst="choices",minMana=0,roles=true,protect=true,reagents=true,groupSpell=true,priority="",
        wrap=true,columns=3,iconFont=11,countdown="",snap=true,sweeps=true,lockPanels=true,iconColor="choices",iconOrder="ranks",
        separate=true,expireTone=true,matrix=true,compactRaid=true,monitorFont=13,skin="",accent="",
        noBorder=true,miniSize=100,background=100,needColor="",refreshColor="",okColor="",shape="",
        selfBar={x=0,y=0},groupBar={x=0,y=0},monitor=true,collapsed=true,nextBuff=true,attention=true,through=true,fade=true,
        sort="",tone="",details=true,icons=true,once=true,strict=true,combine=true,
        friends=true,guild=true,group=true,strangers=true,metrics=true,history=true,rotate=true,stats=true,
        prefix="",monitorPos={x=0,y=0},nextPos={x=0,y=0}},
    bafoAppearance={scale=100,black=false,font=14,w=980,h=720,x=0,y=0},
    watchedBuffs="flags",
}
for _,k in ipairs({"strangers","teammates","services","peerPressure"}) do
    fields[k]=R.CopyInto({},T.DATABASE_DEFAULTS.profile[k])
    if fields[k].watched then fields[k].watched="flags" end
end
local setup={enabled=true,choice="choices",stack="stack",radius=0,oathFocus=true}
for i=1,6 do setup[i==1 and "assign" or "assign"..i]="choices" end
fields.bafoHelper={schema=2,skipPvP=true,allowMounted=true,party=setup,self=setup,others=setup,
    minimap={hide=true,angle=0},refresh={enabled=true,percent=20},buffBack={enabled=true},
    requests={enabled=true},emotes={enabled=true,party=true,others=true,selected="flags"},
    strip={enabled=true,point="",x=0,y=0,locked=true,compact=true,onlyWhenMissing=true,
        opacity=100,vertical=true,size=40,gap=6,effect="",expanded=true}}
fields.specs={[1]=setup,[2]=setup}
local function selectFields(src,shape)
    assert(type(src)=="table")
    local out={}
    for k,v in pairs(src) do
        local spec
        if type(shape)=="table" then spec=shape[k]
        else
            assert(type(k)=="number" or type(k)=="string" and #k<=80 and k:match("^[%w_]+$"))
            if shape=="stack" then spec="flags" elseif shape=="ranks" then spec=0 elseif shape=="choices" then spec="" else spec=true end
        end
        if spec~=nil then
            if type(spec)=="table" or spec=="flags" or spec=="ranks" or spec=="choices" or spec=="stack" then
                out[k]=selectFields(v,spec)
            else
                assert(type(v)==type(spec))
                if type(v)=="number" then assert(math.abs(v)<=100000) end
                if type(v)=="string" then assert(#v<=80 and not v:find("[|%c]")) end
                out[k]=v
            end
        end
    end
    return out
end
local themeFields={custom=true,enabled=true,preset="",bg="",border="",alpha=90,edge=2,font=13,size=32,gap=5,scale=100,horizontal=false,crop=5,outline=true,shadow=true,face="",texture=""}
local styles={}
for _,k in ipairs({"Shared","Personal","HUD","Monitor","Next Buff","Reminders","Self strip","Party strip"}) do styles[k]=themeFields end
fields.bafo.displayStyles=styles
local layout={receivedPos={x=0,y=0},appliedPos={x=0,y=0},foodPos={x=0,y=0},splitSource=true,splitFood=true,mainHandPos={x=0,y=0},offHandPos={x=0,y=0},separateHands=false,weaponPos={x=0,y=0},personalLayout='',weaponLayout='',personalFlow='',weaponFlow='',personalAlpha=100,pauseAlpha=0,personalThrough=false,expandIcons=false,splitWeapons=false,displayStyles=styles,personalPos={x=0,y=0},personalGlow=true,personalSweep=true,classNames=true}
for k in ("hudPos hudSolo hudParty hudRaid hudSize hudClass hudAlpha hudScale hudHover hudCollapse hudExpand hudLocked floating boardScale boardAlpha wrap columns iconFont countdown snap sweeps lockPanels iconColor iconOrder separate matrix compactRaid monitorFont skin accent noBorder background needColor refreshColor okColor shape selfBar groupBar monitorPos nextPos fade"):gmatch("%S+") do
    layout[k]=fields.bafo[k]
end
function R.LayoutData(src,apply)
    local data=selectFields(src,layout)
    R.ValidateStyle(data)
    if R.ValidatePersonal then R.ValidatePersonal(data) end
    if not next(data) and not apply then data.hudSize="Medium" end
    assert(next(data))
    if apply then
        local c=R.Config()
        for k in pairs(layout) do c[k]=data[k] end
        R.AppearanceChanged() R.RefreshHUD()
    end
    return data
end
function R.FilterTemplate(t)
    local data=selectFields(t,{helper=fields.bafoHelper,spec=setup,options=fields.bafo})
    assert(data.helper and data.helper.schema==2 and data.options and data.spec)
    local h=data.helper
    assert(data.spec.choice and data.spec.assign and data.spec.stack)
    assert(h.self and type(h.self.enabled)=="boolean" and h.refresh and type(h.refresh.enabled)=="boolean")
    assert(type(h.refresh.percent)=="number" and h.refresh.percent>=0 and h.refresh.percent<=100)
    for _,k in ipairs({"party","others"}) do
        local part=h[k]
        assert(part and type(part.enabled)=="boolean" and part.stack and part.assign and type(part.radius)=="number")
        for i=2,6 do part["assign"..i]=part["assign"..i] or {} end
    end
    local caster=N.WM.caster
    for _,cat in ipairs(caster.selfCategories) do
        local choice=data.spec.choice[cat.key]
        if choice and choice~="NONE" then
            local valid=choice=="AUTO" and cat.auto
            for _,k in ipairs(cat.choices) do if k==choice then valid=true end end
            assert(valid)
        end
    end
    for _,part in ipairs({h.party,h.others}) do
        assert(part.radius==0 or part.radius==10 or part.radius==28)
    end
    R.Sanitize(h)
    R.ValidateStyle(data.options)
    return data
end
function R.Export()
    local p=T.db.profile
    local src={}
    for k in pairs(fields) do src[k]=p[k] end
    if N.WM then src.bafoHelper=N.WM.db src.specs=N.WM.selfSpecs end
    src.bafo=R.Config()
    local code=C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR(selectFields(src,fields)))
    assert(#code<60000)
    return "BAFO17-"..code
end
function R.Import(code)
    assert(not InCombatLockdown() and #code<60008 and code:sub(1,7)=="BAFO17-")
    local p=selectFields(C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(code:sub(8))),fields)
    assert(p.bafo and (not p.bafoHelper or p.bafoHelper.schema==2))
    if p.bafoHelper then
        local h=p.bafoHelper
        for _,key in ipairs({"party","others"}) do
            local radius=h[key] and h[key].radius
            assert(not radius or radius==0 or radius==10 or radius==28)
        end
        local pct=h.refresh and h.refresh.percent
        assert(not pct or pct>=0 and pct<=100)
    end
    for _,spec in pairs(p.specs or {}) do
        assert(spec.choice and spec.assign and spec.stack)
        for key,v in pairs(spec.choice) do assert(v~="AUTO" or key=="ARMOR") end
    end
    R.Sanitize(p.bafoHelper)
    if R.ValidateStyle then R.ValidateStyle(p.bafo) end
    if R.ValidatePersonal then R.ValidatePersonal(p.bafo) end
    if p.specs and p.bafoHelper and N.WM then
        local id=UnitGUID("player")
        assert(not issecretvalue(id) and id)
        p.bafoHelper.selfSpecs={[id]=p.specs}
    end
    p.specs=nil
    local key="BAFO import"
    local i=1
    while T.db.profiles[key] do i=i+1 key="BAFO import "..i end
    T.db.profiles[key]=p
    return key
end
