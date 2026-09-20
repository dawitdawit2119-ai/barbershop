/// Pre-fill data for [BookingFlowScreen] (rebook, QR deep link, etc.).
class BookingPrefill {
  final String? branchId;
  final String? serviceId;
  final String? barberId;
  final String? serviceName;
  final String? styleNotes;

  const BookingPrefill({
    this.branchId,
    this.serviceId,
    this.barberId,
    this.serviceName,
    this.styleNotes,
  });
}
