import 'package:flutter/material.dart';

class InstructionsScreen extends StatelessWidget {
  const InstructionsScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.details,
    required this.buttonLabel,
    required this.onContinue,
  });

  final IconData icon;
  final String title;
  final String description;
  final List<String> details;
  final String buttonLabel;
  final void Function(BuildContext) onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Icon(icon, size: 76, color: theme.colorScheme.primary),
          const SizedBox(height: 24),
          Text(title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: 12),
          Text(description, textAlign: TextAlign.center),
          const SizedBox(height: 28),
          ...details.map(
            (detail) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_outline,
                      color: theme.colorScheme.primary, size: 21),
                  const SizedBox(width: 12),
                  Expanded(child: Text(detail)),
                ],
              ),
            ),
          ),
          const Spacer(),
          FilledButton(
            onPressed: () => onContinue(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
