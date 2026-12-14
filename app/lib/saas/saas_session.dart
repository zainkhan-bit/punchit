import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'saas_models.dart';
import 'saas_service.dart';

/// Contact shown to owners whose restaurant is pending, expired or suspended.
/// Change these to the platform owner's own details.
class PlatformContact {
  static const name = 'PunchIt';
  static const email = 'muhammadzainkhan009@gmail.com';
}

/// The restaurant this phone works for, and whether it is the owner's account or a linked device.
class SaasSession {
  SaasSession({
    required this.service,
    required this.tenantId,
    required this.isOwner,
    required this.tenant,
  });

  final SaasService service;
  final String tenantId;
  final bool isOwner;

  /// The restaurant as it is now (status, plan, access date).
  final ValueListenable<Tenant?> tenant;

  /// Owner: sign out of the e-mail account. Device: leave the restaurant.
  Future<void> leave() => isOwner ? service.signOut() : service.unlinkThisDevice(tenantId);

  /// The session when the app runs as the PunchIt SaaS; null in demo mode and tests.
  static SaasSession? of(BuildContext context, {bool listen = false}) {
    try {
      return Provider.of<SaasSession?>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }
}

String formatDay(DateTime? d) {
  if (d == null) return '—';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String accessLabel(TenantAccess a) => switch (a) {
      TenantAccess.pending => 'Pending approval',
      TenantAccess.active => 'Active',
      TenantAccess.expired => 'Expired',
      TenantAccess.suspended => 'Suspended',
      TenantAccess.rejected => 'Rejected',
    };
