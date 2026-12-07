# VC System Monitor

VC System Monitor er en KDE Plasma 6-widget med to tekstlinjer per komponent. Standardoppsettet følger Ryzen 7 9700X og Gigabyte Radeon RX 9070 XT på målmaskinen. Widget-ID er `org.vc.systemmonitor`. Den kan installeres sammen med upstream-widgeten `com.labatata.sysmonitor`.

| Komponent | Målinger i panelet |
| --- | --- |
| CPU | Belastning i %, Tctl og pakkeeffekt i W |
| GPU | Belastning i %, hotspot/junction og effekt i W |
| VRAM | Brukt minne i % og GB, samt minnetemperatur |
| RAM | Brukt minne i % og GB |

Klikk på en komponent for å åpne detaljvisningen. Popupen har faner for CPU, RAM, nettverk, lagring, sensorer og GPU. CPU- og GPU-historikk, RAM-, nettverks- og lagringsgrafer, prosessoversikter og tilgjengelige viftehastigheter finnes her. VRAM åpner GPU-fanen.

## Installer eller oppdater

Krever KDE Plasma 6 med Plasma5Support («executable»), Bash og Linux med lesetilgang til de relevante kjernesensorene. Installer `lm-sensors` for popupfanen **Sensors**. `pciutils` er valgfritt og gir produktnavn ved bruk av et annet PCI-kort.

Kjør fra prosjektmappen.

```sh
./install.sh
```

Åpne Plasma-panelets widgetvelger, søk etter **VC System Monitor** og legg den på ønsket panel. Etter en oppdatering kan en allerede åpen instans måtte tas av og legges til igjen for å laste ny QML-kode.

For en distribuerbar `.plasmoid`-fil kan du kjøre `./package.sh` med Python 3 installert. Installer den genererte filen med `kpackagetool6 --type Plasma/Applet --install org.vc.systemmonitor-v1.0.0.plasmoid`.

## Konfigurer

Åpne widgetens innstillinger fra kontekstmenyen eller tannhjulet i popupen.

- Under **Panel metrics** kan du slå av hver verdi. En komponent skjules når alle dens verdier er av. Hvis alle verdier er av, kan du fortsatt åpne popupen med widgetikonet.
- Under **Display** kan du justere maksimal tekststørrelse, overstyre panelfargen, velge °C/°F og GB/GiB, og slå popupgrafene av og på eller endre de to graffargene.
- Under **Sampling** er standardintervallet **2000 ms**. Du kan velge 500–10000 ms.
- **GPU PCI identifier** er forhåndsinnstilt til `1002:7550:1458:2424`, satt sammen av leverandør-ID, enhets-ID og de to ID-ene for selve kortet. Dette valget tåler at DRM- og hwmon-numre eller PCI-adresse endres. Hvis flere kort deler identifikatoren, kan du angi den fulle PCI-adressen til ønsket kort fra `lspci -Dnn`. På denne maskinen er den `0000:03:00.0`.

`N/A` betyr at sensoren eller GPU-en mangler, er utilgjengelig, eller at identifikatoren matcher flere kort. CPU-belastning og pakkeeffekt trenger to avlesninger.

## Avinstaller

Fjern VC System Monitor-instansen fra panelet og kjør `./install.sh --remove`. Skriptet bruker VC System Monitor-ID-en for fjerning.

## Kildekode og lisens

QML-koden ligger i `package/contents/ui`, valg og standardverdier i `package/contents/config`, og sensorinnsamling og konvertering i `package/contents/code`. Se [verifisering og handoff](docs/verification.md) for sensorkilder, målinger og testresultater.

Prosjektet viderefører GNU GPL versjon 3 og krediteringen til LaBatata101. Ikonene kommer fra Astra Monitor. [Lisenstekst](LICENSE), [upstream](https://github.com/LaBatata101/kde-system-monitor), [Astra Monitor](https://github.com/AstraExt/astra-monitor).
