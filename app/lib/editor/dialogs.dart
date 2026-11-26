import 'package:flutter/widgets.dart';
import 'package:mauna/mauna.dart';
import '../l10n/app_localizations.dart';
import '../widgets/app_dialog.dart';

const double alertWidth = 420;

class _Alert extends StatelessWidget {
  const _Alert({required this.title, required this.child});

  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: alertWidth),
      child: AppDialog(title: title, child: child),
    );
  }
}

Future<void> showMessageDialog({
  required BuildContext context,
  required String title,
  required String message,
}) {
  return showAppDialog<void>(
    context: context,
    builder: (BuildContext context) {
      final MaunaThemeData theme = MaunaThemeData.of(context);
      return _Alert(
        title: title,
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.lg),
          child: Text(message, style: theme.uiStyle),
        ),
      );
    },
  );
}

Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final bool? confirmed = await showAppDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      final MaunaThemeData theme = MaunaThemeData.of(context);
      return _Alert(
        title: title,
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(message, style: theme.uiStyle),
              SizedBox(height: theme.spacing.lg),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: theme.spacing.sm,
                runSpacing: theme.spacing.sm,
                children: <Widget>[
                  MaunaButton(
                    label: cancelLabel,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  MaunaButton(
                    label: confirmLabel,
                    prominent: true,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return confirmed ?? false;
}

enum UnsavedChoice { save, discard, cancel }

Future<UnsavedChoice> showUnsavedDialog({
  required BuildContext context,
  required String name,
}) async {
  final UnsavedChoice? choice = await showAppDialog<UnsavedChoice>(
    context: context,
    builder: (BuildContext context) {
      final MaunaThemeData theme = MaunaThemeData.of(context);
      final AppLocalizations l10n = AppLocalizations.of(context);
      return _Alert(
        title: l10n.unsavedTitle,
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.unsavedMessage(name), style: theme.uiStyle),
              SizedBox(height: theme.spacing.lg),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: theme.spacing.sm,
                runSpacing: theme.spacing.sm,
                children: <Widget>[
                  for (final UnsavedChoice option
                      in UnsavedChoice.values.reversed)
                    MaunaButton(
                      prominent: option == UnsavedChoice.save,
                      label: switch (option) {
                        UnsavedChoice.save => l10n.save,
                        UnsavedChoice.discard => l10n.discard,
                        UnsavedChoice.cancel => l10n.cancel,
                      },
                      onPressed: () => Navigator.of(context).pop(option),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return choice ?? UnsavedChoice.cancel;
}
