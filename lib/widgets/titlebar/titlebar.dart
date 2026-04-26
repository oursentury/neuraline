import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/widgets/titlebar/logic/window_state.dart';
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
    return BlocBuilder<WindowStateCubit, WindowState>(
      builder: (context, state) {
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
                  onPressed: () => context.read<WindowStateCubit>().minimize(),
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
                    if (context.read<WindowStateCubit>().state is WindowMaximized) {
                      await context.read<WindowStateCubit>().restore();
                      setState(() {
                        isMaximized = false;
                      });
                    } else {
                      await context.read<WindowStateCubit>().maximize();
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
                      context.showHuxSnackbar(message: statusMessage.value);

                      await Future.delayed(const Duration(seconds: 1));
                      statusMessage.value = 'Compressing session data...';
                      context.mounted ? context.showHuxSnackbar(message: statusMessage.value, duration: const Duration(seconds: 6000)) : null;
                      context.mounted ? await context.read<NeuralineCubit>().close() : null;

                      await Future.delayed(const Duration(seconds: 1));
                      statusMessage.value = 'Shutting Engine down...';
                      context.mounted ? context.showHuxSnackbar(message: statusMessage.value, duration: const Duration(seconds: 5)) : null;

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
      },
    );
  }
}
