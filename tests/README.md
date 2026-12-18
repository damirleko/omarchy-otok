# Testovi otoka (damir.otok)

Testovi za dodatak `damir.otok`. Podrazumijevano testiraju kopiju u roditeljskoj mapi
repozitorija (ako je tamo `watch.py`), inače instaliranu kopiju u `~/.config/omarchy/plugins/damir.otok`.

## Pokretanje iz korijena repozitorija

Prije i poslije svake promjene otoka:

```bash
python3 -m unittest discover -s tests -v
/usr/lib/qt6/bin/qmllint Overview.qml LimitsRow.qml LimitRing.qml Music.qml IslandRow.qml Service.qml \
  AmpIcon.qml AgentDrop.qml Fleet.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_poliranje.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_ampicon.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_slijep.qml
/usr/lib/qt6/bin/qmllint Notes.qml NoteCard.qml Island.qml LiveFace.qml BarWidget.qml UseTip.qml Code.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_obavijesti.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_dozvole.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_traka.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_uskladi.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_162.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_vise.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_166.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_169.qml
```

Za žive snimke na traci (samo kad se testira na aktivnom Omarchy shellu):

```bash
python3 -I tests/snimke.py
```

- `test_ask.py`: hook za Claudeova pitanja i dozvole (Bash, Edit, Write; nova kratka datoteka pokaže sadržaj kao zelene retke, pisanje preko postojeće može se samo odbiti) i reply.sh. Dozvolu odlučuju samo točne riječi „Dozvoli” i „Odbij” (sve drugo, i prazno, ne ispisuje odluku); predugo se može dozvoliti, uz oznaku „Samo početak” ili „sadržaj nije prikazan”; što se ne može prikazati doslovno (kontrolni i nevidljivi znakovi, `dangerouslyDisableSandbox`, `replace_all`, neočekivan oblik ulaza) može se s otoka samo odbiti; dva zahtjeva iste sesije: odgovor ide samo prikazanom; ključ kartice nosi id zahtjeva. Izmjena (Edit) nosi `perm.diff`: redovi `{k,t}` (`-`, `+`, razmak, `…`) iz `difflib`, „+N −M”, 1 redak konteksta, izostavljeni nepromijenjeni redci s oznakom, put i razlika dijele 8 redaka (inače se sadržaj ne crta); razred `Diff`: vrste redaka, znak kao podatak, što ne stane, promjena samo na kraju teksta (razmak, tab, CRLF, završni novi red), brzina (120 000 znakova ispod 1 s) i nasumični povratak u izvorni tekst. U Orci se preskače (hook tamo ne pita); iz Orce:
  `systemd-run --user --pipe --wait --quiet --working-directory=$PWD python3 -m unittest discover -s tests -v`
  Matcher hooka `PermissionRequest` u Claudeovim postavkama mora biti `AskUserQuestion|Bash|Edit|Write` (inače dozvole do otoka ne stignu). Prelamanje: Python računa retke (`perm_rows`), prelom samo između dva znaka koja nisu razmak, svaki prelomljeni redak završava „↩”; razmak na kraju retka ili naredbe, „↩” u naredbi, pozadinski dvosmjerni znakovi (R, AL, AN) i nemogući prelom daju samo „Odbij”. `run_in_background` je redak „Radi u pozadini”. Odgovoren zahtjev ili istek hooka drži istu karticu samo kratko (`PERM_GRACE`, 3 s), zatim je obična kartica bez dozvole (novi alert); drugi zahtjev koji još čeka ili pitanje s drugim id-om ne nosi staru dozvolu; `deliver` ne ispisuje odluku ako je stigla nova kartica između čitanja i ispisa.
- `test_ask.py`, razred `Many` (1.65.0): pitanje s više pitanja ili s više dopuštenih odgovora: datoteka nosi `qs` (pitanje, ponuđeno, napomene, `best`, `multi`), samo za 1 do 4 pitanja s 2 do 4 odgovora, različitim tekstom pitanja i različitim izgledom odgovora (inače ostaje Claudeu); odgovor otoka je JSON `{"a": [[odgovori] za svako pitanje]}`, koji hook provjeri (točan broj odgovora, ponuđeni ili vlastite riječi najviše jednom, bez praznog i bez udvostručenog), a Claudeu daje `answers` kao tekst „A, B”; neispravan ne odlučuje ništa; `reply.sh` ne reže odgovor pitanja na 2000 znakova; `watch.py` ne vjeruje čudnoj `qs`.
- `tst_vise.qml` (1.65.0): `Service.view`, `choose`, `forward`, `backward`, `ownWords`, `payload` i kartica (`IslandRow`, `Answer`): kvačice i „Dalje” tek kad je nešto odabrano, jedan odgovor vodi dalje, ‹ i „1 / 2”, pregled „Tvoji odgovori” pa „Pošalji”, jedno pitanje s više odgovora bez pregleda, vlastite riječi za svako pitanje, odabir ostaje dok pitanje čeka a ne preživi nestanak pitanja ni novi shell, tipke (brojevi, Enter), IPC i sirovi tekst ne šalju više pitanja. Klikovi mišem u testu su `clicked()`: prozor otoka u testu ne prima prave klikove.
- `test_orca.py`: watch.py s ugašenom i upaljenom Orcom (ugašena se ne pita, upaljena se vidi
  odmah), save() bez rušenja, novo pitanje se ne briše.
- `test_watch.py`: watch.py s lažnim podacima: tekst poruka, pitanja s karticom,
  adrese chatova, poslovi botova i radnika, naslov zadatka (pismo koje Orca odreže na 200 znakova završava cijelom riječi i „…”, oznaka „[Image #1]” se ne pokazuje, samo slika je „Slika”), događaji počeo/gotov/treba te/greška, transkript, Amp tempo (8 / 60 / 300 s), poslovi danas (`done_jobs`: koraci iz `done.json` spojeni oznakom h-102 / otok 1.60.0, oznake: h-1 do h-9999, h + 2-3 znamenke (ne h24, h264, h265), „otok 1.60.0” ili „otok 1.60”, ne datumi; slabo „otok” samo za Orcu, inače razgovorom; naslov, zbroj vremena; `done.json` čuva 200 koraka; Claude je svugdje „Claude” (terminal i Desktop), stari koraci „Claude Work” i „Claude Desktop” čitaju se kao „Claude”, a dvije sesije različite aplikacije s istim imenom i tekstom ne spajaju se u jedan korak; korak čuva `said`, zadnji odgovor skraćen na 240 znakova, noviji pri spajanju, a odgovor koji stigne kasnije dopunjuje spremljeni korak (`late_said`)).
- `test_news.py`: news.py: limiti, upozorenje na 80 % i 95 % jednom, PR provjere; tuđi (Karlovi) PR-ovi su samo na popisu, bez događaja; „poke” (otvoren pregled) odmah pita GitHub, najviše jednom u 15 s.
- `test_inbox.py`: inbox.py: brza bilješka u `~/Work/inbox.md` (zaglavlje, najnovije prve, najviše 5, kvačica stavlja [x], tuđi retci ostaju, kontrolni znakovi).
- `tst_poliranje.qml`: offscreen Qt6 QML testovi za pregled (`Overview.qml`: 5 brzih ikona, Orbovi/Runner, `first`, sklopljeni limiti, desni stupac 420 px s najviše 520 i cijelim naslovom u crti dana, naslovi odjeljaka samo kao ikona u boji s oblačićem na miš, bez „inbox.md”; poslovi u crti dana: broj koraka od 2, klik otvara korake (od drugog koraka, prvi je u naslovu retka), najviše jedan otvoren, visina liste ostaje, uz manje od 3 posla smije do 5 redaka (8 redaka u pogledu od 1.69.0); isti snimak ne mijenja `doneToday` (ključ `doneRaw`), pa redovi i oblačić ostaju; oblačić s zadnjim odgovorom na miš je nacrtan na razini pregleda, izvan liste: unutar kartice, nestaje na odlazak miša, skrol i nestanak retka, nosi i trajanje posla; trajanja i ukupni brojevi uz naslove ne pišu se u pregledu, 1.68.0), `LimitsRow.qml` (`+N` oznaka i fallback), `Music.qml` (`ClippingRectangle`), `IslandRow.qml` i `Service.qml` (brze radnje, red čekanja kapljica).
- `tst_169.qml` (1.69.0; razred `Sitnice1691` 1.69.1): crta dana u velikom pregledu. `Timeline.js` (čisti dio): spajanje poslova i obavijesti, najnovije prvo, skupina je jedan događaj, stanka od 3 h (zaokruženo na sate, ne računa se u 8 redaka), broj redaka (8 s agentima, ali najmanje 5 događaja), ključ koji se mijenja samo kad se crta mijenja. Nacrtani dio (pravi `Overview.qml` uz mali lažni servis): redoslijed agent, obavijest, posao; skupina bez hrpe; odjek Orce se i dalje skriva; stanka je niži redak; 8 redaka i skrol; otvoreni posao ne mijenja visinu; mjesto za × je uvijek rezervirano; kanta briše samo obavijesti; prazna crta se ne pokazuje; broj redaka s lijeve strane ostaje dok se tipka u polju za bilješku. Prstenovi limita su u `tst_166.qml` i `tst_poliranje.qml`. `Sitnice1691`: PR redaka iznad 5 ima samo koliko stane a da lijevi stupac ne bude viši od desnoga, i kad glazba, limiti, poslovi i PR-ovi stignu prije, tijekom i nakon otvaranja (kasnije se rubovi samo skraćuju); Zapiši i Limiti počinju na istoj visini (s glazbom i bez, 1 i 8 PR-ova, kratka i duga crta, Amp, 5 bilješki), polje se ne miče dok se tipka; oznaka prstena je kratka („5 h”, „Tj.”, „Fable”), dva limita skupine se razlikuju, puni naziv je u oblačiću. Prvi krug pregleda (`Review169`, `Look169`): PR-ovi koji stignu nakon otvaranja broje se kao da su bili tu (nema suvišnih redaka), polje za bilješku stoji dok se tipka i broj PR-ova mijenja, retci crte ostaju isti objekti po id-u (isti redak i oblačić kad skupina dobije +1; skrolana lista drži vidljive retke na mjestu, na vrhu novi ulazi gore), otvoren posao ne ponavlja naslov (popis od drugog koraka, broj koraka ukupan), točka, ikona, prsten i sat su na istoj crti i znamenke u prstenu na sredini (mjereno `grabImage`, mala kartica bez pomaka), PR kojem fali do 6 px stane i bez izblijedjelog retka, bilješka u jednom retku s kvačicom bez kruga i datumom u oblačiću, znak crte u boji teksta, sve slike u crti istog okvira i kuta.
- `tst_obavijesti.qml`: obavijesti sustava (stavka 292): primanje (riječi, gumbi, hitnost, replaces_id, povlačenje,
  notify.sh se odbacuje), grupe po aplikaciji i razgovoru, povijest (50, samo danas, datoteka), kartica (gumbi odmah,
  „Otvori” bez radnji, „3 poruke” i „Još 2”), red čekanja u Service.qml, hitna kroz Ne ometaj, mjesec s brojem i obavijesti
  u crti dana u pregledu (sat je glava retka, tijelo i broj obavijesti skupine su u oblačiću na miš; skupina je jedan redak, bez hrpe; bez ponavljanja onoga što otok već prati: Orcine „… finished/stopped/needs input” i „… asked you”, Claudeove s nazivom poznate sesije; samo dok watcher radi; hitne i nepoznati oblici ostaju); Omarchyjevi hintovi --exec, --action i --sticky (spremljena povijest ništa ne pokreće); istek i zamjene u tišini; hitna se vrati nakon pregleda; Ne ometaj traje dok se ne isključi, i nakon ponovnog pokretanja shella, a pitanja agenata prolaze kroz njega; pitanje agenta preko hitne; pitanje agenta čeka iza obične kartice obavijesti (klik na gumb ili istek, pod mišem ne istječe); kartica otoka je uvijek 400 px, a „wordy” pitanje 600 px (dugi naslov ide u 2 retka, ne širi prozor, i za obavijest i za red agenta; prsteni limita šire karticu tek kad miš ode; `Island.qml` se učitava bez `WlrLayershell` i `BackgroundEffect` redaka); tipke SUPER + zarez (IPC `otok note*`, pripremljene u
  `tipke-obavijesti.lua`, primjenjuju se ručno zajedno s isključivanjem `omarchy.notifications`). Pravi poslužitelj se ne pokreće: `tests/mock_qs/Quickshell/Services/Notifications` ne uzima
  `org.freedesktop.Notifications`.
- `tst_dozvole.qml`: dozvole Claudea na pravom `Service.qml`, `Island.qml` i `Overview.qml` (1.61.0): naslov „Claude traži dozvolu”, gumbi „Dozvoli”, „Odbij” i „Otvori Claude” odmah na kartici i u pregledu (1.64.0; tipke uvijek 1, 2 i 3, nikad vlastite riječi, ni IPC-om), `Service.vetPerm` ostavlja samo „Odbij” onome što Python kaže da stane, a u kartici (mjereno `Code.qml` na 300 px) zauzme više od 8 redaka, klik odmah nakon pojave gumba i tipka odmah iza otvaranja ne odgovaraju (700 ms), ni klik nakon pomaka dozvole, dozvola se ne otvara sama, naredba je u kartici i u pregledu doslovno i neskraćena (`permCode`: PlainText, bez `truncated`), preduga pokazuje samo početak s oznakom i smije se dozvoliti, kartica ne raste, nova dozvola ne nasljeđuje otvoreni „Odgovori”. QML crta gotove retke iz Pythona (`rows`) i odbija odgovor ako se broj nacrtanih redaka razlikuje; `otok answer` (IPC) ne odgovara na dozvolu.
- `tst_uskladi.qml`: redak pitanja (1.61.1) na pravom `Service.qml` i `IslandRow.qml`: kad su odgovori otvoreni, podnaslov je naziv sesije (`job.where`), a bez njega se isti tekst ne crta dvaput (i za dozvolu: kartica i pregled); zatvoren redak ostaje kakav jest; „Odgovori” samo kad se s otoka može odgovoriti, inače `openText` („Otvori Claude” za `claude` i `terminal`, „Otvori nit” Amp, „Otvori chat” Orca, „Otvori PR”), i klik radi što piše; dugi naslov ostaje u 2 retka, a gumb u retku od 400 px; `job.said` pitanja nije stalno nacrtan nego u oblačiću (`hintTip` u `Island.qml`, ispod cijele kartice i poravnat s njom, do 10 redaka, nikad izvan donjeg ruba zaslona) dok je miš na pitanju: s opcijama i bez njih, u popisu; veličina kartice ista, novi snapshot ga ne gasi ni ne treperi, nestaje na odlazak miša i s retkom, bez `said` ga nema; skupina pitanja u retku piše samo „Otvori”; naredba dozvole te gotovi posao i greška ostaju kakvi jesu.
- `tst_162.qml` (1.62.0): znak u piluli (Claude zvijezda, Amp „amp” u kapsuli, svijetla tema, botovi i radnici ostaju slika, lice koje nestane ne čita `tone` od `null` (1.62.1), širine `PillFace`/`PillEnd`); jedna ikona po alatu (lijevo tko je na redu, desno prvi drugi alat, „+N” uvijek točan, `turn`, nudge, pinned); dozvola uvijek prva i pilula ostaje na njoj; skupina „N starija pitanja” (granica 1 h, množine, uvjeti, greške i dozvole nikad skrivene, što je Damir otvorio nije u skupini, Pokaži/Sakrij, brojevi i tipke 1, 2… na istoj kartici, brojke/zvuk/obavijesti nepromijenjeni, Island i pregled); razlika izmjene na kartici (boje redaka iz Pythonovih podataka, krivotvoren `diff` odbijen u `permOk` (i vrste poput `constructor`, kontrolni, bidi i nevidljivi znakovi), preveliko bez gumba); pravi klik na „Pokaži” u kartici i pregledu sam osvježi retke i točno broji „Još N”; dozvola uz otvoren odgovor je prikazana, a odgovor u otvorenoj skupini ne raspada skupinu ni ne miče redak; kod na kartici bez ligatura fonta; „Još N” kartice, pregleda i popisa broji poslove (skupina po svojim poslovima); jedna funkcija reže retke (`shape` u `Island.qml`) pa otvoreni odgovor ostaje na mjestu i sve dozvole su vidljive u kartici, pregledu i popisu; zatvaranje vraća skupinu; podnaslov skupine je uvijek jedan redak.
- `tst_slijep.qml` (1.67.0): popis `Service.blind` (otok zna kad je slijep): watch.py (Orca upaljena a ne odgovara, Amp), news.py (GitHub 10 min, limiti 30 min, obnova tokena 2 min) i oba procesa (ne rade 2 min ili 3 ponovna pokretanja u 10 min); prag, nestajanje kad proradi, ugašena Orca nije slijepa, zaključan ekran ne pokazuje ništa, redak oblačića „<izvor>: <razlog> u HH:MM”, točka u `PillEnd` i oblačić (`BlindTip.qml`: ▲, izvor: razlog u HH:MM). Python strana: `test_orca.py` (`Blind`, `AmpHealth`) i `test_news.py` (`Blind`): `health` u izlazu watch.py i news.py.
- `tst_traka.qml`: povratak pilule uz sat (1.61.0): `Bar.clockMove` (čista funkcija: raspored iz `shell.json`) i `Service.besideClock` (jednom po pokretanju, nikad u demo načinu, ništa kad raspored nije čitljiv).
- `tst_ampicon.qml`: `AmpIcon.js` daje iste crte i boje kao Ampove funkcije (`ampicon_expected.js`, Amp 13.12.2026.). Ako Amp promijeni ikone, ovaj test to ne vidi: usporedba je s tada spremljenim vrijednostima.
- `snimke.py`: svako stanje otoka s izmišljenim podacima; spremi slike u `tests/snimke/<vrijeme>/` i vraća otok Orci (`otok demo ''`).

Drugu kopiju dodatka testiraj s `OTOK_DIR=/put/do/kopije python3 -m unittest discover -s tests -v`.

## Tipkovnica (ručno)

`snimke.py` nikad ne tipka: wtype šalje tipke prozoru koji ima fokus, pa su jednom otišle u
Firefox. Ako treba probati polje za odgovor:

1. `foot -a otok-proba sh -c 'cat > /tmp/stray.txt'` i ostavi ga sprijeda (mamac za zalutale tipke).
2. `omarchy-shell otok demo "$(…)"`, `otok list`, `otok write <ključ>`, pa `wtype "proba"`.
3. `cat /tmp/stray.txt` mora biti prazan (cat piše tek nakon Entera).

## Što su testovi našli (6.12.2026.)

- `test_no_reply_is_empty` pada: `plain()` u watch.py prvo briše `_`, pa bot koji odgovori
  `NO_REPLY` u otoku pokaže "NOREPLY". Isto bi pokvarilo riječi s podvlakom (`snake_case`).
  Popravak (za Doktora): provjeru `NO_REPLY` napraviti prije brisanja oznaka, a `_` brisati
  samo kad je oko riječi (`__x__`, `_x_`), ne unutar nje.
- news.py ne gleda `limitsStale` u datotekama limita (`~/.local/state/omarchy/agents/usage/*.json`).
  Kad Omarchy ne uspije osvježiti limite, otok pokazuje stare brojke kao da su svježe.
  Prijedlog: zastarjeli limit sivo i s oznakom (npr. "?"), bez upozorenja na 80/95 %.
