<div align="center">

<img src="immagini/copertina.png" alt="Riquadri" width="100%">

# 🪟 Riquadri

**Widget dal vivo sulla scrivania del Mac: Claude, risorse, Internet e batteria, sempre aggiornati e quasi a consumo zero.**

![Versione](https://img.shields.io/badge/versione-1.3-0D8C9E)
![macOS](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white)
![Dipendenze](https://img.shields.io/badge/dipendenze-nessuna-2ea44f)
![Lingua](https://img.shields.io/badge/lingua-italiano-009246)

[I riquadri](#-i-riquadri) · [Installazione](#-installazione) · [Come si usano](#-come-si-usano) · [Come funziona](#%EF%B8%8F-come-funziona) · [I prompt usati](#-i-prompt-che-lhanno-creato)

</div>

---

## ✨ I riquadri

**Ogni riquadro compare solo se il suo strumento è installato.** Se manca, non c'è nemmeno nel menu.

| Riquadro | Cosa mostra | Strumento |
|---|---|---|
| 🚦 **Dashboard di Claude** | Semaforo, azione in corso, barra di avanzamento con i singoli step (nome, sottobarra e percentuale), quanto manca in totale e a che ora finisce, tutte le icone con accanto cosa succede, crediti e contesto. Pulsanti: Pausa o Rispondi, Nuova chat, Crea skill | [Semaforo Claude](https://github.com/fabiopatimo02/semaforo-claude) |
| 💬 **Sessioni** | Le chat attive e quelle che ti aspettano. Pulsanti: Cerca, Nuova chat | Semaforo Claude |
| 🧹 **Pulizia** | Quanto spazio puoi liberare | Semaforo Claude |
| 🕘 **Storico** | Le operazioni degli ultimi 7 giorni. Apre la finestra dello storico, con filtri e dettagli | Semaforo Claude |
| 🧠 **Risorse del Mac** | CPU, GPU, RAM, scambio, SSD e temperature | [Risorse Mac](https://github.com/fabiopatimo02/risorse-mac) |
| 📶 **Internet** | Download, upload e grafico. Con l'hotspot: tacche, 4G/5G, operatore, giga usati, batteria dell'iPhone, roaming | [Velocità Rete](https://github.com/fabiopatimo02/velocita-rete) |
| 🔋 **Batteria** | Carica, autonomia, salute, cicli, temperatura e chi consuma di più. Tasto per fermare la ricarica all'80%. Gialla col risparmio energetico | [Tempo Batteria](https://github.com/fabiopatimo02/tempo-batteria) |

> [!IMPORTANT]
> Dashboard, Sessioni e Pulizia hanno bisogno di **Semaforo Claude 4.3** (per più sessioni e lo stop, 4.4) o più recente, che prepara i dati per i riquadri. Con una versione precedente restano vuoti. Se hai già la 4.3 ma il riquadro Storico non apre la sua finestra, riscaricala: è stata aggiunta poco dopo.

**Più sessioni insieme:** nella misura grande le altre sessioni attive prendono il posto degli step, quante ce ne stanno. Nella media si danno il cambio ogni 5 secondi.

<img src="immagini/sessioni.png" alt="La dashboard con più sessioni attive, grande e media" width="100%">

<img src="immagini/operazioni.png" alt="Le icone di monitoraggio e del download accanto all'operazione" width="100%">

<img src="immagini/altri.png" alt="Sessioni, Storico, Pulizia e Batteria" width="100%">

**Tre misure per ogni riquadro:** Piccola, Media e Grande.

<img src="immagini/misure.png" alt="Ogni riquadro in tre misure" width="100%">

**Batteria:** il tasto accende e spegne il limite di ricarica all'80%. Se la batteria è sopra, scende anche col caricatore attaccato e il riquadro dice tra quanto arriva. Col risparmio energetico diventa gialla.

<img src="immagini/batteria.png" alt="Il riquadro Batteria col limite di ricarica e col risparmio energetico" width="100%">

**Internet con l'hotspot dell'iPhone:** collegato, in roaming, senza campo, senza connessione.

<img src="immagini/hotspot.png" alt="Il riquadro Internet con l'hotspot" width="80%">

I dati nelle immagini sono d'esempio.

---

## 📦 Installazione

**Serve:** macOS 14 o più recente, gli strumenti per sviluppatori di Apple e almeno uno degli strumenti qui sopra.

```bash
xcode-select --install          # solo la prima volta, se non li hai
git clone https://github.com/fabiopatimo02/riquadri.git
cd riquadri
./installa.sh
```

**Toglierla:** `./disinstalla.sh` (la sposta nel Cestino).

---

## 👆 Come si usano

- **Spostarli:** trascinali dove vuoi. La posizione resta.
- **Tasto destro su un riquadro:** scegli quali vedere e la misura (Piccola, Media o Grande), blocca la posizione, rimettili in ordine, falli aprire all'accensione del Mac. La scelta resta anche quando aggiorni i riquadri.
- **Colori:** il bianco vuol dire tutto a posto. Arancione e rosso compaiono quando c'è qualcosa da guardare. Crediti, contesto, download e upload hanno i colori dei loro strumenti.
- **Limite di ricarica:** il tasto nel riquadro Batteria accende e spegne quello di Impostazioni > Batteria. Lo gestisce macOS, quindi vale anche a Mac in stop. Se il tuo Mac non lo permette, il tasto non compare.

> [!TIP]
> Se usi **ho.**, che passa dalla rete Vodafone: `defaults write com.riquadri.app ho -bool true`

---

## ⚙️ Come funziona

Non sono widget di Apple: quelli si aggiornano quando decide macOS. Sono finestre al livello della scrivania, dal vivo.

- **Coperti dalle finestre:** non si legge e non si disegna niente. Con l'hotspot resta una lettura al minuto, per contare i giga.
- **Animazioni:** le fa il motore grafico di macOS, chiedendo fino a 120 Hz per circa mezzo secondo, poi tutto si ferma. Con il risparmio energetico il limite è 60 Hz.
- **Luci del semaforo:** scattano circa due volte al secondo e le muove il motore grafico, senza risvegliare l'app. Stanno ferme se il riquadro è coperto o se in macOS è acceso "Riduci movimento".
- **Consumi misurati** su un MacBook con M4 Pro: tutti e sette in movimento circa 1% di un core e 30 MB di memoria (solo l'app, senza il lavoro grafico di macOS).

| File | Cosa fa |
|---|---|
| [`main.swift`](main.swift) | I riquadri, le finestre e il menu |
| [`misure.swift`](misure.swift) | Le tre misure di ogni riquadro |
| [`passi.swift`](passi.swift) | Gli step nella dashboard |
| [`moto.swift`](moto.swift) | Barre, luci e grafici animati |
| [`rete.swift`](rete.swift) | Il riquadro Internet e l'hotspot dell'iPhone |
| [`limite.swift`](limite.swift), [`salute.swift`](salute.swift) | Limite di ricarica e salute della batteria |
| [`letture.swift`](letture.swift), [`smc.c`](smc.c) | Contatori del Mac e temperature |

> [!NOTE]
> Le velocità arrivano dai contatori del Mac, senza generare traffico. Solo con l'hotspot, per trovare l'operatore, fa tre piccole domande DNS a OpenDNS e Team Cymru: ricevono l'indirizzo Internet della connessione. I dati dell'iPhone e il limite di ricarica passano da una parte di macOS non documentata, che può cambiare con gli aggiornamenti.

---

## 🆕 Novità

| Versione | Data | Cosa è arrivato |
|---|---|---|
| **1.3** | 02/01/2027 | **Icona del download** accanto alle operazioni con cui Claude sta scaricando da Internet. Serve il **Semaforo 4.5** |
| **1.2** | 01/01/2027 | **Icona di monitoraggio**: quando Claude tiene d'occhio batteria, prestazioni, memoria o dischi compare un battito, con scritto **che cosa sta monitorando**. Serve il **Semaforo 4.4** aggiornato al 1° gennaio. I tempi oltre l'ora si leggono `1:20` |
| **1.1.2** | 01/01/2027 | Riquadro Batteria: col limite attivo e la batteria sopra l'80%, dice che **sta scendendo** e tra quanto arriva |
| **1.1.1** | 31/12/2026 | Riquadro Batteria: **gialla col risparmio energetico**, **tasto per il limite di ricarica all'80%** e **salute della batteria** |
| **1.1** | 30/12/2026 | **Più sessioni attive**: nella dashboard grande prendono il posto degli step, nella media si alternano. **Ora di fine** accanto a quanto manca. Tasto **Rispondi** quando Claude aspetta te. **Luna** quando il Mac andrà in stop a fine sessione. Con tanti step, "e altri 3 in corso…". Serve il **Semaforo 4.4** |
| **1.0.5** | 30/12/2026 | Sotto "Sto lavorando" c'è il **titolo della sessione** al posto dell'azione, che si legge già nella barra di avanzamento. Icone di stato più piccole, centrate e tutte con le stesse proporzioni |
| **1.0.4** | 30/12/2026 | A lavoro finito sotto "Ho finito, tocca a te" c'è il **titolo della sessione** (prima la frase era scritta due volte). Quando l'hai vista il semaforo si spegne e diventa **Inattivo**. Le scritte stanno dentro l'altezza del semaforo |
| **1.0.3** | 29/12/2026 | Corretto: nella dashboard ora compare la **guardia** anche quando si accende da sola, e l'**impegno** sta sotto il titolo della sessione mostrata. Serve il Semaforo aggiornato |
| **1.0.2** | 29/12/2026 | Nella dashboard, in tutte e tre le misure, **quanto manca in totale** alla fine del lavoro |
| **1.0.1** | 29/12/2026 | **Il semaforo si muove** come nella barra dei menu: il bianco sale mentre Claude lavora, giallo e rosso lampeggiano se aspetta te. **Tre misure** per ogni riquadro. **Step** nella dashboard: se sono troppi si vedono quelli vicini a quello in corso. Cerca e Nuova chat anche nella Media delle Sessioni. Lo storico lascia la dashboard e ha una **finestra con filtri**. Ogni riquadro si ridisegna solo quando cambiano i suoi dati |
| **1.0** | 29/12/2026 | I primi sette riquadri |

---

## 💬 I prompt che l'hanno creato

<details>
<summary><b>Mostra i prompt</b></summary>

1. sei capace di creare dei widget per mac dei tool che ho creato? un widget per una dashboard generale dello stato di claude, uno per le sessioni, per la pulizia, per lo storico, per le risorse del mac, per la rete internet e anche della batteria
2. includi nella dashboard anche il semaforo, le icone e la barra di avanzamento
3. avendo più spazio puoi scrivere anche l'azione in corso
4. i widget devono avere un refresh rate adattivo da 0 a 120hz: animazioni fluide ma a impatto zero
5. per il widget di internet, quando è connesso tramite hotspot com'è la grafica?
6. upload in verde e download in arancio
7. colora contesto e crediti e usa le icone dedicate
8. il widget deve contenere tutte le icone, anche se sono più di 5
9. aggiungi anche il pulsante "crea una skill"
10. se per esempio non viene installata la repo della rete non compare nulla
11. aggiungi delle opzioni per scegliere la dimensione per ogni widget
12. sotto la barra di avanzamento aggiungerei anche gli step, con percentuale e nome del processo. se son troppi step cerca di adattare
13. per la versione media delle sessioni implementa anche i tasti presenti nella grande
14. per il widget del semaforo togli lo storico e dedicagli una finestra, con tutti i filtri utili e tutte le info
15. il semaforo non si anima mentre lavora: sistema questo bug e ottimizzalo in prestazioni e consumi

</details>

---

<div align="center">
<sub>Fatto su un Mac, in italiano, con Claude Code. Licenza MIT.</sub>
</div>
