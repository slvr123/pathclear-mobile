import 'package:flutter/material.dart';
import '../controllers/companion_controller.dart';
import 'components.dart';

class DemoNotice extends StatelessWidget {
  const DemoNotice({super.key});
  @override
  Widget build(BuildContext context) => const Text(
    'Demo device · Simulated status and guidance',
    style: TextStyle(fontSize: 13),
  );
}

class CompanionRow extends StatelessWidget {
  const CompanionRow({
    super.key,
    required this.title,
    required this.icon,
    this.value,
    this.onTap,
  });
  final String title;
  final String? value;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
    leading: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
    ),
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -.2,
      ),
    ),
    subtitle: value == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              value!,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
    trailing: const Icon(Icons.chevron_right, size: 20),
    onTap: onTap,
  );
}

class DeviceBadge extends StatelessWidget {
  const DeviceBadge({
    super.key,
    required this.label,
    required this.icon,
    this.semanticLabel,
  });
  final String label;
  final IconData icon;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest.withValues(alpha: .8),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: scheme.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceStatusLine extends StatelessWidget {
  const DeviceStatusLine(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$label, $value',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelWidget = Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          );
          final valueWidget = Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          );
          if (constraints.maxWidth < 240 ||
              MediaQuery.textScalerOf(context).scale(16) > 24) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelWidget, const SizedBox(height: 4), valueWidget],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: labelWidget),
              const SizedBox(width: 16),
              Expanded(child: valueWidget),
            ],
          );
        },
      ),
    ),
  );
}

class PreferenceChoices<T> extends StatelessWidget {
  const PreferenceChoices({
    super.key,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enabled = true,
  });
  final String title;
  final T value;
  final List<({T value, String label, String? description})> options;
  final ValueChanged<T> onChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),
        RadioGroup<T>(
          groupValue: value,
          onChanged: (next) {
            if (enabled && next != null) onChanged(next);
          },
          child: Column(
            children: [
              for (final option in options)
                RadioListTile<T>(
                  value: option.value,
                  enabled: enabled,
                  contentPadding: EdgeInsets.zero,
                  title: Text(option.label),
                  subtitle: option.description == null
                      ? null
                      : Text(option.description!),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class PreferenceSwitch extends StatelessWidget {
  const PreferenceSwitch({
    super.key,
    required this.label,
    this.description,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: description == null ? null : Text(description!),
    value: value,
    onChanged: onChanged,
  );
}

class CompanionMessage extends StatelessWidget {
  const CompanionMessage({super.key, required this.controller});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Separate live regions, so a new notice is announced while an error stays shown.
        for (final text in [controller.error, controller.notice])
          if (text != null) Semantics(liveRegion: true, child: Text(text)),
        TextButton(
          onPressed: controller.dismissMessage,
          child: Text(
            controller.settings.tr('Dismiss message', 'Isara ang mensahe'),
          ),
        ),
      ],
    ),
  );
}

class CompanionBody extends StatelessWidget {
  const CompanionBody({
    super.key,
    required this.controller,
    required this.children,
  });
  final CompanionController controller;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: ReadingOrderTraversalPolicy(),
    child: PageBody(
      children: [
        if (controller.error != null || controller.notice != null)
          CompanionMessage(controller: controller),
        ...children,
      ],
    ),
  );
}

class StopAction extends StatelessWidget {
  const StopAction(this.controller, {super.key});
  final CompanionController controller;
  @override
  Widget build(BuildContext context) {
    final t = controller.settings.tr;
    return Semantics(
      label: t('Stop phone alerts', 'Itigil ang mga babala ng telepono'),
      button: true,
      excludeSemantics: true,
      onTap: controller.stopGuidance,
      child: TextButton.icon(
        onPressed: controller.stopGuidance,
        icon: const Icon(Icons.stop_circle_outlined),
        label: Text(t('Stop', 'Itigil')),
      ),
    );
  }
}

void openCompanionPage(
  BuildContext context,
  CompanionController controller,
  String title,
  Widget Function() page,
) {
  controller.stopReading();
  Navigator.of(context)
      .push(
        MaterialPageRoute<void>(
          builder: (_) => ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Scaffold(
              appBar: AppBar(
                title: Text(title),
                actions: [
                  if (controller.live != null && controller.guidanceRunning)
                    StopAction(controller),
                ],
              ),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: page(),
                  ),
                ),
              ),
            ),
          ),
        ),
      )
      .then((_) => controller.stopReading());
}
