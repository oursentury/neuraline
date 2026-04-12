import 'package:flutter/material.dart';
import 'package:hux/hux.dart';
import 'package:window_manager/window_manager.dart';

class TitleBar extends StatefulWidget {
  final List<Widget>? titleBarButtons;
  const TitleBar({super.key, this.titleBarButtons});
  @override
  State<TitleBar> createState() => _DashTitlebarState();
}

class _DashTitlebarState extends State<TitleBar> {
  bool isMaximized = false;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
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
            child: HuxButton(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey,
                ),
                height: 10,
                width: 10,
              ),
              onPressed: () => windowManager.minimize(),
            ),
          ),
          SizedBox(width: 5),
          Container(
            alignment: Alignment.center,
            child: HuxButton(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey,
                ),
                height: 10,
                width: 10,
              ),
              onPressed: () async {
                if (await windowManager.isMaximized()) {
                  await windowManager.unmaximize();
                  setState(() {
                    isMaximized = false;
                  });
                } else {
                  await windowManager.maximize();
                  setState(() {
                    isMaximized = true;
                  });
                }
              },
            ),
          ),
          SizedBox(width: 5),
          Container(
            alignment: Alignment.center,
            child: HuxButton(
              variant: .ghost,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.redAccent,
                ),
                height: 10,
                width: 10,
              ),
              onPressed: () async {
                try {
                  final statusMessage = ValueNotifier<String>(
                    'Detaching instance...',
                  );

                  context.showHuxSnackbar(
                    message: statusMessage.value,
                  );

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
