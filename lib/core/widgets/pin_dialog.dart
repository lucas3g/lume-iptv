import 'package:material_ui/material_ui.dart';

/// Pede o PIN e devolve true se correto. A validação é delegada ao [validate].
Future<bool> showPinDialog(
  BuildContext context, {
  required bool Function(String pin) validate,
  String title = 'Digite o PIN',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _PinDialog(title: title, validate: validate),
  );
  return result ?? false;
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title, required this.validate});

  final String title;
  final bool Function(String pin) validate;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.validate(_controller.text)) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = 'PIN incorreto');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(errorText: _error, counterText: ''),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('OK')),
      ],
    );
  }
}
