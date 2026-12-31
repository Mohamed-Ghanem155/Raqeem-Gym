import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../domain/entities/bi_metrics.dart';
import '../../domain/entities/churn_risk_member.dart';
import '../../domain/entities/trainer_performance.dart';
import '../../domain/entities/business_insight.dart';
import '../../domain/entities/bi_dashboard_data.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

abstract class BiLocalDataSource {
  Future<BiDashboardData> getBiDashboardData();
}

class BiLocalDataSourceImpl implements BiLocalDataSource {
  final Database database;

  BiLocalDataSourceImpl({required this.database});

  @override
  Future<BiDashboardData> getBiDashboardData() async {
    try {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final thisMonthStart = DateFormat('yyyy-MM-01').format(now);
      final lastMonth = DateTime(now.year, now.month - 1, 1);
      final lastMonthStart = DateFormat('yyyy-MM-01').format(lastMonth);
      final lastMonthEnd = DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month, 0));
      final date30DaysAgo = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 30)));
      final date14DaysAgo = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 14)));
      final date28DaysAgo = DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 28)));

      // ------------------------------------------------------------------
      // 1. Calculate MRR (Monthly Recurring Revenue from active subscriptions)
      // ------------------------------------------------------------------
      // يُحتسب MRR من أحدث اشتراك نشط لكل عضو فقط (تفادياً للاحتساب المزدوج)
      final activeSubs = await database.rawQuery('''
        SELECT s.type, s.price, s.startDate, s.endDate
        FROM subscriptions s
        WHERE s.status = 'نشط'
          AND (s.type IS NULL OR s.type != 'دخول يومي')
          AND s.id = (
            SELECT MAX(s2.id) FROM subscriptions s2
            WHERE s2.memberId = s.memberId AND s2.status = 'نشط'
          )
      ''');

      double currentMrr = 0.0;
      final packageCountMap = <String, int>{};

      for (final sub in activeSubs) {
        final type = (sub['type'] as String? ?? 'شهر').trim();
        final price = (sub['price'] as num?)?.toDouble() ?? 0.0;
        packageCountMap[type] = (packageCountMap[type] ?? 0) + 1;

        if (type == 'شهر') {
          currentMrr += price;
        } else if (type == '3 شهور') {
          currentMrr += (price / 3.0);
        } else if (type == '6 شهور') {
          currentMrr += (price / 6.0);
        } else if (type == 'سنة') {
          currentMrr += (price / 12.0);
        } else {
          currentMrr += price;
        }
      }

      String topPackage = 'باقة شهرية';
      if (packageCountMap.isNotEmpty) {
        final sortedPackages = packageCountMap.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        topPackage = '${sortedPackages.first.key} (${sortedPackages.first.value} مشترك)';
      }

      // Past Month Revenue for MRR growth
      final pastMonthIncomeRes = await database.rawQuery('''
        SELECT SUM(amount) as total FROM payments
        WHERE date >= ? AND date <= ? AND type = 'إيراد'
      ''', [lastMonthStart, lastMonthEnd]);
      final pastMonthIncome = (pastMonthIncomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // نمو الإيراد الشهري (مقارنة دخل الشهر الحالي بالشهر الماضي)
      double mrrGrowthRate = 0.0;

      // ------------------------------------------------------------------
      // 2. Active Paying Members & ARPU (Average Revenue Per User)
      // ------------------------------------------------------------------
      final activeMembersRes = await database.rawQuery('''
        SELECT COUNT(DISTINCT id) as count FROM members
        WHERE status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')
      ''');
      final activePayingMembers = Sqflite.firstIntValue(activeMembersRes) ?? 0;

      final thisMonthIncomeRes = await database.rawQuery('''
        SELECT SUM(amount) as total FROM payments
        WHERE date >= ? AND type = 'إيراد'
      ''', [thisMonthStart]);
      final thisMonthIncome = (thisMonthIncomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

      if (pastMonthIncome > 0 && thisMonthIncome > 0) {
        mrrGrowthRate = (((thisMonthIncome - pastMonthIncome) / pastMonthIncome) * 100);
      }

      final arpu = activePayingMembers > 0 ? (currentMrr / activePayingMembers) : (thisMonthIncome > 0 ? thisMonthIncome : 350.0);

      // ------------------------------------------------------------------
      // 3. Churn Rate & Retention Rate & LTV
      // ------------------------------------------------------------------
      // الأعضاء الذين انتهت اشتراكاتهم خلال آخر 30 يوم وليس لديهم اشتراك نشط
      // (الأعضاء الذين جدّدوا اشتراكهم لا يُحسبون كمتسربين)
      final expiredLast30DaysRes = await database.rawQuery('''
        SELECT COUNT(DISTINCT s.memberId) as count FROM subscriptions s
        WHERE s.status = 'منتهي'
          AND s.endDate >= ? AND s.endDate <= ?
          AND NOT EXISTS (
            SELECT 1 FROM subscriptions a
            WHERE a.memberId = s.memberId AND a.status = 'نشط'
          )
      ''', [date30DaysAgo, todayStr]);
      final expiredCount = Sqflite.firstIntValue(expiredLast30DaysRes) ?? 0;

      final totalRelevantPool = activePayingMembers + expiredCount;
      double churnRate = totalRelevantPool > 0
          ? ((expiredCount / totalRelevantPool) * 100)
          : 8.5; // Benchmark default if low data
      if (churnRate > 100) churnRate = 100;
      final retentionRate = (100.0 - churnRate).clamp(0.0, 100.0);

      // LTV (Customer Lifetime Value) = ARPU * Average Lifetime (Months = 1 / (churnRate/100))
      final churnDecimal = (churnRate / 100.0).clamp(0.05, 1.0);
      final averageLifetimeMonths = 1.0 / churnDecimal;
      final ltv = arpu * averageLifetimeMonths;

      // ------------------------------------------------------------------
      // 4. Day Pass Conversion Rate
      // ------------------------------------------------------------------
      final dayPassVisitorsRes = await database.rawQuery('''
        SELECT COUNT(DISTINCT id) as count FROM members
        WHERE subscriptionType = 'دخول يومي' OR notes LIKE '%تذكرة دخول يومي%'
      ''');
      final totalDayPassVisitors = Sqflite.firstIntValue(dayPassVisitorsRes) ?? 0;

      final convertedDayPassRes = await database.rawQuery('''
        SELECT COUNT(DISTINCT memberId) as count FROM subscriptions
        WHERE memberId IN (
          SELECT id FROM members WHERE notes LIKE '%تذكرة دخول يومي%'
        ) AND type != 'دخول يومي'
      ''');
      final convertedDayPassCount = Sqflite.firstIntValue(convertedDayPassRes) ?? 0;

      final dayPassConversionRate = totalDayPassVisitors > 0
          ? ((convertedDayPassCount / totalDayPassVisitors) * 100)
          : 0.0;

      // ------------------------------------------------------------------
      // 5. Revenue Forecast Next Month
      // ------------------------------------------------------------------
      final recurringPredict = currentMrr * (retentionRate / 100.0);
      final revenueForecastNextMonth = recurringPredict + (pastMonthIncome * 0.25).clamp(500.0, 15000.0);

      final biMetrics = BiMetrics(
        mrr: currentMrr,
        mrrGrowthRate: mrrGrowthRate,
        arpu: arpu,
        ltv: ltv,
        churnRate: churnRate,
        retentionRate: retentionRate,
        revenueForecastNextMonth: revenueForecastNextMonth,
        activePayingMembers: activePayingMembers,
        topPerformingPackage: topPackage,
        dayPassConversionRate: dayPassConversionRate,
        totalDayPassVisitors: totalDayPassVisitors,
        convertedDayPassCount: convertedDayPassCount,
      );

      // ------------------------------------------------------------------
      // 6. Churn Risk Predictor Algorithm (انخفاض وتيرة الحضور)
      // ------------------------------------------------------------------
      final activeMembersList = await database.rawQuery('''
        SELECT id, name, phone, code, subscriptionType, endDate
        FROM members
        WHERE status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')
      ''');

      final churnRiskMembers = <ChurnRiskMember>[];

      for (final m in activeMembersList) {
        final memberId = m['id'] as int;
        final name = m['name'] as String;
        final phone = m['phone'] as String? ?? '';
        final code = m['code'] as String? ?? 'GYM-$memberId';
        final subType = m['subscriptionType'] as String? ?? 'شهر';
        final endDate = m['endDate'] as String? ?? todayStr;

        // Attendances in last 14 days
        final recentAttRes = await database.rawQuery('''
          SELECT COUNT(*) as count FROM attendance
          WHERE memberId = ? AND date >= ?
        ''', [memberId, date14DaysAgo]);
        final recentAtt = Sqflite.firstIntValue(recentAttRes) ?? 0;

        // Attendances in previous 14-28 days
        final prevAttRes = await database.rawQuery('''
          SELECT COUNT(*) as count FROM attendance
          WHERE memberId = ? AND date >= ? AND date < ?
        ''', [memberId, date28DaysAgo, date14DaysAgo]);
        final prevAtt = Sqflite.firstIntValue(prevAttRes) ?? 0;

        int daysRemaining = 0;
        try {
          daysRemaining = DateTime.parse(endDate).difference(DateTime(now.year, now.month, now.day)).inDays;
        } catch (_) {}

        int riskScore = 0;
        String riskLevel = 'مستقر';
        String reason = '';

        if (prevAtt >= 3 && recentAtt <= 1) {
          riskScore = 85;
          riskLevel = 'خطر مرتفع جداً';
          reason = 'انخفاض وتيرة الحضور من $prevAtt إلى $recentAtt تمارين خلال الأسبوعين الماضيين';
        } else if (recentAtt == 0 && daysRemaining <= 10) {
          riskScore = 75;
          riskLevel = 'خطر مرتفع';
          reason = 'لم يحضر أي تمرين في آخر 14 يوماً واشتراكه ينتهي خلال $daysRemaining يوم';
        } else if (prevAtt >= 2 && recentAtt < (prevAtt / 2)) {
          riskScore = 60;
          riskLevel = 'خطر متوسط';
          reason = 'هبوط ملحوظ في معدل الحضور بنسبة تتجاوز 50%';
        } else if (recentAtt == 0 && prevAtt == 0 && daysRemaining <= 5) {
          riskScore = 50;
          riskLevel = 'خطر متوسط';
          reason = 'انقطاع تام عن التمرين واقتراب موعد انتهاء الاشتراك';
        }

        if (riskScore >= 50) {
          churnRiskMembers.add(
            ChurnRiskMember(
              id: memberId,
              name: name,
              phone: phone,
              code: code,
              subscriptionType: subType,
              endDate: endDate,
              daysRemaining: max(daysRemaining, 0),
              attendanceCountRecent: recentAtt,
              attendanceCountPrevious: prevAtt,
              riskScore: riskScore,
              riskLevel: riskLevel,
              potentialLostRevenue: arpu,
              reason: reason,
            ),
          );
        }
      }

      churnRiskMembers.sort((a, b) => b.riskScore.compareTo(a.riskScore));

      // ------------------------------------------------------------------
      // 7. Trainer ROI & Performance Scorecard
      // ------------------------------------------------------------------
      final trainersList = await database.rawQuery('SELECT * FROM trainers');
      final trainerPerformances = <TrainerPerformance>[];

      for (final t in trainersList) {
        final trainerId = t['id'] as int;
        final name = t['name'] as String;
        final specialty = t['specialty'] as String? ?? 'مدرب لياقة وبناء أجسام';
        final commRate = (t['commissionRate'] as num?)?.toDouble() ?? 0.20;

        // Active PT subscriptions count & revenue
        final ptSubsRes = await database.rawQuery('''
          SELECT COUNT(*) as subCount, SUM(price) as totalRev
          FROM pt_subscriptions
          WHERE trainerId = ?
        ''', [trainerId]);
        final subCount = (ptSubsRes.first['subCount'] as num?)?.toInt() ?? 0;
        final totalPtRev = (ptSubsRes.first['totalRev'] as num?)?.toDouble() ?? 0.0;

        // Completed sessions count
        final sessionsRes = await database.rawQuery('''
          SELECT COUNT(*) as count FROM pt_sessions WHERE trainerId = ?
        ''', [trainerId]);
        final totalSessions = Sqflite.firstIntValue(sessionsRes) ?? 0;

        // commissionRate مخزَّن ككسر (0.20 = 20%)
        final netEarning = totalPtRev * commRate;
        final gymProfit = totalPtRev - netEarning;

        int retentionScore = 80;
        if (subCount >= 5) {
          retentionScore = 95;
        } else if (subCount >= 2) {
          retentionScore = 85;
        } else if (subCount == 1) {
          retentionScore = 70;
        }

        String tier = 'أداء متوسط 🟡';
        if (totalPtRev >= 5000 || subCount >= 4) {
          tier = 'نجم الفريق 🌟 (Tier A+)';
        } else if (totalPtRev >= 2000 || subCount >= 2) {
          tier = 'أداء ممتاز 🟢 (Tier A)';
        } else if (subCount == 0 && totalSessions == 0) {
          tier = 'غير مفعل حالياً ⚪';
        }

        trainerPerformances.add(
          TrainerPerformance(
            id: trainerId,
            name: name,
            specialty: specialty,
            activeClientsCount: subCount,
            totalSessionsGiven: totalSessions,
            totalPtRevenue: totalPtRev,
            commissionRate: commRate,
            netTrainerEarning: netEarning,
            gymProfitFromTrainer: gymProfit,
            retentionScore: retentionScore,
            tier: tier,
          ),
        );
      }

      trainerPerformances.sort((a, b) => b.totalPtRevenue.compareTo(a.totalPtRevenue));

      // ------------------------------------------------------------------
      // 8. Automated Business Insights & Recommendations Engine
      // ------------------------------------------------------------------
      final insights = <BusinessInsight>[];

      final currency = sl<GymProfileService>().profile.currency;

      // Insight 1: Churn Rescue Potential
      if (churnRiskMembers.isNotEmpty) {
        final totalLostRev = churnRiskMembers.fold<double>(0.0, (acc, item) => acc + item.potentialLostRevenue);
        insights.add(
          BusinessInsight(
            title: 'حماية الإيرادات: ${churnRiskMembers.length} أعضاء معرضون للتسرب!',
            description: 'اكتشفت الخوارزمية انخفاضاً حاداً في وتيرة حضور هؤلاء الأعضاء. التواصل معهم اليوم عبر حملة ودية يوفر على الجيم خسارة ${totalLostRev.toStringAsFixed(0)} $currency شهرياً.',
            type: 'warning',
            badge: 'خطر تسرب ⚠️',
            impact: 'إنقاذ ${totalLostRev.toStringAsFixed(0)} $currency',
            actionLabel: 'استعراض قائمة الإنقاذ',
          ),
        );
      } else {
        insights.add(
          const BusinessInsight(
            title: 'استقرار ممتاز في التزام الأعضاء',
            description: 'معدل الحضور مستقر عبر كافة المشتركين ولا توجد مؤشرات تسرب عالية هذا الأسبوع.',
            type: 'success',
            badge: 'أداء مستقر 🟢',
            impact: 'ولاء مرتفع للمشتركين',
          ),
        );
      }

      // Insight 2: Pricing & Package Optimization
      insights.add(
        BusinessInsight(
          title: 'تحسين المزيج البيعي للباقات (Pricing Strategy)',
          description: 'الباقة الأكثر طلباً حالياً هي: $topPackage. العملاء يفضلون هذا النموذج، وننصح بتقديم ترقية لباقة 3 أو 6 شهور بخصم 15% لزيادة التدفق النقدي الفوري ورفع الـ LTV.',
          type: 'strategic',
          badge: 'استراتيجية تسعير 🎯',
          impact: 'رفع الـ LTV بنسبة +25%',
          // لا توجد شاشة تسعير باقات مستقلة؛ الأسعار تُعدَّل عند التجديد
          // من الاشتراكات، فالزر مسمّى بصدق بما يفتحه فعلًا (C-D13).
          actionLabel: 'فتح الاشتراكات (الأسعار عند التجديد)',
          targetNavigationIndex: 3, // Subscriptions
        ),
      );

      // Insight 3: Day Pass Upselling
      if (totalDayPassVisitors > 0 && dayPassConversionRate < 25) {
        insights.add(
          BusinessInsight(
            title: 'فرصة زيادة المبيعات: تحويل زوار اليومي (Day Pass)',
            description: 'لديك $totalDayPassVisitors زوار دخلوا بتذاكر يومية، ونسبة التحويل لاشتراكات كاملة هي ${dayPassConversionRate.toStringAsFixed(1)}%. خصم قيمة تذكرة الدخول من أول اشتراك شهري سيرفع نسبة التحويل إلى أكثر من 40%.',
            type: 'opportunity',
            badge: 'فرصة ربح 💰',
            impact: '+ ${((totalDayPassVisitors - convertedDayPassCount) * arpu * 0.4).toStringAsFixed(0)} $currency دخل محتمل',
            actionLabel: 'متابعة زوار اليومي',
          ),
        );
      }

      // Insight 4: Trainer Monetization
      if (trainerPerformances.isNotEmpty) {
        final topTrainer = trainerPerformances.first;
        if (topTrainer.totalPtRevenue > 0) {
          insights.add(
            BusinessInsight(
              title: 'المدرب الأعلى إنتاجية: ${topTrainer.name} 🌟',
              description: 'حقق إجمالي مبيعات تدريب خاص بقيمة ${topTrainer.totalPtRevenue.toStringAsFixed(0)} $currency وأرباحاً صافية للصالة بقيمة ${topTrainer.gymProfitFromTrainer.toStringAsFixed(0)} $currency. استثمار نجاحه وتكريمه يحفز باقي طاقم التدريب.',
              type: 'success',
              badge: 'بطل المبيعات 🏆',
              impact: 'أرباح ${topTrainer.gymProfitFromTrainer.toStringAsFixed(0)} $currency',
              targetNavigationIndex: 4, // PT
            ),
          );
        }
      }

      return BiDashboardData(
        metrics: biMetrics,
        churnRiskMembers: churnRiskMembers,
        trainerPerformances: trainerPerformances,
        insights: insights,
      );
    } catch (e, stack) {
      // ignore: avoid_print
      print('[BiLocalDataSource] Error: $e\n$stack');
      throw core.DatabaseException();
    }
  }
}
