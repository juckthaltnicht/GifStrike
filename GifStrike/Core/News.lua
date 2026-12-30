-- What the "What's new" page shows, newest version first. The English lines match CHANGELOG.txt.
local _, ns = ...

ns.News = {
	{
		version = "1.4.0",
		enUS = {
			"Your pictures and GIFs from the add-on XP Atelier now show up in GifStrike by themselves. The other way round already worked.",
		},
		deDE = {
			"Deine Bilder und GIFs aus dem Add-on XP Atelier erscheinen jetzt von selbst auch in GifStrike. Umgekehrt ging das schon.",
		},
		frFR = {
			"Vos images et GIF de l'add-on XP Atelier apparaissent maintenant d'eux-mêmes dans GifStrike. L'inverse fonctionnait déjà.",
		},
		esES = {
			"Tus imágenes y GIF del add-on XP Atelier ahora aparecen solos en GifStrike. Al revés ya funcionaba.",
		},
		itIT = {
			"Le tue immagini e GIF dell'add-on XP Atelier ora compaiono da sole in GifStrike. Il contrario funzionava già.",
		},
		ptBR = {
			"Suas imagens e GIFs do add-on XP Atelier agora aparecem sozinhos no GifStrike. O contrário já funcionava.",
		},
		ruRU = {
			"Ваши картинки и GIF из аддона XP Atelier теперь сами появляются в GifStrike. В обратную сторону это уже работало.",
		},
		koKR = {
			"XP Atelier 애드온의 내 이미지와 GIF가 이제 GifStrike에도 자동으로 나타납니다. 반대 방향은 이미 지원되었습니다.",
		},
		zhCN = {
			"你在 XP Atelier 插件中的图片和 GIF 现在会自动出现在 GifStrike 中。反方向早已支持。",
		},
		zhTW = {
			"你在 XP Atelier 插件中的圖片和 GIF 現在會自動出現在 GifStrike 中。反方向早已支援。",
		},
	},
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
