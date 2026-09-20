import '../models/models.dart';

String normalizePhone(String phone) {
  return phone.replaceAll(RegExp(r'[\s\-()]'), '');
}

QueueItem? findActiveQueueItem(List<QueueItem> queue, String phone) {
  final normalized = normalizePhone(phone);
  if (normalized.isEmpty) return null;

  for (final item in queue) {
    if (item.status == 'CANCELLED' || item.status == 'COMPLETED') continue;
    if (normalizePhone(item.customerPhone) == normalized) {
      return item;
    }
  }
  return null;
}

bool isActiveQueueStatus(String status) {
  return status == 'WAITING' || status == 'NOTIFIED' || status == 'IN_CHAIR';
}
