# Testovi otoka (damir.otok)

Testovi za dodatak `damir.otok`. Podrazumijevano testiraju kopiju u roditeljskoj mapi
repozitorija (ako je tamo `watch.py`), inače instaliranu kopiju u `~/.config/omarchy/plugins/damir.otok`.

## Pokretanje iz korijena repozitorija

Prije i poslije svake promjene otoka:

```bash
python3 -m unittest discover -s tests -v
/usr/lib/qt6/bin/qmllint Overview.qml LimitsRow.qml Music.qml IslandRow.qml Service.qml \
  AmpIcon.qml AgentDrop.qml Fleet.qml
QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen \
  /usr/lib/qt6/bin/qmltestrunner -import tests/mock_qs -input tests/tst_poliranje.qml
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_ampicon.qml
```

Za žive snimke na traci (samo kad se testira na aktivnom Omarchy shellu):

```bash
python3 -I tests/snimke.py
```

- `test_ask.py`: hook za Claudeova pitanja i reply.sh. U Orci se preskače (hook tamo ne pita); iz Orce:
  `systemd-run --user --pipe --wait --quiet --working-directory=$PWD python3 -m unittest discover -s tests -v`
- `test_orca.py`: watch.py s ugašenom i upaljenom Orcom (ugašena se ne pita, upaljena se vidi
  odmah), save() bez rušenja, novo pitanje se ne briše.
- `test_watch.py`: watch.py s lažnim podacima: tekst poruka, pitanja s karticom,
  adrese chatova, poslovi botova i radnika, događaji počeo/gotov/treba te/greška, transkript, Amp tempo (8 / 60 / 300 s).
- `test_news.py`: news.py: limiti, upozorenje na 80 % i 95 % jednom, PR provjere.
- `tst_poliranje.qml`: offscreen Qt6 QML testovi za pregled (`Overview.qml`: 5 brzih ikona, Orbovi/Runner, `first`, sklopljeni limiti), `LimitsRow.qml` (`+N` oznaka i fallback), `Music.qml` (`ClippingRectangle`), `IslandRow.qml` i `Service.qml` (brze radnje, red čekanja kapljica).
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
