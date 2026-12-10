import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:massdrive/core/constants/app_typography.dart';
import 'package:massdrive/core/theme/app_palette.dart';
import 'package:massdrive/features/advance_booking/domain/advance_contact.dart';
import 'package:massdrive/features/advance_booking/domain/advance_ride.dart';
import 'package:massdrive/features/call/domain/call_kind.dart';
import 'package:massdrive/features/call/presentation/controllers/call_availability.dart';
import 'package:massdrive/features/call/presentation/widgets/call_customer_button.dart';
import 'package:massdrive/features/chat/domain/entities/chat_vertical.dart';
import 'package:massdrive/features/chat/presentation/screens/chat_screen.dart';

/// "แชท" and "โทร" with the customer of a ride the driver holds, before
/// "กำลังไป" (BE v1.6.29). Nothing when the office turned pre-ride contact
/// off; greyed with "แชท/โทรหาลูกค้าได้ตั้งแต่ …" before
/// [AdvanceRide.contactOpensAt]. The backend still decides each request: a
/// refusal is shown by the chat / call itself.
class AdvanceContactBar extends ConsumerWidget {
  const AdvanceContactBar({super.key, required this.ride, required this.now});

  final AdvanceRide ride;
  final DateTime now;

  static const _customer = 'ผู้โดยสาร';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = advanceContactAt(ride, now);
    if (contact == AdvanceContact.off) return const SizedBox.shrink();
    final open = contact == AdvanceContact.open;
    final calling = ref.watch(
      callAvailabilityProvider.select((s) => s.canCall(ride.id)),
    );

    Widget button(String key, IconData icon, String label, VoidCallback? on) =>
        OutlinedButton.icon(
          key: ValueKey(key),
          onPressed: on,
          icon: Icon(icon, size: 18),
          label: Text(label, maxLines: 1),
        );

    final chat = button(
      'advance-contact-chat-${ride.id}',
      Icons.chat_bubble_outline,
      'แชท',
      open
          ? () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ChatScreen(
                  jobId: ride.id,
                  passengerName: _customer,
                  vertical: ChatVertical.ride,
                ),
              ),
            )
          : null,
    );
    final call = open
        ? CallCustomerButton(
            kind: CallKind.ride,
            jobId: ride.id,
            customerName: _customer,
            builder: (context, onCall) => button(
              'advance-contact-call-${ride.id}',
              Icons.phone_outlined,
              'โทรฟรี',
              onCall,
            ),
          )
        : button(
            'advance-contact-call-${ride.id}',
            Icons.phone_outlined,
            'โทรฟรี',
            null,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!open) ...[
          Text(
            advanceContactOpensText(ride.contactOpensAt!, now),
            key: ValueKey('advance-contact-opens-${ride.id}'),
            style: AppTypography.caption5.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Row(
          children: [
            Expanded(child: chat),
            if (calling) ...[const SizedBox(width: 10), Expanded(child: call)],
          ],
        ),
      ],
    );
  }
}
