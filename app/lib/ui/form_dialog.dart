import 'package:material_ui/material_ui.dart' hide Card;

/// An [AlertDialog] for anything you type into, that stays readable when a
/// phone's on-screen keyboard opens (#90).
///
/// - Its content scrolls instead of squeezing together or overflowing, and
///   the focused field is scrolled into view.
/// - While the keyboard is up it sits at the top of the space left, so it
///   moves once when the keyboard opens instead of drifting while the
///   keyboard slides in.
/// - On short screens (or above a keyboard) it uses less margin and padding,
///   so more of the form fits.
class FormDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  const FormDialog({super.key, this.title, this.content, this.actions});

  /// Height left for the dialog below which it tightens its spacing.
  static const shortHeight = 520.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom > 0;
    final short = mq.size.height - mq.viewInsets.bottom < shortHeight;
    return AlertDialog(
      title: title,
      content: content,
      actions: actions,
      scrollable: true,
      alignment: keyboard ? Alignment.topCenter : null,
      insetPadding: EdgeInsets.symmetric(
        horizontal: short ? 16 : 40,
        vertical: short ? 8 : 24,
      ),
      titlePadding: short ? const EdgeInsets.fromLTRB(20, 16, 20, 0) : null,
      contentPadding: short ? const EdgeInsets.fromLTRB(20, 12, 20, 8) : null,
      actionsPadding: short ? const EdgeInsets.fromLTRB(20, 0, 20, 12) : null,
    );
  }
}
