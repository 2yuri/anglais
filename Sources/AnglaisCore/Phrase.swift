import Foundation

/// Every phrase of the interface, in the order of `Phrase.languages`.
public enum Phrase: CaseIterable, Sendable {
    public static let languages = ["pt", "en", "es", "fr", "de", "it"]
    /// Set at launch and from the settings; the interface is only built on the main thread.
    nonisolated(unsafe) public static var language = "en"

    case fix, rewrite, translate, close, reviewing, rewriting, translating, noErrors, noChanges, error, improvement, errors, improvements, remove, accept, ignore, acceptAll, apply, copy, copied, copyCorrected, replaceText, readOnly, automatic, retry, openSettings, textChanged, partlyReplaced, wordRefused, openApp, suggestion, translateTo, translateToHelp, missingKey, missingKeyHelp, badKey, badKeyHelp, noCredit, noCreditHelp, busy, busyHelp, offline, offlineHelp, tooLong, tooLongHelp, serverError, serverErrorHelp, incomplete, incompleteHelp, noText, noTextHelp, sameLanguage, sameLanguageHelp, settings, quit, accessibility, accessibilityHelp, allow, openAIKey, keyEndsIn, change, pasteKey, save, cancel, keyPrefix, keyNotSaved, iconOnSelect, iconOnSelectHelp, iconOnType, iconOnTypeHelp, highlight, highlightHelp, openAtLogin, openAtLoginHelp, appLanguage, appLanguageHelp, blockedApps, blockedAppsHelp, blockIn, add, otherApp, removeApp, offForAWhile, offInAppForAWhile, offUntil, turnOn, iconHint

    public var text: String { versions[Self.languages.firstIndex(of: Self.language) ?? 1] }

    public func text(_ values: CVarArg...) -> String { String(format: text, arguments: values) }

    /// The best match for the Mac's own languages, or English.
    public static var systemLanguage: String {
        Locale.preferredLanguages.lazy.map { String($0.prefix(2)) }.first(where: languages.contains) ?? "en"
    }

    var versions: [String] {
        switch self {
        case .fix: ["Corrigir", "Fix", "Corregir", "Corriger", "Korrigieren", "Correggi"]
        case .rewrite: ["Reescrever", "Rewrite", "Reescribir", "Réécrire", "Umschreiben", "Riscrivi"]
        case .translate: ["Traduzir", "Translate", "Traducir", "Traduire", "Übersetzen", "Traduci"]
        case .close: ["Fechar", "Close", "Cerrar", "Fermer", "Schließen", "Chiudi"]
        case .reviewing: ["Revisando o texto…", "Reviewing the text…", "Revisando el texto…", "Relecture du texte…", "Text wird geprüft…", "Revisione del testo…"]
        case .rewriting: ["Reescrevendo…", "Rewriting…", "Reescribiendo…", "Réécriture…", "Wird umgeschrieben…", "Riscrittura…"]
        case .translating: ["Traduzindo…", "Translating…", "Traduciendo…", "Traduction…", "Wird übersetzt…", "Traduzione…"]
        case .noErrors: ["Nenhum erro encontrado.", "No mistakes found.", "No se encontraron errores.", "Aucune erreur trouvée.", "Keine Fehler gefunden.", "Nessun errore trovato."]
        case .noChanges: ["Nenhuma mudança aplicada.", "No changes applied.", "No se aplicaron cambios.", "Aucune modification appliquée.", "Keine Änderungen übernommen.", "Nessuna modifica applicata."]
        case .error: ["Erro", "Mistake", "Error", "Erreur", "Fehler", "Errore"]
        case .improvement: ["Melhoria", "Improvement", "Mejora", "Amélioration", "Verbesserung", "Miglioramento"]
        case .errors: ["erros", "mistakes", "errores", "erreurs", "Fehler", "errori"]
        case .improvements: ["melhorias", "improvements", "mejoras", "améliorations", "Verbesserungen", "miglioramenti"]
        case .remove: ["remover", "remove", "eliminar", "supprimer", "entfernen", "rimuovi"]
        case .accept: ["Aceitar", "Accept", "Aceptar", "Accepter", "Annehmen", "Accetta"]
        case .ignore: ["Ignorar", "Ignore", "Ignorar", "Ignorer", "Ignorieren", "Ignora"]
        case .acceptAll: ["Aceitar tudo", "Accept all", "Aceptar todo", "Tout accepter", "Alle annehmen", "Accetta tutto"]
        case .apply: ["Aplicar %@", "Apply %@", "Aplicar %@", "Appliquer %@", "%@ anwenden", "Applica %@"]
        case .copy: ["Copiar", "Copy", "Copiar", "Copier", "Kopieren", "Copia"]
        case .copied: ["Copiado", "Copied", "Copiado", "Copié", "Kopiert", "Copiato"]
        case .copyCorrected: ["Copiar corrigido", "Copy corrected", "Copiar corregido", "Copier corrigé", "Korrigiert kopieren", "Copia corretto"]
        case .replaceText: ["Substituir texto", "Replace text", "Reemplazar texto", "Remplacer le texte", "Text ersetzen", "Sostituisci testo"]
        case .readOnly: ["Não dá para escrever aqui. Copie e cole onde quiser.", "You can’t type here. Copy it and paste it where you like.", "Aquí no se puede escribir. Copia y pega donde quieras.", "Impossible d’écrire ici. Copiez et collez où vous voulez.", "Hier kann man nicht schreiben. Kopieren und woanders einfügen.", "Qui non si può scrivere. Copia e incolla dove vuoi."]
        case .automatic: ["Automático", "Automatic", "Automático", "Automatique", "Automatisch", "Automatico"]
        case .retry: ["Tentar de novo", "Try again", "Reintentar", "Réessayer", "Erneut versuchen", "Riprova"]
        case .openSettings: ["Abrir ajustes", "Open settings", "Abrir ajustes", "Ouvrir les réglages", "Einstellungen öffnen", "Apri impostazioni"]
        case .textChanged: ["O texto mudou. Use Copiar.", "The text changed. Use Copy.", "El texto cambió. Usa Copiar.", "Le texte a changé. Utilisez Copier.", "Text geändert. Bitte kopieren.", "Il testo è cambiato. Usa Copia."]
        case .partlyReplaced: ["Só parte foi trocada. Confira.", "Only part was replaced. Check it.", "Solo cambió una parte. Revísalo.", "Remplacement partiel. Vérifiez.", "Nur teilweise ersetzt. Bitte prüfen.", "Sostituito solo in parte. Controlla."]
        case .wordRefused: ["Este app não deixou trocar só a palavra.", "This app didn’t allow changing just the word.", "Esta app no permitió cambiar solo la palabra.", "Cette app n’a pas permis de changer ce seul mot.", "Diese App ließ das einzelne Wort nicht ändern.", "Questa app non permette di cambiare solo la parola."]
        case .openApp: ["Abrir anglais", "Open anglais", "Abrir anglais", "Ouvrir anglais", "anglais öffnen", "Apri anglais"]
        case .suggestion: ["%@, sugestão: %@", "%@, suggestion: %@", "%@, sugerencia: %@", "%@, suggestion : %@", "%@, Vorschlag: %@", "%@, suggerimento: %@"]
        case .translateTo: ["Traduzir para", "Translate to", "Traducir al", "Traduire en", "Übersetzen in", "Traduci in"]
        case .translateToHelp: ["Idioma usado ao abrir a tradução", "Used when you open Translate", "Idioma de la traducción", "Langue de la traduction", "Sprache der Übersetzung", "Lingua della traduzione"]
        case .missingKey: ["Falta a chave da OpenAI", "OpenAI key missing", "Falta la clave de OpenAI", "Clé OpenAI manquante", "OpenAI-Schlüssel fehlt", "Manca la chiave OpenAI"]
        case .missingKeyHelp: ["Cole sua chave da API nos ajustes para começar.", "Paste your API key in Settings to start.", "Pega tu clave de API en los ajustes para empezar.", "Collez votre clé API dans les réglages pour commencer.", "Füge deinen API-Schlüssel in den Einstellungen ein.", "Incolla la tua chiave API nelle impostazioni per iniziare."]
        case .badKey: ["A OpenAI recusou a chave", "OpenAI rejected the key", "OpenAI rechazó la clave", "OpenAI a refusé la clé", "OpenAI hat den Schlüssel abgelehnt", "OpenAI ha rifiutato la chiave"]
        case .badKeyHelp: ["Confira a chave da API nos ajustes e tente de novo. Seu texto não foi alterado.", "Check the API key in Settings and try again. Your text was not changed.", "Revisa la clave de API en los ajustes e inténtalo de nuevo. Tu texto no cambió.", "Vérifiez la clé API dans les réglages et réessayez. Votre texte n’a pas été modifié.", "Prüfe den API-Schlüssel in den Einstellungen und versuche es erneut. Dein Text wurde nicht geändert.", "Controlla la chiave API nelle impostazioni e riprova. Il testo non è stato modificato."]
        case .noCredit: ["Sem créditos na OpenAI", "No OpenAI credit left", "Sin crédito en OpenAI", "Plus de crédit OpenAI", "Kein OpenAI-Guthaben", "Credito OpenAI esaurito"]
        case .noCreditHelp: ["Adicione créditos na sua conta da OpenAI e tente de novo.", "Add credit to your OpenAI account and try again.", "Añade crédito a tu cuenta de OpenAI e inténtalo de nuevo.", "Ajoutez du crédit à votre compte OpenAI et réessayez.", "Lade dein OpenAI-Konto auf und versuche es erneut.", "Aggiungi credito al tuo account OpenAI e riprova."]
        case .busy: ["Muitas chamadas seguidas", "Too many requests", "Demasiadas solicitudes", "Trop de requêtes", "Zu viele Anfragen", "Troppe richieste"]
        case .busyHelp: ["Espere alguns segundos e tente de novo.", "Wait a few seconds and try again.", "Espera unos segundos e inténtalo de nuevo.", "Attendez quelques secondes et réessayez.", "Warte ein paar Sekunden und versuche es erneut.", "Aspetta qualche secondo e riprova."]
        case .offline: ["Sem conexão com a OpenAI", "Can’t reach OpenAI", "Sin conexión con OpenAI", "Connexion à OpenAI impossible", "Keine Verbindung zu OpenAI", "Nessuna connessione a OpenAI"]
        case .offlineHelp: ["Confira sua internet e tente de novo.", "Check your internet connection and try again.", "Revisa tu conexión a internet e inténtalo de nuevo.", "Vérifiez votre connexion internet et réessayez.", "Prüfe deine Internetverbindung und versuche es erneut.", "Controlla la connessione a internet e riprova."]
        case .tooLong: ["Texto longo demais", "Text too long", "Texto demasiado largo", "Texte trop long", "Text zu lang", "Testo troppo lungo"]
        case .tooLongHelp: ["Selecione até 12 mil caracteres por vez.", "Select up to 12,000 characters at a time.", "Selecciona hasta 12 000 caracteres por vez.", "Sélectionnez jusqu’à 12 000 caractères à la fois.", "Wähle höchstens 12.000 Zeichen auf einmal aus.", "Seleziona fino a 12.000 caratteri alla volta."]
        case .serverError: ["A OpenAI respondeu com erro %@", "OpenAI returned error %@", "OpenAI respondió con el error %@", "OpenAI a renvoyé l’erreur %@", "OpenAI meldet Fehler %@", "OpenAI ha risposto con l’errore %@"]
        case .serverErrorHelp: ["Tente de novo em instantes. Seu texto não foi alterado.", "Try again in a moment. Your text was not changed.", "Inténtalo de nuevo en un momento. Tu texto no cambió.", "Réessayez dans un instant. Votre texte n’a pas été modifié.", "Versuche es gleich noch einmal. Dein Text wurde nicht geändert.", "Riprova tra poco. Il testo non è stato modificato."]
        case .incomplete: ["A resposta veio incompleta", "The answer was incomplete", "La respuesta llegó incompleta", "Réponse incomplète", "Antwort unvollständig", "Risposta incompleta"]
        case .incompleteHelp: ["Tente de novo. Seu texto não foi alterado.", "Try again. Your text was not changed.", "Inténtalo de nuevo. Tu texto no cambió.", "Réessayez. Votre texte n’a pas été modifié.", "Versuche es erneut. Dein Text wurde nicht geändert.", "Riprova. Il testo non è stato modificato."]
        case .noText: ["Não consegui ler o texto", "Couldn’t read the text", "No pude leer el texto", "Impossible de lire le texte", "Text konnte nicht gelesen werden", "Impossibile leggere il testo"]
        case .noTextHelp: ["Este app não deixou copiar a seleção. Selecione de novo e tente outra vez.", "This app didn’t allow copying the selection. Select it again and retry.", "Esta app no permitió copiar la selección. Selecciónala de nuevo y reintenta.", "Cette app n’a pas permis de copier la sélection. Sélectionnez à nouveau et réessayez.", "Diese App ließ die Auswahl nicht kopieren. Wähle den Text erneut aus.", "Questa app non permette di copiare la selezione. Selezionala di nuovo e riprova."]
        case .sameLanguage: ["O texto já está neste idioma: %@", "The text is already in %@", "El texto ya está en este idioma: %@", "Le texte est déjà dans cette langue : %@", "Der Text ist schon in dieser Sprache: %@", "Il testo è già in questa lingua: %@"]
        case .sameLanguageHelp: ["Escolha outro idioma para traduzir.", "Pick another language to translate into.", "Elige otro idioma para traducir.", "Choisissez une autre langue.", "Wähle eine andere Sprache.", "Scegli un’altra lingua."]
        case .settings: ["Ajustes", "Settings", "Ajustes", "Réglages", "Einstellungen", "Impostazioni"]
        case .quit: ["Sair do anglais", "Quit anglais", "Salir de anglais", "Quitter anglais", "anglais beenden", "Esci da anglais"]
        case .accessibility: ["Acessibilidade", "Accessibility", "Accesibilidad", "Accessibilité", "Bedienungshilfen", "Accessibilità"]
        case .accessibilityHelp: ["Permite ler e substituir o texto selecionado", "Lets anglais read and replace selected text", "Permite leer y reemplazar el texto seleccionado", "Permet de lire et remplacer le texte sélectionné", "Erlaubt, ausgewählten Text zu lesen und zu ersetzen", "Permette di leggere e sostituire il testo selezionato"]
        case .allow: ["Liberar", "Allow", "Permitir", "Autoriser", "Erlauben", "Consenti"]
        case .openAIKey: ["Chave da OpenAI", "OpenAI key", "Clave de OpenAI", "Clé OpenAI", "OpenAI-Schlüssel", "Chiave OpenAI"]
        case .keyEndsIn: ["Termina em %@, guardada nas Chaves do macOS", "Ends in %@, kept in the macOS Keychain", "Termina en %@, guardada en el Llavero de macOS", "Se termine par %@, dans le Trousseau macOS", "Endet auf %@, im macOS-Schlüsselbund", "Finisce con %@, nel Portachiavi di macOS"]
        case .change: ["Trocar", "Change", "Cambiar", "Modifier", "Ändern", "Cambia"]
        case .pasteKey: ["Cole a chave (sk-…)", "Paste the key (sk-…)", "Pega la clave (sk-…)", "Collez la clé (sk-…)", "Schlüssel einfügen (sk-…)", "Incolla la chiave (sk-…)"]
        case .save: ["Salvar", "Save", "Guardar", "Enregistrer", "Sichern", "Salva"]
        case .cancel: ["Cancelar", "Cancel", "Cancelar", "Annuler", "Abbrechen", "Annulla"]
        case .keyPrefix: ["A chave da OpenAI começa com sk-", "OpenAI keys start with sk-", "La clave de OpenAI empieza por sk-", "La clé OpenAI commence par sk-", "OpenAI-Schlüssel beginnen mit sk-", "La chiave OpenAI inizia con sk-"]
        case .keyNotSaved: ["Não foi possível guardar a chave", "Couldn’t save the key", "No se pudo guardar la clave", "Impossible d’enregistrer la clé", "Schlüssel konnte nicht gesichert werden", "Impossibile salvare la chiave"]
        case .iconOnSelect: ["Mostrar ícone ao selecionar", "Show icon when selecting", "Mostrar icono al seleccionar", "Icône à la sélection", "Symbol beim Auswählen", "Mostra icona alla selezione"]
        case .iconOnSelectHelp: ["O texto só é enviado quando você clica", "Text is only sent when you click", "El texto solo se envía cuando haces clic", "Le texte n’est envoyé que si vous cliquez", "Text wird erst beim Klicken gesendet", "Il testo viene inviato solo quando fai clic"]
        case .iconOnType: ["Mostrar ícone ao digitar", "Show icon when typing", "Mostrar icono al escribir", "Icône pendant la saisie", "Symbol beim Schreiben", "Mostra icona mentre scrivi"]
        case .iconOnTypeHelp: ["Aparece no fim do texto quando você para", "Appears after the text when you pause", "Aparece al final del texto cuando paras", "Apparaît après le texte quand vous arrêtez", "Erscheint nach dem Text, wenn du pausierst", "Appare dopo il testo quando ti fermi"]
        case .highlight: ["Grifar enquanto digito", "Underline as I type", "Subrayar mientras escribo", "Souligner pendant la saisie", "Beim Schreiben unterstreichen", "Sottolinea mentre scrivo"]
        case .highlightHelp: ["Envia à OpenAI o texto do campo em uso", "Sends the text of the field in use to OpenAI", "Envía a OpenAI el texto del campo en uso", "Envoie à OpenAI le texte du champ utilisé", "Sendet den Text des aktiven Felds an OpenAI", "Invia a OpenAI il testo del campo in uso"]
        case .openAtLogin: ["Abrir ao iniciar o Mac", "Open at login", "Abrir al iniciar el Mac", "Ouvrir au démarrage", "Beim Anmelden öffnen", "Apri all’avvio del Mac"]
        case .openAtLoginHelp: ["Fica na barra de menus", "Stays in the menu bar", "Se queda en la barra de menús", "Reste dans la barre des menus", "Bleibt in der Menüleiste", "Resta nella barra dei menu"]
        case .appLanguage: ["Idioma do app", "App language", "Idioma de la app", "Langue de l’app", "App-Sprache", "Lingua dell’app"]
        case .appLanguageHelp: ["Vale também para as explicações dos erros", "Also used to explain mistakes", "También para las explicaciones de los errores", "Aussi pour les explications des erreurs", "Auch für die Erklärungen der Fehler", "Anche per le spiegazioni degli errori"]
        case .blockedApps: ["Não usar em", "Don’t use in", "No usar en", "Ne pas utiliser dans", "Nicht verwenden in", "Non usare in"]
        case .blockedAppsHelp: ["O anglais fica desligado nestes apps", "anglais stays off in these apps", "anglais queda apagado en estas apps", "anglais reste désactivé dans ces apps", "anglais bleibt in diesen Apps aus", "anglais resta spento in queste app"]
        case .blockIn: ["Desativar em %@", "Turn off in %@", "Desactivar en %@", "Désactiver dans %@", "In %@ ausschalten", "Disattiva in %@"]
        case .add: ["Adicionar", "Add", "Añadir", "Ajouter", "Hinzufügen", "Aggiungi"]
        case .otherApp: ["Outro app…", "Another app…", "Otra app…", "Autre app…", "Andere App…", "Altra app…"]
        case .removeApp: ["Remover %@", "Remove %@", "Quitar %@", "Retirer %@", "%@ entfernen", "Rimuovi %@"]
        case .offForAWhile: ["Desativar por 30 minutos", "Turn off for 30 minutes", "Desactivar 30 minutos", "Désactiver pendant 30 minutes", "30 Minuten ausschalten", "Disattiva per 30 minuti"]
        case .offInAppForAWhile: ["Desativar em %@ por 30 minutos", "Turn off in %@ for 30 minutes", "Desactivar en %@ 30 minutos", "Désactiver dans %@ pendant 30 minutes", "In %@ 30 Minuten ausschalten", "Disattiva in %@ per 30 minuti"]
        case .offUntil: ["Desativado até %@", "Off until %@", "Desactivado hasta las %@", "Désactivé jusqu’à %@", "Ausgeschaltet bis %@", "Disattivato fino alle %@"]
        case .turnOn: ["Reativar agora", "Turn back on", "Reactivar ahora", "Réactiver maintenant", "Wieder einschalten", "Riattiva ora"]
        case .iconHint: ["Botão direito para desativar", "Right-click to turn off", "Clic derecho para desactivar", "Clic droit pour désactiver", "Rechtsklick zum Ausschalten", "Clic destro per disattivare"]
        }
    }
}
