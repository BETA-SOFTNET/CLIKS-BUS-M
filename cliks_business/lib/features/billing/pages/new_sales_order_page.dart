import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/navigation/navigation_provider.dart';
import '../sales_orders/widgets/sales_order_form_dialog.dart';

class NewSalesOrderPage extends ConsumerWidget {
  const NewSalesOrderPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 950;
    return Material(
      color: Colors.transparent,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: isMobile ? double.infinity : 820,
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 20,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: SalesOrderFormDialog(
            asDialog: false,
            onCancel: () =>
                ref.read(navigationProvider.notifier).setRoute(AppRoute.sales),
            onSaved: (_) =>
                ref.read(navigationProvider.notifier).setRoute(AppRoute.sales),
          ),
        ),
      ),
    );
  }
}
