import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:forui/forui.dart';

class TitleBar extends ConsumerStatefulWidget {
  final List<Widget>? titleBarButtons;
  const TitleBar({super.key, this.titleBarButtons});
  @override
  ConsumerState<TitleBar> createState() => _DashTitlebarState();
}

class _DashTitlebarState extends ConsumerState<TitleBar> {
  bool _isMaximized = false;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      child: Row(
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12)),
          Expanded(
            child: DragToMoveArea(
              child: Container(
                // Ensure it takes up all available vertical space
                height: 30,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 10),
                // This ensures the area is "hit-testable"
                color: Colors.transparent,
              ),
            ),
          ),
          Container(
            alignment: Alignment.center,
            child: FButton.icon(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey
                ),
                height: 10,
                width: 10,
              ),
              onPress: () => windowManager.minimize(),
            ),
          ),
          SizedBox(width: 5),
          Container(
            alignment: Alignment.center,
            child: FButton.icon(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey
                ),
                height: 10,
                width: 10,
              ),
              onPress: () async {
                if (await windowManager.isMaximized()) {
                  await windowManager.unmaximize();
                  setState(() {
                    _isMaximized = false;
                  });
                } else {
                  await windowManager.maximize();
                  setState(() {
                    _isMaximized = true;
                  });
                }
              },
            ),
          ),
          SizedBox(width: 5),
          Container(
            alignment: Alignment.center,
            child: FButton.icon(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.redAccent
                ),
                height: 10,
                width: 10,
              ),
              onPress: () async {
                try {
                  final statusMessage = ValueNotifier<String>(
                    'Detaching instance...',
                  );

                  showFToast(
                    context: context,
                    alignment: FToastAlignment.topRight,
                    duration: const Duration(seconds: 5),
                    title: ValueListenableBuilder<String>(
                      valueListenable: statusMessage,
                      builder: (context, message, _) => Text(message),
                    ),
                    suffixBuilder: (context, entry) =>
                        const FCircularProgress(),
                  );

                  await Future.delayed(const Duration(seconds: 1));
                  statusMessage.value = 'Flushing offline data...';

                  await Future.delayed(const Duration(seconds: 1));
                  statusMessage.value = 'Shutting Engine down...';

                  await Future.delayed(const Duration(seconds: 2));
                  await windowManager.close();
                } catch (e) {
                  debugPrint(e.toString());
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
