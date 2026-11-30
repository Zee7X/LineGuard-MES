import 'package:material_ui/material_ui.dart';

/// Password input with a show/hide (eye) toggle. Used for login, e-signatures, unlock and admin resets.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.autofocus = false,
    this.validator,
    this.onSubmitted,
    this.prefixIcon = true,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final bool prefixIcon;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        autofocus: widget.autofocus,
        obscureText: !_visible,
        enableSuggestions: false,
        autocorrect: false,
        keyboardType: TextInputType.visiblePassword,
        validator: widget.validator,
        onFieldSubmitted: widget.onSubmitted,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: widget.prefixIcon ? const Icon(Icons.lock_outline_rounded) : null,
          suffixIcon: IconButton(
            tooltip: _visible ? 'Hide password' : 'Show password',
            icon: Icon(_visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
      );
}
