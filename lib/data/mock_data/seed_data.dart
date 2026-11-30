// ============================================================================
//  SYNTHETIC DEMONSTRATION DATA — NOT REAL PATIENTS.
//  Every name, number and history below is invented for the Bolo ASHA demo.
// ============================================================================

import '../models/beneficiary.dart';
import '../models/enums.dart';
import '../models/followup.dart';
import '../models/user_profile.dart';
import '../models/visit.dart';

class SeedBundle {
  SeedBundle(this.users, this.beneficiaries, this.visits, this.followups, this.alerts);
  final List<UserProfile> users;
  final List<Beneficiary> beneficiaries;
  final List<Visit> visits;
  final List<Followup> followups;
  final List<Alert> alerts;
}

class SeedData {
  SeedData._();

  static const villageId = 'rampur';
  static const ashaId = 'asha_001';
  static const asha2Id = 'asha_002';
  static const anmId = 'anm_001';

  static const ashaProfile = UserProfile(
    id: ashaId,
    name: 'Sunita Devi',
    nameLocal: 'सुनीता देवी',
    role: UserRole.asha,
    villageId: villageId,
    villageName: 'Rampur',
    villageNameLocal: 'रामपुर',
    wards: [4, 5, 6, 7],
  );

  static const asha2Profile = UserProfile(
    id: asha2Id,
    name: 'Meena Kumari',
    nameLocal: 'मीना कुमारी',
    role: UserRole.asha,
    villageId: villageId,
    villageName: 'Rampur',
    villageNameLocal: 'रामपुर',
    wards: [8, 9],
  );

  static const anmProfile = UserProfile(
    id: anmId,
    name: 'Kavita Sharma',
    nameLocal: 'कविता शर्मा',
    role: UserRole.anm,
    villageId: villageId,
    villageName: 'Rampur',
    villageNameLocal: 'रामपुर',
    assignedAshaIds: [ashaId, asha2Id],
    assignedVillageIds: [villageId],
  );

  static SeedBundle build([DateTime? clock]) {
    final now = clock ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 9);
    DateTime d(int offsetDays) => today.add(Duration(days: offsetDays));

    Beneficiary preg(String id, String name, String nameL, String hus, String husL, int ward,
            int month, int dueOffset,
            {String history = '',
            int missed = 0,
            RiskStatus risk = RiskStatus.normal,
            int? sys,
            int? dia,
            double? wt}) =>
        Beneficiary(
          id: id,
          name: name,
          nameLocal: nameL,
          husbandName: hus,
          husbandNameLocal: husL,
          ward: ward,
          villageId: villageId,
          ashaId: ashaId,
          category: BeneficiaryCategory.pregnancy,
          pregnancyMonth: month,
          lastBpSystolic: sys,
          lastBpDiastolic: dia,
          lastWeightKg: wt,
          history: history,
          nextDueDate: d(dueOffset),
          missedCheckups: missed,
          riskStatus: risk,
          lastVisitDate: d(-30 + dueOffset.clamp(-20, 20)),
        );

    Beneficiary baby(String id, String name, String nameL, String parent, String parentL, int ward,
            int ageDays, int dueOffset,
            {String history = '', DateTime? vacc, String? vaccine, double? wt}) =>
        Beneficiary(
          id: id,
          name: name,
          nameLocal: nameL,
          husbandName: parent,
          husbandNameLocal: parentL,
          ward: ward,
          villageId: villageId,
          ashaId: ashaId,
          category: BeneficiaryCategory.newborn,
          birthDate: d(-ageDays),
          lastWeightKg: wt,
          history: history,
          nextDueDate: d(dueOffset),
          nextVaccinationDate: vacc,
          vaccineDue: vaccine,
        );

    Beneficiary tb(String id, String name, String nameL, String guardian, String guardianL,
            int ward, int day, int dueOffset,
            {String history = '', int missed = 0}) =>
        Beneficiary(
          id: id,
          name: name,
          nameLocal: nameL,
          husbandName: guardian,
          husbandNameLocal: guardianL,
          ward: ward,
          villageId: villageId,
          ashaId: ashaId,
          category: BeneficiaryCategory.tb,
          tbTreatmentDay: day,
          history: history,
          nextDueDate: d(dueOffset),
          missedCheckups: missed,
        );

    final beneficiaries = <Beneficiary>[
      // ---- 10 pregnant women ----
      preg('BEN001', 'Sunita Devi', 'सुनीता देवी', 'Ramesh Kumar', 'रमेश कुमार', 4, 6, 0,
          history: 'Normal pregnancy. 2nd child.', sys: 118, dia: 76, wt: 50),
      preg('BEN002', 'Rekha Devi', 'रेखा देवी', 'Suresh Yadav', 'सुरेश यादव', 4, 9, -2,
          history: 'BP 142/92 at last visit. ANM review pending. Missed 1 ANC.',
          missed: 1, risk: RiskStatus.high, sys: 142, dia: 92, wt: 55),
      preg('BEN003', 'Pooja Kumari', 'पूजा कुमारी', 'Manoj Paswan', 'मनोज पासवान', 5, 7, 0,
          history: 'High BP (146/96). ANM acknowledged; PHC review scheduled.',
          risk: RiskStatus.high, sys: 146, dia: 96, wt: 49),
      preg('BEN004', 'Anita Devi', 'अनीता देवी', 'Rajesh Mahto', 'राजेश महतो', 5, 4, 5,
          history: 'Normal pregnancy. First ANC done.', sys: 112, dia: 72, wt: 47),
      preg('BEN005', 'Priyanka Kumari', 'प्रियंका कुमारी', 'Vikash Singh', 'विकास सिंह', 6, 8, -3,
          history: 'Missed ANC checkup last week.', missed: 1, sys: 120, dia: 80, wt: 53),
      preg('BEN006', 'Kiran Devi', 'किरण देवी', 'Sanjay Ram', 'संजय राम', 6, 3, 10,
          history: 'Registered this month.', wt: 45),
      preg('BEN007', 'Guddi Devi', 'गुड्डी देवी', 'Mukesh Sah', 'मुकेश साह', 4, 5, 0,
          history: 'Normal pregnancy.', sys: 116, dia: 74, wt: 51),
      preg('BEN008', 'Lalita Devi', 'ललिता देवी', 'Dinesh Prasad', 'दिनेश प्रसाद', 7, 8, 1,
          history: 'Normal pregnancy. Institutional delivery planned.', sys: 122, dia: 78, wt: 56),
      preg('BEN009', 'Savita Kumari', 'सविता कुमारी', 'Amit Kumar', 'अमित कुमार', 5, 2, 14,
          history: 'Early pregnancy. Folic acid started.'),
      preg('BEN010', 'Meera Devi', 'मीरा देवी', 'Santosh Thakur', 'संतोष ठाकुर', 6, 9, 0,
          history: 'Mild anaemia (Hb 9.8). IFA ongoing.', sys: 124, dia: 80, wt: 48),
      // ---- 5 newborns ----
      baby('BEN011', 'Kavita Devi ka shishu', 'कविता देवी का शिशु', 'Kavita Devi / Arun Kumar',
          'कविता देवी / अरुण कुमार', 4, 3, 0,
          history: 'Home visit day 3 (HBNC). Birth weight 2.8 kg.', wt: 2.8),
      baby('BEN012', 'Neha Devi ka shishu', 'नेहा देवी का शिशु', 'Neha Devi / Pankaj Kumar',
          'नेहा देवी / पंकज कुमार', 5, 7, 0,
          history: 'HBNC day 7 visit.', wt: 3.0),
      baby('BEN013', 'Aarav', 'आरव', 'Rinki Devi / Sunil Kumar', 'रिंकी देवी / सुनील कुमार', 6,
          14, 7,
          history: 'Breastfeeding well.', wt: 3.3),
      baby('BEN014', 'Pari', 'परी', 'Soni Devi / Raju Ram', 'सोनी देवी / राजू राम', 7, 42, 1,
          history: '6-week vaccination due.',
          vacc: d(1),
          vaccine: 'Penta-1, OPV-1, Rota-1',
          wt: 4.1),
      baby('BEN015', 'Mamta Devi ka shishu', 'ममता देवी का शिशु', 'Mamta Devi / Chandan Sah',
          'ममता देवी / चंदन साह', 4, 21, 2,
          history: 'Low birth weight (2.2 kg). Weekly weight check.', wt: 2.4),
      // ---- 5 TB patients ----
      tb('BEN016', 'Sunita Devi', 'सुनीता देवी', 'Mohan Lal', 'मोहन लाल', 7, 45, 4,
          history: 'TB treatment day 45 (intensive phase).'),
      tb('BEN017', 'Bhola Prasad', 'भोला प्रसाद', 'Ramdeo Prasad', 'रामदेव प्रसाद', 5, 90, 3,
          history: 'Continuation phase. Adherent.'),
      tb('BEN018', 'Shanti Devi', 'शांति देवी', 'Kailash Ram', 'कैलाश राम', 6, 20, -1,
          history: 'Missed 2 doses last week.', missed: 1),
      tb('BEN019', 'Mahesh Paswan', 'महेश पासवान', 'Jagdish Paswan', 'जगदीश पासवान', 4, 160, 6,
          history: 'Near end of treatment.'),
      tb('BEN020', 'Rani Kumari', 'रानी कुमारी', 'Pappu Sah', 'पप्पू साह', 7, 10, 0,
          history: 'Started treatment 10 days ago.'),
    ];

    // ---- Historical synthetic visits for this month (Meri Mehnat) ----
    final visits = <Visit>[];
    var seq = 0;
    for (var day = 1; day < now.day; day++) {
      final perDay = 3 + (day * 7) % 3; // 3..5 visits a day, deterministic
      for (var k = 0; k < perDay; k++) {
        final b = beneficiaries[(day * 3 + k * 7) % beneficiaries.length];
        final at = DateTime(now.year, now.month, day, 10 + k);
        visits.add(_historic(b, at, 'SEED-V${(++seq).toString().padLeft(4, '0')}'));
      }
    }
    // Three visits already completed today.
    for (final id in ['BEN007', 'BEN012', 'BEN020']) {
      final b = beneficiaries.firstWhere((x) => x.id == id);
      visits.add(_historic(b, today.add(Duration(hours: visits.length % 3)),
          'SEED-T${(++seq).toString().padLeft(4, '0')}'));
    }

    // ---- Open follow-ups ----
    final fuRekha = Followup(
      id: 'SEED-F001',
      visitId: 'SEED-V-REKHA',
      beneficiaryId: 'BEN002',
      beneficiaryName: 'Rekha Devi',
      ward: 4,
      ashaId: ashaId,
      villageId: villageId,
      reason: 'BP 142/92 (≥140/90) — pregnancy month 9',
      status: FollowupStatus.awaitingReview,
      createdAt: d(-2),
      updatedAt: d(-2),
      scheduledDate: d(-1),
      events: [
        FollowupEvent(
            id: 'SEED-E001', at: d(-2), by: ashaId, byRole: 'system',
            status: FollowupStatus.newCase, note: 'High BP recorded'),
        FollowupEvent(
            id: 'SEED-E002', at: d(-2), by: 'system', byRole: 'system',
            status: FollowupStatus.awaitingReview, note: 'ANM review task created'),
      ],
      syncStatus: SyncStatus.demoLocal,
    );
    final fuPooja = Followup(
      id: 'SEED-F002',
      visitId: 'SEED-V-POOJA',
      beneficiaryId: 'BEN003',
      beneficiaryName: 'Pooja Kumari',
      ward: 5,
      ashaId: ashaId,
      villageId: villageId,
      reason: 'BP 146/96 (≥140/90) — pregnancy month 7',
      status: FollowupStatus.scheduled,
      createdAt: d(-6),
      updatedAt: d(-5),
      scheduledDate: d(-1),
      acknowledgedAt: d(-5),
      acknowledgedBy: anmId,
      events: [
        FollowupEvent(
            id: 'SEED-E003', at: d(-6), by: ashaId, byRole: 'system',
            status: FollowupStatus.newCase, note: 'High BP recorded'),
        FollowupEvent(
            id: 'SEED-E004', at: d(-6), by: 'system', byRole: 'system',
            status: FollowupStatus.awaitingReview),
        FollowupEvent(
            id: 'SEED-E005', at: d(-5), by: anmId, byRole: 'anm',
            status: FollowupStatus.acknowledged, note: 'Seen. Refer to PHC for BP check.'),
        FollowupEvent(
            id: 'SEED-E006', at: d(-5), by: anmId, byRole: 'anm',
            status: FollowupStatus.scheduled, note: 'Review at PHC scheduled.'),
      ],
      syncStatus: SyncStatus.demoLocal,
    );

    final alerts = [
      Alert(
        id: 'SEED-A001',
        followupId: fuRekha.id,
        visitId: fuRekha.visitId,
        beneficiaryId: 'BEN002',
        ashaId: ashaId,
        villageId: villageId,
        type: 'high_bp',
        message: 'Rekha Devi (ward 4): BP 142/92',
        createdAt: d(-2),
        deliveryStatus: DeliveryStatus.pending,
        syncStatus: SyncStatus.demoLocal,
      ),
    ];

    return SeedBundle(
      [ashaProfile, asha2Profile, anmProfile],
      beneficiaries,
      visits,
      [fuRekha, fuPooja],
      alerts,
    );
  }

  static Visit _historic(Beneficiary b, DateTime at, String id) {
    final type = VisitType.forCategory(b.category);
    HealthFields f;
    switch (b.category) {
      case BeneficiaryCategory.pregnancy:
        f = HealthFields(
          pregnancyMonth: b.pregnancyMonth,
          bpSystolic: b.isHighRisk ? 118 : (b.lastBpSystolic ?? 118),
          bpDiastolic: b.isHighRisk ? 78 : (b.lastBpDiastolic ?? 76),
          weightKg: b.lastWeightKg,
          medicines: const ['iron tablets'],
        );
      case BeneficiaryCategory.newborn:
        f = HealthFields(weightKg: b.lastWeightKg, notes: 'HBNC visit');
      case BeneficiaryCategory.tb:
        f = const HealthFields(medicines: ['TB medicines (DOTS)']);
    }
    return Visit(
      id: id,
      beneficiaryId: b.id,
      beneficiaryName: b.name,
      husbandName: b.husbandName,
      ward: b.ward,
      ashaId: b.ashaId,
      villageId: b.villageId,
      visitType: type,
      visitedAt: at,
      fields: f,
      transcript: '(synthetic seed record)',
      language: 'hi',
      confirmed: true,
      confirmedAt: at,
      confirmationMethod: ConfirmationMethod.tap,
      riskStatus: RiskStatus.normal,
      syncStatus: SyncStatus.demoLocal,
      synthetic: true,
      isDemo: true,
      extractionSource: 'seed',
      transcriptionSource: 'seed',
    );
  }
}
