# 1% Messenger

**Een volledig functionerende Molly Messenger fork met 7-dagen kanaalgeschiedenis**

![1% Messenger Logo](assets/app_icon_512.png)

## 🚀 Features

- **Volledig lokaal** — Alle berichten en kanalen worden alleen op je apparaat opgeslagen (SharedPreferences). Geen servers, geen tracking, geen data mining.
- **7-dagen kanaalgeschiedenis** — Maak speciale kanalen aan waarbij berichten automatisch worden verwijderd na 7 dagen. Perfect voor privacy-vriendelijke tijdelijke gesprekken.
- **Moderne UI** — Material 3 design met blauwe themakleuren passend bij het 1% logo.
- **Demo data** — Bevat voorbeeldgesprekken en een demo-kanaal om direct te testen.
- **Tijd-simulatie** — In Instellingen kun je 8 dagen vooruit simuleren om de prune-functie te testen.

## 📥 APK Downloaden

De app bouwt automatisch een APK via GitHub Actions:

1. Ga naar de **Actions** tab van deze repository
2. Klik op de laatste run (of de workflow "Build 1% Messenger APK")
3. Onder "Artifacts" download je:
   - `1percent-messenger-release-apk` → de release versie (aanbevolen)
   - `1percent-messenger-debug-apk` → debug versie voor testen

Installeer de APK op je Android apparaat (onbekende bronnen toestaan).

## 🛠️ Lokaal bouwen

```bash
flutter pub get
flutter build apk --release
```

De APK staat dan in `build/app/outputs/flutter-apk/app-release.apk`

## 📱 Hoe gebruik je de 7-dagen kanalen?

1. Ga naar het tabblad **Kanalen**
2. Tik op **"Nieuw kanaal"**
3. Geef een naam op (bijv. "Team Updates" of "1% Community")
4. Open het kanaal
5. Stuur berichten — ze blijven maximaal 7 dagen zichtbaar
6. Berichten ouder dan 7 dagen verdwijnen automatisch (privacy first!)

## 🧬 Over deze fork

Dit is een **conceptuele fork** van [Molly Messenger](https://github.com/mollyim/mollyim-android) met als extra functionaliteit de **7-dagen kanaalgeschiedenis**.

Molly staat bekend om:
- Hardened privacy
- Geen Google dependencies waar mogelijk
- Focus op veiligheid

1% Messenger bouwt daarop voort met een unieke kanaal-functie voor tijdelijke, zelf-verwijderende gesprekken.

## 🛡️ Privacy

- 100% lokaal opgeslagen data
- Geen internet verbinding vereist (behalve voor build)
- Geen analytics, geen crash reporting, geen telemetry
- Kanalen wissen oude data automatisch

## 📄 Licentie

Gebaseerd op Molly Messenger (AGPLv3). Deze demo is MIT voor de extra code.

---

**Gemaakt als app programmeur opdracht • 2026**

*1% Messenger — Minder is meer. Privacy is standaard.*