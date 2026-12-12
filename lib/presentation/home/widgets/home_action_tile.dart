import 'package:material_ui/material_ui.dart';
import 'package:chess_prove/presentation/home/home_action_mapper.dart';

/// Row for one home action. It shows a chevron and is tappable only when
/// [onTap] is given.
class HomeActionTile extends StatelessWidget {
  final HomeActionView view;
  final VoidCallback? onTap;

  const HomeActionTile({super.key, required this.view, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(view.icon, color: view.color),
      title: Text(view.message),
      trailing: onTap == null
          ? null
          : Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.primary,
            ),
      onTap: onTap,
    );
  }
}
