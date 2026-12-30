class HostDeposit {
  const HostDeposit({
    required this.totalCents,
    required this.remainingCents,
    required this.releasedCents,
  });
  final int totalCents, remainingCents, releasedCents;
}

class OrganizerEarnings {
  const OrganizerEarnings({
    required this.rateBps,
    required this.eligibleCents,
    required this.pendingCents,
    required this.maturedCents,
    required this.reversedCents,
    this.nextAvailableAt,
  });

  final int rateBps, eligibleCents, pendingCents, maturedCents, reversedCents;
  final DateTime? nextAvailableAt;
}

class HostedParty {
  const HostedParty({
    required this.ref,
    required this.theme,
    required this.storeName,
    required this.publisherType,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.paidCount,
    required this.admittedCount,
    this.deposit,
    this.organizerEarnings,
  });

  final String ref, theme, storeName, publisherType, status;
  final DateTime startsAt, endsAt;
  final int capacity, paidCount, admittedCount;
  final HostDeposit? deposit;
  final OrganizerEarnings? organizerEarnings;
}

class DepositEntry {
  const DepositEntry({
    required this.kind,
    required this.paidCents,
    required this.amountCents,
    required this.createdAt,
  });
  final String kind;
  final int paidCents, amountCents;
  final DateTime createdAt;
}

abstract interface class TogetherHostedRepository {
  Future<({List<HostedParty> items, String? next})> hosted({String? after});
  Future<({HostedParty party, List<DepositEntry> entries, String? next})>
  depositHistory(String partyRef, {String? after});
}
