# Warehouse Raid

Open `project.godot` in Godot 4.8, wacht op de import en druk op **F5**. De menu's zijn Engelstalig.

## Je eerste raid

1. **Character** toont je actieve set. Een nieuw profiel begint met een geladen 5,56-karabijn (30 + 60), bescherming, medische spullen, een granaat en de gele sleutel. De stash bevat ook een pistool, twee andere kalibers en reservewapens. Kies een wapen of druk op **Quick Outfit** om passende voorraden in te pakken. Is er geen bruikbaar wapen meer, dan verschijnt **Request Recovery Kit**.
2. Open **Map & contracts**. Kies **East exit / NE**. De goudkleurige stippellijn loopt onder de loopbrug en is zonder sleutel begaanbaar. Het noorden ligt bovenaan. Met **Practice / no AI** kun je deze route verkennen. Beide oefenmodi zijn solo en bewaren je uitrusting. Je houdt geen oefenbuit of XP.
3. Neem voor een **Live raid** bijvoorbeeld *Cold Storage* aan via de kaart of **Traders → Medic Varga → Contracts**. Ga via het westelijke hek naar de noordwestelijke koelruimte. **Unlock** gebruikt de gele sleutel in je zak. Kies daarna **Open**. De blauwe sleutel uit de stash opent de oostelijke stalen deur. Fixer Rook verkoopt ook een sleutelbos voor beide deuren.
4. Klik op **Deploy to Warehouse**. Tijdens de vier seconden voorbereiding kun je nog annuleren. Blijf tijdens het doorzoeken dicht bij het voorwerp. Een zachte piep wijst op een nabij opdrachtvoorwerp. Kies bij een kist of lichaam **Search** en verplaats de buit.
5. Blijf bij de gekozen groene uitgang vier seconden stilstaan. Bewegen breekt de extractie af. Je vindt de resultaten in **Last raid**. Lever een geëxtraheerd opdrachtvoorwerp bij de juiste handelaar in via **Turn in**. *Cold Storage* betaalt 5.200 roebel.

## Bediening

| Actie | Toets |
|---|---|
| Lopen, sprinten, sluipen | WASD, Shift, C of Ctrl vasthouden |
| Leunen | Q of E vasthouden |
| Kijken, vuren, gericht kijken | Muis, links, rechts vasthouden |
| Vuurstand, herladen, snel wisselen met verlies van restlading | B, R, Shift + R |
| Magazijn controleren | Alt + R |
| Zaklamp en laser bij gemonteerde module | T en L |
| Actie kiezen en bevestigen | Muiswiel en F |
| Houten deur intrappen, slag, neergehaalde vijand uitschakelen | Spatie, V, **Finish** met F |
| Wapens op borst, rug en in holster | 1, 2 en 3 |
| Medicatie en granaten in rig en zakken, granaat gooien | 4–9 in de volgorde op de HUD, G |
| Inventaris openen of sluiten | Tab of Esc. De wereld blijft draaien |
| Plaatsen, draaien, overzetten, uitrusten | Slepen, R, Ctrl + klik, Alt + klik |
| Acties, weggooien uit de stash of laten vallen tijdens de raid | Rechtsklik, Delete |
| Gericht behandelen | Sleep medicatie op een lichaamsdeel onder **Health** |

Verband stopt een lichte bloeding, een tourniquet een zware bloeding. Een spalk behandelt een breuk. De traumakit herstelt gezondheid. Vermoeidheid, breuken en pijn beïnvloeden je beweging of zicht. Hoor je een wapen doorgeladen worden, zoek dan dekking. Ook andere facties kunnen het doelwit zijn. Voetstappen op staal, planken, aarde en beton verschillen. Glasgruis en struikgewas verraden je positie.

## Uitrusting en voortgang

- **Stash & equipment** geeft via rechtsklik toegang tot **Inspect**, **Load**, **Unload** en **Mod**. Kies **Pack magazine** bij losse patronen of een passend leeg of deels gevuld magazijn. Onderdelen voor de werkbank komen uit de stash. Een demper maakt je schot stiller en vermindert de ergonomie. Een greep of andere kolf verandert de wapenbeheersing.
- **Verzekeren** kost 18% van de basiswaarde. Kies vooraf **Insure**. Als het verzekerde voorwerp aan het einde nog in het veld ligt, kun je het na 90 seconden bij **Hideout → Collect delivery** ophalen. Een uitgedragen voorwerp komt niet dubbel terug.
- **Dood of opgeven** bewaart je vier Secure-vakken, gedragen armband en schede met mes. Nieuwe buit die zo terugkomt, krijgt geen Found in Raid-markering. Na succesvolle extractie gaan losse spullen naar de stash en blijven gedragen wapens en uitrusting in hun slot. Alleen geëxtraheerde opdrachtbuit telt voor inleveren. Bij geforceerd afsluiten kan alleen de bij vertrek opgeslagen beschermde set worden hersteld.
- **Hideout** heeft drie aanklikbare stations. Na de eerste upgrade maak je bij de werkbank 5,56-munitie uit een grendel en bij de medische post een traumakit uit verband. Een opdracht duurt 40 seconden op niveau 1 en 18 seconden op niveau 2. FiR-ingrediënten geven 25% korting. De inlichtingentafel toont op niveau 2 mogelijke vindplaatsen op de kaart. Stationniveaus worden gedeeld, leveringen zijn persoonlijk.

## Samen spelen

Kies **World & co-op**. De host opent een wereld met **Load or create world** en kiest **Host**. De gast vult het IP-adres van de host in en kiest **Join**. Wacht tot het profiel geladen is. De gast kiest **Ready up**, daarna start de host de raid. Beide spelers kunnen tijdens de voorbereiding annuleren. De host bepaalt de uitgang en blijft verbonden tot beiden klaar zijn. Let op de armbanden. Eigen vuur doet schade.

De huidige sessie ondersteunt één host en één gast via ENet op UDP 27840. Gebruik een vertrouwd netwerk. Voor direct IP moet de host bereikbaar zijn op die poort. Er is geen accountdienst of Steam-koppeling. Bewaar `user://operator.id` van de gast. De host bewaart per wereld `user://worlds/<wereld>/world.json` en `players/<id>.json` in diezelfde map. Open de map via **Project → Open User Data Folder**.

## Korte technische audit

- De actieve route blijft `scenes/start_screen.tscn` → `scenes/raid_3d.tscn`, met `operator.tscn`, `field_grid.tscn`, een vaste orthografische camera en de catalogi onder `data/`. De oudere 2D-scènes staan buiten deze route.
- De host maakt de raid in `raid_plan.gd`, verwerkt acties en schade in `raid_3d.gd` en `context_actions.gd` en rekent af via `raid_outcome.gd`. `network_manager.gd` scheidt de ENet-verbinding van de spelregels via `attach(MultiplayerPeer)`. Gebruik dezelfde build voor beide spelers.
- `factory.gd` bouwt de uitbreiding, trappen en loopbrug. `fog_memory.gd` en `shaders/sight.gdshader` bewaren verkende architectuur. `brain.gd` regelt facties en gedrag. `operator_rig.gd` animeert lichaam en wapen. `ui/raid_hud.gd` en `ui/safehouse.gd` verzorgen HUD en hideout.
- Spelersprofiel versie 2 vergroot de uitrusting van 31 naar 40 posities. Oude posities 0–30 blijven herkenbaar. Een lang wapen uit het oude holster gaat naar de stash. Bestaande JSON-profielen krijgen eenmalig de nieuwe uitrusting en oudere lege startprofielen een veldset. De oude 2D-opslag `warehouse_raid.cfg` wordt niet geïmporteerd. De nieuwe indeling en netwerkberichten zijn niet bedoeld voor oudere builds.
- De lobby gebruikt momenteel een lus met omgevingsgeluid en een fade. De eigen muziektrack en gesproken factieregels ontbreken. Bij detectie hoor je een mechanische klik en een wapen dat wordt klaargemaakt.

## Eenmalige Godot-controle

- [ ] Open met Godot 4.8, **GL Compatibility**, hoofdscène `res://scenes/start_screen.tscn`. Laat de PNG- en WAV-import afronden. Voor spelen vanuit de editor zijn geen exporttemplates nodig.
- [ ] **Input Map** vereist geen handmatige acties. De 3D-route leest toetsen, muis en wiel rechtstreeks.
- [ ] **Layer Names → 3D Physics** bevat 1 Structure, 2 Operators, 3 Timber en 4 Platforms. De bijbehorende bitwaarden zijn 1, 2, 4 en 8.
- [ ] **Navigatie** wordt bij het bouwen van de wereld berekend met AStarGrid2D, traproutes en fysieke hellingcolliders. Handmatig bakken van een navmesh is overbodig.
- [ ] **Autoload** bevat NoiseBus, LootDatabase, SaveManager, GameManager, QuestManager, AudioManager en NetworkManager, in die volgorde. AudioManager maakt Footsteps → Warehouse → Master met EQ, galm en filtering.
- [ ] **3D-assets** worden uit `assets/` en de meshbouwers in `scripts/` geladen. Er zijn geen externe modellen, plugins of node-koppelingen nodig. Voor een zelfstandige build installeer je de bijbehorende exporttemplates en exporteer je alle resources.

## Herhaalbare controles

Open na de eerste import `tests/checks.tscn` en druk op **F6**. Of voer vanuit de projectmap `godot --headless --path . --max-fps 75 res://tests/checks.tscn` uit met je Godot 4.8-programma. De scène gebruikt tijdelijke profielen in het geheugen. Alle 18 controles moeten PASS melden. Ze omvatten profielmigratie, koop en verkoop, wapenonderdelen, munitie, annuleren, schieten, herladen, zoeken, beloning en verlies. De test zet de speler bij een opdrachtvoorwerp en roept de afrekening rechtstreeks aan. Navigatie en co-op worden apart getest.
