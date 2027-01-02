# Instrukcja korzystania z Home Assistant GitHub Actions Runner

Dokument dla projektów kosiarki GPS RTK w organizacji GitHub `Krisgk86`.

## 1. Runner

Dodatek **Robomower GitHub Runner** w Home Assistant OS udostępnia organizacyjny self-hosted runner:

- organizacja: `https://github.com/Krisgk86`
- nazwa: `haos-robomower`
- label: `ha-ota`
- katalog runnera: `/data/actions-runner-org`
- użytkownik procesu: `gha-runner`

W workflow używaj `runs-on: [self-hosted, linux, x64, ha-ota]` (lub odpowiedniego podzbioru etykiet runnera). Kompilację i testy, które nie wymagają sieci lokalnej HA, wykonuj na `ubuntu-latest`.

Nie rejestruj kolejnego runnera i nie zmieniaj jego nazwy ani labeli bez uzgodnienia z właścicielem.

## 2. Synchronizacja plików do Home Assistant

Dodatek udostępnia katalog konfiguracji Home Assistant jako `/config` z prawem zapisu. Dzięki temu workflow uruchomiony na runnerze HA może aktualizować wskazane pliki, np. konfigurację ESPHome w `/config/esphome`.

W repozytorium źródłowym mechanizm składa się z:
- `.github/workflows/ha-config-sync.yml` — workflow uruchamiający synchronizację;
- `sync-repos.json` — allow-list repozytoriów, katalogów docelowych i plików;
- opcji dodatku `sync_repositories` — lista nazw repozytoriów do synchronizacji, oddzielona przecinkami.

Aktualna konfiguracja RobomowerRTK synchronizuje do `/config/esphome` wyłącznie:
- `robomower.yaml`
- `include/rtk_v72_tcp.h`
- `include/rtk_v72_mission.h`

Nie dodawaj do manifestu sekretów ani całych katalogów bez potrzeby. Workflow sprawdza, czy katalog docelowy znajduje się wewnątrz `/config/`, odrzuca ścieżki zawierające `..` i kopiuje pliki przez plik tymczasowy oraz atomową podmianę.

W konfiguracji dodatku ustaw `sync_repositories` na `RobomowerRTK`. Nazwa musi odpowiadać polu `name` w `sync-repos.json`. Po aktualizacji dodatku uruchom workflow **Sync GitHub repositories to Home Assistant** i sprawdź jego log. Workflow weryfikuje również, czy `/config/esphome` istnieje i jest zapisywalny.

Jeśli pojawi się błąd braku prawa zapisu, nie zmieniaj uprawnień całego katalogu konfiguracji na publiczne. Należy poprawić sposób udostępnienia katalogu lub uprawnienia procesu runnera.

## 3. Kompletna procedura build → OTA → YAML w HA

Szczegółowa instrukcja do wykorzystania w innych repozytoriach ESPHome znajduje się w pliku [`ESPHome_BUILD_OTA_HA_SYNC.md`](ESPHome_BUILD_OTA_HA_SYNC.md). Opisuje osobno kompilację, pobieranie artefaktu, automatyczne OTA oraz synchronizację YAML/include do `/config/esphome`.

## 3. OTA firmware

W repozytorium `Krisgk86/RTK` workflow kompilacji i OTA jest odpowiedzialny za wdrożenie firmware. Zachowaj uzgodnioną automatyzację: OTA ma następować po udanej kompilacji zgodnie z aktualnym workflow projektu. Nie dodawaj ręcznej bramki `deploy_ota: true` ani nie zmieniaj wdrożenia na ręczne.

Runner HA jest potrzebny do zadań wymagających dostępu do sieci lokalnej, w szczególności do OTA urządzenia RTK. Nie uruchamiaj równolegle kilku zadań OTA na tym samym urządzeniu.

## 4. Sekrety i bezpieczeństwo

- Token rejestracyjny runnera wprowadzaj wyłącznie w konfiguracji dodatku Home Assistant.
- Sekrety MQTT, Wi-Fi, NTRIP i inne dane dostępowe przechowuj w GitHub Actions Secrets na poziomie właściwego repozytorium lub organizacji.
- Nigdy nie zapisuj sekretów w repozytorium, manifeście synchronizacji, artefaktach ani logach.
- Runner ma dostęp do sieci hosta i zapis do katalogu konfiguracji HA. Uruchamiaj na nim wyłącznie zaufane workflow; nie kieruj na niego workflow z niezaufanych pull requestów.
- Nie montuj socketu Dockera ani dodatkowych katalogów hosta, jeśli nie są niezbędne.

## 5. Diagnostyka

W logach dodatku sprawdź:
`Runner organizacyjny aktywny: haos-robomower`
oraz `Listening for Jobs`.

W GitHub → Organization → Settings → Actions → Runners sprawdź, czy `haos-robomower` ma status Online.

Dla synchronizacji plików sprawdź:
1. czy `sync_repositories` zawiera `RobomowerRTK`;
2. czy workflow używa labela `ha-ota`;
3. czy `/config/esphome` istnieje i jest zapisywalny z kontenera dodatku;
4. czy pliki są wymienione w `sync-repos.json`.

Błąd `Must not run with sudo` oznacza, że GitHub Actions Runner próbuje działać jako root. Nie cofaj uruchamiania runnera jako użytkownik `gha-runner`.
