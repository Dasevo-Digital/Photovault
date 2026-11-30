#!/usr/bin/env python3
"""Erzeugt das Startbild der Handy-App unter iOS (#507).

Bis hierher stand dort Flutters Platzhalter: ein durchsichtiger Punkt auf
weissem Grund, auch im Dunkelmodus. `flutter build ipa` warnt davor, und
zwischen Startbild und erstem Bild der App blitzte es im Dunkelmodus hell
auf.

Jetzt: das abgerundete Symbol der Desktop-App (dieselbe Quelle wie
tool/handy_symbole.py) mit 120 pt in der Mitte, dahinter die Farbe, mit der
die App beginnt – `colorScheme.surface` aus dem Farbsamen in
apps/mobil/lib/main.dart, hell #F8F9FF, dunkel #111418. Die Farbe liegt als
benannte Farbe „LaunchBackground“ im Asset-Katalog, das Storyboard
verweist darauf.

Aufruf aus dem Wurzelordner: python3 tool/handy_startbild.py
"""
import json
import os

from PIL import Image

QUELLE = 'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png'
KATALOG = 'apps/mobil/ios/Runner/Assets.xcassets'

# Das abgerundete Quadrat in der Quelle; ausserhalb ist sie durchsichtig.
FLAECHE = (80, 80, 944, 944)
PUNKTE = 120

HELL = (0xF8, 0xF9, 0xFF)
DUNKEL = (0x11, 0x14, 0x18)

quelle = Image.open(QUELLE).convert('RGBA').crop(FLAECHE)

bild = os.path.join(KATALOG, 'LaunchImage.imageset')
eintraege = []
for faktor in (1, 2, 3):
    name = 'LaunchImage.png' if faktor == 1 else f'LaunchImage@{faktor}x.png'
    seite = PUNKTE * faktor
    quelle.resize((seite, seite), Image.LANCZOS).save(
        os.path.join(bild, name), optimize=True)
    eintraege.append({'idiom': 'universal', 'filename': name,
                      'scale': f'{faktor}x'})
with open(os.path.join(bild, 'Contents.json'), 'w') as f:
    json.dump({'images': eintraege, 'info': {'version': 1, 'author': 'xcode'}},
              f, indent=2)
    f.write('\n')


def farbe(rgb):
    r, g, b = rgb
    return {'color-space': 'srgb', 'components': {
        'alpha': '1.000', 'red': f'0x{r:02X}', 'green': f'0x{g:02X}',
        'blue': f'0x{b:02X}'}}


grund = os.path.join(KATALOG, 'LaunchBackground.colorset')
os.makedirs(grund, exist_ok=True)
with open(os.path.join(grund, 'Contents.json'), 'w') as f:
    json.dump({'colors': [
        {'color': farbe(HELL), 'idiom': 'universal'},
        {'appearances': [{'appearance': 'luminosity', 'value': 'dark'}],
         'color': farbe(DUNKEL), 'idiom': 'universal'},
    ], 'info': {'author': 'xcode', 'version': 1}}, f, indent=2)
    f.write('\n')
print('fertig')
