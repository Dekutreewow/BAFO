local _, root = ...
local titleText = "Buff Around and Find Out"
local media = "Interface\\AddOns\\BAFO\\Media\\"
local pages, pageList = {}, {}
-- Keep navigation independent of the page type and scroll container.
local pinned = {home=-10,self=-9,party=-8,others=-7,helper=-6,priority=-5,
    tools=-4,emotes=-3,blessings=-2,reminders=-1,displays=0}
local window, body, navigation, activePage, pan
local navScroll
local query = ""
local trail,index,travel={},0,false
local function selectPage(page)
    if InCombatLockdown() then return end
    if not travel and trail[index]~=page.id then
        for i=#trail,index+1,-1 do trail[i]=nil end
        trail[#trail+1]=page.id
        if #trail>40 then table.remove(trail,1) end
        index=#trail
    end
    if root.Config then root.Config().lastPage=page.id end
    if activePage then
        activePage.frame:Hide()
        activePage.button:UnlockHighlight()
        root.Theme.select(activePage.button,false)
    end
    if not page.frame then
        local frame
        if page.suite or page==pages.appearance then
            frame=CreateFrame("ScrollFrame",nil,body)
            frame:EnableMouseWheel(true)
            local rail=CreateFrame("Slider",nil,frame)
            rail:SetOrientation("VERTICAL")
            rail:SetPoint("TOPRIGHT",-2,-5)
            rail:SetPoint("BOTTOMRIGHT",-2,5)
            rail:SetWidth(12)
            rail:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
            rail:GetThumbTexture():SetSize(17,30)
            root.Theme.fill(rail,"field")
            rail:Hide()
            rail:SetScript("OnValueChanged",function(_,v)
                if math.abs(frame:GetVerticalScroll()-v)>.1 then frame:SetVerticalScroll(v) end
            end)
            frame:SetScript("OnVerticalScroll",function(_,v) rail:SetValue(v) end)
            frame:SetScript("OnScrollRangeChanged",function(_,_,maximum)
                rail:SetMinMaxValues(0,math.max(1,maximum))
                rail:SetShown(maximum>1)
                if frame:GetVerticalScroll()>maximum then frame:SetVerticalScroll(maximum) end
                rail:SetValue(frame:GetVerticalScroll())
            end)
            frame:SetScript("OnMouseWheel",function(self,d)
                self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-d*36)))
            end)
            local child=page.build(frame)
            page.content=child
            child:SetSize(610,child.height or 260)
            frame:SetScrollChild(child)
            frame:HookScript("OnShow",function() if child.refresh then child.refresh() end end)
        else
            frame=page.build(body)
        end
        frame:Hide()
        frame:SetParent(body)
        frame:ClearAllPoints()
        frame:SetAllPoints(body)
        page.frame = frame
    end
    activePage = page
    pan:SetValue(0)
    root.Theme.select(page.button,true)
    page.button:LockHighlight()
    page.frame:Show()
    if page.content and query~="" then
        local y=0
        for _,v in ipairs(page.content.bafoFields or {}) do if v.key:find(query,1,true) then y=v.y break end end
        page.frame:SetVerticalScroll(math.max(0,math.min(y-36,page.frame:GetVerticalScrollRange())))
    end
end

local function refreshNavigation(reveal)
    root.Navigation(navigation,navScroll,pageList,query,activePage,selectPage,refreshNavigation,reveal)
    if activePage and activePage.visible and not activePage.visible() then selectPage(pages.home) end
end

function root.RefreshOptionsNavigation()
    if window and window:IsShown() then refreshNavigation() end
end

function root.AddOptionsPage(id, label, order, build, visible, dark)
    local page = {id=id, suite=order<10 and id~="appearance", label = label, order = order, build = build, visible = visible, dark = dark}
    pages[id] = page
    pageList[#pageList + 1] = page
    table.sort(pageList, function(a, b) return (pinned[a.id] or a.order) < (pinned[b.id] or b.order) end)
    root.RefreshOptionsNavigation()
    return id
end

local function addText(frame, template, text, x, y)
    local label = frame:CreateFontString(nil, "ARTWORK", template)
    label:SetPoint("TOPLEFT", x, y)
    root.StyleOptionsText(label, template == "GameFontNormalHuge")
    label:SetShadowOffset(0, 0)
    label:SetText(text)
    return label
end

local T=root.Theme
local viewport, navPanel, content, footer, scaleBox, fontBox, black, profileButton
local function number(value, fallback)
    local n=tonumber(value)
    if not n or n~=n or math.abs(n)==math.huge then return fallback end
    return n
end
local function prefs()
    local db=root.TFTB.db
    if db and db.profile then
        if type(db.profile.bafoAppearance)~="table" then
            db.profile.bafoAppearance={scale=BAFOOptionsScale or 100, black=BAFOBlackSkin==true}
        end
        return db.profile.bafoAppearance
    end
    return root.localAppearance
end
root.localAppearance={}
local function clamp(n,lo,hi)
    return math.max(lo,math.min(hi,math.floor(n+.5)))
end
local function button(parent,text,width,callback)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width,28)
    b:SetText(text)
    root.StyleButton(b)
    b:SetScript("OnClick",callback)
    return b
end
local function tip(b,text)
    b:HookScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(text,1,.88,.60)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave",function() GameTooltip:Hide() end)
end
local _,baseSize=GameFontHighlight:GetFont()
function root.ContentFontSize()
    return clamp(number(prefs().font,14),10,30)
end
function root.FitContent(w,h,zoom)
    -- The widest fixed helper canvas is 580 plus its 28-unit scrollbar.
    -- Fit small overshoots at normal text sizes without forcing horizontal scrolling.
    if w>0 and w/610>=zoom*.85 then zoom=math.min(zoom,w/610) end
    local width=math.max(610,w/zoom)
    local range=math.max(0,width*zoom-w)
    return zoom,width,range,(h-(range>1 and 20 or 0))/zoom
end
local function layout()
    local zoom,width,range,height=root.FitContent(viewport:GetWidth(),math.max(40,viewport:GetHeight()),root.ContentFontSize()/baseSize)
    pan:SetShown(range>1)
    pan:SetMinMaxValues(0,math.max(1,range))
    if range<=1 then pan:SetValue(0) end
    body:SetScale(zoom)
    body:SetSize(width,height)
    body:SetPoint("TOPLEFT",viewport,"TOPLEFT",-pan:GetValue()/zoom,0)
end
local function apply()
    if not window then return end
    local p=prefs()
    if root.Recolor then root.Recolor() end
    local w,h=clamp(number(p.w,1020),940,2400),clamp(number(p.h,720),660,1600)
    local percent=clamp(number(p.scale,100),75,200)
    p.black=p.black==true
    local scale=math.min(p.fitScreen and 2 or percent/100,(UIParent:GetWidth()-20)/w,(UIParent:GetHeight()-20)/h)
    window:SetScale(math.max(.1,scale))
    window:SetSize(w,h)
    window:ClearAllPoints()
    window:SetPoint("CENTER",UIParent,"CENTER",number(p.x,0),number(p.y,0))
    T.paint(window,p.black and "black" or "window")
    T.paint(content,p.black and "black" or "panel")
    T.paint(navPanel,p.black and "black" or "panel")
    scaleBox:SetText(p.fitScreen and math.floor(scale*100+.5) or percent)
    fontBox:SetText(root.ContentFontSize())
    if black then
        black:SetText(p.black and "Black skin: On" or "Black skin: Off")
        T.select(black,p.black)
    end
    local actual=math.floor(math.max(.1,scale)*100+.5)
    footer:SetText("BAFO "..root.version.."   "..actual.."%")
    if root.fitButton then root.fitButton:SetText(p.fitScreen and "Fit on" or "Fit") end
    profileButton:SetEnabled(root.TFTB.db~=nil)
    layout()
end
function root.AppearanceChanged()
    if window then apply() end
end
local function save()
    window:StopMovingOrSizing()
    local p=prefs()
    p.w,p.h=window:GetSize()
    local x,y=window:GetCenter()
    local cx,cy=UIParent:GetCenter()
    p.x,p.y=x-cx/window:GetScale(),y-cy/window:GetScale()
    apply()
end
local function reset()
    local p=prefs()
    p.x,p.y=nil,nil
    apply()
end
local function numeric(parent,key,lo,hi,x)
    local e=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    T.paint(e,"field")
    e:SetFontObject(GameFontHighlight)
    e:SetSize(58,28)
    e:SetPoint("LEFT",x,0)
    e:SetJustifyH("CENTER")
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(3)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusLost",function() apply() end)
    e:SetScript("OnEnterPressed",function(self)
        local v=tonumber(self:GetText())
            if v then prefs()[key]=clamp(v,lo,hi) if key=="scale" then prefs().fitScreen=nil end end
        self:ClearFocus()
    end)
    tip(e,lo.." – "..hi.."   •   Enter to apply")
    return e
end
root.AddOptionsPage("appearance","Appearance",1,function(parent)
    local frame=CreateFrame("Frame",nil,parent)
    addText(frame,"GameFontNormalHuge","Appearance",18,-16)
    addText(frame,"GameFontHighlight","Changes are saved with your active profile.",18,-48)
    black=button(frame,"Black skin",150,function()
        local p=prefs()
        p.black=not p.black
        apply()
    end)
    apply()
    black:SetPoint("TOPLEFT",18,-86)
    addText(frame,"GameFontHighlight","Use a darker background for both panels.",180,-93)
    local restore=button(frame,"Restore Default Appearance",230,function()
        local p=prefs()
        p.fitScreen=nil
        p.w,p.h,p.font,p.scale,p.black=nil,nil,14,100,false
        reset()
    end)
    restore:SetPoint("TOPLEFT",18,-139)
    T.fill(restore,"warning")
    addText(frame,"GameFontHighlight","Set window scale and content font size in the footer.",18,-196)
    addText(frame,"GameFontHighlight","Press Enter to apply. Drag the bottom corner to resize.",18,-221)
    local compact
    compact=button(frame,"Compact navigation",208,function()
        local c=root.Config()
        c.compactNav=not c.compactNav
        root.RefreshOptionsNavigation()
        root.Theme.select(compact,c.compactNav)
    end)
    compact:SetPoint("TOPLEFT",18,-270)
    frame:HookScript("OnShow",function() root.Theme.select(compact,root.Config().compactNav) end)
    addText(frame,"GameFontHighlight","Right-click a page in the sidebar to pin it to Favorites.",18,-320)
    return frame
end)
local function createWindow()
    window=CreateFrame("Frame","BAFOOptionsWindow",UIParent,"BackdropTemplate")
    window:Hide()
    window:SetSize(1020,720)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:SetResizable(true)
    window:SetResizeBounds(940,660,2400,1600)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",function(self) self:StartMoving() end)
    window:SetScript("OnDragStop",save)
    window:SetScript("OnHide",function(self) self:StopMovingOrSizing() if root.Track then root.Track() end end)
    local pending=0
    window:SetScript("OnShow",function() if root.Track then root.Track(true) end end)
    window:SetScript("OnUpdate",function(_,dt)
        pending=pending+dt
        if pending>(root.Config().lightweight and 1 or .35) then pending=0 if root.Track then root.Track() end end
    end)
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:RegisterEvent("UI_SCALE_CHANGED")
    window:SetScript("OnEvent",apply)
    tinsert(UISpecialFrames,window:GetName())
    profileButton=button(window,"Profiles",110,function()
        root.OpenOptionsWindow("compare")
    end)
    profileButton:SetPoint("TOPLEFT",18,-13)
    local settings=button(window,"Settings",104,function() root.OpenOptionsWindow("preferences") end)
    settings:SetPoint("TOPRIGHT",-56,-13)
    local close=CreateFrame("Button",nil,window,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",-10,-12)
    close:SetScript("OnClick",function() window:Hide() end)
    tip(close,"Close BAFO")
    local title=window:CreateFontString(nil,"OVERLAY","GameFontNormalHuge")
    local face,size,flags=title:GetFont()
    local titleSize=math.min(23,size*1.35)
    title:SetFont(face,titleSize,flags)
    -- Keep the icon independent of inline font scaling. Center the pair above the divider.
    local iconSize,gap=39,10
    title:SetPoint("CENTER",window,"TOP",(iconSize+gap)/2,-27)
    title:SetText(titleText)
    if title:GetStringWidth()>495 then
        title:SetFont(face,math.floor(titleSize*495/title:GetStringWidth()),flags)
    end
    local icon=window:CreateTexture(nil,"OVERLAY")
    icon:SetTexture(media.."BAFO-Icon")
    icon:SetSize(iconSize,iconSize)
    icon:SetPoint("RIGHT",title,"LEFT",-gap,0)
    root.StyleOptionsText(title)
    for _,offset in ipairs({-54,42}) do
        local line=window:CreateTexture(nil,"ARTWORK")
        line:SetColorTexture(.62,.46,.23,.8)
        line:SetHeight(1)
        local point=offset<0 and "TOP" or "BOTTOM"
        line:SetPoint(point.."LEFT",14,offset)
        line:SetPoint(point.."RIGHT",-14,offset)
    end
    navPanel=CreateFrame("Frame",nil,window,"BackdropTemplate")
    navPanel:SetPoint("TOPLEFT",14,-62)
    navPanel:SetPoint("BOTTOMLEFT",14,50)
    navPanel:SetWidth(228)
    navScroll=CreateFrame("ScrollFrame","BAFONavigationScroll",navPanel,"UIPanelScrollFrameTemplate")
    navScroll.scrollBarHideable=true
    local search=CreateFrame("EditBox",nil,navPanel,"InputBoxTemplate")
    search:SetSize(188,27)
    search:SetPoint("TOPLEFT",16,-10)
    search:SetAutoFocus(false)
    local hint=navPanel:CreateFontString(nil,"OVERLAY","GameFontDisable")
    hint:SetPoint("LEFT",search,"LEFT",4,0)
    hint:SetText("Search settings")
    search:SetScript("OnTextChanged",function(self)
        query=self:GetText():lower()
        root.searchText=query
        hint:SetShown(query=="")
        navScroll:SetVerticalScroll(0)
        refreshNavigation()
    end)
    search:SetScript("OnEscapePressed",function(self) self:SetText("") self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self)
        self:ClearFocus()
        if navigation.first then selectPage(navigation.first) end
    end)
    root.ClearSearch=function() search:SetText("") search:ClearFocus() end
    local function move(delta)
        if InCombatLockdown() or not trail[index+delta] then return end
        index=index+delta
        travel=true
        local ok,err=pcall(root.OpenOptionsWindow,trail[index])
        travel=false
        if not ok then root.LogError("Navigation",err) end
    end
    for i,v in ipairs({{"Back",-1},{"Next",1},{"Home",0}}) do
        local b=button(navPanel,v[1],63,function()
            if v[2]==0 then root.OpenOptionsWindow("home") else move(v[2]) end
        end)
        b:SetPoint("TOPLEFT",9+(i-1)*68,-43)
    end
    navScroll:SetPoint("TOPLEFT",8,-78)
    navScroll:SetPoint("BOTTOMRIGHT",-30,9)
    T.scroll(navScroll)
    navigation=CreateFrame("Frame",nil,navScroll)
    navigation:SetSize(186,540)
    navScroll:SetScrollChild(navigation)
    content=CreateFrame("Frame",nil,window,"BackdropTemplate")
    content:SetPoint("TOPLEFT",navPanel,"TOPRIGHT",10,0)
    content:SetPoint("BOTTOMRIGHT",-14,50)
    viewport=CreateFrame("Frame",nil,content)
    viewport:SetPoint("TOPLEFT",7,-7)
    viewport:SetPoint("BOTTOMRIGHT",-7,7)
    viewport:SetClipsChildren(true)
    body=CreateFrame("Frame",nil,viewport)
    pan=CreateFrame("Slider",nil,viewport)
    pan:SetOrientation("HORIZONTAL")
    pan:SetPoint("BOTTOMLEFT",4,1)
    pan:SetPoint("BOTTOMRIGHT",-4,1)
    pan:SetHeight(14)
    pan:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    pan:GetThumbTexture():SetSize(30,22)
    pan:SetValue(0)
    T.fill(pan,"field")
    pan:SetScript("OnValueChanged",function(_,v)
        body:SetPoint("TOPLEFT",viewport,"TOPLEFT",-v/body:GetScale(),0)
    end)
    local bar=CreateFrame("Frame",nil,window)
    bar:SetPoint("BOTTOMLEFT",18,6)
    bar:SetPoint("BOTTOMRIGHT",-40,6)
    bar:SetHeight(31)
    footer=bar:CreateFontString(nil,"ARTWORK","GameFontNormal")
    footer:SetPoint("LEFT")
    local function caption(text,x)
        local t=bar:CreateFontString(nil,"ARTWORK","GameFontNormal")
        t:SetText(text)
        t:SetPoint("LEFT",x,0)
    end
    root.fitButton=button(bar,"Fit",68,function() local p=prefs() p.fitScreen=not p.fitScreen apply() end)
    root.fitButton:SetPoint("LEFT",152,0)
    tip(root.fitButton,"Fit to screen. Enter a scale to return to manual sizing.")
    caption("Max %",240)
    scaleBox=numeric(bar,"scale",75,200,312)
    caption("Text size",396)
    fontBox=numeric(bar,"font",10,30,471)
    button(bar,"Undo",76,function() print("BAFO",root.Undo()) end):SetPoint("LEFT",555,0)
    button(bar,"Redo",76,function() print("BAFO",root.Redo()) end):SetPoint("LEFT",636,0)
    button(bar,"Reset Position",144,reset):SetPoint("RIGHT",-3,0)
    local grip=CreateFrame("Button",nil,window)
    grip:SetSize(26,26)
    grip:SetPoint("BOTTOMRIGHT",-5,5)
    for _,state in ipairs({"Normal","Pushed","Highlight"}) do
        local suffix=state=="Normal" and "Up" or state=="Pushed" and "Down" or "Highlight"
        grip["Set"..state.."Texture"](grip,"Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"..suffix)
    end
    grip:SetScript("OnMouseDown",function(_,b) if b=="LeftButton" then window:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp",save)
    tip(grip,"Drag to resize BAFO")
    viewport:SetScript("OnSizeChanged",layout)
end

function root.OpenOptionsWindow(id)
    if InCombatLockdown() then
        print("BAFO: Open settings after combat.")
        return
    end
    if not window then createWindow() end
    if query~="" then root.ClearSearch() end
    apply()
    if not id and root.Config().resumePage then id=root.Config().lastPage end
    local page = pages[id] or pages.home
    refreshNavigation(page)
    if page.visible and not page.visible() then
        print("BAFO   "..page.label.." requires a compatible class or an enabled module. Opening Overview.")
        page=pages.home
        refreshNavigation(page)
    end
    if window:IsShown() then
        window:Raise()
        if activePage == page then return end
    end
    selectPage(page)
    window:Show()
end

-- Keep a launcher in the AddOns list so the window can also be found there.
function root.RegisterOptionsLauncher()
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(titleText)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(200, 29)
    button:SetPoint("TOPLEFT", 16, -58)
    button:SetText("Open BAFO Options")
    root.StyleButton(button)
    button:SetScript("OnClick", function()
        if not InCombatLockdown() and SettingsPanel then HideUIPanel(SettingsPanel) end
        root.OpenOptionsWindow()
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, titleText)
    Settings.RegisterAddOnCategory(category)
end


