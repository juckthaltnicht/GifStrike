-- What the "What's new" page shows, newest version first. The English lines match CHANGELOG.txt.
local _, ns = ...

ns.News = {
	{
		version = "1.3.0",
		enUS = {
			"GifStrike opens once after you install it.",
			"After each update, the \"What's new\" page opens once and lists the changes.",
		},
		deDE = {
			"GifStrike öffnet sich nach der Installation einmal von selbst.",
			"Nach jedem Update öffnet sich einmal die Seite „Neuigkeiten“ mit allen Änderungen.",
		},
		frFR = {
			"GifStrike s'ouvre une fois après son installation.",
			"Après chaque mise à jour, la page « Nouveautés » s'ouvre une fois et présente les changements.",
		},
		esES = {
			"GifStrike se abre una vez después de instalarlo.",
			"Después de cada actualización, la página «Novedades» se abre una vez y muestra los cambios.",
		},
		itIT = {
			"GifStrike si apre una volta dopo l'installazione.",
			"Dopo ogni aggiornamento, la pagina \"Novità\" si apre una volta ed elenca le modifiche.",
		},
		ptBR = {
			"O GifStrike abre uma vez depois de instalado.",
			"Depois de cada atualização, a página \"Novidades\" abre uma vez e lista as mudanças.",
		},
		ruRU = {
			"После установки GifStrike один раз открывается сам.",
			"После каждого обновления один раз открывается страница «Что нового» со списком изменений.",
		},
		koKR = {
			"설치 후 GifStrike 창이 한 번 자동으로 열립니다.",
			"업데이트할 때마다 \"새로운 소식\" 페이지가 한 번 열려 변경 사항을 보여 줍니다.",
		},
		zhCN = {
			"安装后，GifStrike 会自动打开一次。",
			"每次更新后，“更新内容”页面会打开一次并列出改动。",
		},
		zhTW = {
			"安裝後，GifStrike 會自動開啟一次。",
			"每次更新後，「更新內容」頁面會開啟一次並列出變更。",
		},
	},
}

local SAME = { esMX = "esES", ptPT = "ptBR" }

function ns.NewsLines(entry)
	local locale = GetLocale()
	return entry[SAME[locale] or locale] or entry.enUS
end
