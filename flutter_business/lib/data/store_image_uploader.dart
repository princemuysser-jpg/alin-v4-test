import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/optimized_store_media.dart';

/// Picks store photos and uploads a light full image plus a thumbnail.
abstract final class StoreImageUploader {
  static const bucket = 'alin-files';
  static const maxBytes = 5 * 1024 * 1024;

  static Future<List<String>> pickMany(
    SupabaseClient client,
    String folder,
    int maxCount,
  ) async {
    if (maxCount <= 0) return const [];
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      withData: true,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return const [];
    final paths = <String>[];
    for (final file in result.files.take(maxCount)) {
      paths.add(await upload(client, file, folder));
    }
    return paths;
  }

  static Future<String> upload(
    SupabaseClient client,
    PlatformFile file,
    String folder,
  ) async {
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) throw Exception('تعذر قراءة الصورة');
    if (bytes.length > maxBytes) {
      throw Exception('الصورة أكبر من 5 ميكا، اختار وحدة أصغر');
    }
    final prepared = OptimizedStoreMedia.fromBytes(
      Uint8List.fromList(bytes),
      sourceExtension: (file.extension ?? 'png').toLowerCase(),
    );
    final stem =
        '$folder/${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(99999)}';
    final path = '$stem.full.${prepared.fullExtension}';
    await client.storage.from(bucket).uploadBinary(
      path,
      prepared.fullBytes,
      fileOptions: FileOptions(
        contentType: prepared.fullContentType,
        upsert: false,
        cacheControl: '604800',
      ),
    );
    // Thumbnails are optional; a failed second upload keeps the full image.
    try {
      await client.storage.from(bucket).uploadBinary(
        '$stem.thumb.webp',
        prepared.thumbnailBytes,
        fileOptions: const FileOptions(
          contentType: 'image/webp',
          upsert: false,
          cacheControl: '604800',
        ),
      );
    } catch (_) {}
    return path;
  }

  static String publicUrl(SupabaseClient client, dynamic value, {bool thumb = false}) {
    final path = '${value ?? ''}'.trim();
    if (path.isEmpty || path == 'null') return '';
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return client.storage
        .from(bucket)
        .getPublicUrl(thumb ? OptimizedStoreMedia.thumbnailPath(path) : path);
  }
}
