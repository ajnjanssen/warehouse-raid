# Warehouse Raid

Open `project.godot` in Godot 4.8 en druk op F5. De knoppen in de game zijn Engelstalig.

## Eerste raid

1. Gebruik de standaardwereld Depot of typ een wereldnaam zonder spaties en klik op **Load / Create**. Dezelfde naam opent een bestaande wereld.
2. Kies bij **Traders → Work** een opdracht. Bekijk bij **Stash / Equip** je wapens, bescherming en voorraden. Selecteer een uitgerust voorkeurswapen onder **Character / Gear**.
3. Kies East evac of West evac en druk op **Deploy**. Beide routes liggen in hetzelfde magazijn. Je start in het zuidwesten. Het noorden ligt bovenaan.
4. Gebruik F bij een container en blijf tijdens het zoeken in de buurt. Sleep gevonden voorwerpen naar vrije vakken. Een verzegeld pakket met rode band hoort bij een opdracht.
5. Ga naar de noordwestelijke of noordoostelijke uitgang die je hebt gekozen. Blijf vier seconden stilstaan onder het groene licht. Bewegen breekt de extractie af.
6. Bij een geslaagde extractie gaan voorraden naar de stash en blijven gedragen wapens en uitrusting uitgerust. Lever opdrachten in bij **Traders → Turn In**. Bij overlijden of **Abandon raid** blijven alleen de vier SAFE-vakken behouden. Bij een geforceerde afsluiting kan ook de inhoud van SAFE verloren gaan.

## Bediening

| Actie | Toets |
|---|---|
| Lopen, sprinten, sluipen | WASD, Shift, C of Ctrl vasthouden |
| Leunen | Q of E vasthouden |
| Richting, vuren, gericht kijken | Muis, links, rechts vasthouden |
| Wisselen tussen semi en automatisch | B |
| Herladen, snel wisselen met verlies van restmunitie | R, Shift + R |
| Magazijn controleren | Alt + R. Meer klikken betekent meer patronen. |
| Zaklamp | T |
| Deur, schakelaar, doorzoeken of oppakken | F |
| Laser | F buiten bereik van een interactie |
| Deur forceren | Spatie bij een deur |
| Wapens, voorraden in de rig, granaat | 1–3, 4–9, G |
| Inventaris openen of sluiten | Tab of Esc. De raid loopt door. |
| Verplaatsen, draaien, overzetten, uitrusten | Slepen, R, Ctrl + klik, Alt + klik |
| Acties, weggooien | Rechtermuisknop, Delete |
| Gerichte behandeling | Sleep medicatie op een lichaamsdeel onder Health |

Gebruik verband voor een bloeding, een tourniquet voor een zware bloeding en een spalk voor een breuk. Tijdens de behandeling kun je niet vuren.

## Omgeving en geluid

Loop vanaf de start naar het zuiden. De houten planken bij de laadopening gaan over in aarde. Tussen de struiken hoor je geritsel en in de bosstrook patrouilleert een Raider. Loop terug naar het noorden door de westelijke deur. Achter de metalen roosters hoor je de lange galm en het druppelende water van de kelderzone. Die zone ligt op dezelfde spelvloer als de hal.

Voetstappen en uitrusting verschillen per rol. Sprinten klinkt luider en sluipen zachter. Bij een schot komt het inslaggeluid van het geraakte oppervlak. De huls komt iets later naast de schutter op de grond terecht. Een koptelefoon maakt het verschil in richting het duidelijkst.

## Twee spelers

De host opent een wereld en kiest **Host**. De tweede speler vult het IP-adres van de host in en kiest **Join**. Wacht tot het profiel geladen is. De gast klikt als eerste op **Deploy**, daarna de host. De host kiest de uitgang en moet verbonden blijven tot beide spelers klaar zijn.

Gebruik op een vertrouwd LAN UDP 27840 op de host. Voor direct IP via een router kan doorsturen van dezelfde UDP-poort nodig zijn. De verbinding gebruikt ENet zonder accountdienst. Bewaar het bestand `user://operator.id` van de gast voor volgende sessies.

## Project en opslag

- De hoofdscène is `scenes/start_screen.tscn`. Die opent `scenes/raid_3d.tscn` met `scenes/operator.tscn` en `scenes/field_grid.tscn`. De oude 2D-scène is geen onderdeel van deze route.
- De autoloads staan al in `project.godot`. De 3D-lagen zijn 1 Structure, 2 Operators en 3 Timber. De besturing leest toetsen en muisknoppen rechtstreeks.
- Onder `data/` staan de bewerkbare definities. De velden per wapen in `ammo.tres` zijn munitie-ID, schade, penetratie, capaciteit, tijd tussen schoten en aantal projectielen.
- Op de host staan `user://worlds/<wereld>/world.json` en `players/<id>.json` binnen dezelfde wereldmap. Het oude bestand `warehouse_raid.cfg` wordt niet geïmporteerd.
- Installeer voor een zelfstandige build de exporttemplates van dezelfde Godot-versie. Maak onder Project → Export een preset voor het gewenste platform en exporteer alle resources.
