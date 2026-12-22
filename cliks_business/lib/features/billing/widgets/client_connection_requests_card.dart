import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../audit_center/models/ca_models.dart';
import '../audit_center/providers/ca_state_provider.dart';

/// Displays live incoming client connection requests / invitations in
/// AuditHubPage -> Client Requests and lets the CA accept or reject them.
class ClientConnectionRequestsCard extends ConsumerStatefulWidget {
  const ClientConnectionRequestsCard({super.key});

  @override
  ConsumerState<ClientConnectionRequestsCard> createState() =>
      _ClientConnectionRequestsCardState();
}

class _ClientConnectionRequestsCardState
    extends ConsumerState<ClientConnectionRequestsCard> {
  String? _processingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(caStateProvider.notifier);
      notifier.fetchClientRequests();
      notifier.fetchInvitations();
    });
  }

  Future<void> _handleAccept(CaTeamRequestModel req) async {
    if (_processingId != null || req.id.isEmpty) return;
    setState(() => _processingId = req.id);
    try {
      await ref.read(caStateProvider.notifier).acceptClientRequest(req.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Accepted connection request from ${req.email.isNotEmpty ? req.email : req.name}.',
          ),
          backgroundColor: const Color(0xFF15803D),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to accept request: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  Future<void> _handleReject(CaTeamRequestModel req) async {
    if (_processingId != null || req.id.isEmpty) return;
    setState(() => _processingId = req.id);
    try {
      await ref.read(caStateProvider.notifier).rejectClientRequest(req.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Declined request from ${req.email.isNotEmpty ? req.email : req.name}.',
          ),
          backgroundColor: const Color(0xFF475569),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to reject request: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _processingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final caState = ref.watch(caStateProvider);
    final incoming = caState.incomingInvitations.data;
    final requests = caState.clientRequests.data;

    final merged = <CaTeamRequestModel>[];
    final seenIds = <String>{};
    for (final item in [...incoming, ...requests]) {
      final key = item.id.isNotEmpty
          ? item.id
          : '${item.email.toLowerCase()}_${item.status}';
      if (seenIds.add(key)) {
        merged.add(item);
      }
    }

    final isLoading =
        (caState.incomingInvitations.isLoading ||
            caState.clientRequests.isLoading) &&
        merged.isEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.userPlus,
                size: 18,
                color: Color(0xFF15803D),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Incoming Client Connection Requests',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${merged.length}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Refresh Requests',
                onPressed: () {
                  final notifier = ref.read(caStateProvider.notifier);
                  notifier.fetchClientRequests(force: true);
                  notifier.fetchInvitations(force: true);
                },
                icon: const Icon(
                  LucideIcons.refreshCw,
                  size: 15,
                  color: Color(0xFF475569),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Loading client requests...',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
            )
          else if (merged.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'No incoming client connection requests.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            )
          else
            Column(
              children: merged.map((req) {
                final st = req.status.toUpperCase();
                final isPending =
                    st == 'PENDING' || st == 'INVITED' || st == 'SENT';
                final isBusy = _processingId == req.id;
                final displayTitle = req.name.isNotEmpty
                    ? req.name
                    : (req.clientName.isNotEmpty ? req.clientName : req.email);
                final displayEmail = req.email.isNotEmpty
                    ? req.email
                    : req.clientEmail;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          LucideIcons.building2,
                          size: 18,
                          color: Color(0xFF15803D),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayTitle.isNotEmpty
                                  ? displayTitle
                                  : 'Client Request',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (displayEmail.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                displayEmail,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (isPending) ...[
                        OutlinedButton(
                          onPressed: isBusy ? null : () => _handleReject(req),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFECACA)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Reject',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: isBusy ? null : () => _handleAccept(req),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            isBusy ? 'Processing...' : 'Accept',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ] else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: st == 'ACCEPTED' || st == 'CONNECTED'
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            st,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: st == 'ACCEPTED' || st == 'CONNECTED'
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
