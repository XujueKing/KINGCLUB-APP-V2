import 'package:flutter/material.dart';

const kingCheckoutBackground = Color(0xFF111111);
const kingCheckoutSurface = Color(0xFF202020);
const kingCheckoutAccent = Color(0xFFC8BCA5);

class KingCheckoutPanel extends StatelessWidget {
  const KingCheckoutPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = const EdgeInsets.only(bottom: 16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding, margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Material(
      color: kingCheckoutSurface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: padding,
        child: SizedBox(
          width: double.infinity,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class KingCheckoutFooter extends StatelessWidget {
  const KingCheckoutFooter({
    super.key,
    required this.amountLabel,
    required this.amount,
    required this.action,
    required this.onPressed,
  });

  final String amountLabel, amount, action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: kingCheckoutBackground,
      border: Border(top: BorderSide(color: Colors.white12)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  amountLabel,
                  style: const TextStyle(color: Colors.white60),
                ),
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 5,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: kingCheckoutAccent,
                foregroundColor: Colors.black,
                minimumSize: const Size(0, 52),
                shape: const StadiumBorder(),
                textStyle: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              child: Text(action, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    ),
  );
}
