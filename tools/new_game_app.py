#!/usr/bin/env python3
"""Turns a game of the hub into its own app, using apps/chess as the template.

usage: new_game_app.py <id> <Title> <TitleBn> <Label> <tagline> <taglineBn> <ScreenClass> <colour1> <colour2>
   e.g. new_game_app.py carrom Carrom ক্যারম "Olimpin Carrom" "Flick ..." "..." CarromGameScreen '#F59E0B' '#7C2D12'

What it does (run from the repo root, with Flutter and Shorebird on PATH):
  1. moves lib/bw/games/<id>_game.dart into packages/olimpin_<id>/ and rewires the hub (registry, tests, pubspec),
  2. copies apps/chess to apps/<id> and renames package id, labels and colours,
  3. draws the launcher icon from the game's illustration,
  4. creates the app's own Shorebird app (shorebird init).
Building the release is left to the caller (ship step).
"""
import os, re, shutil, subprocess, sys

gid, title, title_bn, label, tagline, tagline_bn, screen, c1, c2 = sys.argv[1:10]
root = os.getcwd()
pkg = f'packages/olimpin_{gid}'
app = f'apps/{gid}'
run = lambda cmd, cwd=None, env=None: subprocess.run(cmd, cwd=cwd, check=True, env={**os.environ, **(env or {})})
def sub(p, a, b):
    s = open(p).read()
    open(p, 'w').write(s.replace(a, b))

# ---- 1. package + hub rewiring
os.makedirs(f'{pkg}/lib/src', exist_ok=True)
if os.path.exists(f'lib/bw/games/{gid}_game.dart'):
    run(['git', 'mv', f'lib/bw/games/{gid}_game.dart', f'{pkg}/lib/src/{gid}_game.dart'])
shutil.copy('packages/olimpin_chess/analysis_options.yaml', f'{pkg}/analysis_options.yaml')
open(f'{pkg}/pubspec.yaml', 'w').write(open('packages/olimpin_chess/pubspec.yaml').read().replace('olimpin_chess', f'olimpin_{gid}').replace(
    'The Chess game of Olimpin (engine, 3D board, screen).', f'The {title} game of Olimpin.').replace('Used by the Olimpin hub and by the stand-alone Chess app.', f'Used by the Olimpin hub and by the stand-alone {title} app.'))
open(f'{pkg}/lib/olimpin_{gid}.dart', 'w').write(f"/// The {title} game: [{screen}] is the playable screen.\nlibrary;\n\nexport 'src/{gid}_game.dart';\n")
reg = 'lib/bw/games/game_registry.dart'
sub(reg, f"import '{gid}_game.dart';", f"import 'package:olimpin_{gid}/olimpin_{gid}.dart';")
sub('pubspec.yaml', '  olimpin_chess:\n    path: packages/olimpin_chess\n', f'  olimpin_chess:\n    path: packages/olimpin_chess\n  olimpin_{gid}:\n    path: packages/olimpin_{gid}\n') if f'olimpin_{gid}:' not in open('pubspec.yaml').read() else None
t = open('test/games_test.dart').read()
t = t.replace(f"import 'package:king_games/bw/games/{gid}_game.dart';", f"import 'package:olimpin_{gid}/olimpin_{gid}.dart';")
open('test/games_test.dart', 'w').write(t)

# ---- 2. the app, from the Chess template
if os.path.exists(app): shutil.rmtree(app)
def skip(d, names):
    return [n for n in names if n in ('build', '.dart_tool', 'local.properties', 'pubspec.lock', 'shorebird.yaml', 'GeneratedPluginRegistrant.java') or n.endswith('.iml')] + (['fonts', 'sfx'] if os.path.basename(d) == 'assets' else [])
shutil.copytree('apps/chess', app, ignore=skip)
for dirpath, _, files in os.walk(app):
    for f in files:
        p = os.path.join(dirpath, f)
        if f.endswith(('.png', '.jar')): continue
        try:
            s = open(p).read()
        except UnicodeDecodeError:
            continue  # a binary file
        s2 = s.replace('com.kinggames.chess', f'com.kinggames.{gid}').replace('olimpin_chess_app', f'olimpin_{gid}_app').replace('packages/olimpin_chess', f'packages/olimpin_{gid}').replace('olimpin_chess:', f'olimpin_{gid}:').replace('package:olimpin_chess/olimpin_chess.dart', f'package:olimpin_{gid}/olimpin_{gid}.dart')
        if s2 != s: open(p, 'w').write(s2)
old = f'{app}/android/app/src/main/kotlin/com/kinggames/chess'
shutil.move(old, f'{app}/android/app/src/main/kotlin/com/kinggames/{gid}')
sub(f'{app}/pubspec.yaml', 'description: "Olimpin Chess - free chess against the computer, offline."', f'description: "{label} - free, offline."')
sub(f'{app}/android/app/src/main/AndroidManifest.xml', 'android:label="Olimpin Chess"', f'android:label="{label}"')
sub(f'{app}/android/app/src/main/res/values/colors.xml', '#1E1B4B', c2.upper())
q = lambda s: s.replace('\\', '\\\\').replace("'", "\\'")
open(f'{app}/lib/main.dart', 'w').write(f"""import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';
import 'package:olimpin_{gid}/olimpin_{gid}.dart';

void main() => runOlimpinGame({gid}Spec);

const {gid}Spec = GameAppSpec(
  id: '{gid}',
  title: '{q(title)}',
  titleBn: '{q(title_bn)}',
  tagline: '{q(tagline)}',
  taglineBn: '{q(tagline_bn)}',
  heroId: 'i_{gid}',
  accent: Color(0xFF{c1.lstrip('#').upper()}),
  builder: _play,
);

Widget _play(BuildContext context) => const {screen}();
""")
t = open(f'{app}/test/chess_app_test.dart').read()
os.remove(f'{app}/test/chess_app_test.dart')
t = t.replace('chessSpec', f'{gid}Spec').replace('ChessGameScreen', screen).replace("find.text('Chess')", f"find.text('{q(title)}')").replace('Chess app', f'{label} app').replace('chess board', 'game').replace("BestScores.reset();", "BestScores.reset();")
open(f'{app}/test/{gid}_app_test.dart', 'w').write(t)

# ---- 3. icon from the game's illustration
hero = f'/tmp/hero_{gid}.png'
run(['flutter', 'test', 'tool/render_hero_test.dart'], cwd='packages/olimpin_core', env={'ICON_ID': f'i_{gid}', 'ICON_OUT': hero})
for d in os.listdir(f'{app}/android/app/src/main/res'):
    if d.startswith('mipmap-'):
        for f in os.listdir(f'{app}/android/app/src/main/res/{d}'):
            if f.endswith('.png'): os.remove(f'{app}/android/app/src/main/res/{d}/{f}')
run(['python3', 'tools/make_icons.py', app, hero, c1, c2])

# ---- 4. assets, packages, Shorebird app
run(['tools/sync_assets.sh', gid])
run(['flutter', 'pub', 'get'], cwd=app)
run(['shorebird', 'init', '--force', '--display-name', label], cwd=app)
print('done:', app)
