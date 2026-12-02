-- Bags Pad's own texts. Delete / No / Cancel are the game's global strings instead.
-- A language or key missing here falls back to English.
local _, ns = ...

local T = {
    enUS = {
        HINT_BAGS = "Bags",
        HINT_WINDOW = "Back to the window",
        PIN = "Pin / Unpin",
        BLIZZARD_ONLY = "Blizzard bags only",
        ITEM_CHANGED = "The item in that slot changed, nothing was deleted.",
        LOAD_ORDER = "Loaded after EllesmereUIBags, the bags may not open with the Gamepad style.",
    },
    deDE = {
        HINT_BAGS = "Taschen",
        HINT_WINDOW = "Zurück zum Fenster",
        PIN = "Anpinnen / Loslösen",
        BLIZZARD_ONLY = "nur in Blizzards Taschen",
        ITEM_CHANGED = "Der Gegenstand in diesem Platz hat sich geändert, nichts wurde gelöscht.",
        LOAD_ORDER = "Nach EllesmereUIBags geladen, die Taschen öffnen sich im Gamepad-Stil eventuell nicht.",
    },
    frFR = {
        HINT_BAGS = "Sacs",
        HINT_WINDOW = "Retour à la fenêtre",
        PIN = "Épingler / Désépingler",
        BLIZZARD_ONLY = "sacs de Blizzard uniquement",
        ITEM_CHANGED = "L'objet de cet emplacement a changé, rien n'a été supprimé.",
        LOAD_ORDER = "Chargé après EllesmereUIBags, les sacs peuvent ne pas s'ouvrir avec le style manette.",
    },
    esES = {
        HINT_BAGS = "Bolsas",
        HINT_WINDOW = "Volver a la ventana",
        PIN = "Fijar / Desfijar",
        BLIZZARD_ONLY = "solo en las bolsas de Blizzard",
        ITEM_CHANGED = "El objeto de esa casilla ha cambiado, no se ha eliminado nada.",
        LOAD_ORDER = "Cargado después de EllesmereUIBags, puede que las bolsas no se abran con el estilo de mando.",
    },
    itIT = {
        HINT_BAGS = "Borse",
        HINT_WINDOW = "Torna alla finestra",
        PIN = "Fissa / Rimuovi",
        BLIZZARD_ONLY = "solo nelle borse Blizzard",
        ITEM_CHANGED = "L'oggetto in quello spazio è cambiato, nulla è stato eliminato.",
        LOAD_ORDER = "Caricato dopo EllesmereUIBags, le borse potrebbero non aprirsi con lo stile gamepad.",
    },
    ptBR = {
        HINT_BAGS = "Bolsas",
        HINT_WINDOW = "Voltar à janela",
        PIN = "Fixar / Desafixar",
        BLIZZARD_ONLY = "só nas bolsas da Blizzard",
        ITEM_CHANGED = "O item desse espaço mudou, nada foi excluído.",
        LOAD_ORDER = "Carregado depois do EllesmereUIBags, as bolsas podem não abrir com o estilo de controle.",
    },
    ruRU = {
        HINT_BAGS = "Сумки",
        HINT_WINDOW = "Назад к окну",
        PIN = "Закрепить / Открепить",
        BLIZZARD_ONLY = "только в сумках Blizzard",
        ITEM_CHANGED = "Предмет в этой ячейке изменился, ничего не удалено.",
        LOAD_ORDER = "Загружен после EllesmereUIBags, сумки могут не открыться в режиме геймпада.",
    },
    koKR = {
        HINT_BAGS = "가방",
        HINT_WINDOW = "창으로 돌아가기",
        PIN = "고정 / 고정 해제",
        BLIZZARD_ONLY = "블리자드 가방에서만 가능",
        ITEM_CHANGED = "해당 칸의 아이템이 바뀌어 아무것도 삭제하지 않았습니다.",
        LOAD_ORDER = "EllesmereUIBags보다 늦게 로드되어 게임패드 모드에서 가방이 열리지 않을 수 있습니다.",
    },
    zhCN = {
        HINT_BAGS = "背包",
        HINT_WINDOW = "返回窗口",
        PIN = "固定 / 取消固定",
        BLIZZARD_ONLY = "仅限暴雪背包",
        ITEM_CHANGED = "该格子中的物品已改变，未删除任何物品。",
        LOAD_ORDER = "加载晚于 EllesmereUIBags，手柄模式下背包可能无法打开。",
    },
    zhTW = {
        HINT_BAGS = "背包",
        HINT_WINDOW = "返回視窗",
        PIN = "釘選 / 取消釘選",
        BLIZZARD_ONLY = "僅限暴雪背包",
        ITEM_CHANGED = "該格子中的物品已改變，未刪除任何物品。",
        LOAD_ORDER = "載入晚於 EllesmereUIBags，手把模式下背包可能無法開啟。",
    },
}
T.esMX = T.esES

ns.L = setmetatable(T[GetLocale()] or {}, { __index = T.enUS })
