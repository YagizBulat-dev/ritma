import 'package:flutter/material.dart';

class CheckInButton extends StatefulWidget {
  const CheckInButton({super.key, required this.checked, required this.onTap});
  final bool checked;
  final Future<void> Function() onTap;
  @override
  State<CheckInButton> createState() => _CheckInButtonState();
}

class _CheckInButtonState extends State<CheckInButton> {
  bool _pulse = false;
  bool _busy = false;
  Future<void> _tap() async {
    if (_busy) return;
    setState(() {
      _pulse = true;
      _busy = true;
    });
    try {
      await widget.onTap();
    } finally {
      if (mounted) {
        setState(() {
          _pulse = false;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pulse ? 1.16 : 1,
    duration: const Duration(milliseconds: 400),
    curve: Curves.easeOut,
    child: IconButton.filledTonal(
      tooltip: _busy
          ? 'İşaretleme kaydediliyor'
          : widget.checked
          ? 'İşareti kaldır'
          : 'Tamamlandı olarak işaretle',
      onPressed: _busy ? null : _tap,
      icon: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              widget.checked
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
            ),
    ),
  );
}
