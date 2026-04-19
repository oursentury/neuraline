import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_gemma/core/api/flutter_gemma.dart';
import 'package:neuraline/core/home.dart';
import 'package:neuraline/core/models/objectbox/boxstore.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/logic/notelist.dart';
import 'package:neuraline/widgets/sidebar/logic/bar_state.dart';
import 'package:neuraline/widgets/titlebar/logic/window_state.dart';
import 'app.dart';
import 'package:window_manager/window_manager.dart';

late ObjectBoxStore objectbox;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  objectbox = await ObjectBoxStore.init();
  await FlutterGemma.initialize();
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
        RepositoryProvider(create: (context) => NoteRepository(objectbox)),

              // 2. Provide the Cubit, injecting the Repository and your GlobalKey
              BlocProvider(
                create: (context) => NeuralineCubit(
                  context.read<NoteRepository>(),
                  sphereKey,
                )..initialize(context),
              ),
        BlocProvider(create: (context) => SidebarCubit(),),
        BlocProvider(create: (context) => WindowStateCubit(),),
        BlocProvider(create: (context) => NoteListCubit(context.read<NoteRepository>())),
      ],
      child: NeuralineApp(),
    ),
  );
}
