-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
local L = LibStub("AceLocale-3.0"):NewLocale("TFTB", "ruRU")
if not L then
	return
end

--------------------------------------------------------------------------------
-- Add-on Identity
--------------------------------------------------------------------------------

L["ADDON_TITLE"] = "Buff Around and Find Out - Thanks & Alerts"
L["ADDON_SHORT"] = "BAFO"

--------------------------------------------------------------------------------
-- Chat Messages
--------------------------------------------------------------------------------

-- System
L["CHAT_LOADED"] =
	"Версия %s. Настройки (включая возможность отключить это сообщение) находятся в меню Настройки > Модификации > Buff Around and Find Out - Thanks & Alerts. Нравится аддон? Расскажите о нем друзьям! (="
L["CHAT_OPTIONS_IN_COMBAT"] =
	"В целях безопасности окно настроек нельзя открыть во время боя."

-- Buff & gift announcements
L["MESSAGE_BUFFED"] = "%s накладывает на вас %s!"
L["MESSAGE_GAVE_YOU"] = "%s передает вам %s!"
L["MESSAGE_GAVE_GROUP"] = "%s передает вашей группе %s!"
L["MESSAGE_USED_ITEM"] = "%s использует %s на вас!"
L["MESSAGE_USED_SPELL"] = "%s применяет %s на вас!"
L["MESSAGE_SET_OUT"] = "%s ставит %s!"
L["MESSAGE_OPENED"] = "%s открывает %s!"

-- Thank-you
L["MESSAGE_WHISPER_THANKS"] = "Спасибо за %s"
L["MESSAGE_SELECT_PLAYER"] = "Выберите игрока для благодарности."
L["MESSAGE_CANT_THANK_SELF"] = "Вы не можете благодарить себя!"

-- Peer Pressure
L["MESSAGE_PEER_PRESSURE"] = "%s применяет %s!"
L["MESSAGE_PEER_PRESSURE_TARGET"] = "%s применяет %s к %s!"

--------------------------------------------------------------------------------
-- Text Fragments
--------------------------------------------------------------------------------

L["UNKNOWN_SPELL"] = "Неизвестное заклинание"

--------------------------------------------------------------------------------
-- Options: Main Panel
--------------------------------------------------------------------------------

L["OPTIONS_WELCOME_TOGGLE"] = "Включить приветственное сообщение"
L["OPTIONS_WELCOME_DESCRIPTION"] = "Выводит сообщение в чат при входе в игру."
L["OPTIONS_DESCRIPTION"] =
	"Автоматически благодарите шепотом или эмоцией игроков, которые накладывают на вас баффы, и объявляйте баффы, которые накладываете сами, например Придание сил, Озарение и Камень души. А еще получайте оповещения о пиршествах, порталах, призывах, колодцах душ и способностях игроков вашего класса. Вежливость на автомате."
L["OPTIONS_SUPPORT"] = "Отзывы и поддержка"
L["OPTIONS_CURSEFORGE"] = "CurseForge"
L["OPTIONS_GITHUB"] = "GitHub"
L["OPTIONS_DISCORD"] = "Discord"
L["OPTIONS_WAGO"] = "Wago"
L["OPTIONS_VERSION"] = "Версия %s"
L["OPTIONS_FEATURES_HEADER"] = "Функции"
L["OPTIONS_COMMANDS_HEADER"] = "/Commands"
L["OPTIONS_COMMAND"] = "/tftb"
L["OPTIONS_COMMAND_DESCRIPTION"] = "Открывает окно настроек этого аддона."

--------------------------------------------------------------------------------
-- Options: Buff Panels
--------------------------------------------------------------------------------

-- Stranger Buffs
L["TAB_STRANGERS"] = "Баффы от незнакомцев"
L["STRANGERS_ENABLE"] = "Включить благодарности за баффы от незнакомцев"
L["STRANGERS_ENABLE_DESCRIPTION"] =
	"Включает благодарности за баффы от игроков вне вашей группы."
L["STRANGERS_DESCRIPTION"] =
	"Благодарите игроков вне вашей группы, когда они накладывают на вас баффы в открытом мире."
-- The dropdown values carry the unit, so these labels do not repeat it.
L["STRANGERS_OVERALL_COOLDOWN"] = "Задержка между благодарностями"
L["STRANGERS_OVERALL_COOLDOWN_DESCRIPTION"] =
	"Задает задержку между одним раундом благодарностей и следующим, кто бы ни наложил на вас бафф. Установите ноль, чтобы благодарить за каждый бафф."
L["STRANGERS_SOURCE_COOLDOWN"] = "Задержка благодарности тому же игроку"
L["STRANGERS_SOURCE_COOLDOWN_DESCRIPTION"] =
	"Задает задержку между благодарностями одному и тому же игроку. Установите ноль, чтобы благодарить за каждый бафф."
L["STRANGERS_MIN_DURATION"] = "Минимальная длительность баффа"
L["STRANGERS_MIN_DURATION_DESCRIPTION"] =
	"Игнорирует баффы короче этого значения. Установите ноль, чтобы реагировать на каждый бафф."

-- Teammate Buffs
L["TAB_TEAMMATES"] = "Баффы от товарищей по команде"
L["TEAMMATES_ENABLE"] =
	"Включить благодарности за баффы от товарищей по команде"
L["TEAMMATES_ENABLE_DESCRIPTION"] =
	"Включает благодарности за баффы и способности, которые участники вашей группы или рейда применяют к вам."
L["TEAMMATES_DESCRIPTION"] =
	"Благодарите участников группы и рейда за баффы и способности, которые они применяют к вам."

-- Service Alerts
L["TAB_SERVICES"] = "Оповещения об услугах"
L["SERVICES_ENABLE"] = "Включить оповещения об услугах"
L["SERVICES_ENABLE_DESCRIPTION"] =
	"Включает оповещения о пиршествах, колодцах душ, порталах и другой помощи, предоставленной вашей группе."
L["SERVICES_DESCRIPTION"] =
	"Реагируйте на помощь для всего рейда от вашей группы: пиршества, колодцы душ, порталы и ремонтные боты."

-- Send Good News
L["TAB_GOOD_NEWS"] = "Отправка хороших новостей"
L["GOOD_NEWS_DESCRIPTION"] =
	"Сообщайте игрокам, которых вы усилили, что вы на них наложили и как долго это продлится."
L["GOOD_NEWS_WHISPER_ENABLE"] = "Включить хорошие новости"
L["GOOD_NEWS_WHISPER_DESCRIPTION"] =
	"Отправляет игроку, которого вы усилили, личное сообщение о том, что он получил и на какое время."
L["GOOD_NEWS_SCOPE"] = "Получатели"
L["GOOD_NEWS_SCOPE_ALWAYS"] = "Любой, кого вы усилили"
L["GOOD_NEWS_SCOPE_GROUP"] = "Только участники группы"
L["GOOD_NEWS_SCOPE_DESCRIPTION"] =
	"Задает, кто получает личное сообщение с хорошими новостями: любой, кого вы усилили, или только ваша группа или рейд."
L["GOOD_NEWS_MESSAGES_HEADER"] = "Сообщение с хорошими новостями"
--[[
    Two halves so the number stays authoritative: LIMIT's %d is a real placeholder
    and gets formatted, TOKENS carries a literal %a for the reader to copy and so
    must never reach string.format. Joined into one line at the point of use.
]]
L["GOOD_NEWS_MESSAGE_LIMIT"] = "Максимальная длина: %d."
L["GOOD_NEWS_MESSAGE_TOKENS"] = "%a заменяется ссылкой на способность."
--[[
    Appended to the ability link inside %a when the buff has a readable duration.
    A whole clause rather than a bare number so it can be reworded per language.
]]
L["GOOD_NEWS_DURATION_CLAUSE"] = "на %s"

-- Peer Pressure
L["TAB_PEER_PRESSURE"] = "Групповое давление"
L["PEER_PRESSURE_DESCRIPTION"] =
	"Получайте уведомления, когда другие игроки вашего класса используют свои способности, и поддавайтесь групповому давлению."
L["PEER_PRESSURE_ENABLE"] = "Включить групповое давление"
L["PEER_PRESSURE_ENABLE_DESCRIPTION"] =
	"Включает оповещения, когда другой игрок вашего класса использует отслеживаемую способность."
L["PEER_PRESSURE_PRINT_DESCRIPTION"] =
	"Выводит сообщение в ваш собственный чат, когда используется способность вашего класса. Видите его только вы."
L["PEER_PRESSURE_OWN_CASTS"] = "Срабатывать на свои заклинания"
L["PEER_PRESSURE_OWN_CASTS_DESCRIPTION"] =
	"Также срабатывает, когда свои способности используете вы сами, а не только другие игроки."
L["PEER_PRESSURE_SOUND_DESCRIPTION"] =
	"Воспроизводит звук, когда используется способность вашего класса. Слышите его только вы."

-- Shared across the buff panels
L["TRACKED_HEADER"] = "Отслеживаемые способности"
L["TRACKED_GROUP_ITEMS"] = "Предметы"
L["TRACKED_TOGGLE_DESCRIPTION"] = "Включает или выключает отслеживание для %s."
L["TRACKED_ITEM_PENDING"] = "Предмет #%d"
L["TRACKED_SPELL_PENDING"] = "Заклинание #%d"

-- Shared by Send Good News and the Thank You Button
L["WHISPER_MESSAGE"] = "Текст личного сообщения"
L["WHISPER_MESSAGE_RESET"] = "Сбросить"
L["WHISPER_MESSAGE_RESET_DESCRIPTION"] =
	"Возвращает текст личного сообщения к стандартному."

--------------------------------------------------------------------------------
-- Shared: Praise and Notifications
--------------------------------------------------------------------------------

--[[
    The two section headers every buff panel is built from: what the other player
    sees, then what only you get. Peer Pressure sends nothing outward, so it
    carries the Notifications header alone. Key prefixes match the header the
    control appears under.
]]
L["PRAISE_HEADER"] = "Благодарности и эмоции"
L["NOTIFICATIONS_HEADER"] = "Уведомления"

-- Also titles the Thank You Button's emote grid, so it carries no PRAISE_ prefix.
L["EMOTES_SELECT"] = "Выбор эмоций"

L["PRAISE_WHISPER_ENABLE"] = "Включить благодарственный шепот"
L["PRAISE_WHISPER_DESCRIPTION"] =
	"Отправляет благодарность шепотом игроку, который наложил на вас бафф."
L["PRAISE_EMOTES_ENABLE"] = "Включить эмоции"
L["PRAISE_EMOTES_DESCRIPTION"] =
	"Выражает вашу благодарность эмоцией. Во время боя эмоции откладываются."
L["PRAISE_DELAY_ENABLE"] = "Включить задержку благодарности"
L["PRAISE_DELAY_DESCRIPTION"] =
	"Ненадолго откладывает шепот и эмоцию, чтобы благодарность не пришла в тот же миг, что и бафф. На уведомления это не влияет."
L["PRAISE_DELAY_LENGTH_DESCRIPTION"] =
	"Задает время ожидания перед отправкой шепота и эмоции."

L["NOTIFICATIONS_PRINT_ENABLE"] = "Включить сообщения в чате"
L["NOTIFICATIONS_PRINT_DESCRIPTION"] =
	"Выводит сообщение в ваш собственный чат при получении баффа. Видите его только вы."
L["NOTIFICATIONS_SOUND_ENABLE"] = "Включить звуковые эффекты"
L["NOTIFICATIONS_SOUND_DESCRIPTION"] =
	"Воспроизводит звук при получении баффа. Слышите его только вы."
L["NOTIFICATIONS_SOUND_PREVIEW_DESCRIPTION"] =
	"Воспроизводит звук, чтобы вы могли услышать его до включения."

--------------------------------------------------------------------------------
-- Tracked Ability Groups
--------------------------------------------------------------------------------

--[[
    Labels for multi-member tracked groups that no single game record names
    (Data/{Game}/Tracked-Abilities-{Game}.lua). Single spells and items, and a
    group named after one of its own items, take their names from the client.
]]
L["GROUP_PORTALS"] = "Порталы"
L["GROUP_RESISTANCE_CAULDRONS"] = "Котлы сопротивления"
L["GROUP_REPAIR_BOTS"] = "Ремонтные боты"

--------------------------------------------------------------------------------
-- Options: Thank You Button
--------------------------------------------------------------------------------

L["TAB_THANK_YOU_BUTTON"] = "Кнопка благодарности"
L["BUTTON_DESCRIPTION"] =
	"Вежливость на автомате. Каждая кнопка отправляет личное сообщение вашей текущей цели и может добавить эмоцию: попросить воды у мага, поблагодарить за портал, похвалить друга прямо в бою за своевременную провокацию. Напишите сообщение один раз, и дальше все сводится к одному нажатию."
-- One heading per button, numbered; %d is the button's position in the list.
L["BUTTON_SECTION"] = "Кнопка благодарности %d"
L["BUTTON_EMOTE"] = "Эмоция"
L["BUTTON_EMOTE_DESCRIPTION"] =
	"Задает эмоцию, которую эта кнопка адресует вашей цели. Вариант Нет отключает эмоцию."
L["BUTTON_EMOTE_NONE"] = "Нет"
--[[
    The toggle owns the macro in both directions, so the label is ENABLE rather
    than CREATE. Both strings carry the macro's name: with five buttons stacked,
    "which macro is this one?" should not need a hover.
]]
L["BUTTON_MACRO_ENABLE"] = 'Включить макрос "%s"'
L["BUTTON_MACRO_ENABLE_DESCRIPTION"] =
	"Создает макрос с именем %s и снова удаляет его, когда вы отключаете этот параметр."
L["BUTTON_WHISPER_DESCRIPTION"] =
	"Задает текст личного сообщения, которое эта кнопка отправляет вашей цели. Оставьте поле пустым, чтобы не отправлять сообщение."

--------------------------------------------------------------------------------
-- Defaults
--------------------------------------------------------------------------------

L["DEFAULT_WHISPER"] = "Спасибо, ты супер! (="
--[[
    The star marker (left off on WoW Forever) and " // TFTB" sign-off are added
    by the builder, which also drops the closing punctuation; neither is part of
    the editable text.
]]
L["DEFAULT_GOOD_NEWS"] = "У вас %a"

--------------------------------------------------------------------------------
-- Emotes
--------------------------------------------------------------------------------

L["EMOTE_CHEER_DESCRIPTION"] = "Вы приветствуете <Target>."
L["EMOTE_DRINK_DESCRIPTION"] = "Вы поднимаете бокал за <Target>."
L["EMOTE_FLEX_DESCRIPTION"] = "Вы играете мускулами перед <Target>."
L["EMOTE_GRIN_DESCRIPTION"] = "Вы злорадно ухмыляетесь, глядя на <Target>."
L["EMOTE_HIGHFIVE_DESCRIPTION"] = "Вы даете пять <Target>."
L["EMOTE_PRAISE_DESCRIPTION"] = "Вы восхваляете <Target>."
L["EMOTE_SALUTE_DESCRIPTION"] = "Вы с уважением отдаете честь <Target>."
L["EMOTE_SMILE_DESCRIPTION"] = "Вы улыбаетесь <Target>."
L["EMOTE_THANK_DESCRIPTION"] = "Вы благодарите <Target>."
L["EMOTE_WHOA_DESCRIPTION"] = "Вы восклицаете 'Ого!', глядя на <Target>."
L["EMOTE_WINK_DESCRIPTION"] = "Вы подмигиваете <Target>."
L["EMOTE_YES_DESCRIPTION"] = "Вы киваете <Target>."

end)(BAFOAddon, BAFORoot.TFTB)
