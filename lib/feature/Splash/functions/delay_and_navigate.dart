import 'dart:convert';
import 'dart:io';

import 'package:chatbot/feature/pay/view/pay_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../../../Core/Utils/app.images.dart';

void delayAndNavigate(BuildContext context) {
  Future.delayed(const Duration(seconds: 4)).then((value) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) =>  PayView()),
    );

  });
}
// Future<void> _seedJsonToFirestore() async {
//   try {
//     debugPrint("🚀 بدء رفع Knowledge Base إلى Firestore...");
//
//     // ============================================================
//     // 1. قراءة JSON
//     // ============================================================
//
//     String response;
//
//     if (kIsWeb) {
//       response = await rootBundle.loadString(AppImages.appjs);
//     } else {
//       final file = await _getLocalJsonFile();
//
//       if (await file.exists()) {
//         response = await file.readAsString();
//       } else {
//         response = await rootBundle.loadString(AppImages.appjs);
//       }
//     }
//
//     debugPrint(
//       "📄 حجم JSON: ${response.length} characters",
//     );
//
//     // ============================================================
//     // 2. Decode
//     // ============================================================
//
//     final dynamic decoded = json.decode(response);
//
//     if (decoded is! Map) {
//       throw Exception(
//         "❌ JSON غير صحيح: يجب أن يكون Root Object.",
//       );
//     }
//
//     // ============================================================
//     // 3. استخراج كل الـ Items
//     //
//     // مهم:
//     // هنا مش هنستخدم items OR topics.
//     // هنقرأ الاثنين لو موجودين.
//     // ============================================================
//
//     final List<Map<String, dynamic>> items = [];
//
//     // ------------------------------------------------------------
//     // Root Items
//     // ------------------------------------------------------------
//
//     if (decoded['items'] is List) {
//       for (final raw in decoded['items']) {
//         if (raw is Map) {
//           items.add(
//             Map<String, dynamic>.from(raw),
//           );
//         }
//       }
//     }
//
//     debugPrint(
//       "📦 Root items: ${items.length}",
//     );
//
//     // ------------------------------------------------------------
//     // Topics
//     // ------------------------------------------------------------
//
//     if (decoded['topics'] is List) {
//       int topicItemsCount = 0;
//
//       for (final rawTopic in decoded['topics']) {
//         if (rawTopic is! Map) continue;
//
//         final topic =
//         Map<String, dynamic>.from(rawTopic);
//
//         final topicItems = topic['items'];
//
//         if (topicItems is! List) continue;
//
//         for (final rawItem in topicItems) {
//           if (rawItem is! Map) continue;
//
//           final item =
//           Map<String, dynamic>.from(rawItem);
//
//           // ناخد category من topic لو العنصر نفسه مفيهوش
//           if (!item.containsKey('category') ||
//               item['category'] == null ||
//               item['category']
//                   .toString()
//                   .trim()
//                   .isEmpty) {
//             item['category'] =
//                 topic['category'] ?? 'عام';
//           }
//
//           // ناخد keyword من topic لو العنصر نفسه مفيهوش
//           if (!item.containsKey('main_keyword') ||
//               item['main_keyword'] == null ||
//               item['main_keyword']
//                   .toString()
//                   .trim()
//                   .isEmpty) {
//             item['main_keyword'] =
//                 topic['keyword'] ?? '';
//           }
//
//           items.add(item);
//
//           topicItemsCount++;
//         }
//       }
//
//       debugPrint(
//         "📚 Topic items: $topicItemsCount",
//       );
//     }
//
//     // ============================================================
//     // 4. التأكد من وجود Items
//     // ============================================================
//
//     if (items.isEmpty) {
//       throw Exception(
//         "❌ لم يتم العثور على أي Items داخل ملف JSON.",
//       );
//     }
//
//     debugPrint(
//       "📊 إجمالي العناصر المستخرجة: ${items.length}",
//     );
//
//     // ============================================================
//     // 5. Firestore
//     // ============================================================
//
//     final collection =
//     FirebaseFirestore.instance
//         .collection('knowledge_base');
//
//     // ============================================================
//     // 6. تجهيز IDs
//     // ============================================================
//
//     final Set<String> usedIds = {};
//
//     int generatedIdCounter = 1;
//
//     for (int index = 0;
//     index < items.length;
//     index++) {
//       final item = items[index];
//
//       String originalId =
//           item['id']?.toString().trim() ?? '';
//
//       String finalId = originalId;
//
//       // ----------------------------------------------------------
//       // لو مفيش ID
//       // ----------------------------------------------------------
//
//       if (finalId.isEmpty) {
//         do {
//           finalId =
//           'kb_${generatedIdCounter.toString().padLeft(4, '0')}';
//
//           generatedIdCounter++;
//         } while (usedIds.contains(finalId));
//       }
//
//       // ----------------------------------------------------------
//       // لو الـ ID مكرر
//       // ----------------------------------------------------------
//
//       if (usedIds.contains(finalId)) {
//         debugPrint(
//           "⚠️ ID مكرر: $finalId في العنصر ${index + 1}",
//         );
//
//         do {
//           finalId =
//           'kb_${generatedIdCounter.toString().padLeft(4, '0')}';
//
//           generatedIdCounter++;
//         } while (usedIds.contains(finalId));
//       }
//
//       usedIds.add(finalId);
//
//       item['id'] = finalId;
//     }
//
//     debugPrint(
//       "🆔 IDs تم تجهيزها: ${usedIds.length}",
//     );
//
//     // ============================================================
//     // 7. إنشاء Batches
//     // ============================================================
//
//     final List<WriteBatch> batches = [];
//
//     WriteBatch batch =
//     FirebaseFirestore.instance.batch();
//
//     int batchCount = 0;
//
//     int uploadedCount = 0;
//     int generatedIdCount = 0;
//     int existingIdCount = 0;
//
//     // ============================================================
//     // 8. تجهيز كل Document
//     // ============================================================
//
//     for (int index = 0;
//     index < items.length;
//     index++) {
//       final rawItem = items[index];
//
//       final String itemId =
//           rawItem['id']?.toString().trim() ?? '';
//
//       if (itemId.isEmpty) {
//         debugPrint(
//           "⚠️ تخطي العنصر رقم ${index + 1}: بدون ID",
//         );
//
//         continue;
//       }
//
//       // ----------------------------------------------------------
//       // هل الـ ID أصلي؟
//       // ----------------------------------------------------------
//
//       final bool hadOriginalId =
//           rawItem['id'] != null &&
//               rawItem['id']
//                   .toString()
//                   .trim()
//                   .isNotEmpty;
//
//       if (hadOriginalId) {
//         existingIdCount++;
//       } else {
//         generatedIdCount++;
//       }
//
//       // ==========================================================
//       // IMPORTANT:
//       //
//       // هنا ننسخ الـ JSON ITEM بالكامل.
//       //
//       // وبالتالي أي field جديد في JSON سيتم حفظه.
//       // ==========================================================
//
//       final Map<String, dynamic> firestoreDocument =
//       Map<String, dynamic>.from(rawItem);
//
//       // ==========================================================
//       // Basic normalized fields
//       // ==========================================================
//
//       firestoreDocument['id'] = itemId;
//
//       firestoreDocument['type'] =
//           rawItem['type']?.toString() ??
//               'knowledge';
//
//       firestoreDocument['title'] =
//           rawItem['title']?.toString() ?? '';
//
//       firestoreDocument['question'] =
//           rawItem['question']?.toString() ??
//               firestoreDocument['title'];
//
//       firestoreDocument['answer'] =
//           rawItem['answer']?.toString() ?? '';
//
//       firestoreDocument['description'] =
//           rawItem['description']?.toString() ?? '';
//
//       firestoreDocument['category'] =
//           rawItem['category']?.toString() ??
//               'عام';
//
//       firestoreDocument['main_keyword'] =
//           rawItem['main_keyword']?.toString() ??
//               '';
//
//       // ==========================================================
//       // Keywords
//       // ==========================================================
//
//       firestoreDocument['keywords'] =
//       rawItem['keywords'] is List
//           ? (rawItem['keywords'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       // ==========================================================
//       // Intents
//       // ==========================================================
//
//       firestoreDocument['intents'] =
//       rawItem['intents'] is List
//           ? (rawItem['intents'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       // ==========================================================
//       // Relationships
//       // ==========================================================
//
//       firestoreDocument['parent_id'] =
//           rawItem['parent_id']
//               ?.toString()
//               .trim() ??
//               '';
//
//       firestoreDocument['stage_id'] =
//           rawItem['stage_id']
//               ?.toString()
//               .trim() ??
//               '';
//
//       firestoreDocument['related_ids'] =
//       rawItem['related_ids'] is List
//           ? (rawItem['related_ids'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       firestoreDocument['children_ids'] =
//       rawItem['children_ids'] is List
//           ? (rawItem['children_ids'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       // ==========================================================
//       // Nested Children
//       //
//       // لو موجودين نحافظ عليهم.
//       // ==========================================================
//
//       final List<Map<String, dynamic>> children =
//       _normalizeNestedItems(
//         rawItem['children'],
//       );
//
//       firestoreDocument['children'] = children;
//
//       // ==========================================================
//       // Sub Answers
//       //
//       // نحفظها بشكل مستقل بدل ما تضيع.
//       // ==========================================================
//
//       final List<Map<String, dynamic>> subAnswers =
//       _normalizeNestedItems(
//         rawItem['sub_answers'],
//       );
//
//       firestoreDocument['sub_answers'] = subAnswers;
//
//       // ==========================================================
//       // Answers
//       // ==========================================================
//
//       final List<Map<String, dynamic>> answers =
//       _normalizeNestedItems(
//         rawItem['answers'],
//       );
//
//       firestoreDocument['answers'] = answers;
//
//       // ==========================================================
//       // Media V2
//       // ==========================================================
//
//       final List<Map<String, dynamic>> media =
//       rawItem['media'] is List
//           ? (rawItem['media'] as List)
//           .whereType<Map>()
//           .map(
//             (mediaItem) =>
//         Map<String, dynamic>.from(
//           mediaItem,
//         ),
//       )
//           .where(
//             (mediaItem) =>
//         mediaItem['url'] != null &&
//             mediaItem['url']
//                 .toString()
//                 .trim()
//                 .isNotEmpty,
//       )
//           .toList()
//           : <Map<String, dynamic>>[];
//
//       firestoreDocument['media'] = media;
//
//       // ==========================================================
//       // Legacy Media
//       // ==========================================================
//
//       final String mediaType =
//           rawItem['media_type']
//               ?.toString() ??
//               'text';
//
//       final String mediaUrl =
//           rawItem['media_url']
//               ?.toString() ??
//               '';
//
//       final String fileUrl =
//           rawItem['file_url']
//               ?.toString() ??
//               '';
//
//       final List<String> imagesList =
//       rawItem['images'] is List
//           ? (rawItem['images'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       final List<String> mediaUrlsList =
//       rawItem['media_urls'] is List
//           ? (rawItem['media_urls'] as List)
//           .map((e) => e.toString().trim())
//           .where(
//             (e) => e.isNotEmpty,
//       )
//           .toList()
//           : <String>[];
//
//       // ==========================================================
//       // All Media Paths
//       // ==========================================================
//
//       final List<String> allMediaPaths = [];
//
//       void addMediaPath(String value) {
//         final path = value.trim();
//
//         if (path.isNotEmpty &&
//             !allMediaPaths.contains(path)) {
//           allMediaPaths.add(path);
//         }
//       }
//
//       addMediaPath(mediaUrl);
//       addMediaPath(fileUrl);
//
//       for (final image in imagesList) {
//         addMediaPath(image);
//       }
//
//       for (final url in mediaUrlsList) {
//         addMediaPath(url);
//       }
//
//       for (final mediaItem in media) {
//         addMediaPath(
//           mediaItem['url']?.toString() ?? '',
//         );
//       }
//
//       firestoreDocument['has_media'] =
//           allMediaPaths.isNotEmpty ||
//               media.isNotEmpty;
//
//       firestoreDocument['media_type'] =
//           mediaType;
//
//       firestoreDocument['media_url'] =
//           mediaUrl;
//
//       firestoreDocument['media_urls'] =
//           mediaUrlsList;
//
//       firestoreDocument['images'] =
//           imagesList;
//
//       firestoreDocument['file_url'] =
//           fileUrl;
//
//       firestoreDocument['all_media_paths'] =
//           allMediaPaths;
//
//       // ==========================================================
//       // Metadata
//       // ==========================================================
//
//       firestoreDocument['schema_version'] =
//       '2.0';
//
//       firestoreDocument['isAiGenerated'] =
//       false;
//
//       if (rawItem['source'] != null) {
//         firestoreDocument['source'] =
//         rawItem['source'];
//       }
//
//       firestoreDocument['createdAt'] =
//           FieldValue.serverTimestamp();
//
//       firestoreDocument['updatedAt'] =
//           FieldValue.serverTimestamp();
//
//       // ==========================================================
//       // Firestore Write
//       // ==========================================================
//
//       final docRef =
//       collection.doc(itemId);
//
//       batch.set(
//         docRef,
//         firestoreDocument,
//         SetOptions(merge: true),
//       );
//
//       batchCount++;
//       uploadedCount++;
//
//       // ==========================================================
//       // Firestore max = 500
//       // نستخدم 400 كـ safety margin
//       // ==========================================================
//
//       if (batchCount >= 400 ||
//           index == items.length - 1) {
//         batches.add(batch);
//
//         debugPrint(
//           "📦 Batch جاهز: ${batchCount} documents",
//         );
//
//         batch =
//             FirebaseFirestore.instance.batch();
//
//         batchCount = 0;
//       }
//     }
//
//     // ============================================================
//     // 9. Commit
//     // ============================================================
//
//     debugPrint(
//       "📤 عدد الـ batches: ${batches.length}",
//     );
//
//     for (int i = 0;
//     i < batches.length;
//     i++) {
//       try {
//         debugPrint(
//           "⏳ رفع batch ${i + 1}/${batches.length}...",
//         );
//
//         await batches[i].commit();
//
//         debugPrint(
//           "✅ تم رفع batch ${i + 1}/${batches.length}",
//         );
//       } catch (e, stackTrace) {
//         debugPrint(
//           "❌ فشل batch ${i + 1}/${batches.length}",
//         );
//
//         debugPrint(
//           "🚨 Error: $e",
//         );
//
//         debugPrint(
//           "📌 StackTrace: $stackTrace",
//         );
//
//         rethrow;
//       }
//     }
//
//     // ============================================================
//     // 10. Success
//     // ============================================================
//
//     debugPrint(
//       "======================================",
//     );
//
//     debugPrint(
//       "🎉 تم رفع Knowledge Base بالكامل!",
//     );
//
//     debugPrint(
//       "📚 إجمالي العناصر: $uploadedCount",
//     );
//
//     debugPrint(
//       "🆔 IDs موجودة من JSON: $existingIdCount",
//     );
//
//     debugPrint(
//       "🆕 IDs تم توليدها: $generatedIdCount",
//     );
//
//     debugPrint(
//       "📦 عدد Batches: ${batches.length}",
//     );
//
//     debugPrint(
//       "🔥 Collection: knowledge_base",
//     );
//
//     debugPrint(
//       "======================================",
//     );
//   } catch (e, stackTrace) {
//     debugPrint(
//       "🚨 خطأ أثناء رفع Knowledge Base: $e",
//     );
//
//     debugPrint(
//       "📌 Details: $stackTrace",
//     );
//   }
// }
//
//
// /// يحول List إلى List<Map<String, dynamic>>
// List<Map<String, dynamic>> _normalizeNestedItems(
//     dynamic value,
//     ) {
//   if (value is! List) {
//     return <Map<String, dynamic>>[];
//   }
//
//   final result =
//   <Map<String, dynamic>>[];
//
//   for (final raw in value) {
//     if (raw is Map) {
//       result.add(
//         Map<String, dynamic>.from(raw),
//       );
//     }
//   }
//
//   return result;
// }
//
//
// Future<File> _getLocalJsonFile() async {
//   final directory =
//   await getApplicationDocumentsDirectory();
//
//   return File(
//     '${directory.path}/lib/core/Utils/assets/Images/javelin_qa_dataset.json',
//   );
// }
//
