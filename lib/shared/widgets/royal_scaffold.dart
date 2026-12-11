import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_assets.dart';
import 'palace_backdrop.dart';

/// Responsive portrait scaffold with layered Indian palace backdrop and max-width framing.
class RoyalScaffold extends StatelessWidget {
  const RoyalScaffold({
    super.key,
    required this.body,
    this.title,
    this.showBackButton = true,
    this.actions,
    this.scene = PalaceScene.nightPalace,
    this.scrimOpacity = 0.40,
  });

  final Widget body;
  final String? title;
  final bool showBackButton;
  final List<Widget>? actions;
  final PalaceScene scene;
  final double scrimOpacity;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: title == null
          ? null
          : AppBar(
              automaticallyImplyLeading: showBackButton,
              title: Text(
                title!,
                overflow: TextOverflow.ellipsis,
              ),
              actions: actions,
            ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          PalaceBackdrop(scene: scene, scrimOpacity: scrimOpacity),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth >= 600 ? 28.0 : 16.0;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 12,
                      ),
                      child: body,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
