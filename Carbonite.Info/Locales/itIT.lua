if ( GetLocale() ~= "itIT" ) then
	return;
end

local L = LibStub("AceLocale-3.0"):NewLocale("Carbonite.Info", "itIT")
if not L then return end

L["Info Options"] = "Informazioni Opzioni"
L["Lock Info Windows"] = "Blocca Finestra Informazioni"
L["Locks the location of your info windows"] = "Blocca la posizione della tua finestra Informazioni"
L["Info Window Background Color"] = "Colore di Sfondo - Finestra Informazioni"
L["Info Font"] = "Colore Testo - Finestra Informazioni"
L["Sets the font to be used for info windows"] = "Imposta il carattere usato nella Finestra Informazioni"
L["Info Font Size"] = "Dimensione Carattere - Finestra Informazioni"
L["Sets the size of the info font"] = "Imposta la dimensione dei caratteri usati nella Finestra Informazioni"
L["Info Font Spacing"] = "Spazio Testo - Finestra Informazioni"
L["Sets the spacing of the info font"] = "Imposta lo spazio tra i caratteri usati nella Finestra Informazioni"
L["Show Info Windows"] = "Mostra Finestra Informazioni"
L["Toggle Info Windows"] = "Dis/Attiva la Finestra Informazioni"
L["Info Module"] = "Modulo Informazioni"
L["Close"] = "Chiudi"
L["Edit Item"] = "Modifica oggetto"
L["Show"] = "Mostra"
L["New Info Window"] = "Nuova Finestra Informazioni"
L["Delete This Window"] = "Cancella questa Finestra"
L["Options"] = "Opzioni"
L["Info"] = "Informazioni"
L["Edit View"] = "Modifica la Visualizzazione"
L["Stop Edit"] = "Ferma Modifiche"
L["Change Text"] = "Cambia Testo"
L["Delete Info Window"] = "Cancella Finestra Informazioni"
L["Delete"] = "Cancella"
L["Cancel"] = "Annulla"

L["One minute until the Arena"] = "1 (Uno) Minuti all'avvio dell'Arena"
L["Thirty seconds until the Arena"] = "30 (trenta) Secondi all'avvio dell'Arena"
L["Fifteen seconds until the Arena"] = "15 (quindici) Secondi all'avvio dell'Arena"

L["Reset old info data %f"] = "Reset vecchi dati info %f"
L[" begins? in (%d+) "] = " inizio? in (%d+) "
L["(%d+) minutes? until the battle"] = "(%d+) minuti? all'inizio della Battaglia"
L["Info"] = true
L["Info"] = "Info"
-- Kill marker icons (Carbonite map skull/seal markers)


-- Font outline/shadow options
L["Font Outline"] = "Contorno del Carattere"
L["Font Shadow"] = "Ombra del Carattere"
L["Sets the outline style of this font"] = "Imposta lo stile del contorno di questo carattere"
L["Adds a drop shadow to this font"] = "Aggiunge un'ombra a questo carattere"
L["None"] = "Nessuno"
L["Outline"] = "Contorno"
L["Thick Outline"] = "Contorno Spesso"
L["Best"] = "Migliore"
L["Hit"] = "Colpo"
L["Killed"] = "Uccisi"
L["Peak"] = "Picco"
L["Show Combat Graph"] = "Mostra Grafico Combattimento"
L["Time"] = "Tempo"
L["Toggle Combat Graph"] = "Mostra/Nascondi Grafico Combattimento"
L["Total"] = "Totale"
L["crit"] = "critico"
L["hit"] = "colpo"
