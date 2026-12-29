import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Le client conteste une prestation, ou le prestataire donne sa version.
class DisputeScreen extends StatefulWidget {
  final String bookingId;

  /// Renseigné quand le prestataire répond.
  final String? disputeId;
  final String? statement;
  const DisputeScreen(
      {super.key, required this.bookingId, this.disputeId, this.statement});
  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  static const _reasons = {
    'not_done': 'La prestation n’a pas eu lieu',
    'not_as_described': 'Elle ne correspondait pas à la description',
    'behaviour': 'Le comportement du prestataire',
    'no_show_contested': 'J’étais présent, malgré l’absence signalée',
    'other': 'Autre chose',
  };
  final _text = TextEditingController();
  String? _reason;
  String? _error;
  bool _sending = false;

  bool get _answering => widget.disputeId != null;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_answering && _reason == null) {
      setState(() => _error = 'Choisissez ce qui s’est passé.');
      return;
    }
    if (_text.text.trim().length < 10) {
      setState(() => _error = 'Décrivez la situation en quelques mots.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (_answering) {
        await ApiService.put('/disputes/${widget.disputeId}/answer',
            {'answer': _text.text.trim()});
      } else {
        await ApiService.post('/disputes', {
          'bookingId': widget.bookingId,
          'category': _reason,
          'statement': _text.text.trim()
        });
      }
      if (!mounted) return;
      showNote(context, 'C’est envoyé. Notre équipe va décider.');
      safePop(context, fallback: '/booking-detail/${widget.bookingId}');
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = PaymentService.message(e);
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
          title: _answering ? 'Votre version' : 'Contester',
          fallback: '/booking-detail/${widget.bookingId}',
          action: CustomButton(
              text: _answering ? 'Envoyer ma version' : 'Envoyer',
              isLoading: _sending,
              onPressed: _send),
          children: [
            if (_answering) ...[
              const Heading('Le client dit'),
              Block(
                  child: Text(widget.statement ?? '',
                      style: const TextStyle(fontSize: 16, height: 1.5))),
            ] else ...[
              const Heading('Que s’est-il passé ?'),
              for (final reason in _reasons.entries)
                _choice(reason.key, reason.value),
            ],
            const Heading('Racontez'),
            TextField(
                controller: _text,
                minLines: 5,
                maxLines: 10,
                maxLength: 3000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    hintText: 'Ce qui était prévu, ce qui s’est passé, à quelle heure…')),
            if (_error != null)
              Text(_error!,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.error)),
            const SizedBox(height: 8),
            const Text(
                'Notre équipe lit les deux versions avant de décider. L’autre personne verra la décision.',
                style: TextStyle(fontSize: 14, color: AppColors.textMedium)),
          ]);

  Widget _choice(String key, String label) {
    final selected = _reason == key;
    return Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: InkWell(
            onTap: () => setState(() => _reason = key),
            child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider))),
                child: Row(children: [
                  Icon(selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textLight),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 16,
                              color: AppColors.textDark,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400))),
                ]))));
  }
}
