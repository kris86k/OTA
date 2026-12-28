# Instrukcja korzystania z Home Assistant GitHub Actions Runner

Dokument dla wszystkich wątków i osób pracujących nad projektami kosiarki GPS RTK w organizacji GitHub `Krisgk86`.

## 1. Dostępny runner

W Home Assistant działa dodatek **Robomower GitHub Runner**. Jest to organizacyjny self-hosted runner:

- organizacja: `https://github.com/Krisgk86`
- nazwa runnera: `haos-robomower`
- wymagany label: `ha-ota`
- katalog roboczy wewnątrz dodatku: `/data/actions-runner-org`
- system: Home Assistant OS (kontener dodatku)
- uruchamianie: jako nieuprzywilejowany użytkownik `gha-runner`, nie jako root.

Runner jest już zarejestrowany i połączony z GitHub Actions. W logu poprawnego uruchomienia występuje:
`Runner organizacyjny aktywny: haos-robomower`
oraz
`Listening for Jobs`.

Nie rejestruj kolejnego runnera i nie zmieniaj jego nazwy/labeli bez uzgodnienia z właścicielem projektu.

## 2. Jak kierować zadania na runner

W workflow GitHub Actions używaj dokładnie:

```yaml
runs-on: [self-hosted, ha-ota]
```

Job z tym ustawieniem zostanie wykonany na Home Assistant, a nie na standardowej maszynie GitHub-hosted.

Używaj tego runnera tylko wtedy, gdy zadanie rzeczywiście wymaga zasobów lub sieci lokalnej Home Assistant, np. dostępu do urządzenia RTK w LAN i wykonania OTA.

Zwykłą kompilację, testy jednostkowe, lint i analizę kodu wykonuj na runnerze GitHub:

```yaml
runs-on: ubuntu-latest
```

Zalecany podział:
1. `build` na `ubuntu-latest` — kompilacja firmware i publikacja artefaktu.
2. `ota` na `[self-hosted, ha-ota]` — pobranie artefaktu i wysłanie go do urządzenia w sieci lokalnej.

Job zależny od kompilacji powinien mieć `needs: build`.

## 3. Zasady bezpieczeństwa OTA

- **Nie uruchamiaj OTA automatycznie po każdym pushu.**
- Domyślnie workflow ma tylko kompilować firmware.
- W repozytorium `Krisgk86/RTK` wdrożenie OTA jest dostępne wyłącznie przy ręcznym uruchomieniu workflow i świadomym ustawieniu wejścia `deploy_ota: true`.
- Przed OTA potwierdź, że adres docelowy wskazuje właściwe urządzenie RTK i że właściciel projektu zezwolił na wgranie.
- Nie wykonuj OTA na podstawie samego faktu, że kompilacja zakończyła się sukcesem.
- Nie testuj endpointu aktualizacji przez wysyłanie przypadkowych lub testowych plików firmware.

## 4. Adres urządzenia i zmienne workflow

Workflow RTK korzysta z konfiguracji repozytorium:

- `RTK_OTA_URL` — pełny adres endpointu aktualizacji, domyślnie `http://rtk-kosiarka.local/update`.
- `RTK_STATUS_URL` — endpoint kontroli odpowiedzi urządzenia po restarcie, domyślnie `http://rtk-kosiarka.local/api/status`.

Są to **Actions Variables**, a nie sekrety, jeśli zawierają wyłącznie adresy URL. Ustawiaj je w ustawieniach repozytorium: **Settings → Secrets and variables → Actions → Variables**.

Nie zakładaj, że domyślny adres jest poprawny dla każdego urządzenia lub sieci. Przed wdrożeniem sprawdź konfigurację projektu.

## 5. Sekrety i dane dostępowe

- Nigdy nie umieszczaj tokenów, haseł Wi-Fi, kluczy szyfrujących ani danych NTRIP w kodzie, logach, artefaktach lub dokumentacji publicznej.
- Nie wklejaj tokenu rejestracyjnego runnera do rozmowy, issue, pull requesta ani pliku repozytorium.
- Token rejestracyjny runnera jest krótkotrwały i służy wyłącznie do rejestracji dodatku w Home Assistant. Nie jest potrzebny w workflow.
- Sekrety używane przez workflow przechowuj w GitHub Actions Secrets na poziomie właściwego prywatnego repozytorium lub organizacji i odczytuj przez `${{ secrets.NAZWA }}`.
- Nie kopiuj sekretów z repozytorium do publicznego repozytorium dodatku `kris86k/OTA`.
- Nie wypisuj wartości sekretów w logach. Nie używaj poleceń typu `echo` dla sekretów.

## 6. Czego nie robić

- Nie usuwaj, nie wyrejestruj i nie zastępuj runnera `haos-robomower` bez uzgodnienia.
- Nie usuwaj starego runnera repozytoryjnego, dopóki właściciel nie potwierdzi, że nie jest już potrzebny.
- Nie zmieniaj dodatku HA ani jego katalogu danych jako sposobu na „naprawę” workflow, jeśli runner jest online.
- Nie zakładaj, że runner ma dostęp do wszystkich sieci/VLAN lub hostów — dostępność sprawdź bezpiecznym testem odczytu.
- Nie uruchamiaj równolegle kilku zadań OTA na tym samym urządzeniu.
- Nie przenoś kompilacji na self-hosted bez uzasadnienia; oszczędzaj zasoby Home Assistant.

## 7. Diagnostyka

W Home Assistant → dodatek **Robomower GitHub Runner** → Logi sprawdź, czy widzisz:
`Runner organizacyjny aktywny: haos-robomower`
`Current runner version: ...`
`Listening for Jobs`

W GitHub: **Organization → Settings → Actions → Runners** sprawdź, czy `haos-robomower` ma status **Online**.

Jeśli runner jest offline:
1. sprawdź, czy dodatek HA jest uruchomiony;
2. sprawdź log dodatku;
3. nie twórz od razu kolejnego runnera;
4. nie publikuj tokenu rejestracyjnego w rozmowie ani w repozytorium.

Błąd `Must not run with sudo` oznacza, że GitHub Actions Runner próbuje działać jako root. Aktualny dodatek uruchamia `config.sh` i `run.sh` jako użytkownik `gha-runner`; nie cofaj tej zmiany.

## 8. Minimalny przykład workflow

```yaml
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Build firmware
        run: |
          # Kompilacja projektu
          echo "Build tutaj"

  deploy:
    needs: build
    runs-on: [self-hosted, ha-ota]
    steps:
      - name: Deploy to device on local network
        run: |
          # Tylko po jawnej zgodzie i z bezpiecznym adresem urządzenia
          echo "Deploy tutaj"
```

Powyższy przykład pokazuje wyłącznie sposób wyboru runnera. Nie jest gotowym mechanizmem OTA — rzeczywisty workflow musi pobierać zweryfikowany artefakt kompilacji i mieć osobną, domyślnie wyłączoną bramkę wdrożenia.

## 9. Obowiązkowa checklista dla wątku pracującego nad RTK

Przed użyciem runnera:
- [ ] Sprawdź aktualny workflow w repozytorium i branch, na którym pracujesz.
- [ ] Sprawdź, czy job kompilacji działa na `ubuntu-latest`.
- [ ] Sprawdź, czy job lokalny używa labela `ha-ota`.
- [ ] Upewnij się, że OTA jest domyślnie wyłączone.
- [ ] Przed OTA potwierdź urządzenie docelowe i uzyskaj zgodę właściciela.

Po uruchomieniu:
- [ ] Sprawdź wynik kompilacji — nie zakładaj sukcesu.
- [ ] Jeśli job trwa, ponawiaj kontrolę mniej więcej co minutę aż do zakończenia.
- [ ] Sprawdź, czy artefakt firmware został utworzony.
- [ ] Oddzielnie potwierdź wynik OTA; sukces kompilacji nie oznacza wdrożenia.
- [ ] Zapisz link do runu i podaj commit SHA, dla którego wykonano test.

**Zasada nadrzędna:** runner jest narzędziem wykonawczym w sieci lokalnej Home Assistant. Sam fakt, że jest dostępny, nie oznacza zgody na zmianę firmware urządzenia.
