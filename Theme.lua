local _, root = ...
local T = {headings=setmetatable({},{__mode="k"})}
root.Theme = T
local border = {bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10}
local colors = {
    window={.063,.067,.078}, panel={.098,.106,.125}, button={.071,.086,.111},
    selected={.23,.175,.09}, warning={.50,.19,.10}, field={.065,.065,.085},
    black={.04,.04,.04}, gold={1,.82,.41}, ivory={1,.97,.90}, edge={.33,.28,.18}
}
function T.paint(f, kind)
    if f.bafoPaint==kind and not root.PaintLive then return end
    f.bafoPaint=kind
    f:SetBackdrop(border)
    f:SetBackdropColor(unpack(colors[kind]))
    f:SetBackdropBorderColor(unpack(colors.edge))
    if root.PaintLive then root.PaintLive(f,kind) end
end
function root.StyleOptionsText(t, heading)
    t:SetTextColor(unpack(heading and (root.Accent and root.Accent() or colors.gold) or colors.ivory))
    if heading then T.headings[t]=true end
    t:SetShadowOffset(1,-1)
end
local function font(name, base, r,g,b)
    local f=CreateFont("BAFO"..name)
    f:CopyFontObject(base)
    f:SetTextColor(r,g,b)
    return f
end
local regular=font("ButtonFont",GameFontHighlight,1,.97,.90)
local bright=font("ActiveFont",GameFontNormal,1,.94,.60)
local muted=font("DisabledFont",GameFontDisable,.57,.57,.57)
local skins=setmetatable({}, {__mode="k"})
-- Texture layers keep the original frame's click area, focus and scripts.
function T.fill(f,kind,pad)
    pad=pad or 0
    local skin=skins[f]
    if not skin then
        skin={}
        skins[f]=skin
        local function layer(index, inset)
            local t=f:CreateTexture(nil,"BACKGROUND",nil,index)
            t:SetPoint("TOPLEFT",pad+inset,-inset)
            t:SetPoint("BOTTOMRIGHT",-pad-inset,inset)
            return t
        end
        skin.edge=layer(4,0)
        skin.fill=layer(5,1)
        skin.light=f:CreateTexture(nil,"BACKGROUND",nil,6)
        skin.light:SetPoint("TOPLEFT",pad+1,-1)
        skin.light:SetPoint("TOPRIGHT",-pad-1,-1)
        skin.light:SetHeight(1)
        skin.light:SetColorTexture(1,.92,.75,.12)
    end
    skin.edge:SetColorTexture(unpack(kind=="selected" and (root.Accent and root.Accent() or colors.gold) or colors.edge))
    skin.fill:SetColorTexture(unpack(colors[kind]))
    skin.kind=kind
    skin.edge:Show()
    skin.fill:Show()
    skin.light:Show()
    return skin
end
function T.card(f,heading)
    local s=skins[f]
    if not s then return end
    s.card=true
    s.light:Hide()
    if heading then
        s.edge:SetColorTexture(.32,.25,.13,.8)
        s.fill:SetColorTexture(.14,.12,.085,.95)
    else
        s.edge:SetColorTexture(.13,.16,.2,.6)
        s.fill:SetColorTexture(.052,.068,.09,.9)
    end
    local label=f:GetFontString()
    if label then
        label:SetJustifyH("LEFT") label:SetWidth(math.max(1,f:GetWidth()-24))
        label:SetWordWrap(false)
    end
end
local function clear(f)
    local s=skins[f]
    if s then
        s.edge:Hide()
        s.fill:Hide()
        s.light:Hide()
    end
end
function root.StyleButton(b)
    local s=T.fill(b,"button")
    if s.original then return end
    s.original={}
    for _,key in ipairs({"Left","Middle","Right"}) do
        local t=b[key]
        if t then s.original[t]=t:GetAlpha() t:SetAlpha(0) end
    end
    if not s.hover then
        s.hover=b:CreateTexture(nil,"HIGHLIGHT")
        s.hover:SetAllPoints()
        s.hover:SetColorTexture(1,.80,.36,.18)
    end
    s.hover:Show()
    b:SetHighlightTexture(s.hover,"ADD")
    b:SetNormalFontObject(regular)
    b:SetHighlightFontObject(bright)
    b:SetDisabledFontObject(muted)
end
function root.UnstyleButton(b)
    local s=skins[b]
    clear(b)
    for t,a in pairs(s.original) do t:SetAlpha(a) end
    s.original=nil
    s.hover:Hide()
end
function T.select(b,on)
    T.fill(b,on and "selected" or "button")
    b:SetNormalFontObject(on and bright or regular)
end
function T.dropdown(dd)
    if dd.Background then dd.Background:SetAlpha(0) end
    T.fill(dd,"button")
    if dd.Text then root.StyleOptionsText(dd.Text) end
end
function T.menu(button)
    local bg=button:AttachTexture()
    bg:SetDrawLayer("BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(unpack(colors.panel))
end
function T.scroll(scroll)
    local bar=scroll.ScrollBar
    if bar and bar.CreateTexture then T.fill(bar,"field") end
end
-- Undo changes before a widget is returned to the shared AceGUI pool.
function T.ace(w)
    if w.bafoRestore or w.type=="Button" then return end
    local frames={}
    local function add(f,kind,pad)
        if type(f)=="table" and f.CreateTexture then
            T.fill(f,kind,pad)
            frames[#frames+1]=f
        end
    end
    add(w.editbox,"field")
    add(w.slider,"button")
    add(w.scrollbar,"field")
    if w.dropdown then
        add(w.dropdown,"button",16)
        if w.pullout then add(w.pullout.frame,"panel") end
    end
    if w.type=="InlineGroup" then add(w.content,"panel") end
    local check=w.type=="CheckBox" and w.checkbg
    local original
    if check then
        original={check:GetVertexColor()}
        check:SetVertexColor(.86,.72,.46)
    end
    if #frames==0 and not check then return end
    local release=w.OnRelease
    w.bafoRestore=true
    w.OnRelease=function(self)
        for _,f in ipairs(frames) do clear(f) end
        if check then check:SetVertexColor(unpack(original)) end
        self.bafoRestore=nil
        self.OnRelease=release
        if release then release(self) end
    end
end
