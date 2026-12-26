/// Shared building blocks of the Olimpin game apps.
///
/// Assets are NOT bundled here: the host app provides `assets/sfx/*.wav` and the Poppins / Hind Siliguri / Comfortaa fonts in its
/// own pubspec, under the same paths as before (see the README). Keeping the asset keys unchanged is what lets Shorebird patches
/// keep working on apps that were released before this package existed.
library;

export 'src/app/game_app.dart';
export 'src/games/ball_physics.dart';
export 'src/games/best_store.dart';
export 'src/games/illustrate.dart';
export 'src/games/mesh3d.dart';
export 'src/games/play_kit.dart';
export 'src/games/render3d.dart';
export 'src/i18n.dart';
export 'src/sfx.dart';
export 'src/store.dart';
export 'src/theme/palette.dart';
export 'src/theme/theme.dart';
export 'src/updates/patch_service.dart';
export 'src/widgets/background.dart';
export 'src/widgets/common.dart';
export 'src/widgets/game_splash.dart';
export 'src/widgets/glass.dart';
export 'src/widgets/motion.dart';
export 'src/widgets/patch_label.dart';
export 'src/widgets/tap.dart';
