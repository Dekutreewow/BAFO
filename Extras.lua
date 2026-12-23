local _,R=...
local W,T=R.WellMet.WM,R.TFTB
local page,cfg=R.SuitePage,R.Config
local yes={false,true}
local words={
    {"Visual Buff Library","Zauberbibliothek","Bibliothèque de sorts","Biblioteca de hechizos"},
    {"Smart Weapon Tracker","Waffenüberwachung","Suivi des armes","Control de armas"},
    {"Dashboard panels","Übersicht","Tableau de bord","Paneles"},
    {"Raid checklist","Schlachtzugprüfung","Vérification de raid","Control de banda"},
    {"Search help","Hilfe suchen","Rechercher dans l’aide","Buscar ayuda"},
    {"Floating displays","Schwebende Anzeigen","Affichages flottants","Paneles flotantes"},
    {"Assignment grid","Zauberraster","Grille des sorts","Cuadrícula"},
    {"Buff strategy","Zauberpriorität","Priorités","Prioridades"},
    {"Display styles","Anzeigestile","Styles","Estilos"},
    {"Setup wizard","Einrichtung","Configuration","Configuración"},
    {"Recovery & reports","Wiederherstellung","Restauration","Recuperación"},
    {"What's new","Neuigkeiten","Nouveautés","Novedades"},
    {"Select all","Alle wählen","Tout choisir","Elegir todos"},
    {"Clear all","Alle löschen","Tout effacer","Borrar todo"},
    {"Restore defaults","Standard","Par défaut","Restablecer"},
    {"Undo change","Rückgängig","Annuler","Deshacer"},
    {"Learned","Erlernt","Appris","Aprendido"},
    {"Enabled","Aktiv","Activé","Activado"},
    {"Disabled","Inaktiv","Désactivé","Desactivado"},
    {"No reagents","Keine Reagenzien","Sans composants","Sin componentes"},
    {"Next Buff","Nächster Buff","Prochain bonus","Siguiente beneficio"},
    {"Group buffs","Gruppenbuffs","Bonus de groupe","Beneficios de grupo"},
    {"Missing","Fehlt","Manquant","Falta"},{"Expiring","Läuft ab","Expire","Por expirar"},
    {"Covered","Aktiv","Actif","Activo"},{"Unassigned","Ohne Auswahl","Non attribué","Sin asignar"},
    {"Buff back","Zurückbuffen","En retour","Devolver"},{"Favorite","Favorit","Favori","Favorito"},
    {"Low resources","Zu wenig Ressourcen","Ressources insuffisantes","Recursos insuficientes"},
    {"No eligible target","Kein passendes Ziel","Aucune cible","Sin objetivo válido"},
    {"Flying","Im Flug","En vol","En vuelo"},{"Dismount first","Erst absteigen","Descendre de monture","Desmonta primero"},
    {"Unavailable","Nicht verfügbar","Indisponible","No disponible"},{"Unbound","Nicht belegt","Non assigné","Sin tecla"},
    {"No entries","Keine Einträge","Aucun résultat","Sin registros"},
    {"Live displays","Anzeigen","Affichage","Paneles"},{"Statistics","Statistik","Statistiques","Estadísticas"},
    {"People","Spieler","Joueurs","Jugadores"},{"Situations","Situationen","Situations","Situaciones"},
    {"Profile sharing","Profile teilen","Partage de profils","Compartir perfiles"},
    {"Given","Verteilt","Donnés","Otorgados"},{"Received","Erhalten","Reçus","Recibidos"},
    {"Unique players","Spieler","Joueurs uniques","Jugadores únicos"},{"Returned","Erwidert","Rendus","Devueltos"},
    {"Thanks","Dank","Remerciements","Agradecimientos"},{"Most cast","Häufigster Buff","Plus fréquent","Más usado"},
}
local lang=({deDE=2,frFR=3,esES=4,esMX=4})[GetLocale()] or 1
local dict={}
for _,row in ipairs(words) do dict[row[1]]=row[lang] end
function R.L(k) return dict[k] or k end
R.ExtraKeywords={displays="next buff monitor live sort group sounds idle click move lock",
    people="favorite exclude whisper message rotation",situations="automatic profiles quiet town raid solo party",
    stats="statistics lifetime character session",sharing="profile export import backup diagnostics compatibility"}
local function change()
    if W and cfg().collapsed and cfg().monitor then W.db.strip.enabled=true end
    R.RefreshHUD()
end
local function toggle(k)
    cfg()[k]=not cfg()[k]
    if k=="monitor" then cfg().collapsed=false end
    change()
end
function R.QuickMenu(owner)
    if InCombatLockdown() then return end
    if not MenuUtil or not MenuUtil.CreateContextMenu then R.OpenOptionsWindow("displays") return end
    MenuUtil.CreateContextMenu(owner,function(_,menu)
        menu:CreateTitle("BAFO  "..R.version)
        for _,v in ipairs({{"Overview","home"},{"Buff Library","library"},{"Weapons","weapons"},{"Loadouts","loadouts"},{"Shopping","shopping"},{"Pre-pull scan","pull"},{"Raid checklist","raidplan"},{"Search help","help7"}}) do
            menu:CreateButton(v[1],function() R.OpenOptionsWindow(v[2]) end)
        end
        if W then
        menu:CreateButton("Show / hide reminder icons",function() if not InCombatLockdown() then W:ToggleStrip() end end)
        menu:CreateButton(R.L("Group buffs"),function()
            if cfg().collapsed then cfg().collapsed=false change() else toggle("monitor") end
        end)
        menu:CreateButton(R.L("Next Buff"),function() toggle("nextBuff") end)
        end
        menu:CreateButton("Position displays",R.Position)
        menu:CreateButton("Mute 30 min",function() R.Mute(30) end)
        menu:CreateButton("Resume thanks",function() R.Mute(0) end)
        menu:CreateButton(R.L("Live displays"),function() R.OpenOptionsWindow("displays") end)
        menu:CreateButton(R.L("Statistics"),function() R.OpenOptionsWindow("stats") end)
    end)
end
page("displays",R.L("Live displays"),2.1,590,function(f,text,b,cycle)
    local function opt(i,title,key,values,default)
        cycle(18+i%2*290,58+math.floor(i/2)*40,280,title,cfg,key,values or yes,default or false,change)
    end
    opt(0,R.L("Group buffs"),"monitor")
    opt(1,R.L("Next Buff"),"nextBuff")
    opt(2,"Needs attention only","attention")
    opt(3,"Sort by","sort",{"Missing","Time","Roster","Class","Subgroup"},"Missing")
    opt(4,"Collapse to strip","collapsed")
    opt(5,"Fade when idle","fade")
    opt(6,"Click-through","through")
    opt(7,"Sound","tone",{"Off","Buff","Thunder"},"Off")
    b(18,220,280,"Test sound",R.PlayAlert)
    b(308,220,280,"Position displays",R.Position)
    b(18,260,280,"Reset display positions",function()
        cfg().selfBar,cfg().groupBar=nil,nil cfg().monitorPos,cfg().nextPos=nil,nil W:ResetStripPosition() change()
    end)
    b(308,260,280,"Retry display",change)
    text(18,312,566,"The monitor follows enabled Self and Party / Raid assignments. Scroll for more rows. A plus marks a recent buff to return. Shift-drag a panel to move it.")
    text(18,386,566,"Next Buff predicts your next keypress. The key checks again before casting. Both panels hide in combat. The monitor hides when solo.")
    text(18,451,566,"Position mode shows all three displays. Shift-drag the strip and drag either panel. Type /bafo move to finish. Click-through disables scrolling and mouse controls.")
    text(18,530,566,function() return R.panelError or "" end)
end,function() return W~=nil end)
page("situations",R.L("Situations"),3.1,535,function(f,text,b,cycle)
    local c=R.Character()
    text(18,55,570,function() return R.Place().."   ·   "..T.db:GetCurrentProfile().."   ·   Character settings" end)
    cycle(18,88,280,"Auto profiles",R.Character,"auto",yes,false,function()
        if c.auto then c.base=T.db:GetCurrentProfile() c.override=false R.Switch() end
    end)
    cycle(308,88,280,"Manual override",R.Character,"override",yes,false,R.Switch)
    text(18,140,570,"Profile to load                                           Silence automatic social actions","GameFontNormal")
    for i,k in ipairs(R.places) do
        local y=164+(i-1)*39
        b(18,y,280,function() return k.."  ·  "..(c.routes[k] or "Base") end,function()
            local profiles=T.db:GetProfiles()
            table.sort(profiles)
            local idx=0
            for j,name in ipairs(profiles) do if name==c.routes[k] then idx=j end end
            c.routes[k]=profiles[idx+1]
            R.Switch()
        end)
        cycle(308,y,280,k.." quiet",function() return c.quiet end,k,yes,false)
    end
    text(18,380,570,function() return "Base profile   "..(c.base or T.db:GetCurrentProfile()) end)
    text(18,412,570,"PvP takes priority, then outdoor resting areas, raid, party and solo. Selecting a profile manually pauses automatic switching. Quiet rules apply independently.")
end)
local function input(f,y,limit)
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetSize(546,28)
    e:SetPoint("TOPLEFT",28,-y)
    e:SetAutoFocus(false)
    e:SetMaxLetters(limit)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    return e
end
page("people",R.L("People"),3.2,615,function(f,text,b,cycle)
    local result=""
    for i,v in ipairs({{"favorite","Favorite"},{"excluded","Exclude"}}) do
        local y=55+(i-1)*99
        b(18,y,270,v[2].." target / remove",function() result=R.TargetRule(v[1]) end)
        text(18,y+39,560,function() return R.Rules(v[1]) end):SetWordWrap(false)
    end
    text(18,235,570,function() return result end,"GameFontNormal")
    text(18,268,565,"Favorites follow buff-back priority. Exclusions block automatic social actions. These lists and your three phrases belong to this character.")
    cycle(18,339,270,"Rotate thanks",cfg,"rotate",yes,false)
    b(306,339,270,"Preview locally",function() print(T:BuildAnnounceMessage("MESSAGE_WHISPER_THANKS","[Fortitude]")) end)
    local edits={}
    local c=R.Character()
    for i=1,3 do
        edits[i]=input(f,374+(i-1)*38,80)
        edits[i]:SetText(c.phrases[i] or "")
    end
    b(18,500,250,"Save phrases",function()
        for i,e in ipairs(edits) do
            local s=e:GetText()
            if #s>80 or s:find("[|%c]") then result="Use plain text, up to 80 bytes." return end
        end
        for i,e in ipairs(edits) do c.phrases[i]=e:GetText() e:ClearFocus() end
        result="Saved"
    end)
    text(18,550,565,"BAFO appends the spell link. Leave a phrase blank for the default wording.")
end)
page("stats",R.L("Statistics"),4.1,712,function(f,text,b,cycle)
    local selected
    cycle(18,56,270,"Collect statistics",cfg,"stats",yes,false)
    local scopes={"session","daily","weekly"}
    b(308,56,270,function() return scopes[2]=="daily" and "Show character and lifetime" or "Show today and this week" end,function()
        selected=nil
        if scopes[2]=="daily" then scopes[2],scopes[3]="character","lifetime" else scopes[2],scopes[3]="daily","weekly" end
    end)
    for i=1,3 do
        local x=166+(i-1)*143
        text(x,115,137,function() return scopes[i] end,"GameFontNormal")
        for j,key in ipairs({"Given","Received","Unique players","Returned","Thanks","Most cast","Mana est.","Avg. coverage"}) do
            local y=106+j*40
            if i==1 then text(18,y,144,R.L(key)) end
            text(x,y,135,function() return tostring(R.Stats(scopes[i])[j]) end)
        end
        b(x,469,132,function() return selected==scopes[i] and "Confirm" or "Reset" end,function()
            local scope=scopes[i]
            if selected==scope then R.ResetStats(scope) selected=nil else selected=scope end
        end)
    end
    text(18,520,560,"Counts readable incoming buffs, successful helper casts on others and automatic thanks. Each scope tracks up to 1,000 distinct recipients.")
    text(18,590,560,"Daily and Monday-based weekly totals roll over at midnight UTC. Coverage samples visible group scans every 30 seconds. A question mark means some costs were unavailable.")
    f:SetScript("OnHide",function() selected=nil end)
end)
page("sharing",R.L("Profile sharing"),6.1,565,function(f,text,b)
    local status=""
    text(18,56,565,"Export the current profile or paste a BAFO 1.7 code. Imports create a separate, inactive profile. Activate it under Profiles.")
    local e=input(f,132,60008)
    b(18,182,268,"Export and select",function()
        local ok,s=pcall(R.Export)
        if ok then e:SetText(s) e:SetFocus() e:HighlightText() end
        status=ok and "Press Ctrl+C to copy." or "Export failed. Check /bafo status."
    end)
    b(303,182,268,"Import as new profile",function()
        local ok,key=pcall(R.Import,e:GetText())
        status=ok and "Created "..key or "Invalid or incompatible profile code."
        e:ClearFocus()
    end)
    text(18,228,565,function() return status end,"GameFontNormal")
    text(18,272,565,"Includes helper assignments, display settings, watched buffs and alert preferences. Personal lists, macros, message text and statistics stay local.")
    text(18,360,565,"Compatibility","GameFontNormal")
    text(18,394,565,function() return "Related addons   ·   "..R.Diagnostics() end)
    text(18,435,565,"Standalone copies of bundled addons can duplicate handlers. ElvUI has a dedicated tooltip integration. Use /bafo status for hook counts.")
    b(18,508,260,"Print diagnostics",R.Status)
end)
