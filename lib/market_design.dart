import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const marketRed = Color(0xFFFF003D);

class MarketAvatar extends StatelessWidget {
  const MarketAvatar({super.key, required this.name, this.url, this.size = 76});
  final String name;
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join()
        .toUpperCase();
    final fallback = Center(
      child: initials.isEmpty
          ? Icon(Icons.person_outline, size: size * .46, color: actionRed)
          : Text(
              initials,
              style: TextStyle(
                fontSize: size * .32,
                fontWeight: FontWeight.w700,
                color: actionRed,
              ),
            ),
    );
    return Semantics(
      label: 'Foto de perfil',
      image: true,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          color: Color(0xFFFFE7EE),
          shape: BoxShape.circle,
        ),
        child: url == null
            ? fallback
            : Image.network(
                url!,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : fallback,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

const actionRed = Color(0xFFD90034);
const marketYellow = Color(0xFFFFE95A);
const marketInk = Color(0xFF20202A);
const marketMuted = Color(0xFF625B65);
const marketBackground = Color(0xFFFFE7EE);
const cropRects = <String, Rect>{
  'food': Rect.fromLTWH(440, 791, 477, 169),
  'breakfast': Rect.fromLTWH(25, 1062, 284, 118),
  'fruit': Rect.fromLTWH(334, 1062, 286, 118),
  'tools': Rect.fromLTWH(635, 1062, 282, 118),
  'home': Rect.fromLTWH(25, 1315, 285, 131),
  'drinks': Rect.fromLTWH(336, 1315, 282, 131),
  'veg': Rect.fromLTWH(634, 1315, 283, 131),
  'catFood': Rect.fromLTWH(49, 405, 126, 110),
  'catMarket': Rect.fromLTWH(224, 404, 128, 113),
  'catTools': Rect.fromLTWH(403, 404, 132, 114),
  'catShop': Rect.fromLTWH(584, 405, 131, 113),
  'hero': Rect.fromLTWH(500, 123, 440, 273),
};

class Atlas {
  static ui.Image? catalogImage;
  static ui.Image? scenesImage;
  static final catalog = _load('assets/images/catalog.webp').then((image) {
    catalogImage = image;
    return image;
  });
  static final scenes = _load('assets/images/scenes.webp').then((image) {
    scenesImage = image;
    return image;
  });
  static Future<ui.Image> _load(String path) async {
    final bytes = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }
}

class MarketArt extends StatelessWidget {
  const MarketArt(this.name, {super.key, this.fit = BoxFit.fill});
  final String name;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    final isScene = ['gift', 'wallet', 'shop', 'parcel'].contains(name);
    return ExcludeSemantics(
      child: FutureBuilder<ui.Image>(
        future: isScene ? Atlas.scenes : Atlas.catalog,
        initialData: isScene ? Atlas.scenesImage : Atlas.catalogImage,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.expand();
          final image = snapshot.data!;
          Rect rect;
          if (isScene) {
            final index = ['gift', 'wallet', 'shop', 'parcel'].indexOf(name);
            final w = image.width / 2, h = image.height / 2;
            rect = Rect.fromLTWH(index % 2 * w, index ~/ 2 * h, w, h);
          } else {
            rect = cropRects[name]!;
          }
          return CustomPaint(
            painter: _ArtPainter(image, rect, fit),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.image, this.source, this.fit);
  final ui.Image image;
  final Rect source;
  final BoxFit fit;
  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(fit, source.size, size);
    final src = Alignment.center.inscribe(fitted.source, source);
    final dst = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.image != image || old.source != source || old.fit != fit;
}

class MarketPanel extends StatelessWidget {
  const MarketPanel({
    super.key,
    required this.child,
    this.color = const Color(0xFFFFFAF8),
    this.padding = 16,
  });
  final Widget child;
  final Color color;
  final double padding;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      textStyle: DefaultTextStyle.of(context).style,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

class MarketButton extends StatelessWidget {
  const MarketButton(
    this.label, {
    super.key,
    required this.onTap,
    this.secondary = false,
    this.icon,
  });
  final String label;
  final VoidCallback? onTap;
  final bool secondary;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? const Color(0xFFFFF2E8) : actionRed,
        foregroundColor: secondary ? actionRed : Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: secondary
              ? const BorderSide(color: Color(0xFFE9B8BD))
              : BorderSide.none,
        ),
        textStyle: const TextStyle(
          fontFamily: 'Lufga',
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}

class MarketPill extends StatelessWidget {
  const MarketPill(this.label, {super.key, this.green = false, this.icon});
  final String label;
  final bool green;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: green ? const Color(0xFFD8F0E1) : const Color(0xFFFFF0B5),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 14,
            color: green ? const Color(0xFF16613D) : const Color(0xFF714B0C),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: green ? const Color(0xFF16613D) : const Color(0xFF714B0C),
            ),
          ),
        ),
      ],
    ),
  );
}

class CampaignHero extends StatelessWidget {
  const CampaignHero({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.highlight,
    required this.description,
    this.art = 'shop',
    this.center = false,
  });
  final String eyebrow, title, highlight, description, art;
  final bool center;
  @override
  Widget build(BuildContext context) => Container(
    height: center ? 340 : 205,
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [marketRed, Color(0xFFFF4771), Color(0xFFFFB5C4)],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned(
            right: center ? (box.maxWidth - 205) / 2 : -12,
            bottom: center ? -6 : 0,
            width: center ? 205 : 170,
            height: center ? 205 : 170,
            child: MarketArt(art),
          ),
          Positioned(
            left: 20,
            right: center ? 20 : box.maxWidth * .39,
            top: 22,
            child: Column(
              crossAxisAlignment: center
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  textAlign: center ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: center ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    height: 1.08,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.8,
                  ),
                ),
                Text(
                  highlight,
                  textAlign: center ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(
                    color: Color(0xFFFFE981),
                    fontSize: 27,
                    height: 1.08,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.8,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  textAlign: center ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    height: 1.4,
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

class SunRays extends CustomPainter {
  SunRays(this.angle);
  final double angle;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width * .65, size.height * .55);
    canvas.rotate(angle);
    final radius = size.width * 2;
    for (var i = 0; i < 18; i++) {
      final start = i * math.pi * 2 / 18;
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(start) * radius, math.sin(start) * radius)
        ..lineTo(math.cos(start + .12) * radius, math.sin(start + .12) * radius)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0x33FFF8A7));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SunRays old) => old.angle != angle;
}

Widget verticalSpace([double height = 14]) => SizedBox(height: height);
Widget heading(String value) => Text(
  value,
  style: const TextStyle(
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w700,
  ),
);
Widget supporting(String value) => Text(
  value,
  style: const TextStyle(color: marketMuted, fontSize: 12, height: 1.45),
);
