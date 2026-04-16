import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:window_manager/window_manager.dart';

sealed class WindowState {}

class WindowMinimized extends WindowState {}

class WindowMaximized extends WindowState {}

class WindowRestored extends WindowState {}

class WindowStateCubit extends Cubit<WindowState> {
  WindowStateCubit() : super(WindowRestored());

  Future<void> minimize() async {
    await windowManager.minimize();
    emit(WindowMinimized());
  }

  Future<void> maximize() async {
    await windowManager.maximize();
    emit(WindowMaximized());
  }

  Future<void> restore() async {
    await windowManager.restore();
    emit(WindowRestored());
  }
}
