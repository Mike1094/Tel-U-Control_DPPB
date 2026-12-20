import 'package:flutter_bloc/flutter_bloc.dart';

/// Mengelola indeks tab aktif pada BottomNavigationBar HomeScreen.
class NavigationCubit extends Cubit<int> {
  NavigationCubit([super.initialIndex = 0]);

  void setIndex(int index) => emit(index);

  void reset() => emit(0);
}
