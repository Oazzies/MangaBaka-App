part of 'publisher_showcase_card.dart';

/// The covers edge to edge, sinking into the card, with the logo standing half over them.
class _Frame extends StatelessWidget {
  final double radius;
  final Color fill;
  final Widget Function(BuildContext context, int index) slot;
  final Widget logo;
  final Widget name;
  final Widget meta;

  const _Frame({
    required this.radius,
    required this.fill,
    required this.slot,
    required this.logo,
    required this.name,
    required this.meta,
  });

  /// Four 2:3 covers side by side.
  static const double stripRatio = PublisherCovers.perPublisher * 2 / 3;

  static const double logoSize = 54;
  static const double nameSize = 14.5;
  static const double metaSize = 12;
  static const double line = 1.3;
  static const double _pad = 12;
  static const double _ring = 3;

  static double bodyHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(nameSize + metaSize) * line +
      _pad +
      8;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: AnimatedContainer(
      duration: AppMotion.fast,
      color: fill,
      child: Stack(
        children: [
          Column(
            children: [
              AspectRatio(
                aspectRatio: stripRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < PublisherCovers.perPublisher; i++)
                          Expanded(child: slot(context, i)),
                      ],
                    ),
                    AnimatedContainer(
                      duration: AppMotion.fast,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.35, 1],
                          colors: [fill.withValues(alpha: 0), fill],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            left: _pad - _ring,
            right: _pad,
            bottom: _pad - _ring,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  padding: const EdgeInsets.all(_ring),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(12 + _ring),
                  ),
                  child: logo,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _ring),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [name, meta],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class PublisherShowcaseSkeleton extends StatelessWidget {
  final double radius;

  const PublisherShowcaseSkeleton({super.key, required this.radius});

  @override
  Widget build(BuildContext context) => _Frame(
    radius: radius,
    fill: context.colors.surface,
    slot: (_, _) => const MbSkeleton(radius: 0),
    logo: const MbSkeleton(
      width: _Frame.logoSize,
      height: _Frame.logoSize,
      radius: 12,
    ),
    name: MbSkeleton.line(
      context,
      fontSize: _Frame.nameSize,
      widthFactor: 0.7,
      lineHeight: _Frame.line,
    ),
    meta: MbSkeleton.line(
      context,
      fontSize: _Frame.metaSize,
      widthFactor: 0.9,
      lineHeight: _Frame.line,
    ),
  );
}
