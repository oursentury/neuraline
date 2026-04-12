import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/widgets/sidebar/logic/bar_state.dart';
import 'app.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  const windowOptions = WindowOptions(
    size: Size(1400, 800),
    minimumSize: Size(1400, 800),
    center: true,
    backgroundColor: Colors.transparent,
    titleBarStyle: TitleBarStyle.hidden,
    skipTaskbar: false,
  );
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => NeuralineCubit()..initialize()),
        BlocProvider(create: (context) => SidebarCubit(),)
      ],
      child: NeuralineApp(),
    ),
  );
}
