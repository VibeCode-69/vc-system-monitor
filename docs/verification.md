# Verifisering og handoff

## Oppdatering 1.1.3

Widgeten bruker ID-en `org.vc.systemmonitor` og bygges som `vc-system-monitor-v1.1.3.plasmoid`. Ved overgang fra en tidligere versjon må den nye instansen legges til i panelet.

## Oppdatering 1.1.2

Visningsnavnet ble endret til **VC System Monitor**. Panelinnstillingene ble bevart ved oppgradering til denne versjonen.

## Oppdatering 1.1.1

Feltene i panelet fikk mindre luft rundt ikoner, skilletegn og enheter. Normalbredden tar hensyn til valgt temperaturenhet og kapasiteten til hvert minnefelt. I en isolert Plasma-økt med de samme testverdiene og 19 px skrift sank bredden fra 647 til 570 px ved 47 px tilgjengelig panelhøyde. Kontrollerte at alle tall og enheter fikk plass med manuell tekststørrelse, Fahrenheit, GiB, i vertikalt panel og når en seksjon var slått av.

## Oppdatering 1.1.0

- Versjonen la til automatisk GPU- og temperatursensorvalg, manuelle sensorvalg, automatisk paneltekst og konfigurerbare temperaturfarger. Standardintervallet er 2000 ms.
- Den virkelige maskinen identifiserte RX 9070 XT som automatisk valg og lot Radeon 610M velges manuelt. Kontrollerte Tccd1, GPU edge og VRAM via sysfs med manuelle valg. Manglende valg og temperaturvalg som tilhørte det andre grafikkortet ga `N/A`.
- Plasma SDK viste 9 px tekst ved 24 px tilgjengelig panelhøyde og 19 px ved 47 px. Et vertikalt panel med 62 px tilgjengelig bredde valgte 10 px. Manuelt 8 px fungerte i alle tre tilfellene. Qt-testen med KDEs stil bekreftet at fargekoden vises én gang og at et nytt fargevalg blir lagret i innstillingen. Varsel- og kritisk farge ble også kontrollert med Fahrenheit som visningsenhet.
- Kontrollerte at alle seks popupfanene viste hele navnet på én linje. Med faneraden begrenset til 220 px kunne den rulles horisontalt, med hele navn.
- Ved 30 vekslende kjøringer av måleskriptet var mediantiden 2,93 ms med automatisk valg og 6,87 ms med tre manuelle temperaturvalg. Forrige skript brukte 2,47 ms i samme kjøring. Dette måler innsamlingen, inkludert oppstart av skriptet. Innlastingen i det aktive panelet på de fysiske skjermene er ikke verifisert.

## Første versjon

Første versjon er basert på upstream `main` ved `ed41bb8`. Testmaskinen kjører CachyOS med Plasma 6.8.4 og Wayland, Ryzen 7 9700X, Gigabyte Radeon RX 9070 XT og 32 GB DDR5. Forhåndsvisning, måling og skriptkjøring brukte maskinens reelle sensorer.

Jeg fant ingen ICM-mal i prosjektmappen eller de lokale prosjektmappene som var relevante for denne oppgaven. Installasjon og drift er dokumentert i rotens README, med test og handoff i det eksisterende `docs/`.

## Sensorer

| Måling | Kilde og lokal verifisering |
| --- | --- |
| CPU-belastning | Differanse mellom to avlesninger av den samlede `cpu`-linjen fra `/proc/stat`. En separat beregning over 2,00 sekunder ga 4,08 %. |
| CPU Tctl | `k10temp` med kanaletiketten `Tctl`. Avlesningen på 54,25 °C matchet `sensors -u`. På systemer med flere lesbare Tctl-sensorer vises den høyeste. |
| CPU-effekt | Jouleforskjell i navngitte `package-*`-soner fra Linux powercap, delt på tid fra `/proc/uptime`. Kontrollerte `package-0`, energi og tellerområde. En separat beregning ga 47,19 W. Dette er effekt for CPU-pakken. |
| GPU-belastning | `gpu_busy_percent` fra RX 9070 XT. `lspci -Dnn`, `amdgpu_top --list` og sysfs identifiserte kortet ved `0000:03:00.0`. Den integrerte grafikken bruker `0000:12:00.0`. |
| GPU hotspot, VRAM-temperatur, GPU-effekt og vifte | AMDGPU-hwmon på samme PCI-enhet. Et kontrollutvalg viste 38 °C fra `junction`, 60 °C fra `mem`, 41 W fra `power1_average` og 1198 rpm fra `fan1_input`. Alle fire matchet `sensors -u amdgpu-pci-0300`. |
| VRAM | AMDGPU `mem_info_vram_used` og `mem_info_vram_total` i byte. Eksempel 2 145 370 112 av 17 095 983 104 byte, som vises som 2,1 GB og 13 % avrundet. |
| RAM | `MemTotal - MemAvailable` fra `/proc/meminfo`, kontrollert mot `free -b`. Intervallet rundt testen lå på ca. 8,2 GB av 32,7 GB (25 %). |
| Andre temperaturer og vifter | Utvidet visning leser temperatursensorer og RPM fra `sensors -u -A`, blant annet hovedkort, CPU og NVMe. GPU-sensorene der er også filtrert til det valgte kortet. |

AMD-driversensorene og enhetene følger [Linux-kjernens AMDGPU-dokumentasjon](https://docs.kernel.org/gpu/amdgpu/thermal.html).

## Funksjonstest

- Kjørte Plasma SDKs `plasmoidviewer` med den faktiske Plasma-paneltypen `org.kde.panel` i en egen testøkt. Sjekket 22 og 32 pikslers innvendig høyde i horisontalt panel og 48 pikslers bredde i vertikalt panel. Sjekket to tekstlinjer og at en komponent forsvinner når alle dens verdier slås av.
- Testet standardintervallet, GB/GiB, °C/°F, popupfanene og grafinnstillingene.
- Prøvde en PCI-adresse som mangler. GPU- og VRAM-verdier viste `N/A`, mens RAM og CPU fortsatte å oppdateres.
- Sjekket testprosessen og den aktive Plasma-økten i journalen. QML-feilene fra første testrunde ble rettet. Den skjermløse testplattformen meldte manglende støtte for vindusmasker og skygger. Ved åpning av den native innstillingsdialogen logget Plasma også samme advarsel om plassering i grafikkscenen som for upstream-widgeten. Innstillingssiden ble likevel synlig med størrelse 593 × 453 piksler. Kontrollsummer bekreftet at installasjonen lot både upstream-pakken og de aktive panelinnstillingene være uendret. Plassering og skjermskalering på de to fysiske skjermene er ikke verifisert.

## Ressursforbruk

Lukket panel kjører ett kort Bash-kall per måleintervall via eksisterende Plasma5Support. Den har ingen egen bakgrunnstjeneste. Panelet bruker ingen grafer. Historikken lagrer maksimalt 60 prøver per serie. Prosess- og diskdetaljer samles bare når aktuell fane er åpen. GPU-prosesslisten kan kreve mange `fdinfo`-lesinger og begrenses derfor til én skanning hvert sjette sekund eller sjeldnere.

Ved 30 repetisjoner på testmaskinen var mediantiden 2,01 ms for den vanlige sampleren (95-persentil 2,92 ms). Den brukte ca. 2,03 ms CPU-tid per kall, tilsvarende ca. 0,10 % av én kjerne ved 2000 ms. GPU-prosesskallet tok 27,60 ms i median og brukte ca. 31,92 ms CPU-tid. Disse to målingene gjelder innsamling alene.

I en separat 20-sekunders måling av hele forhåndsvisningen, inkludert barn som var ferdig, brukte lukket widget 0,35 % av én CPU-kjerne. Testverten hadde 34,8 MiB privat minne med systemmonitoren og 24,2 MiB med en tom widget i samme paneltype, en forskjell på 10,6 MiB. Dette måler den isolerte testverten med programvaregjengivelse. Minne og CPU i den aktive Plasma-prosessen er ikke direkte målt.

## Handoff

- Utvikle videre på `main` i VC System Monitor-repoet. Upstream-historikken og lisensen er bevart.
- `read-sensors.sh` kan kjøres direkte for å kontrollere råverdiene. Bruk `lspci -Dnn`, `sensors -u`, `free -b` og `amdgpu_top --list` ved endring i maskinvare.
- Test panel og popup med `plasmoidviewer -c org.kde.panel -a "$PWD/package" -f horizontal -l bottomedge -s 600x32` fra Plasma SDK. Bruk separat `XDG_CONFIG_HOME` for testinnstillinger. [KDEs testveiledning](https://develop.kde.org/docs/plasma/widget/testing/).
