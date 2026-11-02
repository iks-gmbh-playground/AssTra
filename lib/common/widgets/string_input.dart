import 'package:flutter/material.dart';

/// A text input. The text is kept by the input itself; every change is reported through [onChanged], the owner keeps
/// what it needs from there. [initValue] is the text at the start only.
class AsstraStringInput extends StatefulWidget {
  final String name;
  final String initValue;
  /// a text area that grows with the number of lines of the entered text
  final bool multiline;
  /// an empty input is marked as error; the input is not inside a Form, so a validator would never run
  final bool required;
  final ValueChanged<String>? onChanged;

  const AsstraStringInput( {required this.name,
                            required this.initValue,
                            this.onChanged,
                            this.multiline = false,
                            this.required = false,
                            super.key} );

  @override State<AsstraStringInput> createState() => _AsstraStringInputState();
}

class _AsstraStringInputState extends State<AsstraStringInput> {
  late String _value = widget.initValue;

  @override
  Widget build(BuildContext context) {

    return TextFormField(
        onChanged: onChanged,
        initialValue: widget.initValue,
        decoration: InputDecoration(
            labelText: widget.name,
            fillColor: Colors.white,
            errorText: widget.required && _value.trim().isEmpty ? "Name cannot be empty" : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.multiline ? 12.0 : 25.0),
              borderSide: const BorderSide(),
            )
        ),
        keyboardType: widget.multiline ? TextInputType.multiline : TextInputType.text,
        minLines: widget.multiline ? 1 : null,
        maxLines: widget.multiline ? null : 1,
        style: const TextStyle(),
    );
  }

  void onChanged(String value) {
    setState(() => _value = value);
    widget.onChanged?.call(value);
  }
}
