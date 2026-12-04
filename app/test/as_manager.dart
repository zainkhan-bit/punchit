import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:punchit_app/models/models.dart';
import 'package:punchit_app/providers/order_provider.dart';

/// Admin screens need a logged-in manager or owner.
Widget asManager(Widget child) => ChangeNotifierProvider(
      create: (_) => OrderProvider()
        ..login(const Staff(id: 5, employeeCode: 'M201', name: 'Zain', role: StaffRoles.manager)),
      child: child,
    );
