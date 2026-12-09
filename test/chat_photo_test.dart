import 'package:avto_market/widgets/chat_photo.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class CountingAssetBundle extends CachingAssetBundle {
  final loads = <String, int>{};
  @override
  Future<ByteData> load(String key) {
    loads.update(key, (count) => count + 1, ifAbsent: () => 1);
    return rootBundle.load(key);
  }
}

void main() {
  testWidgets(
    'atlas decoding is shared and live references detach on unmount',
    (tester) async {
      imageCache.clear();
      imageCache.clearLiveImages();
      final bundle = CountingAssetBundle();
      Widget photos(String source) => DefaultAssetBundle(
        bundle: bundle,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              ChatPhoto(source: source),
              const ChatPhoto(source: 'assets/images/chats/cobalt.jpg'),
            ],
          ),
        ),
      );
      await tester.pumpWidget(photos('assets/images/chats/aziz.jpg'));
      await tester.runAsync(
        () => precacheImage(
          AssetImage('assets/images/chats/photos.webp', bundle: bundle),
          tester.element(find.byType(ChatPhoto).first),
        ),
      );
      await tester.pump();
      expect(bundle.loads['assets/images/chats/photos.webp'], 1);
      expect(imageCache.currentSize, 1);
      expect(imageCache.currentSizeBytes, lessThan(1024 * 1024));
      await tester.pumpWidget(photos('assets/images/cart/oil_filter.jpg'));
      await tester.runAsync(
        () => precacheImage(
          AssetImage('assets/images/cart/photos.webp', bundle: bundle),
          tester.element(find.byType(ChatPhoto).first),
        ),
      );
      await tester.pump();
      expect(bundle.loads['assets/images/cart/photos.webp'], 1);
      expect(imageCache.currentSize, 2);
      expect(imageCache.currentSizeBytes, lessThan(1536 * 1024));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(imageCache.liveImageCount, 0);
      expect(tester.takeException(), isNull);
      imageCache.clear();
    },
  );
}
