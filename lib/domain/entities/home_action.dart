import 'package:chess_prove/domain/entities/home_message.dart';
import 'package:chess_prove/domain/entities/home_target.dart';

/// A suggestion shown at the top of the home screen.
///
/// The domain only says *what* is suggested and with which data; the
/// presentation layer decides the wording and the destination.
///
/// A line of the home screen: a [message] and, optionally, the [target] of
/// its single button.
class HomeAction {
  final HomeMessage message;
  final HomeTarget? target;

  const HomeAction(this.message, [this.target]);
}
