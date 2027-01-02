# ESPHome – kompilacja, OTA i synchronizacja YAML z Home Assistant

Dokument jest instrukcją wdrożenia dla RobomowerRTK i wzorcem do przeniesienia do innych repozytoriów ESPHome. Dostosuj nazwy plików, adres urządzenia, sekrety, artefakty i listę synchronizowanych plików.

## 1. Trzy osobne etapy

1. **Build** – GitHub Actions waliduje konfigurację ESPHome i kompiluje firmware. Gotowy plik OTA jest publikowany jako artefakt Actions.
2. **OTA** – osobny workflow pobiera artefakt z konkretnego runu build i wysyła go do urządzenia przez ESPHome OTA.
3. **HA YAML sync** – osobny workflow kopiuje wskazane YAML/include do katalogu /config/esphome w Home Assistant. To aktualizuje konfigurację widoczną w HA/ESPHome Dashboard; samo kopiowanie YAML nie wgrywa firmware do mikrokontrolera.

## 2. Automatyczny przepływ w RobomowerRTK

Po pushu na main, który zmienia robomower.yaml, include/**, requirements-build.txt lub platformio.ini, startuje workflow ESPHome firmware build.

Build wykonuje kolejno:
- checkout repozytorium;
- instalację ESPHome 2026.12.2;
- pobranie/odszyfrowanie sekretów i utworzenie tymczasowego secrets.yaml;
- walidację: esphome config robomower.yaml;
- kompilację: esphome compile --skip-bootloader robomower.yaml;
- znalezienie firmware.ota.bin i skopiowanie go jako firmware/firmware.bin;
- publikację artefaktu robomower-firmware.

Po udanym buildzie dwa workflow są wyzwalane niezależnie przez workflow_run:
- Robomower OTA deploy pobiera artefakt z dokładnego runu build i wykonuje OTA;
- Sync GitHub repositories to Home Assistant kopiuje allow-listed YAML/include do /config/esphome.

OTA i synchronizacja HA działają równolegle. Sprawdzaj oba wyniki osobno. Sukces OTA nie oznacza sukcesu synchronizacji YAML i odwrotnie.

## 3. Build

Workflow: .github/workflows/esphome-build.yml

Ważne elementy:
- trigger push z filtrem paths oraz workflow_dispatch;
- przypięta wersja ESPHome (tu 2026.12.2);
- przygotowanie secrets.yaml z centralnego SOPS albo sekretów repozytorium;
- walidacja esphome config;
- kompilacja esphome compile --skip-bootloader;
- przygotowanie firmware/firmware.bin z firmware.ota.bin;
- publikacja artefaktu przez actions/upload-artifact@v4;
- usunięcie plaintext secrets.yaml także po błędzie (if: always()).

Przykładowe komendy lokalne, po przygotowaniu secrets.yaml:

```bash
esphome config robomower.yaml
esphome compile --skip-bootloader robomower.yaml
```

Nie publikuj secrets.yaml, kluczy API, haseł Wi-Fi ani kluczy szyfrujących jako artefaktów lub w logach.

## 4. OTA

Workflow: .github/workflows/esphome-ota.yml

Automatyczny przebieg:
1. Workflow startuje po zakończeniu ESPHome firmware build.
2. Warunek dopuszcza automatyczne OTA tylko dla udanego builda na branchu main.
3. Pobierany jest artefakt robomower-firmware z dokładnego run_id builda, który wywołał OTA.
4. Sprawdzane jest istnienie i niezerowy rozmiar firmware/firmware.bin.
5. Tworzone jest izolowane środowisko ESPHome 2026.12.2.
6. Używany jest sekret ROBOMOWER_ENCRYPTION_KEY.
7. Wysyłanie w tym projekcie odbywa się poleceniem:

```bash
ESPHOME_OTA_KEY="$ROBOMOWER_ENCRYPTION_KEY" esphome upload --file firmware/firmware.bin --device 192.168.2.202
```

Adres 192.168.2.202 to adres Robomowera osiągalny z self-hosted runnera przez WireGuard. Dla innego repo/urządzenia zmień adres i sekret. Nie wystawiaj OTA/ESPHome bezpośrednio do Internetu.

Ręczne uruchomienie OTA jest możliwe przez workflow_dispatch z numerem run_id udanego builda. Wskazuj konkretny run, nie zakładaj, że najnowszy artefakt jest właściwy.

## 5. Synchronizacja YAML do Home Assistant

Workflow: .github/workflows/ha-config-sync.yml
Manifest: sync-repos.json

Synchronizator działa na self-hosted runnerze z etykietą ha-ota. Sprawdza montowanie i prawa zapisu do /config/esphome, klonuje repozytorium/branch wskazane w manifeście i kopiuje tylko pliki z listy files do destination. Kopiowanie jest wykonywane przez plik tymczasowy i atomową podmianę.

Przykładowy wpis manifestu:

```json
{
  "version": 1,
  "repositories": [
    {
      "name": "RobomowerRTK",
      "repository": "Krisgk86/RobomowerRTK",
      "branch": "main",
      "source": ".",
      "destination": "/config/esphome",
      "files": [
        "robomower.yaml",
        "include/rtk_v72_mission.h"
      ]
    }
  ]
}
```

Żeby dodać inne repozytorium:
1. Dodaj osobny obiekt do tablicy repositories w sync-repos.json.
2. Ustaw unikalne name, pełne repository, branch, source, destination i pełną listę wymaganych YAML/include.
3. Dodaj identyczną nazwę name do ustawienia dodatku GitHub Runner sync_repositories. Wartości w ustawieniu są rozdzielone przecinkami.
4. Upewnij się, że runner ma token pozwalający klonować repozytorium i zapis do /config/esphome.
5. Uruchom workflow synchronizacji i sprawdź log kroku Clone and sync allow-listed files oraz docelową ścieżkę.

Po synchronizacji odśwież ESPHome Dashboard w Home Assistant, jeśli nie pokazuje nowej zawartości. Sprawdź również ścieżki includes. Synchronizacja YAML sama nie restartuje ani nie aktualizuje urządzenia. Jeśli zmiana YAML wpływa na firmware, wymagane są build i OTA.

## 6. Sekrety i uprawnienia

Build – preferowany wariant centralny:
- SOPS_AGE_KEY – klucz age do odszyfrowania centralnego pliku sekretów;
- SECRETS_REPO_READ_TOKEN – token do odczytu prywatnego repozytorium sekretów;
- WG_PRIVATE_KEY – sekret WireGuard w Actions Secrets.

Wariant zgodności wstecznej builda:
- WIFI_SSID;
- WIFI_PASSWORD;
- ROBOMOWER_ENCRYPTION_KEY;
- WG_PRIVATE_KEY.

OTA:
- ROBOMOWER_ENCRYPTION_KEY.

HA sync:

**Token GitHub do pobierania prywatnych repozytoriów**
- Nazwa sekretu: `GH_SYNC_TOKEN`.
- Miejsce ustawienia: repozytorium synchronizatora → **Settings → Secrets and variables → Actions → New repository secret**.
- Wartość: GitHub Personal Access Token (PAT) z dostępem **Contents: Read-only** do każdego prywatnego repozytorium, które synchronizator ma klonować. Dla klasycznego PAT potrzebny jest zakres `repo` (dostęp do prywatnych repozytoriów).
- Sekret zapisuje się w repozytorium, w którym działa workflow synchronizacji, a nie w repozytorium ESPHome, które jest kopiowane.
- Workflow odczytuje go jako `secrets.GH_SYNC_TOKEN`. Jeśli sekretu nie ma, używa `github.token`; token wbudowany zadziała tylko wtedy, gdy ma uprawnienia do odczytu wskazanych repozytoriów.
- Nie wpisuj tokenu do YAML, `sync-repos.json`, `secrets.yaml`, README ani logów. Nie umieszczaj go w adresie Git.

**Lista repozytoriów przekazywana przez dodatek runnera**
- W konfiguracji dodatku **Robomower GitHub Runner** ustaw `sync_repositories` (w zmiennych środowiskowych workflow jest widoczne jako `SYNC_REPOSITORIES`).
- Wartością jest lista nazw `name` z manifestu `sync-repos.json`, oddzielonych przecinkami, np. `RobomowerRTK,Koniowo,NowyProjekt`.
- Każda nazwa musi mieć odpowiadający jej obiekt w `repositories` w `sync-repos.json`. Nazwa musi być identyczna, z zachowaniem wielkości liter.
- Po zmianie opcji dodatku zapisz konfigurację i uruchom ponownie dodatek/runner, aby nowe ustawienie zostało przekazane do procesu.

**Dodawanie kolejnego repozytorium**
1. W `sync-repos.json` repozytorium synchronizatora dodaj obiekt do tablicy `repositories`, np.:
   ```json
   {
     "name": "NowyProjekt",
     "repository": "Krisgk86/NowyProjekt",
     "branch": "main",
     "source": ".",
     "destination": "/config/esphome",
     "files": [
       "nowyprojekt.yaml",
       "include/config.h"
     ]
   }
   ```
2. W dodatku Robomower GitHub Runner dopisz `NowyProjekt` do `sync_repositories`, np. `RobomowerRTK,Koniowo,NowyProjekt`.
3. Upewnij się, że PAT `GH_SYNC_TOKEN` ma dostęp do tego repozytorium, jeśli jest prywatne.
4. Zapisz i wypchnij zmianę manifestu na branch, z którego działa synchronizator. Push do `main` automatycznie uruchomi workflow synchronizacji.
5. W Actions sprawdź krok `Clone and sync allow-listed files` oraz potwierdź docelową ścieżkę plików w `/config/esphome`.

Runner dla OTA i HA sync musi być online, mieć etykiety `self-hosted, linux, x64, ha-ota`, dostęp do HA oraz do adresu urządzenia. Build może wykonać się na GitHub-hosted runnerze, ale OTA/sync zatrzymają się, jeśli self-hosted runner będzie offline.

## 7. Jak zweryfikować wdrożenie

Dla jednego commitu sprawdź trzy oddzielne workflow:

1. **ESPHome firmware build** – status success; sprawdź walidację, kompilację i upload artefaktu.
2. **Robomower OTA deploy** – status success; sprawdź pobranie artefaktu z tego samego build run_id oraz krok esphome upload.
3. **Sync GitHub repositories to Home Assistant** – status success; sprawdź krok Clone and sync allow-listed files i docelową ścieżkę.

Porównaj SHA commitu źródłowego builda z commitem, który miał być wdrożony.

- Build success + OTA failure: firmware jest skompilowany, ale urządzenie nie zostało zaktualizowane.
- Build success + sync failure: YAML w HA może pozostać stary.
- OTA success + sync failure: urządzenie ma nowy firmware, ale dashboard/konfiguracja HA może pokazywać starą wersję YAML.
- Sync success + OTA failure: HA ma nowy YAML, ale urządzenie nadal działa na poprzednim firmware.

## 8. Przeniesienie do innego repozytorium

Dla nowego repozytorium ESPHome skopiuj i dostosuj:
- workflow build: nazwa YAML, zależności, wersja ESPHome, nazwa artefaktu i ścieżka do firmware OTA;
- workflow OTA: nazwa workflow build, nazwa artefaktu, adres urządzenia, sekret szyfrujący i runner labels;
- wpis w sync-repos.json: repozytorium, branch, destination i lista plików;
- ustawienie dodatku runnera sync_repositories;
- sekrety GitHub Actions lub dostęp do centralnego SOPS;
- filtry ścieżek triggerujących build oraz pliki include wymagane przez YAML.

Nie kopiuj bez zmian identyfikatorów encji, adresu IP, kluczy, nazw artefaktów ani ścieżek z RobomowerRTK do innego urządzenia.

## 9. Zasada końcowa

Po zmianie firmware nie kończ zadania na zielonym buildzie. Potwierdź osobno: **build → OTA → HA YAML sync**. Dopiero wtedy można powiedzieć, że firmware został wgrany, a konfiguracja ESPHome w Home Assistant zaktualizowana.

