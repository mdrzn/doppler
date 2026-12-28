# <a href="https://github.com/mdrzn/doppler/releases"><img align="right" height="20" src="https://img.shields.io/github/downloads/mdrzn/doppler/total?color=2ea44f" alt="Download delle release"></a> <a href="README.it.md" title="Italiano"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ee-1f1f9.png?v8" alt="IT"></a><a href="README.md" title="English"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ec-1f1e7.png?v8" alt="EN"></a>&nbsp; Doppler

Doppler è un gestore dei processi per Windows e WSL 2. Se il server di sviluppo segnala che la porta 3000 è occupata, puoi risalire al processo che la usa, vedere dove è in esecuzione e aprire la sessione di sviluppo che lo ha avviato.

L'interfaccia nativa di Windows e il probe Linux sono scritti in [Blood](https://github.com/anomalyco/blood).

**[Scarica per Windows x64](https://github.com/mdrzn/doppler/releases/download/v0.3.1/Doppler-0.3.1-windows-x64.zip)** · [Note di rilascio e file](https://github.com/mdrzn/doppler/releases/tag/v0.3.1)

![Un processo Windows e otto alberi di agenti WSL ordinati per memoria, con le loro porte di ascolto](docs/agents.png)

*Gli screenshot mostrano l’interfaccia nativa di Windows con dati di esempio sui processi.*

## Esegui Doppler 0.3.1

Estrai tutto lo ZIP su un disco locale e avvia `Doppler.exe` con il tuo normale account utente. Lascia `doppler-probe` accanto all’eseguibile. Il monitoraggio di Windows funziona anche da solo.

Il build portabile è stato testato su Windows 11 x64 e utilizza il runtime Microsoft Visual C++ x64. Il probe Linux richiede x86-64, glibc 2.34 o versioni successive e montaggi standard di unità WSL come `/mnt/c`.

Apri la tua distribuzione WSL abituale. Doppler chiede a WSL le distribuzioni versione 2 in esecuzione e avvia un breve probe come utente Linux predefinito in ciascuna. Il polling può mantenere attiva una distribuzione. Se chiudi una tra scoperta e lancio del probe, WSL potrebbe riavviarla. Disattiva **Monitora WSL 2** nelle Impostazioni prima di chiudere una distribuzione se questo è importante.

## Trova un server di sviluppo

1. Apri le **Porte TCP** con **Ctrl+7**, premi **Ctrl+F**, poi digita `3000`. Windows e WSL possono avere proprietari diversi per la stessa porta. Controlla l'ambiente e l'indirizzo legato.
2. Seleziona una riga per ispezionare il processo. Usa **Esc** per tornare alla stessa ricerca. **Ctrl+C** su un ascoltatore evidenziato copia l'indirizzo e la porta.
3. Seleziona il nome dell'agente nella colonna **Agente** per vedere il suo albero di processi. In finestre più strette, apri il processo e scegli **Vai alla sessione agente** dal menu contestuale.
4. Scegli **Attività → A sinistra in esecuzione** per controllare i processi che hanno sopravvissuto al loro genitore. Alcuni servizi di background lo fanno intenzionalmente.

![Ascoltatori TCP con proprietari Windows e WSL, progetti e indirizzi legati](docs/ports.png)

**TCP ports** elenca le porte IPv4 e IPv6 in ascolto che l’utente corrente può associare a un processo. I permessi, i namespace di rete e i limiti di campionamento possono nasconderne alcune. Per gli indirizzi di loopback o wildcard, la freccia prova ad aprire l’indirizzo di loopback di Windows via HTTP nel browser predefinito. Usala solo per server web conosciuti. Doppler non verifica il protocollo o l’inoltro delle porte di WSL.

### Segui un agente o un progetto

**Sessioni agenti** raggruppa un agente riconosciuto e i suoi discendenti sotto l'agente più esterno in ogni albero di processo. Doppler riconosce `codex`, `claude`, `opencode`, `aider`, `gemini`, `copilot`, `cursor-agent` e `goose`, inclusi eseguibili Windows. Questi gruppi descrivono processi OS. Un singolo processo può servire più chat, e un launcher generico come `node` può nascondere il nome dell'agente.

**Progetti** raggruppa compiti WSL per worktree Git. L'indagine cammina verso l'alto da ogni directory di lavoro leggibile cercando un file o una directory `.git`. Segna la cartella e un identificatore di worktree. I figli possono ereditare il progetto del genitore. Due check-out con lo stesso nome della cartella possono apparire separatamente. Seleziona un progetto o un agente per vedere i suoi processi, poi clicca sul totale delle porte per restringere la vista TCP.

![Un processo Node nell'albero agente selezionato con la sua cronologia risorse, genitore e porta](docs/inspect.png)

### Indaga un picco

In **Performance**, clicca su un punto sulla CPU, memoria, memoria WSL o GPU. **Invio** apre il campione più alto nell'intervallo visibile. Il pannello mantiene i valori registrati mentre continua la monitoraggio. Alterna tra le due classifiche, poi scegli **Ispeziona** accanto a un processo che è ancora attivo.

![Un picco CPU con i valori di processo più alti registrati in quel momento](docs/timeline.png)

**Attività** registra avviamenti osservati, uscite, nuovi ascoltatori TCP rilevati e figli che sopravvivono a un genitore precedentemente osservato. Apri un compito uscito per vedere i suoi ultimi valori campionati. L'ora dell'evento è quando Doppler ha osservato il cambiamento. Il polling può perdere processi brevi e scatti. L'app mantiene fino a 384 eventi e 128 figli sopravvissuti in memoria.

### Trova processi usando un file

Premi **Ctrl+O** e seleziona un file locale. Doppler chiede [Windows Restart Manager](https://learn.microsoft.com/en-us/windows/win32/api/restartmanager/nf-restartmanager-rmgetlist) alle applicazioni che lo stanno utilizzando e corrisponde i risultati in base al PID e all'orario di creazione. Seleziona una corrispondenza per ispezionarla. Windows può omettere gli utenti dei file. La ricerca esclude le unità mappate, i collegamenti, i puntatori a directory, i segnaposto cloud e percorsi con 260 caratteri UTF-16 o più. Non chiude mai un handle di file in un altro processo.

Per uno script di build, passa un percorso locale assoluto a `--file-users`. Questa ricerca salta WSL e restituisce un oggetto JSON con `users` e `error`. Un proprietario segnalato senza PID live corrispondente e orario di creazione ha `live` impostato su false e un nome vuoto. Una lista vuota non può garantire che il file sia sbloccato. Gli argomenti della riga di comando possono apparire nella cronologia della shell.

```powershell
$owners = .\Doppler.exe --file-users 'C:\build\app.dll' | ConvertFrom-Json
if ($owners.error) { throw $owners.error }
$owners.users | Format-Table name, pid, live
```

## Lavora con l'elenco dei processi

Seleziona **Opzioni visualizzazione → Scegli colonne** per salvare un layout personalizzato. Il nome del processo rimane visibile. Undici campi opzionali includono genitore, thread, GPU, VRAM e porte TCP. Fai clic su un'intestazione per ordinare e fai clic di nuovo per invertire. La barra laterale restringe i risultati a Windows, WSL o una distribuzione.

* **Albero dei processi** raggruppa i figli sotto i genitori in ciascun ambiente. Usa la freccia per comprimere un ramo. Una ricerca testuale appiattisce temporaneamente l'albero.
* **Applicazioni** somma CPU, memoria e I/O per nome di eseguibile in ciascun ambiente. Un `≥` indica una totale parziale di I/O. Passa il mouse sopra la riga per verificare la copertura. Percorsi diversi possono condividere un nome di eseguibile. I nomi di Windows ignorano il caso ASCII.
* **Dettagli processo** segue il processo selezionato mentre le righe si riordinano. Fai clic sul PID o sul percorso dell'eseguibile per copiarlo. Fai clic con il tasto destro su una riga per vedere le sue azioni. Puoi fissare fino a otto processi in esecuzione per la sessione corrente. Finestre più alte mostrano più fissaggi.

Terminare un processo può causare la perdita del lavoro non salvato. Doppler chiede conferma e ricontrolla l’ora di avvio. Su Windows verifica la sessione di accesso ed esclude i processi protetti, critici o con privilegi elevati prima di forzare la chiusura. Su Linux richiede lo stesso utente senza privilegi e invia SIGTERM tramite pidfd. Il processo può gestire il segnale o ignorarlo.

### Cerca

Con **Ctrl+L**, inserisci un filtro e modificalo. Unisci termini con il nome del processo, l'ambiente o la cartella Git. I numeri semplici possono corrispondere a parte di un PID nei Processi. Nelle porte TCP, un numero da solo seleziona la porta esatta.

| Query | Matches |
| --- | --- |
| `port:5173` | Processi in ascolto sulla porta 5173 |
| `os:wsl has:port` | Processi WSL con una porta TCP nota in ascolto |
| `project:server mem>500mb` | Processi nelle cartelle Git corrispondenti che usano più di 500 MiB |
| `gpu>1% vram>=1gb` | Processi Windows sopra entrambe le soglie grafiche |
| `os:windows io>=1mb` | Processi Windows che trasferiscono almeno 1 MiB/s |
| `chrome mem>500mb cpu>1%` | Processi Chrome sopra entrambe le soglie |
| `pid:1234` o `ppid:1234` | Un PID specifico o i suoi figli |

Usa `>`, `>=`, `<` o `<=` e un punto decimale. CPU e GPU usano percentuali. Memoria, VRAM e I/O accettano KiB, MiB e GiB, con MiB come predefinito. KB, MB e GB usano anche potenze di 1024. Mantieni ogni filtro unito senza spazi interni. Le letture mancanti non corrispondono a una soglia. Activity usa la ricerca in testo semplice.

### Tastiera

Premi **Ctrl+Shift+P** e digita parte di un comando, come `sort vram`, `file` o `gpu history`.

![Ricerca comandi con scorciatoie per pagina, strumento e vista](docs/commands.png)

| Scorciatoia | Azione |
| --- | --- |
| Ctrl+1 / 2 / 3 / 4 | Processi, Prestazioni, Sessioni Agent, Containeri |
| Ctrl+5 / 6 / 7 / 8 | Impostazioni, Progetti, Porte TCP, Attività |
| Ctrl+F o Ctrl+K | Focus search |
| Ctrl+O / Ctrl+L | Cerca un file o inserisci un filtro |
| Esc | Chiudi, torna alla vista precedente o cancella un filtro |
| ↑ / ↓, Home / End, PgUp / PgDn | Sposta la selezione |
| ← / → | Riduci o espandi un ramo, cambia i grafici o passa tra le schede |
| Invio | Apri l'elemento evidenziato, ispeziona un picco o attiva un controllo focalizzato |
| Ctrl+C / Ctrl+D | Copia il PID selezionato o attiva la sua pin fuori dalla ricerca |
| Shift+F10 | Apri il menu del processo selezionato |
| Tab / Shift+Tab | Sposta il focus tra i controlli |
| Spazio / F5 | Metti in pausa o riprendi il monitoraggio, oppure richiedi nuovi campioni |
| Cancella | Chiedi conferma prima di terminare il compito selezionato |
| F1 | Mostra le scorciatoie da tastiera |

## PowerShell

Piping l'output perché la build Windows utilizza il sottosistema GUI. Questi comandi raccolgono nuovi campioni indipendentemente dalla finestra desktop e dalle sue impostazioni.

```powershell
$report = .\Doppler.exe --json --query 'port:3000' | ConvertFrom-Json
$report.sessions | Format-Table environment, name, root_pid, project, pids, ports
$report.sources | ForEach-Object {
    $environment = $_.name
    if ($_.error) { Write-Warning $_.error }
    $_.rows | Select-Object @{n='Environment';e={$environment}}, name, pid, ppid, memory
}

$gpu = .\Doppler.exe --json --windows-only --query 'gpu>1%' | ConvertFrom-Json
$gpu.sources[0].rows | Sort-Object gpu -Descending | Format-Table name, pid, gpu, vram
```

Ometti `--query` per includere tutti i processi. Usa `--windows-only` per saltare la scoperta WSL. I filtri invalidi restituiscono un codice di uscita non nullo. Il report include `sources`, `performance`, `sessions` e `projects`. I contatori a livello di sorgente coprono l'intero ambiente. Totali di gruppo, PIDs e porte coprono i processi corrispondenti. Una sessione può identificare una radice esterna al filtro. I gruppi di progetto non hanno una singola radice e usano lo zero per il PID della radice e lo stamp.

I valori di memoria sono in byte. Le righe dei campi `io_read` e `io_write` sono byte al secondo. Letture I/O indisponibili, GPU e VRAM usano `-1`. Preserva la precisione intera completa degli stamp dei processi e degli ID di progetto. Rivista il report prima di condividerlo perché può contenere nomi di processo, nomi di progetto e indirizzi vincolati.

## Interpretazione dei numeri

* La memoria per processo su Windows è l'insieme di lavoro. Linux riporta la memoria residente da `/proc`. Le pagine condivise possono apparire più volte. La memoria fisica di Windows include già la memoria utilizzata dalla macchina virtuale WSL. Le barre blu della riga sono relative al valore di memoria più grande nella lista filtrata.
* Le percentuali CPU usano la capacità dell'host o del guest. Windows confronta campioni consecutivi. La probe Linux misura un intervallo di 150 ms e interroga al massimo una volta ogni due secondi. I campioni possono arrivare a tempi diversi.
* Ogni sparkline CPU usa la propria scala verticale. Doppler mantiene fino a 24 campioni per processo accessibile per i primi 8.192 compiti tracciati in ciascun ambiente. Il processo selezionato può accumulare fino a 60 campioni. La cronologia viene mantenuta nella memoria e scartata quando l'app si chiude.
* **I/O** aggiunge le velocità di trasferimento di lettura e scrittura. Windows usa [contatori I/O del processo](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-io_counters). Linux usa [rchar e wchar](https://man7.org/linux/man-pages/man5/proc_pid_io.5.html), che possono includere contatori da figli a cui il genitore ha aspettato. I trasferimenti possono includere hit di cache, pipe e altre attività non disco. **Disco** in Performance misura i dischi fisici separatamente. Alcuni kernel WSL omettono `/proc/<pid>/io`. Doppler mostra un trattino per letture indisponibili.
* **Performance** conserva fino a 60 letture per serie. Scegli 15, 30 o 60 campioni, poi passa il mouse sopra per vedere una lettura e la sua età rispetto al campione più recente. I punti sono spaziati dal numero di campione. La memoria WSL e il guest CPU provengono dalla prima distribuzione con contatori validi. Il grafico della rete somma le interfacce Windows, incluse quelle virtuali. GPU mostra il motore più affollato. Le figure per processo GPU possono riferirsi a motori diversi e non possono essere sommate. VRAM è la memoria dedicata GPU. Il supporto driver e i permessi influenzano la copertura. Ogni classifica conserva fino a otto processi leggibili con letture positive per campione.
* **Settings** controlla la velocità di aggiornamento, sempre sopra, minimizza all’area di notifica, campionamento WSL e un avviso di memoria al 90%. L'avviso si resettata sotto l'85%.

## Vista Docker opzionale

**Containers** interroga il named pipe Windows locale attraverso il CLI di Docker Desktop. Imposta `DOPPLER_DOCKER_EXE` a un percorso assoluto che finisce con `docker.exe` per un'installazione personalizzata. Clicca su un contenitore per visualizzare i log recenti, avviarlo o fermarlo. Le modifiche richiedono una conferma. Questa versione è stata testata con un CLI sostitutivo e ha ancora bisogno di verifica con un motore Docker in esecuzione.

## Compilazione dai sorgenti

Usa Blood 0.0.24 con i suoi strumenti di costruzione nativi sia su Windows che WSL. Clona il repository su una partizione locale Windows. Da PowerShell nella radice del repository, esegui

```powershell
.\tools\build.ps1 -Distribution Ubuntu
.\tests\smoke.ps1 -Distribution Ubuntu -ExpectedVersion 0.3.1
.\tests\file-users.ps1
.\tools\pack.ps1 -Version 0.3.1
```

Ometti `-Distribution` per costruire con la distribuzione predefinita. Per usare un binario Linux esistente, passa `-ProbeFile path\to\doppler-probe` invece. Su Linux, `bash tools/build-linux.sh` costruisce il probe separatamente. I file finiti vanno in `dist`. Esegui `blood test` e `blood lint` dalla radice del repository su ogni piattaforma.

Da WSL, esegui `python3 tests/wsl-session.py /mnt/c/path/to/dist/Doppler.exe` per testare un listener TCP locale reale, un processo genitore e la scoperta di Git worktree attraverso il binario Windows. Questo controllo richiede Python 3 e Git. Gli script CI verificano gli archivi Blood, testano entrambe le piattaforme separatamente e controllano lo ZIP estratto.

Il pacchetto `desktop` disegna una finestra Win32 nativa con GDI e GDI+. Il campionamento Windows gira su un thread separato da WSL e Docker. Solo il thread UI disegna. Le icone Windows provengono da risorse incorporate su partizioni locali fisse quando disponibili. Il pacchetto `host` legge i contatori Windows e chiama i client WSL e Docker. Il pacchetto `probe` legge Linux procfs. Entrambi gli esecutivi condividono lo schema del processo in `model`.

### Misurare le prestazioni di una build

Dalla radice del repository, esegui `.\tests\measure.ps1 -Folder .\dist` in un nuovo processo PowerShell. Questo apre un'istanza separata fuori dallo schermo con un percorso delle impostazioni fresco, un'area client di 1.800 × 1.150 pixel e l'intervallo di aggiornamento predefinito di due secondi. Campiona il processo Windows GUI per 60 secondi dopo un riscaldamento di 12 secondi. I dati escludono WSL e i processi figli. L'utilizzo della CPU è relativo a un processore logico.

Passa `-MessageBatches 60 -Warmup 8` per far eseguire 6.000 messaggi WM_NULL sincroni invece dell'esecuzione fissa di durata. Questo misura quanto velocemente il thread UI gestisce un messaggio. Lo script riporta la sua durata effettiva, inclusi i ritardi del scheduler. Confronta le build con le stesse distribuzioni attive e carichi di lavoro simili.

Usa `-Exercise -Seconds 600` per una prova di resistenza separata. Cicla attraverso cambiamenti di pagina, navigazione con tastiera, pause e tre dimensioni della finestra, poi controlla se la finestra risponde ai messaggi. Mira solo l'istanza lanciata dallo script.

## Rimozione e licenza

Chiudi l'applicazione e elimina la sua cartella. Per cancellare le preferenze salvate, rimuovi `%LOCALAPPDATA%\Doppler\settings.json`. Doppler non crea un servizio, un'entrata di avvio o un compito pianificato.

[MIT](LICENSE) © 2026 mdrzn. Vedi la [licenza Blood](BLOOD-LICENSE.txt) e le [notifiche dei componenti terzi](THIRD-PARTY-NOTICES.md) per i componenti inclusi.
